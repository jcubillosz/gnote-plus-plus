import XCTest
@testable import NppMacPOC

final class SnippetParserTests: XCTestCase {
    func testCamposIndentacionYTab() {
        let p = parseSnippet("func ${1:nombre}($2) {\n\t$0\n}", indent: "  ", eol: "\n", tab: "    ")
        XCTAssertEqual(p.text, "func nombre() {\n      \n  }")
        XCTAssertEqual(p.fields, [SnippetField(number: 1, range: 5..<11),
                                  SnippetField(number: 2, range: 12..<12),
                                  SnippetField(number: 0, range: 22..<22)])
    }

    func testEspejosTomanElTextoDelQueLoDefine() {
        let p = parseSnippet("$1 ${1:ab} $1", indent: "", eol: "\n", tab: "\t")
        XCTAssertEqual(p.text, "ab ab ab")
        XCTAssertEqual(p.fields.map(\.range), [0..<2, 3..<5, 6..<8, 8..<8])
        XCTAssertEqual(p.fields.map(\.number), [1, 1, 1, 0])
    }

    func testEscapesYDolaresSueltos() {
        let p = parseSnippet("\\$1 \\\\ $ ${x} \\}", indent: "", eol: "\n", tab: "\t")
        XCTAssertEqual(p.text, "$1 \\ $ ${x} }")
        XCTAssertEqual(p.fields, [SnippetField(number: 0, range: 13..<13)])
    }

    func testLlaveSinCerrarEsLiteral() {
        XCTAssertEqual(parseSnippet("${1:abc", indent: "", eol: "\n", tab: "\t").text, "${1:abc")
    }

    func testCRLFEnCuerpoYDocumento() {
        XCTAssertEqual(parseSnippet("a\r\nb\rc\nd", indent: ">", eol: "\r\n", tab: "\t").text, "a\r\n>b\r\n>c\r\n>d")
        XCTAssertEqual(parseSnippet("a\r\nb", indent: "", eol: "\n", tab: "\t").text, "a\nb")
    }

    func testRangosEnBytesUTF8() {
        let p = parseSnippet("ñ$1${2:é}😀$0", indent: "", eol: "\n", tab: "\t")
        XCTAssertEqual(p.fields, [SnippetField(number: 1, range: 2..<2),
                                  SnippetField(number: 2, range: 2..<4),
                                  SnippetField(number: 0, range: 8..<8)])
    }

    func testCamposVaciosEnLaMismaPosicionGuardanAparicion() {
        let p = parseSnippet("$2$1", indent: "", eol: "\n", tab: "\t")
        XCTAssertEqual(p.fields.map(\.number), [1, 2, 0])
        XCTAssertEqual(p.appearance, [1, 0, 2])
    }

    func testDesplazamientoDeCampos() {
        XCTAssertTrue(snippetFieldShifts(start: 10, appearance: 0, oldStart: 2, oldEnd: 5, primaryAppearance: 1))
        XCTAssertFalse(snippetFieldShifts(start: 1, appearance: 3, oldStart: 2, oldEnd: 5, primaryAppearance: 1))
        // Campo vacío actual en 4 y otro campo en 4: se mueve solo si aparece después.
        XCTAssertTrue(snippetFieldShifts(start: 4, appearance: 2, oldStart: 4, oldEnd: 4, primaryAppearance: 1))
        XCTAssertFalse(snippetFieldShifts(start: 4, appearance: 0, oldStart: 4, oldEnd: 4, primaryAppearance: 1))
        // Campo justo al final de uno no vacío: se mueve.
        XCTAssertTrue(snippetFieldShifts(start: 5, appearance: 0, oldStart: 2, oldEnd: 5, primaryAppearance: 1))
    }

    func testPrefijo() {
        XCTAssertEqual(snippetPrefix(lineBeforeCaret: "  fn"), "fn")
        XCTAssertEqual(snippetPrefix(lineBeforeCaret: "html5"), "html5")
        XCTAssertEqual(snippetPrefix(lineBeforeCaret: "\tmy.snip-x_1"), "my.snip-x_1")
        XCTAssertNil(snippetPrefix(lineBeforeCaret: "a(fn"))
        XCTAssertNil(snippetPrefix(lineBeforeCaret: ""))
        XCTAssertNil(snippetPrefix(lineBeforeCaret: "fn "))
        XCTAssertNil(snippetPrefix(lineBeforeCaret: "ñfn"))
    }

    func testFragmentoDelLenguajeGanaAlComodin() {
        let all = Snippet(prefix: "x", name: "todos", languages: ["*"], body: "")
        let swift = Snippet(prefix: "x", name: "swift", languages: ["Swift"], body: "")
        XCTAssertEqual(matchingSnippet(prefix: "x", language: "swift", in: [all, swift])?.name, "swift")
        XCTAssertEqual(matchingSnippet(prefix: "x", language: "python", in: [all, swift])?.name, "todos")
        XCTAssertNil(matchingSnippet(prefix: "y", language: "swift", in: [all, swift]))
        XCTAssertNil(matchingSnippet(prefix: "x", language: "python", in: [swift]))
    }

    func testArchivoIdaYVuelta() {
        XCTAssertEqual(decodeSnippetFile(encodeSnippetFile(defaultSnippets)), defaultSnippets)
        XCTAssertNil(decodeSnippetFile(Data("no json".utf8)))
        XCTAssertNil(decodeSnippetFile(Data(#"{"snippets": []}"#.utf8)))
        XCTAssertEqual(decodeSnippetFile(Data(#"{"version": 1, "snippets": []}"#.utf8)), [])
    }

    func testFragmentosPorDefectoParsean() {
        for s in defaultSnippets {
            let p = parseSnippet(s.body, indent: "", eol: "\n", tab: "\t")
            XCTAssertEqual(p.fields.last?.number, 0, s.name)
            for f in p.fields { XCTAssertLessThanOrEqual(f.range.upperBound, p.text.utf8.count, s.name) }
        }
    }
}
