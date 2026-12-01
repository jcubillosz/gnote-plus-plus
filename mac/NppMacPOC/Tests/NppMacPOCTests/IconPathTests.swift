import CoreGraphics
import XCTest
@testable import NppMacPOC

final class IconPathTests: XCTestCase {
    private func box(_ d: String) throws -> CGRect { try parseSVGPath(d).boundingBox }

    func testAbsolutoConCierre() throws {
        XCTAssertEqual(try box("M0 0L10 0L10 10Z"), CGRect(x: 0, y: 0, width: 10, height: 10))
    }

    func testRelativoYParesImplicitos() throws {
        // Tras "l" el segundo par es otro "l" implícito; tras "m" los pares extra son "l".
        XCTAssertEqual(try box("m1 1l2 0 0 2z"), CGRect(x: 1, y: 1, width: 2, height: 2))
        XCTAssertEqual(try box("M1 1 3 1 3 3"), CGRect(x: 1, y: 1, width: 2, height: 2))
    }

    func testHorizontalVertical() throws {
        XCTAssertEqual(try box("M0 0H5V7"), CGRect(x: 0, y: 0, width: 5, height: 7))
        XCTAssertEqual(try box("M2 2h3v-1"), CGRect(x: 2, y: 1, width: 3, height: 1))
    }

    func testNumerosPegadosYExponente() throws {
        // "1-2.5.5 3" = 1, -2.5, .5, 3.
        XCTAssertEqual(try box("M1-2.5.5 3"), CGRect(x: 0.5, y: -2.5, width: 0.5, height: 5.5))
        XCTAssertEqual(try box("M1e1,0L0,0"), CGRect(x: 0, y: 0, width: 10, height: 0))
        XCTAssertEqual(try box("M0 0L1E-1 2"), CGRect(x: 0, y: 0, width: 0.1, height: 2))
    }

    func testSYTReflejanElControlAnterior() throws {
        // S tras C refleja (10,10) sobre (10,0) → (10,-10); boundingBox incluye controles.
        XCTAssertEqual(try box("M0 0C0 10 10 10 10 0S20 0 20 0").minY, -10)
        // S tras L: el primer control es el punto actual.
        XCTAssertEqual(try box("M0 0L10 0S20 0 20 0").minY, 0)
        XCTAssertEqual(try box("M0 0Q5 10 10 0T20 0").minY, -10)
    }

    func testErrores() {
        XCTAssertThrowsError(try parseSVGPath("M0 0A1 1 0 0 1 2 2")) { XCTAssertEqual($0 as? IconPathError, .unsupported("A")) }
        XCTAssertThrowsError(try parseSVGPath("10 10")) { XCTAssertEqual($0 as? IconPathError, .malformed("número sin comando")) }
        XCTAssertThrowsError(try parseSVGPath("M0 0L1 1Z 2 2")) { XCTAssertEqual($0 as? IconPathError, .malformed("número tras Z")) }
        XCTAssertThrowsError(try parseSVGPath("M0"))
        XCTAssertThrowsError(try parseSVGPath("M0 0X1 1")) { XCTAssertEqual($0 as? IconPathError, .unsupported("X")) }
    }

    func testVacioEsCaminoVacio() throws {
        XCTAssertTrue(try parseSVGPath("").isEmpty)
        XCTAssertTrue(try parseSVGPath(" ,\n\t").isEmpty)
    }

    func testLoadIconValidoYEvenOdd() throws {
        let plain = try loadIcon(svg: #"<svg viewBox="0 0 24 24"><path d="M0 0L24 24"/></svg>"#)
        XCTAssertFalse(plain.evenOdd)
        XCTAssertEqual(plain.path.boundingBox, CGRect(x: 0, y: 0, width: 24, height: 24))
        let eo = try loadIcon(svg: #"<svg viewBox="0,0,24,24"><path d="M0 0L1 1"/><path fill-rule="evenodd" d="M5 5L6 6"/></svg>"#)
        XCTAssertTrue(eo.evenOdd)
        XCTAssertEqual(eo.path.boundingBox, CGRect(x: 0, y: 0, width: 6, height: 6))
    }

    func testLoadIconErrores() {
        XCTAssertThrowsError(try loadIcon(svg: #"<svg viewBox="0 0 16 16"><path d="M0 0L1 1"/></svg>"#))
        XCTAssertThrowsError(try loadIcon(svg: #"<svg viewBox="0 0 24 24"></svg>"#))
        // "d" dentro de "id" no es el atributo d.
        XCTAssertThrowsError(try loadIcon(svg: #"<svg viewBox="0 0 24 24"><path id="M0 0L1 1"/></svg>"#))
        XCTAssertNoThrow(try loadIcon(svg: #"<svg viewBox="0 0 24 24"><path id="x" d="M0 0L1 1"/></svg>"#))
    }

    func testTodosLosIconosDelRepoCargan() throws {
        let icons = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/NppMacPOC/Resources/icons")
        let files = FileManager.default.enumerator(at: icons, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "svg" } ?? []
        XCTAssertFalse(files.isEmpty)
        for file in files {
            let svg = try String(contentsOf: file, encoding: .utf8)
            XCTAssertNoThrow(try loadIcon(svg: svg), file.lastPathComponent)
        }
    }
}
