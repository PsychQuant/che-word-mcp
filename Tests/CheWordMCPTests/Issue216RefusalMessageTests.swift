import XCTest
import CheMCPKit
import OOXMLSwift
@testable import CheWordMCP

/// che-word-mcp#216 — most refusals (`throw ToolRefusal(…)`) had no test on their message,
/// so a refusal turned back into a returned string, or reworded, went unnoticed. Each row
/// below calls the real dispatch entry (`handleToolCall`) and checks the whole message and
/// `isError`. `RefusalIsErrorSweepTests` guards the shape of a refusal; this guards the sites.
///
/// To cover a new refusal, add a row to the table of its tool group.
///
/// Tested in files of their own: the image consistency gates, `export_image`, the form tools,
/// `insert_image_watermark`, `insert_tab_stop` and a `set_theme` value that is not XML.
///
/// Not tested, because no call reaches them today:
/// - `insert_paragraph`, `insert_image_from_path`, `insert_equation`: "table index … out of
///   range" (ooxml-swift 3.22.0 reports a missing table as a missing cell)
/// - `insert_equation`: "internal error — inline mode reached without paragraph_index"
/// - `wrap_caption_seq`: the checks repeated after the library's own
/// - `set_cell_width` "Invalid width_type" and `set_row_height` "Invalid height_rule": the enum
///   check before them refuses first, and its message is in the table
/// - `insert_tab_stop`: "not valid UTF-8", "no root element", "no <w:tabs> root element"
/// - `update_theme_color` "regex compile failed"; `apply_form` "沒有產生結果"
/// - `update_caption`, `update_equation`, `delete_equation`: "expected paragraph at …", whose
///   index comes from a scan of paragraphs only
final class Issue216RefusalMessageTests: XCTestCase {

    private struct Refusal {
        let tool: String
        let args: [String: Value]
        let message: String
        /// The message ends with text of the system (a regex error): check its start only.
        var startOnly = false
    }

    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("Issue216-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
    }

    private func text(_ r: CallTool.Result) -> String {
        guard let first = r.content.first, case .text(let t, _, _) = first else { return "" }
        return t
    }

    private func call(_ server: WordMCPServer, _ name: String, _ args: [String: Value]) async throws -> CallTool.Result {
        try await server.handleToolCall(CallTool.Parameters(name: name, arguments: args))
    }

    private func succeed(_ server: WordMCPServer, _ name: String, _ args: [String: Value]) async throws {
        let r = try await call(server, name, args)
        XCTAssertNotEqual(r.isError, true, "fixture: \(name) failed: \(text(r))")
    }

    /// Runs the rows against one server. `doc_id` is "d" unless a row gives its own. A refusal
    /// must not change the document, so the paragraphs are compared at the end.
    private func check(_ rows: [Refusal], on server: WordMCPServer,
                       file: StaticString = #filePath, line: UInt = #line) async throws {
        let before = text(try await call(server, "get_paragraphs", ["doc_id": .string("d")]))
        for row in rows {
            let args = ["doc_id": Value.string("d")].merging(row.args) { $1 }
            let r = try await call(server, row.tool, args)
            let got = text(r)
            XCTAssertEqual(r.isError, true, "\(row.tool) must refuse \(row.args): \(got)", file: file, line: line)
            if row.startOnly {
                XCTAssertTrue(got.hasPrefix("Error: " + row.message), "\(row.tool): \(got)", file: file, line: line)
            } else {
                XCTAssertEqual(got, "Error: " + row.message, row.tool, file: file, line: line)
            }
        }
        let after = text(try await call(server, "get_paragraphs", ["doc_id": .string("d")]))
        XCTAssertEqual(after, before, "a refused call changed the document", file: file, line: line)
    }

    /// A new document "d": one paragraph, and a table with one cell.
    private func server() async throws -> WordMCPServer {
        let server = await WordMCPServer()
        try await succeed(server, "create_document", ["doc_id": .string("d")])
        try await succeed(server, "insert_paragraph", ["doc_id": .string("d"), "text": .string("body")])
        try await succeed(server, "insert_table", ["doc_id": .string("d"), "rows": .int(1), "cols": .int(1)])
        return server
    }

