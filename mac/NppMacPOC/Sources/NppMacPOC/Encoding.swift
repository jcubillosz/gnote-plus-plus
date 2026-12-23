import Foundation
import CUchardet

/// Fin de línea del archivo. Los valores crudos son los de Scintilla (SC_EOL_*),
/// así que se pasan directo a SCI_SETEOLMODE sin traducir.
enum EOLMode: Int {
    case crlf = 0
    case cr = 1
    case lf = 2

    var displayName: String {
        switch self {
        case .crlf: return "CRLF"
        case .cr: return "CR"
        case .lf: return "LF"
        }
    }
}

/// Un archivo leído de disco, con todo lo necesario para volver a escribirlo igual.
struct DecodedFile {
    let text: String
    /// El encoding real, para round-trip al guardar. Separado de `encodingName`
    /// porque ese es para mostrar y a veces lleva una aclaración entre paréntesis.
    let encoding: String.Encoding
    let encodingName: String
    /// Aclaración sobre por qué se eligió este encoding, cuando la detección no
    /// fue directa. Se muestra como tooltip; nil si uchardet acertó sin ayuda.
    let note: String?
    let eol: EOLMode
}

/// `text` sin el BOM de UTF-16, que se informa aparte: guardar tiene que reponerlo igual.
func decodeText(_ data: Data, as encoding: String.Encoding) -> (text: String, hasUTF16BOM: Bool)? {
    let hasBOM = utf16BOM(for: encoding).map { data.starts(with: $0) } ?? false
    guard let text = String(data: hasBOM ? data.dropFirst(2) : data, encoding: encoding) else { return nil }
    return (text, hasBOM)
}

/// nil si `encoding` no puede representar el texto. Foundation no escribe BOM en UTF-16LE/BE, y sin
/// él uchardet no reconoce el archivo al volver a abrirlo.
func encodeText(_ text: String, as encoding: String.Encoding, writesUTF16BOM: Bool) -> Data? {
    guard let data = text.data(using: encoding) else { return nil }
    guard writesUTF16BOM, let bom = utf16BOM(for: encoding) else { return data }
    return Data(bom) + data
}

private func utf16BOM(for encoding: String.Encoding) -> [UInt8]? {
    switch encoding {
    case .utf16LittleEndian: return [0xFF, 0xFE]
    case .utf16BigEndian: return [0xFE, 0xFF]
    default: return nil
    }
}

// Detección de encoding vía uchardet real (PowerEditor/src/uchardet, portado sin cambios de lógica).
//
// Limitación conocida — el BOM de UTF-8: Foundation no lo saca al decodificar, así que el U+FEFF
// queda como un carácter editable en la posición 0 (Ln 1 Col 1 es en realidad la columna 2) y se
// puede borrar sin querer. El round-trip de bytes igual funciona porque al codificar se vuelve a
// emitir. El de UTF-16 sí se maneja aparte (decodeText/encodeText).
func decodeWithDetectedEncoding(_ data: Data, sampleLimit: Int? = nil) -> DecodedFile {
    let handle = uchardet_new()
    defer { uchardet_delete(handle) }

    data.withUnsafeBytes { (rawBuffer: UnsafeRawBufferPointer) in
        guard let base = rawBuffer.bindMemory(to: CChar.self).baseAddress else { return }
        // Con límite solo se detecta sobre el prefijo; la decodificación de abajo sigue siendo completa.
        _ = uchardet_handle_data(handle, base, min(data.count, sampleLimit ?? data.count))
    }
    uchardet_data_end(handle)

    let charsetName = String(cString: uchardet_get_charset(handle))

    guard !charsetName.isEmpty else {
        // uchardet no siempre puede clasificar muestras chicas o mayormente-ASCII con pocos bytes altos
        // (limitación estadística real del detector, no bug de integración). Antes de rendirnos:
        // preferimos UTF-8 si es válido, y si no, Latin-1 (decodifica cualquier byte sin corromper,
        // a diferencia de forzar UTF-8 con reemplazo por U+FFFD).
        if let utf8 = String(data: data, encoding: .utf8) {
            return decoded(utf8, .utf8, "UTF-8",
                           note: L("No se detectó un encoding específico, pero el contenido es UTF-8 válido."))
        }
        if let latin1 = String(data: data, encoding: .isoLatin1) {
            return decoded(latin1, .isoLatin1, "ISO-8859-1",
                           note: L("No se detectó encoding y el contenido no era UTF-8 válido."))
        }
        return decoded(String(decoding: data, as: UTF8.self), .utf8, "UTF-8",
                       note: L("No se pudo determinar el encoding; se forzó UTF-8 reemplazando los bytes inválidos."))
    }

    // uchardet dice "UTF-16" a secas, solo por el BOM. Con esa codificación Foundation escribe siempre
    // little endian; con la explícita el archivo conserva su orden de bytes.
    if charsetName == "UTF-16" {
        let (encoding, name): (String.Encoding, String) = data.starts(with: [0xFE, 0xFF])
            ? (.utf16BigEndian, "UTF-16BE") : (.utf16LittleEndian, "UTF-16LE")
        if let result = decodeText(data, as: encoding) { return decoded(result.text, encoding, name, note: nil) }
    }

    let cfEncoding = CFStringConvertIANACharSetNameToEncoding(charsetName as CFString)
    if cfEncoding != kCFStringEncodingInvalidId {
        let nsEncoding = CFStringConvertEncodingToNSStringEncoding(cfEncoding)
        let encoding = String.Encoding(rawValue: nsEncoding)
        if let text = String(data: data, encoding: encoding) {
            return decoded(text, encoding, charsetName, note: nil)
        }
    }

    // Fallback si el mapeo IANA→String.Encoding falla o el decode no es válido para ese charset.
    if let utf8 = String(data: data, encoding: .utf8) {
        return decoded(utf8, .utf8, "UTF-8",
                       note: L("Se detectó \(charsetName), pero el contenido no decodificaba como tal; se usó UTF-8."))
    }
    return decoded(String(decoding: data, as: UTF8.self), .utf8, "UTF-8",
                   note: L("Se detectó \(charsetName), pero no se pudo decodificar; se forzó UTF-8 reemplazando los bytes inválidos."))
}

private func decoded(_ text: String, _ encoding: String.Encoding, _ name: String, note: String?) -> DecodedFile {
    DecodedFile(text: text, encoding: encoding, encodingName: name, note: note, eol: detectEOL(text))
}

/// Detecta el fin de línea por la PRIMERA aparición: un archivo de EOL mezclado
/// se trata como si fuera del tipo con el que empieza, que es lo que hace
/// Notepad++. No se convierte nada al abrir — convertir en silencio modificaría
/// el archivo sin que el usuario lo pida.
func detectEOL(_ text: String) -> EOLMode {
    let bytes = text.utf8
    var i = bytes.startIndex
    while i < bytes.endIndex {
        switch bytes[i] {
        case 0x0D: // CR, solo o seguido de LF
            let next = bytes.index(after: i)
            return (next < bytes.endIndex && bytes[next] == 0x0A) ? .crlf : .cr
        case 0x0A:
            return .lf
        default:
            i = bytes.index(after: i)
        }
    }
    // Archivo de una sola línea o vacío: LF, el default de macOS.
    return .lf
}
