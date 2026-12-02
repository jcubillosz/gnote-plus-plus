import XCTest
@testable import NppMacPOC

final class LargeFileTests: XCTestCase {
    func testThresholdEdges() {
        XCTAssertFalse(isLargeFile(byteCount: 50 * 1_048_576, thresholdMB: 50))
        XCTAssertTrue(isLargeFile(byteCount: 50 * 1_048_576 + 1, thresholdMB: 50))
    }

    func testClamp() {
        XCTAssertEqual(clampedLargeFileThreshold(0), 10)
        XCTAssertEqual(clampedLargeFileThreshold(5000), 1000)
        XCTAssertEqual(clampedLargeFileThreshold(50), 50)
    }

    func testConfirmationEdges() {
        XCTAssertFalse(needsLargeOpenConfirmation(byteCount: 500 * 1_048_576))
        XCTAssertTrue(needsLargeOpenConfirmation(byteCount: 500 * 1_048_576 + 1))
    }

    func testSampledUTF8DecodesWholeText() {
        let unit = "línea con ñandú y texto de relleno\n"
        let text = String(repeating: unit, count: 3_000_000 / unit.utf8.count + 1)
        let file = decodeWithDetectedEncoding(Data(text.utf8), sampleLimit: encodingDetectionSampleBytes)
        XCTAssertEqual(file.encoding, .utf8)
        XCTAssertEqual(file.text, text)
    }

    func testSampledLatin1DecodesWhole() {
        let unit = "camión año señal\n"
        let text = String(repeating: unit, count: 2_000_000 / unit.utf16.count + 1)
        let data = text.data(using: .isoLatin1)!
        let file = decodeWithDetectedEncoding(data, sampleLimit: encodingDetectionSampleBytes)
        XCTAssertNotEqual(file.encoding, .utf8)
        XCTAssertEqual(file.text, String(data: data, encoding: file.encoding))
        XCTAssertTrue(file.text.hasPrefix("camión año"))
        XCTAssertEqual(file.text.count, text.count)
    }
}

final class LargeFileBackupTests: XCTestCase {
    func testLargeFileIsNeverBackedUp() {
        XCTAssertFalse(shouldBackup(isLargeFile: true))
        XCTAssertTrue(shouldBackup(isLargeFile: false))
    }

    func testQuitPromptWithBackupOnlyCoversLargeFiles() {
        let dirty = [("a", false), ("big", true)]
        XCTAssertEqual(documentsNeedingQuitPrompt(dirty: dirty, backupCovered: true, isLarge: { $0.1 }).map(\.0), ["big"])
        XCTAssertEqual(documentsNeedingQuitPrompt(dirty: dirty, backupCovered: false, isLarge: { $0.1 }).map(\.0), ["a", "big"])
    }
}

final class QuitPlanTests: XCTestCase {
    func testBackupCoveredDiscardKeepsBackupsAndOnlyLargeListed() {
        let p = quitPlan(dirty: [("a", false), ("big", true)], backupCovered: true, isLarge: { $0.1 })
        XCTAssertEqual(p.listed.map(\.0), ["big"])
        XCTAssertFalse(p.discardMayDeleteBackups)
    }

    func testBackupFailedListsAllAndDiscardMayDelete() {
        let p = quitPlan(dirty: [("a", false), ("big", true)], backupCovered: false, isLarge: { $0.1 })
        XCTAssertEqual(p.listed.map(\.0), ["a", "big"])
        XCTAssertTrue(p.discardMayDeleteBackups)
    }
}
