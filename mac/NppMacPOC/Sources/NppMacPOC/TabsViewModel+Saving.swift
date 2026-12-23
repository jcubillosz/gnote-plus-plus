// Cerrar pestañas (con aviso de cambios sin guardar) y guardar a disco.
import AppKit
import Scintilla

extension TabsViewModel {
    // MARK: - Cerrar

    @discardableResult
    func saveAll(only subset: [Document]? = nil) -> Bool {
        let original = activeDocument
        for document in dirtyDocuments where subset?.contains(where: { $0 === document }) ?? true {
            guard let i = documents.firstIndex(where: { $0 === document }) else { continue }
            activate(at: i)
            guard saveActive() else { return false }
        }
        if let original, let i = documents.firstIndex(where: { $0 === original }) { activate(at: i) }
        return true
    }

    @discardableResult
    func closeAll() -> Bool { closeBatch(documents) }

    @discardableResult
    func closeOthers(keeping index: Int) -> Bool {
        guard documents.indices.contains(index) else { return true }
        let kept = documents[index]
        guard closeBatch(documents.filter { $0 !== kept }) else { return false }
        if let i = documents.firstIndex(where: { $0 === kept }) { activate(at: i) }
        return true
    }

    @discardableResult
    func closeToTheRight(of index: Int) -> Bool {
        guard documents.indices.contains(index) else { return true }
        return closeBatch(Array(documents[(index + 1)...]))
    }

    /// Snapshot por identidad: los índices se corren al ir cerrando.
    private func closeBatch(_ targets: [Document]) -> Bool {
        for doc in targets {
            guard let i = documents.firstIndex(where: { $0 === doc }) else { continue }
            if !close(at: i) { return false }
        }
        return true
    }

    enum SaveChoice { case save, cancel, discard }

    func askSaveBeforeClosing(_ document: Document) -> SaveChoice {
        let alert = NSAlert()
        alert.messageText = L("\(document.displayName) tiene cambios sin guardar.")
        alert.informativeText = L("Si no los guardas, se pierden.")
        alert.addButton(withTitle: L("Guardar"))
        let cancelButton = alert.addButton(withTitle: L("Cancelar"))
        // NSAlert solo asigna Escape a un botón titulado "Cancel"; en español Esc caía en otro.
        cancelButton.keyEquivalent = "\u{1b}"
        alert.addButton(withTitle: L("No guardar"))
        switch alert.runModal() {
        case .alertFirstButtonReturn: return .save
        case .alertThirdButtonReturn: return .discard
        default: return .cancel
        }
    }

    // MARK: - Guardar

    /// Texto en pantalla de los archivos abiertos con cambios sin guardar: Buscar en archivos busca
    /// en lo que el usuario ve, no en la versión de disco.
    func unsavedTexts() -> [URL: String] {
        syncDirtyFlagOfActiveDocument()
        var texts: [URL: String] = [:]
        for document in documents where document.isDirty && !document.isLargeFile {
            if let url = document.url { texts[url] = text(of: document) }
        }
        return texts
    }

    @discardableResult
    func saveActive() -> Bool {
        guard let document = activeDocument else { return false }
        guard let url = document.url else { return saveActiveAs() }
        return write(document: document, to: url)
    }

    /// Siempre pregunta el destino, incluso si el documento ya tiene ruta.
    @discardableResult
    func saveActiveAs() -> Bool {
        guard let document = activeDocument else { return false }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = document.displayName
        if let current = document.url {
            panel.directoryURL = current.deletingLastPathComponent()
        }
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        // B10: dos pestañas apuntando al mismo archivo se pisarían entre sí.
        if documents.contains(where: { $0 !== document && $0.url?.standardizedFileURL == url.standardizedFileURL }) {
            presentAlert(L("\(url.lastPathComponent) ya está abierto en otra pestaña."), detail: L("Ciérralo antes de guardar con ese nombre."))
            return false
        }

        // El documento se reapunta al destino nuevo SÓLO si la escritura salió
        // bien: si falla, renombrar la pestaña dejaría al usuario creyendo que su
        // trabajo vive en un archivo que nunca se creó.
        let previousExtension = document.url?.pathExtension.lowercased()
        let previousURL = document.url
        // charset de .editorconfig: solo en el primer guardado de un documento sin ruta.
        let previousEncoding = (document.encoding, document.encodingName)
        // Una conversión elegida a mano ("Convertir a") manda sobre el charset.
        if previousURL == nil, !document.pendingEncodingConversion, let charset = loadEditorConfig(for: url).props.charset,
           let (enc, name) = Self.encoding(forEditorConfigCharset: charset) {
            document.encoding = enc
            document.encodingName = name
        }
        guard write(document: document, to: url) else {
            (document.encoding, document.encodingName) = previousEncoding
            return false
        }
        document.url = url
        document.displayName = url.lastPathComponent
        reapplyEditorConfigToActive()
        updateWatchedFolders()
        recentFiles.add(url)
        // Guardar-como un documento bloqueado tiene que persistir la ruta nueva: si ya
        // tenía una ruta bloqueada, la migra; si era un "Nuevo" bloqueado solo para la
        // sesión, ahora que tiene ruta el bloqueo pasa a sobrevivir a cerrar la app.
        if document.isLocked {
            if let previousURL {
                LockedFiles.move(from: previousURL, to: url)
            } else {
                LockedFiles.set(url, locked: true)
            }
        }

        // Guardar como .py algo que era .txt tiene que recolorearlo. Va por
        // reapplyPreferencesAndTheme y no por applyLanguage directo porque
        // SCI_STYLECLEARALL pisa STYLE_LINENUMBER, el caret y la selección.
        if url.pathExtension.lowercased() != previousExtension {
            document.forcedLanguageName = nil
            document.languageProfile = profile(forExtension: url.pathExtension, of: document)
            reapplyPreferencesAndTheme()
        }
        // `documents` es @Published, pero Document es una clase: mutarle displayName
        // no republica nada por sí solo y la pestaña seguiría con el nombre viejo.
        objectWillChange.send()
        return true
    }

