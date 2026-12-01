import XCTest
@testable import NppMacPOC

final class CompareVersionsTests: XCTestCase {
    func testNumericComponents() {
        XCTAssertEqual(compareVersions("1.10.0", "1.9.0"), .orderedDescending)
        XCTAssertEqual(compareVersions("1.5.1", "1.6.0"), .orderedAscending)
    }

    func testMissingComponentsCountAsZero() {
        XCTAssertEqual(compareVersions("1.6", "1.6.0"), .orderedSame)
        XCTAssertEqual(compareVersions("2", "1.99.99"), .orderedDescending)
    }

    func testEqual() {
        XCTAssertEqual(compareVersions("1.5.0", "1.5.0"), .orderedSame)
    }
}

final class ChangelogSectionsTests: XCTestCase {
    private let changelog = """
    ## 1.6.0 — sin publicar

    - **Idioma** elegible.
    - Temas.

    ## 1.5.1 — 2026-11-29

    - **Arreglo crítico.**

    ## 1.5.0 — 2026-11-20

    - Comparar archivos.
    """

    func testSplitsByVersionHeader() {
        let sections = changelogSections(changelog)
        XCTAssertEqual(sections.map(\.version), ["1.6.0", "1.5.1", "1.5.0"])
        XCTAssertEqual(sections[1].markdown, "## 1.5.1 — 2026-11-29\n\n- **Arreglo crítico.**")
    }

    func testCRLFAndTextBeforeFirstHeader() {
        let text = "Intro\r\n\r\n## 2.0.0\r\n\r\n- Uno\r\n## 1.9.0\r\n- Dos\r\n"
        let sections = changelogSections(text)
        XCTAssertEqual(sections, [ChangelogSection(version: "2.0.0", markdown: "## 2.0.0\n\n- Uno"),
                                  ChangelogSection(version: "1.9.0", markdown: "## 1.9.0\n- Dos")])
    }

    func testNoSectionsAndNonVersionHeaders() {
        XCTAssertEqual(changelogSections(""), [])
        XCTAssertEqual(changelogSections("# Historial\n\n## Notas\n- x"), [])
    }

    func testReleaseNotesBetweenVersions() {
        let notes = releaseNotes(markdown: changelog, after: "1.5.0", upTo: "1.6.0")
        XCTAssertEqual(notes, """
        ## 1.6.0 — sin publicar

        - **Idioma** elegible.
        - Temas.

        ## 1.5.1 — 2026-11-29

        - **Arreglo crítico.**
        """)
    }

    func testReleaseNotesWithoutPreviousVersionIsOnlyCurrent() {
        XCTAssertEqual(releaseNotes(markdown: changelog, after: nil, upTo: "1.5.1"),
                       "## 1.5.1 — 2026-11-29\n\n- **Arreglo crítico.**")
    }

    func testReleaseNotesNilWhenNothingMatches() {
        XCTAssertNil(releaseNotes(markdown: changelog, after: "1.6.0", upTo: "1.6.0"))
        XCTAssertNil(releaseNotes(markdown: changelog, after: nil, upTo: "3.0.0"))
        XCTAssertNil(releaseNotes(markdown: "", after: nil, upTo: "1.0.0"))
    }
}

final class WhatsNewActionTests: XCTestCase {
    func testNewInstallOnlyRecords() {
        XCTAssertEqual(whatsNewAction(lastSeen: nil, current: "1.6.0", isExistingUser: false), .record)
    }

    func testUpgradeFromVersionWithoutRecordShowsCurrent() {
        XCTAssertEqual(whatsNewAction(lastSeen: nil, current: "1.6.0", isExistingUser: true), .show(after: nil))
    }

    func testUpgradeShowsSinceLastSeen() {
        XCTAssertEqual(whatsNewAction(lastSeen: "1.6.0", current: "1.10.0", isExistingUser: true),
                       .show(after: "1.6.0"))
    }

    func testSameOrOlderVersionDoesNothing() {
        XCTAssertEqual(whatsNewAction(lastSeen: "1.6.0", current: "1.6.0", isExistingUser: true), .nothing)
        XCTAssertEqual(whatsNewAction(lastSeen: "1.7.0", current: "1.6.0", isExistingUser: true), .nothing)
    }
}
