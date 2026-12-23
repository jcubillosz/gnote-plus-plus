import XCTest
@testable import NppMacPOC

/// Cada tipo de diagrama con el Mermaid incluido, incluidos los que no tienen plantilla. Para revisar a
/// ojo un cambio de versión: MERMAID_DUMP=<carpeta> guarda los PNG.
@MainActor
final class MermaidDiagramTests: XCTestCase {
    private static let extra: [(id: String, source: String)] = [
        ("x-quadrant", "quadrantChart\n  title Alcance\n  x-axis Bajo --> Alto\n  y-axis Poco --> Mucho\n  Uno: [0.3, 0.6]\n  Dos: [0.7, 0.2]"),
        ("x-xychart", "xychart-beta\n  title \"Ventas\"\n  x-axis [ene, feb, mar]\n  y-axis \"Total\" 0 --> 10\n  bar [3, 6, 9]\n  line [2, 5, 8]"),
        ("x-sankey", "sankey-beta\n\nA,B,10\nA,C,5\nB,D,7"),
        ("x-block", "block-beta\n  columns 2\n  a[\"Uno\"] b[\"Dos\"]\n  c[\"Tres\"]:2"),
        ("x-architecture", "architecture-beta\n  group api(cloud)[API]\n  service db(database)[Datos] in api\n  service srv(server)[Servidor] in api\n  db:L -- R:srv"),
        ("x-flow-markdown", "flowchart LR\n  A[\"`**Negrita** y texto largo que ocupa varias líneas`\"] -->|etiqueta| B[\"Uno<br/>Dos\"]\n  subgraph Grupo\n    B --> C{{\"¿Sí?&nbsp;No\"}}\n  end"),
        ("x-class-note", "classDiagram\n  class Animal {\n    +String nombre\n    +comer() void\n  }\n  Animal <|-- Perro : hereda\n  note for Perro \"Ladra\""),
        ("x-state-note", "stateDiagram-v2\n  [*] --> Activo\n  state Activo {\n    [*] --> Esperando\n    Esperando --> Listo : evento\n  }\n  note right of Activo : Una nota"),
    ]

    private func diagrams() -> [(id: String, source: String)] {
        MermaidTemplates.all.map { ($0.id, $0.body) } + Self.extra
    }

    private func checkAll(dark: Bool) {
        let renderer = MermaidRenderer()
        renderer.timeout = 30
        for diagram in diagrams() {
            let done = expectation(description: diagram.id)
            var entry: MermaidRenderer.Entry?
            renderer.render(diagram.source, dark: dark) { entry = $0; done.fulfill() }
            wait(for: [done], timeout: 40)
            guard case .svg(let svg)? = entry else {
                XCTFail("\(diagram.id): \(String(describing: entry))")
                continue
            }
            // Un <img> exige XML bien formado: un solo <br> sin cerrar muestra una imagen rota.
            XCTAssertNoThrow(try XMLDocument(xmlString: svg), diagram.id)
            // WebKit no pinta foreignObject dentro de <switch>: el texto desaparecería.
            XCTAssertNil(svg.range(of: #"<switch>\s*<foreignObject"#, options: .regularExpression), diagram.id)
            // El texto que queda en el <switch> comparte clase (y fill) con su caja: sin color propio no se ve.
            XCTAssertNil(svg.range(of: #"<switch><text(?![^>]*style="fill: )"#, options: .regularExpression), diagram.id)
            // Sin medidas propias el <img> se estira a todo el ancho.
            XCTAssertFalse(svg.contains("width=\"100%\""), "\(diagram.id): sin ancho natural")
            dump(svg, name: "\(diagram.id)-\(dark ? "dark" : "light")")
        }
    }

    func testTodosLosTiposEnClaro() { checkAll(dark: false) }
    func testTodosLosTiposEnOscuro() { checkAll(dark: true) }

    private func dump(_ svg: String, name: String) {
        guard let folder = ProcessInfo.processInfo.environment["MERMAID_DUMP"] else { return }
        let base = URL(fileURLWithPath: folder).appendingPathComponent(name)
        try? svg.write(to: base.appendingPathExtension("svg"), atomically: true, encoding: .utf8)
        let done = expectation(description: name)
        PNGSnapshotter.render(svg: svg) { data in
            try? data?.write(to: base.appendingPathExtension("png"))
            done.fulfill()
        }
        wait(for: [done], timeout: 40)
    }
}
