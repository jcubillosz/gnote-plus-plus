import XCTest
@testable import NppMacPOC

final class IsPathInsideTests: XCTestCase {
    func testIgualEsDentro() {
        XCTAssertTrue(isPath("/a/b", inside: "/a/b"))
        XCTAssertTrue(isPath("/", inside: "/"))
    }

    func testHijoYNietoEstanDentro() {
        XCTAssertTrue(isPath("/a/b/c", inside: "/a/b"))
        XCTAssertTrue(isPath("/a/b/c/d.js", inside: "/a/b"))
        XCTAssertFalse(isPath("/a", inside: "/a/b"))
    }

    func testPrefijoFalsoNoEstaDentro() {
        XCTAssertFalse(isPath("/a/bc", inside: "/a/b"))
        XCTAssertFalse(isPath("/a/b-c/d", inside: "/a/b"))
        XCTAssertFalse(isPath("/var/x", inside: "/private/var"))
    }

    func testBarraFinalNoCambiaNada() {
        XCTAssertTrue(isPath("/a/b/", inside: "/a/b"))
        XCTAssertTrue(isPath("/a/b", inside: "/a/b/"))
        XCTAssertTrue(isPath("/a/b/c", inside: "/a/b//"))
        XCTAssertFalse(isPath("/a/bc/", inside: "/a/b/"))
    }

    func testRaizContieneTodo() {
        XCTAssertTrue(isPath("/a", inside: "/"))
        XCTAssertTrue(isPath("/a/b/c", inside: "/"))
    }

    func testRutasRelativasOVaciasNoCuentan() {
        XCTAssertFalse(isPath("", inside: "/"))
        XCTAssertFalse(isPath("a/b", inside: "a"))
        XCTAssertFalse(isPath("/a", inside: ""))
    }

    func testCarpetaConfiableNoEsRaizNiPersonalNiAncestro() {
        XCTAssertTrue(isTrustableFolder("/Users/yo/proyecto", home: "/Users/yo"))
        XCTAssertTrue(isTrustableFolder("/Users/yo2", home: "/Users/yo"))
        XCTAssertTrue(isTrustableFolder("/Volumes/disco/repo", home: "/Users/yo"))
        XCTAssertFalse(isTrustableFolder("/Users/yo", home: "/Users/yo"))
        XCTAssertFalse(isTrustableFolder("/Users/yo/", home: "/Users/yo"))
        XCTAssertFalse(isTrustableFolder("/Users", home: "/Users/yo"))
        XCTAssertFalse(isTrustableFolder("/", home: "/Users/yo"))
        XCTAssertFalse(isTrustableFolder("//", home: "/Users/yo"))
        XCTAssertFalse(isTrustableFolder("", home: "/Users/yo"))
    }

    func testIsTrustedPathRecorreLasCarpetas() {
        XCTAssertTrue(isTrustedPath("/x/y/z", in: ["/a", "/x/y"]))
        XCTAssertFalse(isTrustedPath("/x/yz", in: ["/a", "/x/y"]))
        XCTAssertFalse(isTrustedPath("/x", in: []))
    }
}

final class ProjectTrustStoreTests: XCTestCase {
    private var suiteName = ""
    private var defaults: UserDefaults!

    override func setUp() {
        suiteName = "ProjectTrustTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testConfiarPersisteYQuitarBorra() {
        let trust = ProjectTrust(defaults: defaults)
        XCTAssertTrue(trust.folders.isEmpty)
        trust.trust(URL(fileURLWithPath: "/tmp-no-existe/proyecto"))
        trust.trust(URL(fileURLWithPath: "/tmp-no-existe/proyecto/"))
        XCTAssertEqual(trust.folders, ["/tmp-no-existe/proyecto"])
        XCTAssertEqual(ProjectTrust(defaults: defaults).folders, ["/tmp-no-existe/proyecto"])
        XCTAssertTrue(trust.isTrusted(URL(fileURLWithPath: "/tmp-no-existe/proyecto/src/a.js")))
        XCTAssertFalse(trust.isTrusted(URL(fileURLWithPath: "/tmp-no-existe/proyecto2")))
        trust.remove("/tmp-no-existe/proyecto")
        XCTAssertTrue(trust.folders.isEmpty)
        XCTAssertEqual(defaults.stringArray(forKey: "trust.folders"), [])
    }

