import XCTest
import CheMCPKit
import OOXMLSwift
@testable import CheWordMCP

/// PsychQuant/che-word-mcp#278: `set_paragraph_format` takes indentation, and
/// changes only what was given.
final class Issue278ParagraphIndentationTests: XCTestCase {

    private func format(
        _ arguments: [String: Value], paragraphProperties: String, asRevision: Bool = false
    ) async throws -> String {
        let url = try RawDocxFixture.write(
            body: "<w:p><w:pPr>\(paragraphProperties)</w:pPr><w:r><w:t>x</w:t></w:r></w:p>")
        defer { try? FileManager.default.removeItem(at: url) }
        var all = arguments
        all["paragraph_index"] = .int(0)
        var calls = [("set_paragraph_format", all)]
        if asRevision {
            calls[0].1["as_revision"] = .bool(true)
            calls.insert(("enable_track_changes", ["author": .string("Reviewer")]), at: 0)
        }
        let (saved, _) = try await RawDocxFixture.run(calls, on: url)
        defer { try? FileManager.default.removeItem(at: saved) }
        return try RawDocxFixture.part("word/document.xml", of: saved)
    }

    func testEachParameterIsWritten() async throws {
        let first = try await format(
            ["first_line_indent": .int(480), "left_indent": .int(-100), "right_indent": .int(200)], paragraphProperties: "")
        XCTAssertTrue(first.contains(#"<w:ind w:left="-100" w:right="200" w:firstLine="480"/>"#), first)
        let hanging = try await format(
            ["hanging_indent": .int(720), "left_indent": .int(720)], paragraphProperties: "")
        XCTAssertTrue(hanging.contains(#"<w:ind w:left="720" w:hanging="720"/>"#), hanging)
    }

    func testOnlyTheGivenIndentationChanges() async throws {
        let existing = #"<w:ind w:left="300" w:right="400" w:hanging="200"/>"#
        let right = try await format(["right_indent": .int(0)], paragraphProperties: existing)
        XCTAssertTrue(right.contains(#"<w:ind w:left="300" w:right="0" w:hanging="200"/>"#), right)
        // The two exclude each other, so the new one replaces the old one.
        let first = try await format(["first_line_indent": .int(480)], paragraphProperties: existing)
        XCTAssertTrue(first.contains(#"<w:ind w:left="300" w:right="400" w:firstLine="480"/>"#), first)
    }

    func testSpacingKeepsWhatWasNotGiven() async throws {
        let xml = try await format(
            ["space_before": .int(6)], paragraphProperties: #"<w:spacing w:after="200" w:line="400" w:lineRule="exact"/>"#)
        XCTAssertTrue(xml.contains(#"w:before="120""#) && xml.contains(#"w:after="200""#), xml)
        XCTAssertTrue(xml.contains(#"w:line="400""#) && xml.contains(#"w:lineRule="exact""#), xml)
    }

    /// The library replaces all properties for a revision; the tool used to
    /// pass only the changed ones, and the paragraph lost its style.
    func testRevisionKeepsTheOtherPropertiesAndRecordsTheOldIndentation() async throws {
        let xml = try await format(
            ["first_line_indent": .int(480)],
            paragraphProperties: #"<w:pStyle w:val="Heading1"/><w:keepNext/><w:ind w:left="300"/><w:jc w:val="center"/>"#,
            asRevision: true)
        let parts = xml.components(separatedBy: "<w:pPrChange")
        XCTAssertEqual(parts.count, 2, xml)
        for expected in [#"<w:pStyle w:val="Heading1"/>"#, "<w:keepNext/>", #"<w:ind w:left="300" w:firstLine="480"/>"#, #"<w:jc w:val="center"/>"#] {
            XCTAssertTrue(parts[0].contains(expected), "\(expected) in \(parts[0])")
        }
        XCTAssertTrue(parts.last?.contains(#"<w:ind w:left="300"/>"#) == true, xml)
    }

    func testBothKindsOrAValueOutOfRangeAreRefused() async throws {
        let url = try RawDocxFixture.write(body: "<w:p><w:r><w:t>x</w:t></w:r></w:p>")
        defer { try? FileManager.default.removeItem(at: url) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(url.path), "doc_id": .string("d")])
        let bad: [[String: Value]] = [
            ["first_line_indent": .int(1), "hanging_indent": .int(1)],
            ["first_line_indent": .int(-1)], ["hanging_indent": .int(31681)], ["left_indent": .int(-31681)],
            ["right_indent": .string("10")],
        ]
        for arguments in bad {
            var all = arguments
            all["doc_id"] = .string("d")
            all["paragraph_index"] = .int(0)
            let result = await server.invokeToolForTesting(name: "set_paragraph_format", arguments: all)
            XCTAssertEqual(result.isError, true, "\(arguments): \(RawDocxFixture.text(result))")
        }
    }
}
