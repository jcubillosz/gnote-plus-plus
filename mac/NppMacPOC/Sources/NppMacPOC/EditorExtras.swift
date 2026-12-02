import Foundation
import Scintilla

// Funciones de edición de Notepad++: historial de cambios en el margen (Preferencias →
// Márgenes → "Change History"), autocierre de paréntesis/comillas (Auto-Completion →
// "Auto-Insert") y recortar espacios finales al guardar (Edit → Blank Operations).

let SCI_SETCHANGEHISTORY: UInt32 = 2780
let SC_CHANGE_HISTORY_ENABLED: Int = 1
let SC_CHANGE_HISTORY_MARKERS: Int = 2
let SC_MARKNUM_HISTORY_REVERTED_TO_ORIGIN: Int = 21
let SC_MARKNUM_HISTORY_SAVED: Int = 22
let SC_MARKNUM_HISTORY_MODIFIED: Int = 23
let SC_MARKNUM_HISTORY_REVERTED_TO_MODIFIED: Int = 24
/// Margen 3, a la derecha del de plegado: la barra queda pegada al texto, como en VSCode.
let MARGIN_CHANGE_HISTORY: Int = 3
let SCI_INSERTTEXT: UInt32 = 2003
let SCI_DELETERANGE: UInt32 = 2645

private func call(_ editor: ScintillaView, _ message: UInt32, _ wParam: Int = 0, _ lParam: Int = 0) -> Int {
    Int(ScintillaView.directCall(editor, message: message, wParam: uptr_t(bitPattern: wParam), lParam: sptr_t(lParam)))
}

// MARK: - Historial de cambios

func configureChangeHistoryMargin(_ editor: ScintillaView) {
    let historyMask = (SC_MARKNUM_HISTORY_REVERTED_TO_ORIGIN...SC_MARKNUM_HISTORY_REVERTED_TO_MODIFIED)
        .reduce(0) { $0 | (1 << $1) }
    _ = call(editor, SCI_SETMARGINTYPEN, MARGIN_CHANGE_HISTORY, SC_MARGIN_SYMBOL)
    _ = call(editor, SCI_SETMARGINMASKN, MARGIN_CHANGE_HISTORY, historyMask)
    // El margen 1 (números) trae de Scintilla la máscara ~SC_MASK_FOLDERS, que incluye los
    // markers del historial: sin esto pintaba un bloque naranja sobre los números de línea.
    _ = call(editor, SCI_SETMARGINMASKN, 1, 0)
    // Colores de Notepad++ (BGR): naranja = modificado sin guardar, verde = guardado,
    // celeste/amarillo = revertido por deshacer.
    let colors: [(Int, Int)] = [
        (SC_MARKNUM_HISTORY_MODIFIED, 0x0080FF),
        (SC_MARKNUM_HISTORY_SAVED, 0x00A000),
        (SC_MARKNUM_HISTORY_REVERTED_TO_ORIGIN, 0xC0A040),
        (SC_MARKNUM_HISTORY_REVERTED_TO_MODIFIED, 0x00C0C0),
    ]
    for (marker, color) in colors {
        _ = call(editor, SCI_MARKERSETFORE, marker, color)
        _ = call(editor, SCI_MARKERSETBACK, marker, color)
    }
    configureGitMargin(editor)
}

// MARK: - Margen de git

private let gitMarkers = [MARKER_GIT_ADDED, MARKER_GIT_MODIFIED, MARKER_GIT_DELETED]

