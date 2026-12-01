// Colores de la interfaz (pestañas, sidebar, barras) derivados del tema del editor.
import SwiftUI

// BEGIN-PURE
/// Razón de contraste WCAG entre dos colores `"RRGGBB"`: 1 (iguales) a 21 (negro/blanco).
func contrastRatio(_ a: String, _ b: String) -> Double? {
    guard let la = relativeLuminance(hex: a), let lb = relativeLuminance(hex: b) else { return nil }
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
}

/// Aclara (`amount` > 0) u oscurece (< 0) un color `"RRGGBB"` mezclándolo con blanco o negro.
func shadedHex(_ hex: String, by amount: Double) -> String? {
    var digits = hex.trimmingCharacters(in: .whitespaces)
    if digits.hasPrefix("#") { digits.removeFirst() }
    guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
    let target: Double = amount >= 0 ? 255 : 0
    // `.magnitude`, no `abs`: con interop C++ el `abs(double)` de libc++ entra en conflicto y Swift 6.1
    // (Xcode 16, el del CI) no desambigua.
    let t: Double = min(amount.magnitude, 1)
    // Pasos con tipo explícito: en una sola expresión Swift 6.1 no termina de inferir los tipos.
    let channels: [UInt32] = [(value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF]
    let parts: [Int] = channels.map { channel in
        let current = Double(channel)
        let mixed: Double = current + (target - current) * t
        return Int(mixed.rounded())
    }
    return String(format: "%02X%02X%02X", parts[0], parts[1], parts[2])
}

/// Color `"RRGGBB"` que se ve al pintar `foreground` con opacidad `opacity` sobre `background`.
func blendedHex(_ foreground: String, over background: String, opacity: Double) -> String? {
    func components(_ hex: String) -> [Double]? {
        var digits = hex.trimmingCharacters(in: .whitespaces)
        if digits.hasPrefix("#") { digits.removeFirst() }
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
        return [(value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF].map(Double.init)
    }
    guard let fg = components(foreground), let bg = components(background) else { return nil }
    let t = min(max(opacity, 0), 1)
    let parts = zip(fg, bg).map { Int(($0 * t + $1 * (1 - t)).rounded()) }
    return String(format: "%02X%02X%02X", parts[0], parts[1], parts[2])
}
// END-PURE

/// Colores crudos del tema que usa la interfaz, en `"RRGGBB"`.
struct ThemeChromeHex: Equatable {
    var editorBack: String
    var marginBack: String
    var text: String
    var selection: String
}

struct ChromePalette: Equatable {
    /// Fondo del editor: pestaña activa, breadcrumbs.
    var background: Color
    /// Fondo del margen de números de línea: barras, sidebar, pestañas inactivas.
    var raisedBackground: Color
    /// Texto del tema; nil = el estilo jerárquico del sistema (`textStyle`).
    var text: Color?
    var secondaryText: Color?
    /// Puntos e indicadores (cambios sin guardar).
    var accent: Color
    /// Relleno de filas resaltadas (sidebar).
    var selection: Color
    /// `false` = los colores de siempre (materiales y colores del sistema).
    var isThemed: Bool

    static let system = ChromePalette(
        background: Color(nsColor: .textBackgroundColor), raisedBackground: Color(nsColor: .windowBackgroundColor),
        text: nil, secondaryText: nil, accent: .accentColor, selection: .accentColor, isThemed: false)

    /// Sin color del tema van `.primary`/`.secondary` jerárquicos, no `Color.primary`/`.secondary`:
    /// sobre `.bar`/`.regularMaterial` los jerárquicos se pintan con vibrancia y los `Color` no.
    var textStyle: AnyShapeStyle { text.map { AnyShapeStyle($0) } ?? AnyShapeStyle(HierarchicalShapeStyle.primary) }
    var secondaryTextStyle: AnyShapeStyle {
        secondaryText.map { AnyShapeStyle($0) } ?? AnyShapeStyle(HierarchicalShapeStyle.secondary)
    }

    /// Opacidades probadas para el texto secundario, de la más tenue a la más plena.
    static let secondaryTextOpacities = [0.65, 0.8]

    /// Mínimo WCAG AA para texto normal.
    static let minimumTextContrast = 4.5
    /// Mínimo WCAG para elementos gráficos (el punto de "sin guardar").
    static let minimumGraphicContrast = 3.0

    static func resolve(_ hex: ThemeChromeHex) -> ChromePalette? {
        guard let marginToEditor = contrastRatio(hex.editorBack, hex.marginBack),
              contrastRatio(hex.selection, hex.editorBack) != nil else { return nil }
        // Temas con margen del mismo color que el editor (VSCodeDarkPlus): la pestaña activa no se
        // distinguiría de las demás, así que el margen se separa un poco del fondo.
        var margin = hex.marginBack
        if marginToEditor < 1.1 {
            let dark = isDarkBackground(hex: hex.editorBack)
            margin = shadedHex(hex.editorBack, by: dark ? 0.06 : -0.05) ?? margin
        }
        // Texto ilegible sobre alguno de los dos fondos: el del sistema (el esquema de la app
        // coincide siempre con el del tema, así que .primary se lee sobre ese fondo).
        let textContrast = min(contrastRatio(hex.text, hex.editorBack) ?? 0, contrastRatio(hex.text, margin) ?? 0)
        let readable = textContrast >= minimumTextContrast
        // La selección suele estar pensada para verse apenas sobre el fondo (Monokai: 1,6:1); como
        // punto de color se perdería, y ahí va el acento del sistema.
        let selectionContrast = min(contrastRatio(hex.selection, hex.editorBack) ?? 0, contrastRatio(hex.selection, margin) ?? 0)
        let text = Color(hexRGB: hex.text)
        // El secundario es el texto atenuado y también tiene que leerse sobre los dos fondos; si
        // ninguna opacidad alcanza, va el texto pleno (que ya pasó el chequeo).
        let secondaryOpacity = secondaryTextOpacities.first { opacity in
            [hex.editorBack, margin].allSatisfy { back in
                guard let seen = blendedHex(hex.text, over: back, opacity: opacity) else { return false }
                return (contrastRatio(seen, back) ?? 0) >= minimumTextContrast
            }
        }
        return ChromePalette(
            background: Color(hexRGB: hex.editorBack), raisedBackground: Color(hexRGB: margin),
            text: readable ? text : nil,
            secondaryText: readable ? secondaryOpacity.map { text.opacity($0) } ?? text : nil,
            accent: selectionContrast >= minimumGraphicContrast ? Color(hexRGB: hex.selection) : .accentColor,
            selection: Color(hexRGB: hex.selection), isThemed: true)
    }

    private static let cacheLock = NSLock()
    nonisolated(unsafe) private static var cache: [String: ChromePalette?] = [:]

    /// Paleta del tema, o nil si su XML no trae los colores (la interfaz queda como siempre).
    /// La caché por ruta no se invalida: todos los temas son recursos del bundle (`ThemeCatalog`
    /// los carga una vez), que no cambian con la app abierta.
    static func from(theme: EditorTheme) -> ChromePalette? {
        let key = theme.xmlPath
        cacheLock.lock()
        if let cached = cache[key] { cacheLock.unlock(); return cached }
        cacheLock.unlock()
        let palette = ThemeCatalog.chromeHex(theme).flatMap(resolve)
        cacheLock.lock(); cache[key] = .some(palette); cacheLock.unlock()
        return palette
    }

    /// Fondo de barra: el del tema o, sin tema, el material de siempre.
    func raised<S: ShapeStyle>(or system: S) -> AnyShapeStyle {
        isThemed ? AnyShapeStyle(raisedBackground) : AnyShapeStyle(system)
    }

    /// Fila resaltada: sin tema, el acento con la opacidad de siempre; con tema, la selección del
    /// editor más opaca (el acento a 0,15 se pierde sobre fondos de tema oscuros).
    func rowFill(_ systemOpacity: Double) -> Color {
        isThemed ? selection.opacity(min(1, systemOpacity * 2)) : Color.accentColor.opacity(systemOpacity)
    }
}

extension View {
    /// Color de texto del tema solo si lo hay: sin él la vista conserva el estilo heredado (texto
    /// invertido en la fila seleccionada, vibrancia sobre materiales), como antes de los temas.
    @ViewBuilder func themedForeground(_ color: Color?) -> some View {
        if let color { foregroundStyle(color) } else { self }
    }
}

private struct ChromePaletteKey: EnvironmentKey {
    static let defaultValue = ChromePalette.system
}

extension EnvironmentValues {
    var chromePalette: ChromePalette {
        get { self[ChromePaletteKey.self] }
        set { self[ChromePaletteKey.self] = newValue }
    }
}

extension Color {
    init(hexRGB hex: String) {
        let value = UInt32(hex.trimmingCharacters(in: CharacterSet(charactersIn: "# ")), radix: 16) ?? 0
        self.init(.sRGB, red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255, opacity: 1)
    }
}