    private func image() throws -> Value {
        let png = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
        let url = tempDir.appendingPathComponent("dot.png")
        try XCTUnwrap(Data(base64Encoded: png)).write(to: url)
        return .string(url.path)
    }

    // MARK: - insertion and anchors

    func testInsertionRefusals() async throws {
        let partialCell: Value = .object(["table_index": .int(0), "row": .int(0)])
        let partialCellText = "into_table_cell requires all three fields (table_index, row, col); got partial dict"
        let path = try image()
        let float: [String: Value] = ["path": path, "width": .int(914400), "height": .int(914400)]
        let wrap: [String: Value] = ["pattern": .string("(\\d+)"), "sequence_name": .string("Figure")]
        try await check([
            Refusal(tool: "insert_paragraph", args: ["text": .string("x"), "into_table_cell": partialCell],
                    message: "insert_paragraph: \(partialCellText)"),
            Refusal(tool: "insert_image_from_path", args: ["path": path, "into_table_cell": partialCell],
                    message: "insert_image_from_path: \(partialCellText)"),
            Refusal(tool: "insert_floating_image",
                    args: float.merging(["horizontal_position": .int(0), "horizontal_align": .string("left")]) { $1 },
                    message: "insert_floating_image: horizontal_position 與 horizontal_align 不可同時提供，請擇一"),
            Refusal(tool: "insert_floating_image",
                    args: float.merging(["vertical_position": .int(0), "vertical_align": .string("top")]) { $1 },
                    message: "insert_floating_image: vertical_position 與 vertical_align 不可同時提供，請擇一"),
            Refusal(tool: "insert_symbol", args: ["paragraph_index": .int(0), "char": .string("zz")],
                    message: "Invalid character code 'zz'. Use hexadecimal format (e.g., F020)."),
            Refusal(tool: "insert_caption", args: ["label": .string("Photo"), "paragraph_index": .int(0)],
                    message: "insert_caption: Invalid label 'Photo'. Valid options: Figure, Table, Equation, 圖, 表, 公式"),
            Refusal(tool: "insert_caption", args: ["label": .string("Figure")],
                    message: "insert_caption: at least one anchor required (paragraph_index / after_image_id / "
                        + "after_table_index / after_text / before_text). Specify exactly one."),
            Refusal(tool: "insert_caption", args: ["label": .string("Figure"), "paragraph_index": .int(99)],
                    message: "insert_caption: invalid paragraph index 99"),
            Refusal(tool: "insert_caption",
                    args: ["label": .string("Figure"), "paragraph_index": .int(99), "position": .string("above")],
                    message: "insert_caption: invalid paragraph index 99"),
            Refusal(tool: "wrap_caption_seq", args: wrap.merging(["pattern": .string("(")]) { $1 },
                    message: "wrap_caption_seq: pattern failed to compile: ", startOnly: true),
            Refusal(tool: "wrap_caption_seq", args: wrap.merging(["pattern": .string("(\\d)(\\d)")]) { $1 },
                    message: "wrap_caption_seq: pattern must contain exactly one capture group, got 2"),
            Refusal(tool: "wrap_caption_seq", args: wrap.merging(["insert_bookmark": .bool(true)]) { $1 },
                    message: "wrap_caption_seq: bookmark_template required when insert_bookmark is true"),
            Refusal(tool: "wrap_caption_seq", args: wrap.merging(["format": .string("GREEK")]) { $1 },
                    message: "wrap_caption_seq: format 'GREEK' not recognized. Valid: ARABIC / ROMAN / ALPHABETIC."),
            Refusal(tool: "wrap_caption_seq", args: wrap.merging(["scope": .string("page")]) { $1 },
                    message: "wrap_caption_seq: scope 'page' not recognized. Valid: body / all."),
            Refusal(tool: "wrap_caption_seq", args: wrap.merging(["scope": .string("all")]) { $1 },
                    message: "wrap_caption_seq: scope_not_implemented: all (Phase 1 ships .body only; .all lands in v3.17.x)"),
            Refusal(tool: "wrap_caption_seq",
                    args: wrap.merging(["insert_bookmark": .bool(true), "bookmark_template": .string("fig")]) { $1 },
                    message: "wrap_caption_seq: bookmark_template must contain literal '${number}' placeholder, got 'fig'"),
        ], on: server())
    }

