import XCTest
@testable import NppMacPOC

final class ResourceBundleTests: XCTestCase {
    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ResourceBundleTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDir)
    }

    func testFindsBundleInsideResourcesDirectory() throws {
        let bundleURL = tempDir.appendingPathComponent(resourceBundleName, isDirectory: true)
        try FileManager.default.createDirectory(at: bundleURL, withIntermediateDirectories: true)
        let bundle = try XCTUnwrap(resourceBundle(in: tempDir))
        XCTAssertEqual(bundle.bundleURL.standardizedFileURL.lastPathComponent, resourceBundleName)
    }

    func testMissingBundleIsNil() {
        XCTAssertNil(resourceBundle(in: tempDir))
    }

    func testNilResourcesDirectoryIsNil() {
        XCTAssertNil(resourceBundle(in: nil))
    }

    func testResourceBundleNameMatchesSwiftPMBundle() {
        XCTAssertEqual(resourceBundleName, "NppMacPOC_NppMacPOC.bundle")
    }

    /// `Bundle.module` solo encuentra el bundle en la raíz del .app o en la carpeta `.build` de la
    /// máquina que compiló: fuera de esta Mac la app moría al arrancar. Nadie debe volver a usarlo
    /// directo; todo pasa por `Bundle.appResources`.
    func testSourcesDoNotUseBundleModuleDirectly() throws {
        let sources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/NppMacPOC", isDirectory: true)
        let files = try XCTUnwrap(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        XCTAssertFalse(files.isEmpty)
        var offenders: [String] = []
        for file in files where file.lastPathComponent != "ResourceBundle.swift" {
            let text = try String(contentsOf: file, encoding: .utf8)
            if text.contains("Bundle.module") || text.contains("bundle: .module") {
                offenders.append(file.lastPathComponent)
            }
        }
        XCTAssertEqual(offenders, [], "Usar Bundle.appResources, no Bundle.module")
    }
}
