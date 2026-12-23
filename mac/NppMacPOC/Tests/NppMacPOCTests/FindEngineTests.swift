import XCTest
import Scintilla
@testable import NppMacPOC

final class FindEngineTests: XCTestCase {
    private func setUp(_ text: String, _ pattern: String, regex: Bool = true) -> (ScintillaView, FindViewModel) {
        let editor = ScintillaView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        loadText(editor, text)
        let find = FindViewModel()
        find.useRegex = regex
        find.findText = pattern
        return (editor, find)
    }

    func testRegexInvalidaSeInforma() {
        let (editor, find) = setUp("abc", "(sin cerrar")
        highlightAllMatches(editor: editor, find: find)
        XCTAssertEqual(find.regexProblem, .invalid)
        find.findText = "b"
        highlightAllMatches(editor: editor, find: find)
        XCTAssertNil(find.regexProblem)
        XCTAssertEqual(find.matchCount, 1)
    }

    func testRegexValidaSoloEnElOtroMotorSeInformaAparte() {
        let (editor, find) = setUp("ab", "(?<=a)b")
        findNext(editor: editor, find: find)
        XCTAssertEqual(find.regexProblem, .unsupported)
    }

    func testSinRegexElPatronEsTexto() {
        let (editor, find) = setUp("x(sin cerrar", "(sin cerrar", regex: false)
        highlightAllMatches(editor: editor, find: find)
        XCTAssertNil(find.regexProblem)
        XCTAssertEqual(find.matchCount, 1)
    }

    func testElContadorAvisaCuandoSeCorta() {
        let (editor, find) = setUp(String(repeating: "a", count: maxHighlightedMatches + 5), "a", regex: false)
        highlightAllMatches(editor: editor, find: find)
        XCTAssertEqual(find.matchCount, maxHighlightedMatches)
        XCTAssertTrue(find.matchCountIsPartial)
        find.findText = "aaaaaaaaaa"
        highlightAllMatches(editor: editor, find: find)
        XCTAssertFalse(find.matchCountIsPartial)
    }

    func testMarcarTodoNoTieneTope() {
        let (editor, find) = setUp(String(repeating: "a", count: 100_010), "a", regex: false)
        XCTAssertEqual(markAllMatches(editor: editor, find: find, bookmarkLines: false), 100_010)
    }

    /// Contar, navegar y reemplazar tienen que ver las mismas coincidencias.
    func testCoincidenciasVaciasSeCuentanIgualQueAlReemplazar() {
        let (editor, find) = setUp("ñé\nx", ".*")
        highlightAllMatches(editor: editor, find: find)
        XCTAssertEqual(find.matchCount, 2)
    }
}
