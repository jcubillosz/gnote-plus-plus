import XCTest
@testable import NppMacPOC

final class CSVParserTests: XCTestCase {
    // MARK: detectDelimiter

    func testDelimitadorPorConteo() {
        XCTAssertEqual(detectDelimiter("a,b\n1,2", fileExtension: "csv"), ",")
        XCTAssertEqual(detectDelimiter("a;b;c\r\n1;2;3\r\n", fileExtension: nil), ";")
        XCTAssertEqual(detectDelimiter("a|b\n1|2", fileExtension: nil), "|")
    }

    func testDelimitadorPorExtensionYComillas() {
        XCTAssertEqual(detectDelimiter("a,b\n1,2", fileExtension: "TSV"), "\t")
        // Las comas entre comillas no cuentan.
        XCTAssertEqual(detectDelimiter("\"a,b\";c\n\"1,2\";3", fileExtension: nil), ";")
        XCTAssertEqual(detectDelimiter("", fileExtension: nil), ",")
    }

    // MARK: parseCSV

    func testFilasSimplesYRangosCrudos() {
        let t = parseCSV("a,b\r\nc,d\n", delimiter: ",")
        XCTAssertEqual(t.rows.map(\.fields), [["a", "b"], ["c", "d"]])
        XCTAssertEqual(t.rows.map(\.rawRange), [0..<5, 5..<9])
        XCTAssertEqual(t.rows.map(\.line), [0, 1])
        XCTAssertFalse(t.truncated)
        XCTAssertFalse(t.unterminatedQuote)
    }

    func testVacioYCamposVacios() {
        XCTAssertEqual(parseCSV("", delimiter: ",").rows, [])
        XCTAssertEqual(parseCSV("a,,b,", delimiter: ",").rows.first?.fields, ["a", "", "b", ""])
        XCTAssertEqual(parseCSV("\n", delimiter: ",").rows.map(\.fields), [[""]])
    }

    func testComillasEscapadasYSaltosDentro() {
        let t = parseCSV("\"a \"\"x\"\"\",\"l1\r\nl2\"\nz,w", delimiter: ",")
        XCTAssertEqual(t.rows.count, 2)
        XCTAssertEqual(t.rows[0].fields, ["a \"x\"", "l1\r\nl2"])
        // La segunda fila empieza en la línea 2: el campo entre comillas ocupó dos.
        XCTAssertEqual(t.rows[1].line, 2)
        XCTAssertEqual(t.rows[1].fields, ["z", "w"])
    }

    func testComillaEnMedioDelCampoEsLiteral() {
        XCTAssertEqual(parseCSV("a\"b,c", delimiter: ",").rows.first?.fields, ["a\"b", "c"])
    }

    func testComillaSinCerrar() {
        let t = parseCSV("a,\"b\nc,d", delimiter: ",")
        XCTAssertTrue(t.unterminatedQuote)
        XCTAssertEqual(t.rows.count, 1)
    }

    func testRangosEnBytesUTF8() {
        let t = parseCSV("ñ,é\nx", delimiter: ",")
        XCTAssertEqual(t.rows.map(\.rawRange), [0..<6, 6..<7])
        XCTAssertEqual(t.rows[0].fields, ["ñ", "é"])
    }

    func testTruncadoPorFilasYPorBytes() {
        let byRows = parseCSV("1\n2\n3\n", delimiter: ",", maxRows: 2)
        XCTAssertTrue(byRows.truncated)
        XCTAssertEqual(byRows.rows.count, 2)
        // Corte a mitad de la segunda fila: esa fila se descarta.
        let byBytes = parseCSV("aa,bb\ncc,dd\n", delimiter: ",", maxBytes: 8)
        XCTAssertTrue(byBytes.truncated)
        XCTAssertEqual(byBytes.rows.map(\.fields), [["aa", "bb"]])
    }

