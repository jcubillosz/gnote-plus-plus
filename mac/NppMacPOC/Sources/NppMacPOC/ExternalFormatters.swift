import Foundation
import AppKit
import Scintilla

// MARK: - Candidatos (lógica pura)

struct FormatterSpec {
    let tool: String
    /// Argumentos dado el nombre de archivo (real o ficticio) que el formateador usa para
    /// deducir el lenguaje y buscar su configuración; el texto siempre va por stdin.
    let args: (String) -> [String]
    /// Comando sugerido para instalarlo (no se traduce).
    let installHint: String
}

/// Nombre canónico: acepta el `languageName` de langs.model.xml ("cpp", "javascript.js") y
/// nombres legibles ("C++", "JavaScript").
private func canonicalLanguage(_ name: String, fileExtension: String) -> String {
    let lower = name.lowercased()
    let aliases: [String: String] = [
        "c++": "cpp", "javascript.js": "javascript", "js": "javascript", "ts": "typescript",
        "objective-c": "objc", "golang": "go", "py": "python", "rs": "rust",
    ]
    if let alias = aliases[lower] { return alias }
    if !lower.isEmpty { return lower }
    let byExtension: [String: String] = [
        "js": "javascript", "mjs": "javascript", "jsx": "javascript", "ts": "typescript", "tsx": "typescript",
        "css": "css", "scss": "scss", "less": "less", "html": "html", "htm": "html", "json": "json",
        "yml": "yaml", "yaml": "yaml", "md": "markdown", "py": "python", "go": "go", "rs": "rust",
        "c": "c", "h": "cpp", "cpp": "cpp", "cc": "cpp", "hpp": "cpp", "m": "objc", "mm": "objc",
        "java": "java", "swift": "swift",
    ]
    return byExtension[fileExtension.lowercased()] ?? ""
}

private let prettierLanguages: Set<String> = ["javascript", "typescript", "css", "scss", "less", "html", "json", "yaml", "markdown", "vue"]
private let clangLanguages: Set<String> = ["c", "cpp", "objc", "java"]

/// Formateadores posibles para el lenguaje, en orden de preferencia.
func formatterCandidates(forLanguage name: String, fileExtension: String) -> [FormatterSpec] {
    let language = canonicalLanguage(name, fileExtension: fileExtension)
    if prettierLanguages.contains(language) {
        return [FormatterSpec(tool: "prettier", args: { ["--stdin-filepath", $0] },
                              installHint: "npm install --save-dev prettier")]
    }
    if clangLanguages.contains(language) {
        return [FormatterSpec(tool: "clang-format", args: { ["--assume-filename=\($0)"] },
                              installHint: "brew install clang-format")]
    }
    switch language {
    case "python":
        return [FormatterSpec(tool: "black", args: { ["--quiet", "--stdin-filename", $0, "-"] },
                              installHint: "pipx install black"),
                FormatterSpec(tool: "ruff", args: { ["format", "--stdin-filename", $0, "-"] },
                              installHint: "brew install ruff")]
    case "go":
        return [FormatterSpec(tool: "gofmt", args: { _ in [] }, installHint: "brew install go")]
    case "rust":
        return [FormatterSpec(tool: "rustfmt", args: { _ in ["--emit", "stdout"] },
                              installHint: "rustup component add rustfmt")]
    case "swift":
        return [FormatterSpec(tool: "swift-format", args: { ["format", "--assume-filename", $0] },
                              installHint: "brew install swift-format"),
                FormatterSpec(tool: "swiftformat", args: { ["--stdinpath", $0] },
                              installHint: "brew install swiftformat")]
    default:
        return []
    }
}

/// Extensión para el nombre ficticio de un documento sin título.
func defaultFormatterExtension(forLanguage name: String) -> String {
    let extensions: [String: String] = [
        "javascript": "js", "typescript": "ts", "css": "css", "scss": "scss", "less": "less", "html": "html",
        "json": "json", "yaml": "yaml", "markdown": "md", "vue": "vue", "c": "c", "cpp": "cpp", "objc": "m",
        "java": "java", "python": "py", "go": "go", "rust": "rs", "swift": "swift",
    ]
    return extensions[canonicalLanguage(name, fileExtension: "")] ?? "txt"
}

