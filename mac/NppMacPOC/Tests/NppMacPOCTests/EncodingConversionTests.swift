import XCTest
@testable import NppMacPOC

final class EncodingConversionTests: XCTestCase {
    func testLatin1ReportsEmoji() {
        let r = firstUnrepresentableCharacter(in: "hola\nañ😀", encoding: .isoLatin1)
        XCTAssertEqual(r, UnrepresentableCharacter(line: 2, column: 3, character: "😀"))
    }
    func testUTF8AlwaysRepresentable() {
        XCTAssertNil(firstUnrepresentableCharacter(in: "hola\nañ😀", encoding: .utf8))
    }
    func testASCIIPlain() {
        XCTAssertNil(firstUnrepresentableCharacter(in: "abc", encoding: .ascii))
    }
    func testCRLFCountsOneBreak() {
        let r = firstUnrepresentableCharacter(in: "a\r\nñ", encoding: .ascii)
        XCTAssertEqual(r, UnrepresentableCharacter(line: 2, column: 1, character: "ñ"))
    }
    func testStringEncodingNamed() {
        XCTAssertEqual(stringEncoding(named: "ISO-8859-1"), .isoLatin1)
        XCTAssertNil(stringEncoding(named: "nada"))
    }
    func testEffectiveDirty() {
        XCTAssertFalse(effectiveDirty(scintillaModified: false, pendingEncodingConversion: false))
        XCTAssertTrue(effectiveDirty(scintillaModified: true, pendingEncodingConversion: false))
        XCTAssertTrue(effectiveDirty(scintillaModified: false, pendingEncodingConversion: true))
    }

    func testPendingConversionTarget() {
        XCTAssertEqual(pendingConversionTarget(savedEncodingName: "UTF-8", pending: true), .utf8)
        XCTAssertNil(pendingConversionTarget(savedEncodingName: "UTF-8", pending: nil))
        XCTAssertNil(pendingConversionTarget(savedEncodingName: "UTF-8", pending: false))
        XCTAssertNil(pendingConversionTarget(savedEncodingName: nil, pending: true))
        XCTAssertNil(pendingConversionTarget(savedEncodingName: "nada", pending: true))
    }
    func testSessionTabSinCampoDecodificaComoNil() throws {
        let old = Data(#"{"encodingName":"ISO-8859-1","eol":0}"#.utf8)
        let tab = try JSONDecoder().decode(SessionStore.Snapshot.Tab.self, from: old)
        XCTAssertNil(tab.pendingEncodingConversion)
        XCTAssertEqual(tab.encodingName, "ISO-8859-1")
    }
    func testSessionTabConservaConversionPendiente() throws {
        let tab = SessionStore.Snapshot.Tab(encodingName: "UTF-8", pendingEncodingConversion: true)
        let decoded = try JSONDecoder().decode(SessionStore.Snapshot.Tab.self, from: JSONEncoder().encode(tab))
        XCTAssertEqual(decoded.pendingEncodingConversion, true)
        XCTAssertEqual(decoded.encodingName, "UTF-8")
    }
}
