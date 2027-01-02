import XCTest
import CheMCPKit
@testable import CheWordMCP

/// PsychQuant/che-word-mcp#282 — the read and search tools show the text with
/// the tracked changes accepted. They say so now, and a search says when a
/// match depends on a pending change.
final class Issue282PendingRevisionHintsTests: XCTestCase {

    private static let by = #"w:author="Reviewer A" w:date="2026-10-01T00:00:00Z""#

    private static let body = """
        <w:p><w:r><w:t xml:space="preserve">Base text. </w:t></w:r><w:ins w:id="1" \(by)><w:r><w:t xml:space="preserve">Inserted by A. </w:t></w:r></w:ins>\
        <w:del w:id="2" \(by)><w:r><w:delText xml:space="preserve">Deleted &amp; gone. </w:delText></w:r></w:del><w:r><w:t>End.</w:t></w:r></w:p>\
        <w:p><w:ins w:id="3" \(by)><w:r><w:t xml:space="preserve">Alpha </w:t></w:r><w:del w:id="4" w:author="Reviewer B" w:date="2026-10-02T00:00:00Z">\
        <w:r><w:delText xml:space="preserve">beta </w:delText></w:r></w:del><w:r><w:t>gamma.</w:t></w:r></w:ins></w:p>\
        <w:p><w:pPr><w:rPr><w:del w:id="5" \(by)/></w:rPr></w:pPr><w:del w:id="6" \(by)><w:r><w:delText>Whole paragraph deleted.</w:delText></w:r></w:del></w:p>\
        <w:p><w:r><w:t xml:space="preserve">Four conditions were </w:t></w:r><w:del w:id="7" \(by)><w:r><w:delText xml:space="preserve">not </w:delText></w:r></w:del><w:r><w:t>ambiguous.</w:t></w:r></w:p>
        """

    /// The reply's text and its advisories.
    private func call(_ server: WordMCPServer, _ tool: String, _ args: [String: Value]) async -> (reply: String, hints: [String]) {
        let r = await server.invokeToolForTesting(name: tool, arguments: args)
        XCTAssertNotEqual(r.isError, true, "\(tool): \(RawDocxFixture.text(r))")
        let blocks = r.content.compactMap { block -> String? in
            if case .text(let t, _, _) = block { return t } else { return nil }
        }
        return (blocks.first ?? "", Array(blocks.dropFirst()))
    }

    func testReadToolsSayThatChangesArePending() async throws {
        let path = Value.string(try RawDocxFixture.write(body: Self.body).path)
        let server = await WordMCPServer()
        _ = await call(server, "open_document", ["doc_id": "d", "path": path, "track_changes": false])
        let markdown = Value.string(RawDocxFixture.temporaryURL().path + ".md")
        let calls: [(String, [String: Value])] = [
            ("get_text", ["source_path": path]), ("get_document_text", ["source_path": path]),
            ("get_paragraphs", ["source_path": path]), ("get_paragraphs", ["doc_id": "d"]),
            ("get_text_with_formatting", ["doc_id": "d"]), ("export_markdown", ["source_path": path, "path": markdown]),
        ]
        for (tool, args) in calls {
            let r = await call(server, tool, args)
            XCTAssertEqual(r.hints.count, 1, tool)
            let hint = r.hints.first ?? ""
            XCTAssertTrue(hint.contains("6 pending tracked change(s)"), "\(tool): \(hint)")
            XCTAssertTrue(hint.contains("NOT shown"), "the nested one cannot be read: \(hint)")
        }
        let paragraphs = await call(server, "get_paragraphs", ["doc_id": "d"])
        XCTAssertTrue(paragraphs.reply.contains("[0] (Normal) [2 pending revisions] Base text."), paragraphs.reply)
        XCTAssertTrue(paragraphs.reply.contains("[2] (Normal) [2 pending revisions]"), "text and mark: \(paragraphs.reply)")
        XCTAssertTrue(paragraphs.reply.contains("[3] (Normal) [1 pending revision] Four"), paragraphs.reply)
    }

    func testSearchSaysWhatDependsOnAPendingChange() async throws {
        let path = Value.string(try RawDocxFixture.write(body: Self.body).path)
        let server = await WordMCPServer()
        // Query, matches in the shown text, what the hint must contain (nil: no hint).
        let cases: [(String, Bool, [String]?)] = [
            ("deleted & GONE", false, ["also occurs in the original text", "Paragraph 0", "([2])"]),
            ("were not ambiguous", false, ["also occurs in the original text", "Paragraph 3", "([7])"]),
            ("were ambiguous", true, ["only if a pending change is accepted", "Paragraph 3", "([7])"]),
            ("Inserted by", true, ["only if a pending change is accepted", "Paragraph 0", "([1])"]),
            ("Base text", true, nil),
            ("absent", false, nil),
        ]
        for (query, found, expected) in cases {
            let r = await call(server, "search_text", ["source_path": path, "query": .string(query)])
            XCTAssertEqual(r.reply.hasPrefix("Found"), found, "\(query): \(r.reply)")
            XCTAssertEqual(r.hints.count, expected == nil ? 0 : 1, "\(query): \(r.hints)")
            for part in expected ?? [] { XCTAssertTrue(r.hints.first?.contains(part) == true, "\(query): \(r.hints)") }
        }
    }