/// Margen 4, a la derecha del historial. Arranca oculto: GitGutter lo muestra solo para
/// documentos dentro de un repo.
func configureGitMargin(_ editor: ScintillaView) {
    _ = call(editor, SCI_SETMARGINTYPEN, MARGIN_GIT, SC_MARGIN_SYMBOL)
    _ = call(editor, SCI_SETMARGINMASKN, MARGIN_GIT, gitMarkers.reduce(0) { $0 | (1 << $1) })
    // Colores fijos (BGR), legibles sobre el margen claro y el oscuro.
    let colors: [(Int, Int)] = [
        (MARKER_GIT_ADDED, 0x43A02E),     // #2EA043
        (MARKER_GIT_MODIFIED, 0xD6823B),  // #3B82D6
        (MARKER_GIT_DELETED, 0x4D48E5),   // #E5484D
    ]
    for (marker, color) in colors {
        _ = call(editor, SCI_MARKERSETFORE, marker, color)
        _ = call(editor, SCI_MARKERSETBACK, marker, color)
    }
    setGitMarginVisible(editor, false)
}

/// Con el margen en ancho 0, Scintilla pinta los markers de su máscara como fondo de la línea
/// entera (ViewStyle::CalculateMarginWidthAndMask): ocultos se definen como SC_MARK_EMPTY, así
/// una pestaña con markers viejos no tiñe el texto antes del próximo cálculo.
/// Borrado = SC_MARK_LEFTRECT: SC_MARK_ARROW en 4 pt mide 1–2 pt (LineMarker::Draw usa
/// min(ancho, alto) - 1), invisible; se distingue por el color rojo.
func setGitMarginVisible(_ editor: ScintillaView, _ visible: Bool) {
    let symbols = visible ? [SC_MARK_FULLRECT, SC_MARK_FULLRECT, SC_MARK_LEFTRECT] : [SC_MARK_EMPTY, SC_MARK_EMPTY, SC_MARK_EMPTY]
    for (marker, symbol) in zip(gitMarkers, symbols) {
        _ = call(editor, SCI_MARKERDEFINE, marker, symbol)
    }
    _ = call(editor, SCI_SETMARGINWIDTHN, MARGIN_GIT, visible ? 4 : 0)
    _ = call(editor, SCI_SETMARGINSENSITIVEN, MARGIN_GIT, visible ? 1 : 0)
}

/// Reinicia el historial del documento activo. Llamar justo después de SCI_EMPTYUNDOBUFFER:
/// Scintilla solo lo crea con el undo vacío (CellBuffer::ChangeHistorySet), y si ya existía
/// marcaría como "modificada" cada línea recién cargada. El historial vive en el documento,
/// así que cada pestaña conserva el suyo.
func resetChangeHistory(_ editor: ScintillaView) {
    _ = call(editor, SCI_SETCHANGEHISTORY, 0)
    _ = call(editor, SCI_SETCHANGEHISTORY, SC_CHANGE_HISTORY_ENABLED | SC_CHANGE_HISTORY_MARKERS)
}

// MARK: - Autocierre

enum AutoClose {
    private static let pairs: [Int: Int] = [
        Int(UInt8(ascii: "(")): Int(UInt8(ascii: ")")),
        Int(UInt8(ascii: "[")): Int(UInt8(ascii: "]")),
        Int(UInt8(ascii: "{")): Int(UInt8(ascii: "}")),
        Int(UInt8(ascii: "\"")): Int(UInt8(ascii: "\"")),
        Int(UInt8(ascii: "'")): Int(UInt8(ascii: "'")),
    ]
    private static let closers: Set<Int> = Set(pairs.values)
    private static let quotes: Set<Int> = [Int(UInt8(ascii: "\"")), Int(UInt8(ascii: "'"))]
    /// Cierres después de los cuales tiene sentido autocerrar ("f(|)" → "f((|))").
    private static let followers: Set<Int> = Set(")]},;:".utf8.map { Int($0) })

