import XCTest
@testable import NppMacPOC

final class UpdaterConfigurationTests: XCTestCase {
    private let feed = "https://jcubillosz.github.io/gnote-plus-plus/appcast.xml"
    private let app = "/Applications/GNote++.app"

    func testConClaveYFeedDentroDeUnAppSeCrea() {
        XCTAssertTrue(updaterIsConfigured(info: ["SUFeedURL": feed, "SUPublicEDKey": "abc="], bundlePath: app))
        XCTAssertTrue(updaterIsConfigured(info: ["SUFeedURL": feed, "SUPublicEDKey": "abc="], bundlePath: app + "/"))
    }

    func testClaveVaciaOFaltanteNoCrea() {
        XCTAssertFalse(updaterIsConfigured(info: ["SUFeedURL": feed, "SUPublicEDKey": ""], bundlePath: app))
        XCTAssertFalse(updaterIsConfigured(info: ["SUFeedURL": feed, "SUPublicEDKey": " \n\t"], bundlePath: app))
        XCTAssertFalse(updaterIsConfigured(info: ["SUFeedURL": feed], bundlePath: app))
        XCTAssertFalse(updaterIsConfigured(info: nil, bundlePath: app))
        // Un valor que no es String (plist mal editado) cuenta como faltante.
        XCTAssertFalse(updaterIsConfigured(info: ["SUFeedURL": feed, "SUPublicEDKey": 1], bundlePath: app))
    }

    func testFueraDeUnAppNoCrea() {
        let info: [String: Any] = ["SUFeedURL": feed, "SUPublicEDKey": "abc="]
        XCTAssertFalse(updaterIsConfigured(info: info, bundlePath: "/repo/mac/NppMacPOC/.build/debug"))
        XCTAssertFalse(updaterIsConfigured(info: info, bundlePath: "/tmp/GNote++.app.bak"))
        XCTAssertFalse(updaterIsConfigured(info: info, bundlePath: ""))
    }

    func testFeedSinHTTPSNoCrea() {
        XCTAssertFalse(updaterIsConfigured(info: ["SUFeedURL": "http://example.com/appcast.xml", "SUPublicEDKey": "abc="], bundlePath: app))
        XCTAssertFalse(updaterIsConfigured(info: ["SUFeedURL": "", "SUPublicEDKey": "abc="], bundlePath: app))
        XCTAssertFalse(updaterIsConfigured(info: ["SUPublicEDKey": "abc="], bundlePath: app))
    }

    /// La clave pública fija las actualizaciones aceptadas por las apps ya instaladas: cambiarla
    /// por error (o vaciarla) corta las actualizaciones de todos los usuarios.
    func testInfoPlistDelRepoTraeLaClavePublicaDelAutor() throws {
        let plist = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("AppResources/Info.plist")
        let info = try XCTUnwrap(NSDictionary(contentsOf: plist) as? [String: Any])
        XCTAssertEqual(info["SUFeedURL"] as? String, "https://jcubillosz.github.io/gnote-plus-plus/appcast.xml")
        let key = try XCTUnwrap(info["SUPublicEDKey"] as? String)
        XCTAssertEqual(key, "ZvXsGJLxZ6IwCtWRAe9Q2ZCdENDH29oBbnl9HOiri8M=")
        XCTAssertEqual(Data(base64Encoded: key)?.count, 32, "clave Ed25519 = 32 bytes")
        XCTAssertTrue(updaterIsConfigured(info: info, bundlePath: app))
    }
}

/// Corre scripts/release_appcast.sh con un sign_update falso y archivos propios en una
/// carpeta temporal: nunca toca el appcast real ni el Llavero.
final class ReleaseAppcastScriptTests: XCTestCase {
    private var dir: URL!
    private var appcast: URL { dir.appendingPathComponent("appcast.xml") }
    private var dmg: URL { dir.appendingPathComponent("GNote++.dmg") }

