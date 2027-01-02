import XCTest
import CheMCPKit
import OOXMLSwift
@testable import CheWordMCP

/// PsychQuant/che-word-mcp#261 — parameters the extreme-value fuzzer could not
/// reach because the tool ignored the value and reported success. Each one is
/// refused now, and the message names the parameter.
final class Issue261ParameterErrorNamingTests: XCTestCase {

    private func textOf(_ r: CallTool.Result) -> String {
        guard let first = r.content.first, case .text(let t, _, _) = first else { return "" }
        return t
    }

    private func makeSession() async throws -> WordMCPServer {
        let server = await WordMCPServer()
        let setup: [(String, [String: Value])] = [
            ("create_document", [:]),
            ("insert_paragraph", ["text": .string("Hello world")]),
            ("insert_table", ["rows": .int(2), "cols": .int(2)]),
        ]
        for (tool, arguments) in setup {
            let r = await call(server, tool, arguments)
            XCTAssertNotEqual(r.isError, true, "\(tool): \(textOf(r))")
        }
        return server
    }

    private func call(_ server: WordMCPServer, _ tool: String, _ arguments: [String: Value]) async -> CallTool.Result {
        var all = arguments
        all["doc_id"] = .string("i261")
        return await server.invokeToolForTesting(name: tool, arguments: all)
    }

    /// `bad` values are refused by name; `good` ones still work.
    private func check(_ tool: String, _ parameter: String, _ base: [String: Value],
                       bad: [Int], good: [Int]) async throws {
        let server = try await makeSession()
        for value in bad + good {
            var arguments = base
            arguments[parameter] = .int(value)
            let r = await call(server, tool, arguments)
            XCTAssertEqual(r.isError == true, bad.contains(value), "\(tool).\(parameter) = \(value): \(textOf(r))")
            XCTAssertTrue(r.isError != true || textOf(r).contains("'\(parameter)'"),
                          "\(tool) must name \(parameter): \(textOf(r))")
        }
    }

    /// The link was dropped while the reply gave its id.
    func testLinksNeedAnExistingParagraph() async throws {
        try await check("insert_hyperlink", "paragraph_index",
                        ["url": .string("https://example.com"), "text": .string("link")], bad: [1, -1, .max], good: [0])
        try await check("insert_internal_link", "paragraph_index",
                        ["bookmark_name": .string("b"), "text": .string("link")], bad: [1, -1, .max], good: [0])
    }

    func testDropdownSelectionMustBeOneOfTheOptions() async throws {
        try await check("insert_dropdown", "selected_index",
                        ["paragraph_index": .int(0), "name": .string("d"), "options": .array([.string("a"), .string("b")])],
                        bad: [2, -1, .max], good: [0, 1])
    }

    func testSequenceResetLevelIsAHeadingLevel() async throws {
        try await check("insert_sequence_field", "reset_level",
                        ["paragraph_index": .int(0), "identifier": .string("Figure")], bad: [0, 10, -1, .max], good: [1, 9])
    }

    /// Values that do not fit the attribute written to the file.
    func testSizesAndStartsMustFitTheirAttribute() async throws {
        try await check("set_paragraph_border", "size", ["paragraph_index": .int(0)], bad: [-1, .max], good: [4])
        try await check("set_table_style", "border_size",
                        ["table_index": .int(0), "border_style": .string("single")], bad: [-1, .max], good: [4])
        try await check("set_page_number_format", "start",
                        ["section_index": .int(0), "format": .string("decimal")], bad: [.max, .min], good: [0, 5])
        try await check("set_line_numbers_for_section", "start",
                        ["section_index": .int(0), "count_by": .int(1)], bad: [.max, .min], good: [0, 5])
    }

    /// Without `nested_table_index` the text went into the outer cell.
    func testNestedRowAndColNeedTheNestedTable() async throws {
        for parameter in ["nested_row", "nested_col"] {
            let server = try await makeSession()
            let r = await call(server, "update_cell", [
                "table_index": .int(0), "row": .int(0), "col": .int(0), "text": .string("lost"), parameter: .int(0)])
            XCTAssertEqual(r.isError, true, textOf(r))
            XCTAssertTrue(textOf(r).contains("'\(parameter)'") && textOf(r).contains("nested_table_index"), textOf(r))
            let text = textOf(await call(server, "get_tables", [:]))
            XCTAssertFalse(text.contains("lost"), text)
        }
    }

    /// The row or column went to the end while the reply said "after_row".
    func testAfterRowAndAfterColNeedAnExistingIndex() async throws {
        try await check("add_row_to_table", "row_index",
                        ["table_index": .int(0), "position": .string("after_row")], bad: [9, -1, .max], good: [1])
        try await check("add_column_to_table", "col_index",
                        ["table_index": .int(0), "position": .string("after_col")], bad: [9, -1, .max], good: [1])
        let server = try await makeSession()
        for (tool, position, parameter) in [("add_row_to_table", "after_row", "row_index"),
                                            ("add_column_to_table", "after_col", "col_index")] {
            let r = await call(server, tool, ["table_index": .int(0), "position": .string(position)])
            XCTAssertEqual(r.isError, true, "\(tool): \(textOf(r))")
            XCTAssertTrue(textOf(r).contains(parameter), textOf(r))
        }
    }

    /// The shading was skipped when the call also set a border.
    func testCellShadingNeedsAllThreeParameters() async throws {
        let server = try await makeSession()
        let base: [String: Value] = ["table_index": .int(0), "border_style": .string("single")]
        let shading: [String: Value] = ["cell_row": .int(0), "cell_col": .int(0), "shading_color": .string("FF0000")]
        for left in shading.keys.sorted() {
            let partial = base.merging(shading.filter { $0.key != left }) { old, _ in old }
            let r = await call(server, "set_table_style", partial)
            XCTAssertEqual(r.isError, true, "without \(left): \(textOf(r))")
            XCTAssertTrue(textOf(r).contains(left), textOf(r))
        }
        let complete = await call(server, "set_table_style", base.merging(shading) { old, _ in old })
        XCTAssertNotEqual(complete.isError, true, textOf(complete))
    }
}