    /// The anchor refusals the four insertion tools share, with each tool's own name in front.
    func testAnchorRefusals() async throws {
        let path = try image()
        let tools: [(name: String, args: [String: Value])] = [
            ("insert_paragraph", ["text": .string("x")]),
            ("insert_image_from_path", ["path": path]),
            ("insert_equation", ["latex": .string("x")]),
            ("insert_caption", ["label": .string("Figure")]),
        ]
        func cell(_ table: Int, _ row: Int) -> Value {
            .object(["table_index": .int(table), "row": .int(row), "col": .int(0)])
        }
        var rows: [Refusal] = []
        for (name, args) in tools {
            func refusal(_ anchors: [String: Value], _ message: String) {
                rows.append(Refusal(tool: name, args: args.merging(anchors) { $1 }, message: "\(name): \(message)"))
            }
            refusal(["after_text": .string("body"), "before_text": .string("body")],
                    "received conflicting anchors: after_text + before_text. Specify exactly one.")
            refusal(["after_text": .string("body"), "text_instance": .int(0)], "text_instance must be ≥ 1, got 0.")
            if name == "insert_caption" {
                refusal(["after_image_id": .string("rId99")], "image with id 'rId99' not found")
                refusal(["after_table_index": .int(9)], "table index 9 out of range")
            } else {
                refusal(["after_image_id": .string("rId99")], "image rId 'rId99' not found")
                // The library reports a table that does not exist as a cell that does not.
                refusal(["into_table_cell": cell(9, 0)], "table[9] cell (row: 0, col: 0) out of range")
                refusal(["into_table_cell": cell(0, 9)], "table[0] cell (row: 9, col: 0) out of range")
            }
        }
        rows.append(Refusal(tool: "insert_equation", args: ["latex": .string("x"), "paragraph_index": .int(99)],
                            message: "insert_equation: paragraph_index 99 out of range"))
        try await check(rows, on: server())
    }

    // MARK: - equations

    func testEquationRefusals() async throws {
        func equation(_ args: [String: Value], _ message: String) -> Refusal {
            Refusal(tool: "insert_equation", args: args, message: "insert_equation: " + message)
        }
        let latex: [String: Value] = ["latex": .string("x")]
        let run: Value = .object(["type": .string("run"), "text": .string("x")])
        try await check([
            equation(["components": run, "latex": .string("x")],
                     "pass either 'components' (JSON tree) OR 'latex' (LaTeX subset), not both "
                        + "(received components: <object>, latex: \"x\")"),
            equation(["components": .int(5)], "components must be a JSON object (received 5)"),
            equation(["components": .object(["type": .string("matrix")])],
                     "unknown math component type 'matrix'. Supported: run, fraction, radical, subSuperScript, nary."),
            equation(["components": .object(["type": .string("run")])],
                     "math component 'run' missing required field 'text'"),
            equation(["components": .object([:])], "invalid components structure: missing 'type' discriminator"),
            equation(["latex": .int(5)], "latex must be a string (received 5)"),
            equation(["latex": .string("")], "empty LaTeX input."),
            equation([:], "either 'components' (JSON tree) or 'latex' (LaTeX subset) argument required"),
            equation(latex.merging(["display_mode": .string("yes")]) { $1 },
                     "display_mode must be a boolean true/false, not a string or other JSON type (received \"yes\")"),
            equation(latex.merging(["display_mode": .bool(false), "after_text": .string("body")]) { $1 },
                     "anchor parameters (after_text / before_text / after_image_id / into_table_cell) only supported when "
                        + "display_mode=true (inline equations append to an existing paragraph; use paragraph_index instead)"),
            equation(latex.merging(["display_mode": .bool(false)]) { $1 },
                     "inline mode (display_mode=false) requires paragraph_index anchor "
                        + "(inline equations append OMML run to existing paragraph)"),
            equation(latex.merging(["into_table_cell": .object(["table_index": .int(0)])]) { $1 },
                     "into_table_cell requires all three fields (table_index, row, col); got partial dict"),
            equation(["latex": .string("\\nosuchcommand")],
                     "unrecognized LaTeX token '\\nosuchcommand'. Use `components:` argument for full MathComponent control."),
            Refusal(tool: "insert_equation", args: ["latex": .string("\\frac{a")],
                    message: "insert_equation: malformed LaTeX: ", startOnly: true),
        ], on: server())
    }

