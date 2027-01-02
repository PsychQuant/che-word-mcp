import XCTest
import CheMCPKit
import OOXMLSwift
@testable import CheWordMCP

/// PsychQuant/che-word-mcp#357: tools that changed `doc.body.children` directly
/// without `markPartDirty("word/document.xml")`. On a document opened from disk
/// the save rewrites only the marked parts, so every one of them answered with
/// success and left the saved file as it was. #245 repaired the same fault in
/// seven other tools.
///
/// Each test opens a file, calls one tool, saves to a new path and reads the
/// saved `word/document.xml`. The last test looks at the source, so that a new
/// handler of the same shape cannot bring the fault back unnoticed.
final class Issue357BodyEditPersistenceTests: XCTestCase {

    // MARK: - Helpers

    private func textOf(_ r: CallTool.Result) -> String {
        r.content.compactMap { item -> String? in
            if case let .text(t, _, _) = item { return t } else { return nil }
        }.joined(separator: "\n")
    }

    private func temporaryURL(_ suffix: String) -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("issue357_\(suffix)_\(UUID().uuidString).docx")
    }

    /// Three paragraphs ("one", "two", "three") and one 2x2 table.
    private func makeFixture() throws -> URL {
        var doc = WordDocument()
        for text in ["one", "two", "three"] {
            doc.body.children.append(.paragraph(Paragraph(runs: [Run(text: text)])))
        }
        func row(_ n: Int) -> TableRow {
            TableRow(cells: [
                TableCell(paragraphs: [Paragraph(text: "r\(n)c0")]),
                TableCell(paragraphs: [Paragraph(text: "r\(n)c1")]),
            ])
        }
        doc.body.children.append(.table(Table(rows: [row(0), row(1)])))
        let url = temporaryURL("fixture")
        try DocxWriter.write(doc, to: url)
        return url
    }

    private func documentXML(_ url: URL) throws -> String {
        let dir = try ZipHelper.unzip(url)
        defer { ZipHelper.cleanup(dir) }
        return try String(contentsOf: dir.appendingPathComponent("word/document.xml"), encoding: .utf8)
    }

    /// Opens the fixture, calls `tool`, saves elsewhere; returns the saved `word/document.xml`.
    private func savedXML(
        after tool: String, _ arguments: [String: Value],
        file: StaticString = #filePath, line: UInt = #line
    ) async throws -> String {
        let source = try makeFixture()
        let target = temporaryURL("saved")
        defer {
            try? FileManager.default.removeItem(at: source)
            try? FileManager.default.removeItem(at: target)
        }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(source.path), "doc_id": .string("d")])
        var all = arguments
        all["doc_id"] = .string("d")
        let edit = await server.invokeToolForTesting(name: tool, arguments: all)
        XCTAssertFalse(edit.isError == true, textOf(edit), file: file, line: line)
        let save = await server.invokeToolForTesting(
            name: "save_document", arguments: ["doc_id": .string("d"), "path": .string(target.path)])
        XCTAssertFalse(save.isError == true, textOf(save), file: file, line: line)
        return try documentXML(target)
    }

    /// The `<w:p>` that holds `text`, from its start tag on. The fixture's paragraphs do not nest.
    private func paragraph(with text: String, in xml: String) -> String {
        guard let piece = xml.components(separatedBy: "</w:p>").first(where: { $0.contains(">\(text)</w:t>") }),
              let start = piece.range(of: "<w:p[ >]", options: [.regularExpression, .backwards])
        else { return "" }
        return String(piece[start.lowerBound...])
    }

    private func count(_ needle: String, in xml: String) -> Int {
        xml.components(separatedBy: needle).count - 1
    }

    // MARK: - Paragraph tools

    func testInsertSymbolReachesTheSavedFile() async throws {
        let xml = try await savedXML(after: "insert_symbol", [
            "paragraph_index": .int(0), "char": .string("2603"), "font": .string("Wingdings"),
        ])
        XCTAssertTrue(paragraph(with: "one", in: xml).contains("one"))
        XCTAssertTrue(xml.contains("\u{2603}"), "the symbol must be in the saved file")
        XCTAssertTrue(xml.contains("Wingdings"), "and so must its font")
    }

    func testInsertHorizontalLineReachesTheSavedFile() async throws {
        let xml = try await savedXML(after: "insert_horizontal_line", [
            "paragraph_index": .int(1), "style": .string("double"), "color": .string("FF0000"), "size": .int(18),
        ])
        let p = paragraph(with: "two", in: xml)
        XCTAssertTrue(p.contains("<w:pBdr>"), p)
        XCTAssertTrue(p.contains("w:val=\"double\"") && p.contains("w:color=\"FF0000\"") && p.contains("w:sz=\"18\""), p)
        XCTAssertFalse(paragraph(with: "one", in: xml).contains("<w:pBdr>"), "only the named paragraph changes")
    }

    func testSetKeepWithNextReachesTheSavedFile() async throws {
        let xml = try await savedXML(after: "set_keep_with_next", ["paragraph_index": .int(1)])
        XCTAssertTrue(paragraph(with: "two", in: xml).contains("<w:keepNext"), xml)
        XCTAssertEqual(count("<w:keepNext", in: xml), 1)
    }

    func testSetKeepLinesReachesTheSavedFile() async throws {
        let xml = try await savedXML(after: "set_keep_lines", ["paragraph_index": .int(1)])
        XCTAssertTrue(paragraph(with: "two", in: xml).contains("<w:keepLines"), xml)
        XCTAssertEqual(count("<w:keepLines", in: xml), 1)
    }

    func testSetPageBreakBeforeReachesTheSavedFile() async throws {
        let xml = try await savedXML(after: "set_page_break_before", ["paragraph_index": .int(1)])
        XCTAssertTrue(paragraph(with: "two", in: xml).contains("<w:pageBreakBefore"), xml)
        XCTAssertEqual(count("<w:pageBreakBefore", in: xml), 1)
    }

    func testInsertContinuousSectionBreakReachesTheSavedFile() async throws {
        let xml = try await savedXML(after: "insert_continuous_section_break", ["paragraph_index": .int(1)])
        XCTAssertTrue(xml.contains("<w:type w:val=\"continuous\"/>"), xml)
    }

    // MARK: - set_widow_orphan

    /// It used to set `keepLines`, a different property: "keep lines together", not widow control.
    func testSetWidowOrphanWritesWidowControlForOneParagraph() async throws {
        for (enable, value) in [(true, "1"), (false, "0")] {
            let xml = try await savedXML(after: "set_widow_orphan", ["paragraph_index": .int(1), "enable": .bool(enable)])
            XCTAssertTrue(paragraph(with: "two", in: xml).contains("<w:widowControl w:val=\"\(value)\"/>"), xml)
            XCTAssertEqual(count("<w:widowControl", in: xml), 1)
            XCTAssertFalse(xml.contains("<w:keepLines"), "widow control must not touch keepLines")
        }
    }

    func testSetWidowOrphanWithoutAnIndexCoversEveryTopLevelParagraph() async throws {
        let xml = try await savedXML(after: "set_widow_orphan", ["enable": .bool(false)])
        XCTAssertEqual(count("<w:widowControl w:val=\"0\"/>", in: xml), 3)
    }

    /// A second call replaces the element instead of adding another one.
    func testSetWidowOrphanTwiceLeavesOneElement() async throws {
        let source = try makeFixture(), target = temporaryURL("twice")
        defer {
            try? FileManager.default.removeItem(at: source)
            try? FileManager.default.removeItem(at: target)
        }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(source.path), "doc_id": .string("d")])
        for enable in [true, false] {
            _ = await server.invokeToolForTesting(name: "set_widow_orphan", arguments: [
                "doc_id": .string("d"), "paragraph_index": .int(0), "enable": .bool(enable),
            ])
        }
        _ = await server.invokeToolForTesting(
            name: "save_document", arguments: ["doc_id": .string("d"), "path": .string(target.path)])
        let xml = try documentXML(target)
        XCTAssertEqual(count("<w:widowControl", in: xml), 1)
        XCTAssertTrue(xml.contains("<w:widowControl w:val=\"0\"/>"), xml)
    }

    // MARK: - Table tools

    func testAddRowReachesTheSavedFile() async throws {
        let xml = try await savedXML(after: "add_row_to_table", [
            "table_index": .int(0), "position": .string("after_row"), "row_index": .int(0),
            "data": .array([.string("new0"), .string("new1")]),
        ])
        XCTAssertEqual(count("</w:tr>", in: xml), 3)
        let order = ["r0c0", "new0", "new1", "r1c0"].compactMap { xml.range(of: ">\($0)</w:t>")?.lowerBound }
        XCTAssertEqual(order.count, 4, xml)
        XCTAssertEqual(order, order.sorted(), "the new row stands after row 0")
    }

    func testAddColumnReachesTheSavedFile() async throws {
        let xml = try await savedXML(after: "add_column_to_table", [
            "table_index": .int(0), "data": .array([.string("new0"), .string("new1")]),
        ])
        XCTAssertEqual(count("</w:tc>", in: xml), 6)
        XCTAssertTrue(xml.contains(">new0</w:t>") && xml.contains(">new1</w:t>"), xml)
    }

    func testDeleteRowReachesTheSavedFile() async throws {
        let xml = try await savedXML(after: "delete_row_from_table", ["table_index": .int(0), "row_index": .int(1)])
        XCTAssertEqual(count("</w:tr>", in: xml), 1)
        XCTAssertFalse(xml.contains("r1c0"))
        XCTAssertTrue(xml.contains("r0c0"))
    }

    func testDeleteColumnReachesTheSavedFile() async throws {
        let xml = try await savedXML(after: "delete_column_from_table", ["table_index": .int(0), "col_index": .int(1)])
        XCTAssertEqual(count("</w:tc>", in: xml), 2)
        XCTAssertFalse(xml.contains("r0c1") || xml.contains("r1c1"))
        XCTAssertTrue(xml.contains("r0c0") && xml.contains("r1c0"))
    }

    // MARK: - The same shape elsewhere

    /// Every handler that assigns into `doc.body` and stores the document has to mark a part.
    func testEveryHandlerThatEditsTheBodyDirectlyMarksThePart() throws {
        /// Known exceptions, each with its reason. Do not add to it to make this test pass.
        let exceptions = [
            "insertDropCap",  // assigns the paragraph back unchanged; it writes nothing at all (#357)
        ]
        let source = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/CheWordMCP/Server.swift")
        let lines = try String(contentsOf: source, encoding: .utf8).components(separatedBy: "\n")

        var bodies: [(name: String, code: [String])] = []
        for line in lines {
            if line.hasPrefix("    "), !line.hasPrefix("     "), let r = line.range(of: "func ") {
                let name = String(line[r.upperBound...].prefix { $0.isLetter || $0.isNumber || $0 == "_" })
                bodies.append((name, []))
            }
            let code = line.trimmingCharacters(in: .whitespaces)
            if !bodies.isEmpty, !code.hasPrefix("//") { bodies[bodies.count - 1].code.append(code) }
        }

        let editing = bodies.filter { body in
            body.code.contains { $0.hasPrefix("doc.body.children[") && $0.contains("] = ") }
                && body.code.contains { $0.contains("storeDocument(doc") }
        }
        XCTAssertGreaterThan(editing.count, 10, "the scan found too few handlers to mean anything")
        let unmarked = editing.filter { body in !body.code.contains { $0.contains("doc.markPartDirty(") } }.map(\.name)
        XCTAssertEqual(unmarked, exceptions,
                       "these handlers change doc.body and never mark word/document.xml: a document opened from disk is saved without the change")
    }
}
