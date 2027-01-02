import XCTest
import CheMCPKit
import OOXMLSwift
@testable import CheWordMCP

/// PsychQuant/che-word-mcp#253 — string parameters a handler compares with a
/// fixed set of values declare that set as `enum` in `tools/list`, and the
/// handler refuses anything outside it by name.
///
/// Three checks hold the two sides together:
/// - every value a schema lists is accepted by its handler;
/// - a value outside the list, and a value of another JSON type, is refused
///   with the parameter's name;
/// - a handler that compares a parameter with fixed values without declaring
///   them fails the source scan at the end.
final class Issue253EnumSchemaTests: XCTestCase {

    private struct Case {
        let parameters: [String]
        /// The other arguments of a call that succeeds. `doc_id` is added.
        let arguments: [String: Value]
    }

    private static let paragraph: [String: Value] = ["paragraph_index": .int(0)]
    private static let table: [String: Value] = ["table_index": .int(0)]
    private static let section: [String: Value] = ["section_index": .int(0)]

    private static func merged(_ base: [String: Value], _ more: [String: Value]) -> [String: Value] {
        base.merging(more) { _, new in new }
    }

    private static let cases: [String: Case] = {
        var c: [String: Case] = [:]
        c["replace_text"] = Case(parameters: ["scope"], arguments: ["find": .string("zzz"), "replace": .string("y")])
        c["set_paragraph_format"] = Case(parameters: ["alignment"], arguments: paragraph)
        c["merge_cells"] = Case(parameters: ["direction"], arguments: merged(table, [
            "row": .int(0), "col": .int(0), "end_col": .int(1), "end_row": .int(1)]))
        c["set_table_style"] = Case(parameters: ["border_style"], arguments: table)
        c["create_style"] = Case(parameters: ["type", "alignment"], arguments: ["name": .string("S")])
        c["update_style"] = Case(parameters: ["alignment"], arguments: ["style_id": .string("Normal")])
        c["set_page_orientation"] = Case(parameters: ["orientation"], arguments: [:])
        c["insert_section_break"] = Case(parameters: ["type"], arguments: paragraph)
        c["add_header"] = Case(parameters: ["type"], arguments: ["text": .string("h")])
        c["add_footer"] = Case(parameters: ["type"], arguments: ["text": .string("f")])
        c["set_paragraph_border"] = Case(parameters: ["border_type"], arguments: paragraph)
        c["set_paragraph_shading"] = Case(parameters: ["pattern"], arguments: merged(paragraph, ["fill": .string("FFFF00")]))
        c["set_text_effect"] = Case(parameters: ["effect"], arguments: paragraph)
        c["insert_floating_image"] = Case(
            parameters: ["horizontal_align", "vertical_align", "relative_to_h", "relative_to_v"],
            arguments: ["width": .int(914400), "height": .int(914400)])
        c["insert_if_field"] = Case(parameters: ["operator"], arguments: merged(paragraph, [
            "left_operand": .string("1"), "right_operand": .string("2"),
            "true_text": .string("t"), "false_text": .string("f")]))
        c["insert_date_field"] = Case(parameters: ["type"], arguments: paragraph)
        c["insert_page_field"] = Case(parameters: ["type"], arguments: paragraph)
        c["insert_content_control"] = Case(parameters: ["type", "lock_type"], arguments: merged(paragraph, [
            "type": .string("richText"), "tag": .string("t"), "list_items": .array([.string("a")])]))
        c["set_line_numbers_for_section"] = Case(parameters: ["restart"], arguments: merged(section, ["count_by": .int(1)]))
        c["set_section_vertical_alignment"] = Case(parameters: ["alignment"], arguments: section)
        c["set_page_number_format"] = Case(parameters: ["format"], arguments: section)
        c["set_section_break_type"] = Case(parameters: ["type"], arguments: section)
        c["set_table_conditional_style"] = Case(parameters: ["type"], arguments: merged(table, [
            "properties": .object(["bold": .bool(true)])]))
        c["set_table_layout"] = Case(parameters: ["type"], arguments: table)
        c["link_section_header_to_previous"] = Case(parameters: ["type"], arguments: ["section_index": .int(1)])
        c["unlink_section_header_from_previous"] = Case(parameters: ["type"], arguments: ["section_index": .int(1)])
        c["list_all_formatted_text"] = Case(parameters: ["format_type"], arguments: [:])
        c["set_line_numbers"] = Case(parameters: ["restart"], arguments: ["enable": .bool(true)])
        c["set_page_borders"] = Case(parameters: ["style", "offset_from"], arguments: ["style": .string("single")])
        c["insert_symbol"] = Case(parameters: ["position"], arguments: merged(paragraph, ["char": .string("F0FC")]))
        c["set_text_direction"] = Case(parameters: ["direction"], arguments: paragraph)
        c["insert_drop_cap"] = Case(parameters: ["type"], arguments: paragraph)
        c["insert_horizontal_line"] = Case(parameters: ["style"], arguments: paragraph)
        c["protect_document"] = Case(parameters: ["protection_type"], arguments: [:])
        c["restrict_editing_region"] = Case(parameters: ["editor_group"], arguments: [
            "start_paragraph": .int(1), "end_paragraph": .int(1)])
        c["update_theme_color"] = Case(parameters: ["slot"], arguments: ["hex": .string("5B9BD5")])
        c["insert_caption"] = Case(parameters: ["label", "position"], arguments: merged(paragraph, ["label": .string("Figure")]))
        let splice: [String: Value] = [
            "source_paragraph_index": .int(1), "target_paragraph_index": .int(1), "source_doc_id": .string("e253")]
        c["splice_omath_from_source"] = Case(
            parameters: ["position", "rpr_mode", "namespace_policy"],
            arguments: merged(splice, ["position": .string("atEnd"), "anchor": .string("Formula")]))
        c["splice_paragraph_omath_from_source"] = Case(parameters: ["rpr_mode", "namespace_policy"], arguments: splice)
        c["insert_cross_reference"] = Case(parameters: ["reference_type"], arguments: merged(paragraph, [
            "reference_target": .string("x")]))
        c["insert_table_of_figures"] = Case(parameters: ["caption_label"], arguments: paragraph)
        c["insert_tab_stop"] = Case(parameters: ["alignment", "leader"], arguments: merged(paragraph, ["position": .int(720)]))
        c["add_row_to_table"] = Case(parameters: ["position"], arguments: merged(table, ["row_index": .int(0)]))
        c["add_column_to_table"] = Case(parameters: ["position"], arguments: merged(table, ["col_index": .int(0)]))
        let cell = merged(table, ["row": .int(0), "col": .int(0)])
        c["set_cell_width"] = Case(parameters: ["width_type"], arguments: merged(cell, ["width": .int(2000)]))
        c["set_row_height"] = Case(parameters: ["height_rule"], arguments: merged(table, [
            "row_index": .int(0), "height": .int(400)]))
        c["set_table_alignment"] = Case(parameters: ["alignment"], arguments: table)
        c["set_cell_vertical_alignment"] = Case(parameters: ["alignment"], arguments: cell)
        return c
    }()

