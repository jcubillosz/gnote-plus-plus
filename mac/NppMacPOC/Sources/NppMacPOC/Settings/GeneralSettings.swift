import SwiftUI

struct GeneralSettings: View {
    @ObservedObject var preferences: EditorPreferences
    let tabs: TabsViewModel
    @ObservedObject private var trust = ProjectTrust.shared

    var body: some View {
        Form {
            Section(L("Idioma")) {
                Picker(L("Idioma"), selection: $preferences.language) {
                    ForEach(AppLanguage.allCases, id: \.self) { language in
                        Text(language.displayName).tag(language)
                    }
                }
                if launchLanguage != preferences.language {
                    HStack {
                        Text(L("Se aplica al reiniciar GNote++"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button(L("Reiniciar ahora")) { relaunchApp() }
                    }
                }
            }
            Section(L("Ajustes")) {
                HStack {
                    Button(L("Exportar…")) { SettingsTransferActions.exportSettings(preferences: preferences, spellCheck: tabs.spellCheck) }
                    Button(L("Importar…")) { SettingsTransferActions.importSettings(preferences: preferences, tabs: tabs) }
                }
                Text(L("Guarda o carga tus preferencias, fragmentos y macros en un archivo."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section(L("Sesión")) {
                Toggle(L("Respaldar cambios sin guardar (salir sin preguntar)"), isOn: Binding(
                    get: { preferences.backupEnabled },
                    set: {
                        preferences.backupEnabled = $0
                        SessionBackup.preferenceChanged(enabled: $0, tabs: tabs)
                    }
                ))
                Text(L("Guarda una copia de los documentos sin guardar cada pocos segundos y los recupera al volver a abrir GNote++."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let model = Updater.model {
                UpdaterSettingsSection(model: model)
            }
            Section(L("Carpetas de confianza")) {
                if trust.folders.isEmpty {
                    Text(L("Ninguna"))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(trust.folders, id: \.self) { path in
                        HStack {
                            Text(path)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .help(path)
                            Spacer()
                            Button(L("Quitar")) { trust.remove(path) }
                        }
                    }
                }
                Text(L("En estas carpetas los formateadores pueden ejecutar las herramientas que trae el proyecto (por ejemplo node_modules/.bin/prettier). Se agregan desde el aviso al formatear."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
    }
}
