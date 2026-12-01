import XCTest
@testable import NppMacPOC

final class GitSafetyTests: XCTestCase {
    func testSinClavesSoloAnulaFsmonitor() {
        XCTAssertEqual(gitSafetyArguments(configKeys: []), ["-c", "core.fsmonitor=false"])
    }

    func testFiltroAnuladoUnaSolaVezPorSubseccion() {
        let args = gitSafetyArguments(configKeys: ["filter.lfs.clean", "filter.lfs.smudge", "filter.lfs.process", "filter.lfs.required"])
        XCTAssertEqual(args, ["-c", "core.fsmonitor=false",
                              "-c", "filter.lfs.clean=", "-c", "filter.lfs.smudge=",
                              "-c", "filter.lfs.process=", "-c", "filter.lfs.required=false"])
    }

    func testDiffTextconvYCommand() {
        let args = gitSafetyArguments(configKeys: ["diff.pdf.textconv", "diff.bin.command", "diff.pdf.command"])
        XCTAssertEqual(args, ["-c", "core.fsmonitor=false",
                              "-c", "diff.pdf.textconv=", "-c", "diff.pdf.command=",
                              "-c", "diff.bin.textconv=", "-c", "diff.bin.command="])
    }

    func testSubseccionConPuntosYMayusculas() {
        // Sección y nombre de la clave no distinguen mayúsculas; la subsección sí y conserva puntos.
        let args = gitSafetyArguments(configKeys: ["Filter.My.Tool.Clean"])
        XCTAssertTrue(args.contains("filter.My.Tool.clean="))
        XCTAssertTrue(args.contains("filter.My.Tool.required=false"))
    }

    func testClavesAjenasOSinSubseccionSeIgnoran() {
        let args = gitSafetyArguments(configKeys: ["core.editor", "diff.textconv", "filter.x.foo", "user.name", "nodots"])
        XCTAssertEqual(args, ["-c", "core.fsmonitor=false"])
    }

    func testParseClavesSeparadasPorNUL() {
        XCTAssertEqual(parseGitConfigKeys(Data("core.bare\0filter.lfs.clean\0".utf8)), ["core.bare", "filter.lfs.clean"])
    }

    func testParseVacioYNULConsecutivos() {
        XCTAssertEqual(parseGitConfigKeys(Data()), [])
        XCTAssertEqual(parseGitConfigKeys(Data("\0\0a.b\0\0".utf8)), ["a.b"])
    }

    func testParseUnicodeYSinNULFinal() {
        XCTAssertEqual(parseGitConfigKeys(Data("filter.año.clean\0diff.x.textconv".utf8)), ["filter.año.clean", "diff.x.textconv"])
    }

    func testParseYArgumentosCombinados() {
        let keys = parseGitConfigKeys(Data("filter.año.smudge\0".utf8))
        XCTAssertTrue(gitSafetyArguments(configKeys: keys).contains("filter.año.smudge="))
    }
}