    /// `tool.parameter` for everything this file exercises; the #240 trip-wire
    /// adds it to its own list, so a new `enum` has to be covered by one of
    /// the two files.
    static let coveredParameters: Set<String> = Set(cases.flatMap { tool, item in
        item.parameters.map { "\(tool).\($0)" }
    }).union(["create_numbering_definition.levels[].num_format"])

    // MARK: - Helpers

    private func textOf(_ r: CallTool.Result) -> String {
        guard let first = r.content.first, case .text(let t, _, _) = first else { return "" }
        return t
    }

    /// A session on a document with two paragraphs (the second holds a
    /// formula) and a 3×3 table.
    private func makeSession() async throws -> WordMCPServer {
        let server = await WordMCPServer()
        let doc = Value.string("e253")
        let setup: [(String, [String: Value])] = [
            ("create_document", ["doc_id": doc]),
            ("insert_paragraph", ["doc_id": doc, "text": .string("Hello world")]),
            ("insert_paragraph", ["doc_id": doc, "text": .string("Formula here")]),
            ("insert_equation", ["doc_id": doc, "latex": .string("x^2"), "paragraph_index": .int(1), "display_mode": .bool(false)]),
            ("insert_table", ["doc_id": doc, "rows": .int(3), "cols": .int(3)]),
        ]
        for (tool, arguments) in setup {
            let r = await server.invokeToolForTesting(name: tool, arguments: arguments)
            XCTAssertNotEqual(r.isError, true, "\(tool): \(textOf(r))")
        }
        return server
    }

    private func arguments(for tool: String, _ item: Case, _ parameter: String, _ value: Value) -> [String: Value] {
        var arguments = item.arguments
        arguments["doc_id"] = .string("e253")
        if tool == "create_style" { arguments["style_id"] = .string("S\(UUID().uuidString.prefix(8))") }
        if tool == "insert_floating_image" { arguments["path"] = .string(imagePath) }
        arguments[parameter] = value
        return arguments
    }

    private lazy var imagePath: String = {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("issue253-\(UUID().uuidString).png")
        try? Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")!
            .write(to: url)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url.path
    }()

