import XCTest
@testable import NppMacPOC

final class RegexTesterCoreTests: XCTestCase {
    private let plain = RegexOptions(caseInsensitive: false, anchorsMatchLines: false, dotAll: false)
    private let farFuture = Date.distantFuture

    private func regex(_ p: String, _ o: RegexOptions? = nil) throws -> NSRegularExpression {
        try compileTestRegex(p, o ?? plain).get()
    }

    private func matches(_ p: String, _ text: String) throws -> [RegexMatchResult] {
        guard case .ok(let r, _) = runRegex(try regex(p), text: text, maxMatches: 100, deadline: farFuture) else {
            XCTFail("sin resultado ok"); return []
        }
        return r
    }

    func testTablaDeOffsets() {
        XCTAssertEqual(utf8Offsets(""), [0])
        XCTAssertEqual(utf8Offsets("abc"), [0, 1, 2, 3])
        XCTAssertEqual(utf8Offsets("ñ"), [0, 2])
        // Par subrogado: las dos unidades UTF-16 apuntan al inicio del escalar.
        XCTAssertEqual(utf8Offsets("😀a"), [0, 0, 4, 5])
        XCTAssertEqual(utf8Offsets("\r\n"), [0, 1, 2])
    }

    func testRangosEnBytes() throws {
        XCTAssertEqual(try matches("x", "ñandú x").map(\.range), [8..<9])
        XCTAssertEqual(try matches("b", "😀b").map(\.range), [4..<5])
        XCTAssertEqual(try matches("ú", "ñandú").map(\.range), [5..<7])
        XCTAssertEqual(try matches("\\n", "a\r\nb").map(\.range), [2..<3])
    }

    func testGruposConNombreYSinParticipar() throws {
        // ICU solo acepta nombres ASCII en (?<…>); groupNames sí lee cualquier nombre.
        let r = try matches("(?<uno>a)|(b)", "b")
        XCTAssertEqual(r.count, 1)
        XCTAssertEqual(r[0].groups, [RegexGroupMatch(index: 0, name: nil, range: 0..<1, value: "b"),
                                     RegexGroupMatch(index: 1, name: "uno", range: nil, value: nil),
                                     RegexGroupMatch(index: 2, name: nil, range: 0..<1, value: "b")])
    }

    func testNombresDeGrupos() {
        XCTAssertEqual(groupNames(in: "(?<año>x)(y)(?:z)(?<=w)(?<!v)(?=u)(?'q'k)"), [1: "año", 3: "q"])
        XCTAssertEqual(groupNames(in: #"\((a)[(](?P<n>b)"#), [2: "n"])
        XCTAssertEqual(groupNames(in: ""), [:])
    }

    func testOpcionesYErrores() throws {
        XCTAssertEqual(try matches("A", "a").count, 0)
        let ci = RegexOptions(caseInsensitive: true, anchorsMatchLines: true, dotAll: true)
        guard case .ok(let r, _) = runRegex(try regex("^b.c", ci), text: "a\nB\nc", maxMatches: 10, deadline: farFuture) else {
            return XCTFail()
        }
        XCTAssertEqual(r.map(\.range), [2..<5])
        if case .success = compileTestRegex("(", plain) { XCTFail("debería fallar") }
    }

    func testTruncadoYPlazoVencido() throws {
        XCTAssertEqual(runRegex(try regex("a"), text: "aaa", maxMatches: 2, deadline: farFuture).matchCount, 2)
        if case .ok(_, let truncated) = runRegex(try regex("a"), text: "aaa", maxMatches: 2, deadline: farFuture) {
            XCTAssertTrue(truncated)
        } else { XCTFail() }
        XCTAssertEqual(runRegex(try regex("a"), text: "aaa", maxMatches: 10, deadline: .distantPast), .timedOut([]))
        XCTAssertEqual(runRegex(try regex("z"), text: "", maxMatches: 10, deadline: farFuture), .ok([], truncated: false))
    }
}

private extension RegexRunOutcome {
    var matchCount: Int {
        switch self {
        case .ok(let r, _), .timedOut(let r): return r.count
        case .invalid: return 0
        }
    }
}