/// Primeras `count` líneas de un texto (para mostrar stderr sin desbordar la alerta).
func firstLines(_ text: String, _ count: Int) -> String {
    text.split(separator: "\n", maxSplits: count, omittingEmptySubsequences: false).prefix(count).joined(separator: "\n")
}

// FIN-PURO

// MARK: - Localizar herramientas

/// Dónde se encontró una herramienta.
struct ToolLocation: Equatable {
    let url: URL
    /// Carpeta que hay que confiar para ejecutarla porque la trae el proyecto; nil = del sistema.
    let trustRoot: URL?
}

/// Carpeta del sidebar como raíz del proyecto, si contiene al archivo. Si contiene la carpeta
/// personal (sidebar en ~ o en /) no cuenta: lo de ~/.cargo/bin, ~/go/bin… pasaría a ser "del
/// proyecto" y cada formateo pediría confianza.
func formatterProjectFolder(sidebarRoot: URL?, fileURL: URL?,
                            home: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL? {
    guard let sidebarRoot, let fileURL else { return nil }
    let root = canonicalFilePath(sidebarRoot)
    guard isPath(canonicalFilePath(fileURL), inside: root),
          !isPath(canonicalFilePath(home), inside: root) else { return nil }
    return sidebarRoot
}

enum ToolLocator {
    private static let fixedDirectories: [String] = {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return ["/opt/homebrew/bin", "/usr/local/bin", home + "/.cargo/bin", home + "/go/bin", home + "/.local/bin"]
    }()

    private static let lock = NSLock()
    private static var cachedLoginPath: [String]?

    /// PATH del login shell: una app lanzada desde el Finder hereda un PATH mínimo, sin Homebrew
    /// ni lo que el usuario agregó en su perfil. Bloquea hasta 2 s: llamar fuera del hilo principal.
    private static func loginShellPath() -> [String] {
        lock.lock()
        if let cachedLoginPath { lock.unlock(); return cachedLoginPath }
        lock.unlock()
        dispatchPrecondition(condition: .notOnQueue(.main))
        let semaphore = DispatchSemaphore(value: 0)
        var result: [String] = []
        ExternalProcess.run(URL(fileURLWithPath: "/bin/zsh"), args: ["-lc", "printf %s \"$PATH\""], stdin: nil,
                            cwd: nil, timeout: 2) { outcome in
            if case .success(let output) = outcome, output.status == 0 {
                // El perfil puede imprimir cosas antes: el PATH es la última línea.
                let text = String(decoding: output.stdout, as: UTF8.self)
                let last = text.split(separator: "\n").last.map(String.init) ?? ""
                result = last.split(separator: ":").map(String.init).filter { $0.hasPrefix("/") }
            }
            semaphore.signal()
        }
        // El completion va al hilo principal; margen extra por si el timeout tarda en cerrar.
        if semaphore.wait(timeout: .now() + 4) == .timedOut { result = [] }
        lock.lock(); cachedLoginPath = result; lock.unlock()
        return result
    }

    /// Directorios de herramientas instaladas, en orden de búsqueda (fijos y luego el PATH del
    /// login shell). Bloquea como `loginShellPath`: llamar fuera del hilo principal.
    static func systemDirectories() -> [String] {
        fixedDirectories + loginShellPath()
    }

    /// `systemOnly` saltea `node_modules/.bin` y los directorios dentro de la carpeta del proyecto
    /// o de `excluding` (rutas canónicas).
    static func locate(_ tool: String, near fileURL: URL?, projectFolder: URL?, systemOnly: Bool,
                       excluding: [String], systemDirectories: [String],
                       home: URL = FileManager.default.homeDirectoryForCurrentUser) -> ToolLocation? {
        let fm = FileManager.default
        func executable(in dir: String) -> URL? {
            let path = (dir as NSString).appendingPathComponent(tool)
            return fm.isExecutableFile(atPath: path) ? URL(fileURLWithPath: path) : nil
        }
        let projectPath = projectFolder.map { canonicalFilePath($0) }
        if tool == "prettier", let fileURL, !systemOnly {
            // El prettier del proyecto (con su versión y plugins) gana sobre uno global.
            // La carpeta personal y sus ancestros no son de un proyecto: un `~/node_modules` (un
            // `npm i` accidental en ~) daría como raíz a confiar ~ entera. Se corta ANTES de mirar.
            let homePath = canonicalFilePath(home)
            var dir = fileURL.deletingLastPathComponent().standardizedFileURL
            while !isPath(homePath, inside: canonicalFilePath(dir)) {
                if let found = executable(in: dir.appendingPathComponent("node_modules/.bin").path) {
                    // La carpeta del sidebar solo sirve de raíz si contiene este node_modules: si
                    // no, confiarla no habilitaría el binario y el aviso se repetiría.
                    if let projectFolder, let projectPath, isPath(canonicalFilePath(dir), inside: projectPath) {
                        return ToolLocation(url: found, trustRoot: projectFolder)
                    }
                    return ToolLocation(url: found, trustRoot: dir)
                }
                dir = dir.deletingLastPathComponent()
            }
        }
        let excluded = systemOnly ? excluding + (projectPath.map { [$0] } ?? []) : []
        for dir in systemDirectories {
            let canonicalDir = canonicalFilePath(URL(fileURLWithPath: dir))
            if excluded.contains(where: { isPath(canonicalDir, inside: $0) }) { continue }
            guard let found = executable(in: dir) else { continue }
            if let projectFolder, let projectPath, isPath(canonicalDir, inside: projectPath) {
                return ToolLocation(url: found, trustRoot: projectFolder)
            }
            return ToolLocation(url: found, trustRoot: nil)
        }
        return nil
    }
}

// MARK: - Configuración de prettier

/// Archivos que prettier busca (docs de prettier 3, "Configuration File"), en su orden.
/// `package.json`/`package.yaml` cuentan solo con la clave `prettier`.
private let prettierConfigNames = [
    ".prettierrc", ".prettierrc.json", ".prettierrc.yml", ".prettierrc.yaml", ".prettierrc.json5",
    ".prettierrc.js", ".prettierrc.cjs", ".prettierrc.mjs", ".prettierrc.ts", ".prettierrc.cts", ".prettierrc.mts",
    "prettier.config.js", "prettier.config.cjs", "prettier.config.mjs",
    "prettier.config.ts", "prettier.config.cts", "prettier.config.mts", ".prettierrc.toml",
]

private func packageJSONHasPrettierKey(_ url: URL) -> Bool {
    guard let data = try? Data(contentsOf: url),
          let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
    return object["prettier"] != nil
}

private func packageYAMLHasPrettierKey(_ url: URL) -> Bool {
    guard let text = try? String(contentsOf: url, encoding: .utf8) else { return false }
    return text.split(whereSeparator: \.isNewline).contains { line in
        line.hasPrefix("prettier:") || line.hasPrefix("\"prettier\":") || line.hasPrefix("'prettier':")
    }
}

/// Configuración de prettier más cercana subiendo desde `directory`. Toda configuración cuenta como
/// código del proyecto: las JS/TS se ejecutan, y JSON/YAML pueden nombrar un módulo compartido
/// (`"prettier": "@org/config"`) o `plugins` que se cargan de `node_modules`. La carpeta personal
/// corta la búsqueda (su `~/.prettierrc` es del usuario, no de un proyecto).
func prettierConfigFile(searchingUpFrom directory: URL,
                        home: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL? {
    let fm = FileManager.default
    let homePath = canonicalFilePath(home)
    var dir = directory.standardizedFileURL
    while true {
        if canonicalFilePath(dir) == homePath { return nil }
        for name in prettierConfigNames {
            let candidate = dir.appendingPathComponent(name)
            if fm.fileExists(atPath: candidate.path) { return candidate }
        }
        let packageJSON = dir.appendingPathComponent("package.json")
        if fm.fileExists(atPath: packageJSON.path), packageJSONHasPrettierKey(packageJSON) { return packageJSON }
        let packageYAML = dir.appendingPathComponent("package.yaml")
        if fm.fileExists(atPath: packageYAML.path), packageYAMLHasPrettierKey(packageYAML) { return packageYAML }
        if dir.path == "/" { return nil }
        dir = dir.deletingLastPathComponent()
    }
}

/// `rust-toolchain(.toml)` que rige en `directory`, si puede apuntar a un toolchain dentro del
/// proyecto (`path`): el `rustfmt` de ~/.cargo/bin es el proxy de rustup y ejecutaría ese binario.
/// rustup usa el archivo más cercano y, en la misma carpeta, prefiere el que no lleva extensión.
func rustToolchainFile(searchingUpFrom directory: URL,
                       home: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL? {
    let homePath = canonicalFilePath(home)
    var dir = directory.standardizedFileURL
    while canonicalFilePath(dir) != homePath {
        for name in ["rust-toolchain", "rust-toolchain.toml"] {
            let candidate = dir.appendingPathComponent(name)
            guard let data = try? Data(contentsOf: candidate) else { continue }
            let text = String(decoding: data, as: UTF8.self)
            // Sin parsear TOML: una barra invertida puede esconder la clave ("p\u0061th").
            return text.contains("path") || text.contains("\\") ? candidate : nil
        }
        if dir.path == "/" { return nil }
        dir = dir.deletingLastPathComponent()
    }
    return nil
}

/// Archivo del proyecto por el que correr `tool` podría ejecutar código del proyecto.
private func projectConfigFile(for tool: String, searchingUpFrom directory: URL, home: URL) -> URL? {
    switch tool {
    case "prettier": return prettierConfigFile(searchingUpFrom: directory, home: home)
    case "rustfmt": return rustToolchainFile(searchingUpFrom: directory, home: home)
    default: return nil
    }
}

/// rustup busca `rust-toolchain` desde la carpeta de trabajo: ignorarlo es correr fuera del proyecto.
func formatterWorkingDirectory(_ spec: FormatterSpec, fileURL: URL?, ignoreProjectConfig: Bool,
                               home: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL? {
    ignoreProjectConfig && spec.tool == "rustfmt" ? home : fileURL?.deletingLastPathComponent()
}

/// Argumentos finales: `--no-config` deja a prettier sin buscar configuración (ni la del proyecto
/// ni los plugins/módulos que esta nombre).
func formatterArguments(_ spec: FormatterSpec, fileName: String, ignoreProjectConfig: Bool) -> [String] {
    (ignoreProjectConfig && spec.tool == "prettier" ? ["--no-config"] : []) + spec.args(fileName)
}

// MARK: - Resolver

enum FormatterResolution {
    case run(FormatterSpec, executable: URL, searchPath: String, ignoreProjectConfig: Bool)
    /// El proyecto trae la herramienta (`executable`) o una configuración que ejecuta código (`config`) y su
    /// carpeta no es de confianza: no se ejecutó nada. `trustRoot` cubre ambos.
    case needsTrust(FormatterSpec, executable: URL?, config: URL?, trustRoot: URL)
    case notFound
}

/// Elige el formateador y su PATH sin ejecutarlo. Con el `systemDirectories` por defecto bloquea
/// (PATH del login shell): llamar fuera del hilo principal.
func resolveFormatter(_ candidates: [FormatterSpec], fileURL: URL?, projectFolder: URL?, trustedFolders: [String],
                      systemOnly: Bool = false, excluding: [URL] = [], ignoreProjectConfig: Bool = false,
                      home: URL = FileManager.default.homeDirectoryForCurrentUser,
                      systemDirectories: () -> [String] = ToolLocator.systemDirectories) -> FormatterResolution {
    let directories = systemDirectories()
    var excludedPaths = excluding.map { canonicalFilePath($0) }
    let projectPath = projectFolder.map { canonicalFilePath($0) }
    func isTrusted(_ url: URL) -> Bool { isTrustedPath(canonicalFilePath(url), in: trustedFolders) }
    for spec in candidates {
        guard let location = ToolLocator.locate(spec.tool, near: fileURL, projectFolder: projectFolder,
                                                systemOnly: systemOnly, excluding: excludedPaths,
                                                systemDirectories: directories, home: home) else { continue }
        let untrustedTool = location.trustRoot.flatMap { isTrusted($0) ? nil : $0 }
        var untrustedConfig: (file: URL, root: URL)?
        if !ignoreProjectConfig, let fileURL,
           let config = projectConfigFile(for: spec.tool, searchingUpFrom: fileURL.deletingLastPathComponent(), home: home) {
            let configDir = config.deletingLastPathComponent()
            let root = projectFolder.flatMap { folder in
                projectPath.map { isPath(canonicalFilePath(configDir), inside: $0) } == true ? folder : nil
            } ?? configDir
            if !isTrusted(root) { untrustedConfig = (config, root) }
        }
        if untrustedTool != nil || untrustedConfig != nil {
            // Las dos raíces son ancestros del archivo: una contiene a la otra y basta confiar esa.
            let roots = [untrustedTool, untrustedConfig?.root].compactMap { $0 }
            let root = roots.min { canonicalFilePath($0).count < canonicalFilePath($1).count } ?? roots[0]
            return .needsTrust(spec, executable: untrustedTool == nil ? nil : location.url,
                               config: untrustedConfig?.file, trustRoot: root)
        }
        // Los shebangs `#!/usr/bin/env node` eligen el intérprete por PATH: un directorio del
        // proyecto sin confianza tampoco entra ahí.
        if let projectFolder, !isTrusted(projectFolder) {
            excludedPaths.append(canonicalFilePath(projectFolder))
        }
        let allowed = directories.filter { dir in
            let canonicalDir = canonicalFilePath(URL(fileURLWithPath: dir))
            return !excludedPaths.contains { isPath(canonicalDir, inside: $0) }
        }
        // `directories` ya trae fijos + login en orden: va entero como `fixed`.
        let searchPath = composeToolSearchPath(executableDirectory: location.url.deletingLastPathComponent().path,
                                               fixed: allowed, login: [])
        return .run(spec, executable: location.url, searchPath: searchPath, ignoreProjectConfig: ignoreProjectConfig)
    }
    return .notFound
}

/// Candidatos para reintentar tras el aviso de confianza: solo la herramienta por la que se
/// preguntó. "Usar la instalada" de black no debe terminar corriendo ruff sin decirlo.
func formatterCandidates(_ candidates: [FormatterSpec], retrying tool: String) -> [FormatterSpec] {
    candidates.filter { $0.tool == tool }
}

// MARK: - Integración

private let formatterTimeout: TimeInterval = 15

private enum ProjectToolChoice { case trust, withoutProject, cancel }

private func askToRunProjectCode(tool: String, executable: URL?, config: URL?, trustRoot: URL) -> ProjectToolChoice {
    let alert = NSAlert()
    alert.alertStyle = .warning
    var details: [String] = []
    if executable != nil {
        alert.messageText = L("Esta carpeta trae su propia versión de \(tool).")
        details.append(L("Ejecutarla corre código del proyecto."))
        if config != nil {
            details.append(L("Esta carpeta tiene configuración de \(tool), que puede ejecutar código del proyecto."))
        }
    } else {
        alert.messageText = L("Esta carpeta tiene configuración de \(tool), que puede ejecutar código del proyecto.")
    }
    details.append(([trustRoot] + (config.map { [$0] } ?? [])).map(\.path).joined(separator: "\n"))
    let canTrust = ProjectTrust.shared.canTrust(trustRoot)
    if !canTrust {
        details.append(L("No se puede confiar en la carpeta personal ni en la raíz del disco."))
    }
    alert.informativeText = details.joined(separator: "\n\n")
    var choices: [ProjectToolChoice] = []
    if canTrust {
        // Enter no debe confiar por accidente: va a la opción que no ejecuta código del proyecto.
        alert.addButton(withTitle: L("Confiar en la carpeta")).keyEquivalent = ""
        choices.append(.trust)
    }
    // Con configuración, la opción segura es la del sistema y además sin esa configuración.
    alert.addButton(withTitle: config != nil ? L("Formatear sin la configuración del proyecto")
                                             : L("Usar la instalada en el sistema")).keyEquivalent = "\r"
    choices.append(.withoutProject)
    alert.addButton(withTitle: L("Cancelar")).keyEquivalent = "\u{1b}"
    let index = alert.runModal().rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
    return choices.indices.contains(index) ? choices[index] : .cancel
}

func formatWithExternalTool(tabs: TabsViewModel, sidebarRoot: URL?) {
    guard let document = tabs.activeDocument, !document.isLocked else { return }
    let editor = tabs.editor
    let languageName = document.languageProfile.languageName
    let fileURL = document.url
    let fileExtension = fileURL?.pathExtension ?? ""
    let candidates = formatterCandidates(forLanguage: languageName, fileExtension: fileExtension)
    guard !candidates.isEmpty else {
        presentAlert(L("Formatear con herramienta externa"),
                     detail: L("No hay un formateador conocido para este lenguaje."))
        return
    }
    let fileName = fileURL?.lastPathComponent ?? "sin-titulo.\(defaultFormatterExtension(forLanguage: languageName))"
    let original = currentText(editor)
    let documentID = document.id
    let projectFolder = formatterProjectFolder(sidebarRoot: sidebarRoot, fileURL: fileURL)

    func resolveAndRun(_ candidates: [FormatterSpec], systemOnly: Bool, excluding: [URL],
                       ignoreProjectConfig: Bool, mayAsk: Bool) {
        let trustedFolders = ProjectTrust.shared.folders
        DispatchQueue.global(qos: .userInitiated).async {
            let resolution = resolveFormatter(candidates, fileURL: fileURL, projectFolder: projectFolder,
                                              trustedFolders: trustedFolders, systemOnly: systemOnly,
                                              excluding: excluding, ignoreProjectConfig: ignoreProjectConfig)
            DispatchQueue.main.async {
                switch resolution {
                case .notFound:
                    let hints = candidates.map { "\($0.tool): \($0.installHint)" }.joined(separator: "\n")
                    presentAlert(L("No se encontró un formateador instalado"), detail: hints)
                case .needsTrust(let spec, let executable, let config, let trustRoot):
                    // Tras el aviso no debería volver a pedirlo; si pasa, no se pregunta en bucle,
                    // pero el usuario eligió una opción y tiene que ver por qué no se formateó.
                    guard mayAsk else {
                        presentAlert(L("Formatear con herramienta externa"),
                                     detail: L("No se pudo formatear sin ejecutar código del proyecto; el documento no se modificó."))
                        return
                    }
                    let retry = formatterCandidates(candidates, retrying: spec.tool)
                    switch askToRunProjectCode(tool: spec.tool, executable: executable, config: config,
                                               trustRoot: trustRoot) {
                    case .trust:
                        guard ProjectTrust.shared.trust(trustRoot) else { return }
                        resolveAndRun(retry, systemOnly: false, excluding: [], ignoreProjectConfig: false, mayAsk: false)
                    case .withoutProject:
                        resolveAndRun(retry, systemOnly: true, excluding: [trustRoot],
                                      ignoreProjectConfig: config != nil, mayAsk: false)
                    case .cancel:
                        return
                    }
                case .run(let spec, let executable, let searchPath, let ignoreProjectConfig):
                    runFormatter(spec, executable: executable, searchPath: searchPath,
                                 cwd: formatterWorkingDirectory(spec, fileURL: fileURL, ignoreProjectConfig: ignoreProjectConfig),
                                 arguments: formatterArguments(spec, fileName: fileName,
                                                               ignoreProjectConfig: ignoreProjectConfig))
                }
            }
        }
    }

    func runFormatter(_ spec: FormatterSpec, executable: URL, searchPath: String, cwd: URL?, arguments: [String]) {
        ExternalProcess.run(executable, args: arguments, stdin: Data(original.utf8),
                            cwd: cwd, env: ["PATH": searchPath],
                            timeout: formatterTimeout) { result in
            switch result {
            case .failure(.timeout):
                presentAlert(L("Formatear con herramienta externa"),
                             detail: L("\(spec.tool) no respondió a tiempo; el documento no se modificó."))
            case .failure(.launchFailed(let message)):
                presentAlert(L("Formatear con herramienta externa"), detail: message)
            case .success(let output) where output.status != 0:
                let stderr = firstLines(String(decoding: output.stderr, as: UTF8.self), 20)
                presentAlert(L("\(spec.tool) devolvió un error"), detail: stderr)
            case .success(let output):
                applyFormatterOutput(output.stdout, original: original, documentID: documentID, tabs: tabs)
            }
        }
    }

    resolveAndRun(candidates, systemOnly: false, excluding: [], ignoreProjectConfig: false, mayAsk: true)
}

private func applyFormatterOutput(_ data: Data, original: String, documentID: UUID, tabs: TabsViewModel) {
    let editor = tabs.editor
    // Mientras corría el formateador el usuario pudo cambiar de pestaña, editar o bloquear:
    // aplicar la salida pisaría eso.
    guard let document = tabs.activeDocument, document.id == documentID, !document.isLocked,
          currentText(editor) == original else {
        presentAlert(L("Formatear con herramienta externa"),
                     detail: L("El documento cambió mientras se formateaba; no se aplicó el resultado."))
        return
    }
    // Un byte 0 cortaría el reemplazo (se pasa como C string): se rechaza como salida inválida.
    guard !data.contains(0), var formatted = String(data: data, encoding: .utf8),
          !(formatted.isEmpty && !original.isEmpty) else {
        presentAlert(L("Formatear con herramienta externa"), detail: L("El formateador devolvió una salida vacía o inválida."))
        return
    }
    // Los formateadores escriben LF: respetar el fin de línea del documento.
    formatted = formatted.replacingOccurrences(of: "\r\n", with: "\n")
    switch ScintillaView.directCall(editor, message: SCI_GETEOLMODE, wParam: 0, lParam: 0) {
    case 0: formatted = formatted.replacingOccurrences(of: "\n", with: "\r\n")
    case 1: formatted = formatted.replacingOccurrences(of: "\n", with: "\r")
    default: break
    }
    guard formatted != original else { return }

    let caretPos = ScintillaView.directCall(editor, message: SCI_GETCURRENTPOS, wParam: 0, lParam: 0)
    let caretLine = Int(ScintillaView.directCall(editor, message: SCI_LINEFROMPOSITION, wParam: uptr_t(caretPos), lParam: 0))
    let firstLine = firstVisibleDocumentLine(editor)

    _ = ScintillaView.directCall(editor, message: SCI_BEGINUNDOACTION, wParam: 0, lParam: 0)
    _ = ScintillaView.directCall(editor, message: SCI_TARGETWHOLEDOCUMENT, wParam: 0, lParam: 0)
    formatted.withCString { cstr in
        _ = ScintillaView.directCall(editor, message: SCI_REPLACETARGET, wParam: uptr_t(strlen(cstr)),
                                     lParam: sptr_t(bitPattern: UInt(bitPattern: cstr)))
    }
    _ = ScintillaView.directCall(editor, message: SCI_ENDUNDOACTION, wParam: 0, lParam: 0)

    let lineCount = Int(ScintillaView.directCall(editor, message: SCI_GETLINECOUNT, wParam: 0, lParam: 0))
    let targetLine = min(caretLine, max(0, lineCount - 1))
    _ = ScintillaView.directCall(editor, message: SCI_GOTOLINE, wParam: uptr_t(targetLine), lParam: 0)
    let visible = ScintillaView.directCall(editor, message: SCI_VISIBLEFROMDOCLINE,
                                           wParam: uptr_t(min(firstLine, max(0, lineCount - 1))), lParam: 0)
    _ = ScintillaView.directCall(editor, message: SCI_SETFIRSTVISIBLELINE, wParam: uptr_t(max(0, visible)), lParam: 0)
}
