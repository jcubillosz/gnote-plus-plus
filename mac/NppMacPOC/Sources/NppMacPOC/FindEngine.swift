import Scintilla

/// Motor de búsqueda/reemplazo sobre la API de "target" de Scintilla. No mantiene estado propio:
/// lee/escribe FindViewModel y opera directamente sobre el editor compartido.

func buildSearchFlags(_ find: FindViewModel) -> Int {
    var flags = 0
    if find.matchCase { flags |= SCFIND_MATCHCASE }
    if find.wholeWord { flags |= SCFIND_WHOLEWORD }
    if find.useRegex { flags |= (SCFIND_REGEXP | SCFIND_CXX11REGEX) }
    return flags
}

/// Tope del resaltado, que se rehace en cada pausa al tipear; el contador muestra "+" si se corta.
let maxHighlightedMatches = 100_000

/// Busca `find.findText` en el rango [from, to) del documento. Devuelve el rango encontrado
/// (start, end) o nil si no hay coincidencia. No modifica selección ni target fuera de la llamada.
/// Deja en `find.regexProblem` por qué no se pudo buscar.
private func search(editor: ScintillaView, find: FindViewModel, from: Int, to: Int) -> (start: Int, end: Int)? {
    guard !find.findText.isEmpty else { return nil }
    _ = ScintillaView.directCall(editor, message: SCI_SETSEARCHFLAGS, wParam: uptr_t(buildSearchFlags(find)), lParam: 0)
    _ = ScintillaView.directCall(editor, message: SCI_SETTARGETSTART, wParam: uptr_t(from), lParam: 0)
    _ = ScintillaView.directCall(editor, message: SCI_SETTARGETEND, wParam: uptr_t(to), lParam: 0)

    _ = ScintillaView.directCall(editor, message: SCI_SETSTATUS, wParam: 0, lParam: 0)
    var foundStart: sptr_t = -1
    find.findText.withCString { cstr in
        foundStart = ScintillaView.directCall(
            editor, message: SCI_SEARCHINTARGET,
            wParam: uptr_t(find.findText.utf8.count),
            lParam: sptr_t(bitPattern: UInt(bitPattern: cstr))
        )
    }
    // Con una regex inválida Scintilla devuelve lo mismo que sin coincidencias; solo el estado los distingue.
    let status = Int(ScintillaView.directCall(editor, message: SCI_GETSTATUS, wParam: 0, lParam: 0))
    let problem = status == SC_STATUS_WARN_REGEX ? RegexProblem(rejectedPattern: find.findText) : nil
    if find.regexProblem != problem { find.regexProblem = problem }
    _ = ScintillaView.directCall(editor, message: SCI_SETSTATUS, wParam: 0, lParam: 0)
    guard foundStart >= 0 else { return nil }
    let start = Int(ScintillaView.directCall(editor, message: SCI_GETTARGETSTART, wParam: 0, lParam: 0))
    let end = Int(ScintillaView.directCall(editor, message: SCI_GETTARGETEND, wParam: 0, lParam: 0))
    return (start, end)
}

/// Entrega en orden, sin solaparse, las coincidencias de [from, limit) hasta que `body` devuelva
/// false. Contar, resaltar, marcar y reemplazar pasan por acá para ver siempre las mismas.
private func forEachMatch(editor: ScintillaView, find: FindViewModel, from: Int, to limit: Int,
                          _ body: ((start: Int, end: Int)) -> Bool) {
    var cursor = from
    var previousEnd: Int?
    while cursor <= limit, let match = search(editor: editor, find: find, from: cursor, to: limit) {
        let isEmpty = match.start == match.end
        // Una coincidencia vacía pegada a la anterior no cuenta: `.*` da una por línea, no dos.
        if !(isEmpty && match.start == previousEnd) {
            guard body(match) else { return }
            previousEnd = match.end
        }
        if isEmpty {
            // Avanza un carácter entero (no parte UTF-8 ni CRLF); al final del documento no avanza.
            let next = Int(ScintillaView.directCall(editor, message: SCI_POSITIONAFTER, wParam: uptr_t(match.end), lParam: 0))
            guard next > match.end else { return }
            cursor = next
        } else {
            cursor = match.end
        }
    }
}

private func selectAndReveal(editor: ScintillaView, start: Int, end: Int) {
    _ = ScintillaView.directCall(editor, message: SCI_SETSEL, wParam: uptr_t(start), lParam: sptr_t(end))
    _ = ScintillaView.directCall(editor, message: SCI_SCROLLCARET, wParam: 0, lParam: 0)

    markCurrentMatch(editor: editor, start: start, end: end)
}

