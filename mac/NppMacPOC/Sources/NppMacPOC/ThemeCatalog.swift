// Catálogo de temas del editor (XML de Notepad++) clasificados en claros y oscuros.
import Foundation
import SwiftUI

// BEGIN-PURE
/// Luminancia relativa sRGB (WCAG) de un color `"RRGGBB"` (con o sin `#`).
func relativeLuminance(hex: String) -> Double? {
    var digits = hex.trimmingCharacters(in: .whitespaces)
    if digits.hasPrefix("#") { digits.removeFirst() }
    guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
    func linear(_ component: UInt32) -> Double {
        let c = Double(component) / 255
        return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear((value >> 16) & 0xFF) + 0.7152 * linear((value >> 8) & 0xFF) + 0.0722 * linear(value & 0xFF)
}

func isDarkBackground(hex: String) -> Bool {
    guard let luminance = relativeLuminance(hex: hex) else { return false }
    // 0.25 y no 0.4: Navajo (fondo beige BA9C80, 0.358) es un tema claro; el oscuro más
    // luminoso del catálogo (MossyLawn) da 0.125.
    return luminance < 0.25
}
// END-PURE

struct EditorTheme: Identifiable, Equatable {
    let id: String
    let displayName: String
    let xmlPath: String
    let isDark: Bool

    /// Estilos propios del port para lenguajes que el tema de Notepad++ no define.
    /// Se consulta después de `xmlPath`, en cascada.
    var overlayXmlPath: String {
        Bundle.appResources.url(forResource: isDark ? "stylers.mac-extra.dark" : "stylers.mac-extra.light",
                          withExtension: "xml")!.path
    }

    static let defaultLightID = "Default"
    static let defaultDarkID = "VSCodeDarkPlus"

    /// Temas base (los de siempre): también son la reserva de colores de los demás.
    static var light: EditorTheme { ThemeCatalog.theme(id: defaultLightID)! }
    static var dark: EditorTheme { ThemeCatalog.theme(id: defaultDarkID)! }

    /// Tema base del mismo tipo, para colores que este tema no define.
    var base: EditorTheme { isDark ? .dark : .light }
}

enum ThemeCatalog {
    static let all: [EditorTheme] = load()

    static func theme(id: String) -> EditorTheme? { all.first { $0.id == id } }
    static var light: [EditorTheme] { all.filter { !$0.isDark } }
    static var dark: [EditorTheme] { all.filter { $0.isDark } }

    private static func load() -> [EditorTheme] {
        var themes: [EditorTheme] = []
        func add(id: String, url: URL?) {
            guard let url, !themes.contains(where: { $0.id == id }) else { return }
            themes.append(EditorTheme(id: id, displayName: id, xmlPath: url.path, isDark: classify(url)))
        }
        add(id: EditorTheme.defaultLightID, url: Bundle.appResources.url(forResource: "stylers.model", withExtension: "xml"))
        add(id: EditorTheme.defaultDarkID, url: Bundle.appResources.url(forResource: "VSCodeDarkPlus", withExtension: "xml"))
        add(id: "DarkModeDefault", url: Bundle.appResources.url(forResource: "DarkModeDefault", withExtension: "xml"))
        let bundled = (Bundle.appResources.urls(forResourcesWithExtension: "xml", subdirectory: "themes") ?? [])
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        for url in bundled {
            add(id: url.deletingPathExtension().lastPathComponent, url: url)
        }
        return themes
    }

    private static func classify(_ url: URL) -> Bool {
        guard let document = try? XMLDocument(contentsOf: url, options: []) else { return false }
        let candidates = ["//GlobalStyles/WidgetStyle[@name='Default Style']/@bgColor", "//GlobalStyles/WidgetStyle/@bgColor"]
        for xpath in candidates {
            if let hex = (try? document.nodes(forXPath: xpath))?.first?.stringValue {
                return isDarkBackground(hex: hex)
            }
        }
        return false
    }
}

enum IconSet: String, CaseIterable {
    case gnote, system
}

extension ThemeCatalog {
    private static let swatchLock = NSLock()
    nonisolated(unsafe) private static var swatchCache: [String: [Color]] = [:]

    /// Fondo, texto, comentario, palabra clave y selección del tema, leídos de su XML (con caché).
    static func themeSwatch(_ theme: EditorTheme) -> [Color] {
        swatchLock.lock()
        if let cached = swatchCache[theme.id] { swatchLock.unlock(); return cached }
        swatchLock.unlock()
        let document = try? XMLDocument(contentsOf: URL(fileURLWithPath: theme.xmlPath), options: [])
        func attr(_ xpath: String, _ name: String) -> String? {
            ((try? document?.nodes(forXPath: xpath))?.first as? XMLElement)?.attribute(forName: name)?.stringValue
        }
        let global = "//GlobalStyles/WidgetStyle[@name='Default Style']"
        let cpp = "//LexerType[@name='cpp']/WordsStyle"
        let bg = attr(global, "bgColor") ?? (theme.isDark ? "1E1E1E" : "FFFFFF")
        let fg = attr(global, "fgColor") ?? (theme.isDark ? "D4D4D4" : "000000")
        let comment = attr("\(cpp)[@name='COMMENT']", "fgColor") ?? fg
        let keyword = attr("\(cpp)[@name='INSTRUCTION WORD']", "fgColor") ?? fg
        let selection = attr("//GlobalStyles/WidgetStyle[@name='Selected text colour']", "bgColor") ?? bg
        let colors = [bg, fg, comment, keyword, selection].map { Color(hex: $0) }
        swatchLock.lock(); swatchCache[theme.id] = colors; swatchLock.unlock()
        return colors
    }
}

extension ThemeCatalog {
    /// Fondo y texto del editor, fondo del margen de números y selección, leídos del XML. nil si
    /// el tema no define el estilo por defecto; margen y selección caen al fondo / al tema base.
    static func chromeHex(_ theme: EditorTheme) -> ThemeChromeHex? {
        func widget(_ path: String) -> (String, String) -> String? {
            let document = try? XMLDocument(contentsOf: URL(fileURLWithPath: path), options: [])
            return { name, attribute in
                let xpath = "//GlobalStyles/WidgetStyle[@name='\(name)']"
                return ((try? document?.nodes(forXPath: xpath))?.first as? XMLElement)?.attribute(forName: attribute)?.stringValue
            }
        }
        let style = widget(theme.xmlPath)
        guard let editorBack = style("Default Style", "bgColor"), let text = style("Default Style", "fgColor") else { return nil }
        let selection = style("Selected text colour", "bgColor")
            ?? (theme.xmlPath == theme.base.xmlPath ? nil : widget(theme.base.xmlPath)("Selected text colour", "bgColor"))
            ?? editorBack
        return ThemeChromeHex(editorBack: editorBack, marginBack: style("Line number margin", "bgColor") ?? editorBack,
                              text: text, selection: selection)
    }
}

private extension Color {
    init(hex: String) {
        let value = UInt32(hex.trimmingCharacters(in: CharacterSet(charactersIn: "# ")), radix: 16) ?? 0
        self.init(.sRGB, red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255, opacity: 1)
    }
}
