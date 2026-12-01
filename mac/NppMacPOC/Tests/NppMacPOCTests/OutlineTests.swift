import XCTest
@testable import NppMacPOC

final class OutlineTests: XCTestCase {
    private func item(_ level: Int, _ title: String, _ line: Int) -> OutlineItem {
        OutlineItem(level: level, title: title, line: line)
    }

    func testClavesSobrevivenACorrimientoDeLineas() {
        let a = outlineFoldKeys([item(1, "A", 0), item(2, "B", 3)])
        let b = outlineFoldKeys([item(1, "A", 10), item(2, "B", 13)])
        XCTAssertEqual(a, b)
        XCTAssertEqual(a, ["1|A|0", "2|B|0"])
    }

    func testClavesDuplicadasSeNumeran() {
        XCTAssertEqual(outlineFoldKeys([item(2, "Uso", 0), item(2, "Uso", 5), item(3, "Uso", 6), item(2, "Uso", 9)]),
                       ["2|Uso|0", "2|Uso|1", "3|Uso|0", "2|Uso|2"])
        XCTAssertEqual(outlineFoldKeys([]), [])
        XCTAssertEqual(outlineFoldKeys([item(1, "Título ñ|x", 0)]), ["1|Título ñ|x|0"])
    }

    private var tree: [OutlineItem] {
        [item(1, "A", 0), item(2, "A1", 1), item(3, "A1a", 2), item(2, "A2", 3), item(1, "B", 4), item(2, "B1", 5)]
    }

    func testSinPlegarTodoVisibleYHijos() {
        let r = outlineVisibleRows(tree, collapsed: [], maxLevel: nil)
        XCTAssertEqual(r.visible, [0, 1, 2, 3, 4, 5])
        XCTAssertEqual(r.hasChildren, [true, true, false, false, true, false])
    }

    func testPlegarOcultaDescendientesHastaElMismoNivel() {
        XCTAssertEqual(outlineVisibleRows(tree, collapsed: ["1|A|0"], maxLevel: nil).visible, [0, 4, 5])
        XCTAssertEqual(outlineVisibleRows(tree, collapsed: ["2|A1|0"], maxLevel: nil).visible, [0, 1, 3, 4, 5])
        // Plegar una hoja no oculta nada.
        XCTAssertEqual(outlineVisibleRows(tree, collapsed: ["2|A2|0"], maxLevel: nil).visible, [0, 1, 2, 3, 4, 5])
    }

    func testNivelMaximo() {
        XCTAssertEqual(outlineVisibleRows(tree, collapsed: [], maxLevel: 1).visible, [0, 4])
        XCTAssertEqual(outlineVisibleRows(tree, collapsed: ["2|A1|0"], maxLevel: 2).visible, [0, 1, 3, 4, 5])
        XCTAssertEqual(outlineVisibleRows([], collapsed: [], maxLevel: 1).visible, [])
    }

    func testNivelesSaltados() {
        // De nivel 1 a 3 sin 2: el 3 es hijo del 1.
        let items = [item(1, "A", 0), item(3, "x", 1), item(1, "B", 2)]
        let r = outlineVisibleRows(items, collapsed: ["1|A|0"], maxLevel: nil)
        XCTAssertEqual(r.visible, [0, 2])
        XCTAssertEqual(r.hasChildren, [true, false, false])
    }
}