/// Marca [start, end) como match actual: borde del indicador 10 (limpiado del resto del
/// documento) y SIN el relleno del 9, que mezclado con el color de selección dejaba el match
/// actual casi igual a los demás. El match anterior recupera su relleno del 9 si "resaltar
/// todo" está pintado.
private func markCurrentMatch(editor: ScintillaView, start: Int, end: Int) {
    let docLength = Int(ScintillaView.directCall(editor, message: SCI_GETLENGTH, wParam: 0, lParam: 0))
    if let previous = indicatorRun(editor: editor, indicator: INDICATOR_FIND_CURRENT, docLength: docLength),
       indicatorRun(editor: editor, indicator: INDICATOR_FIND_HIGHLIGHT, docLength: docLength) != nil {
        _ = ScintillaView.directCall(editor, message: SCI_SETINDICATORCURRENT, wParam: uptr_t(INDICATOR_FIND_HIGHLIGHT), lParam: 0)
        _ = ScintillaView.directCall(editor, message: SCI_INDICATORFILLRANGE, wParam: uptr_t(previous.start), lParam: sptr_t(previous.end - previous.start))
    }
    _ = ScintillaView.directCall(editor, message: SCI_SETINDICATORCURRENT, wParam: uptr_t(INDICATOR_FIND_CURRENT), lParam: 0)
    _ = ScintillaView.directCall(editor, message: SCI_INDICATORCLEARRANGE, wParam: 0, lParam: sptr_t(docLength))
    _ = ScintillaView.directCall(editor, message: SCI_INDICATORFILLRANGE, wParam: uptr_t(start), lParam: sptr_t(end - start))
    _ = ScintillaView.directCall(editor, message: SCI_SETINDICATORCURRENT, wParam: uptr_t(INDICATOR_FIND_HIGHLIGHT), lParam: 0)
    _ = ScintillaView.directCall(editor, message: SCI_INDICATORCLEARRANGE, wParam: uptr_t(start), lParam: sptr_t(end - start))
}

/// Primer tramo del documento con el indicador puesto, o nil si no hay ninguno.
private func indicatorRun(editor: ScintillaView, indicator: Int, docLength: Int) -> (start: Int, end: Int)? {
    guard docLength > 0 else { return nil }
    var start = 0
    if ScintillaView.directCall(editor, message: SCI_INDICATORVALUEAT, wParam: uptr_t(indicator), lParam: 0) == 0 {
        start = Int(ScintillaView.directCall(editor, message: SCI_INDICATOREND, wParam: uptr_t(indicator), lParam: 0))
    }
    guard start < docLength else { return nil }
    let end = Int(ScintillaView.directCall(editor, message: SCI_INDICATOREND, wParam: uptr_t(indicator), lParam: sptr_t(start)))
    return end > start ? (start, end) : nil
}

/// Busca hacia adelante desde el final de la selección actual. Wrap-around: si no encuentra
/// hasta el final del documento, reintenta una vez desde la posición 0.
func findNext(editor: ScintillaView, find: FindViewModel) {
    let docLength = Int(ScintillaView.directCall(editor, message: SCI_GETLENGTH, wParam: 0, lParam: 0))
    let selEnd = Int(ScintillaView.directCall(editor, message: SCI_GETSELECTIONEND, wParam: 0, lParam: 0))

    if let match = search(editor: editor, find: find, from: selEnd, to: docLength) {
        selectAndReveal(editor: editor, start: match.start, end: match.end)
    } else if let match = search(editor: editor, find: find, from: 0, to: selEnd) {
        selectAndReveal(editor: editor, start: match.start, end: match.end)
    }
    updateCurrentMatchIndex(editor: editor, find: find)
}

/// Busca hacia atrás desde el principio de la selección actual. Wrap-around simétrico a findNext:
/// Scintilla busca hacia atrás cuando targetStart > targetEnd.
func findPrevious(editor: ScintillaView, find: FindViewModel) {
    let docLength = Int(ScintillaView.directCall(editor, message: SCI_GETLENGTH, wParam: 0, lParam: 0))
    let selStart = Int(ScintillaView.directCall(editor, message: SCI_GETSELECTIONSTART, wParam: 0, lParam: 0))

    if let match = search(editor: editor, find: find, from: selStart, to: 0) {
        selectAndReveal(editor: editor, start: match.start, end: match.end)
    } else if let match = search(editor: editor, find: find, from: docLength, to: selStart) {
        selectAndReveal(editor: editor, start: match.start, end: match.end)
    }
    updateCurrentMatchIndex(editor: editor, find: find)
}

