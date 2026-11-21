import XCTest
@testable import CheWordMCP

/// che-word-mcp#308 — the Direct Mode lists in the server instructions and in `README.md`
/// were written by hand and named 19 tools each (different ones), while 36 registered tools
/// take `source_path` without requiring `doc_id` (33 of them are Direct Mode tools; the
/// others are the closed list in `excludedTools`). These tests derive the Direct Mode set from the
/// registered schemas and compare both lists with it, so a tool added later cannot be left
/// out silently. They also pin the track-changes default the instructions state for
/// `open_document`.
///
/// Spec: capability `che-word-mcp-tool-count-docs` (docs/spectra/specs).
final class Issue308DirectModeListTests: XCTestCase {

    /// Tools whose schema takes `source_path` without `doc_id` but which are not Direct Mode
    /// reads (closed list, as in the requirement): the file-to-file tools, described in their
    /// own section of the instructions, and `list_custom_xml_parts`, a stub that returns `[]`
    /// without reading the document until it is implemented (#321).
    private static let excludedTools: Set<String> = ["classify_form", "apply_form", "list_custom_xml_parts"]

    private static var repoRoot: URL {
        var url = URL(fileURLWithPath: #filePath)
        while url.pathComponents.count > 1 {
            url = url.deletingLastPathComponent()
            if FileManager.default.fileExists(atPath: url.appendingPathComponent("Package.swift").path) {
                return url
            }
        }
        return URL(fileURLWithPath: #filePath)
    }

    /// Registered tools whose input schema has `source_path` and does not require `doc_id`,
    /// minus the closed list of exceptions (`excludedTools`).
    private func directModeTools() async -> Set<String> {
        let tools = await WordMCPServer().toolsForTesting()
        var names: Set<String> = []
        for tool in tools {
            let schema = tool.inputSchema.objectValue
            let properties = schema?["properties"]?.objectValue ?? [:]
            let required = schema?["required"]?.arrayValue?.compactMap(\.stringValue) ?? []
            guard properties["source_path"] != nil, !required.contains("doc_id") else { continue }
            names.insert(tool.name)
        }
        return names.subtracting(Self.excludedTools)
    }

    private static func backticked(in text: String) -> [String] {
        // Every backticked span, whatever its spelling: a misspelt entry such as
        // `list-images` must show up as an extra name, not be skipped (#308 round 2).
        let regex = try! NSRegularExpression(pattern: "`([^`\\n]+)`")
        let ns = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length))
            .map { ns.substring(with: $0.range(at: 1)) }
    }

    /// Lines from the first line starting with `prefix` up to (not including) the next
    /// level-2 heading.
    private static func section(of text: String, from prefix: String) throws -> String {
        let lines = text.components(separatedBy: "\n")
        let start = try XCTUnwrap(lines.firstIndex { $0.hasPrefix(prefix) }, "no line starts with \(prefix)")
        let end = lines[(start + 1)...].firstIndex { $0.hasPrefix("## ") } ?? lines.endIndex
        return lines[(start + 1)..<end].joined(separator: "\n")
    }

    private func assertListMatches(_ listed: [String], expected: Set<String>, where location: String,
                                   file: StaticString = #filePath, line: UInt = #line) {
        var seen: [String: Int] = [:]
        for name in listed { seen[name, default: 0] += 1 }
        let duplicates = seen.filter { $0.value > 1 }.keys.sorted()
        let missing = expected.subtracting(seen.keys).sorted()
        let extra = Set(seen.keys).subtracting(expected).sorted()
        XCTAssertEqual(duplicates, [], "\(location) names these tools more than once", file: file, line: line)
        XCTAssertEqual(missing, [], "\(location) is missing these Direct Mode tools", file: file, line: line)
        XCTAssertEqual(extra, [], "\(location) names tools that are not Direct Mode tools", file: file, line: line)
    }

    // MARK: - Requirement: Direct Mode lists match the tools usable with source_path alone

    // spec-example: che-word-mcp-tool-count-docs / Server instructions list every Direct Mode tool
    func testServerInstructionsListEveryDirectModeTool() async throws {
        let expected = await directModeTools()
        let listSection = try Self.section(of: WordMCPServer.serverInstructions, from: "## Direct Mode Tools")
        assertListMatches(Self.backticked(in: listSection), expected: expected,
                          where: "the server instructions' Direct Mode Tools section")
    }

    // spec-example: che-word-mcp-tool-count-docs / README.md lists every Direct Mode tool
    func testReadmeListsEveryDirectModeTool() async throws {
        let expected = await directModeTools()
        let readme = try String(contentsOf: Self.repoRoot.appendingPathComponent("README.md"), encoding: .utf8)
        let lines = readme.components(separatedBy: "\n")
        let countLine = try XCTUnwrap(lines.firstIndex { $0.hasPrefix("**") && $0.contains("tools support Direct Mode") },
                                      "README.md has no `**N tools support Direct Mode` line")
        // The whole line, so `**33.5 tools …**` or a stray word cannot pass as 33 (#308 round 2).
        let countRegex = try NSRegularExpression(pattern: "^\\*\\*([0-9]+) tools support Direct Mode:\\*\\*$")
        let line = lines[countLine]
        let match = countRegex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line))
        let stated = match.flatMap { Range($0.range(at: 1), in: line) }.flatMap { Int(line[$0]) }
        XCTAssertEqual(stated, expected.count, "README.md's count line is `\(line)`; it must read `**\(expected.count) tools support Direct Mode:**`")
        // The table directly under the count line: skip blank lines, then take the `|` rows.
        let table = lines[(countLine + 1)...].drop { $0.trimmingCharacters(in: .whitespaces).isEmpty }
            .prefix { $0.hasPrefix("|") }
        // It must render as a table: a header row, then a Markdown separator row (#308 round 2).
        let tableLines = Array(table)
        XCTAssertGreaterThanOrEqual(tableLines.count, 3, "README.md's Direct Mode table needs a header, a separator and rows")
        let separator = try NSRegularExpression(pattern: "^\\|(\\s*:?-{3,}:?\\s*\\|)+\\s*$")
        let second = tableLines.count > 1 ? tableLines[1] : ""
        XCTAssertNotNil(separator.firstMatch(in: second, range: NSRange(second.startIndex..., in: second)),
                        "the second line of README.md's Direct Mode table is `\(second)`, not a Markdown separator row")
        let rows = table.dropFirst(2)   // header and separator rows
        assertListMatches(rows.flatMap { Self.backticked(in: $0) }, expected: expected,
                          where: "README.md's Direct Mode table")
    }

    // MARK: - Requirement: Server instructions state the track-changes default of open_document

    // spec-example: che-word-mcp-tool-count-docs / Server instructions state when open_document turns track changes on
    func testServerInstructionsStateWhenOpenDocumentTurnsTrackChangesOn() throws {
        let instructions = WordMCPServer.serverInstructions
        XCTAssertFalse(instructions.contains("track changes enabled by default"),
                       "the instructions still say open_document enables track changes by default")
        let lines = instructions.components(separatedBy: "\n")
            .filter { $0.contains("`open_document` → get doc_id") }
        XCTAssertEqual(lines.count, 1, "exactly one Common Workflows line describes open_document")
        let line = try XCTUnwrap(lines.first)
        // The parameter's default is false, but a document whose settings
        // already turn track changes on keeps them on: open_document never
        // turns them off (verify round 1 of #308).
        XCTAssertTrue(line.contains("track changes are turned on only if you pass `track_changes: true`"), line)
        XCTAssertTrue(line.contains("a document that already has track changes on keeps them on"), line)
    }
}
