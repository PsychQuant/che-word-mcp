import XCTest
@testable import CheWordMCP

final class AuthorAliasMapTests: XCTestCase {

    func testCanonicalizeMapped() {
        let map = AuthorAliasMap(["reviewer-pc": "Reviewer", "Reviewer": "Reviewer"])
        XCTAssertEqual(map.canonicalize("reviewer-pc"), "Reviewer")
        XCTAssertEqual(map.canonicalize("Reviewer"), "Reviewer")
    }

    func testCanonicalizeUnmapped() {
        let map = AuthorAliasMap(["reviewer-pc": "Reviewer"])
        XCTAssertEqual(map.canonicalize("Other Author"), "Other Author",
                       "Unmapped raw author must pass through unchanged")
    }

    func testEmptyMap() {
        let map = AuthorAliasMap([:])
        XCTAssertEqual(map.canonicalize("Anyone"), "Anyone",
                       "Empty map must pass through every input unchanged")
    }
}
