import XCTest
@testable import NppMacPOC

final class QuickPanelTests: XCTestCase {
    func testEnLaPrimeraFilaSeQuedaEnLaPrimera() {
        XCTAssertEqual(quickPanelSelection(previous: 0, previousID: "b", in: ["a", "b"]), 0)
    }

    func testSigueAlItemSiSigueEnLaLista() {
        XCTAssertEqual(quickPanelSelection(previous: 2, previousID: "x", in: ["a", "b", "c", "d", "x"]), 4)
    }

    func testItemDesaparecidoVuelveAlInicio() {
        XCTAssertEqual(quickPanelSelection(previous: 3, previousID: "x", in: ["a", "b"]), 0)
        XCTAssertEqual(quickPanelSelection(previous: 3, previousID: nil, in: ["a", "b"]), 0)
        XCTAssertEqual(quickPanelSelection(previous: 1, previousID: "a", in: []), 0)
    }
}
