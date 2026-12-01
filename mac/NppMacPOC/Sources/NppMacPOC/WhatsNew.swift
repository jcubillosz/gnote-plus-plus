// Ventana "Novedades": con actualizaciones automáticas (Sparkle) la gente cambia de versión sin
// bajar nada ni leer el changelog. Tras actualizar se muestra una vez lo nuevo, tomado de
// scripts/changelog/{es,en}.md (make_app_bundle.sh los copia al bundle de recursos).
import Foundation
import SwiftUI

let whatsNewWindowID = "whats-new"

// BEGIN-PURE
struct ChangelogSection: Equatable {
    let version: String
    /// Incluye el encabezado `## X.Y.Z …`, sin líneas vacías al final.
    let markdown: String
}

/// Comparación numérica por componentes ("1.10" > "1.9"); los que faltan cuentan como 0.
func compareVersions(_ a: String, _ b: String) -> ComparisonResult {
    let left: [Int] = a.split(separator: ".").map { Int($0) ?? 0 }
    let right: [Int] = b.split(separator: ".").map { Int($0) ?? 0 }
    let count = max(left.count, right.count)
    for index in 0..<count {
        let x: Int = index < left.count ? left[index] : 0
        let y: Int = index < right.count ? right[index] : 0
        if x < y { return .orderedAscending }
        if x > y { return .orderedDescending }
    }
    return .orderedSame
}

/// Secciones `## X.Y.Z …` del changelog, en el orden del archivo (la más nueva primero).
func changelogSections(_ markdown: String) -> [ChangelogSection] {
    let lines = markdown.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
    var sections: [ChangelogSection] = []
    var version: String?
    var body: [String] = []

    func flush() {
        guard let version else { return }
        while let last = body.last, last.trimmingCharacters(in: .whitespaces).isEmpty { body.removeLast() }
        sections.append(ChangelogSection(version: version, markdown: body.joined(separator: "\n")))
    }

    for line in lines {
        if line.hasPrefix("## ") {
            let token = line.dropFirst(3).split(separator: " ").first.map(String.init) ?? ""
            let isVersion = !token.isEmpty && token.split(separator: ".").count >= 2
                && token.allSatisfy { $0.isNumber || $0 == "." }
            if isVersion {
                flush()
                version = token
                body = [line]
                continue
            }
        }
        if version != nil { body.append(line) }
    }
    flush()
    return sections
}

/// Secciones con `after < versión ≤ upTo`; sin `after`, solo la de `upTo`. nil si no hay ninguna.
func releaseNotes(markdown: String, after: String?, upTo: String) -> String? {
    let selected = changelogSections(markdown).filter { section in
        guard compareVersions(section.version, upTo) != .orderedDescending else { return false }
        guard let after else { return compareVersions(section.version, upTo) == .orderedSame }
        return compareVersions(section.version, after) == .orderedDescending
    }
    guard !selected.isEmpty else { return nil }
    return selected.map(\.markdown).joined(separator: "\n\n")
}

enum WhatsNewAction: Equatable {
    case show(after: String?)
    /// Instalación nueva: se guarda la versión sin mostrar nada.
    case record
    case nothing
}

/// `isExistingUser`: la app ya había arrancado antes. Hasta la 1.5.x no se guardaba la versión
/// vista, así que quien actualiza desde ahí llega sin `lastSeen` y debe ver la versión actual.
func whatsNewAction(lastSeen: String?, current: String, isExistingUser: Bool) -> WhatsNewAction {
    guard let lastSeen else { return isExistingUser ? .show(after: nil) : .record }
    return compareVersions(lastSeen, current) == .orderedAscending ? .show(after: lastSeen) : .nothing
}
// END-PURE

@MainActor
final class WhatsNewModel: ObservableObject {
    static let shared = WhatsNewModel()

    private static let lastSeenKey = "whatsNew.lastSeenVersion"

    /// Markdown de la ventana.
    @Published private(set) var notes = ""
    /// La decisión del arranque pidió abrir la ventana; la consume la ventana principal.
    private var openAtLaunch = false

    private static var currentVersion: String? {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
    }

    /// Changelog en el idioma de la interfaz (el mismo bundle que usa `L()`). nil sin .app.
    private static let changelog: String? = {
        let language = Bundle.appResources.preferredLocalizations.first == "en" ? "en" : "es"
        guard let url = Bundle.appResources.url(forResource: language, withExtension: "md", subdirectory: "changelog")
        else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }()

    var isAvailable: Bool { Self.changelog != nil && Self.currentVersion != nil }

    /// Llamar en el arranque ANTES de `DonationPrompt.registerFirstLaunchIfNeeded()`, que es lo
    /// que distingue una instalación nueva de una actualización desde ≤ 1.5.x.
    func prepareAtLaunch(isExistingUser: Bool, defaults: UserDefaults = .standard) {
        guard let current = Self.currentVersion else { return }
        let lastSeen = defaults.string(forKey: Self.lastSeenKey)
        switch whatsNewAction(lastSeen: lastSeen, current: current, isExistingUser: isExistingUser) {
        case .nothing:
            return
        case .record:
            defaults.set(current, forKey: Self.lastSeenKey)
        case .show(let after):
            defaults.set(current, forKey: Self.lastSeenKey)
            guard let changelog = Self.changelog,
                  let notes = releaseNotes(markdown: changelog, after: after, upTo: current) else { return }
            self.notes = notes
            openAtLaunch = true
        }
    }

    func consumeOpenAtLaunch() -> Bool {
        defer { openAtLaunch = false }
        return openAtLaunch
    }

    /// Desde el menú (o una ventana restaurada sin contenido): las novedades de la versión
    /// instalada; si el changelog no tiene su sección, el changelog entero antes que una ventana vacía.
    func showCurrentVersion() {
        guard let changelog = Self.changelog, let current = Self.currentVersion else { return }
        notes = releaseNotes(markdown: changelog, after: nil, upTo: current) ?? changelog
    }
}
