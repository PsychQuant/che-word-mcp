import XCTest
@testable import CheWordMCP

/// The blanks GFM knows inside a line: a line of other spaces (U+00A0) is not a blank line.
private let spaceAndTab = CharacterSet(charactersIn: " \t")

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

    /// The Direct Mode tools whose schema has a parameter, other than `source_path`, that names
    /// a place to write to. The parameter is recognised by its name, one of the words below;
    /// an output parameter named in another way is not seen.
    private func directModeToolsWithAnOutputPath() async -> Set<String> {
        let pathWords: Set<Substring> = ["path", "dir", "directory", "folder", "file", "output", "destination"]
        let directMode = await directModeTools()
        var names: Set<String> = []
        for tool in await WordMCPServer().toolsForTesting() where directMode.contains(tool.name) {
            let properties = tool.inputSchema.objectValue?["properties"]?.objectValue ?? [:]
            for key in properties.keys where key != "source_path" {
                if !pathWords.isDisjoint(with: key.split(separator: "_")) { names.insert(tool.name) }
            }
        }
        return names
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

    // MARK: - Requirement: Direct Mode lists match the tools using source_path instead of doc_id

    // spec-example: che-word-mcp-tool-count-docs / Server instructions list every Direct Mode tool
    func testServerInstructionsListEveryDirectModeTool() async throws {
        let expected = await directModeTools()
        let listSection = try Self.section(of: WordMCPServer.serverInstructions, from: "## Direct Mode Tools")
        assertListMatches(Self.backticked(in: listSection), expected: expected,
                          where: "the server instructions' Direct Mode Tools section")
    }

    /// #337: the server instructions and `README.md` name the Direct Mode tools that also write
    /// to disk and say that the others only read. A new Direct Mode tool with an output path
    /// makes that sentence wrong.
    func testOnlyTheNamedDirectModeToolsTakeAnOutputPath() async throws {
        let writers = await directModeToolsWithAnOutputPath()
        XCTAssertEqual(writers, ["export_markdown", "export_script"])
        let readme = try String(contentsOf: Self.repoRoot.appendingPathComponent("README.md"), encoding: .utf8)
        for (file, text) in [("the server instructions", WordMCPServer.serverInstructions), ("README.md", readme)] {
            let sentences = text.components(separatedBy: "\n")
                .filter { $0.contains("The other Direct Mode tools only read.") }
            XCTAssertEqual(sentences.count, 1, "\(file) must say once that the other Direct Mode tools only read")
            for name in writers {
                XCTAssertTrue(sentences.first?.contains("`\(name)` writes") == true,
                              "\(file) does not say that \(name) writes a file")
            }
        }
    }

    /// What the README check finds in `readme`: the number stated on the
    /// `**N tools support Direct Mode:**` line, the tools collected from the table under it,
    /// and the problems found (an empty list means the format is right).
    static func checkDirectModeTable(in readme: String) -> (stated: Int?, tools: [String], problems: [String]) {
        var problems: [String] = []
        let lines = Self.lines(of: readme)
        // A count line begins with `**<digits> tools support Direct Mode:**`; that it holds
        // nothing else is checked below, so that a line with a character after it is named.
        // Other lines may use the same words: prose, or a bold remark (#311).
        let phraseLines = lines.indices.filter { lines[$0].contains("tools support Direct Mode") }
        let countLines = phraseLines.filter {
            lines[$0].range(of: "^\\*\\*[0-9]+ tools support Direct Mode:\\*\\*", options: .regularExpression) != nil
        }
        // With more than one count line the check cannot tell which states the count, so it
        // reports that and nothing else: a table looked for under the wrong line would only
        // add problems that are not there (#311).
        if countLines.count > 1 {
            return (nil, [], ["\(countLines.count) lines begin with `**N tools support Direct Mode:**`; exactly one line states the count"])
        }
        guard let countLine = countLines.first else {
            // No count line: name the bold line that comes closest, if there is one, so that
            // `**33.5 tools …**` is reported as written (#308 round 2). The line directly above
            // the table comes first if it names Direct Mode: a remark elsewhere may use the words of
            // the count line when the count line itself is misspelt (#339).
            // Whether that line kept its `**` does not matter: losing them is a way to misspell it.
            let header = lines.firstIndex { Self.cells(of: $0) == ["Category", "Tools"] } ?? lines.startIndex
            let aboveTable = lines[..<header].lastIndex { !$0.trimmingCharacters(in: spaceAndTab).isEmpty }
                .flatMap { index -> Int? in
                    let line = lines[index]
                    return !line.hasPrefix("#") && line.lowercased().contains("direct mode") ? index : nil
                }
            if let near = aboveTable ?? phraseLines.first(where: { lines[$0].hasPrefix("**") }) {
                return (nil, [], ["the count line is `\(lines[near])`, not `**N tools support Direct Mode:**`"])
            }
            return (nil, [], ["README.md has no `**N tools support Direct Mode:**` line"])
        }
        // A reader must see the count line: not inside a fenced code block, not inside an
        // HTML comment that the lines before it left open (#311).
        switch Self.openConstruct(after: lines[..<countLine]) {
        case .fence: problems.append("the count line stands inside a fenced code block")
        case .comment: problems.append("the count line stands inside an HTML comment")
        case nil: break
        }
        // No leading zero, so `033` cannot pass as 33 (#311).
        let countRegex = try! NSRegularExpression(pattern: "^\\*\\*([1-9][0-9]*|0) tools support Direct Mode:\\*\\*\\z")
        let line = lines[countLine]
        let match = countRegex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line))
        let stated = match.flatMap { Range($0.range(at: 1), in: line) }.flatMap { Int(line[$0]) }
        if stated == nil { problems.append("the count line is `\(line)`, not `**N tools support Direct Mode:**`") }
        // The table directly under the count line: skip blank lines, then take the rows. A row
        // may be indented by up to three spaces, as GFM allows; four or more make the line
        // code, which is not a row (#311).
        let rest = lines[(countLine + 1)...].drop { $0.trimmingCharacters(in: spaceAndTab).isEmpty }
        let table = Array(rest.prefix { line in
            let indent = line.prefix { $0 == " " }.count
            return indent <= 3 && line.dropFirst(indent).hasPrefix("|")
        })
        // The table ends at a blank line or the end of the file: GFM reads a line of text directly
        // under the last row as another row, which this check would not see (#308 round 3). Every
        // other line there is refused too, so that this check need not know what ends a table.
        if !table.isEmpty, let after = rest.dropFirst(table.count).first,
           !after.trimmingCharacters(in: spaceAndTab).isEmpty {
            problems.append("the line `\(after)` directly under the Direct Mode table must be a blank line")
        }
        // It must render as the two-column table the requirement states: a header row
        // `| Category | Tools |`, a separator row, then the category rows, every row with
        // exactly two cells; tools come from the `Tools` cell only (#308 round 2).
        if table.count < 3 { problems.append("the Direct Mode table needs a header, a separator and rows") }
        var tools: [String] = []
        var categories: Set<String> = []
        for (n, row) in table.enumerated() {
            // A tool named inside an HTML comment is not shown to the reader (#311).
            if row.contains("<!--") {
                problems.append("the row `\(row)` of the Direct Mode table contains an HTML comment")
                continue
            }
            guard let cells = Self.cells(of: row), cells.count == 2 else {
                problems.append("the row `\(row)` of the Direct Mode table does not have two cells")
                continue
            }
            switch n {
            case 0:
                if cells != ["Category", "Tools"] { problems.append("the header row is `\(row)`, not `| Category | Tools |`") }
            case 1:
                if !cells.allSatisfy({ $0.range(of: "^:?-+:?\\z", options: .regularExpression) != nil }) {
                    problems.append("the second row `\(row)` of the Direct Mode table is not a Markdown separator row")
                }
            default:
                if cells[0].isEmpty {
                    problems.append("the row `\(row)` of the Direct Mode table has an empty category")
                } else if !categories.insert(cells[0]).inserted {
                    problems.append("the category `\(cells[0])` is named more than once in the Direct Mode table")
                }
                tools += Self.backticked(in: cells[1])
            }
        }
        return (stated, tools, problems)
    }

    /// The lines of a Markdown document whose line ends are LF or CRLF.
    static func lines(of markdown: String) -> [String] {
        markdown.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
    }

    enum OpenConstruct: Equatable { case fence, comment }

    /// What `lines` leave open at their end, as the requirement defines the two constructs.
    /// A fenced code block opens at a line that, after at most three spaces, starts with three
    /// or more backticks (and has no other backtick) or three or more tildes; it closes at a
    /// line that, after at most three spaces, has at least as many of the same character and
    /// nothing else but spaces or tabs. Outside such a block a line is read from left to
    /// right: a code span runs from a run of backticks to the next run of the same length, and
    /// an HTML comment runs from a `<!--` outside a code span to the next `-->`.
    static func openConstruct(after lines: ArraySlice<String>) -> OpenConstruct? {
        var fence: (character: Character, length: Int)?
        var inComment = false
        for line in lines {
            let body = line.drop { $0 == " " }
            let indent = line.count - body.count
            if let open = fence {
                let run = body.prefix { $0 == open.character }.count
                if indent <= 3, run >= open.length,
                   body.dropFirst(run).allSatisfy({ $0 == " " || $0 == "\t" }) {
                    fence = nil
                }
                continue
            }
            var rest = line
            if inComment {
                guard let close = rest.range(of: "-->") else { continue }
                inComment = false
                rest = String(rest[close.upperBound...])
            } else if indent <= 3, let first = body.first, first == "`" || first == "~" {
                let run = body.prefix { $0 == first }.count
                if run >= 3, first == "~" || !body.dropFirst(run).contains("`") {
                    fence = (first, run)
                    continue
                }
            }
            inComment = leavesCommentOpen(rest)
        }
        if fence != nil { return .fence }
        return inComment ? .comment : nil
    }

    /// Whether `text`, read from left to right outside a comment, ends inside an HTML comment.
    private static func leavesCommentOpen(_ text: String) -> Bool {
        let characters = Array(text)
        func runLength(at index: Int) -> Int {
            var length = 0
            while index + length < characters.count, characters[index + length] == "`" { length += 1 }
            return length
        }
        var index = 0
        while index < characters.count {
            if characters[index] == "`" {
                // A code span closes at the next run of exactly as many backticks; without
                // one, these backticks are plain text.
                let length = runLength(at: index)
                var next = index + length
                var close: Int?
                while next < characters.count, close == nil {
                    if characters[next] == "`" {
                        let other = runLength(at: next)
                        if other == length { close = next + other }
                        next += other
                    } else {
                        next += 1
                    }
                }
                index = close ?? (index + length)
            } else if index + 3 < characters.count, String(characters[index...(index + 3)]) == "<!--" {
                var next = index + 4
                var close: Int?
                while next + 2 < characters.count, close == nil {
                    if String(characters[next...(next + 2)]) == "-->" { close = next + 3 }
                    next += 1
                }
                guard let end = close else { return true }
                index = end
            } else {
                index += 1
            }
        }
        return false
    }

    /// The cells of a Markdown table row `| a | b |`, trimmed; nil when the row does not start
    /// and end with `|`.
    private static func cells(of row: String) -> [String]? {
        let trimmed = row.trimmingCharacters(in: spaceAndTab)
        guard trimmed.count >= 2, trimmed.hasPrefix("|"), trimmed.hasSuffix("|"), !trimmed.hasSuffix("\\|") else {
            return nil
        }
        // A `|` directly after a `\` is part of its cell (#311).
        var cells: [String] = []
        var cell = ""
        var escaped = false
        for character in trimmed.dropFirst() {
            if character == "|", !escaped {
                cells.append(cell.trimmingCharacters(in: spaceAndTab))
                cell = ""
            } else {
                cell.append(character)
            }
            escaped = character == "\\"
        }
        return cells
    }

    // spec-example: che-word-mcp-tool-count-docs / README.md lists every Direct Mode tool
    func testReadmeListsEveryDirectModeTool() async throws {
        let expected = await directModeTools()
        let readme = try String(contentsOf: Self.repoRoot.appendingPathComponent("README.md"), encoding: .utf8)
        let result = Self.checkDirectModeTable(in: readme)
        XCTAssertEqual(result.problems, [], "README.md's Direct Mode count line or table")
        XCTAssertEqual(result.stated, expected.count, "README.md's count line must read `**\(expected.count) tools support Direct Mode:**`")
        assertListMatches(result.tools, expected: expected, where: "README.md's Direct Mode table")
    }

    // spec-example: che-word-mcp-tool-count-docs / Separator row with one cell
    func testReadmeCheckReportsARowWithoutTwoCells() {
        let readme = ["**1 tools support Direct Mode:**", "", "| Category | Tools |", "| --- |",
                      "| Read content | `get_text` |"].joined(separator: "\n")
        let problems = Self.checkDirectModeTable(in: readme).problems
        XCTAssertTrue(problems.contains { $0.contains("`| --- |`") && $0.contains("two cells") },
                      "the check must report the row `| --- |` as not having two cells; it reported \(problems)")
    }

    // spec-example: che-word-mcp-tool-count-docs / Direct Mode table with CRLF line ends
    func testReadmeCheckReadsCRLFLineEnds() {
        let readme = (Self.directModeHead + ["| Read content | `get_text` |", ""]).joined(separator: "\r\n")
        let result = Self.checkDirectModeTable(in: readme)
        XCTAssertEqual(result.problems, [])
        XCTAssertEqual(result.tools, ["get_text"])
    }

    // spec-example: che-word-mcp-tool-count-docs / No-break space directly under the table
    func testReadmeCheckReportsANoBreakSpaceDirectlyUnderTheTable() {
        let readme = (Self.directModeHead + ["| Read content | `get_text` |", "\u{00A0}", "More text."])
            .joined(separator: "\n")
        XCTAssertEqual(Self.checkDirectModeTable(in: readme).problems,
                       ["the line `\u{00A0}` directly under the Direct Mode table must be a blank line"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Text directly under the table
    func testReadmeCheckReportsTextDirectlyUnderTheTable() {
        let readme = ["**1 tools support Direct Mode:**", "", "| Category | Tools |", "|---|---|",
                      "| Read content | `get_text` |", "`list_images` too"].joined(separator: "\n")
        let problems = Self.checkDirectModeTable(in: readme).problems
        XCTAssertTrue(problems.contains { $0.contains("`list_images` too") && $0.contains("blank line") },
                      "the check must report the line under the table as not ending it with a blank line; it reported \(problems)")
    }

    private static let directModeHead = ["**1 tools support Direct Mode:**", "", "| Category | Tools |", "|---|---|"]

    // spec-example: che-word-mcp-tool-count-docs / Second count line under the table
    func testReadmeCheckReportsASecondCountLine() {
        let readme = (Self.directModeHead + ["| Read content | `get_text` |", "", "**2 tools support Direct Mode:**"])
            .joined(separator: "\n")
        XCTAssertEqual(Self.checkDirectModeTable(in: readme).problems,
                       ["2 lines begin with `**N tools support Direct Mode:**`; exactly one line states the count"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Other lines that use the words of the count line
    func testReadmeCheckAllowsOtherLinesThatUseTheWordsOfTheCountLine() {
        for line in ["Older releases: 3 tools support Direct Mode.",
                     "**These tools support Direct Mode on local files.**"] {
            let readme = ([line, ""] + Self.directModeHead + ["| Read content | `get_text` |"]).joined(separator: "\n")
            let result = Self.checkDirectModeTable(in: readme)
            XCTAssertEqual(result.problems, [], "the line `\(line)` is not a count line")
            XCTAssertEqual(result.stated, 1)
            XCTAssertEqual(result.tools, ["get_text"])
        }
    }

    // spec-example: che-word-mcp-tool-count-docs / Table inside an HTML comment
    func testReadmeCheckReportsATableInsideAnHtmlComment() {
        let readme = (["<!--"] + Self.directModeHead + ["| Read content | `get_text` |", "", "-->"])
            .joined(separator: "\n")
        XCTAssertEqual(Self.checkDirectModeTable(in: readme).problems, ["the count line stands inside an HTML comment"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Table inside a fenced code block
    func testReadmeCheckReportsATableInsideAFencedCodeBlock() {
        let fence = String(repeating: "`", count: 3)
        let readme = ([fence] + Self.directModeHead + ["| Read content | `get_text` |", "", fence])
            .joined(separator: "\n")
        XCTAssertEqual(Self.checkDirectModeTable(in: readme).problems,
                       ["the count line stands inside a fenced code block"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Table inside a block fenced with tildes
    func testReadmeCheckReportsATableInsideATildeFence() {
        let readme = (["~~~"] + Self.directModeHead + ["| Read content | `get_text` |", "", "~~~"])
            .joined(separator: "\n")
        XCTAssertEqual(Self.checkDirectModeTable(in: readme).problems,
                       ["the count line stands inside a fenced code block"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Shorter fence does not close a longer one
    func testReadmeCheckDoesNotLetAShorterFenceCloseALongerOne() {
        let readme = ([String(repeating: "`", count: 4), String(repeating: "`", count: 3)] + Self.directModeHead
                      + ["| Read content | `get_text` |"]).joined(separator: "\n")
        XCTAssertEqual(Self.checkDirectModeTable(in: readme).problems,
                       ["the count line stands inside a fenced code block"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Comment opener inside a code span
    func testReadmeCheckDoesNotTakeACodeSpanForAComment() {
        let readme = (["A comment starts with `<!--` in HTML.", ""] + Self.directModeHead
                      + ["| Read content | `get_text` |"]).joined(separator: "\n")
        XCTAssertEqual(Self.checkDirectModeTable(in: readme).problems, [])
    }

    /// A comment that closes at the very end of its line is closed; one that stops short is open.
    func testOpenConstructReadsACommentThatEndsItsLine() {
        XCTAssertNil(Self.openConstruct(after: ["<!-- note -->"][...]))
        XCTAssertEqual(Self.openConstruct(after: ["<!-- note --"][...]), .comment)
        XCTAssertNil(Self.openConstruct(after: ["<!--", "note", "-->"][...]))
    }

    // spec-example: che-word-mcp-tool-count-docs / Comment closed next to backticks
    func testReadmeCheckClosesACommentAtItsCloserEvenNextToBackticks() {
        let readme = (["<!-- a `-->` b", ""] + Self.directModeHead + ["| Read content | `get_text` |"])
            .joined(separator: "\n")
        XCTAssertEqual(Self.checkDirectModeTable(in: readme).problems, [])
    }

    // spec-example: che-word-mcp-tool-count-docs / Backtick runs of different lengths
    func testReadmeCheckDoesNotPairBacktickRunsOfDifferentLengths() {
        let readme = (["x `` <!-- ` z", ""] + Self.directModeHead + ["| Read content | `get_text` |"])
            .joined(separator: "\n")
        XCTAssertEqual(Self.checkDirectModeTable(in: readme).problems, ["the count line stands inside an HTML comment"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Count line followed by a line separator character
    func testReadmeCheckReportsACountLineWithALineSeparatorCharacter() {
        let line = "**1 tools support Direct Mode:**\u{2028}"
        let readme = ([line] + Self.directModeHead.dropFirst() + ["| Read content | `get_text` |"]).joined(separator: "\n")
        let result = Self.checkDirectModeTable(in: readme)
        XCTAssertNil(result.stated)
        XCTAssertEqual(result.problems, ["the count line is `\(line)`, not `**N tools support Direct Mode:**`"])
        // Next to a count line written correctly, such a line is a second count line.
        let both = (Self.directModeHead + ["| Read content | `get_text` |", "", "**2 tools support Direct Mode:**\u{2028}"])
            .joined(separator: "\n")
        XCTAssertEqual(Self.checkDirectModeTable(in: both).problems,
                       ["2 lines begin with `**N tools support Direct Mode:**`; exactly one line states the count"])
    }

    /// The message names the misspelt line above the table, not a remark that uses the words of
    /// the count line (#339).
    // spec-example: che-word-mcp-tool-count-docs / Misspelt count line next to a bold remark
    func testReadmeCheckNamesTheLineAboveTheTableWhenTheCountLineIsMisspelt() {
        let remark = "**Some tools support Direct Mode and take a path.**"
        for line in ["**1 tool supports Direct Mode:**", "**l tools support Direct Mode:**",
                     "1 tools support Direct Mode:", "**1 tools support direct mode:**"] {
            let readme = ([remark, "", line] + Self.directModeHead.dropFirst() + ["| Read content | `get_text` |"])
                .joined(separator: "\n")
            XCTAssertEqual(Self.checkDirectModeTable(in: readme).problems,
                           ["the count line is `\(line)`, not `**N tools support Direct Mode:**`"])
        }
    }

    // spec-example: che-word-mcp-tool-count-docs / Count written with a leading zero
    func testReadmeCheckRefusesACountWithALeadingZero() {
        let readme = ["**01 tools support Direct Mode:**", "", "| Category | Tools |", "|---|---|",
                      "| Read content | `get_text` |"].joined(separator: "\n")
        let result = Self.checkDirectModeTable(in: readme)
        XCTAssertNil(result.stated, "`01` is not the number 1 written as the requirement says")
        XCTAssertTrue(result.problems.contains { $0.contains("`**01 tools support Direct Mode:**`") && $0.contains("not `**N tools support Direct Mode:**`") },
                      "the check must report the count line; it reported \(result.problems)")
    }

    // spec-example: che-word-mcp-tool-count-docs / Indented table
    func testReadmeCheckReadsAnIndentedTable() {
        for indent in [" ", "   "] {
            let rows = ["| Category | Tools |", "|---|---|", "| Read content | `get_text` |"].map { indent + $0 }
            let readme = (["**1 tools support Direct Mode:**", ""] + rows).joined(separator: "\n")
            let result = Self.checkDirectModeTable(in: readme)
            XCTAssertEqual(result.problems, [], "a table indented by \(indent.count) space(s) is a table")
            XCTAssertEqual(result.tools, ["get_text"])
        }
    }

    // spec-example: che-word-mcp-tool-count-docs / Table indented by four spaces
    func testReadmeCheckDoesNotReadCodeAsATable() {
        let readme = ["**1 tools support Direct Mode:**", "", "    | Category | Tools |", "    |---|---|",
                      "    | Read content | `get_text` |"].joined(separator: "\n")
        let result = Self.checkDirectModeTable(in: readme)
        XCTAssertEqual(result.problems, ["the Direct Mode table needs a header, a separator and rows"],
                       "lines indented by four spaces are code, not a table, and that is the only problem")
        XCTAssertEqual(result.tools, [])
    }

    // spec-example: che-word-mcp-tool-count-docs / Escaped pipe in a cell
    func testReadmeCheckReadsAnEscapedPipe() {
        let row = "| Read \\| write | `get_text` |"
        let readme = (Self.directModeHead + [row]).joined(separator: "\n")
        let result = Self.checkDirectModeTable(in: readme)
        XCTAssertEqual(result.problems, [], "an escaped pipe is part of its cell; the row `\(row)` has two cells")
        XCTAssertEqual(result.tools, ["get_text"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Tool named inside an HTML comment
    func testReadmeCheckReportsAnHtmlComment() {
        let row = "| Read content | `get_text` <!-- `list_images` --> |"
        let readme = (Self.directModeHead + [row]).joined(separator: "\n")
        let problems = Self.checkDirectModeTable(in: readme).problems
        XCTAssertTrue(problems.contains { $0.contains("`\(row)`") && $0.contains("HTML comment") },
                      "the check must report the row as containing an HTML comment; it reported \(problems)")
    }

    // spec-example: che-word-mcp-tool-count-docs / Category named twice
    func testReadmeCheckReportsACategoryNamedTwice() {
        let readme = ["**2 tools support Direct Mode:**", "", "| Category | Tools |", "|---|---|",
                      "| Read content | `get_text` |", "| Read content | `get_paragraphs` |"].joined(separator: "\n")
        let problems = Self.checkDirectModeTable(in: readme).problems
        XCTAssertEqual(problems, ["the category `Read content` is named more than once in the Direct Mode table"])
    }

    // MARK: - Requirement: Direct Mode marks and the two-mode guide match the Direct Mode tools

    /// The tools named in the first cell of a table row of `readme`, split by whether the rest
    /// of that row contains the words `Direct Mode` (#319).
    static func directModeMarks(in readme: String) -> (marked: [String], unmarked: [String]) {
        var marked: [String] = []
        var unmarked: [String] = []
        for line in Self.lines(of: readme) {
            guard let row = Self.cells(of: line), let first = row.first else { continue }
            let names = Self.backticked(in: first)
            guard names.count == 1, let name = names.first, first == "`\(name)`" else { continue }
            if row.dropFirst().contains(where: { $0.contains("Direct Mode") }) {
                marked.append(name)
            } else {
                unmarked.append(name)
            }
        }
        return (marked, unmarked)
    }

    // spec-example: che-word-mcp-tool-count-docs / Marks of both READMEs
    func testReadmeRowsMarkEveryDirectModeTool() async throws {
        let expected = await directModeTools()
        for file in ["README.md", "README_zh-TW.md"] {
            let readme = try String(contentsOf: Self.repoRoot.appendingPathComponent(file), encoding: .utf8)
            assertListMatches(Self.directModeMarks(in: readme).marked, expected: expected,
                              where: "the rows of \(file) marked `Direct Mode`")
        }
    }

    // spec-example: che-word-mcp-tool-count-docs / Row with and without the mark
    func testDirectModeMarksAreReadFromTheRowOfTheTool() {
        let readme = ["Direct Mode", "", "| Tool | Description |", "|---|---|", "| `get_text` | Read text (Direct Mode) |",
                      "| `insert_table` | Insert a table |", "", "| Category | Tools |", "|---|---|",
                      "| Direct Mode | `list_images` |"].joined(separator: "\n")
        let marks = Self.directModeMarks(in: readme)
        XCTAssertEqual(marks.marked, ["get_text"])
        XCTAssertEqual(marks.unmarked, ["insert_table"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Two-mode guide lists every Direct Mode tool
    func testTwoModeGuideListsEveryDirectModeTool() async throws {
        let expected = await directModeTools()
        let guide = try String(contentsOf: Self.repoRoot.appendingPathComponent("docs/two_mode.md"), encoding: .utf8)
        let lines = Self.lines(of: guide)
        let headings = lines.indices.filter { lines[$0] == "### 支援 Direct Mode 的工具" }
        XCTAssertEqual(headings.count, 1, "docs/two_mode.md must have exactly one section `### 支援 Direct Mode 的工具`")
        let heading = try XCTUnwrap(headings.first)
        let table = lines[(heading + 1)...].prefix { !$0.hasPrefix("#") }.compactMap { Self.cells(of: $0) }
        XCTAssertEqual(table.first, ["分類", "工具"], "the header row of the Direct Mode table of docs/two_mode.md")
        XCTAssertTrue(table.allSatisfy { $0.count == 2 }, "every row of that table has two cells: \(table)")
        let listed = table.dropFirst(2).flatMap { Self.backticked(in: $0.last ?? "") }
        assertListMatches(listed, expected: expected, where: "the Direct Mode table of docs/two_mode.md")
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
