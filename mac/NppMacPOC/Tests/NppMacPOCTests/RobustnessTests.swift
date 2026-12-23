import AppKit
import XCTest
@testable import NppMacPOC

final class UTF16BOMTests: XCTestCase {
    func testElBOMSeSacaYSeRecuerda() throws {
        let withBOM = try XCTUnwrap(decodeText(Data([0xFF, 0xFE, 0x61, 0x00]), as: .utf16LittleEndian))
        XCTAssertEqual(withBOM.text, "a")
        XCTAssertTrue(withBOM.hasUTF16BOM)
        let without = try XCTUnwrap(decodeText(Data([0x61, 0x00]), as: .utf16LittleEndian))
        XCTAssertEqual(without.text, "a")
        XCTAssertFalse(without.hasUTF16BOM)
    }

    func testCodificarReponeElBOMSoloEnUTF16() {
        XCTAssertEqual(encodeText("a", as: .utf16LittleEndian, writesUTF16BOM: true), Data([0xFF, 0xFE, 0x61, 0x00]))
        XCTAssertEqual(encodeText("a", as: .utf16BigEndian, writesUTF16BOM: false), Data([0x00, 0x61]))
        XCTAssertEqual(encodeText("a", as: .utf8, writesUTF16BOM: true), Data([0x61]))
        XCTAssertNil(encodeText("€", as: .isoLatin1, writesUTF16BOM: true))
    }
}

final class AlertButtonTests: XCTestCase {
    func testAccionNormal() {
        let alert = NSAlert()
        alert.addButtons(confirm: "Sí", cancel: "No")
        XCTAssertEqual(alert.buttons.map(\.title), ["Sí", "No"])
        XCTAssertEqual(alert.buttons.map(\.keyEquivalent), ["\r", "\u{1b}"])
    }

    func testAccionDestructivaNoRespondeAEnter() {
        let alert = NSAlert()
        alert.addButtons(confirm: "Descartar", cancel: "Cancelar", destructive: true)
        XCTAssertEqual(alert.buttons.map(\.keyEquivalent), ["", "\u{1b}"])
        XCTAssertTrue(alert.buttons[0].hasDestructiveAction)
    }
}

final class BackupFailureTrackerTests: XCTestCase {
    func testAvisaUnaVezPorRacha() {
        var tracker = BackupFailureTracker()
        XCTAssertTrue(tracker.record(name: "a", succeeded: false))
        XCTAssertFalse(tracker.record(name: "a", succeeded: false))
        XCTAssertFalse(tracker.record(name: "b", succeeded: false))
        XCTAssertFalse(tracker.record(name: "a", succeeded: true))
        // "b" sigue fallando: es la misma racha.
        XCTAssertFalse(tracker.record(name: "a", succeeded: false))
        XCTAssertFalse(tracker.isEmpty)
        tracker.forget("a")
        XCTAssertFalse(tracker.record(name: "b", succeeded: true))
        XCTAssertTrue(tracker.isEmpty)
        XCTAssertTrue(tracker.record(name: "a", succeeded: false))
    }
}

final class ReplacePlanOmissionTests: XCTestCase {
    func testArchivoIlegibleSeListaComoOmitido() {
        let url = URL(fileURLWithPath: "/x/a.txt")
        let plan = buildReplacePlan([ReplaceCandidate(target: .file(url, nil), count: 2, isSelected: true)]) { _ in nil }
        XCTAssertTrue(plan.isEmpty)
        XCTAssertEqual(plan.omitted.map(\.0), [url])
        // El recuento posterior no los pierde.
        XCTAssertEqual(recountPlan(plan, open: { _ in nil }, closed: { _ in .count(1) }).omitted.map(\.0), [url])
    }
}

final class PreferenceDefaultsTests: XCTestCase {
    /// Sin nada guardado, cada preferencia vale lo que dice `exportableSettingDefaults`.
    func testLosValoresPorDefectoSalenDeUnSoloLugar() {
        for key in exportableSettingDefaults.keys { UserDefaults.standard.removeObject(forKey: key) }
        let preferences = EditorPreferences()
        for (key, value) in preferences.exportableSnapshot() {
            XCTAssertEqual(value as? NSObject, exportableSettingDefaults[key] as? NSObject, key)
        }
    }
}

final class DocumentTypesTests: XCTestCase {
    func testAbrirConCubreHTMLYExtensionesSinTipoPropio() throws {
        let plist = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../AppResources/Info.plist").standardizedFileURL
        let object = try PropertyListSerialization.propertyList(from: Data(contentsOf: plist), options: 0, format: nil)
        let types = try XCTUnwrap((object as? [String: Any])?["CFBundleDocumentTypes"] as? [[String: Any]])
        let contentTypes = types.flatMap { $0["LSItemContentTypes"] as? [String] ?? [] }
        let extensions = types.flatMap { $0["CFBundleTypeExtensions"] as? [String] ?? [] }
        XCTAssertTrue(contentTypes.contains("public.html"))
        XCTAssertTrue(contentTypes.contains("public.css"))
        for ext in ["toml", "ini", "ts"] { XCTAssertTrue(extensions.contains(ext), ext) }
        for type in types { XCTAssertEqual(type["LSHandlerRank"] as? String, "Alternate") }
    }
}

