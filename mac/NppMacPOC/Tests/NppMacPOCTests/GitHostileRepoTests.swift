import XCTest
@testable import NppMacPOC

/// Repos preparados para que git ejecute un programa con solo abrirlos. Usan git de verdad: lo que
/// se prueba es que el programa no corre, no qué argumentos arma la app.
final class GitHostileRepoTests: XCTestCase {
    private var dir: URL!
    /// La crea el programa del repo hostil si llega a ejecutarse.
    private var marker: URL { dir.appendingPathComponent("ejecutado") }

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("gnote-git-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: dir)
    }

    @discardableResult
    private func git(_ args: [String], in cwd: URL, env extra: [String: String] = [:]) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.arguments = args
        process.currentDirectoryURL = cwd
        // Sin la configuración del usuario: firmas, hooks o plantillas propias cambiarían el resultado.
        var environment = ["PATH": "/usr/bin:/bin", "HOME": dir.path, "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1",
                           "GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@example.com",
                           "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@example.com"]
        for (key, value) in extra { environment[key] = value }
        process.environment = environment
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private func gitOK(_ args: [String], in cwd: URL) throws -> String {
        let result = try git(args, in: cwd)
        XCTAssertEqual(result.status, 0, "git \(args.joined(separator: " ")): \(result.output)")
        return result.output
    }

    private func makeRepo(_ name: String, files: [String: String]) throws -> URL {
        let repo = dir.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: repo, withIntermediateDirectories: true)
        _ = try gitOK(["init", "-q"], in: repo)
        for (file, text) in files { try Data(text.utf8).write(to: repo.appendingPathComponent(file)) }
        _ = try gitOK(["add", "."], in: repo)
        _ = try gitOK(["commit", "-q", "-m", "x"], in: repo)
        return repo
    }

    /// Repo con un submódulo en `sub/` y un archivo sin rastrear, que sirve de señal de que
    /// `git status` ya terminó.
    private func makeSuperproject() throws -> URL {
        let source = try makeRepo("fuente", files: ["f.txt": "hola\n", ".gitattributes": "f.txt filter=malo\n"])
        let root = try makeRepo("principal", files: ["a.txt": "a\n"])
        _ = try gitOK(["-c", "protocol.file.allow=always", "submodule", "add", "-q", source.path, "sub"], in: root)
        _ = try gitOK(["commit", "-q", "-m", "sub"], in: root)
        try Data("n\n".utf8).write(to: root.appendingPathComponent("nuevo.txt"))
        return root
    }

    private func waitForStatus(of root: URL) -> GitStatusModel {
        let model = GitStatusModel()
        model.setFolder(root)
        let done = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in !model.statuses.isEmpty }, object: nil)
        wait(for: [done], timeout: 20)
        return model
    }

    func testAbrirCarpetaNoEjecutaElFiltroDeUnSubmodulo() throws {
        let root = try makeSuperproject()
        let sub = root.appendingPathComponent("sub")
        _ = try gitOK(["config", "filter.malo.clean", "touch '\(marker.path)'; cat"], in: sub)
        // Mismo tamaño y otra fecha: git tiene que pasar el contenido por el filtro para comparar.
        let file = sub.appendingPathComponent("f.txt")
        try Data("HOLA\n".utf8).write(to: file)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -5000)], ofItemAtPath: file.path)

        let model = waitForStatus(of: root)
        XCTAssertEqual(model.status(for: root.appendingPathComponent("nuevo.txt")), .untracked)
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker.path), "se ejecutó el filtro del submódulo")
    }

    func testSubmoduloEnOtroCommitSigueApareciendoModificado() throws {
        let root = try makeSuperproject()
        let sub = root.appendingPathComponent("sub")
        _ = try gitOK(["commit", "-q", "--allow-empty", "-m", "otro"], in: sub)
        XCTAssertEqual(waitForStatus(of: root).status(for: sub), .modified)
    }

    /// Repo "clon parcial" al que le falta el contenido de `f.txt`: pedirlo haría que git lo
    /// descargue con el comando que indica `uploadpack`.
    private func makePartialClone() throws -> URL {
        let repo = try makeRepo("parcial", files: ["f.txt": "hola\n"])
        let blob = try gitOK(["rev-parse", "HEAD:f.txt"], in: repo)
        try FileManager.default.removeItem(at: repo.appendingPathComponent(".git/objects/\(blob.prefix(2))/\(blob.dropFirst(2))"))
        for (key, value) in [("core.repositoryformatversion", "1"), ("extensions.partialClone", "origin"),
                             ("remote.origin.url", repo.path), ("remote.origin.promisor", "true"),
                             ("remote.origin.uploadpack", "touch '\(marker.path)'; false")] {
            _ = try gitOK(["config", key, value], in: repo)
        }
        return repo
    }

    private func lookup(_ path: String, in repo: URL) -> GitTool.HeadBlob? {
        let done = expectation(description: "blob")
        var blob: GitTool.HeadBlob?
        GitTool.lookupHeadBlob(repo: repo, relativePath: path) { blob = $0; done.fulfill() }
        wait(for: [done], timeout: 20)
        return blob
    }

    func testObjetoFaltanteNoSeDescargaNiPasaPorArchivoNuevo() throws {
        let repo = try makePartialClone()
        let blob = lookup("f.txt", in: repo)
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker.path), "se ejecutó uploadpack")
        guard case .unavailable? = blob else { return XCTFail("esperaba .unavailable, dio \(String(describing: blob))") }
    }

    /// Los git que no conocen GIT_NO_LAZY_FETCH intentan la descarga igual: la corta el protocolo.
    func testSinGitNoLazyFetchTampocoSeEjecuta() throws {
        let repo = try makePartialClone()
        var env = GitTool.environment
        env["GIT_NO_LAZY_FETCH"] = nil
        XCTAssertNotEqual(try git(["show", "HEAD:f.txt"], in: repo, env: env).status, 0)
        XCTAssertFalse(FileManager.default.fileExists(atPath: marker.path), "se ejecutó uploadpack")
    }

    func testContenidoDeHeadYArchivoFueraDeHead() throws {
        let repo = try makeRepo("normal", files: ["f.txt": "hola\n"])
        guard case .blob(let data)? = lookup("f.txt", in: repo) else { return XCTFail("esperaba el contenido") }
        XCTAssertEqual(data, Data("hola\n".utf8))
        guard case .notInHead? = lookup("otro.txt", in: repo) else { return XCTFail("esperaba .notInHead") }
    }
}
