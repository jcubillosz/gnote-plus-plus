import CoreGraphics
import Foundation

// BEGIN-PURE
// Subconjunto de SVG de los íconos propios (Resources/icons): solo CoreGraphics, para que el
// script de la hoja de muestra lo compile sin la app.

enum IconPathError: Error, Equatable {
    case unsupported(String)
    case malformed(String)
}

/// Parsea el atributo `d` de un `<path>` SVG (comandos M L H V C S Q T Z, absolutos y relativos).
func parseSVGPath(_ d: String) throws -> CGPath {
    var scanner = SVGPathScanner(Array(d.utf8))
    let path = CGMutablePath()
    var current = CGPoint.zero
    var start = CGPoint.zero
    var lastControl: CGPoint? = nil      // para S/T: reflejo del último control
    var lastCommand: UInt8 = 0
    var command: UInt8 = 0

    while true {
        scanner.skipSeparators()
        guard let c = scanner.peek() else { break }
        if scanner.isCommandLetter(c) {
            scanner.advance()
            command = c
        } else if command == 0 {
            throw IconPathError.malformed("número sin comando")
        } else if command == UInt8(ascii: "M") || command == UInt8(ascii: "m") {
            // Pares extra tras M son L implícitos.
            command = command == UInt8(ascii: "M") ? UInt8(ascii: "L") : UInt8(ascii: "l")
        } else if command == UInt8(ascii: "Z") || command == UInt8(ascii: "z") {
            throw IconPathError.malformed("número tras Z")
        }
        let rel = command >= UInt8(ascii: "a")
        let upper = rel ? command - 32 : command
        let base = rel ? current : .zero
        func pt() throws -> CGPoint {
            let x = try scanner.number(), y = try scanner.number()
            return CGPoint(x: base.x + x, y: base.y + y)
        }
        var control: CGPoint? = nil
        switch upper {
        case UInt8(ascii: "M"):
            current = try pt(); start = current
            path.move(to: current)
        case UInt8(ascii: "L"):
            current = try pt(); path.addLine(to: current)
        case UInt8(ascii: "H"):
            let x = try scanner.number()
            current = CGPoint(x: (rel ? current.x : 0) + x, y: current.y); path.addLine(to: current)
        case UInt8(ascii: "V"):
            let y = try scanner.number()
            current = CGPoint(x: current.x, y: (rel ? current.y : 0) + y); path.addLine(to: current)
        case UInt8(ascii: "C"):
            let c1 = try pt(), c2 = try pt(), p = try pt()
            path.addCurve(to: p, control1: c1, control2: c2); current = p; control = c2
        case UInt8(ascii: "S"):
            let c1 = reflect(lastControl, current, valid: "CcSs", lastCommand)
            let c2 = try pt(), p = try pt()
            path.addCurve(to: p, control1: c1, control2: c2); current = p; control = c2
        case UInt8(ascii: "Q"):
            let c1 = try pt(), p = try pt()
            path.addQuadCurve(to: p, control: c1); current = p; control = c1
        case UInt8(ascii: "T"):
            let c1 = reflect(lastControl, current, valid: "QqTt", lastCommand)
            let p = try pt()
            path.addQuadCurve(to: p, control: c1); current = p; control = c1
        case UInt8(ascii: "Z"):
            path.closeSubpath(); current = start
        case UInt8(ascii: "A"):
            throw IconPathError.unsupported("A")
        default:
            throw IconPathError.unsupported(String(UnicodeScalar(command)))
        }
        lastControl = control
        lastCommand = command
    }
    return path
}

private func reflect(_ control: CGPoint?, _ current: CGPoint, valid: String, _ last: UInt8) -> CGPoint {
    guard let control, valid.utf8.contains(last) else { return current }
    return CGPoint(x: 2 * current.x - control.x, y: 2 * current.y - control.y)
}

private struct SVGPathScanner {
    let bytes: [UInt8]
    var i = 0
    init(_ bytes: [UInt8]) { self.bytes = bytes }

    func peek() -> UInt8? { i < bytes.count ? bytes[i] : nil }
    mutating func advance() { i += 1 }
    func isCommandLetter(_ c: UInt8) -> Bool {
        // "e"/"E" no son comandos SVG; solo aparecen dentro de exponentes.
        return (c >= 65 && c <= 90 || c >= 97 && c <= 122) && c != 101 && c != 69
    }
    mutating func skipSeparators() {
        while let c = peek(), c == 32 || c == 44 || c == 9 || c == 10 || c == 13 { i += 1 }
    }
    /// Número SVG: "-3.5", ".5", "1e-2"; "2-3.5.5" son tres números pegados.
    mutating func number() throws -> CGFloat {
        skipSeparators()
        let s = i
        if let c = peek(), c == 43 || c == 45 { i += 1 }
        var seenDot = false, digits = false
        while let c = peek() {
            if c >= 48 && c <= 57 { digits = true; i += 1 }
            else if c == 46 && !seenDot { seenDot = true; i += 1 }
            else { break }
        }
        if digits, let c = peek(), c == 101 || c == 69 {
            var j = i + 1
            if j < bytes.count, bytes[j] == 43 || bytes[j] == 45 { j += 1 }
            if j < bytes.count, bytes[j] >= 48 && bytes[j] <= 57 {
                i = j
                while let d = peek(), d >= 48 && d <= 57 { i += 1 }
            }
        }
        guard digits, let v = Double(String(decoding: bytes[s..<i], as: UTF8.self)) else {
            throw IconPathError.malformed("se esperaba un número en \(s)")
        }
        return CGFloat(v)
    }
}

/// Carga un ícono SVG de la rejilla 24×24: une todos sus `<path d>`.
/// Restricción: `fill-rule="evenodd"` en cualquier <path> se aplica al combinado de TODOS;
/// paths nonzero superpuestos en el mismo ícono abrirían huecos (usar un solo path o evenodd en todos).
func loadIcon(svg: String) throws -> (path: CGPath, evenOdd: Bool) {
    guard let vb = attribute("viewBox", in: svg),
          vb.split(whereSeparator: { $0 == " " || $0 == "," }).map(String.init) == ["0", "0", "24", "24"] else {
        throw IconPathError.malformed("viewBox debe ser 0 0 24 24")
    }
    let combined = CGMutablePath()
    var evenOdd = false
    var rest = svg[...]
    var found = false
    while let r = rest.range(of: "<path") {
        let tail = rest[r.upperBound...]
        guard let end = tail.range(of: ">") else { break }
        let tag = String(tail[..<end.lowerBound])
        if let d = attribute("d", in: tag) {
            combined.addPath(try parseSVGPath(d)); found = true
        }
        if attribute("fill-rule", in: tag) == "evenodd" { evenOdd = true }
        rest = tail[end.upperBound...]
    }
    guard found else { throw IconPathError.malformed("sin <path d>") }
    return (combined, evenOdd)
}

private func attribute(_ name: String, in text: String) -> String? {
    var search = text[...]
    while let r = search.range(of: name + "=\"") {
        // Exige que el nombre empiece un atributo (evita que "d" coincida dentro de "id").
        let before = r.lowerBound == text.startIndex ? " " : text[text.index(before: r.lowerBound)]
        let after = search[r.upperBound...]
        if before == " " || before == "\n" || before == "\t" {
            guard let close = after.firstIndex(of: "\"") else { return nil }
            return String(after[..<close])
        }
        search = after
    }
    return nil
}
// END-PURE
