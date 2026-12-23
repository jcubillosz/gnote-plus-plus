import Combine
import XCTest
import Scintilla
@testable import NppMacPOC

private let SCI_UNDO: UInt32 = 2176

final class ReplaceAllTests: XCTestCase {
    private func call(_ editor: ScintillaView, _ message: UInt32, _ wParam: Int = 0, _ lParam: Int = 0) -> Int {
        Int(ScintillaView.directCall(editor, message: message, wParam: uptr_t(bitPattern: wParam), lParam: sptr_t(lParam)))
    }

    private func makeEditor(_ text: String) -> ScintillaView {
        let editor = ScintillaView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        loadText(editor, text)
        return editor
    }

    private func replace(_ text: String, _ pattern: String, _ replacement: String, regex: Bool = false) -> (text: String, count: Int) {
        let editor = makeEditor(text)
        let find = FindViewModel()
        find.autoHighlightEnabled = false // si no, el resaltado posterior pisa matchCount
        var count = 0
        let observer = find.$matchCount.sink { count = max(count, $0) }
        defer { observer.cancel() }
        find.matchCase = true
        find.useRegex = regex
        find.findText = pattern
        find.replaceText = replacement
        replaceAll(editor: editor, find: find)
        return (currentText(editor), count)
    }

    func testBorrarCoincidenciasAdyacentes() {
        XCTAssertTrue(replace("aaaa", "a", "") == ("", 4))
        XCTAssertTrue(replace("foofoofoo", "foo", "") == ("", 3))
        XCTAssertTrue(replace("x,,,,y", ",", "") == ("xy", 4))
        XCTAssertTrue(replace("a1b22c", "[0-9]", "", regex: true) == ("abc", 3))
    }

    func testReemplazoNoSeVuelveAReemplazar() {
        XCTAssertTrue(replace("aa", "a", "aa") == ("aaaa", 2))
    }

    /// Borrar la primera `a` deja otra al inicio de la línea: esa no era una coincidencia.
    func testAnclaDeInicioNoBorraEnCascada() {
        XCTAssertEqual(replace("aaa\naab\n", "^a", "", regex: true).text, "aa\nab\n")
        XCTAssertEqual(replace("   x\n  y\n", "^ ", "", regex: true).text, "  x\n y\n")
    }

    func testCoincidenciasVacias() {
        XCTAssertEqual(replace("l1\n\nl2", "^", "> ", regex: true).text, "> l1\n> \n> l2")
        XCTAssertEqual(replace("ab", "x*", "-", regex: true).text, "-a-b-")
        XCTAssertEqual(replace("abc", ".*", "[\\0]", regex: true).text, "[abc]")
        XCTAssertEqual(replace("", "^", "x", regex: true).text, "x")
    }

    /// Avanzar tras una coincidencia vacía no puede partir un carácter ni un salto CRLF.
    func testCoincidenciasVaciasConUTF8YCRLF() {
        XCTAssertEqual(replace("ñé", "x*", "-", regex: true).text, "-ñ-é-")
        XCTAssertEqual(replace("a\r\nb", "^", "> ", regex: true).text, "> a\r\n> b")
    }

    func testGruposYEscapes() {
        XCTAssertEqual(replace("ana=1 ñu=22", "(\\S+)=([0-9]+)", "\\2:\\1", regex: true).text, "1:ana 22:ñu")
        XCTAssertEqual(replace("a b", " ", "\\t\\\\\\n", regex: true).text, "a\t\\\nb")
        XCTAssertEqual(replace("ab", "(a)|(b)", "<\\1|\\2>", regex: true).text, "<a|><|b>")
        XCTAssertEqual(replace("a", "a", "\\q\\", regex: true).text, "\\q\\")
        // Sin regex la barra invertida es texto.
        XCTAssertEqual(replace("a", "a", "\\1\\n").text, "\\1\\n")
    }

    func testMasDeCienMilCoincidencias() {
        let result = replace(String(repeating: "a ", count: 120_000), "a", "b")
        XCTAssertEqual(result.count, 120_000)
        XCTAssertFalse(result.text.contains("a"))
    }

    func testSoloEnLaSeleccionYUnSoloDeshacer() {
        let editor = makeEditor("aaaa aaaa aaaa")
        _ = call(editor, SCI_SETSEL, 5, 9)
        let find = FindViewModel()
        find.findText = "a"
        find.replaceText = "bc"
        find.inSelection = true
        replaceAll(editor: editor, find: find)
        XCTAssertEqual(currentText(editor), "aaaa bcbcbcbc aaaa")
        XCTAssertEqual(call(editor, SCI_GETSELECTIONSTART), 5)
        XCTAssertEqual(call(editor, SCI_GETSELECTIONEND), 13)
        _ = call(editor, SCI_UNDO)
        XCTAssertEqual(currentText(editor), "aaaa aaaa aaaa")
    }
}
