// Actualizaciones con Sparkle 2: menú "Buscar actualizaciones…" y preferencia de búsqueda
// automática. Sin clave pública (SUPublicEDKey vacía) no hay updater ni menú.
import SwiftUI
import Combine
import Sparkle

// BEGIN-PURE
/// El updater solo se crea dentro de un `.app` con feed y clave pública EdDSA. Con la clave
/// vacía Sparkle 2 igual aceptaría actualizaciones firmadas solo con Developer ID; exigirla
/// evita publicar por error una build que nunca verifique la firma EdDSA del appcast.
func updaterIsConfigured(info: [String: Any]?, bundlePath: String) -> Bool {
    guard bundlePath.hasSuffix(".app") || bundlePath.hasSuffix(".app/") else { return false }
    let key = (info?["SUPublicEDKey"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let feed = (info?["SUFeedURL"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    guard !key.isEmpty, let url = URL(string: feed), url.scheme == "https" else { return false }
    return true
}
// END-PURE

@MainActor
enum Updater {
    /// `nil` fuera del `.app` (`swift run`) o sin clave pública: nada de red ni de menú.
    static let controller: SPUStandardUpdaterController? = {
        guard updaterIsConfigured(info: Bundle.main.infoDictionary, bundlePath: Bundle.main.bundlePath) else {
            return nil
        }
        return SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
    }()

    /// Uno solo para el menú y Ajustes: `AppCommands.body` se reevalúa seguido y crearlo ahí
    /// volvería a suscribir el KVO cada vez.
    static let model: UpdaterViewModel? = controller.map { UpdaterViewModel(updater: $0.updater) }
}

/// Propiedades KVO del updater publicadas para SwiftUI (patrón de la documentación de Sparkle):
/// `canCheckForUpdates` deshabilita "Buscar actualizaciones…" mientras hay una búsqueda en curso, y
/// `automaticallyChecksForUpdates` puede cambiarlo Sparkle (pedido de permiso del 2.º arranque)
/// con Ajustes abiertos.
@MainActor
final class UpdaterViewModel: ObservableObject {
    @Published private(set) var canCheckForUpdates = false
    @Published private(set) var automaticallyChecksForUpdates = false
    let updater: SPUUpdater

    init(updater: SPUUpdater) {
        self.updater = updater
        updater.publisher(for: \.canCheckForUpdates).assign(to: &$canCheckForUpdates)
        updater.publisher(for: \.automaticallyChecksForUpdates).assign(to: &$automaticallyChecksForUpdates)
    }

    var automaticallyChecksBinding: Binding<Bool> {
        Binding(get: { self.automaticallyChecksForUpdates },
                set: { self.updater.automaticallyChecksForUpdates = $0 })
    }

    func checkForUpdates() { updater.checkForUpdates() }
}

struct CheckForUpdatesMenuItem: View {
    @ObservedObject var model: UpdaterViewModel

    var body: some View {
        Button(L("Buscar actualizaciones…")) { model.checkForUpdates() }
            .disabled(!model.canCheckForUpdates)
    }
}

struct UpdaterSettingsSection: View {
    @ObservedObject var model: UpdaterViewModel

    var body: some View {
        Section(L("Actualizaciones")) {
            Toggle(L("Buscar actualizaciones automáticamente"), isOn: model.automaticallyChecksBinding)
            Button(L("Buscar actualizaciones…")) { model.checkForUpdates() }
                .disabled(!model.canCheckForUpdates)
        }
    }
}
