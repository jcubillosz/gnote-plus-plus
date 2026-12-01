import SwiftUI

/// Íconos propios de GNote++ (archivos `Resources/icons/<rawValue>.svg`), con el SF Symbol
/// equivalente para el set "Del sistema" o si el SVG falta.
enum GIconName: String, CaseIterable {
    case new = "new", openFolder = "open-folder", save = "save", search = "search"
    case locked = "locked", unlocked = "unlocked"
    case splitView = "split-view", previewOnly = "preview-only", editorOnly = "editor-only"
    case refresh = "refresh", files = "files", outline = "outline", findInFiles = "find-in-files"
    case swapBar = "swap-bar"
    case mdHeading = "md-heading", mdBold = "md-bold", mdItalic = "md-italic"
    case mdStrikethrough = "md-strikethrough", mdCode = "md-code", mdCodeBlock = "md-code-block"
    case mdLink = "md-link", mdImage = "md-image", mdList = "md-list"
    case mdNumberedList = "md-numbered-list", mdTaskList = "md-task-list", mdQuote = "md-quote"
    case mdTable = "md-table", mdMermaid = "md-mermaid", mdHorizontalRule = "md-horizontal-rule"
    case mdFootnote = "md-footnote", mdHighlight = "md-highlight", mdKey = "md-key"
    case mdCollapsible = "md-collapsible", mdAlert = "md-alert", mdMoreFormat = "md-more-format"
    case barExpand = "bar-expand", barCompact = "bar-compact"
    case settingsGeneral = "settings-general", settingsAppearance = "settings-appearance"
    case settingsFont = "settings-font", settingsEditor = "settings-editor"
    case settingsView = "settings-view", settingsMarkdown = "settings-markdown"
    case settingsGit = "settings-git"

    var sfSymbol: String {
        switch self {
        case .new: return "doc.badge.plus"
        case .openFolder, .files: return "folder"
        case .save: return "square.and.arrow.down"
        case .search: return "magnifyingglass"
        case .locked: return "lock.fill"
        case .unlocked: return "lock.open"
        case .splitView: return "rectangle.split.2x1"
        case .previewOnly, .settingsMarkdown: return "doc.richtext"
        case .editorOnly: return "doc.plaintext"
        case .refresh: return "arrow.clockwise"
        case .outline: return "list.bullet.indent"
        case .findInFiles: return "doc.text.magnifyingglass"
        case .swapBar: return "arrow.up.arrow.down.square"
        case .mdHeading: return "textformat.size"
        case .mdBold: return "bold"
        case .mdItalic: return "italic"
        case .mdStrikethrough: return "strikethrough"
        case .mdCode: return "chevron.left.forwardslash.chevron.right"
        case .mdCodeBlock: return "curlybraces"
        case .mdLink: return "link"
        case .mdImage: return "photo"
        case .mdList: return "list.bullet"
        case .mdNumberedList: return "list.number"
        case .mdTaskList: return "checklist"
        case .mdQuote: return "text.quote"
        case .mdTable: return "tablecells"
        case .mdMermaid: return "point.3.connected.trianglepath.dotted"
        case .mdHorizontalRule: return "minus"
        case .mdFootnote: return "textformat.superscript"
        case .mdHighlight: return "highlighter"
        case .mdKey: return "keyboard"
        case .mdCollapsible: return "chevron.down.square"
        case .mdAlert: return "exclamationmark.triangle"
        case .mdMoreFormat, .settingsFont: return "textformat"
        case .barExpand: return "rectangle.expand.vertical"
        case .barCompact: return "rectangle.compress.vertical"
        case .settingsGeneral: return "gearshape"
        case .settingsAppearance: return "paintpalette"
        case .settingsEditor: return "pencil"
        case .settingsView: return "eye"
        case .settingsGit: return "arrow.triangle.branch"
        }
    }
}

private enum GIconCache {
    private static let lock = NSLock()
    // nil guardado = el SVG falta o no parsea: no se reintenta en cada redibujo.
    nonisolated(unsafe) private static var cache: [GIconName: (path: CGPath, evenOdd: Bool)?] = [:]

    static func icon(_ name: GIconName) -> (path: CGPath, evenOdd: Bool)? {
        lock.lock(); defer { lock.unlock() }
        if let hit = cache[name] { return hit }
        let loaded: (path: CGPath, evenOdd: Bool)?
        if let url = Bundle.appResources.url(forResource: name.rawValue, withExtension: "svg", subdirectory: "icons"),
           let svg = try? String(contentsOf: url, encoding: .utf8) {
            loaded = try? loadIcon(svg: svg)
        } else {
            loaded = nil
        }
        cache[name] = loaded
        return loaded
    }
}

private struct IconShape: Shape {
    let path: Path
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 24
        let t = CGAffineTransform(translationX: rect.midX - 12 * s, y: rect.midY - 12 * s).scaledBy(x: s, y: s)
        return path.applying(t)
    }
}

struct GIcon: View {
    let name: GIconName
    let size: CGFloat
    // @AppStorage en una vista sí observa el cambio de la preferencia (en clases no).
    @AppStorage("appearance.iconSet") private var iconSet: String = IconSet.gnote.rawValue

    init(_ name: GIconName, size: CGFloat = 16) {
        self.name = name
        self.size = size
    }

    var body: some View {
        if iconSet != IconSet.system.rawValue, let icon = GIconCache.icon(name) {
            IconShape(path: Path(icon.path))
                .fill(style: FillStyle(eoFill: icon.evenOdd))
                .frame(width: size, height: size)
        } else {
            Image(systemName: name.sfSymbol)
                .font(.system(size: size * 0.8))
                .frame(width: size, height: size)
        }
    }
}

extension GIcon {
    /// `Image` plano para donde SwiftUI solo acepta Image/Text (segmentos de Picker, etiquetas de
    /// Menu en barras): ahí una vista con Shape no se pinta. Quien lo use debe observar
    /// `appearance.iconSet` con su propio @AppStorage y pasarlo.
    static func image(_ name: GIconName, size: CGFloat = 16, iconSet: String) -> Image {
        guard iconSet != IconSet.system.rawValue, let icon = GIconCache.icon(name) else {
            return Image(systemName: name.sfSymbol)
        }
        let image = NSImage(size: NSSize(width: size, height: size), flipped: true) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let s = rect.width / 24
            ctx.scaleBy(x: s, y: s)
            ctx.addPath(icon.path)
            ctx.setFillColor(NSColor.black.cgColor)
            ctx.fillPath(using: icon.evenOdd ? .evenOdd : .winding)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = name.rawValue
        return Image(nsImage: image)
    }
}