    func testSpliceRefusals() async throws {
        let server = try await server()
        try await succeed(server, "insert_equation", ["doc_id": .string("d"), "latex": .string("x")])
        // Paragraph 0 is "body" without an equation; the equation stands in the last paragraph.
        let paragraphs = text(try await call(server, "get_paragraphs", ["doc_id": .string("d")]))
        let count = paragraphs.components(separatedBy: "\n").filter { $0.hasPrefix("[") }.count
        let base: [String: Value] = ["source_doc_id": .string("d"), "source_paragraph_index": .int(count - 1),
                                     "target_paragraph_index": .int(0)]
        func splice(_ args: [String: Value], _ message: String) -> Refusal {
            Refusal(tool: "splice_omath_from_source", args: base.merging(args) { $1 },
                    message: "splice_omath_from_source: " + message)
        }
        func spliceAll(_ args: [String: Value], _ message: String) -> Refusal {
            Refusal(tool: "splice_paragraph_omath_from_source", args: base.merging(args) { $1 },
                    message: "splice_paragraph_omath_from_source: " + message)
        }
        try await check([
            splice(["position": .string("atEnd"), "instance": .int(0)], "instance must be ≥ 1, got 0"),
            splice(["position": .string("afterText")], "position='afterText' requires non-empty 'anchor' argument"),
            splice(["position": .string("beforeText")], "position='beforeText' requires non-empty 'anchor' argument"),
            splice(["position": .string("middle")],
                   "position must be one of 'atStart' / 'atEnd' / 'afterText' / 'beforeText', got 'middle'"),
            splice(["position": .string("atEnd"), "source_paragraph_index": .int(0)],
                   "source paragraph contains no OMath blocks"),
            splice(["position": .string("atEnd"), "omath_index": .int(7)],
                   "omath_index 7 out of range (source has 1 OMath block)"),
            splice(["position": .string("atEnd"), "target_paragraph_index": .int(99)],
                   "target_paragraph_index 99 out of range"),
            splice(["position": .string("afterText"), "anchor": .string("nowhere")],
                   "anchor 'nowhere' not found in target paragraph (instance 1)"),
            spliceAll(["target_paragraph_index": .int(99)],
                      "target_paragraph_index 99 out of range (document has \(count) body paragraph(s))"),
            spliceAll(["source_paragraph_index": .int(0)], "source paragraph has no OMath block to splice"),
        ], on: server)
    }

    // MARK: - text, tables and properties

    func testTextAndTableRefusals() async throws {
        let cell: [String: Value] = ["table_index": .int(0), "row": .int(0), "col": .int(0), "width": .int(1000)]
        try await check([
            Refusal(tool: "replace_text", args: ["find": .string("("), "replace": .string("x"), "regex": .bool(true)],
                    message: "invalid regex pattern '('"),
            Refusal(tool: "update_caption", args: ["index": .int(0)],
                    message: "must provide new_caption_text or new_label (or both)"),
            Refusal(tool: "set_table_style", args: ["table_index": .int(0)],
                    message: "set_table_style: no style properties given (need border_style, or cell_row+cell_col+shading_color)"),
            Refusal(tool: "delete_row_from_table", args: ["table_index": .int(0), "row_index": .int(0)],
                    message: "delete_row_from_table: row 0 is the only row of table 0; use delete_table to remove the table"),
            Refusal(tool: "delete_column_from_table", args: ["table_index": .int(0), "col_index": .int(0)],
                    message: "delete_column_from_table: row 0 of table 0 has only one cell (a merged cell counts as one) "
                        + "and cannot be left without any; use delete_table to remove the whole table"),
            Refusal(tool: "set_cell_width", args: cell.merging(["width_type": .string("cm")]) { $1 },
                    message: "Invalid parameter 'width_type': 必須是 dxa/pct/auto 之一，不接受 'cm'"),
            Refusal(tool: "set_row_height",
                    args: ["table_index": .int(0), "row_index": .int(0), "height": .int(400), "height_rule": .string("min")],
                    message: "Invalid parameter 'height_rule': 必須是 auto/atLeast/exact 之一，不接受 'min'"),
            Refusal(tool: "set_outline_level", args: ["paragraph_index": .int(0), "level": .int(10)],
                    message: "Outline level must be between 0 (body text) and 9"),
            Refusal(tool: "protect_document", args: ["protection_type": .string("locked")],
                    message: "Invalid protection type: protection_type must be one of readOnly, comments, trackedChanges, forms, "
                        + "got 'locked'"),
            Refusal(tool: "compare_documents", args: ["doc_id_a": .string("d"), "doc_id_b": .string("d")],
                    message: "doc_id_a and doc_id_b must be different documents."),
            Refusal(tool: "create_numbering_definition", args: ["levels": .array([])],
                    message: "create_numbering_definition: invalid 'levels' — ", startOnly: true),
        ], on: server())
    }

