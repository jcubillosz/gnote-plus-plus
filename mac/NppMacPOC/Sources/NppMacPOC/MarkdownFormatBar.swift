import SwiftUI

/// Barra de formato de Markdown: fila propia sobre las pestañas (antes iba en la toolbar
/// de la ventana, que ya no daba abasto). Solo aparece con un documento Markdown activo.
struct MarkdownFormatBar: View {
    @AppStorage("appearance.iconSet") private var iconSet: String = IconSet.gnote.rawValue
    @ObservedObject var tabs: TabsViewModel
    @ObservedObject var preferences: EditorPreferences
    @Environment(\.chromePalette) private var palette

    var body: some View {
        if preferences.markdownLargeToolbar {
            MarkdownLargeFormatBar(tabs: tabs, preferences: preferences)
        } else {
            compactBar
        }
    }

    private var compactBar: some View {
        HStack(spacing: 4) {
            Menu {
                Button(L("Título 1")) { setMarkdownHeading(level: 1, editor: tabs.editor) }
                Button(L("Título 2")) { setMarkdownHeading(level: 2, editor: tabs.editor) }
                Button(L("Título 3")) { setMarkdownHeading(level: 3, editor: tabs.editor) }
                Button(L("Título 4")) { setMarkdownHeading(level: 4, editor: tabs.editor) }
                Button(L("Título 5")) { setMarkdownHeading(level: 5, editor: tabs.editor) }
                Button(L("Título 6")) { setMarkdownHeading(level: 6, editor: tabs.editor) }
                Divider()
                Button(L("Negrita")) { insertMarkdownBold(editor: tabs.editor) }
                Button(L("Cursiva")) { insertMarkdownItalic(editor: tabs.editor) }
                Button(L("Tachado")) { insertMarkdownStrikethrough(editor: tabs.editor) }
                Button(L("Código en línea")) { insertMarkdownInlineCode(editor: tabs.editor) }
                Button(L("Resaltado")) { insertMarkdownTag("mark", editor: tabs.editor) }
                Button(L("Tecla")) { insertMarkdownTag("kbd", editor: tabs.editor) }
                Button(L("Subíndice")) { insertMarkdownTag("sub", editor: tabs.editor) }
                Button(L("Superíndice")) { insertMarkdownTag("sup", editor: tabs.editor) }
            } label: {
                Label { Text(L("Formato")) } icon: { GIcon.image(.mdHeading, iconSet: iconSet) }
            }
            .help(L("Insertar título"))
            .disabled(tabs.activeDocument?.isLocked == true)

            Button {
                insertMarkdownLink(editor: tabs.editor)
            } label: { Label { Text(L("Enlace")) } icon: { GIcon.image(.mdLink, iconSet: iconSet) } }
            .help(L("Insertar enlace"))
            .disabled(tabs.activeDocument?.isLocked == true)

            Menu {
                Button(L("Lista con viñeta")) { insertMarkdownBulletList(editor: tabs.editor) }
                Button(L("Lista numerada")) { insertMarkdownNumberedList(editor: tabs.editor) }
                Divider()
                Button(L("Insertar casilla de verificación")) { insertMarkdownChecklist(editor: tabs.editor) }
                Button(L("Marcar/desmarcar casilla")) { toggleMarkdownTaskAtCaret(editor: tabs.editor) }
            } label: {
                Label { Text(L("Listas")) } icon: { GIcon.image(.mdList, iconSet: iconSet) }
            }
            .help(L("Insertar lista o casilla"))
            .disabled(tabs.activeDocument?.isLocked == true)

            Menu {
                Button(L("Cita")) { insertMarkdownBlockquote(editor: tabs.editor) }
                Button(L("Bloque de código")) { insertMarkdownCodeBlock(editor: tabs.editor) }
                Button(L("Línea horizontal")) { insertMarkdownHorizontalRule(editor: tabs.editor) }
                Button(L("Sección plegable")) { insertMarkdownDetails(editor: tabs.editor) }
                Button(L("Nota al pie")) { insertMarkdownFootnote(editor: tabs.editor) }
                Divider()
                Button(L("Nota")) { insertMarkdownAlert("NOTE", editor: tabs.editor) }
                Button(L("Consejo")) { insertMarkdownAlert("TIP", editor: tabs.editor) }
                Button(L("Importante")) { insertMarkdownAlert("IMPORTANT", editor: tabs.editor) }
                Button(L("Advertencia")) { insertMarkdownAlert("WARNING", editor: tabs.editor) }
                Button(L("Precaución")) { insertMarkdownAlert("CAUTION", editor: tabs.editor) }
            } label: {
                Label { Text(L("Citas y alertas")) } icon: { GIcon.image(.mdQuote, iconSet: iconSet) }
            }
            .help(L("Insertar cita, código o alerta"))
            .disabled(tabs.activeDocument?.isLocked == true)

            Menu {
                Button(L("Insertar tabla")) { insertMarkdownTable(editor: tabs.editor) }
                Button(L("Formatear tabla Markdown")) {
                    if !MarkdownEditing.formatTable(editor: tabs.editor) { NSSound.beep() }
                }
                Divider()
                Button(L("Alinear columna a la izquierda")) { alignTableColumn(.left) }
                Button(L("Centrar columna")) { alignTableColumn(.center) }
                Button(L("Alinear columna a la derecha")) { alignTableColumn(.right) }
                Button(L("Quitar alineación de columna")) { alignTableColumn(.none) }
            } label: { Label { Text(L("Tabla")) } icon: { GIcon.image(.mdTable, iconSet: iconSet) } }
            .help(L("Tabla"))
            .disabled(tabs.activeDocument?.isLocked == true)

            Button {
                insertMarkdownImage(editor: tabs.editor, document: tabs.activeDocument)
            } label: { Label { Text(L("Imagen")) } icon: { GIcon.image(.mdImage, iconSet: iconSet) } }
            .help(L("Insertar imagen"))
            .disabled(tabs.activeDocument?.isLocked == true)

            Button {
                insertMarkdownCodeBlock(editor: tabs.editor)
            } label: { Label { Text(L("Código")) } icon: { GIcon.image(.mdCodeBlock, iconSet: iconSet) } }
            .help(L("Insertar bloque de código"))
            .disabled(tabs.activeDocument?.isLocked == true)

            Menu {
                DiagramActions(tabs: tabs)
            } label: { Label { Text(L("Diagramas")) } icon: { GIcon.image(.mdMermaid, iconSet: iconSet) } }
            .help(L("Insertar o exportar diagrama Mermaid"))
            Spacer(minLength: 0)
            Button {
                preferences.markdownLargeToolbar = true
            } label: { GIcon(.barExpand) }
            .help(L("Barra grande"))
        }
        .menuStyle(.borderlessButton)
        .buttonStyle(.borderless)
        .foregroundStyle(palette.textStyle)
        .labelStyle(.titleAndIcon)
        .font(.system(size: 12))
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 10)
        .frame(height: MarkdownFormatBar.height(large: false))
        // Closure, no `.background(.bar)`: ver el comentario de TabBarView sobre safe area.
        .background { Rectangle().fill(palette.raised(or: .bar)) }
    }

    static func height(large: Bool) -> CGFloat { large ? 54 : 30 }

    private func alignTableColumn(_ alignment: MarkdownEditing.Alignment) {
        if !MarkdownEditing.formatTable(editor: tabs.editor, align: alignment) { NSSound.beep() }
    }
}

/// Contenido del menú de diagramas, compartido por la barra compacta (Menu) y la grande (popover).
struct DiagramActions: View {
    @ObservedObject var tabs: TabsViewModel
    var onPick: () -> Void = {}

    var body: some View {
        ForEach(MermaidTemplates.all) { template in
            Button(template.title) { MermaidTemplates.insert(template, editor: tabs.editor); onPick() }
                .disabled(tabs.activeDocument?.isLocked == true)
        }
        Divider()
        Button(L("Guardar diagrama como PNG…")) { MermaidExport.save(.png, editor: tabs.editor, document: tabs.activeDocument); onPick() }
        Button(L("Guardar diagrama como SVG…")) { MermaidExport.save(.svg, editor: tabs.editor, document: tabs.activeDocument); onPick() }
        Button(L("Copiar diagrama como imagen")) { MermaidExport.copyImage(editor: tabs.editor); onPick() }
    }
}
