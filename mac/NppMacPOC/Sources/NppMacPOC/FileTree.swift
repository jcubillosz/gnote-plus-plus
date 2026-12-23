import Foundation

/// Un nodo del árbol de archivos.
struct FileNode: Identifiable {
    let url: URL
    let isDirectory: Bool

    var id: URL { url }
    var name: String { url.lastPathComponent }

    /// Lee el disco: el árbol usa `FileTreeViewModel.children(of:)`, que lo guarda.
    func readChildren() -> [FileNode] {
        guard isDirectory else { return [] }
        let items = (try? FileManager.default.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        return items
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            .map { child in
                let isDir = (try? child.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
                return FileNode(url: child, isDirectory: isDir)
            }
    }
}

/// Qué hay que actualizar tras un evento de disco.
struct TreeChangeEffect: OptionSet {
    let rawValue: Int
    static let listing = TreeChangeEffect(rawValue: 1)
    static let index = TreeChangeEffect(rawValue: 2)
    static let git = TreeChangeEffect(rawValue: 4)
    static let all: TreeChangeEffect = [.listing, .index, .git]
}

/// `paths`: carpetas donde hubo cambios (FSEvents), canónicas como `root`. Un build o un `npm
/// install` generan miles de eventos en carpetas que ni git ni el índice miran.
func treeChangeEffect(paths: [String], root: String) -> TreeChangeEffect {
    var effect: TreeChangeEffect = []
    for path in paths {
        // Un ancestro de la raíz: FSEvents perdió el detalle y pudo cambiar cualquier cosa.
        guard isPath(path, inside: root) else { return .all }
        let components = path.dropFirst(root.count).split(separator: "/")
        if components.contains(".git") {
            effect.insert(.git)
        } else if components.contains(where: { FindInFilesViewModel.skippedFolders.contains(String($0)) }) {
            if !components.contains(where: { $0.hasPrefix(".") }) { effect.insert(.listing) }
        } else if components.contains(where: { $0.hasPrefix(".") }) {
            effect.insert(.git) // oculta: ni el árbol ni el índice la muestran, pero git la sigue
        } else {
            return .all
        }
    }
    return effect
}

final class FileTreeViewModel: ObservableObject {
    @Published var root: FileNode?
    /// Cuando se setea, la fila con esta URL entra en modo rename inline en el Sidebar.
    /// Usado por Task 6 (crear archivo/carpeta nuevo) para arrancar directo en rename;
    /// el Sidebar lo limpia a nil una vez que arranca a editar esa fila.
    @Published var pendingRenameURL: URL?
    /// URL del archivo recién creado por "Nuevo archivo" (Task 6), en espera de que termine
    /// su rename inline (confirmado o cancelado) para abrirse en una pestaña. El Sidebar lo
    /// consume y limpia en ambos caminos; nil el resto del tiempo, y nunca se usa para
    /// carpetas (una carpeta no se "abre").
    @Published var createdFileAwaitingOpen: URL?
    /// Carpeta a mostrar en el árbol (ruta de navegación): el Sidebar la despliega y la limpia.
    @Published var revealRequest: URL?
    private var watcher: DirectoryWatcher?
    let gitStatus = GitStatusModel()
    /// Índice de "Abrir rápido" (vive en TabsViewModel); se conecta desde la ventana principal
    /// antes de restaurar la sesión, pero por las dudas se indexa la raíz que ya hubiera.
    weak var fileIndex: FileIndex? {
        didSet { if fileIndex !== oldValue, let root { fileIndex?.reindex(root: root.url) } }
    }

    /// Listado por carpeta desde el último cambio en disco. Sin esto cada re-render del panel (pasar
    /// el mouse, tipear en un campo) releía todas las carpetas desplegadas en el hilo principal.
    private var childrenCache: [URL: [FileNode]] = [:]

    func openFolder(_ url: URL) {
        childrenCache = [:]
        root = FileNode(url: url, isDirectory: true)
        fileIndex?.reindex(root: url)
        watcher?.stop()
        gitStatus.setFolder(url)
        let rootPath = canonicalFilePath(url)
        // `[weak self]` porque el watcher vive en una CFRunLoop/dispatch queue, no atado
        // al ciclo de vida normal de SwiftUI — sin esto, un refresh tardío podría llegar
        // después de que el view model ya no exista.
        watcher = DirectoryWatcher(url: url) { [weak self] paths in
            guard let self else { return }
            let effect = treeChangeEffect(paths: paths.map { canonicalFilePath(path: $0) }, root: rootPath)
            if effect.contains(.listing) { self.refresh() }
            if effect.contains(.git) { self.gitStatus.scheduleRefresh() }
            if effect.contains(.index) { self.fileIndex?.reindex(root: url, debounced: true) }
        }
    }

    func children(of node: FileNode) -> [FileNode] {
        if let cached = childrenCache[node.url] { return cached }
        let children = node.readChildren()
        childrenCache[node.url] = children
        return children
    }

    /// Vuelve a leer del disco lo que se muestre.
    func refresh() {
        childrenCache = [:]
        objectWillChange.send()
    }

    deinit {
        watcher?.stop()
    }
}