    private static let emptyChannel = """
    <?xml version="1.0" encoding="utf-8"?>
    <rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" xmlns:dc="http://purl.org/dc/elements/1.1/">
      <channel>
        <title>GNote++</title>
        <link>https://jcubillosz.github.io/gnote-plus-plus/appcast.xml</link>
        <description>GNote++ updates</description>
        <language>en</language>
      </channel>
    </rss>

    """

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("appcast-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Self.emptyChannel.write(to: appcast, atomically: true, encoding: .utf8)
        try Data(repeating: 0x2A, count: 1234).write(to: dmg)
        try writeChangelogs(version: "1.6.0", date: "2026-12-01")
        try writeInfoPlist(short: "1.6.0", bundle: "1.6.0")
        try writeSignUpdate(body: #"echo "sparkle:edSignature=\"RkFLRVNJRw==\" length=\"$(stat -f%z "$1")\"""#)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    private func writeChangelogs(version: String, date: String) throws {
        let cl = dir.appendingPathComponent("changelog")
        try FileManager.default.createDirectory(at: cl, withIntermediateDirectories: true)
        try "## \(version) — \(date)\n\n- **Actualizaciones** con Sparkle.\n  Segunda línea.\n\n## 1.5.0 — 2026-11-20\n\n- Vieja.\n"
            .write(to: cl.appendingPathComponent("es.md"), atomically: true, encoding: .utf8)
        try "## \(version) — \(date)\n\n- **Updates** with Sparkle ]]> tricky.\n\n## 1.5.0 — 2026-11-20\n\n- Old.\n"
            .write(to: cl.appendingPathComponent("en.md"), atomically: true, encoding: .utf8)
    }

    private func writeInfoPlist(short: String, bundle: String) throws {
        let plist: NSDictionary = ["CFBundleShortVersionString": short, "CFBundleVersion": bundle]
        try plist.write(to: dir.appendingPathComponent("Info.plist"))
    }

    private func writeSignUpdate(body: String) throws {
        let url = dir.appendingPathComponent("sign_update")
        try "#!/bin/bash\n\(body)\n".write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
    }

    private func run(version: String) throws -> (status: Int32, output: String) {
        let script = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("scripts/release_appcast.sh")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [script.path, dmg.path, version]
        var env = ProcessInfo.processInfo.environment
        env["SPARKLE_SIGN_UPDATE"] = dir.appendingPathComponent("sign_update").path
        env["APPCAST"] = appcast.path
        env["CHANGELOG_DIR"] = dir.appendingPathComponent("changelog").path
        env["INFO_PLIST"] = dir.appendingPathComponent("Info.plist").path
        process.environment = env
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func items() throws -> [XMLElement] {
        let doc = try XMLDocument(contentsOf: appcast)
        return try doc.nodes(forXPath: "/rss/channel/item") as? [XMLElement] ?? []
    }

    private func text(_ item: XMLElement, _ name: String) -> String? {
        item.elements(forName: name).first?.stringValue
    }

    func testAgregaElItemAlCanalVacio() throws {
        let result = try run(version: "1.6.0")
        XCTAssertEqual(result.status, 0, result.output)
        let all = try items()
        XCTAssertEqual(all.count, 1)
        let item = all[0]
        XCTAssertEqual(text(item, "title"), "GNote++ 1.6.0")
        XCTAssertEqual(text(item, "sparkle:version"), "1.6.0")
        XCTAssertEqual(text(item, "sparkle:shortVersionString"), "1.6.0")
        XCTAssertEqual(text(item, "sparkle:minimumSystemVersion"), "13.0")
        let enclosure = try XCTUnwrap(item.elements(forName: "enclosure").first)
        XCTAssertEqual(enclosure.attribute(forName: "url")?.stringValue,
                       "https://github.com/jcubillosz/gnote-plus-plus/releases/download/v1.6.0/GNote%2B%2B.dmg")
        XCTAssertEqual(enclosure.attribute(forName: "length")?.stringValue, "1234")
        XCTAssertEqual(enclosure.attribute(forName: "sparkle:edSignature")?.stringValue, "RkFLRVNJRw==")
        let descriptions = item.elements(forName: "description")
        XCTAssertEqual(descriptions.count, 2)
        // "]]>" en las notas no puede cortar el CDATA: tiene que volver entero al leer.
        XCTAssertEqual(descriptions[0].stringValue, "- **Updates** with Sparkle ]]> tricky.")
        XCTAssertEqual(descriptions[1].attribute(forName: "xml:lang")?.stringValue, "es")
        XCTAssertEqual(descriptions[1].stringValue, "- **Actualizaciones** con Sparkle.\n  Segunda línea.")
        XCTAssertEqual(descriptions[1].attribute(forName: "sparkle:format")?.stringValue, "markdown")
    }

    func testLaVersionNuevaVaPrimero() throws {
        XCTAssertEqual(try run(version: "1.6.0").status, 0)
        try writeChangelogs(version: "1.7.0", date: "2027-01-10")
        try writeInfoPlist(short: "1.7.0", bundle: "170")
        let result = try run(version: "1.7.0")
        XCTAssertEqual(result.status, 0, result.output)
        let all = try items()
        XCTAssertEqual(all.map { text($0, "sparkle:version") }, ["170", "1.6.0"])
        XCTAssertEqual(text(all[0], "sparkle:shortVersionString"), "1.7.0")
    }

    func testVersionRepetidaNoSeAgregaDosVeces() throws {
        XCTAssertEqual(try run(version: "1.6.0").status, 0)
        let before = try String(contentsOf: appcast)
        let result = try run(version: "1.6.0")
        XCTAssertNotEqual(result.status, 0)
        XCTAssertTrue(result.output.contains("ya tiene"), result.output)
        XCTAssertEqual(try String(contentsOf: appcast), before)
    }

    func testRechazaVersionDistintaDelInfoPlist() throws {
        try writeInfoPlist(short: "1.5.9", bundle: "1.5.9")
        let result = try run(version: "1.6.0")
        XCTAssertNotEqual(result.status, 0)
        XCTAssertEqual(try String(contentsOf: appcast), Self.emptyChannel)
    }

    func testRechazaSeccionSinFechaOFaltante() throws {
        let cl = dir.appendingPathComponent("changelog")
        try "## 1.6.0 — sin publicar\n\n- Algo.\n".write(to: cl.appendingPathComponent("es.md"), atomically: true, encoding: .utf8)
        let result = try run(version: "1.6.0")
        XCTAssertNotEqual(result.status, 0)
        XCTAssertTrue(result.output.contains("falta"), result.output)
        XCTAssertEqual(try String(contentsOf: appcast), Self.emptyChannel)
    }

    func testFalloDeSignUpdateNoTocaElAppcast() throws {
        try writeSignUpdate(body: "echo 'ERROR: no key in keychain' >&2; exit 1")
        let result = try run(version: "1.6.0")
        XCTAssertNotEqual(result.status, 0)
        XCTAssertEqual(try String(contentsOf: appcast), Self.emptyChannel)
    }

    func testLargoDistintoDelDMGSeRechaza() throws {
        try writeSignUpdate(body: #"echo 'sparkle:edSignature="QUJD" length="99"'"#)
        let result = try run(version: "1.6.0")
        XCTAssertNotEqual(result.status, 0)
        XCTAssertEqual(try String(contentsOf: appcast), Self.emptyChannel)
    }

    func testVersionMalFormadaSeRechaza() throws {
        for bad in ["v1.6.0", "1.6", "1.6.0-beta"] {
            let result = try run(version: bad)
            XCTAssertNotEqual(result.status, 0, bad)
        }
        XCTAssertEqual(try String(contentsOf: appcast), Self.emptyChannel)
    }
}