    private func schemaProperties() async -> [String: [String: Value]] {
        let server = await WordMCPServer()
        var found: [String: [String: Value]] = [:]
        for tool in await server.toolsForTesting() {
            found[tool.name] = tool.inputSchema.objectValue?["properties"]?.objectValue ?? [:]
        }
        return found
    }

    // MARK: - Schema and handler agree

    /// Errors a valid value may still meet: the tool is not implemented, or
    /// this small document lacks what the tool edits.
    private static let unrelatedErrors = ["not implemented", "out_of_bounds", "not_found", "no theme part"]

    func testEveryDeclaredValueIsAcceptedByTheHandler() async throws {
        let schemas = await schemaProperties()
        for (tool, item) in Self.cases.sorted(by: { $0.key < $1.key }) {
            let server = try await makeSession()
            for parameter in item.parameters {
                let declared = schemas[tool]?[parameter]?.objectValue?["enum"]?.arrayValue ?? []
                XCTAssertFalse(declared.isEmpty, "\(tool).\(parameter) must declare enum")
                for value in declared {
                    let r = await server.invokeToolForTesting(
                        name: tool, arguments: arguments(for: tool, item, parameter, value))
                    let text = textOf(r)
                    let unrelated = Self.unrelatedErrors.contains { text.contains($0) }
                    XCTAssertTrue(r.isError != true || unrelated,
                                  "\(tool).\(parameter) = \(value) is declared but refused: \(text)")
                }
            }
        }
    }

    func testOtherValuesAndTypesAreRefusedByName() async throws {
        for (tool, item) in Self.cases.sorted(by: { $0.key < $1.key }) {
            let server = try await makeSession()
            for parameter in item.parameters {
                for value in [Value.string("no-such-value"), .int(5)] {
                    let r = await server.invokeToolForTesting(
                        name: tool, arguments: arguments(for: tool, item, parameter, value))
                    XCTAssertEqual(r.isError, true, "\(tool).\(parameter) = \(value) was accepted: \(textOf(r))")
                    XCTAssertTrue(textOf(r).contains(parameter),
                                  "\(tool).\(parameter): the error must name the parameter: \(textOf(r))")
                }
            }
        }
    }

    // MARK: - What the accepted values write

    private func documentXML(_ server: WordMCPServer) async throws -> String {
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("issue253-\(UUID().uuidString).docx")
        defer { try? FileManager.default.removeItem(at: out) }
        let saved = await server.invokeToolForTesting(
            name: "save_document", arguments: ["doc_id": .string("e253"), "path": .string(out.path)])
        XCTAssertNotEqual(saved.isError, true, textOf(saved))
        return String(decoding: try RawPartChannel.readAllParts(from: out)["word/document.xml"] ?? Data(), as: UTF8.self)
    }