/// Posición (1-based) de la selección entre las coincidencias, para el contador "n/total" de
/// la barra; 0 si la selección no es una coincidencia. Antes nadie la actualizaba al navegar y
/// el contador quedaba en "0/N".
private func updateCurrentMatchIndex(editor: ScintillaView, find: FindViewModel) {
    // Archivo grande: el contador no se muestra y recorrer el documento en cada "siguiente" es O(n).
    guard find.autoHighlightEnabled else {
        find.currentMatchIndex = 0
        return
    }
    let docLength = Int(ScintillaView.directCall(editor, message: SCI_GETLENGTH, wParam: 0, lParam: 0))
    let selStart = Int(ScintillaView.directCall(editor, message: SCI_GETSELECTIONSTART, wParam: 0, lParam: 0))
    let selEnd = Int(ScintillaView.directCall(editor, message: SCI_GETSELECTIONEND, wParam: 0, lParam: 0))
    var ordinal = 0
    var current = 0
    forEachMatch(editor: editor, find: find, from: 0, to: docLength) { match in
        ordinal += 1
        if match.start == selStart, match.end == selEnd { current = ordinal }
        return match.start < selStart
    }
    find.currentMatchIndex = current
}

/// Reemplaza la selección actual SOLO si coincide exactamente con una búsqueda de find.findText
/// (mismo target que dejó la última llamada a search/findNext/findPrevious), luego avanza al
/// siguiente match. Si la selección actual no es un match válido, primero busca uno.
func replaceCurrent(editor: ScintillaView, find: FindViewModel) {
    guard !find.findText.isEmpty else { return }
    let selStart = Int(ScintillaView.directCall(editor, message: SCI_GETSELECTIONSTART, wParam: 0, lParam: 0))
    let selEnd = Int(ScintillaView.directCall(editor, message: SCI_GETSELECTIONEND, wParam: 0, lParam: 0))

    guard let match = search(editor: editor, find: find, from: selStart, to: selEnd), match.start == selStart, match.end == selEnd else {
        findNext(editor: editor, find: find)
        return
    }

    _ = ScintillaView.directCall(editor, message: SCI_SETTARGETSTART, wParam: uptr_t(match.start), lParam: 0)
    _ = ScintillaView.directCall(editor, message: SCI_SETTARGETEND, wParam: uptr_t(match.end), lParam: 0)
    find.replaceText.withCString { cstr in
        let message = find.useRegex ? SCI_REPLACETARGETRE : SCI_REPLACETARGET
        _ = ScintillaView.directCall(
            editor, message: message,
            wParam: uptr_t(find.replaceText.utf8.count),
            lParam: sptr_t(bitPattern: UInt(bitPattern: cstr))
        )
    }
    findNext(editor: editor, find: find)
    highlightAllMatches(editor: editor, find: find)
}

/// Reemplaza todas las coincidencias en dos pasos: primero las ubica sobre el texto original y
/// después reemplaza de la última a la primera. Reemplazar mientras se busca no sirve: cada borrado
/// cambia el contexto de lo que sigue (`^a` → "" en "aaa" iría borrando toda la línea).
func replaceAll(editor: ScintillaView, find: FindViewModel) {
    guard !find.findText.isEmpty else { return }
    let selStart = Int(ScintillaView.directCall(editor, message: SCI_GETSELECTIONSTART, wParam: 0, lParam: 0))
    let selEnd = Int(ScintillaView.directCall(editor, message: SCI_GETSELECTIONEND, wParam: 0, lParam: 0))
    let useSelection = find.inSelection && selStart < selEnd
    let from = useSelection ? selStart : 0
    let limit = useSelection ? selEnd : Int(ScintillaView.directCall(editor, message: SCI_GETLENGTH, wParam: 0, lParam: 0))
    let edits = plannedReplacements(editor: editor, find: find, from: from, to: limit)

    // Un solo paso de deshacer para todo el reemplazo (también si no hubo coincidencias).
    _ = ScintillaView.directCall(editor, message: SCI_BEGINUNDOACTION, wParam: 0, lParam: 0)
    var newLimit = limit
    for edit in edits.reversed() {
        _ = ScintillaView.directCall(editor, message: SCI_SETTARGETSTART, wParam: uptr_t(edit.start), lParam: 0)
        _ = ScintillaView.directCall(editor, message: SCI_SETTARGETEND, wParam: uptr_t(edit.end), lParam: 0)
        // SCI_REPLACETARGET y no la variante RE: los grupos ya están expandidos en `edit.text`.
        edit.text.withUnsafeBufferPointer { buffer in
            _ = ScintillaView.directCall(
                editor, message: SCI_REPLACETARGET,
                wParam: uptr_t(buffer.count),
                lParam: sptr_t(bitPattern: UInt(bitPattern: buffer.baseAddress))
            )
        }
        newLimit += edit.text.count - (edit.end - edit.start)
    }
    _ = ScintillaView.directCall(editor, message: SCI_ENDUNDOACTION, wParam: 0, lParam: 0)

    if useSelection {
        _ = ScintillaView.directCall(editor, message: SCI_SETSEL, wParam: uptr_t(selStart), lParam: sptr_t(newLimit))
    }
    find.matchCount = edits.count
    find.matchCountIsPartial = false
    find.currentMatchIndex = edits.isEmpty ? 0 : 1
    highlightAllMatches(editor: editor, find: find)
}

