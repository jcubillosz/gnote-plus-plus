import XCTest
@testable import NppMacPOC

final class DiffAndCompareTests: XCTestCase {
    private func lines(_ s: String) -> [Substring] { gitLines(s) }

    // MARK: gitLines

    func testGitLinesSaltos() {
        XCTAssertEqual(gitLines(""), [""])
        XCTAssertEqual(gitLines("a\nb"), ["a", "b"])
        XCTAssertEqual(gitLines("a\r\nb\r"), ["a", "b", ""])
        XCTAssertEqual(gitLines("a\rb\n"), ["a", "b", ""])
        XCTAssertEqual(gitLines("ñ\r\n😀"), ["ñ", "😀"])
    }

    // MARK: diffHunks / diffLines

    func testSinCambios() {
        XCTAssertEqual(diffHunks(old: lines("a\nb"), new: lines("a\nb")), [])
        XCTAssertEqual(diffLines(old: lines(""), new: lines("")), [])
    }

    func testInsercionBorradoYModificacion() {
        XCTAssertEqual(diffHunks(old: lines("a\nc"), new: lines("a\nb\nc")), [DiffHunk(oldRange: 1..<1, newRange: 1..<2)])
        XCTAssertEqual(diffLines(old: lines("a\nc"), new: lines("a\nb\nc")), [.added(1..<2)])
        XCTAssertEqual(diffLines(old: lines("a\nb\nc"), new: lines("a\nc")), [.deleted(atLine: 1)])
        XCTAssertEqual(diffLines(old: lines("a\nb\nc"), new: lines("a\nX\nY\nc")), [.modified(1..<2), .added(2..<3)])
    }

    func testBorradoAlFinalApuntaAlFinal() {
        let new = lines("a\nb")
        XCTAssertEqual(diffLines(old: lines("a\nb\nc\nd"), new: new), [.deleted(atLine: 2)])
    }

    func testVariosHunks() {
        let hunks = diffHunks(old: lines("1\n2\n3\n4\n5"), new: lines("1\nX\n3\n4\n5\n6"))
        XCTAssertEqual(hunks, [DiffHunk(oldRange: 1..<2, newRange: 1..<2), DiffHunk(oldRange: 5..<5, newRange: 5..<6)])
        XCTAssertEqual(lineChanges(hunks), [.modified(1..<2), .added(5..<6)])
    }

    func testCRLFContraLFNoDiffiere() {
        XCTAssertEqual(diffHunks(old: lines("a\r\nb\r\n"), new: lines("a\nb\n")), [])
    }

    func testDistanciaExcesivaUnSoloHunk() {
        let old = (0..<2001).map { Substring("a\($0)") }
        let new = (0..<2001).map { Substring("b\($0)") }
        XCTAssertEqual(diffHunks(old: [Substring("p")] + old + [Substring("s")], new: [Substring("p")] + new + [Substring("s")]),
                       [DiffHunk(oldRange: 1..<2002, newRange: 1..<2002)])
    }

    // MARK: lado a lado

    func testLadoALadoFilas() {
        let m = buildSideBySide(old: lines("a\nb\nc\nd"), new: lines("a\nB\nd\ne"))
        XCTAssertEqual(m.rows, [CompareRow(left: 0, right: 0, kind: .equal),
                                CompareRow(left: 1, right: 1, kind: .modified),
                                CompareRow(left: 2, right: nil, kind: .deleted),
                                CompareRow(left: 3, right: 2, kind: .equal),
                                CompareRow(left: nil, right: 3, kind: .added)])
        XCTAssertEqual(m.hunks, [1..<3, 4..<5])
    }

    func testLadoALadoIdenticoYVacio() {
        XCTAssertEqual(buildSideBySide(old: lines("x\ny"), new: lines("x\ny")).hunks, [])
        let fromEmpty = buildSideBySide(old: lines(""), new: lines("a\nb"))
        XCTAssertEqual(fromEmpty.rows.map(\.kind), [.modified, .added])
    }

