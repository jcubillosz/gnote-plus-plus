// Hoja de muestra de los íconos propios: fila por ícono, 16/20/32 px en claro y oscuro y el
// SF Symbol actual al lado.
// Uso: swiftc ../Sources/NppMacPOC/IconPath.swift icon_sheet.swift -o icon_sheet
//      ./icon_sheet <carpeta de SVG> <salida.png> <GIcon.swift>
import AppKit

@main
enum IconSheet {
    static func main() {
        let args = CommandLine.arguments
        let dir = URL(fileURLWithPath: args.count > 1 ? args[1] : "Sources/NppMacPOC/Resources/icons")
        let out = URL(fileURLWithPath: args.count > 2 ? args[2] : "iconos-muestra.png")

        // SF Symbol de cada ícono, leído del texto de GIcon.swift (no compila fuera de la app).
        var symbols: [String: String] = [:]
        if args.count > 3, let src = try? String(contentsOfFile: args[3], encoding: .utf8) {
            var raw: [String: String] = [:]
            let caseRe = try! NSRegularExpression(pattern: #"(\w+) = "([\w-]+)""#)
            let symRe = try! NSRegularExpression(pattern: #"case ([.\w, ]+): return "([\w.]+)""#)
            let ns = src as NSString
            for m in caseRe.matches(in: src, range: NSRange(location: 0, length: ns.length)) {
                raw[ns.substring(with: m.range(at: 1))] = ns.substring(with: m.range(at: 2))
            }
            for m in symRe.matches(in: src, range: NSRange(location: 0, length: ns.length)) {
                for c in ns.substring(with: m.range(at: 1)).split(separator: ",") {
                    let key = c.trimmingCharacters(in: CharacterSet(charactersIn: " ."))
                    if let r = raw[key] { symbols[r] = ns.substring(with: m.range(at: 2)) }
                }
            }
        }

        let files = ((try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "svg" }.sorted { $0.lastPathComponent < $1.lastPathComponent }
        let sizes: [CGFloat] = [16, 20, 32]
        let rowH: CGFloat = 44, nameW: CGFloat = 170, cellW: CGFloat = 46, scale: CGFloat = 2
        let panelW = cellW * CGFloat(sizes.count + 1)
        let width = nameW + panelW * 2
        let height = rowH * CGFloat(files.count) + 30

        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(width * scale), pixelsHigh: Int(height * scale),
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = NSSize(width: width, height: height)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let ctx = NSGraphicsContext.current!.cgContext
        // Origen arriba-izquierda, como el SVG.
        ctx.translateBy(x: 0, y: height); ctx.scaleBy(x: 1, y: -1)

        let light = NSColor(white: 0.97, alpha: 1), dark = NSColor(white: 0.13, alpha: 1)
        let inkLight = NSColor(white: 0.12, alpha: 1), inkDark = NSColor(white: 0.92, alpha: 1)
        ctx.setFillColor(NSColor.white.cgColor); ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.setFillColor(light.cgColor); ctx.fill(CGRect(x: nameW, y: 0, width: panelW, height: height))
        ctx.setFillColor(dark.cgColor); ctx.fill(CGRect(x: nameW + panelW, y: 0, width: panelW, height: height))

        func text(_ s: String, _ x: CGFloat, _ y: CGFloat, _ color: NSColor) {
            NSGraphicsContext.saveGraphicsState()
            ctx.saveGState(); ctx.translateBy(x: x, y: y + 12); ctx.scaleBy(x: 1, y: -1)
            (s as NSString).draw(at: .zero, withAttributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: color])
            ctx.restoreGState()
            NSGraphicsContext.restoreGraphicsState()
        }
        func header(_ x: CGFloat, _ c: NSColor) {
            for (i, s) in sizes.enumerated() { text("\(Int(s))", x + CGFloat(i) * cellW + 14, 8, c) }
            text("SF", x + CGFloat(sizes.count) * cellW + 14, 8, c)
        }
        text("ícono", 8, 8, .black); header(nameW, .darkGray); header(nameW + panelW, .lightGray)

        func symbol(_ name: String, _ size: CGFloat, _ color: NSColor, at r: CGRect) {
            guard let img = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(pointSize: size * 0.8, weight: .regular)) else { return }
            let tinted = NSImage(size: img.size, flipped: false) { rect in
                img.draw(in: rect); color.set(); rect.fill(using: .sourceAtop); return true
            }
            ctx.saveGState(); ctx.translateBy(x: 0, y: r.midY * 2); ctx.scaleBy(x: 1, y: -1)
            let s = img.size
            tinted.draw(in: CGRect(x: r.midX - s.width / 2, y: r.midY - s.height / 2, width: s.width, height: s.height))
            ctx.restoreGState()
        }

        for (row, file) in files.enumerated() {
            let name = file.deletingPathExtension().lastPathComponent
            let y = 30 + CGFloat(row) * rowH
            text(name, 8, y + 14, .black)
            let icon: (path: CGPath, evenOdd: Bool)
            do { icon = try loadIcon(svg: try String(contentsOf: file, encoding: .utf8)) }
            catch { text("ERROR \(error)", nameW + 4, y + 14, .red); continue }
            for (panel, ink) in [(nameW, inkLight), (nameW + panelW, inkDark)] {
                for (i, s) in sizes.enumerated() {
                    let cx = panel + CGFloat(i) * cellW + cellW / 2, cy = y + rowH / 2
                    ctx.saveGState()
                    ctx.translateBy(x: (cx - s / 2).rounded(), y: (cy - s / 2).rounded())
                    ctx.scaleBy(x: s / 24, y: s / 24)
                    ctx.addPath(icon.path); ctx.setFillColor(ink.cgColor)
                    ctx.fillPath(using: icon.evenOdd ? .evenOdd : .winding)
                    ctx.restoreGState()
                }
                if let sf = symbols[name] {
                    let cx = panel + CGFloat(sizes.count) * cellW + cellW / 2
                    symbol(sf, 20, ink, at: CGRect(x: cx - 12, y: y + rowH / 2 - 12, width: 24, height: 24))
                }
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        try! rep.representation(using: .png, properties: [:])!.write(to: out)
        print("\(files.count) íconos → \(out.path)")
    }
}