/// Coincidencias en [from, limit), en orden y sin solaparse, cada una con su texto de reemplazo. Con
/// regex los grupos solo se pueden leer justo después de cada búsqueda, por eso se expanden acá.
private func plannedReplacements(editor: ScintillaView, find: FindViewModel, from: Int, to limit: Int) -> [(start: Int, end: Int, text: [UInt8])] {
    let template = Array(find.replaceText.utf8)
    var edits: [(start: Int, end: Int, text: [UInt8])] = []
    forEachMatch(editor: editor, find: find, from: from, to: limit) { match in
        let text = find.useRegex
            ? expandRegexReplacement(template) { regexGroup($0, editor: editor, match: match) }
            : template
        edits.append((match.start, match.end, text))
        return true
    }
    return edits
}

/// Texto del grupo `number` de la última búsqueda (0 = la coincidencia entera).
private func regexGroup(_ number: Int, editor: ScintillaView, match: (start: Int, end: Int)) -> [UInt8] {
    if number == 0 {
        return (match.start..<match.end).map {
            UInt8(truncatingIfNeeded: ScintillaView.directCall(editor, message: SCI_GETCHARAT, wParam: uptr_t($0), lParam: 0))
        }
    }
    let length = Int(ScintillaView.directCall(editor, message: SCI_GETTAG, wParam: uptr_t(number), lParam: 0))
    guard length > 0 else { return [] }
    var buffer = [UInt8](repeating: 0, count: length + 1) // Scintilla escribe también el NUL final
    buffer.withUnsafeMutableBufferPointer { pointer in
        _ = ScintillaView.directCall(editor, message: SCI_GETTAG, wParam: uptr_t(number),
                                     lParam: sptr_t(bitPattern: UInt(bitPattern: pointer.baseAddress)))
    }
    return Array(buffer.prefix(length))
}

/// Expande el texto de reemplazo con las reglas de SCI_REPLACETARGETRE, que es lo que usa "Reemplazar"
/// de a uno: `\0`–`\9` grupos, `\a \b \f \n \r \t \v \\` escapes; cualquier otra `\` queda literal.
func expandRegexReplacement(_ template: [UInt8], group: (Int) -> [UInt8]) -> [UInt8] {
    let backslash = UInt8(ascii: "\\")
    let escapes: [UInt8: UInt8] = [
        UInt8(ascii: "a"): 0x07, UInt8(ascii: "b"): 0x08, UInt8(ascii: "f"): 0x0C, UInt8(ascii: "n"): 0x0A,
        UInt8(ascii: "r"): 0x0D, UInt8(ascii: "t"): 0x09, UInt8(ascii: "v"): 0x0B, backslash: backslash
    ]
    var result: [UInt8] = []
    var index = 0
    while index < template.count {
        let byte = template[index]
        index += 1
        guard byte == backslash, index < template.count else {
            result.append(byte)
            continue
        }
        let next = template[index]
        if next >= UInt8(ascii: "0"), next <= UInt8(ascii: "9") {
            result += group(Int(next - UInt8(ascii: "0")))
            index += 1
        } else if let escaped = escapes[next] {
            result.append(escaped)
            index += 1
        } else {
            result.append(backslash)
        }
    }
    return result
}