    /// A deletion made in the session keeps its text in the run until the
    /// document is saved and opened again. The tools show the same text before
    /// and after that, so what their hints say is true both times.
    func testADeletionMadeInTheSessionReadsLikeOneFromAFile() async throws {
        let path = Value.string(try RawDocxFixture.write(body: "<w:p><w:r><w:t>Four conditions were not ambiguous.</w:t></w:r></w:p>").path)
        let server = await WordMCPServer()
        _ = await call(server, "open_document", ["doc_id": "d", "path": path, "track_changes": true])
        _ = await call(server, "delete_text_as_revision", ["doc_id": "d", "paragraph_index": 0, "start": 21, "end": 25])
        let saved = Value.string(RawDocxFixture.temporaryURL().path)
        _ = await call(server, "save_document", ["doc_id": "d", "path": saved])
        _ = await call(server, "open_document", ["doc_id": "again", "path": saved, "track_changes": false])
        for id in ["d", "again"] {
            let paragraphs = await call(server, "get_paragraphs", ["doc_id": .string(id)])
            XCTAssertEqual(paragraphs.reply, "Paragraphs:\n[0] (Normal) [1 pending revision] Four conditions were ambiguous.\n", id)
            let formatted = await call(server, "get_text_with_formatting", ["doc_id": .string(id)])
            XCTAssertEqual(formatted.reply, "[0] Four conditions were ambiguous.", id)
            let original = await call(server, "search_text", ["doc_id": .string(id), "query": "were not"])
            XCTAssertTrue(original.reply.hasPrefix("No matches"), "\(id): \(original.reply)")
            XCTAssertTrue(original.hints.first?.contains("also occurs in the original text") == true, "\(id): \(original.hints)")
            let accepted = await call(server, "search_text", ["doc_id": .string(id), "query": "were ambiguous"])
            XCTAssertTrue(accepted.reply.hasPrefix("Found 1 match"), "\(id): \(accepted.reply)")
            XCTAssertTrue(accepted.hints.first?.contains("only if a pending change is accepted") == true, "\(id): \(accepted.hints)")
        }
    }

    /// A pending move shows in the new place only. `export_markdown` reads the
    /// runs itself, shows both places and says so.
    func testAMoveIsShownInItsNewPlaceOnly() async throws {
        let path = Value.string(try RawDocxFixture.write(body: """
            <w:p><w:r><w:t xml:space="preserve">foo </w:t></w:r><w:moveFrom w:id="3" \(Self.by)><w:r><w:t>moved</w:t></w:r></w:moveFrom>\
            <w:r><w:t>bar</w:t></w:r><w:moveTo w:id="4" \(Self.by)><w:r><w:t>moved</w:t></w:r></w:moveTo></w:p>
            """).path)
        let server = await WordMCPServer()
        _ = await call(server, "open_document", ["doc_id": "d", "path": path, "track_changes": false])
        for (tool, shown) in [("get_paragraphs", "foo barmoved"), ("get_text_with_formatting", "[0] foo barmoved")] {
            let r = await call(server, tool, ["doc_id": "d"])
            XCTAssertTrue(r.reply.contains(shown), "\(tool): \(r.reply)")
            XCTAssertEqual(r.hints.first?.contains("both places"), false, "\(tool): \(r.hints)")
        }
        let output = RawDocxFixture.temporaryURL().path + ".md"
        let markdown = await call(server, "export_markdown", ["source_path": path, "path": .string(output)])
        XCTAssertTrue(try String(contentsOfFile: output, encoding: .utf8).contains("foo movedbarmoved"))
        XCTAssertEqual(markdown.hints.first?.contains("both places"), true, "\(markdown.hints)")

        let old = await call(server, "search_text", ["doc_id": "d", "query": "foo moved"])
        XCTAssertTrue(old.reply.hasPrefix("No matches"), old.reply)
        XCTAssertTrue(old.hints.first?.contains("original text") == true && old.hints.first?.contains("([3])") == true, "\(old.hints)")
        let new = await call(server, "search_text", ["doc_id": "d", "query": "foo bar"])
        XCTAssertTrue(new.reply.hasPrefix("Found 1 match"), new.reply)
        XCTAssertTrue(new.hints.first?.contains("only if a pending change is accepted") == true, "\(new.hints)")
    }

    func testParagraphRunsNameTheirChange() async throws {
        let path = Value.string(try RawDocxFixture.write(body: Self.body).path)
        let server = await WordMCPServer()
        _ = await call(server, "open_document", ["doc_id": "d", "path": path, "track_changes": false])
        let first = await call(server, "get_paragraph_runs", ["doc_id": "d", "paragraph_index": 0])
        XCTAssertTrue(first.reply.contains("Revision: [1] INS by Reviewer A, 2026-10-01T00:00:00Z"), first.reply)
        XCTAssertTrue(first.reply.contains("Revision: [2] DEL by Reviewer A"), first.reply)
        XCTAssertTrue(first.reply.contains("Deleted text: \"Deleted & gone. \""), first.reply)
        let nested = await call(server, "get_paragraph_runs", ["doc_id": "d", "paragraph_index": 1])
        XCTAssertTrue(nested.reply.contains("Not shown: [3] INS by Reviewer A"), nested.reply)
    }

    func testADocumentWithoutChangesReadsAsBefore() async throws {
        let path = Value.string(try RawDocxFixture.write(body: "<w:p><w:r><w:t>Plain text.</w:t></w:r></w:p>").path)
        let server = await WordMCPServer()
        let paragraphs = await call(server, "get_paragraphs", ["source_path": path])
        XCTAssertEqual(paragraphs.reply, "Paragraphs:\n[0] (Normal) Plain text.\n")
        XCTAssertEqual(paragraphs.hints, [])
        let searched = await call(server, "search_text", ["source_path": path, "query": "Plain"])
        XCTAssertEqual(searched.hints, [])
    }
}
