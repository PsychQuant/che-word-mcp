import XCTest
import CheMCPKit
import OOXMLSwift
@testable import CheWordMCP

/// PsychQuant/che-word-mcp#324 — `format_text` with `find` formats part of a
/// paragraph; the rest keeps its formatting. Checked on the saved file, opened
/// from disk as well as built in the session.
final class Issue324FormatPartOfParagraphTests: XCTestCase {

    private func text(_ r: CallTool.Result) -> String {
        guard let first = r.content.first, case .text(let t, _, _) = first else { return "" }
        return t
    }

    private func call(_ server: WordMCPServer, _ tool: String, _ args: [String: Value]) async -> CallTool.Result {
        await server.invokeToolForTesting(name: tool, arguments: ["doc_id": "i324"].merging(args) { $1 })
    }

    private func open(_ paragraph: String) async throws -> WordMCPServer {
        let path = try RawDocxFixture.write(body: paragraph)
        let server = await WordMCPServer()
        let r = await call(server, "open_document", ["path": .string(path.path), "track_changes": .bool(false)])
        XCTAssertNotEqual(r.isError, true, text(r))
        return server
    }

    /// The saved paragraph as (text, italic) runs, and its XML.
    private func saved(_ server: WordMCPServer) async throws -> (runs: [String], xml: String) {
        let path = RawDocxFixture.temporaryURL()
        let r = await call(server, "save_document", ["path": .string(path.path)])
        XCTAssertNotEqual(r.isError, true, text(r))
        let xml = try RawDocxFixture.part("word/document.xml", of: path)
        let paragraphs = try DocxReader.read(from: path).getParagraphs()
        let runs = try XCTUnwrap(paragraphs.first).runs.filter { !$0.text.isEmpty }
            .map { $0.properties.italic ? "*\($0.text)*" : $0.text }
        return (runs, xml)
    }

