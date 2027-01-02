// Issue298CompareDocumentsTableCellsTests.swift
// #298 — `compare_documents` compared top-level body paragraphs only, so two
// documents that differed only inside a table came back as "Documents are
// identical". Table-cell paragraphs are now part of the comparison and are
// labelled by where they sit.

import XCTest
import MCP
import OOXMLSwift
import ZIPFoundation
@testable import CheWordMCP

final class Issue298CompareDocumentsTableCellsTests: XCTestCase {

    private var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory
            .appendingPathComponent("issue298-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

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
        XCTAssertTrue(description.contains("內容控制項"), description)
    }

    // MARK: - Moves across the body/table boundary

    /// Body and table-cell paragraphs share one sequence. Matched on text
    /// alone, a change that keeps the text order but moves it into or out of a
    /// table compared as identical.
    func testParagraphMovedIntoOrOutOfATableIsReported() async throws {
        let server = await WordMCPServer()
        try await openDocument(server, id: "i298a", body: p("Intro") + p("Key finding")
            + tbl(tr(tc(p("Name")))) + p("Closing"))
        try await openDocument(server, id: "i298b", body: p("Intro")
            + tbl(tr(tc(p("Key finding"))) + tr(tc(p("Name")))) + p("Closing"))

        for mode in ["text", "formatting", "full"] {
            let movedIn = await compare(server, "i298a", "i298b", mode: mode)
            XCTAssertFalse(movedIn.contains("Documents are identical"), movedIn)
            XCTAssertTrue(movedIn.contains("Modified: 0  Added: 1  Deleted: 1"), movedIn)
            XCTAssertTrue(movedIn.contains("[DELETED] A[1]"), movedIn)
            XCTAssertTrue(movedIn.contains("[ADDED] B[table 0 row 0 col 0 para 0]"), movedIn)

            let movedOut = await compare(server, "i298b", "i298a", mode: mode)
            XCTAssertFalse(movedOut.contains("Documents are identical"), movedOut)
            XCTAssertTrue(movedOut.contains("Modified: 0  Added: 1  Deleted: 1"), movedOut)
            XCTAssertTrue(movedOut.contains("[DELETED] A[table 0 row 0 col 0 para 0]"), movedOut)
            XCTAssertTrue(movedOut.contains("[ADDED] B[1]"), movedOut)
        }
    }

    func testTextConvertedToATableAndBackIsReported() async throws {
        let server = await WordMCPServer()
        try await openDocument(server, id: "i298a", body: p("Intro")
            + p("alpha") + p("beta") + p("gamma") + p("Closing"))
        try await openDocument(server, id: "i298b", body: p("Intro")
            + tbl(tr(tc(p("alpha"))) + tr(tc(p("beta"))) + tr(tc(p("gamma")))) + p("Closing"))

        for (base, compared) in [("i298a", "i298b"), ("i298b", "i298a")] {
            let output = await compare(server, base, compared)
            XCTAssertTrue(output.contains("Unchanged: 2  Modified: 0  Added: 3  Deleted: 3"), output)
        }
    }

    /// The blank body paragraph used to match one of the new empty cells, so
    /// the output listed the paragraph that was already there as added.
    func testEmptyCellsDoNotMatchABlankBodyParagraph() async throws {
        let server = await WordMCPServer()
        try await openDocument(server, id: "i298a", body: p("Intro") + "<w:p/>" + p("Closing"))
        try await openDocument(server, id: "i298b", body: p("Intro") + "<w:p/>"
            + tbl(tr(tc("<w:p/>") + tc("<w:p/>"))) + p("Closing"))

        let output = await compare(server, "i298a", "i298b")
        XCTAssertTrue(output.contains("Unchanged: 3  Modified: 0  Added: 2  Deleted: 0"), output)
        XCTAssertTrue(output.contains("[ADDED] B[table 0 row 0 col 0 para 0]"), output)
        XCTAssertTrue(output.contains("[ADDED] B[table 0 row 0 col 1 para 0]"), output)
    }

    // MARK: - Documents read from disk