    func testEstimateRefusals() async throws {
        let server = try await server()
        try await succeed(server, "create_document", ["doc_id": .string("empty")])
        func estimate(_ args: [String: Value], _ message: String) -> Refusal {
            Refusal(tool: "estimate_paragraph_for_page", args: ["page": .int(1)].merging(args) { $1 },
                    message: "estimate_paragraph_for_page: " + message)
        }
        try await check([
            estimate(["page": .int(0)], "page must be 1..100000, got 0"),
            estimate(["chars_per_page": .int(0)], "chars_per_page must be 1..200000, got 0"),
            estimate(["context_paragraphs": .int(1025)], "context_paragraphs must be 0..1024, got 1025"),
            estimate(["doc_id": .string("empty")], "document has no paragraphs to estimate against (empty_document)"),
        ], on: server)
    }

    func testThingsThatAreNotInTheDocument() async throws {
        let header: [String: Value] = ["header_id": .string("rId99")]
        let footer: [String: Value] = ["footer_id": .string("rId99")]
        let person: [String: Value] = ["person_id": .string("Nobody")]
        try await check([
            Refusal(tool: "get_header", args: header, message: "header not found: rId99"),
            Refusal(tool: "delete_header", args: header, message: "header not found: rId99"),
            Refusal(tool: "get_watermark", args: header, message: "header not found: rId99"),
            Refusal(tool: "get_footer", args: footer, message: "footer not found: rId99"),
            Refusal(tool: "delete_footer", args: footer, message: "footer not found: rId99"),
            Refusal(tool: "get_comment_thread", args: ["root_comment_id": .int(99)], message: "root_comment_id not found: 99"),
            Refusal(tool: "update_person", args: person, message: "person_id not found: Nobody"),
            Refusal(tool: "delete_person", args: person, message: "person_id not found: Nobody"),
            Refusal(tool: "get_endnote", args: ["endnote_id": .int(99)], message: "endnote not found: 99"),
            Refusal(tool: "get_footnote", args: ["footnote_id": .int(99)], message: "footnote not found: 99"),
            Refusal(tool: "update_footnote", args: ["footnote_id": .int(99), "text": .string("x")],
                    message: "footnote not found: 99"),
            Refusal(tool: "get_web_settings", args: [:], message: "no webSettings part"),
            Refusal(tool: "get_theme", args: [:], message: "no theme part"),
            Refusal(tool: "update_theme_fonts", args: [:], message: "no theme part"),
            Refusal(tool: "update_theme_color", args: ["slot": .string("accent1"), "hex": .string("FF0000")],
                    message: "no theme part"),
            Refusal(tool: "update_theme_color", args: ["slot": .string("accent9"), "hex": .string("FF0000")],
                    message: "unknown slot 'accent9'. Allowed: accent1, accent2, accent3, accent4, accent5, accent6, "
                        + "hyperlink, followedHyperlink, dk1, lt1, dk2, lt2"),
            Refusal(tool: "update_theme_color", args: ["slot": .string("accent1"), "hex": .string("red")],
                    message: "hex must be 6 hexadecimal characters (got 'red')"),
            Refusal(tool: "set_theme", args: ["full_xml": .string("<a/>")],
                    message: "full_xml must contain <a:theme> root element"),
        ], on: server())
    }