    // MARK: - Escritura a disco

    /// Devuelve true sólo si el archivo quedó escrito en disco.
    @discardableResult
    private func write(document: Document, to url: URL) -> Bool {
        // Otro programa modificó el archivo desde que se abrió/guardó acá: sin esto, guardar
        // pisaba sus cambios sin aviso.
        if document.url == url, !document.missingOnDisk, let recorded = document.diskStamp,
           let current = FileStamp.of(url), current != recorded,
           !confirmAction(
               message: L("\(document.displayName) cambió en disco desde que lo abriste."),
               detail: L("Otro programa lo modificó. Si lo sobrescribes, esos cambios se pierden."),
               confirmTitle: L("Sobrescribir")
           ) {
            return false
        }
        // El .editorconfig del destino manda sobre la preferencia global (en Guardar como el
        // documento todavía apunta a la ruta vieja, de ahí la resolución explícita).
        let config = document.url == url ? document.editorConfig : loadEditorConfig(for: url).props
        // Markdown no: dos espacios al final de línea son un salto de línea.
        let trim = config?.trimTrailingWhitespace
            ?? (preferences.trimTrailingWhitespaceOnSave && document.languageProfile.lexerName != "markdown")
        let finalNewline = config?.insertFinalNewline == true
        if !document.isLocked, trim || finalNewline {
            // Una sola acción de deshacer para recorte y salto final.
            _ = ScintillaView.directCall(editor, message: SCI_BEGINUNDOACTION, wParam: 0, lParam: 0)
            if trim { trimTrailingWhitespace(editor) }
            if finalNewline { ensureFinalNewline() }
            _ = ScintillaView.directCall(editor, message: SCI_ENDUNDOACTION, wParam: 0, lParam: 0)
        }
        let text = currentText(editor)
        guard let data = encode(text, for: document) else { return false }
        do {
            // .atomic escribe a un temporal y renombra: sin esto, un disco lleno o
            // un error de I/O a mitad de camino deja el archivo original truncado y
            // su contenido anterior perdido.
            // Escribir atómico sobre el symlink lo reemplazaría por un archivo normal: se escribe
            // en el destino real y la pestaña conserva la ruta del enlace.
            try data.write(to: url.resolvingSymlinksInPath(), options: .atomic)
            document.diskStamp = FileStamp.of(url)
            document.missingOnDisk = false
            // Guardar resuelve cualquier cambio externo pendiente.
            document.pendingExternalConflict = false
            document.needsReload = false
            document.pendingEncodingConversion = false
            document.isDirty = false
            SessionBackup.deleteBackup(of: document)
            SnippetStore.shared.documentSaved(at: url)
            _ = ScintillaView.directCall(editor, message: SCI_SETSAVEPOINT, wParam: 0, lParam: 0)
            // Diferido: en Guardar como la pestaña recién apunta a la ruta nueva al volver de write.
            gitGutter.invalidate(document)
            gitBlame.invalidate(document)
            DispatchQueue.main.async { [weak self] in
                guard let self, document === self.activeDocument else { return }
                self.gitGutter.refreshNow(document: document, editor: self.editor)
            }
            // Guardar recarga la vista previa HTML al instante, sin esperar el debounce.
            if document === activeDocument, activeDocumentShowsHTMLPreview, activePreviewMode != .editor {
                htmlPreview.refreshNow(text: text, baseDirectory: url.deletingLastPathComponent(), documentID: document.id)
            }
            // Mismo motivo que en setActiveDirty(): sin esto, el punto de la pestaña
            // seguiría visible después de guardar hasta el próximo cambio de pestaña.
            objectWillChange.send()
            return true
        } catch {
            presentAlert(
                L("No se pudo guardar \(document.displayName)."),
                detail: error.localizedDescription
            )
            return false
        }
    }

    /// Codifica con el encoding con el que se abrió el archivo, para no convertirlo
    /// sin que el usuario lo pida. Si el texto dejó de ser representable en ese
    /// encoding (pegar un emoji en un archivo Latin-1, por ejemplo) ofrece pasarlo
    /// a UTF-8 en vez de abortar en silencio, que era lo que pasaba antes: el
    /// guardado no hacía nada y el usuario creía que había guardado.
    private func encode(_ text: String, for document: Document) -> Data? {
        if let data = encodeText(text, as: document.encoding, writesUTF16BOM: document.writesUTF16BOM) {
            return data
        }

        let previousName = document.encodingName
        let alert = NSAlert()
        alert.messageText = L("El texto no se puede guardar como \(previousName).")
        alert.informativeText = L("Tiene caracteres que ese encoding no representa. Guardarlo como UTF-8 los admite todos, pero cambia la codificación del archivo.")
        alert.addButtons(confirm: L("Guardar como UTF-8"))
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }

        document.encoding = .utf8
        document.encodingName = "UTF-8"
        document.encodingNote = L("Convertido desde \(previousName) al guardar: el texto tenía caracteres que \(previousName) no representa.")
        publishFileInfo(of: document)
        // Data(_:) sobre la vista utf8 no es opcional — todo String es representable
        // en UTF-8, y devolver un Data? acá reintroduciría un fallo silencioso.
        return Data(text.utf8)
    }
}