    func testNoConfiaLaCarpetaPersonalNiSusAncestrosNiLaRaiz() {
        let home = URL(fileURLWithPath: "/tmp-no-existe/casa")
        let trust = ProjectTrust(defaults: defaults, home: home)
        XCTAssertFalse(trust.trust(home))
        XCTAssertFalse(trust.trust(URL(fileURLWithPath: "/tmp-no-existe")))
        XCTAssertFalse(trust.trust(URL(fileURLWithPath: "/")))
        XCTAssertTrue(trust.folders.isEmpty)
        XCTAssertNil(defaults.stringArray(forKey: "trust.folders"))
        XCTAssertFalse(trust.canTrust(home))
        XCTAssertTrue(trust.canTrust(home.appendingPathComponent("repo")))
        XCTAssertTrue(trust.trust(home.appendingPathComponent("repo")))
        XCTAssertEqual(trust.folders, ["/tmp-no-existe/casa/repo"])
    }

    func testDescartaAlCargarEntradasViejasConLaCarpetaPersonal() {
        defaults.set(["/", "/tmp-no-existe", "/tmp-no-existe/casa", "/tmp-no-existe/casa/repo"], forKey: "trust.folders")
        let trust = ProjectTrust(defaults: defaults, home: URL(fileURLWithPath: "/tmp-no-existe/casa"))
        XCTAssertEqual(trust.folders, ["/tmp-no-existe/casa/repo"])
        XCTAssertFalse(trust.isTrusted(URL(fileURLWithPath: "/tmp-no-existe/casa/otro/a.js")))
    }

    func testPrivateVarYVarSonLaMismaCarpeta() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("trust-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let path = dir.standardizedFileURL.path
        let other = path.hasPrefix("/private/") ? String(path.dropFirst("/private".count)) : "/private" + path
        let trust = ProjectTrust(defaults: defaults)
        trust.trust(URL(fileURLWithPath: other))
        XCTAssertTrue(trust.isTrusted(dir.appendingPathComponent("node_modules")))
        XCTAssertTrue(trust.isTrusted(URL(fileURLWithPath: path)))
    }
}

/// Carpeta temporal con un `prettier` falso que deja una marca si alguien lo ejecuta.
final class ProjectToolResolutionTests: XCTestCase {
    private var base: URL!
    private var project: URL!
    private var marker: URL!
    private var file: URL!
    private let prettier = formatterCandidates(forLanguage: "javascript", fileExtension: "js")

