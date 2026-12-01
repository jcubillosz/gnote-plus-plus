import XCTest
@testable import NppMacPOC

final class StickyHeaderTests: XCTestCase {
    private let cls = OutlineItem(level: 1, title: "Clase", line: 0)
    private let fn = OutlineItem(level: 2, title: "func", line: 5)
    private let inner = OutlineItem(level: 3, title: "interna", line: 10)
    private let sibling = OutlineItem(level: 2, title: "otra", line: 30)
    private var items: [OutlineItem] { [cls, fn, inner, sibling] }

    func testCadenaDeSimbolosQueContienenLaPrimeraLinea() {
        XCTAssertEqual(stickyHeaders(items: items, topLine: 12, visibleLines: 30), [cls, fn, inner])
        XCTAssertEqual(stickyHeaders(items: items, topLine: 35, visibleLines: 30), [cls, sibling])
    }

    func testDeclaracionVisibleNoSeFija() {
        XCTAssertEqual(stickyHeaders(items: items, topLine: 10, visibleLines: 30), [cls, fn])
        XCTAssertEqual(stickyHeaders(items: items, topLine: 0, visibleLines: 30), [])
    }

    func testTopeDeLineasYTercioDeLaVista() {
        XCTAssertEqual(stickyHeaders(items: items, topLine: 12, visibleLines: 30, maxLines: 1), [inner])
        XCTAssertEqual(stickyHeaders(items: items, topLine: 12, visibleLines: 6), [fn, inner])
        XCTAssertEqual(stickyHeaders(items: items, topLine: 12, visibleLines: 2), [])
    }

    func testSinSimbolos() {
        XCTAssertEqual(stickyHeaders(items: [], topLine: 50, visibleLines: 30), [])
    }

    func testRutaDeSimbolos() {
        XCTAssertEqual(enclosingSymbols(items: items, caretLine: 10), [cls, fn, inner])
        XCTAssertEqual(enclosingSymbols(items: items, caretLine: 4), [cls])
        XCTAssertEqual(symbolSiblings(of: fn, in: items), [fn, sibling])
    }
}
