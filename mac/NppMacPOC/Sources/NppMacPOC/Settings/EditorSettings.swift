import SwiftUI

struct EditorSettings: View {
    @ObservedObject var preferences: EditorPreferences
    let tabs: TabsViewModel

    var body: some View {
        Form {
            Section(L("Indentación")) {
                Toggle(L("Usar tabs (en vez de espacios)"), isOn: Binding(
                    get: { preferences.useTabs },
                    set: { preferences.useTabs = $0; preferences.applyEditingOptions(to: tabs.editor) }
                ))
                Stepper(value: Binding(
                    get: { preferences.tabWidth },
                    set: { preferences.tabWidth = $0; preferences.applyEditingOptions(to: tabs.editor) }
                ), in: 1...8) {
                    Text(L("Ancho de tab: \(preferences.tabWidth)"))
                }
                Stepper(value: Binding(
                    get: { preferences.largeFileThresholdMB },
                    set: { preferences.largeFileThresholdMB = clampedLargeFileThreshold($0) }
                ), in: 10...1000, step: 10) {
                    Text(L("Archivo grande desde: \(preferences.largeFileThresholdMB) MB"))
                }
                Toggle(L("Indentación automática"), isOn: $preferences.autoIndent)
            }
            Section(L("Escritura")) {
                Toggle(L("Autocerrar paréntesis y comillas"), isOn: $preferences.autoCloseBrackets)
                Toggle(L("Autocompletar"), isOn: $preferences.autoComplete)
                Toggle(L("Expandir fragmentos con Tab"), isOn: $preferences.snippetsEnabled)
            }
            Section(L("Guardar")) {
                Toggle(L("Recortar espacios finales al guardar"), isOn: $preferences.trimTrailingWhitespaceOnSave)
            }
        }
        .formStyle(.grouped)
    }
}
