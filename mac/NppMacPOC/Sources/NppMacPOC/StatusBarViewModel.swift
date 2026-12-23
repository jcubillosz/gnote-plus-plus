import Foundation
import Scintilla

/// Estado publicado para la barra de estado inferior. Lo actualiza el Coordinator de
/// ScintillaEditorView (en cada SCN_UPDATEUI) y TabsViewModel (encoding, al cambiar de tab).
final class StatusBarViewModel: ObservableObject {
    @Published var line: Int = 1
    @Published var column: Int = 1
    @Published var selectionCharCount: Int = 0
    @Published var selectionLineCount: Int = 0
    @Published var encoding: String = "UTF-8"
    /// Por qué se eligió ese encoding, cuando la detección no fue directa. Se
    /// muestra como tooltip; nil cuando uchardet acertó sin ayuda.
    @Published var encodingNote: String?
    @Published var eol: String = EOLMode.lf.displayName
    /// Tooltip del indicador "EC" (propiedades y archivos .editorconfig); nil = no hay ninguno.
    @Published var editorConfigInfo: String?
    /// El documento activo se abrió en modo archivo grande (etiqueta + tooltip).
    @Published var isLargeFile = false
    weak var editorRef: ScintillaView?

    /// Llega con cada SCN_UPDATEUI (también al scrollear): asignar sin comparar publicaría cuatro
    /// veces aunque nada cambie.
    func updateCaret(line: Int, column: Int, selectionCharCount: Int, selectionLineCount: Int) {
        if self.line != line { self.line = line }
        if self.column != column { self.column = column }
        if self.selectionCharCount != selectionCharCount { self.selectionCharCount = selectionCharCount }
        if self.selectionLineCount != selectionLineCount { self.selectionLineCount = selectionLineCount }
    }

    func reset() {
        line = 1
        column = 1
        selectionCharCount = 0
        selectionLineCount = 0
        // Sin esto la barra sigue mostrando el encoding y el EOL del último
        // archivo después de cerrar la última pestaña.
        encoding = "UTF-8"
        encodingNote = nil
        eol = EOLMode.lf.displayName
        editorConfigInfo = nil
        isLargeFile = false
    }
}
