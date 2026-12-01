import XCTest
@testable import NppMacPOC

final class ThemeAndLanguageTests: XCTestCase {
    func testLuminanciaExtremos() throws {
        XCTAssertEqual(try XCTUnwrap(relativeLuminance(hex: "000000")), 0, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(relativeLuminance(hex: "FFFFFF")), 1, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(relativeLuminance(hex: "#ff0000")), 0.2126, accuracy: 1e-9)
    }

    func testLuminanciaFormato() {
        XCTAssertNotNil(relativeLuminance(hex: " #1E1E1E "))
        XCTAssertNil(relativeLuminance(hex: "FFF"))
        XCTAssertNil(relativeLuminance(hex: "GGGGGG"))
        XCTAssertNil(relativeLuminance(hex: ""))
        XCTAssertNil(relativeLuminance(hex: "#FFFFFFF"))
    }

    func testFondoOscuro() {
        XCTAssertTrue(isDarkBackground(hex: "1E1E1E"))
        XCTAssertTrue(isDarkBackground(hex: "000000"))
        XCTAssertFalse(isDarkBackground(hex: "FFFFFF"))
        // Navajo (0.358) es claro: el umbral es 0.25, no 0.4.
        XCTAssertFalse(isDarkBackground(hex: "BA9C80"))
        XCTAssertFalse(isDarkBackground(hex: "inválido"))
    }

    func testAppleLanguages() {
        XCTAssertNil(appleLanguagesValue(for: .system))
        XCTAssertEqual(appleLanguagesValue(for: .es), ["es"])
        XCTAssertEqual(appleLanguagesValue(for: .en), ["en"])
        XCTAssertEqual(AppLanguage.allCases.filter { appleLanguagesValue(for: $0) != nil }.count, 2)
    }
}
