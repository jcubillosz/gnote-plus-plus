import AppKit

/// Paneles y aplicación de la exportación/importación de ajustes (la lógica pura está en
/// SettingsTransfer.swift).
@MainActor
enum SettingsTransferActions {
    static let backupFileName = "ajustes-antes-de-importar.json"

    private static var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
    }

    /// Estado actual: valores efectivos de TODAS las claves, también las nunca tocadas (que no
    /// existen en UserDefaults).
    private static func currentArchive(preferences: EditorPreferences, spellCheck: SpellCheckViewModel) -> Data {
        var values = preferences.exportableSnapshot()
        values[SmartHighlighter.enabledDefaultsKey] = SmartHighlighter.isEnabled
        values["spellCheck.enabled"] = spellCheck.enabled
        values["spellCheck.language"] = spellCheck.language
        let prefs = completedExportableSettings(values)
        return makeSettingsArchive(preferences: prefs, snippetsJSON: SnippetStore.rawFileData(),
                                   macrosJSON: MacroRecorder.rawFileData(),
                                   appVersion: appVersion, date: Date())
    }

    static func exportSettings(preferences: EditorPreferences, spellCheck: SpellCheckViewModel) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "GNote++ ajustes.json"
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try currentArchive(preferences: preferences, spellCheck: spellCheck).write(to: url, options: .atomic)
        } catch {
            presentAlert(L("No se pudieron exportar los ajustes."), detail: error.localizedDescription)
        }
    }

    static func importSettings(preferences: EditorPreferences, tabs: TabsViewModel) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let imported: ImportedSettings
        do {
            imported = try parseSettingsArchive(try Data(contentsOf: url))
        } catch SettingsArchiveError.unsupportedVersion {
            presentAlert(L("Archivo de ajustes no compatible."), detail: L("La versión del formato no es 1."))
            return
        } catch {
            presentAlert(L("No es un archivo de ajustes de GNote++."), detail: url.lastPathComponent)
            return
        }

        let confirm = NSAlert()
        confirm.messageText = L("¿Importar ajustes?")
        confirm.informativeText = L("Se reemplazarán \(imported.preferences.count) ajustes, y los fragmentos y macros si el archivo los trae. Antes se guarda un respaldo del estado actual.")
        confirm.addButton(withTitle: L("Importar"))
        confirm.addButton(withTitle: L("Cancelar"))
        guard confirm.runModal() == .alertFirstButtonReturn else { return }

        let backupURL = appDataDirectory().appendingPathComponent(backupFileName)
        do {
            try currentArchive(preferences: preferences, spellCheck: tabs.spellCheck).write(to: backupURL, options: .atomic)
        } catch {
            presentAlert(L("No se pudo guardar el respaldo previo."), detail: L("No se importó nada."))
            return
        }

        for (key, value) in imported.preferences { UserDefaults.standard.set(value, forKey: key) }
        preferences.reloadFromDefaults()
        tabs.spellCheck.reloadFromDefaults()
        tabs.reapplyPreferencesAndTheme()

        var applied = imported.preferences.count
        var failed: [String] = []
        if let data = imported.snippetsJSON {
            if SnippetStore.shared.replaceFromJSON(data) { applied += 1 } else { failed.append(L("fragmentos")) }
        }
        if let data = imported.macrosJSON {
            if tabs.macros.replaceFromJSON(data) { applied += 1 } else { failed.append(L("macros")) }
        }

        let summary = NSAlert()
        summary.messageText = L("Ajustes importados")
        var detail = L("Aplicados: \(applied). Ignorados: \(imported.ignoredKeys.count + failed.count).")
        let skipped = imported.ignoredKeys + failed
        if !skipped.isEmpty { detail += "\n" + skipped.joined(separator: ", ") }
        summary.informativeText = detail
        let needsRestart = preferences.language != launchLanguage
        if needsRestart {
            summary.addButton(withTitle: L("Reiniciar ahora"))
            summary.addButton(withTitle: L("Más tarde"))
        } else {
            summary.addButton(withTitle: L("OK"))
        }
        if summary.runModal() == .alertFirstButtonReturn, needsRestart { relaunchApp() }
    }
}
