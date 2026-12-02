import XCTest
@testable import NppMacPOC

final class GitHunkRevertTests: XCTestCase {
    func testMascaraConMarkerGitEsClicable() {
        XCTAssertTrue(lineHasGitMarker(markerMask: 1 << MARKER_GIT_ADDED))
        XCTAssertTrue(lineHasGitMarker(markerMask: 1 << MARKER_GIT_MODIFIED))
        XCTAssertTrue(lineHasGitMarker(markerMask: (1 << MARKER_GIT_DELETED) | 1))
    }

    func testMascaraSinMarkerGitNoEsClicable() {
        XCTAssertFalse(lineHasGitMarker(markerMask: 0))
        XCTAssertFalse(lineHasGitMarker(markerMask: 1 << 20))
    }
}