    // MARK: - tracked changes

    func testTrackedChangeRefusals() async throws {
        let server = await WordMCPServer()
        try await succeed(server, "create_document", ["doc_id": .string("d"), "track_changes": .bool(true)])
        try await succeed(server, "insert_paragraph", ["doc_id": .string("d"), "text": .string("body")])
        func delete(_ start: Int, _ end: Int, _ message: String) -> Refusal {
            Refusal(tool: "delete_text_as_revision",
                    args: ["paragraph_index": .int(0), "start": .int(start), "end": .int(end)],
                    message: "delete_text_as_revision: " + message)
        }
        try await check([
            delete(-1, 2, "start must be >= 0, got start=-1"),
            delete(3, 2, "start must be <= end (end=2), got start=3"),
            delete(0, 99, "end must be <= paragraph length 4, got end=99"),
            Refusal(tool: "insert_paragraph", args: ["text": .string("x"), "author": .string("A\u{1}")],
                    message: "insert_paragraph: author contains U+0001, which XML 1.0 cannot store; nothing was changed"),
            Refusal(tool: "insert_paragraph", args: ["text": .string("x"), "date": .string("yesterday")],
                    message: "insert_paragraph: date 'yesterday' must have the form 2026-10-01T00:00:00Z "
                        + "(with a time zone, without fractional seconds)"),
            Refusal(tool: "enable_track_changes", args: ["author": .string("A\u{1}")],
                    message: "enable_track_changes: author contains U+0001, which XML 1.0 cannot store; nothing was changed"),
        ], on: server)
    }

    // MARK: - session

    func testSessionRefusalsWithoutASourcePath() async throws {
        try await check([
            Refusal(tool: "close_document", args: [:], message: """
                E_DIRTY_DOC — document 'd' has uncommitted changes.
                Choose one:
                  - call save_document first to persist your edits, then close_document
                  - pass discard_changes: true to release without saving
                  - use finalize_document for save+close in one step
                """),
            Refusal(tool: "recover_from_autosave", args: [:],
                    message: "E_NO_AUTOSAVE — document 'd' has no known source path."),
            Refusal(tool: "revert_to_disk", args: [:], message: "document 'd' has no known source path to revert from"),
            Refusal(tool: "reload_from_disk", args: ["force": .bool(true)],
                    message: "document 'd' has no known source path to reload from"),
        ], on: server())
    }

    func testSessionRefusalsOfAnOpenedFile() async throws {
        let path = tempDir.appendingPathComponent("file.docx").path
        let id: [String: Value] = ["doc_id": .string("d")]
        let author = try await server()
        try await succeed(author, "save_document", id.merging(["path": .string(path)]) { $1 })

        let server = await WordMCPServer()
        try await succeed(server, "open_document", id.merging(["path": .string(path)]) { $1 })
        try await check([
            Refusal(tool: "recover_from_autosave", args: [:],
                    message: "E_NO_AUTOSAVE — no autosave file at '\(path).autosave.docx'."),
        ], on: server)
        try await succeed(server, "checkpoint", id)
        try await succeed(server, "insert_paragraph", id.merging(["text": .string("unsaved")]) { $1 })
        try await check([
            Refusal(tool: "recover_from_autosave", args: [:], message: """
                E_DIRTY_DOC — document 'd' has uncommitted changes.
                Choose one:
                  - call save_document first to persist current edits, then recover_from_autosave
                  - pass discard_changes: true to overwrite in-memory state with autosave bytes
                  - use finalize_document to save+close before recovering
                """),
            Refusal(tool: "reload_from_disk", args: [:], message: """
                document 'd' has uncommitted changes. Your in-memory edits would be lost.
                Options:
                  - call save_document first to persist your edits, then retry reload_from_disk
                  - pass force: true to discard your edits and reload from disk
                """),
        ], on: server)
    }
}