    func testIntraLinea() throws {
        XCTAssertNil(intraLineRanges("igual", "igual"))
        let r = try XCTUnwrap(intraLineRanges("hola mundo", "hola mando"))
        XCTAssertEqual(r.left, 6..<7)
        XCTAssertEqual(r.right, 6..<7)
        // "ñ" (C3 B1) y "ò" (C3 B2) comparten el primer byte: el corte no puede quedar en medio.
        let u = try XCTUnwrap(intraLineRanges("año", "aòo"))
        XCTAssertEqual(u.left, 1..<3)
        XCTAssertEqual(u.right, 1..<3)
        let ins = try XCTUnwrap(intraLineRanges("ab", "aXb"))
        XCTAssertEqual(ins.left, 1..<1)
        XCTAssertEqual(ins.right, 1..<2)
        XCTAssertNil(intraLineRanges(Substring(String(repeating: "a", count: 2001)), "b"))
    }

    func testHunkQueContieneLinea() {
        let hunks = [DiffHunk(oldRange: 2..<3, newRange: 2..<2), DiffHunk(oldRange: 5..<6, newRange: 4..<6)]
        XCTAssertEqual(hunk(containing: 1, in: hunks), hunks[0])
        XCTAssertEqual(hunk(containing: 2, in: hunks), hunks[0])
        XCTAssertEqual(hunk(containing: 5, in: hunks), hunks[1])
        XCTAssertNil(hunk(containing: 3, in: hunks))
    }

    func testMapearLineaABase() {
        // old: a b c d ; new: a X c d e  (b→X modificada, e agregada)
        let hunks = diffHunks(old: lines("a\nb\nc\nd"), new: lines("a\nX\nc\nd\ne"))
        XCTAssertEqual(mapLineToBase(0, hunks: hunks), 0)
        XCTAssertNil(mapLineToBase(1, hunks: hunks))
        XCTAssertEqual(mapLineToBase(3, hunks: hunks), 3)
        XCTAssertNil(mapLineToBase(4, hunks: hunks))
        // Con una línea borrada antes, las siguientes se corren uno.
        let del = diffHunks(old: lines("a\nb\nc"), new: lines("a\nc"))
        XCTAssertEqual(mapLineToBase(1, hunks: del), 2)
    }

    func testLadoAlineadoConHuecos() {
        let old = lines("a\nb"), new = lines("a")
        let m = buildSideBySide(old: old, new: new)
        let right = alignedSide(m.rows, lines: new, left: false)
        XCTAssertEqual(right.text, "a\n")
        XCTAssertEqual(right.numbers, [0, nil])
        XCTAssertEqual(alignedSide(m.rows, lines: old, left: true).text, "a\nb")
    }

    func testPasoEntreHunks() {
        XCTAssertNil(stepHunk(current: nil, delta: 1, count: 0))
        XCTAssertEqual(stepHunk(current: nil, delta: 1, count: 3), 0)
        XCTAssertEqual(stepHunk(current: nil, delta: -1, count: 3), 2)
        XCTAssertEqual(stepHunk(current: 2, delta: 1, count: 3), 0)
        XCTAssertEqual(stepHunk(current: 0, delta: -1, count: 3), 2)
    }

    func testDemasiadoGrande() {
        XCTAssertFalse(compareTooLarge(""))
        XCTAssertFalse(compareTooLarge(String(repeating: "\n", count: compareMaxLines - 1)))
        XCTAssertTrue(compareTooLarge(String(repeating: "\n", count: compareMaxLines)))
        XCTAssertTrue(compareTooLarge(String(repeating: "x", count: compareMaxBytes + 1)))
    }

    func testPrepararComparacionCRLF() {
        let p = prepareComparison(oldText: "a\r\nhola\r\n", newText: "a\nhela\n")
        XCTAssertEqual(p.left.text, "a\nhola\n")
        XCTAssertEqual(p.right.text, "a\nhela\n")
        XCTAssertEqual(p.intraLine, [IntraLineMark(row: 1, left: 1..<2, right: 1..<2)])
    }
}
