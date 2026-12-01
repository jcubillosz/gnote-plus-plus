import Foundation

// BEGIN-PURE

private func trimmingTrailingSlashes(_ path: String) -> String {
    var out = Substring(path)
    while out.count > 1, out.hasSuffix("/") { out = out.dropLast() }
    return String(out)
}

/// `path` es `root` o está dentro de él. Ambas rutas ya canonizadas por el llamador
/// (`canonicalFilePath`): acá solo se compara texto. Prefijo + "/" para que `/a/bc` no
/// quede dentro de `/a/b`.
func isPath(_ path: String, inside root: String) -> Bool {
    let path = trimmingTrailingSlashes(path)
    let root = trimmingTrailingSlashes(root)
    guard path.hasPrefix("/"), root.hasPrefix("/") else { return false }
    if path == root || root == "/" { return true }
    return path.hasPrefix(root + "/")
}

/// `path` está dentro de alguna de las carpetas confiables.
func isTrustedPath(_ path: String, in folders: [String]) -> Bool {
    folders.contains { isPath(path, inside: $0) }
}

/// Carpeta que se puede confiar: ni `/` ni la carpeta personal o un ancestro suyo. Confiar
/// en ~ habilitaría el `node_modules/.bin` y la configuración de cualquier repo clonado debajo.
func isTrustableFolder(_ path: String, home: String) -> Bool {
    let path = trimmingTrailingSlashes(path)
    guard path.hasPrefix("/"), path != "/" else { return false }
    return !isPath(home, inside: path)
}

// FIN-PURO

/// Carpetas en las que el usuario aceptó ejecutar herramientas que trae el propio proyecto
/// (p. ej. `node_modules/.bin/prettier`). Solo se agregan desde el aviso de los formateadores.
final class ProjectTrust: ObservableObject {
    static let shared = ProjectTrust()
    private static let defaultsKey = "trust.folders"

    @Published private(set) var folders: [String]
    private let defaults: UserDefaults
    private let homePath: String

    init(defaults: UserDefaults = .standard, home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        let homePath = canonicalFilePath(home)
        self.defaults = defaults
        self.homePath = homePath
        // Versiones anteriores aceptaban ~ o `/`: esas entradas se descartan al cargar.
        folders = (defaults.stringArray(forKey: Self.defaultsKey) ?? []).filter { isTrustableFolder($0, home: homePath) }
    }

    func canTrust(_ url: URL) -> Bool {
        isTrustableFolder(canonicalFilePath(url), home: homePath)
    }

    func isTrusted(_ url: URL) -> Bool {
        isTrustedPath(canonicalFilePath(url), in: folders)
    }

    /// `false` si la carpeta no se puede confiar (`/`, ~ o un ancestro de ~).
    @discardableResult
    func trust(_ url: URL) -> Bool {
        let path = canonicalFilePath(url)
        guard isTrustableFolder(path, home: homePath) else { return false }
        guard !folders.contains(path) else { return true }
        folders.append(path)
        folders.sort { $0.localizedStandardCompare($1) == .orderedAscending }
        save()
        return true
    }

    func remove(_ path: String) {
        folders.removeAll { $0 == path }
        save()
    }

    private func save() {
        defaults.set(folders, forKey: Self.defaultsKey)
    }
}
