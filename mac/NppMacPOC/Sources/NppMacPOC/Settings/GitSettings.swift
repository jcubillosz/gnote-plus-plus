import SwiftUI

struct GitSettings: View {
    @ObservedObject var preferences: EditorPreferences
    let tabs: TabsViewModel

    var body: some View {
        Form {
            Section(L("Git")) {
                Toggle(L("Mostrar cambios de git"), isOn: Binding(
                    get: { preferences.showGitGutter },
                    set: { preferences.showGitGutter = $0; tabs.gitGutter.refreshNow(document: tabs.activeDocument, editor: tabs.editor) }
                ))
                Toggle(L("Blame en línea"), isOn: Binding(
                    get: { preferences.showInlineBlame },
                    set: { SettingsActions.setInlineBlame($0, preferences: preferences, tabs: tabs) }
                ))
            }
        }
        .formStyle(.grouped)
    }
}