    func testDifferenceInsideANestedTableIsReported() async throws {
        let server = await WordMCPServer()
        for (id, value) in [("i298a", "alpha beta gamma delta"), ("i298b", "alpha beta gamma epsilon")] {
            let nested = tbl(tr(tc(p("Name")) + tc(p(value))))
            try await openDocument(server, id: id, body: tbl(tr(tc(p("Host cell") + nested + "<w:p/>"))) + p("Closing"))
        }

        let output = await compare(server, "i298a", "i298b")
        let label = "table 0 row 0 col 0 nested table 0 row 0 col 1 para 0"
        XCTAssertTrue(output.contains("[MODIFIED] A[\(label)] → B[\(label)]"), output)
        XCTAssertTrue(output.contains("Modified: 1  Added: 0  Deleted: 0"), output)
    }

    /// A table inside a body-level content control is compared under its own
    /// label; the ordinary table after it keeps the `table_index` of the table
    /// tools.
    func testDifferenceInsideATableInAContentControlIsReported() async throws {
        let server = await WordMCPServer()
        for (id, word) in [("i298a", "delta"), ("i298b", "epsilon")] {
            try await openDocument(server, id: id, body: sdt(tbl(tr(tc(p("alpha beta gamma \(word)")))))
                + p("Between the tables")
                + tbl(tr(tc(p("one two three \(word)")))) + p("Closing"))
        }

        let output = await compare(server, "i298a", "i298b")
        for label in ["content-control table 0 row 0 col 0 para 0", "table 0 row 0 col 0 para 0"] {
            XCTAssertTrue(output.contains("[MODIFIED] A[\(label)] → B[\(label)]"), output)
        }
        XCTAssertTrue(output.contains("Modified: 2  Added: 0  Deleted: 0"), output)
    }

    /// ooxml-swift does not read these content controls into the table model,
    /// so their text cannot be compared here. The result has to say so instead
    /// of claiming that the table cells were compared.
    func testContentControlTextThatIsNotComparedIsNamed() async throws {
        let shapes: [(name: String, body: (String) -> String)] = [
            ("around the paragraphs of a cell", { self.tbl(self.tr(self.tc(self.p("Name")) + self.tc(self.sdt(self.p($0))))) }),
            ("around a cell", { self.tbl(self.tr(self.tc(self.p("Name")) + self.sdt(self.tc(self.p($0))))) }),
            ("around a row", { self.tbl(self.tr(self.tc(self.p("Name"))) + self.sdt(self.tr(self.tc(self.p($0))))) }),
        ]
        for (index, shape) in shapes.enumerated() {
            let server = await WordMCPServer()
            try await openDocument(server, id: "i298a\(index)", body: shape.body("alpha beta gamma delta") + p("Closing"))
            try await openDocument(server, id: "i298b\(index)", body: shape.body("alpha beta gamma epsilon") + p("Closing"))

            let output = await compare(server, "i298a\(index)", "i298b\(index)")
            XCTAssertTrue(
                !output.contains("Documents are identical") || output.contains("content control"),
                "a control \(shape.name): the difference is neither reported nor named as not compared: \(output)")
        }
    }

    /// A content control inside a cell's paragraph is part of the paragraph.
    func testDifferenceInAnInlineContentControlInACellIsReported() async throws {
        let server = await WordMCPServer()
        for (id, word) in [("i298a", "delta"), ("i298b", "epsilon")] {
            let inline = "<w:p>" + sdt("<w:r><w:t>alpha beta gamma \(word)</w:t></w:r>") + "</w:p>"
            try await openDocument(server, id: id, body: tbl(tr(tc(inline))) + p("Closing"))
        }

        let output = await compare(server, "i298a", "i298b")
        XCTAssertTrue(
            output.contains("[MODIFIED] A[table 0 row 0 col 0 para 0] → B[table 0 row 0 col 0 para 0]"),
            output)
    }

    /// "Keep with next" on table rows is the usual way to hold a table on one
    /// page, so in a cell it does not make a short paragraph a heading.
    func testStructureModeDoesNotGuessHeadingsInTableCells() async throws {
        let server = await WordMCPServer()
        for id in ["i298a", "i298b"] {
            try await openDocument(server, id: id, body: p("Lead-in line", style: "Lead", keepNext: true)
                + tbl(tr(tc(p("Short cell", style: "TableText", keepNext: true))
                    + tc(p("Cell heading", style: "Heading2", keepNext: true)))) + p("Closing"))
        }

        let output = await compare(server, "i298a", "i298b", mode: "structure")
        XCTAssertTrue(output.contains("[0] (Lead) (?) Lead-in line"), output)
        XCTAssertFalse(output.contains("Short cell"), output)
        XCTAssertTrue(output.contains("[table 0 row 0 col 1 para 0] (Heading2) Cell heading"), output)
    }

