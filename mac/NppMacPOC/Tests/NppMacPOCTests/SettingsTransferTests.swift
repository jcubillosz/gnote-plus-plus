import XCTest
@testable import NppMacPOC

final class SettingsTransferTests: XCTestCase {
    private func archive(_ prefs: [String: Any], version: Any = 1) -> Data {
        try! JSONSerialization.data(withJSONObject: ["formatVersion": version, "preferences": prefs])
    }

    func testIdaYVuelta() throws {
        let prefs: [String: Any] = ["editor.fontSize": 15.0, "editor.tabWidth": 2, "editor.wordWrap": true,
                                    "app.language": "en", "editor.fontName": "Menlo"]
        let data = makeSettingsArchive(preferences: prefs, snippetsJSON: Data("[1]".utf8),
                                       macrosJSON: Data("{\"a\":1}".utf8), appVersion: "1.0", date: Date())
        let parsed = try parseSettingsArchive(data)
        XCTAssertEqual(parsed.preferences as NSDictionary, prefs as NSDictionary)
        XCTAssertTrue(parsed.ignoredKeys.isEmpty)
        XCTAssertNotNil(parsed.snippetsJSON)
        XCTAssertNotNil(parsed.macrosJSON)
    }

    func testTipoORangoInvalidoSeIgnora() throws {
        let parsed = try parseSettingsArchive(archive(["editor.fontSize": "grande", "editor.tabWidth": 500,
                                                       "editor.wordWrap": 1, "editor.useTabs": false,
                                                       "app.language": "fr"]))
        XCTAssertEqual(parsed.ignoredKeys.sorted(), ["app.language", "editor.fontSize", "editor.tabWidth", "editor.wordWrap"])
        XCTAssertEqual(parsed.preferences as NSDictionary, ["editor.useTabs": false] as NSDictionary)
    }

    func testUmbralArchivoGrandeAcotado() throws {
        let ok = try parseSettingsArchive(archive(["editor.largeFileThresholdMB": 100]))
        XCTAssertEqual(ok.preferences as NSDictionary, ["editor.largeFileThresholdMB": 100] as NSDictionary)
        let bad = try parseSettingsArchive(archive(["editor.largeFileThresholdMB": 5]))
        XCTAssertEqual(bad.ignoredKeys, ["editor.largeFileThresholdMB"])
    }

    func testClavesProhibidasSeIgnoran() throws {
        let parsed = try parseSettingsArchive(archive(["trust.folders": ["/x"], "whatsNew.lastSeenVersion": "9", "editor.useTabs": true]))
        XCTAssertEqual(parsed.preferences.keys.sorted(), ["editor.useTabs"])
        XCTAssertEqual(parsed.ignoredKeys.sorted(), ["trust.folders", "whatsNew.lastSeenVersion"])
    }

    func testVersionYFormaInvalidas() {
        XCTAssertThrowsError(try parseSettingsArchive(archive([:], version: 2)))
        XCTAssertThrowsError(try parseSettingsArchive(archive([:], version: true)))
        XCTAssertThrowsError(try parseSettingsArchive(Data("[1,2]".utf8)))
        XCTAssertThrowsError(try parseSettingsArchive(Data("basura".utf8)))
    }

    func testSnippetsYMacrosNulosSeToleran() throws {
        let data = try JSONSerialization.data(withJSONObject: ["formatVersion": 1, "snippets": NSNull()])
        let parsed = try parseSettingsArchive(data)
        XCTAssertNil(parsed.snippetsJSON)
        XCTAssertNil(parsed.macrosJSON)
        XCTAssertTrue(parsed.preferences.isEmpty)
    }

    func testListaBlancaSinClavesProhibidas() {
        let forbidden = ["trust.folders", "preview.splitFraction", "settings.selectedTab", "palette.recents"]
        for key in exportableSettingKeys.keys {
            XCTAssertFalse(forbidden.contains(key))
            for prefix in ["donationPrompt.", "whatsNew.", "SU", "session.restore", "locked", "recent"] where key.hasPrefix(prefix) {
                XCTFail("clave prohibida \(key)")
            }
        }
    }

    func testExportFiltraClavesNoExportables() throws {
        let data = makeSettingsArchive(preferences: ["trust.folders": ["/x"], "editor.useTabs": true],
                                       snippetsJSON: nil, macrosJSON: nil, appVersion: "1", date: Date())
        let root = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        XCTAssertEqual((root["preferences"] as! [String: Any]).keys.sorted(), ["editor.useTabs"])
    }

    func testSnippetsYMacrosDeTipoInvalidoNoCrashean() throws {
        for bad: Any in ["x", 5, true] {
            let data = try JSONSerialization.data(withJSONObject: ["formatVersion": 1, "snippets": bad, "macros": bad])
            let parsed = try parseSettingsArchive(data)
            XCTAssertNil(parsed.snippetsJSON)
            XCTAssertNil(parsed.macrosJSON)
            XCTAssertEqual(parsed.ignoredKeys.sorted(), ["macros", "snippets"])
        }
    }

    func testExportCompletaTodasLasClaves() throws {
        let completed = completedExportableSettings([:])
        XCTAssertEqual(Set(completed.keys), Set(exportableSettingKeys.keys))
        let data = makeSettingsArchive(preferences: completed, snippetsJSON: nil, macrosJSON: nil, appVersion: "1", date: Date())
        let parsed = try parseSettingsArchive(data)
        XCTAssertEqual(Set(parsed.preferences.keys), Set(exportableSettingKeys.keys))
    }

    func testDefaultsCubrenYValidanCadaClave() {
        XCTAssertEqual(Set(exportableSettingDefaults.keys), Set(exportableSettingKeys.keys))
        XCTAssertTrue(filterSettings(exportableSettingDefaults).ignored.isEmpty)
    }

    func testCompletarRespetaValoresYReemplazaInvalidos() {
        let completed = completedExportableSettings(["editor.tabWidth": 2, "editor.fontSize": 500.0, "trust.folders": ["/x"]])
        XCTAssertEqual(completed["editor.tabWidth"] as? Int, 2)
        XCTAssertEqual(completed["editor.fontSize"] as? Double, 13)
        XCTAssertNil(completed["trust.folders"])
    }

    func testSnapshotDePreferenciasMasExtrasCubreLaListaBlanca() {
        let extras: Set<String> = [SmartHighlighter.enabledDefaultsKey, "spellCheck.enabled", "spellCheck.language"]
        let keys = Set(EditorPreferences().exportableSnapshot().keys).union(extras)
        XCTAssertEqual(keys, Set(exportableSettingKeys.keys))
    }
}