    /// Las comillas solo en código: en prosa el apóstrofo ("don't", "l'eau") es frecuente.
    static func charAdded(_ character: Int, editor: ScintillaView, isCode: Bool) {
        guard call(editor, SCI_GETSELECTIONS) == 1 else { return }
        let caret = call(editor, SCI_GETCURRENTPOS)
        let next = call(editor, SCI_GETCHARAT, caret)

        // Texto escrito en MEDIO de un tramo marcado hereda la marca (RunStyles::InsertSpace); solo
        // el inicio del tramo no hereda. Se limpia el carácter recién escrito para que uno tipeado
        // a mano nunca se "pise" después.
        if caret > 0 {
            let current = call(editor, SCI_GETINDICATORCURRENT)
            _ = call(editor, SCI_SETINDICATORCURRENT, INDICATOR_AUTO_CLOSE)
            _ = call(editor, SCI_INDICATORCLEARRANGE, caret - 1, 1)
            _ = call(editor, SCI_SETINDICATORCURRENT, current)
        }

        // Sobretipeo: solo sobre un cierre que insertó el autocierre (indicador 13), aunque se haya
        // escrito texto en medio; un cierre tipeado a mano o venido del archivo no lo tiene.
        if character == next, closers.contains(character),
           call(editor, SCI_INDICATORVALUEAT, INDICATOR_AUTO_CLOSE, caret) != 0 {
            _ = call(editor, SCI_DELETERANGE, caret, 1)
            return
        }

        guard let closer = pairs[character] else { return }
        if quotes.contains(character) {
            guard isCode else { return }
            // Antes de la comilla: si hay una letra/dígito o la misma comilla, es un
            // apóstrofo o el cierre de un string, no una apertura.
            let previous = caret >= 2 ? call(editor, SCI_GETCHARAT, caret - 2) : 0
            if isWordByte(previous) || previous == character { return }
        }
        let nextIsFree = next == 0 || next == 0x20 || next == 0x09 || next == 0x0A || next == 0x0D
            || followers.contains(next)
        guard nextIsFree else { return }

        var text = [CChar(closer), 0]
        _ = text.withUnsafeMutableBufferPointer { buffer in
            ScintillaView.directCall(editor, message: SCI_INSERTTEXT, wParam: uptr_t(caret),
                                     lParam: sptr_t(bitPattern: UInt(bitPattern: buffer.baseAddress)))
        }
        // Lo escrito justo antes del cierre (inicio del tramo) no hereda la marca; lo escrito en
        // medio sí, y se limpia al entrar a charAdded.
        let previousIndicator = call(editor, SCI_GETINDICATORCURRENT)
        _ = call(editor, SCI_SETINDICATORCURRENT, INDICATOR_AUTO_CLOSE)
        _ = call(editor, SCI_SETINDICATORVALUE, 1)
        _ = call(editor, SCI_INDICATORFILLRANGE, caret, 1)
        _ = call(editor, SCI_SETINDICATORCURRENT, previousIndicator)
    }

    private static func isWordByte(_ byte: Int) -> Bool {
        // SCI_GETCHARAT devuelve char con signo: los bytes UTF-8 > 127 llegan negativos y
        // son parte de letras acentuadas.
        if byte < 0 || byte > 127 { return true }
        let scalar = Unicode.Scalar(UInt8(byte))
        return CharacterSet.alphanumerics.contains(scalar) || byte == Int(UInt8(ascii: "_"))
    }
}

// MARK: - Recortar espacios finales

/// Borra espacios y tabs al final de cada línea como una sola acción de deshacer.
func trimTrailingWhitespace(_ editor: ScintillaView) {
    let lineCount = call(editor, SCI_GETLINECOUNT)
    _ = call(editor, SCI_BEGINUNDOACTION)
    defer { _ = call(editor, SCI_ENDUNDOACTION) }
    // De abajo hacia arriba: borrar no corre las posiciones de las líneas que faltan.
    for line in stride(from: lineCount - 1, through: 0, by: -1) {
        let start = call(editor, SCI_POSITIONFROMLINE, line)
        let end = call(editor, SCI_GETLINEENDPOSITION, line)
        guard start >= 0, end > start else { continue }
        var trimFrom = end
        while trimFrom > start {
            let byte = call(editor, SCI_GETCHARAT, trimFrom - 1)
            guard byte == 0x20 || byte == 0x09 else { break }
            trimFrom -= 1
        }
        if trimFrom < end {
            _ = call(editor, SCI_DELETERANGE, trimFrom, end - trimFrom)
        }
    }
}
