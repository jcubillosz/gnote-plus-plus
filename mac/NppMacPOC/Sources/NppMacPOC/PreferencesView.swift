import SwiftUI
import AppKit

enum SettingsTab: String, CaseIterable {
    case general, appearance, font, editor, view, markdown, git

    static let defaultsKey = "settings.selectedTab"
}

/// Fija la pestaña antes de abrir: la vista la lee de UserDefaults vía @AppStorage.
@MainActor
func openSettings(tab: SettingsTab) {
    UserDefaults.standard.set(tab.rawValue, forKey: SettingsTab.defaultsKey)
    NSApp.activate(ignoringOtherApps: true)
    // macOS 14 renombró la acción; en 13 solo existe showPreferencesWindow:.
    if !NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil) {
        NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
    }
}

/// Aplicación compartida entre el menú y Ajustes para los ajustes que siguen en ambos.
@MainActor
enum SettingsActions {
    static func setInlineBlame(_ on: Bool, preferences: EditorPreferences, tabs: TabsViewModel) {
        preferences.showInlineBlame = on
        tabs.gitBlame.caretMoved(document: tabs.activeDocument, editor: tabs.editor)
    }

    static func setZoom(_ zoom: Int, preferences: EditorPreferences, tabs: TabsViewModel) {
        preferences.zoom = zoom
        preferences.applyEditingOptions(to: tabs.editor)
    }
}

struct PreferencesView: View {
    @AppStorage("appearance.iconSet") private var iconSet: String = IconSet.gnote.rawValue
    @ObservedObject var preferences: EditorPreferences
    let tabs: TabsViewModel
    @AppStorage(SettingsTab.defaultsKey) private var selectedTab = SettingsTab.general.rawValue

    var body: some View {
        TabView(selection: $selectedTab) {
            GeneralSettings(preferences: preferences, tabs: tabs)
                .tabItem { Label { Text(L("General")) } icon: { GIcon.image(.settingsGeneral, iconSet: iconSet) } }
                .tag(SettingsTab.general.rawValue)
            AppearanceSettings(preferences: preferences)
                .tabItem { Label { Text(L("Apariencia")) } icon: { GIcon.image(.settingsAppearance, iconSet: iconSet) } }
            .tag(SettingsTab.appearance.rawValue)
            FontSettings(preferences: preferences, tabs: tabs)
                .tabItem { Label { Text(L("Fuente")) } icon: { GIcon.image(.settingsFont, iconSet: iconSet) } }
                .tag(SettingsTab.font.rawValue)
            EditorSettings(preferences: preferences, tabs: tabs)
                .tabItem { Label { Text(L("Editor")) } icon: { GIcon.image(.settingsEditor, iconSet: iconSet) } }
                .tag(SettingsTab.editor.rawValue)
            ViewSettings(preferences: preferences, tabs: tabs)
                .tabItem { Label { Text(L("Vista")) } icon: { GIcon.image(.settingsView, iconSet: iconSet) } }
                .tag(SettingsTab.view.rawValue)
            MarkdownSettings(preferences: preferences)
                .tabItem { Label { Text(L("Markdown")) } icon: { GIcon.image(.settingsMarkdown, iconSet: iconSet) } }
                .tag(SettingsTab.markdown.rawValue)
            GitSettings(preferences: preferences, tabs: tabs)
                .tabItem { Label { Text(L("Git")) } icon: { GIcon.image(.settingsGit, iconSet: iconSet) } }
                .tag(SettingsTab.git.rawValue)
        }
        .frame(width: 520)
        .fixedSize(horizontal: false, vertical: true)
    }
}