    func testPartOfARunInAnOpenedDocument() async throws {
        let server = try await open(#"<w:p><w:r><w:rPr><w:b/></w:rPr><w:t>Author. Title. Journal Name, 12(3).</w:t></w:r></w:p>"#)
        let r = await call(server, "format_text", ["paragraph_index": .int(0), "find": .string("Journal Name, 12"), "italic": .bool(true)])
        XCTAssertNotEqual(r.isError, true, text(r))
        let result = try await saved(server)
        XCTAssertEqual(result.runs, ["Author. Title. ", "*Journal Name, 12*", "(3)."])
        XCTAssertEqual(result.xml.components(separatedBy: "<w:b/>").count, 4, "every piece keeps bold: \(result.xml)")
    }

    /// Word writes `<w:lastRenderedPageBreak/>` into the first run of nearly
    /// every page; it must not stop that run from being split.
    func testARunWithWordsPageBreakNoteIsSplit() async throws {
        let server = try await open("<w:p><w:r><w:lastRenderedPageBreak/><w:t>one two three</w:t></w:r></w:p>")
        let r = await call(server, "format_text", ["paragraph_index": .int(0), "find": .string("two"), "italic": .bool(true)])
        XCTAssertNotEqual(r.isError, true, text(r))
        let result = try await saved(server)
        XCTAssertEqual(result.runs, ["one ", "*two*", " three"])
        XCTAssertEqual(result.xml.components(separatedBy: "<w:lastRenderedPageBreak").count, 2, "once: \(result.xml)")
    }

    func testAcrossRunsAndInANewDocument() async throws {
        let opened = try await open(#"<w:p><w:r><w:t xml:space="preserve">one tw</w:t></w:r><w:r><w:t>o three</w:t></w:r></w:p>"#)
        let server = await WordMCPServer()
        _ = await call(server, "create_document", [:])
        _ = await call(server, "insert_paragraph", ["text": .string("one two three")])
        for (session, expected) in [(opened, ["one ", "*tw*", "*o*", " three"]), (server, ["one ", "*two*", " three"])] {
            let r = await call(session, "format_text", ["paragraph_index": .int(0), "find": .string("two"), "italic": .bool(true)])
            XCTAssertNotEqual(r.isError, true, text(r))
            let result = try await saved(session)
            XCTAssertEqual(result.runs, expected)
        }
    }

    func testTextInstanceChoosesTheOccurrence() async throws {
        let server = try await open("<w:p><w:r><w:t>p and p and p</w:t></w:r></w:p>")
        let r = await call(server, "format_text", ["paragraph_index": .int(0), "find": .string("p"), "text_instance": .int(2), "italic": .bool(true)])
        XCTAssertTrue(text(r).contains("match 2 of 3"), text(r))
        let result = try await saved(server)
        XCTAssertEqual(result.runs, ["p and ", "*p*", " and p"])
    }

    func testAsARevisionOnlyTheMatchIsMarked() async throws {
        let server = try await open("<w:p><w:r><w:t>one two three</w:t></w:r></w:p>")
        _ = await call(server, "enable_track_changes", ["author": .string("Editor B")])
        let r = await call(server, "format_text", [
            "paragraph_index": .int(0), "find": .string("two"), "italic": .bool(true), "as_revision": .bool(true),
        ])
        XCTAssertNotEqual(r.isError, true, text(r))
        let result = try await saved(server)
        XCTAssertEqual(result.runs, ["one ", "*two*", " three"])
        XCTAssertEqual(result.xml.components(separatedBy: "<w:rPrChange ").count, 2, result.xml)
        let revisions = text(await call(server, "get_revisions", [:]))
        XCTAssertTrue(revisions.contains("Editor B"), revisions)
    }

    /// Text that is pending deletion is not what a reader sees.
    func testDeletedTextIsSkippedAndStaysAsItIs() async throws {
        let server = try await open("""
            <w:p><w:r><w:t>fo</w:t></w:r><w:del w:id="5" w:author="A" w:date="2026-10-01T00:00:00Z"><w:r><w:delText>gone</w:delText></w:r></w:del><w:r><w:t>o bar</w:t></w:r></w:p>
            """)
        let missed = await call(server, "format_text", ["paragraph_index": .int(0), "find": .string("gone"), "italic": .bool(true)])
        XCTAssertEqual(missed.isError, true, text(missed))
        let r = await call(server, "format_text", ["paragraph_index": .int(0), "find": .string("foo"), "italic": .bool(true)])
        XCTAssertNotEqual(r.isError, true, text(r))
        let result = try await saved(server)
        XCTAssertEqual(result.runs, ["*fo*", "*o*", " bar"])
        XCTAssertTrue(result.xml.contains("<w:delText"), result.xml)
        XCTAssertEqual(result.xml.components(separatedBy: "<w:i/>").count, 3, "the deleted run is not touched: \(result.xml)")
    }

    func testRefusalsNameTheReasonAndChangeNothing() async throws {
        let body = #"<w:p><w:r><w:t>a</w:t><w:tab/><w:t>bc</w:t></w:r><w:r><w:t>left</w:t></w:r><w:hyperlink w:anchor="x"><w:r><w:t>link</w:t></w:r></w:hyperlink><w:r><w:t>right</w:t></w:r></w:p>"#
        let server = try await open(body)
        let cases: [([String: Value], String)] = [
            (["find": .string("absent")], "was not found"),
            (["find": .string("link")], "was not found"),
            (["find": .string("leftright")], "was not found"),
            (["find": .string("c")], "cannot be split"),
            (["find": .string("")], "find must not be empty"),
            (["find": .string("left"), "text_instance": .int(2)], "text_instance 2 is out of range"),
            (["find": .string("left"), "text_instance": .int(0)], "text_instance must be 1 or more"),
            (["find": .string("left"), "run_index": .int(1)], "run_index"),
            (["text_instance": .int(1)], "text_instance"),
            (["find": .string("left"), "as_revision": .bool(true)], ""),   // track changes is off
        ]
        for (args, message) in cases {
            let r = await call(server, "format_text", ["paragraph_index": .int(0), "italic": .bool(true)].merging(args) { $1 })
            XCTAssertEqual(r.isError, true, "\(args): \(text(r))")
            XCTAssertTrue(message.isEmpty || text(r).contains(message), "\(args): \(text(r))")
        }
        let result = try await saved(server)
        XCTAssertFalse(result.xml.contains("<w:i/>"), result.xml)
    }
}
