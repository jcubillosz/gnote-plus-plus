import SwiftUI

struct ViewSettings: View {
    @ObservedObject var preferences: EditorPreferences
    let tabs: TabsViewModel
    @AppStorage(SmartHighlighter.enabledDefaultsKey) private var smartHighlightEnabled = true

    var body: some View {
        Form {
            Section(L("Márgenes")) {
                Toggle(L("Números de línea"), isOn: Binding(
                    get: { preferences.showLineNumbers },
                    set: { preferences.showLineNumbers = $0; preferences.applyEditingOptions(to: tabs.editor) }
                ))
                Toggle(L("Margen de plegado"), isOn: Binding(
                    get: { preferences.showFoldMargin },
                    set: { preferences.showFoldMargin = $0; preferences.applyEditingOptions(to: tabs.editor) }
                ))
                Toggle(L("Historial de cambios en el margen"), isOn: Binding(
                    get: { preferences.showChangeHistory },
                    set: { preferences.showChangeHistory = $0; preferences.applyEditingOptions(to: tabs.editor) }
                ))
            }
            Section(L("Resaltado")) {
                Toggle(L("Resaltar línea actual"), isOn: Binding(
                    get: { preferences.highlightCurrentLine },
                    set: { preferences.highlightCurrentLine = $0; tabs.applyCaretLine() }
                ))
                Toggle(L("Resaltar coincidencias de la selección"), isOn: Binding(
                    get: { smartHighlightEnabled },
                    set: { smartHighlightEnabled = $0; SmartHighlighter.update(editor: tabs.editor) }
                ))
            }
            Section(L("Guías")) {
                Toggle(L("Guías de indentación"), isOn: Binding(
                    get: { preferences.showIndentGuides },
                    set: { preferences.showIndentGuides = $0; preferences.applyEditingOptions(to: tabs.editor) }
                ))
                Toggle(L("Línea de margen"), isOn: Binding(
                    get: { preferences.showEdge },
                    set: { preferences.showEdge = $0; preferences.applyEditingOptions(to: tabs.editor) }
                ))
                Stepper(value: Binding(
                    get: { preferences.edgeColumn },
                    set: { preferences.edgeColumn = $0; preferences.applyEditingOptions(to: tabs.editor) }
                ), in: 40...200) {
                    Text(L("Columna: \(preferences.edgeColumn)"))
                }
                .disabled(!preferences.showEdge)
            }
        }
        .formStyle(.grouped)
    }
}
