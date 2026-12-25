import XCTest
@testable import CheWordMCP

/// che-word-mcp#312 — wording that said something the server does not do. The mode table of
/// the server instructions called Direct Mode "read-only" and described its tools as those
/// that take `source_path`, although `export_markdown` and `export_script` write files and
/// some tools that take `source_path` are not Direct Mode tools. The description of
/// `replace_content_control_content` called its four deny checks a whitelist.
///
/// Spec: capabilities `che-word-mcp-tool-count-docs` and `che-word-mcp-insertion-tools`
/// (docs/spectra/specs).
final class Issue312DocAccuracyTests: XCTestCase {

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

    /// The rows of the first Markdown table after `heading` in `text`, each split into
    /// trimmed cells (the leading and trailing `|` are dropped).
    static func firstTable(after heading: String, in text: String) -> [[String]] {
        let lines = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        guard let start = lines.firstIndex(of: heading) else { return [] }
        let rest = lines[(start + 1)...].drop { !$0.hasPrefix("|") }
        return rest.prefix { $0.hasPrefix("|") }.map { row in
            var cells = row.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
            if cells.first == "" { cells.removeFirst() }
            if cells.last == "" { cells.removeLast() }
            return cells
        }
    }

    // MARK: - Requirement: Direct Mode is not described as read-only

    // spec-example: che-word-mcp-tool-count-docs / Direct Mode row of the server instructions
    func testDirectModeRowOfTheServerInstructions() throws {
        let table = Self.firstTable(after: "## Two Modes of Operation", in: WordMCPServer.serverInstructions)
        let rows = table.filter { $0.first == "**Direct Mode**" }
        XCTAssertEqual(rows.count, 1, "the mode table must have exactly one Direct Mode row, found \(rows)")
        let row = try XCTUnwrap(rows.first)
        let joined = row.joined(separator: " | ")
        XCTAssertTrue((row.last ?? "").contains("Direct Mode Tools"),
                      "the last cell must name the Direct Mode Tools section: \(joined)")
        XCTAssertFalse(joined.lowercased().contains("tools that take"),
                       "the row describes Direct Mode tools as those that take a parameter: \(joined)")
        XCTAssertFalse(joined.lowercased().contains("read-only"),
                       "the row calls Direct Mode read-only: \(joined)")
    }

    // spec-example: che-word-mcp-tool-count-docs / Lines that name Direct Mode
    func testLinesThatNameDirectMode() throws {
        var texts = [("the server instructions", WordMCPServer.serverInstructions)]
        for file in ["README.md", "README_zh-TW.md"] {
            texts.append((file, try String(contentsOf: Self.repoRoot.appendingPathComponent(file), encoding: .utf8)))
        }
        for (file, text) in texts {
            let lines = text.components(separatedBy: "\n").filter { $0.contains("Direct Mode") }
            XCTAssertFalse(lines.isEmpty, "\(file) has no line that names Direct Mode")
            for line in lines {
                XCTAssertFalse(line.lowercased().contains("read-only") || line.contains("唯讀"),
                               "\(file) calls Direct Mode read-only: \(line)")
            }
        }
    }

    // MARK: - Requirement: replace_content_control_content replaces rich-text SDT content

    // spec-example: che-word-mcp-insertion-tools / Description of replace_content_control_content
    func testDescriptionOfReplaceContentControlContent() async throws {
        let tools = await WordMCPServer().toolsForTesting()
        let tool = try XCTUnwrap(tools.first { $0.name == "replace_content_control_content" })
        let description = tool.description ?? ""
        XCTAssertTrue(description.contains("禁止清單"), "the description does not name the deny list: \(description)")
        for word in ["白名單", "whitelist", "allowlist"] {
            XCTAssertFalse(description.lowercased().contains(word),
                           "the description calls the check `\(word)`: \(description)")
        }
    }
}
