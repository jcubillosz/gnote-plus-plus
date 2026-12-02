import Foundation

// BEGIN-PURE
enum SettingValueKind {
    case bool
    case int(ClosedRange<Int>)
    case double(ClosedRange<Double>)
    /// `allowed` nil = cualquier texto no vacío.
    case string(allowed: Set<String>?)
}

/// Lista blanca: solo estas claves salen y entran. Nunca `trust.folders`, sesión, recientes,
/// ventana/divisor, `donationPrompt.*`, `whatsNew.*` ni claves de Sparkle.
let exportableSettingKeys: [String: SettingValueKind] = [
    "editor.fontName": .string(allowed: nil),
    "editor.fontSize": .double(8...36),
    "editor.useTabs": .bool,
    "editor.tabWidth": .int(1...8),
    "editor.largeFileThresholdMB": .int(10...1000),
    "editor.wordWrap": .bool,
    "editor.showLineNumbers": .bool,
    "editor.showWhitespace": .bool,
    "editor.highlightCurrentLine": .bool,
    "editor.showEOL": .bool,
    "editor.showIndentGuides": .bool,
    "editor.showEdge": .bool,
    "editor.edgeColumn": .int(40...200),
    "editor.showFoldMargin": .bool,
    "editor.zoom": .int(-10...20),
    "editor.autoComplete": .bool,
    "editor.showDocumentMap": .bool,
    "editor.showBreadcrumbs": .bool,
    "editor.showChangeHistory": .bool,
    "app.language": .string(allowed: ["system", "es", "en"]),
    "appearance.mode": .string(allowed: ["system", "light", "dark"]),
    "theme.light": .string(allowed: nil),
    "theme.dark": .string(allowed: nil),
    "appearance.iconSet": .string(allowed: ["gnote", "system"]),
    "appearance.themedChrome": .bool,
    "git.showGutter": .bool,
    "snippets.enabled": .bool,
    "view.stickyScroll": .bool,
    "git.inlineBlame": .bool,
    "editor.autoCloseBrackets": .bool,
    "editor.autoIndent": .bool,
    "markdown.largeToolbar": .bool,
    "session.backup": .bool,
    "editor.trimOnSave": .bool,
    "smartHighlight.enabled": .bool,
    "spellCheck.enabled": .bool,
    "spellCheck.language": .string(allowed: ["auto", "es", "en"]),
]

/// Valor de cada clave exportable cuando no hay nada guardado (los mismos que usan
/// EditorPreferences, SmartHighlighter y SpellCheckViewModel). Exportar solo lo guardado
/// dejaría fuera lo nunca tocado, y el respaldo previo a importar no podría devolverlo.
let exportableSettingDefaults: [String: Any] = [
    "editor.fontName": "Menlo",
    "editor.fontSize": 13.0,
    "editor.useTabs": true,
    "editor.tabWidth": 4,
    "editor.largeFileThresholdMB": 50,
    "editor.wordWrap": false,
    "editor.showLineNumbers": true,
    "editor.showWhitespace": false,
    "editor.highlightCurrentLine": true,
    "editor.showEOL": false,
    "editor.showIndentGuides": true,
    "editor.showEdge": false,
    "editor.edgeColumn": 80,
    "editor.showFoldMargin": true,
    "editor.zoom": 0,
    "editor.autoComplete": true,
    "editor.showDocumentMap": true,
    "editor.showBreadcrumbs": true,
    "editor.showChangeHistory": true,
    "app.language": "system",
    "appearance.mode": "system",
    "theme.light": EditorTheme.defaultLightID,
    "theme.dark": EditorTheme.defaultDarkID,
    "appearance.iconSet": "gnote",
    "appearance.themedChrome": true,
    "git.showGutter": true,
    "snippets.enabled": true,
    "view.stickyScroll": false,
    "git.inlineBlame": false,
    "editor.autoCloseBrackets": true,
    "editor.autoIndent": true,
    "markdown.largeToolbar": false,
    "session.backup": true,
    "editor.trimOnSave": false,
    "smartHighlight.enabled": true,
    "spellCheck.enabled": false,
    "spellCheck.language": "auto",
]

