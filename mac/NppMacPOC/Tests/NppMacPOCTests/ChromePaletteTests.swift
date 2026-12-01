import XCTest
import SwiftUI
@testable import NppMacPOC

final class ChromePaletteTests: XCTestCase {
    func testContrasteExtremos() throws {
        XCTAssertEqual(try XCTUnwrap(contrastRatio("000000", "FFFFFF")), 21, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(contrastRatio("#FFFFFF", "000000")), 21, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(contrastRatio("BA9C80", "BA9C80")), 1, accuracy: 1e-9)
    }

    func testContrasteInvalido() {
        XCTAssertNil(contrastRatio("FFF", "000000"))
        XCTAssertNil(contrastRatio("000000", "GGGGGG"))
        XCTAssertNil(contrastRatio("", ""))
    }

    func testSombreado() {
        XCTAssertEqual(shadedHex("000000", by: 1), "FFFFFF")
        XCTAssertEqual(shadedHex("FFFFFF", by: -1), "000000")
        XCTAssertEqual(shadedHex("#808080", by: 0), "808080")
        XCTAssertNil(shadedHex("xyz", by: 0.1))
    }

    func testTextoLegibleUsaElDelTema() throws {
        let palette = try XCTUnwrap(ChromePalette.resolve(
            ThemeChromeHex(editorBack: "272822", marginBack: "2E3436", text: "F8F8F2", selection: "49483E")))
        XCTAssertTrue(palette.isThemed)
        XCTAssertEqual(palette.text, Color(hexRGB: "F8F8F2"))
        XCTAssertEqual(palette.raisedBackground, Color(hexRGB: "2E3436"))
        // Selección de bajo contraste (1,6:1): el punto de "sin guardar" usa el acento del sistema.
        XCTAssertEqual(palette.accent, Color.accentColor)
        XCTAssertEqual(palette.selection, Color(hexRGB: "49483E"))
    }

    func testMezcla() {
        XCTAssertEqual(blendedHex("FFFFFF", over: "000000", opacity: 1), "FFFFFF")
        XCTAssertEqual(blendedHex("FFFFFF", over: "000000", opacity: 0), "000000")
        XCTAssertEqual(blendedHex("#FF0000", over: "0000FF", opacity: 0.5), "800080")
        XCTAssertNil(blendedHex("FFF", over: "000000", opacity: 0.5))
    }

    func testSecundarioAtenuadoSiSeLee() throws {
        let palette = try XCTUnwrap(ChromePalette.resolve(
            ThemeChromeHex(editorBack: "272822", marginBack: "2E3436", text: "F8F8F2", selection: "49483E")))
        XCTAssertEqual(palette.secondaryText, Color(hexRGB: "F8F8F2").opacity(0.65))
    }

    func testSecundarioJustoEnElLimiteUsaElTextoPleno() throws {
        // 6A6A6A da ~4,7:1 sobre F0F0F0: el texto pasa, pero atenuado al 65 % o al 80 % no.
        let palette = try XCTUnwrap(ChromePalette.resolve(
            ThemeChromeHex(editorBack: "FFFFFF", marginBack: "F0F0F0", text: "6A6A6A", selection: "0000FF")))
        XCTAssertEqual(palette.text, Color(hexRGB: "6A6A6A"))
        XCTAssertEqual(palette.secondaryText, Color(hexRGB: "6A6A6A"))
    }

    func testSecundarioDeLosTemasIncluidosSeLee() throws {
        for theme in ThemeCatalog.all {
            guard let hex = ThemeCatalog.chromeHex(theme), let palette = ChromePalette.resolve(hex),
                  palette.secondaryText != nil, palette.secondaryText != palette.text else { continue }
            // Margen igual al fondo: `resolve` lo separa con el mismo sombreado.
            let shaded = shadedHex(hex.editorBack, by: isDarkBackground(hex: hex.editorBack) ? 0.06 : -0.05)
            let margin = palette.raisedBackground == Color(hexRGB: hex.marginBack) ? hex.marginBack : try XCTUnwrap(shaded)
            let opacity = try XCTUnwrap(ChromePalette.secondaryTextOpacities.first {
                palette.secondaryText == Color(hexRGB: hex.text).opacity($0)
            }, theme.id)
            for back in [hex.editorBack, margin] {
                let seen = try XCTUnwrap(blendedHex(hex.text, over: back, opacity: opacity))
                XCTAssertGreaterThanOrEqual(try XCTUnwrap(contrastRatio(seen, back)), ChromePalette.minimumTextContrast, theme.id)
            }
        }
    }

    func testSinTemaLosEstilosSonLosJerarquicos() {
        XCTAssertNil(ChromePalette.system.text)
        XCTAssertNil(ChromePalette.system.secondaryText)
        XCTAssertFalse(ChromePalette.system.isThemed)
    }

    func testTextoIlegibleCaeAlDelSistema() throws {
        // Solarized-light: 657B83 sobre el margen EEE8D5 da ~3,7:1.
        let palette = try XCTUnwrap(ChromePalette.resolve(
            ThemeChromeHex(editorBack: "FDF6E3", marginBack: "EEE8D5", text: "657B83", selection: "073642")))
        XCTAssertTrue(palette.isThemed)
        XCTAssertNil(palette.text)
        XCTAssertNil(palette.secondaryText)
        XCTAssertEqual(palette.background, Color(hexRGB: "FDF6E3"))
    }

    func testMargenIgualAlFondoSeSepara() throws {
        let palette = try XCTUnwrap(ChromePalette.resolve(
            ThemeChromeHex(editorBack: "1E1E1E", marginBack: "1E1E1E", text: "D4D4D4", selection: "264F78")))
        XCTAssertNotEqual(palette.raisedBackground, palette.background)
    }

    func testColoresInvalidosDanNil() {
        XCTAssertNil(ChromePalette.resolve(ThemeChromeHex(editorBack: "zz", marginBack: "000000", text: "FFFFFF", selection: "000000")))
    }

    func testFromThemeConXMLIlegible() throws {
        let xml = """
        <?xml version="1.0" encoding="UTF-8" ?>
        <NotepadPlus><GlobalStyles>
        <WidgetStyle name="Default Style" styleID="32" fgColor="777777" bgColor="808080" />
        <WidgetStyle name="Selected text colour" styleID="0" bgColor="000000" />
        <WidgetStyle name="Line number margin" styleID="33" fgColor="000000" bgColor="888888" />
        </GlobalStyles></NotepadPlus>
        """
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("chrome-\(UUID().uuidString).xml")
        try xml.write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        let theme = EditorTheme(id: url.lastPathComponent, displayName: "x", xmlPath: url.path, isDark: false)
        let palette = try XCTUnwrap(ChromePalette.from(theme: theme))
        XCTAssertNil(palette.text)
        XCTAssertEqual(palette.raisedBackground, Color(hexRGB: "888888"))
    }

    func testFromThemeSinEstiloPorDefectoEsNil() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("chrome-\(UUID().uuidString).xml")
        try "<NotepadPlus><GlobalStyles/></NotepadPlus>".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        XCTAssertNil(ChromePalette.from(theme: EditorTheme(id: "x", displayName: "x", xmlPath: url.path, isDark: true)))
    }

    func testTemasIncluidosTienenPaleta() {
        for theme in ThemeCatalog.all {
            XCTAssertNotNil(ChromePalette.from(theme: theme), theme.id)
        }
    }
}
