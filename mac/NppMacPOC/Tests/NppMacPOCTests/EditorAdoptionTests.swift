import XCTest
import Scintilla
@testable import NppMacPOC

final class EditorAdoptionTests: XCTestCase {
    func testShouldAdoptEditor() {
        XCTAssertFalse(shouldAdoptEditor(containerHasWindow: false, editorHasWindow: true))
        XCTAssertTrue(shouldAdoptEditor(containerHasWindow: false, editorHasWindow: false))
        XCTAssertTrue(shouldAdoptEditor(containerHasWindow: true, editorHasWindow: true))
        XCTAssertTrue(shouldAdoptEditor(containerHasWindow: true, editorHasWindow: false))
    }

    func testOwnsEditor() {
        let a = NSView(), b = NSView()
        XCTAssertTrue(ownsEditor(container: a, current: a))
        XCTAssertFalse(ownsEditor(container: a, current: b))
        XCTAssertFalse(ownsEditor(container: a, current: nil))
    }

    func testDetachSoloSiEstaEnElContenedor() {
        let window = NSWindow(contentRect: NSRect(x: -4000, y: -4000, width: 400, height: 300),
                              styleMask: [.titled], backing: .buffered, defer: false)
        let old = NSView(frame: NSRect(x: 0, y: 0, width: 200, height: 200))
        let new = NSView(frame: NSRect(x: 0, y: 0, width: 200, height: 200))
        window.contentView?.addSubview(old)
        window.contentView?.addSubview(new)
        let editor = ScintillaView(frame: NSRect(x: 0, y: 0, width: 100, height: 100))

        new.addSubview(editor)
        ScintillaEditorView.detachEditor(editor, from: old)
        XCTAssertTrue(editor.superview === new)

        old.addSubview(editor)
        ScintillaEditorView.detachEditor(editor, from: old)
        XCTAssertNil(editor.superview)
    }
}