/// Todas las claves exportables: lo válido de `values` y, para lo que falte o no valide, su default.
func completedExportableSettings(_ values: [String: Any]) -> [String: Any] {
    var result = filterSettings(values).valid
    for (key, value) in exportableSettingDefaults where result[key] == nil { result[key] = value }
    return result
}

/// JSONSerialization devuelve NSNumber también para true/false: sin esto `1` pasaría por Bool.
private func isJSONBool(_ value: Any) -> Bool {
    guard let number = value as? NSNumber else { return false }
    return CFGetTypeID(number) == CFBooleanGetTypeID()
}

/// Valor normalizado (Bool/Int/Double/String) o nil si el tipo o el rango no corresponden.
func validatedSettingValue(_ value: Any, kind: SettingValueKind) -> Any? {
    switch kind {
    case .bool:
        return isJSONBool(value) ? (value as? Bool) : nil
    case .int(let range):
        guard !isJSONBool(value), let number = value as? NSNumber,
              number.doubleValue == number.doubleValue.rounded(), number.doubleValue.magnitude < 1e9 else { return nil }
        let int = number.intValue
        return range.contains(int) ? int : nil
    case .double(let range):
        guard !isJSONBool(value), let number = value as? NSNumber, number.doubleValue.isFinite else { return nil }
        return range.contains(number.doubleValue) ? number.doubleValue : nil
    case .string(let allowed):
        guard let string = value as? String, !string.isEmpty, string.count <= 200 else { return nil }
        if let allowed, !allowed.contains(string) { return nil }
        return string
    }
}

/// Separa lo aplicable de lo ignorado (clave desconocida/prohibida, tipo o rango inválido).
func filterSettings(_ raw: [String: Any]) -> (valid: [String: Any], ignored: [String]) {
    var valid: [String: Any] = [:]
    var ignored: [String] = []
    for key in raw.keys.sorted() {
        if let kind = exportableSettingKeys[key], let value = validatedSettingValue(raw[key]!, kind: kind) {
            valid[key] = value
        } else {
            ignored.append(key)
        }
    }
    return (valid, ignored)
}

let settingsArchiveFormatVersion = 1

func makeSettingsArchive(preferences: [String: Any], snippetsJSON: Data?, macrosJSON: Data?,
                         appVersion: String, date: Date) -> Data {
    var root: [String: Any] = [
        "formatVersion": settingsArchiveFormatVersion,
        "appVersion": appVersion,
        "exportedAt": ISO8601DateFormatter().string(from: date),
        "preferences": filterSettings(preferences).valid,
    ]
    for (key, data) in [("snippets", snippetsJSON), ("macros", macrosJSON)] {
        if let data, let object = try? JSONSerialization.jsonObject(with: data) { root[key] = object }
    }
    return (try? JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])) ?? Data()
}

struct ImportedSettings {
    let preferences: [String: Any]
    let ignoredKeys: [String]
    let snippetsJSON: Data?
    let macrosJSON: Data?
}

enum SettingsArchiveError: Error { case notAnObject, unsupportedVersion }

func parseSettingsArchive(_ data: Data) throws -> ImportedSettings {
    guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
        throw SettingsArchiveError.notAnObject
    }
    guard let rawVersion = root["formatVersion"], !isJSONBool(rawVersion),
          (rawVersion as? Int) == settingsArchiveFormatVersion else { throw SettingsArchiveError.unsupportedVersion }
    let (valid, ignored0) = filterSettings(root["preferences"] as? [String: Any] ?? [:])
    var ignored = ignored0
    // isValidJSONObject: data(withJSONObject:) lanza una excepción ObjC (no atrapable con try?)
    // si la raíz no es objeto ni arreglo.
    func nested(_ key: String) -> Data? {
        guard let object = root[key], !(object is NSNull) else { return nil }
        guard JSONSerialization.isValidJSONObject(object),
              let data = try? JSONSerialization.data(withJSONObject: object) else {
            ignored.append(key)
            return nil
        }
        return data
    }
    let snippets = nested("snippets")
    let macros = nested("macros")
    return ImportedSettings(preferences: valid, ignoredKeys: ignored, snippetsJSON: snippets, macrosJSON: macros)
}
// END-PURE