final class RustToolchainTrustTests: XCTestCase {
    private var base: URL!
    private var project: URL!
    private var file: URL!
    private var bin: URL!
    private let rust = formatterCandidates(forLanguage: "rust", fileExtension: "rs")

    override func setUpWithError() throws {
        base = FileManager.default.temporaryDirectory.appendingPathComponent("rust-\(UUID().uuidString)").standardizedFileURL
        project = base.appendingPathComponent("proyecto")
        file = project.appendingPathComponent("src/main.rs")
        bin = base.appendingPathComponent("bin")
        for dir in [file.deletingLastPathComponent(), bin!] {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        let tool = bin.appendingPathComponent("rustfmt")
        try Data("#!/bin/sh\n".utf8).write(to: tool)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tool.path)
    }

    override func tearDownWithError() throws { try FileManager.default.removeItem(at: base) }

    private func resolve(trusted: [String] = [], ignoreProjectConfig: Bool = false) -> FormatterResolution {
        resolveFormatter(rust, fileURL: file, projectFolder: project, trustedFolders: trusted,
                         ignoreProjectConfig: ignoreProjectConfig, home: base, systemDirectories: { [self.bin.path] })
    }

    func testToolchainConRutaPideConfianza() throws {
        for (name, text) in [("rust-toolchain.toml", "[toolchain]\npath = \"/x\"\n"),
                             ("rust-toolchain", "toolchain = { path = '/x' }"),
                             ("rust-toolchain.toml", "[toolchain]\n\"p\\u0061th\" = \"/x\"\n")] {
            let config = project.appendingPathComponent(name)
            try Data(text.utf8).write(to: config)
            guard case .needsTrust(_, nil, let found?, let root) = resolve() else { return XCTFail("\(name): \(resolve())") }
            XCTAssertEqual(found.lastPathComponent, name)
            XCTAssertEqual(root, project)
            guard case .run = resolve(trusted: [canonicalFilePath(project)]) else { return XCTFail("confiada") }
            guard case .run(_, _, _, true) = resolve(ignoreProjectConfig: true) else { return XCTFail("sin config") }
            try FileManager.default.removeItem(at: config)
        }
    }

    func testToolchainPorCanalNoPregunta() throws {
        try Data("[toolchain]\nchannel = \"1.80\"\n".utf8).write(to: project.appendingPathComponent("rust-toolchain.toml"))
        guard case .run(_, _, _, false) = resolve() else { return XCTFail("\(resolve())") }
    }

    /// rustup busca el toolchain desde la carpeta de trabajo: sin confianza no puede ser la del proyecto.
    func testCarpetaDeTrabajo() {
        XCTAssertEqual(formatterWorkingDirectory(rust[0], fileURL: file, ignoreProjectConfig: false, home: base),
                       file.deletingLastPathComponent())
        XCTAssertEqual(formatterWorkingDirectory(rust[0], fileURL: file, ignoreProjectConfig: true, home: base), base)
        let prettier = formatterCandidates(forLanguage: "javascript", fileExtension: "js")[0]
        XCTAssertEqual(formatterWorkingDirectory(prettier, fileURL: file, ignoreProjectConfig: true, home: base),
                       file.deletingLastPathComponent())
    }
}

@MainActor
final class MermaidRendererTests: XCTestCase {
    private func render(_ renderer: MermaidRenderer, _ source: String) -> MermaidRenderer.Entry? {
        let done = expectation(description: source)
        var entry: MermaidRenderer.Entry?
        renderer.render(source, dark: false) { entry = $0; done.fulfill() }
        wait(for: [done], timeout: 40)
        return entry
    }

    func testUnDiagramaColgadoNoBloqueaALosSiguientes() {
        let renderer = MermaidRenderer()
        renderer.timeout = 0
        guard case .failed? = render(renderer, "graph TD; A-->B") else { return XCTFail("esperaba el corte por tiempo") }
        renderer.timeout = 30
        guard case .svg? = render(renderer, "graph TD; C-->D") else { return XCTFail("esperaba el diagrama") }
    }

    func testEsperarATerminar() {
        let renderer = MermaidRenderer()
        renderer.enqueue("graph TD; A-->B", dark: false)
        let done = expectation(description: "libre")
        renderer.whenIdle { done.fulfill() }
        wait(for: [done], timeout: 40)
        XCTAssertNotNil(renderer.cached("graph TD; A-->B", dark: false))
    }
}
