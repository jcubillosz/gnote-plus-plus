import XCTest
import Scintilla
import WebKit
@testable import NppMacPOC

/// La vista previa con un WKWebView real: solo un clic puede abrir un enlace o marcar una tarea.
final class MarkdownPreviewNavigationTests: XCTestCase {
    private var opened: [URL] = []
    private var toggled: [Int] = []

    private func render(_ markdown: String) -> MarkdownPreviewViewModel {
        let editor = ScintillaView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        loadText(editor, markdown)
        let preview = MarkdownPreviewViewModel()
        preview.webView.frame = NSRect(x: 0, y: 0, width: 400, height: 300)
        preview.openExternal = { [weak self] in self?.opened.append($0) }
        preview.onToggleTask = { [weak self] in self?.toggled.append($0) }
        let document = Document(pointer: 0, url: nil, displayName: "a.md", languageProfile: languageProfile(forExtension: "", theme: EditorTheme.light),
                                encoding: .utf8, encodingName: "UTF-8", encodingNote: nil, eol: .lf)
        preview.refreshNow(editor: editor, document: document, theme: .light)
        waitUntil { preview.webView.url == markdownPreviewURL && !preview.webView.isLoading }
        return preview
    }

    private func waitUntil(_ condition: @escaping () -> Bool) {
        wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)], timeout: 20)
    }

    private func spin(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds))
    }

    func testMetaRefreshNoAbreElNavegador() {
        let preview = render("hola\n\n<meta http-equiv=\"refresh\" content=\"0;url=https://example.com/\">\n")
        spin(1.5)
        XCTAssertEqual(opened, [])
        XCTAssertEqual(preview.webView.url, markdownPreviewURL)
    }

    func testMetaRefreshNoMarcaTareas() {
        let preview = render("- [ ] a\n\n<meta http-equiv=\"refresh\" content=\"0;url=gnote-task:1\">\n")
        spin(1.5)
        XCTAssertEqual(toggled, [])
        XCTAssertEqual(preview.webView.url, markdownPreviewURL)
    }

    func testClicEnEnlaceLoAbre() {
        let preview = render("[x](https://example.com/a)\n")
        preview.webView.evaluateJavaScript("document.querySelector('a').click()")
        waitUntil { !self.opened.isEmpty }
        XCTAssertEqual(opened, [URL(string: "https://example.com/a")!])
    }

    func testClicEnCasillaLaMarca() {
        let preview = render("hola\n\n- [ ] a\n")
        preview.webView.evaluateJavaScript("document.querySelector('a.task-toggle').click()")
        waitUntil { !self.toggled.isEmpty }
        XCTAssertEqual(toggled, [3])
    }
}
