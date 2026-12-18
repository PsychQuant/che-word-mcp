// Issue298CompareDocumentsTableCellsTests.swift
// #298 — `compare_documents` compared top-level body paragraphs only, so two
// documents that differed only inside a table came back as "Documents are
// identical". Table-cell paragraphs are now part of the comparison and are
// labelled by where they sit.

import XCTest
import MCP
import OOXMLSwift
@testable import CheWordMCP

final class Issue298CompareDocumentsTableCellsTests: XCTestCase {

    private func text(_ result: CallTool.Result) -> String {
        result.content.compactMap { item -> String? in
            if case .text(let text, _, _) = item { return text }
            return nil
        }.joined(separator: "\n")
    }

    private func call(
        _ server: WordMCPServer, _ name: String, _ arguments: [String: Value],
        file: StaticString = #filePath, line: UInt = #line
    ) async -> String {
        let result = await server.invokeToolForTesting(name: name, arguments: arguments)
        XCTAssertNotEqual(result.isError, true, "\(name): \(text(result))", file: file, line: line)
        return text(result)
    }

    private func table(_ rows: [[String]]) -> Value {
        .array(rows.map { .array($0.map { .string($0) }) })
    }

    /// intro paragraph, one table, closing paragraph.
    private func makeDocument(
        _ server: WordMCPServer, id: String, cells: [[String]],
        closing: String = "Closing paragraph stays the same"
    ) async {
        _ = await call(server, "create_document", ["doc_id": .string(id)])
        _ = await call(server, "insert_paragraph", ["doc_id": .string(id), "text": .string("Intro paragraph")])
        _ = await call(server, "insert_table", [
            "doc_id": .string(id), "rows": .int(cells.count), "cols": .int(cells[0].count),
            "data": table(cells),
        ])
        _ = await call(server, "insert_paragraph", ["doc_id": .string(id), "text": .string(closing)])
    }

    private let baseCells = [
        ["Name", "Value"],
        ["alpha beta gamma delta", "one"],
    ]

    func testDifferenceInsideATableCellIsReported() async throws {
        let server = await WordMCPServer()
        await makeDocument(server, id: "i298a", cells: baseCells)
        await makeDocument(server, id: "i298b", cells: [
            ["Name", "Value"],
            ["alpha beta gamma epsilon", "one"],
        ])

        let output = await call(server, "compare_documents", [
            "doc_id_a": .string("i298a"), "doc_id_b": .string("i298b"), "mode": .string("text"),
        ])
        XCTAssertFalse(output.contains("Documents are identical"), output)
        XCTAssertTrue(
            output.contains("[MODIFIED] A[table 0 row 1 col 0 para 0] → B[table 0 row 1 col 0 para 0]"),
            output)
        XCTAssertTrue(output.contains("- alpha beta gamma delta"), output)
        XCTAssertTrue(output.contains("+ alpha beta gamma epsilon"), output)
    }

    func testHeaderSaysHowManyParagraphsAreInTableCells() async throws {
        let server = await WordMCPServer()
        await makeDocument(server, id: "i298a", cells: baseCells)
        await makeDocument(server, id: "i298b", cells: baseCells)

        let output = await call(server, "compare_documents", [
            "doc_id_a": .string("i298a"), "doc_id_b": .string("i298b"),
        ])
        XCTAssertTrue(output.contains("incl. 4 in table cells"), output)
        XCTAssertTrue(output.contains("Documents are identical."), output)
    }

    func testRowAddedToATableIsReported() async throws {
        let server = await WordMCPServer()
        await makeDocument(server, id: "i298a", cells: baseCells)
        await makeDocument(server, id: "i298b", cells: baseCells + [["brand new row", "two"]])

        let output = await call(server, "compare_documents", [
            "doc_id_a": .string("i298a"), "doc_id_b": .string("i298b"),
        ])
        XCTAssertTrue(output.contains("[ADDED] B[table 0 row 2 col 0 para 0]"), output)
        XCTAssertTrue(output.contains("brand new row"), output)
    }

