import XCTest
import MCP
import OOXMLSwift
@testable import CheWordMCP

/// PsychQuant/che-word-mcp#336 — `set_columns` read `equal_width` and dropped it, and used
/// `separator` only for the reply text: `separator: true` answered "with separator line"
/// while the saved `<w:cols>` had none. The description also offered a section break after
/// a given paragraph, for which the tool has neither a parameter nor code.
///
/// `separator` is now written (`SectionProperties.columnSeparator`, ooxml-swift#191).
/// `equal_width: false` is refused, because the tool takes no column widths.
final class Issue336SetColumnsTests: XCTestCase {

    // MARK: - Helpers

    private func textOf(_ r: CallTool.Result) -> String {
        r.content.compactMap { item -> String? in
            if case let .text(t, _, _) = item { return t } else { return nil }
        }.joined(separator: "\n")
    }

    /// A saved one-paragraph document; `configure` sets up its last section.
    private func makeFixture(_ configure: (inout SectionProperties) -> Void = { _ in }) throws -> URL {
        var doc = WordDocument()
        doc.body.children.append(.paragraph(Paragraph(runs: [Run(text: "hello")])))
        configure(&doc.sectionProperties)
        let url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("issue336_\(UUID().uuidString).docx")
        try DocxWriter.write(doc, to: url)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    /// Opens `fixture`, calls `set_columns` with `arguments`, saves, and reads the last
    /// section of the saved file back from disk.
    private func setColumns(
        on fixture: URL, _ arguments: [String: Value]
    ) async throws -> (result: CallTool.Result, saved: SectionProperties) {
        let server = await WordMCPServer()
        let savePath = fixture.path + ".out.docx"
        addTeardownBlock { try? FileManager.default.removeItem(atPath: savePath) }
        let opened = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("d")])
        XCTAssertFalse(opened.isError == true, textOf(opened))
        var all = arguments
        all["doc_id"] = .string("d")
        let result = await server.invokeToolForTesting(name: "set_columns", arguments: all)
        let save = await server.invokeToolForTesting(
            name: "save_document", arguments: ["doc_id": .string("d"), "path": .string(savePath)])
        XCTAssertFalse(save.isError == true, textOf(save))
        var saved = try DocxReader.read(from: URL(fileURLWithPath: savePath))
        defer { saved.close() }
        return (result, saved.sectionProperties)
    }

    // MARK: - separator

    func testSeparatorIsWrittenAndReported() async throws {
        let (result, saved) = try await setColumns(
            on: makeFixture(), ["columns": .int(2), "separator": .bool(true)])
        XCTAssertFalse(result.isError == true, textOf(result))
        XCTAssertTrue(textOf(result).contains("with separator line"), textOf(result))
        XCTAssertEqual(saved.columns, 2)
        XCTAssertTrue(saved.columnSeparator, "the reply says there is a separator line; the saved file must have one")
    }

    func testOmittedSeparatorRemovesAnExistingOne() async throws {
        let fixture = try makeFixture { $0.columns = 2; $0.columnSeparator = true }
        let (result, saved) = try await setColumns(on: fixture, ["columns": .int(3)])
        XCTAssertFalse(result.isError == true, textOf(result))
        XCTAssertFalse(textOf(result).contains("separator"), textOf(result))
        XCTAssertEqual(saved.columns, 3)
        XCTAssertFalse(saved.columnSeparator, "the documented default of `separator` is false")
    }

    func testSeparatorOfOneColumnIsNotWrittenAndTheReplySaysSo() async throws {
        let (result, saved) = try await setColumns(
            on: makeFixture(), ["columns": .int(1), "separator": .bool(true)])
        XCTAssertFalse(result.isError == true, textOf(result))
        XCTAssertTrue(textOf(result).contains("separator not written"), textOf(result))
        XCTAssertFalse(textOf(result).contains("with separator line"), textOf(result))
        XCTAssertFalse(saved.columnSeparator)
    }

    // MARK: - equal_width

    func testEqualWidthFalseIsRefusedAndChangesNothing() async throws {
        let fixture = try makeFixture { $0.columns = 2; $0.columnSpacing = 500 }
        let (result, saved) = try await setColumns(
            on: fixture, ["columns": .int(3), "separator": .bool(true), "equal_width": .bool(false)])
        XCTAssertTrue(result.isError == true, textOf(result))
        XCTAssertTrue(textOf(result).contains("equal_width"), textOf(result))
        XCTAssertEqual(saved.columns, 2)
        XCTAssertEqual(saved.columnSpacing, 500)
        XCTAssertFalse(saved.columnSeparator)
    }

    func testEqualColumnsReplaceUnequalOnes() async throws {
        let fixture = try makeFixture {
            $0.columns = 2
            $0.columnsEqualWidth = false
            $0.individualColumnWidths = [
                ColumnDefinition(width: 6000, spacing: 720), ColumnDefinition(width: 2000),
            ]
        }
        var source = try DocxReader.read(from: fixture)
        XCTAssertEqual(source.sectionProperties.individualColumnWidths.count, 2, "the fixture must start unequal")
        source.close()

        let (result, saved) = try await setColumns(on: fixture, ["columns": .int(3)])
        XCTAssertFalse(result.isError == true, textOf(result))
        XCTAssertEqual(saved.columns, 3)
        XCTAssertTrue(saved.columnsEqualWidth)
        XCTAssertTrue(saved.individualColumnWidths.isEmpty, "two old column widths under three new columns")
    }

    // MARK: - Description and reply

    func testDescriptionOffersOnlyWhatTheToolDoes() async throws {
        let tools = await WordMCPServer().toolsForTesting()
        let tool = try XCTUnwrap(tools.first { $0.name == "set_columns" })
        let description = tool.description ?? ""
        XCTAssertTrue(description.contains("最後一節"), description)
        XCTAssertFalse(description.contains("指定段落"), description)
    }

    func testReplyNamesTheLastSection() async throws {
        let (result, _) = try await setColumns(on: makeFixture(), ["columns": .int(2)])
        XCTAssertTrue(textOf(result).contains("last section"), textOf(result))
    }
}