    func testCompareDocumentsMarkdownReportsTableCellDifferences() async throws {
        let server = await WordMCPServer()
        var documents: [Value] = []
        for (label, word) in [("v1", "delta"), ("v2", "epsilon")] {
            let url = try writeDocument(named: label, body: p("Intro")
                + tbl(tr(tc(p("Name")) + tc(p("alpha beta gamma \(word)")))) + p("Closing"))
            documents.append(.object(["path": .string(url.path), "label": .string(label)]))
        }

        let output = await call(server, "compare_documents_markdown", ["documents": .array(documents)])
        XCTAssertFalse(output.contains("Documents are identical"), output)
        XCTAssertTrue(
            output.contains("[MODIFIED] A[table 0 row 0 col 1 para 0] → B[table 0 row 0 col 1 para 0]"),
            output)
    }

    // MARK: - Document fixtures

    private func compare(
        _ server: WordMCPServer, _ base: String, _ compared: String, mode: String = "text",
        file: StaticString = #filePath, line: UInt = #line
    ) async -> String {
        await call(server, "compare_documents", [
            "doc_id_a": .string(base), "doc_id_b": .string(compared), "mode": .string(mode),
        ], file: file, line: line)
    }

    private func openDocument(_ server: WordMCPServer, id: String, body: String) async throws {
        let url = try writeDocument(named: id, body: body)
        _ = await call(server, "open_document", ["doc_id": .string(id), "path": .string(url.path)])
    }

    private func p(_ text: String, style: String? = nil, keepNext: Bool = false) -> String {
        let properties = (style.map { "<w:pStyle w:val=\"\($0)\"/>" } ?? "") + (keepNext ? "<w:keepNext/>" : "")
        return "<w:p>" + (properties.isEmpty ? "" : "<w:pPr>\(properties)</w:pPr>")
            + "<w:r><w:t>\(text)</w:t></w:r></w:p>"
    }

    private func tbl(_ rows: String) -> String {
        "<w:tbl><w:tblPr><w:tblW w:w=\"0\" w:type=\"auto\"/></w:tblPr>"
            + "<w:tblGrid><w:gridCol w:w=\"4000\"/><w:gridCol w:w=\"4000\"/></w:tblGrid>\(rows)</w:tbl>"
    }

    private func tr(_ cells: String) -> String { "<w:tr>\(cells)</w:tr>" }

    private func tc(_ content: String) -> String {
        "<w:tc><w:tcPr><w:tcW w:w=\"4000\" w:type=\"dxa\"/></w:tcPr>\(content)</w:tc>"
    }

    private func sdt(_ content: String) -> String {
        "<w:sdt><w:sdtPr><w:id w:val=\"298\"/></w:sdtPr><w:sdtContent>\(content)</w:sdtContent></w:sdt>"
    }

    private func writeDocument(named name: String, body: String) throws -> URL {
        let url = scratch.appendingPathComponent("\(name).docx")
        let archive = try Archive(url: url, accessMode: .create)
        let documentXML = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>\(body)<w:sectPr/></w:body></w:document>
        """
        for (path, content) in [
            ("[Content_Types].xml", contentTypesXML),
            ("_rels/.rels", packageRelsXML),
            ("word/_rels/document.xml.rels", documentRelsXML),
            ("word/document.xml", documentXML),
        ] {
            let data = Data(content.utf8)
            try archive.addEntry(with: path, type: .file, uncompressedSize: Int64(data.count),
                                 compressionMethod: .deflate) { position, size in
                data.subdata(in: Int(position)..<Int(position) + size)
            }
        }
        return url
    }
}

private let contentTypesXML = """
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
</Types>
"""

private let packageRelsXML = """
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
</Relationships>
"""

private let documentRelsXML = """
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
</Relationships>
"""
