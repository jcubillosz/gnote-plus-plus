import Combine
import XCTest
@testable import NppMacPOC

final class FileTreeTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("gnote-tree-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("sub"), withIntermediateDirectories: true)
        try Data().write(to: dir.appendingPathComponent("a.txt"))
    }

    override func tearDownWithError() throws { try FileManager.default.removeItem(at: dir) }

    func testElListadoSeLeeUnaVezHastaRefrescar() throws {
        let tree = FileTreeViewModel()
        let root = FileNode(url: dir, isDirectory: true)
        XCTAssertEqual(tree.children(of: root).map(\.name), ["a.txt", "sub"])
        try Data().write(to: dir.appendingPathComponent("b.txt"))
        XCTAssertEqual(tree.children(of: root).map(\.name), ["a.txt", "sub"])
        tree.refresh()
        XCTAssertEqual(tree.children(of: root).map(\.name), ["a.txt", "b.txt", "sub"])
    }

    func testUnArchivoNuevoAparecePorElObservador() throws {
        let tree = FileTreeViewModel()
        tree.openFolder(dir)
        let root = try XCTUnwrap(tree.root)
        XCTAssertEqual(tree.children(of: root).count, 2)
        try Data().write(to: dir.appendingPathComponent("b.txt"))
        let seen = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in tree.children(of: root).count == 3 }, object: nil)
        wait(for: [seen], timeout: 20)
    }

    func testQueRefrescaCadaEvento() {
        func effect(_ paths: String...) -> TreeChangeEffect { treeChangeEffect(paths: paths, root: "/p") }
        XCTAssertEqual(effect("/p"), [.listing, .index, .git])
        XCTAssertEqual(effect("/p/src/"), [.listing, .index, .git])
        XCTAssertEqual(effect("/p/.git/refs"), [.git])
        XCTAssertEqual(effect("/p/sub/.git"), [.git])
        XCTAssertEqual(effect("/p/.build/debug"), [])
        XCTAssertEqual(effect("/p/.github/workflows"), [.git])
        // Se ve en el árbol si está desplegada, pero ni git ni el índice la usan.
        XCTAssertEqual(effect("/p/node_modules/x"), [.listing])
        XCTAssertEqual(effect("/p/node_modules/x", "/p/src"), [.listing, .index, .git])
        // Un evento sobre la raíz o un ancestro: puede haber cambiado cualquier cosa.
        XCTAssertEqual(effect("/"), [.listing, .index, .git])
    }

    func testElIndiceEsperaAlPrimerUso() {
        let index = FileIndex()
        index.reindex(root: dir)
        XCTAssertFalse(index.isIndexing)
        XCTAssertEqual(index.root, dir)
        index.activate()
        let done = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in index.paths == ["a.txt"] }, object: nil)
        wait(for: [done], timeout: 20)
    }

    func testLaBarraDeEstadoSoloPublicaCambios() {
        let bar = StatusBarViewModel()
        var published = 0
        let observer = bar.objectWillChange.sink { published += 1 }
        defer { observer.cancel() }
        bar.updateCaret(line: 1, column: 1, selectionCharCount: 0, selectionLineCount: 0)
        XCTAssertEqual(published, 0)
        bar.updateCaret(line: 1, column: 2, selectionCharCount: 0, selectionLineCount: 0)
        XCTAssertEqual(published, 1)
    }
}