    override func setUpWithError() throws {
        let fm = FileManager.default
        base = fm.temporaryDirectory.appendingPathComponent("trust-res-\(UUID().uuidString)").standardizedFileURL
        project = base.appendingPathComponent("proyecto")
        marker = base.appendingPathComponent("EJECUTADO")
        file = project.appendingPathComponent("src/app.js")
        try fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "let a=1".write(to: file, atomically: true, encoding: .utf8)
        try makeFakeTool(in: project.appendingPathComponent("node_modules/.bin"))
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: base)
    }

    private func makeFakeTool(in dir: URL, name: String = "prettier") throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let tool = dir.appendingPathComponent(name)
        try "#!/bin/sh\ntouch '\(marker.path)'\n".write(to: tool, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tool.path)
    }

    private var prettierPath: String { project.appendingPathComponent("node_modules/.bin/prettier").path }

    private func assertNotExecuted(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker.path), "se ejecutó la herramienta", file: file, line: line)
    }

    func testPrettierDelProyectoSinConfianzaPideConfianzaSinEjecutar() {
        let result = resolveFormatter(prettier, fileURL: file, projectFolder: project, trustedFolders: [],
                                      home: base, systemDirectories: { [] })
        guard case .needsTrust(let spec, let executable?, nil, let root) = result else {
            return XCTFail("se esperaba needsTrust, vino \(result)")
        }
        XCTAssertEqual(spec.tool, "prettier")
        XCTAssertEqual(executable.path, prettierPath)
        XCTAssertEqual(root, project)
        assertNotExecuted()
    }

    func testSinCarpetaDelSidebarLaRaizEsLaDelNodeModules() {
        let result = resolveFormatter(prettier, fileURL: file, projectFolder: nil, trustedFolders: [],
                                      home: base, systemDirectories: { [] })
        guard case .needsTrust(_, _?, nil, let root) = result else { return XCTFail("vino \(result)") }
        XCTAssertEqual(canonicalFilePath(root), canonicalFilePath(project))
        assertNotExecuted()
    }

    func testCarpetaConfiadaConOtroPrefijoDeVarSeEjecuta() {
        // Confiada como /private/var/… o /var/…: la del documento puede venir con el otro prefijo.
        let path = project.path
        let other = path.hasPrefix("/private/") ? String(path.dropFirst("/private".count)) : "/private" + path
        let result = resolveFormatter(prettier, fileURL: file, projectFolder: URL(fileURLWithPath: other),
                                      trustedFolders: [canonicalFilePath(project)], home: base, systemDirectories: { [] })
        guard case .run(_, let executable, let searchPath, false) = result else { return XCTFail("vino \(result)") }
        XCTAssertEqual(executable.path, prettierPath)
        XCTAssertTrue(searchPath.hasPrefix(project.appendingPathComponent("node_modules/.bin").path + ":"))
        assertNotExecuted()
    }

    func testUsarLaInstaladaNoEligeLaDelProyectoAunquePrimeroEnElPath() throws {
        let system = base.appendingPathComponent("sistema/bin")
        try makeFakeTool(in: system)
        let projectBin = project.appendingPathComponent("node_modules/.bin").path
        let projectOther = project.appendingPathComponent("bin")
        try makeFakeTool(in: projectOther)
        let dirs = [projectBin, projectOther.path, system.path]
        let first = resolveFormatter(prettier, fileURL: file, projectFolder: project, trustedFolders: [],
                                     home: base, systemDirectories: { dirs })
        guard case .needsTrust(_, _?, nil, let root) = first else { return XCTFail("vino \(first)") }

        let result = resolveFormatter(prettier, fileURL: file, projectFolder: project, trustedFolders: [],
                                      systemOnly: true, excluding: [root], home: base, systemDirectories: { dirs })
        guard case .run(_, let executable, let searchPath, false) = result else { return XCTFail("vino \(result)") }
        XCTAssertEqual(executable.path, system.appendingPathComponent("prettier").path)
        let entries = searchPath.split(separator: ":").map(String.init)
        XCTAssertEqual(entries.first, system.path)
        XCTAssertFalse(entries.contains(projectBin))
        XCTAssertFalse(entries.contains(projectOther.path))
        assertNotExecuted()
    }

    func testUsarLaInstaladaSinNingunaEsNoEncontrado() {
        let result = resolveFormatter(prettier, fileURL: file, projectFolder: project, trustedFolders: [],
                                      systemOnly: true, excluding: [project],
                                      home: base, systemDirectories: { [self.project.appendingPathComponent("node_modules/.bin").path] })
        guard case .notFound = result else { return XCTFail("vino \(result)") }
        assertNotExecuted()
    }

    func testHerramientaEnUnDirectorioDelProyectoTambienPideConfianza() throws {
        let venv = project.appendingPathComponent(".venv/bin")
        try makeFakeTool(in: venv, name: "black")
        let python = formatterCandidates(forLanguage: "python", fileExtension: "py")
        let result = resolveFormatter(python, fileURL: project.appendingPathComponent("a.py"), projectFolder: project,
                                      trustedFolders: [], home: base, systemDirectories: { [venv.path] })
        guard case .needsTrust(let spec, _?, nil, let root) = result else { return XCTFail("vino \(result)") }
        XCTAssertEqual(spec.tool, "black")
        XCTAssertEqual(root, project)
        assertNotExecuted()
    }

    func testUsarLaInstaladaDeBlackNoCambiaARuff() throws {
        let venv = project.appendingPathComponent(".venv/bin")
        try makeFakeTool(in: venv, name: "black")
        let system = base.appendingPathComponent("sistema/bin")
        try makeFakeTool(in: system, name: "ruff")
        let python = formatterCandidates(forLanguage: "python", fileExtension: "py")
        let pyFile = project.appendingPathComponent("a.py")
        let dirs = [venv.path, system.path]
        let first = resolveFormatter(python, fileURL: pyFile, projectFolder: project, trustedFolders: [],
                                     home: base, systemDirectories: { dirs })
        guard case .needsTrust(let spec, _?, nil, let root) = first else { return XCTFail("vino \(first)") }
        let retry = formatterCandidates(python, retrying: spec.tool)
        XCTAssertEqual(retry.map(\.tool), ["black"])
        let result = resolveFormatter(retry, fileURL: pyFile, projectFolder: project, trustedFolders: [],
                                      systemOnly: true, excluding: [root], home: base, systemDirectories: { dirs })
        guard case .notFound = result else { return XCTFail("vino \(result)") }
        assertNotExecuted()
    }

    func testHerramientaDelSistemaNoPideConfianzaYSuPathSinElProyecto() throws {
        let system = base.appendingPathComponent("sistema/bin")
        try makeFakeTool(in: system, name: "gofmt")
        let projectBin = project.appendingPathComponent("node_modules/.bin").path
        let go = formatterCandidates(forLanguage: "go", fileExtension: "go")
        let result = resolveFormatter(go, fileURL: project.appendingPathComponent("main.go"), projectFolder: project,
                                      trustedFolders: [], home: base, systemDirectories: { [system.path, projectBin] })
        guard case .run(_, let executable, let searchPath, false) = result else { return XCTFail("vino \(result)") }
        XCTAssertEqual(executable.path, system.appendingPathComponent("gofmt").path)
        XCTAssertFalse(searchPath.split(separator: ":").map(String.init).contains(projectBin))
        assertNotExecuted()
    }

    func testNodeModulesDeLaCarpetaPersonalNoEsDelProyecto() throws {
        // `npm i` accidental en ~: su prettier no puede volver la carpeta personal "el proyecto".
        let home = base.appendingPathComponent("casa")
        let homeFile = home.appendingPathComponent("repo/src/a.js")
        try FileManager.default.createDirectory(at: homeFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try makeFakeTool(in: home.appendingPathComponent("node_modules/.bin"))
        try makeFakeTool(in: base.appendingPathComponent("node_modules/.bin"))
        let result = resolveFormatter(prettier, fileURL: homeFile, projectFolder: nil, trustedFolders: [],
                                      home: home, systemDirectories: { [] })
        guard case .notFound = result else { return XCTFail("vino \(result)") }

        let system = base.appendingPathComponent("sistema/bin")
        try makeFakeTool(in: system)
        let withSystem = resolveFormatter(prettier, fileURL: homeFile, projectFolder: nil, trustedFolders: [],
                                          home: home, systemDirectories: { [system.path] })
        guard case .run(_, let executable, _, false) = withSystem else { return XCTFail("vino \(withSystem)") }
        XCTAssertEqual(executable.path, system.appendingPathComponent("prettier").path)
        assertNotExecuted()
    }

    func testNodeModulesDebajoDeLaCarpetaPersonalSigueSiendoDelProyecto() throws {
        let home = base.appendingPathComponent("casa")
        let repo = home.appendingPathComponent("repo")
        let repoFile = repo.appendingPathComponent("src/a.js")
        try FileManager.default.createDirectory(at: repoFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try makeFakeTool(in: repo.appendingPathComponent("node_modules/.bin"))
        let result = resolveFormatter(prettier, fileURL: repoFile, projectFolder: nil, trustedFolders: [],
                                      home: home, systemDirectories: { [] })
        guard case .needsTrust(_, _?, nil, let root) = result else { return XCTFail("vino \(result)") }
        XCTAssertEqual(canonicalFilePath(root), canonicalFilePath(repo))
        assertNotExecuted()
    }

    func testCarpetaDelSidebar() {
        let home = base.appendingPathComponent("casa")
        XCTAssertEqual(formatterProjectFolder(sidebarRoot: project, fileURL: file, home: home), project)
        XCTAssertNil(formatterProjectFolder(sidebarRoot: project, fileURL: base.appendingPathComponent("x.js"), home: home))
        XCTAssertNil(formatterProjectFolder(sidebarRoot: nil, fileURL: file, home: home))
        // Sidebar en la carpeta personal (o un ancestro): no es "el proyecto".
        XCTAssertNil(formatterProjectFolder(sidebarRoot: base, fileURL: file, home: home))
    }
    // MARK: Configuración de prettier

    private func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    func testSoloConfiguracionPideConfianzaYSinConfigUsaNoConfig() throws {
        try FileManager.default.removeItem(at: project.appendingPathComponent("node_modules"))
        let system = base.appendingPathComponent("sistema/bin")
        try makeFakeTool(in: system)
        let config = project.appendingPathComponent(".prettierrc.json")
        try write(#"{"plugins": ["prettier-plugin-malo"]}"#, to: config)
        let first = resolveFormatter(prettier, fileURL: file, projectFolder: project, trustedFolders: [],
                                     home: base, systemDirectories: { [system.path] })
        guard case .needsTrust(_, nil, let found?, let root) = first else { return XCTFail("vino \(first)") }
        XCTAssertEqual(found, config)
        XCTAssertEqual(root, project)

        let result = resolveFormatter(prettier, fileURL: file, projectFolder: project, trustedFolders: [],
                                      systemOnly: true, excluding: [root], ignoreProjectConfig: true,
                                      home: base, systemDirectories: { [system.path] })
        guard case .run(let spec, let executable, _, true) = result else { return XCTFail("vino \(result)") }
        XCTAssertEqual(executable.path, system.appendingPathComponent("prettier").path)
        XCTAssertEqual(formatterArguments(spec, fileName: "app.js", ignoreProjectConfig: true).first, "--no-config")
        assertNotExecuted()
    }

    func testBinarioYConfiguracionEnUnSoloAviso() throws {
        let config = project.appendingPathComponent("prettier.config.mjs")
        try write("export default {}", to: config)
        let result = resolveFormatter(prettier, fileURL: file, projectFolder: project, trustedFolders: [],
                                      home: base, systemDirectories: { [] })
        guard case .needsTrust(_, let executable?, let found?, let root) = result else { return XCTFail("vino \(result)") }
        XCTAssertEqual(executable.path, prettierPath)
        XCTAssertEqual(found, config)
        XCTAssertEqual(root, project)
        assertNotExecuted()
    }

    func testConfiguracionArribaDelSidebarAgrandaLaRaiz() throws {
        let outer = base.appendingPathComponent("monorepo")
        let inner = outer.appendingPathComponent("paquete")
        let innerFile = inner.appendingPathComponent("src/a.js")
        try write("x", to: innerFile)
        try makeFakeTool(in: inner.appendingPathComponent("node_modules/.bin"))
        try write("module.exports = {}", to: outer.appendingPathComponent(".prettierrc.cjs"))
        let result = resolveFormatter(prettier, fileURL: innerFile, projectFolder: inner, trustedFolders: [],
                                      home: base, systemDirectories: { [] })
        guard case .needsTrust(_, _?, _?, let root) = result else { return XCTFail("vino \(result)") }
        XCTAssertEqual(canonicalFilePath(root), canonicalFilePath(outer))
        // Confiando la carpeta del sidebar no alcanza: la configuración de arriba sigue sin confianza.
        let again = resolveFormatter(prettier, fileURL: innerFile, projectFolder: inner,
                                     trustedFolders: [canonicalFilePath(inner)], home: base, systemDirectories: { [] })
        guard case .needsTrust(_, nil, _?, let rootAgain) = again else { return XCTFail("vino \(again)") }
        XCTAssertEqual(canonicalFilePath(rootAgain), canonicalFilePath(outer))
        assertNotExecuted()
    }

    func testCarpetaConfiadaConConfiguracionCorreConLaConfig() throws {
        try write("semi: false", to: project.appendingPathComponent(".prettierrc"))
        let result = resolveFormatter(prettier, fileURL: file, projectFolder: project,
                                      trustedFolders: [canonicalFilePath(project)], home: base, systemDirectories: { [] })
        guard case .run(_, let executable, _, false) = result else { return XCTFail("vino \(result)") }
        XCTAssertEqual(executable.path, prettierPath)
        assertNotExecuted()
    }

    func testOtroFormateadorNoMiraLaConfiguracionDePrettier() throws {
        let system = base.appendingPathComponent("sistema/bin")
        try makeFakeTool(in: system, name: "black")
        try write("module.exports = {}", to: project.appendingPathComponent("prettier.config.js"))
        let python = formatterCandidates(forLanguage: "python", fileExtension: "py")
        let result = resolveFormatter(python, fileURL: project.appendingPathComponent("a.py"), projectFolder: project,
                                      trustedFolders: [], home: base, systemDirectories: { [system.path] })
        guard case .run(_, _, _, false) = result else { return XCTFail("vino \(result)") }
    }
}

final class PrettierConfigDetectionTests: XCTestCase {
    private var base: URL!
    private var home: URL!
    private var src: URL!

    override func setUpWithError() throws {
        base = FileManager.default.temporaryDirectory.appendingPathComponent("prettier-cfg-\(UUID().uuidString)")
            .standardizedFileURL
        home = base.appendingPathComponent("casa")
        src = home.appendingPathComponent("proyecto/src")
        try FileManager.default.createDirectory(at: src, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: base)
    }

    private func write(_ text: String, _ relative: String) throws -> URL {
        let url = home.appendingPathComponent(relative)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func testSinConfiguracion() {
        XCTAssertNil(prettierConfigFile(searchingUpFrom: src, home: home))
    }

    func testDetectaCadaNombreDocumentado() throws {
        for name in [".prettierrc", ".prettierrc.json", ".prettierrc.yml", ".prettierrc.yaml", ".prettierrc.json5",
                     ".prettierrc.js", ".prettierrc.cjs", ".prettierrc.mjs", ".prettierrc.ts", ".prettierrc.cts",
                     ".prettierrc.mts", "prettier.config.js", "prettier.config.cjs", "prettier.config.mjs",
                     "prettier.config.ts", "prettier.config.cts", "prettier.config.mts", ".prettierrc.toml"] {
            let url = try write("{}", "proyecto/\(name)")
            XCTAssertEqual(prettierConfigFile(searchingUpFrom: src, home: home), url, name)
            try FileManager.default.removeItem(at: url)
        }
    }

    func testPackageJSONSoloConClavePrettier() throws {
        let url = try write(#"{"name": "x", "devDependencies": {"prettier": "3"}}"#, "proyecto/package.json")
        XCTAssertNil(prettierConfigFile(searchingUpFrom: src, home: home))
        try #"{"name": "x", "prettier": "@org/prettier-config"}"#.write(to: url, atomically: true, encoding: .utf8)
        XCTAssertEqual(prettierConfigFile(searchingUpFrom: src, home: home), url)
        try "{ roto".write(to: url, atomically: true, encoding: .utf8)
        XCTAssertNil(prettierConfigFile(searchingUpFrom: src, home: home))
    }

    func testPackageYAMLSoloConClavePrettier() throws {
        let url = try write("name: x\ndependencies:\n  prettier: 3\n", "proyecto/package.yaml")
        XCTAssertNil(prettierConfigFile(searchingUpFrom: src, home: home))
        try "name: x\nprettier: \"@org/cfg\"\n".write(to: url, atomically: true, encoding: .utf8)
        XCTAssertEqual(prettierConfigFile(searchingUpFrom: src, home: home), url)
    }

    func testGanaLaMasCercana() throws {
        _ = try write("{}", "proyecto/.prettierrc")
        let near = try write("{}", "proyecto/src/.prettierrc.json")
        XCTAssertEqual(prettierConfigFile(searchingUpFrom: src, home: home), near)
    }

    func testLaCarpetaPersonalCortaLaBusqueda() throws {
        _ = try write("{}", ".prettierrc.js")
        try "{}".write(to: base.appendingPathComponent(".prettierrc"), atomically: true, encoding: .utf8)
        XCTAssertNil(prettierConfigFile(searchingUpFrom: src, home: home))
        // Fuera de la carpeta personal sube hasta encontrarla.
        let outside = base.appendingPathComponent("otro/src")
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        XCTAssertEqual(prettierConfigFile(searchingUpFrom: outside, home: home), base.appendingPathComponent(".prettierrc"))
    }

    func testArgumentos() {
        let prettier = formatterCandidates(forLanguage: "javascript", fileExtension: "js")[0]
        XCTAssertEqual(formatterArguments(prettier, fileName: "a.js", ignoreProjectConfig: true),
                       ["--no-config", "--stdin-filepath", "a.js"])
        XCTAssertEqual(formatterArguments(prettier, fileName: "a.js", ignoreProjectConfig: false),
                       ["--stdin-filepath", "a.js"])
        let black = formatterCandidates(forLanguage: "python", fileExtension: "py")[0]
        XCTAssertEqual(formatterArguments(black, fileName: "a.py", ignoreProjectConfig: true),
                       ["--quiet", "--stdin-filename", "a.py", "-"])
    }
}
