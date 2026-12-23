import Foundation

// BEGIN-PURE
struct UnrepresentableCharacter: Equatable {
    let line: Int
    let column: Int
    let character: Character
}

/// Primer carácter que `encoding` no puede representar (línea y columna desde 1, en caracteres).
func firstUnrepresentableCharacter(in text: String, encoding: String.Encoding) -> UnrepresentableCharacter? {
    // Camino rápido: la mayoría de las conversiones son representables.
    if text.data(using: encoding) != nil { return nil }
    var line = 1, column = 1
    for c in text {
        if String(c).data(using: encoding) == nil {
            return UnrepresentableCharacter(line: line, column: column, character: c)
        }
        // "\r\n" es un solo Character en Swift: cuenta un único salto.
        if c == "\n" || c == "\r\n" || c == "\r" {
            line += 1
            column = 1
        } else {
            column += 1
        }
    }
    return nil
}

func stringEncoding(named ianaName: String) -> String.Encoding? {
    let cf = CFStringConvertIANACharSetNameToEncoding(ianaName as CFString)
    guard cf != kCFStringEncodingInvalidId else { return nil }
    return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(cf))
}

/// Codificación de destino de una conversión pendiente guardada en la sesión; nil si no hay
/// (sesiones anteriores al campo, o nombre que ya no resuelve).
func pendingConversionTarget(savedEncodingName: String?, pending: Bool?) -> String.Encoding? {
    guard pending == true, let name = savedEncodingName else { return nil }
    return stringEncoding(named: name)
}

/// Una conversión de codificación pendiente no cambia el texto, así que Scintilla la ve como "limpia".
func effectiveDirty(scintillaModified: Bool, pendingEncodingConversion: Bool) -> Bool {
    scintillaModified || pendingEncodingConversion
}
// END-PURE

extension TabsViewModel {
    /// Cambia la codificación con la que se guardará el documento activo; el texto en pantalla no cambia.
    func convertActiveDocument(toEncoding name: String) {
        guard let document = activeDocument, !document.isLocked, let encoding = stringEncoding(named: name) else { return }
        guard encoding != document.encoding else { return }
        let text = currentText(editor)
        if let bad = firstUnrepresentableCharacter(in: text, encoding: encoding) {
            presentAlert(
                L("No se puede convertir a \(name)."),
                detail: L("El carácter \(String(bad.character)) (línea \(bad.line), columna \(bad.column)) no existe en esa codificación. El documento quedó como estaba.")
            )
            return
        }
        let previous = document.encodingName
        document.encoding = encoding
        document.encodingName = name
        document.encodingNote = L("Convertido desde \(previous).")
        document.writesUTF16BOM = true
        document.pendingEncodingConversion = true
        document.isDirty = true
        // Sin edición de texto nadie más marca el respaldo: sin esto la conversión no entraría al tick.
        document.backupPending = true
        objectWillChange.send()
        publishFileInfo(of: document)
    }
}
