import XCTest
@testable import NppMacPOC

final class FuzzyMatchTests: XCTestCase {
    func testConsultaVaciaCoincideConPuntajeCero() throws {
        let r = try XCTUnwrap(fuzzyScore(query: "  ", candidate: "abc"))
        XCTAssertEqual(r.score, 0)
        XCTAssertEqual(r.matched, [])
    }

    func testNoSubsecuenciaOMasLarga() {
        XCTAssertNil(fuzzyScore(query: "xyz", candidate: "abc"))
        XCTAssertNil(fuzzyScore(query: "abcd", candidate: "abc"))
        XCTAssertNil(fuzzyScore(query: "ba", candidate: "ab"))
    }

    func testAlineacionOptimaNoGreedy() throws {
        // "dl" debe tomar la "l" de "línea" (inicio de palabra), no la de "Duplicar".
        let r = try XCTUnwrap(fuzzyScore(query: "dl", candidate: "Duplicar línea"))
        XCTAssertEqual(r.matched, [0, 9])
    }

    func testSinAcentosNiMayusculas() throws {
        XCTAssertEqual(try XCTUnwrap(fuzzyScore(query: "LINEA", candidate: "línea")).matched, [0, 1, 2, 3, 4])
        XCTAssertEqual(try XCTUnwrap(fuzzyScore(query: "cafe", candidate: "Café.txt")).matched, [0, 1, 2, 3])
        XCTAssertNotNil(fuzzyScore(query: "ñ", candidate: "año"))
    }

    func testEspacioInternoEsLiteral() {
        XCTAssertNil(fuzzyScore(query: "a b", candidate: "ab"))
        XCTAssertNotNil(fuzzyScore(query: "a b", candidate: "a b"))
        XCTAssertNotNil(fuzzyScore(query: " ab ", candidate: "ab"))
    }

    func testIndicesSonDeCharacterOriginal() throws {
        // Emoji y CRLF ocupan un Character cada uno.
        let r = try XCTUnwrap(fuzzyScore(query: "ab", candidate: "😀a\r\nb"))
        XCTAssertEqual(r.matched, [1, 3])
    }

    func testBonificacionesInicioPalabraCamelYArchivo() throws {
        let camel = try XCTUnwrap(fuzzyScore(query: "of", candidate: "openFile"))
        let plain = try XCTUnwrap(fuzzyScore(query: "of", candidate: "openfile"))
        XCTAssertGreaterThan(camel.score, plain.score)
        let inName = try XCTUnwrap(fuzzyScore(query: "x", candidate: "a/x", fileNameStart: 2))
        let noName = try XCTUnwrap(fuzzyScore(query: "x", candidate: "a/x"))
        XCTAssertEqual(inName.score, noName.score + 8)
    }

    func testRankingOrdenYEmpates() {
        let ranked = fuzzyRank(["xfoobar", "foo bar", "zz"], query: "fb", key: { $0 }, fileNameStart: { _ in nil }, limit: 10)
        XCTAssertEqual(ranked.map(\.item), ["foo bar", "xfoobar"])
        let ties = fuzzyRank(["b", "a"], query: "x", key: { $0 }, fileNameStart: { _ in nil }, limit: 10)
        XCTAssertTrue(ties.isEmpty)
        let equal = fuzzyRank(["ab", "aa"], query: "a", key: { $0 }, fileNameStart: { _ in nil }, limit: 10)
        XCTAssertEqual(equal.map(\.item), ["aa", "ab"])
    }

    func testRankingConsultaVaciaRespetaOrdenYLimite() {
        let ranked = fuzzyRank(["c", "a", "b"], query: "", key: { $0 }, fileNameStart: { _ in nil }, limit: 2)
        XCTAssertEqual(ranked.map(\.item), ["c", "a"])
    }

    func testFoldedCandidateMismoLargo() {
        let fc = FoldedCandidate("ÁÉÍ😀")
        XCTAssertEqual(fc.original.count, fc.folded.count)
        XCTAssertEqual(foldQuery(" ÁB "), ["a", "b"])
    }
}