/// Limpia y vuelve a pintar el indicador de highlight sobre TODAS las coincidencias actuales.
func highlightAllMatches(editor: ScintillaView, find: FindViewModel) {
    clearHighlights(editor: editor)
    // Archivo grande: recorrer todo el documento por cada tecla no escala; buscar/reemplazar siguen.
    guard find.autoHighlightEnabled else {
        find.matchCount = 0
        find.matchCountIsPartial = false
        find.currentMatchIndex = 0
        return
    }
    guard !find.findText.isEmpty else {
        find.matchCount = 0
        find.matchCountIsPartial = false
        find.currentMatchIndex = 0
        return
    }

    let docLength = Int(ScintillaView.directCall(editor, message: SCI_GETLENGTH, wParam: 0, lParam: 0))
    _ = ScintillaView.directCall(editor, message: SCI_SETINDICATORCURRENT, wParam: uptr_t(INDICATOR_FIND_HIGHLIGHT), lParam: 0)

    let selStart = Int(ScintillaView.directCall(editor, message: SCI_GETSELECTIONSTART, wParam: 0, lParam: 0))
    let selEnd = Int(ScintillaView.directCall(editor, message: SCI_GETSELECTIONEND, wParam: 0, lParam: 0))
    var selectionIsMatch = false
    var currentOrdinal = 0
    var count = 0
    var isPartial = false
    forEachMatch(editor: editor, find: find, from: 0, to: docLength) { match in
        guard count < maxHighlightedMatches else {
            isPartial = true
            return false
        }
        _ = ScintillaView.directCall(editor, message: SCI_INDICATORFILLRANGE, wParam: uptr_t(match.start), lParam: sptr_t(match.end - match.start))
        count += 1
        if match.start == selStart, match.end == selEnd { selectionIsMatch = true; currentOrdinal = count }
        return true
    }

    find.matchCountIsPartial = isPartial
    find.matchCount = count
    find.currentMatchIndex = currentOrdinal

    // Si ya hay un match actual seleccionado, repintar el indicador 10 encima del highlight
    // general recién pintado — si no, el highlight-all pisa la marca roja del match actual
    // (ver bug replaceCurrent/replaceAll/scheduleHighlight en final-fix-findings.md). Solo si
    // la selección ES una coincidencia: una selección cualquiera no debe perder el relleno.
    if selStart != selEnd, selectionIsMatch {
        markCurrentMatch(editor: editor, start: selStart, end: selEnd)
    }
}

func clearHighlights(editor: ScintillaView) {
    let docLength = Int(ScintillaView.directCall(editor, message: SCI_GETLENGTH, wParam: 0, lParam: 0))
    _ = ScintillaView.directCall(editor, message: SCI_SETINDICATORCURRENT, wParam: uptr_t(INDICATOR_FIND_HIGHLIGHT), lParam: 0)
    _ = ScintillaView.directCall(editor, message: SCI_INDICATORCLEARRANGE, wParam: 0, lParam: sptr_t(docLength))
    _ = ScintillaView.directCall(editor, message: SCI_SETINDICATORCURRENT, wParam: uptr_t(INDICATOR_FIND_CURRENT), lParam: 0)
    _ = ScintillaView.directCall(editor, message: SCI_INDICATORCLEARRANGE, wParam: 0, lParam: sptr_t(docLength))
}

/// Marca (indicador 14) todas las coincidencias sin borrar las marcas previas; con `bookmarkLines`
/// agrega además el marcador de línea. Devuelve cuántas coincidencias marcó.
func markAllMatches(editor: ScintillaView, find: FindViewModel, bookmarkLines: Bool) -> Int {
    guard !find.findText.isEmpty else { return 0 }
    let docLength = Int(ScintillaView.directCall(editor, message: SCI_GETLENGTH, wParam: 0, lParam: 0))
    _ = ScintillaView.directCall(editor, message: SCI_SETINDICATORCURRENT, wParam: uptr_t(INDICATOR_MARK), lParam: 0)
    var count = 0
    forEachMatch(editor: editor, find: find, from: 0, to: docLength) { match in
        if match.end > match.start {
            _ = ScintillaView.directCall(editor, message: SCI_INDICATORFILLRANGE, wParam: uptr_t(match.start), lParam: sptr_t(match.end - match.start))
        }
        if bookmarkLines {
            let line = ScintillaView.directCall(editor, message: SCI_LINEFROMPOSITION, wParam: uptr_t(match.start), lParam: 0)
            _ = ScintillaView.directCall(editor, message: SCI_MARKERADD, wParam: uptr_t(line), lParam: sptr_t(MARKER_BOOKMARK))
        }
        count += 1
        return true
    }
    return count
}

/// Borra solo las marcas del indicador 14 (no toca los marcadores de línea).
func clearMarks(editor: ScintillaView) {
    let docLength = Int(ScintillaView.directCall(editor, message: SCI_GETLENGTH, wParam: 0, lParam: 0))
    _ = ScintillaView.directCall(editor, message: SCI_SETINDICATORCURRENT, wParam: uptr_t(INDICATOR_MARK), lParam: 0)
    _ = ScintillaView.directCall(editor, message: SCI_INDICATORCLEARRANGE, wParam: 0, lParam: sptr_t(docLength))
}
