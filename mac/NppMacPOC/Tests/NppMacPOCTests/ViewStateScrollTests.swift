import XCTest
import Scintilla
@testable import NppMacPOC

private let SCI_HIDELINES: UInt32 = 2227
private let SCI_WRAPCOUNT: UInt32 = 2235

/// Bug "al abrir un archivo desde el árbol no se ve el contenido": el scroll horizontal es de la
/// vista y SCI_SETDOCPOINTER no lo reinicia (ver restoredScroll en Document.swift).
final class ViewStateScrollTests: XCTestCase {
    private func call(_ editor: ScintillaView, _ message: UInt32, _ wParam: Int = 0, _ lParam: Int = 0) -> Int {
        Int(ScintillaView.directCall(editor, message: message, wParam: uptr_t(bitPattern: wParam), lParam: sptr_t(lParam)))
    }

    func testSinEstadoGuardadoEmpiezaArriba() {
        XCTAssertTrue(restoredScroll(for: nil, wrapping: false) == (0, 0))
        XCTAssertTrue(restoredScroll(for: nil, wrapping: true) == (0, 0))
    }

    func testConEstadoGuardado() {
        let state = ViewState(selection: "", firstVisibleLine: 40, xOffset: 320)
        XCTAssertTrue(restoredScroll(for: state, wrapping: false) == (40, 320))
        // Con ajuste de línea no hay barra horizontal para volver: el xOffset viejo no aplica.
        XCTAssertTrue(restoredScroll(for: state, wrapping: true) == (40, 0))
        let negative = ViewState(selection: "", firstVisibleLine: -3, xOffset: -10)
        XCTAssertTrue(restoredScroll(for: negative, wrapping: false) == (0, 0))
    }

    func testDocumentoNuevoNoHeredaElScrollHorizontal() {
        let editor = ScintillaView(frame: NSRect(x: 0, y: 0, width: 600, height: 400))
        let previous = call(editor, SCI_CREATEDOCUMENT)
        let opened = call(editor, SCI_CREATEDOCUMENT)
        defer {
            _ = call(editor, SCI_SETDOCPOINTER, 0, 0)
            _ = call(editor, SCI_RELEASEDOCUMENT, 0, previous)
            _ = call(editor, SCI_RELEASEDOCUMENT, 0, opened)
        }
        _ = call(editor, SCI_SETDOCPOINTER, 0, previous)
        loadText(editor, String(repeating: "x", count: 600) + "\n")
        _ = call(editor, SCI_SETXOFFSET, 800)

        _ = call(editor, SCI_SETDOCPOINTER, 0, opened)
        loadText(editor, "corta\n")
        // La causa: Scintilla conserva el xOffset de la vista al cambiar de documento.
        XCTAssertEqual(call(editor, SCI_GETXOFFSET), 800)

        applyRestoredScroll(nil, to: editor)
        XCTAssertEqual(call(editor, SCI_GETXOFFSET), 0)
    }

    func testConAjusteDeLineaNoSeRestauraXOffset() {
        let editor = ScintillaView(frame: NSRect(x: 0, y: 0, width: 600, height: 400))
        loadText(editor, String(repeating: "palabra ", count: 200) + "\n")
        let state = ViewState(selection: "", firstVisibleLine: 0, xOffset: 500)

        applyRestoredScroll(state, to: editor)
        XCTAssertEqual(call(editor, SCI_GETXOFFSET), 500)

        _ = call(editor, SCI_SETWRAPMODE, SC_WRAP_WORD)
        applyRestoredScroll(state, to: editor)
        XCTAssertEqual(call(editor, SCI_GETXOFFSET), 0)
    }

    func testViewStateViejoSinLineaDeDocumentoDecodifica() throws {
        let old = #"{"selection":"","firstVisibleLine":12,"xOffset":0}"#.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(ViewState.self, from: old)
        XCTAssertNil(decoded.firstVisibleDocLine)
        let state = ViewState(selection: "", firstVisibleLine: 12, xOffset: 0, firstVisibleDocLine: 30)
        let back = try JSONDecoder().decode(ViewState.self, from: JSONEncoder().encode(state))
        XCTAssertEqual(back.firstVisibleDocLine, 30)
    }

    func testScrollFixStep() {
        XCTAssertEqual(scrollFixStep(savedDocLine: 30, currentTopDocLine: 30, attempt: 1), .done)
        XCTAssertEqual(scrollFixStep(savedDocLine: 30, currentTopDocLine: 25, attempt: 1), .correct(toDocLine: 30))
        XCTAssertEqual(scrollFixStep(savedDocLine: 30, currentTopDocLine: 25, attempt: 9), .giveUp)
    }

    func testSinAjusteNiPlegadoViewStateViejoRestauraLineaVisible() {
        let editor = ScintillaView(frame: NSRect(x: 0, y: 0, width: 600, height: 400))
        loadText(editor, (0..<200).map { "linea \($0)" }.joined(separator: "\n"))
        applyRestoredScroll(ViewState(selection: "", firstVisibleLine: 40, xOffset: 0), to: editor)
        XCTAssertEqual(call(editor, SCI_GETFIRSTVISIBLELINE), 40)
    }

    func testPlegadoRestauraPorLineaDelDocumento() {
        let editor = ScintillaView(frame: NSRect(x: 0, y: 0, width: 600, height: 400))
        loadText(editor, (0..<200).map { "linea \($0)" }.joined(separator: "\n"))
        _ = call(editor, SCI_HIDELINES, 10, 39) // líneas 10...39 ocultas
        applyRestoredScroll(ViewState(selection: "", firstVisibleLine: 5, xOffset: 0, firstVisibleDocLine: 60), to: editor)
        XCTAssertEqual(call(editor, SCI_GETFIRSTVISIBLELINE), call(editor, SCI_VISIBLEFROMDOCLINE, 60))
        XCTAssertEqual(firstVisibleDocumentLine(editor), 60)
    }

    /// Offscreen el ajuste no se calcula (VISIBLEFROMDOCLINE == línea), así que esto solo prueba que
    /// se usa firstVisibleDocLine; el caso con ajuste real (corrección por pintura) es QA manual.
    func testUsaFirstVisibleDocLineConAjusteActivo() {
        let editor = ScintillaView(frame: NSRect(x: 0, y: 0, width: 600, height: 400))
        loadText(editor, (0..<200).map { _ in String(repeating: "palabra ", count: 40) }.joined(separator: "\n"))
        _ = call(editor, SCI_SETWRAPMODE, SC_WRAP_WORD)
        _ = call(editor, SCI_WRAPCOUNT, 0, 0) // fuerza el cálculo del ajuste
        applyRestoredScroll(ViewState(selection: "", firstVisibleLine: 3, xOffset: 0, firstVisibleDocLine: 50), to: editor)
        XCTAssertEqual(firstVisibleDocumentLine(editor), 50)
    }
}
