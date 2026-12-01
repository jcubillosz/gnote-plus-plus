import XCTest
@testable import NppMacPOC

final class WebToolsTests: XCTestCase {
    private let utc = TimeZone(identifier: "UTC")!

    func testURLCodificarSoloDejaUnreserved() {
        XCTAssertEqual(urlEncode("a b&c=d/e?"), "a%20b%26c%3Dd%2Fe%3F")
        XCTAssertEqual(urlEncode("A-z_0.9~"), "A-z_0.9~")
        XCTAssertEqual(urlEncode(""), "")
        // RFC 3986: fuera de ASCII todo va escapado.
        XCTAssertEqual(urlEncode("ñ"), "%C3%B1")
    }

    func testURLDecodificar() {
        XCTAssertEqual(urlDecode("a%20b%C3%B1"), "a bñ")
        XCTAssertNil(urlDecode("%ZZ"))
        XCTAssertEqual(urlDecode("sin+cambios"), "sin+cambios")
    }

    func testEntidadesCodificar() {
        XCTAssertEqual(htmlEntitiesEncode(#"<a href="x">'&'</a>"#), "&lt;a href=&quot;x&quot;&gt;&#39;&amp;&#39;&lt;/a&gt;")
        XCTAssertEqual(htmlEntitiesEncode("ñ😀"), "ñ😀")
        XCTAssertEqual(htmlEntitiesEncode(""), "")
    }

    func testEntidadesDecodificar() {
        XCTAssertEqual(htmlEntitiesDecode("&lt;&amp;&gt;&quot;&apos;&nbsp;&euro;&Omega;"), "<&>\"'\u{00A0}€Ω")
        XCTAssertEqual(htmlEntitiesDecode("&#241;&#xF1;&#X1F600;"), "ññ😀")
        XCTAssertEqual(htmlEntitiesDecode("&#9;&#10;"), "\t\n")
    }

    func testEntidadesQueQuedanComoEstan() {
        XCTAssertEqual(htmlEntitiesDecode("&#0;&#27;&desconocida;&amp &;"), "&#0;&#27;&desconocida;&amp &;")
        XCTAssertEqual(htmlEntitiesDecode("&#xD800;"), "&#xD800;")
        XCTAssertEqual(htmlEntitiesDecode("&muylargaentidad;"), "&muylargaentidad;")
        XCTAssertEqual(htmlEntitiesDecode("a & b"), "a & b")
    }

    func testConservarSaltoFinal() {
        XCTAssertEqual(keepingTrailingEOL(of: "x\n", in: "y"), "y\n")
        XCTAssertEqual(keepingTrailingEOL(of: "x\r\n", in: "y"), "y\r\n")
        XCTAssertEqual(keepingTrailingEOL(of: "x\r", in: "y"), "y\r")
        XCTAssertEqual(keepingTrailingEOL(of: "\r\n", in: "y"), "y\r\n")
        XCTAssertEqual(keepingTrailingEOL(of: "x", in: "y"), "y")
        XCTAssertEqual(keepingTrailingEOL(of: "x\n", in: "y\n"), "y\n")
    }

    private func b64url(_ s: String) -> String {
        Data(s.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    func testJWT() throws {
        let token = b64url(#"{"alg":"HS256"}"#) + "." + b64url(#"{"sub":"ñ?>","exp":1700000000}"#) + ".firma"
        let jwt = try XCTUnwrap(decodeJWT("  " + token + "\n"))
        XCTAssertTrue(jwt.header.contains("\"alg\""))
        XCTAssertTrue(jwt.payload.contains("ñ?>"))
        XCTAssertNil(decodeJWT("a.b"))
        XCTAssertNil(decodeJWT(b64url("no json") + "." + b64url("{}") + ".x"))
        XCTAssertNotNil(decodeJWT(b64url("{}") + "." + b64url("{}") + "."))
    }

    func testClaimsDeTiempo() {
        let claims = jwtTimeClaims(payload: #"{"nbf":0,"iat":"texto","exp":1700000000}"#, timeZone: utc)
        // "0" no tiene 10 ni 13 dígitos; "texto" no es número.
        XCTAssertEqual(claims.map(\.name), ["exp"])
        XCTAssertEqual(claims.first?.iso, "2023-11-14T22:13:20Z")
        XCTAssertTrue(jwtTimeClaims(payload: "[]", timeZone: utc).isEmpty)
        XCTAssertTrue(jwtTimeClaims(payload: "", timeZone: utc).isEmpty)
    }

    func testTimestampAISO() {
        XCTAssertEqual(timestampToISO("1700000000", timeZone: utc), "2023-11-14T22:13:20Z")
        XCTAssertEqual(timestampToISO(" 1700000000123\n", timeZone: utc), "2023-11-14T22:13:20Z")
        XCTAssertEqual(timestampToISO("1700000000", timeZone: TimeZone(secondsFromGMT: -3 * 3600)!), "2023-11-14T19:13:20-03:00")
        XCTAssertNil(timestampToISO("170000000", timeZone: utc))
        XCTAssertNil(timestampToISO("-170000000", timeZone: utc))
        XCTAssertNil(timestampToISO("١٧٠٠٠٠٠٠٠٠", timeZone: utc))
        XCTAssertNil(timestampToISO("", timeZone: utc))
    }

    func testISOATimestamp() {
        XCTAssertEqual(isoToTimestamp("2023-11-14T22:13:20Z"), 1_700_000_000)
        XCTAssertEqual(isoToTimestamp("2023-11-14T19:13:20-03:00"), 1_700_000_000)
        XCTAssertEqual(isoToTimestamp(" 2023-11-14T22:13:20.999Z "), 1_700_000_000)
        XCTAssertNil(isoToTimestamp("2023-11-14"))
        XCTAssertNil(isoToTimestamp(""))
    }
}
