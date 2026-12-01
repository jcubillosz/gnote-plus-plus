import AppKit
import SwiftUI

enum AppearanceMode: String, CaseIterable {
    case system, light, dark

    var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}

/// Fija la apariencia de la app según `appearance.mode`; el `colorScheme` de SwiftUI la sigue.
@MainActor
func applyAppearance(_ mode: AppearanceMode? = nil) {
    let mode = mode ?? AppearanceMode(rawValue: UserDefaults.standard.string(forKey: "appearance.mode") ?? "") ?? .system
    NSApp?.appearance = mode.nsAppearance
}

/// Tema claro u oscuro elegido en preferencias según el esquema efectivo. Lee UserDefaults
/// directo (no la instancia de EditorPreferences) para servir también a vistas sin ella.
func editorTheme(for colorScheme: ColorScheme) -> EditorTheme {
    let defaults = UserDefaults.standard
    if colorScheme == .dark {
        return ThemeCatalog.theme(id: defaults.string(forKey: "theme.dark") ?? "").flatMap { $0.isDark ? $0 : nil } ?? .dark
    }
    return ThemeCatalog.theme(id: defaults.string(forKey: "theme.light") ?? "").flatMap { $0.isDark ? nil : $0 } ?? .light
}