    func testTabulador() {
        XCTAssertEqual(parseCSV("a\tb,c", delimiter: "\t").rows.first?.fields, ["a", "b,c"])
    }

    // MARK: encabezado y orden

    func testAdivinarEncabezado() {
        XCTAssertTrue(guessHasHeader(parseCSV("nombre,edad\nana,3", delimiter: ",")))
        XCTAssertFalse(guessHasHeader(parseCSV("1,edad\nana,3", delimiter: ",")))
        XCTAssertFalse(guessHasHeader(parseCSV("a,a\nb,c", delimiter: ",")))
        XCTAssertFalse(guessHasHeader(parseCSV("nombre,edad", delimiter: ",")))
        XCTAssertFalse(guessHasHeader(parseCSV("nombre,\nana,3", delimiter: ",")))
    }

    func testOrdenNumericoTextoYEstable() {
        let t = parseCSV("n\n10\n9\nb\n9\na", delimiter: ",")
        XCTAssertEqual(sortedRowIndices(t, column: 0, ascending: true, skipHeader: true), [2, 4, 1, 5, 3])
        XCTAssertEqual(sortedRowIndices(t, column: 0, ascending: false, skipHeader: true), [3, 5, 1, 2, 4])
        // Columna inexistente: todas vacías, orden original.
        XCTAssertEqual(sortedRowIndices(t, column: 5, ascending: true, skipHeader: false), [0, 1, 2, 3, 4, 5])
    }

    func testReordenarDocumentoConservaEOLFinal() {
        let text = "h\nb\na"
        let t = parseCSV(text, delimiter: ",")
        let order = sortedRowIndices(t, column: 0, ascending: true, skipHeader: true)
        XCTAssertEqual(reorderedDocument(text, table: t, order: order, skipHeader: true, eol: "\n"), "h\na\nb")
    }

    func testReordenarDocumentoCRLF() {
        let text = "b\r\na\r\n"
        let t = parseCSV(text, delimiter: ",")
        let order = sortedRowIndices(t, column: 0, ascending: true, skipHeader: false)
        XCTAssertEqual(reorderedDocument(text, table: t, order: order, skipHeader: false, eol: "\r\n"), "a\r\nb\r\n")
        let noFinal = "b\r\na"
        let t2 = parseCSV(noFinal, delimiter: ",")
        XCTAssertEqual(reorderedDocument(noFinal, table: t2, order: [1, 0], skipHeader: false, eol: "\r\n"), "a\r\nb")
    }

    func testReordenarSinFilasDevuelveIgual() {
        XCTAssertEqual(reorderedDocument("", table: parseCSV("", delimiter: ","), order: [], skipHeader: false, eol: "\n"), "")
    }

    func testOffsetDeCampo() {
        let raw = Array("a,bb,c\n".utf8)[...]
        XCTAssertEqual(csvFieldByteOffset(raw, column: 0, delimiter: ","), 0)
        XCTAssertEqual(csvFieldByteOffset(raw, column: 2, delimiter: ","), 5)
        XCTAssertEqual(csvFieldByteOffset(Array("\"a,b\",c".utf8)[...], column: 1, delimiter: ","), 6)
        XCTAssertEqual(csvFieldByteOffset(raw, column: 9, delimiter: ","), 0)
    }

    func testOrdenDeDocumentoNoDisponible() {
        XCTAssertNil(documentSortOrder(parseCSV("a", delimiter: ","), column: 0, ascending: true, skipHeader: false))
        XCTAssertNil(documentSortOrder(parseCSV("a\n\"b", delimiter: ","), column: 0, ascending: true, skipHeader: false))
        XCTAssertNil(documentSortOrder(parseCSV("a\nb\nc", delimiter: ",", maxRows: 2), column: 0, ascending: true, skipHeader: false))
        XCTAssertEqual(documentSortOrder(parseCSV("b\na", delimiter: ","), column: 0, ascending: true, skipHeader: false), [1, 0])
    }
}
