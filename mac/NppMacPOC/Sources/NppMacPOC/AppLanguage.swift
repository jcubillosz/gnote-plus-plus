import AppKit

enum AppLanguage: String, CaseIterable {
    case system, es, en

    var displayName: String {
        switch self {
        case .system: return L("Sistema")
        case .es: return "Español"
        case .en: return "English"
        }
    }
}

// BEGIN-PURE
func appleLanguagesValue(for language: AppLanguage) -> [String]? {
    switch language {
    case .system: return nil
    case .es: return ["es"]
    case .en: return ["en"]
    }
}
// END-PURE

/// Con `.system` borra la clave: un `AppleLanguages` sobrante (p. ej. de una captura
/// interrumpida) dejaría la app en un idioma que el usuario no eligió.
/// Idioma con el que arrancó el proceso: el aviso de reinicio compara contra este, no contra
/// el de la última vez que se abrió Ajustes.
// Aislado al principal: solo se fija desde el init de la app y se lee desde vistas.
@MainActor private(set) var launchLanguage: AppLanguage = .system

@MainActor func syncAppleLanguages(_ language: AppLanguage, defaults: UserDefaults = .standard) {
    launchLanguage = language
    if let value = appleLanguagesValue(for: language) {
        defaults.set(value, forKey: "AppleLanguages")
    } else {
        defaults.removeObject(forKey: "AppleLanguages")
    }
}

/// Relanza solo si la terminación procede: applicationShouldTerminate puede cancelar
/// (cambios sin guardar) o diferir, y entonces no debe abrirse una segunda instancia.
func relaunchApp() {
    let path = Bundle.main.bundlePath
    var token: NSObjectProtocol?
    token = NotificationCenter.default.addObserver(
        forName: NSApplication.willTerminateNotification, object: nil, queue: nil
    ) { _ in
        if let token { NotificationCenter.default.removeObserver(token) }
        // La instancia nueva leería respaldos a medio escribir si la cola de fondo sigue activa.
        SessionBackup.drain()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = ["-n", path]
        try? process.run()
    }
    NSApp.terminate(nil)
    // Si la terminación procede, terminate no regresa. Si regresa, el usuario canceló
    // (AppDelegate solo responde .terminateNow/.terminateCancel): se retira el observador.
    if let token { NotificationCenter.default.removeObserver(token) }
}