    /// A body paragraph keeps the index `get_paragraphs` gives it, whatever
    /// number of table-cell paragraphs come before it in document order.
    func testBodyParagraphsKeepTheirGetParagraphsIndex() async throws {
        let server = await WordMCPServer()
        await makeDocument(server, id: "i298a", cells: baseCells,
                           closing: "Closing paragraph one two three")
        await makeDocument(server, id: "i298b", cells: baseCells,
                           closing: "Closing paragraph one two four")

        let bodyParagraphs = await call(server, "get_paragraphs", ["doc_id": .string("i298a")])
        let closingLine = try XCTUnwrap(
            bodyParagraphs.split(separator: "\n").first { $0.contains("Closing paragraph one two three") },
            bodyParagraphs)
        let closingIndex = try XCTUnwrap(
            closingLine.split(separator: "]").first?.split(separator: "[").last.map(String.init),
            String(closingLine))
        XCTAssertNotNil(Int(closingIndex), "expected a numeric paragraph index in: \(closingLine)")

        let output = await call(server, "compare_documents", [
            "doc_id_a": .string("i298a"), "doc_id_b": .string("i298b"),
        ])
        XCTAssertTrue(output.contains("[MODIFIED] A[\(closingIndex)] → B[\(closingIndex)]"), output)
    }

    func testDocumentsWithoutTablesKeepThePlainHeader() async throws {
        let server = await WordMCPServer()
        for id in ["i298a", "i298b"] {
            _ = await call(server, "create_document", ["doc_id": .string(id)])
            _ = await call(server, "insert_paragraph", ["doc_id": .string(id), "text": .string("Only paragraph")])
        }
        let output = await call(server, "compare_documents", [
            "doc_id_a": .string("i298a"), "doc_id_b": .string("i298b"),
        ])
        XCTAssertFalse(output.contains("in table cells"), output)
        XCTAssertTrue(output.contains("Documents are identical."), output)
    }

    func testStructureModeCountsTableCellParagraphs() async throws {
        let server = await WordMCPServer()
        await makeDocument(server, id: "i298a", cells: baseCells)
        await makeDocument(server, id: "i298b", cells: baseCells + [["extra", "row"]])

        let output = await call(server, "compare_documents", [
            "doc_id_a": .string("i298a"), "doc_id_b": .string("i298b"), "mode": .string("structure"),
        ])
        XCTAssertTrue(output.contains("incl. 4 in table cells"), output)
        XCTAssertTrue(output.contains("incl. 6 in table cells"), output)
    }

    // MARK: - Formatting mode

    /// The markup used to lead with the paragraph's own "[n] ", so a paragraph
    /// inserted near the top made every later matched paragraph compare as
    /// FORMAT_ONLY. Position now lives only in the label.
    func testFormattingModeIgnoresShiftedPositions() async throws {
        let server = await WordMCPServer()
        await makeDocument(server, id: "i298a", cells: baseCells)
        await makeDocument(server, id: "i298b", cells: baseCells)
        _ = await call(server, "insert_paragraph", [
            "doc_id": .string("i298b"), "text": .string("A brand new opening paragraph"), "index": .int(0),
        ])

        let output = await call(server, "compare_documents", [
            "doc_id_a": .string("i298a"), "doc_id_b": .string("i298b"), "mode": .string("formatting"),
        ])
        XCTAssertTrue(output.contains("[ADDED] B[0]"), output)
        XCTAssertFalse(output.contains("FORMAT_ONLY"), "unchanged paragraphs that only moved down: \(output)")
    }

    func testFormattingChangeIsStillReported() async throws {
        let server = await WordMCPServer()
        await makeDocument(server, id: "i298a", cells: baseCells)
        await makeDocument(server, id: "i298b", cells: baseCells)
        _ = await call(server, "format_text", [
            "doc_id": .string("i298b"), "paragraph_index": .int(0), "bold": .bool(true),
        ])

        let output = await call(server, "compare_documents", [
            "doc_id_a": .string("i298a"), "doc_id_b": .string("i298b"), "mode": .string("formatting"),
        ])
        XCTAssertTrue(output.contains("[FORMAT_ONLY] A[0] → B[0]"), output)
        XCTAssertFalse(output.contains("fmt: [0]"), "the markup no longer repeats the index: \(output)")
    }

    func testDescriptionSaysTableCellsAreCompared() async throws {
        let server = await WordMCPServer()
        let tools = await server.toolsForTesting()
        let tool = try XCTUnwrap(tools.first { $0.name == "compare_documents" })
        let description = tool.description ?? ""
        XCTAssertTrue(description.contains("表格儲存格"), description)
        XCTAssertTrue(description.contains("table 0 row 1 col 2 para 0"), description)
    }
}