    /// "none" is the documented way to ask for no border; it drew a single line.
    func testTableBorderStyleNoneWritesNoLine() async throws {
        let server = try await makeSession()
        let r = await server.invokeToolForTesting(name: "set_table_style", arguments: [
            "doc_id": .string("e253"), "table_index": .int(0), "border_style": .string("none")])
        XCTAssertNotEqual(r.isError, true, textOf(r))
        let xml = try await documentXML(server)
        XCTAssertTrue(xml.contains(#"<w:insideH w:val="nil""#), xml)
        XCTAssertFalse(xml.contains(#"<w:insideH w:val="single""#), xml)
    }

    /// The schema says `border_type`; the handler only read `type`.
    func testParagraphBorderReadsTheDeclaredParameter() async throws {
        for name in ["border_type", "type"] {
            let server = try await makeSession()
            let r = await server.invokeToolForTesting(name: "set_paragraph_border", arguments: [
                "doc_id": .string("e253"), "paragraph_index": .int(0), name: .string("double")])
            XCTAssertNotEqual(r.isError, true, textOf(r))
            let xml = try await documentXML(server)
            XCTAssertTrue(xml.contains(#"<w:top w:val="double""#), "\(name): \(xml)")
        }
    }

    /// The one `enum` inside an array item; an unknown format became "decimal".
    func testNumberingLevelFormats() async throws {
        let levels = await schemaProperties()["create_numbering_definition"]?["levels"]
        let format = levels?.objectValue?["items"]?.objectValue?["properties"]?.objectValue?["num_format"]
        let declared = format?.objectValue?["enum"]?.arrayValue ?? []
        XCTAssertFalse(declared.isEmpty)
        let server = try await makeSession()
        for value in declared + [.string("roman"), .int(5)] {
            let r = await server.invokeToolForTesting(name: "create_numbering_definition", arguments: [
                "doc_id": .string("e253"),
                "levels": .array([.object(["ilvl": .int(0), "num_format": value, "lvl_text": .string("%1.")])])])
            XCTAssertEqual(r.isError != true, declared.contains(value), "\(value): \(textOf(r))")
            XCTAssertTrue(r.isError != true || textOf(r).contains("num_format"), textOf(r))
        }
    }

    /// A name of the wrong type counted as absent, and the default is
    /// "everyone": a mistake must not widen who may edit.
    func testRestrictedRegionRefusesAnEditorOfAnotherType() async throws {
        let server = try await makeSession()
        let r = await server.invokeToolForTesting(name: "restrict_editing_region", arguments: [
            "doc_id": .string("e253"), "start_paragraph": .int(1), "end_paragraph": .int(1), "editor": .int(5)])
        XCTAssertEqual(r.isError, true, textOf(r))
        XCTAssertTrue(textOf(r).contains("'editor'"), textOf(r))
    }

    /// Keywords or any text with "#", so no `enum`; a misspelled keyword was
    /// read as "simple".
    func testPageNumberFormatRefusesAnUnknownKeyword() async throws {
        let server = try await makeSession()
        for (value, accepted) in [(Value.string("withDash"), true), (.string("第#頁"), true), (.string("roman"), false), (.int(5), false)] {
            let r = await server.invokeToolForTesting(name: "insert_page_number", arguments: [
                "doc_id": .string("e253"), "format": value])
            XCTAssertEqual(r.isError != true, accepted, "\(value): \(textOf(r))")
            XCTAssertTrue(accepted || textOf(r).contains("format"), textOf(r))
        }
    }

    // MARK: - Source scan

    /// Compared with fixed values, but not a closed set.
    private static let notClosed: Set<String> = [
        // Three keywords, or any format text containing "#".
        "insert_page_number.format",
    ]

    /// Finds, in each tool's handler, string arguments that go through the
    /// strict enum readers or into a `switch`, a `contains` check, a
    /// `rawValue:` initializer or `== "…"`, and wants an `enum` for each.
    /// Line-based, so a comparison inside a shared helper is not seen.
    func testFixedValueComparisonsAreDeclaredInTheSchema() async throws {
        let source = try String(
            contentsOf: URL(fileURLWithPath: #filePath)
                .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
                .appendingPathComponent("Sources/CheWordMCP/Server.swift"),
            encoding: .utf8)
        let schemas = await schemaProperties()

        var toolsByHandler: [String: [String]] = [:]
        for m in try matches(#"case "(\w+)":\s*return try await (?:self\.)?(\w+)\("#, in: source) {
            toolsByHandler[m[2], default: []].append(m[1])
        }
        XCTAssertGreaterThan(toolsByHandler.count, 200, "the dispatch pattern no longer matches")

        var compared: Set<String> = []
        for chunk in source.components(separatedBy: "\n    private func ").dropFirst() {
            let handler = String(chunk.prefix { $0 != "(" })
            guard let tools = toolsByHandler[handler] else { continue }
            var parameters = Set(try matches(#"StrictEnumString\(\s*args, "(\w+)""#, in: chunk).map { $0[1] })
            let reads = #"let (\w+) = [^\n]*(?:args\["(\w+)"\]\?\.stringValue|optionalStrictString\(args, "(\w+)"\))"#
            for read in try matches(reads, in: chunk) {
                let name = read[1]
                let comparison = #"switch \#(name)\b|\.contains\(\#(name)\b[^"\n]*\)|rawValue: \#(name)\b|\b\#(name)(?:\.lowercased\(\))? == ""#
                if try !matches(comparison, in: chunk).isEmpty {
                    parameters.insert(read[2].isEmpty ? read[3] : read[2])
                }
            }
            for tool in tools {
                for parameter in parameters where schemas[tool]?[parameter] != nil {
                    compared.insert("\(tool).\(parameter)")
                }
            }
        }
        XCTAssertGreaterThan(compared.count, 50, "the comparison patterns no longer match")

        let undeclared = compared.filter { path in
            let parts = path.split(separator: ".").map(String.init)
            return schemas[parts[0]]?[parts[1]]?.objectValue?["enum"] == nil
        }
        XCTAssertEqual(undeclared, Self.notClosed,
                       "declare the accepted values as enum, or list the parameter in notClosed with the reason")
    }

    /// Every match as its full text followed by its groups ("" when unmatched).
    private func matches(_ pattern: String, in text: String) throws -> [[String]] {
        let regex = try NSRegularExpression(pattern: pattern)
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { match in
            (0..<match.numberOfRanges).map { index in
                Range(match.range(at: index), in: text).map { String(text[$0]) } ?? ""
            }
        }
    }
}
