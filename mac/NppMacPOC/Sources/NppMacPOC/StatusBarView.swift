import SwiftUI

/// Barra fija debajo del editor: posición de cursor, selección (si hay), fin de
/// línea y encoding. Ver docs/superpowers/specs/2026-07-25-status-bar-design.md.
/// Tamaño de archivo y zoom quedan para una versión futura.
struct StatusBarView: View {
    @ObservedObject var statusBar: StatusBarViewModel
    // Anidado en TabsViewModel: se observa directo para ver isRecording.
    @ObservedObject var macros: MacroRecorder
    @Environment(\.chromePalette) private var palette

    var body: some View {
        HStack(spacing: 0) {
            Text(L("Ln \(statusBar.line), Col \(statusBar.column)"))
                .padding(.horizontal, 8)

            if statusBar.selectionCharCount > 0 {
                Divider()
                Text(L("Sel: \(statusBar.selectionCharCount) car, \(statusBar.selectionLineCount) líneas"))
                    .padding(.horizontal, 8)
            }

            Spacer()

            if macros.isRecording {
                Divider()
                Text("● " + L("Grabando macro"))
                    .foregroundStyle(.red)
                    .padding(.horizontal, 8)
            }

            if let info = statusBar.editorConfigInfo {
                Divider()
                Text("EC")
                    .padding(.horizontal, 8)
                    .help(info)
            }

            Divider()
            Text(statusBar.eol)
                .padding(.horizontal, 8)
                .help(L("Fin de línea del archivo"))

            if statusBar.isLargeFile {
                Divider()
                Text(L("Archivo grande"))
                    .padding(.horizontal, 8)
                    .help(L("Modo archivo grande: texto plano, sin ajuste de línea, plegado, minimapa ni vistas previas; sin respaldo automático, corrector, git ni esquema. El umbral se cambia en Ajustes → Editor."))
            }
            Divider()
            Text(statusBar.encoding)
                .padding(.horizontal, 8)
                .help(statusBar.encodingNote ?? L("Codificación del archivo"))
        }
        .frame(height: 22)
        .font(.system(size: 11))
        .foregroundStyle(palette.secondaryTextStyle)
        .background(palette.raised(or: .bar))
    }
}
