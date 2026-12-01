import SwiftUI

struct AppearanceSettings: View {
    @ObservedObject var preferences: EditorPreferences

    var body: some View {
        Form {
            Section(L("Modo")) {
                Picker(L("Modo"), selection: $preferences.appearanceMode) {
                    Text(L("Sistema")).tag(AppearanceMode.system)
                    Text(L("Claro")).tag(AppearanceMode.light)
                    Text(L("Oscuro")).tag(AppearanceMode.dark)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            Section(L("Temas")) {
                themePicker(L("Tema claro"), themes: ThemeCatalog.light, selection: $preferences.lightThemeID)
                themePicker(L("Tema oscuro"), themes: ThemeCatalog.dark, selection: $preferences.darkThemeID)
                Toggle(L("La interfaz usa los colores del tema"), isOn: $preferences.themedChrome)
            }
            Section(L("Íconos")) {
                Picker(L("Íconos"), selection: $preferences.iconSet) {
                    Text("GNote++").tag(IconSet.gnote)
                    Text(L("Del sistema")).tag(IconSet.system)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
        .formStyle(.grouped)
    }

    private func themePicker(_ title: String, themes: [EditorTheme], selection: Binding<String>) -> some View {
        HStack {
            Picker(title, selection: selection) {
                ForEach(themes) { Text($0.displayName).tag($0.id) }
            }
            if let theme = ThemeCatalog.theme(id: selection.wrappedValue) {
                HStack(spacing: 0) {
                    ForEach(Array(ThemeCatalog.themeSwatch(theme).enumerated()), id: \.offset) { _, color in
                        Rectangle().fill(color).frame(width: 14, height: 18)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 3))
                .overlay(RoundedRectangle(cornerRadius: 3).stroke(Color.secondary.opacity(0.4)))
            }
        }
    }
}
