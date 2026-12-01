import SwiftUI

struct MarkdownSettings: View {
    @ObservedObject var preferences: EditorPreferences

    var body: some View {
        Form {
            Section(L("Barra de formato")) {
                Toggle(L("Barra Markdown grande"), isOn: $preferences.markdownLargeToolbar)
            }
        }
        .formStyle(.grouped)
    }
}
