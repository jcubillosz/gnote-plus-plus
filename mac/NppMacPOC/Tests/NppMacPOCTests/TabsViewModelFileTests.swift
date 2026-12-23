import XCTest
import Scintilla
@testable import NppMacPOC

/// Abrir, guardar y recargar archivos reales con un `TabsViewModel` completo.
final class TabsViewModelFileTests: XCTestCase {
    private var dir: URL!
    private var editor: ScintillaView!
    private var tabs: TabsViewModel!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("gnote-tabs-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        editor = ScintillaView(frame: NSRect(x: 0, y: 0, width: 400, height: 300))
        tabs = TabsViewModel(editor: editor, preferences: EditorPreferences(), recentFiles: RecentPathsViewModel.files())
    }

    override func tearDownWithError() throws {
        tabs = nil
        editor = nil
        try FileManager.default.removeItem(at: dir)
    }

    private func open(_ name: String, _ bytes: Data) throws -> Document {
        let url = dir.appendingPathComponent(name)
        try bytes.write(to: url)
        XCTAssertTrue(tabs.open(url: url))
        return try XCTUnwrap(tabs.activeDocument)
    }

    private func bytes(_ name: String) throws -> [UInt8] {
        Array(try Data(contentsOf: dir.appendingPathComponent(name)))
    }

    private func append(_ text: String) {
        text.withCString { cstr in
            _ = ScintillaView.directCall(editor, message: SCI_APPENDTEXT, wParam: uptr_t(text.utf8.count),
                                         lParam: sptr_t(bitPattern: UInt(bitPattern: cstr)))
        }
        tabs.syncDirtyFlagOfActiveDocument()
    }

    func testConvertidoAUTF16SeVuelveAAbrir() throws {
        for (name, bom) in [("UTF-16LE", [0xFF, 0xFE]), ("UTF-16BE", [0xFE, 0xFF])] as [(String, [UInt8])] {
            _ = try open("\(name).txt", Data("ñandú\n".utf8))
            tabs.convertActiveDocument(toEncoding: name)
            XCTAssertTrue(tabs.saveActive())
            let saved = try bytes("\(name).txt")
            XCTAssertEqual(Array(saved.prefix(2)), bom, name)
            let decoded = decodeWithDetectedEncoding(Data(saved))
            XCTAssertEqual(decoded.text, "ñandú\n", name)
            XCTAssertEqual(decoded.encodingName, name)
        }
    }

    func testUTF16BigEndianConservaElOrdenDeBytes() throws {
        let document = try open("be.txt", Data([0xFE, 0xFF, 0x00, 0x68, 0x00, 0x69]))
        XCTAssertEqual(currentText(editor), "hi")
        append("!")
        XCTAssertTrue(document.isDirty)
        XCTAssertTrue(tabs.saveActive())
        XCTAssertEqual(try bytes("be.txt"), [0xFE, 0xFF, 0x00, 0x68, 0x00, 0x69, 0x00, 0x21])
    }

    func testRecargaExternaConservaElEOLDeEditorconfig() throws {
        try Data("root = true\n[*]\nend_of_line = crlf\n".utf8).write(to: dir.appendingPathComponent(".editorconfig"))
        let document = try open("a.txt", Data("uno\n".utf8))
        func eolMode() -> Int { Int(ScintillaView.directCall(editor, message: SCI_GETEOLMODE, wParam: 0, lParam: 0)) }
        XCTAssertEqual(eolMode(), EOLMode.crlf.rawValue)
        try Data("uno\ndos\n".utf8).write(to: dir.appendingPathComponent("a.txt"))
        tabs.reloadFromDisk(document)
        XCTAssertEqual(currentText(editor), "uno\ndos\n")
        XCTAssertEqual(eolMode(), EOLMode.crlf.rawValue)
    }

    func testTextoSinGuardarIncluyePestanasInactivas() throws {
        let first = try open("a.txt", Data("a".utf8))
        append("BC")
        _ = try open("b.txt", Data("b".utf8))
        XCTAssertFalse(tabs.activeDocument === first)
        XCTAssertEqual(tabs.unsavedTexts(), [dir.appendingPathComponent("a.txt"): "aBC"])
    }
}
