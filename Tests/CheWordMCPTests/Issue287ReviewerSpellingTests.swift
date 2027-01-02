import XCTest
import CheMCPKit
import OOXMLSwift
@testable import CheWordMCP

/// PsychQuant/che-word-mcp#287: one person under two spellings becomes two
/// reviewers in Word, so `enable_track_changes` names the spelling that is
/// already in the document.
final class Issue287ReviewerSpellingTests: XCTestCase {

    func testOnlyCaseAndOuterSpacesCount() {
        let known = ["Ann Lee", "ANN LEE", "Ann  Lee", "Bob"]
        XCTAssertEqual(WordMCPServer.sameNameSpelledDifferently("ann lee ", among: known), ["ANN LEE", "Ann Lee"])
        XCTAssertEqual(WordMCPServer.sameNameSpelledDifferently("Ann Lee", among: known), [])
        XCTAssertEqual(WordMCPServer.sameNameSpelledDifferently("Carl", among: known), [])
        XCTAssertEqual(WordMCPServer.sameNameSpelledDifferently(" ", among: ["", "  "]), [])
    }

    private func reply(author: String, body: String, people: String? = nil) async throws -> String {
        var parts: [String: String] = [:]
        if let people {
            parts["word/people.xml"] = #"<w15:people xmlns:w15="http://schemas.microsoft.com/office/word/2012/wordml">"# + people + "</w15:people>"
        }
        let url = try RawDocxFixture.write(body: body, parts: parts)
        defer { try? FileManager.default.removeItem(at: url) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(url.path), "doc_id": .string("d")])
        let result = await server.invokeToolForTesting(
            name: "enable_track_changes", arguments: ["doc_id": .string("d"), "author": .string(author)])
        XCTAssertNotEqual(result.isError, true)
        return RawDocxFixture.text(result)
    }

    func testAPersonOfTheDocumentIsNamed() async throws {
        let text = try await reply(
            author: "ann lee", body: "<w:p/>", people: #"<w15:person w15:author="Ann Lee"/>"#)
        XCTAssertTrue(text.contains("Track changes enabled for 'ann lee'"), "no silent rename: \(text)")
        XCTAssertTrue(text.contains("Advisory: ") && text.contains("'Ann Lee'"), text)
    }

    func testTheAuthorOfARevisionIsNamed() async throws {
        let body = #"<w:p><w:ins w:id="1" w:author="Ann Lee" w:date="2026-01-01T00:00:00Z"><w:r><w:t>x</w:t></w:r></w:ins></w:p>"#
        let other = try await reply(author: "ANN LEE", body: body)
        XCTAssertTrue(other.contains("Advisory: ") && other.contains("'Ann Lee'"), other)
        let same = try await reply(author: "Ann Lee", body: body)
        XCTAssertFalse(same.contains("Advisory"), same)
    }
}
