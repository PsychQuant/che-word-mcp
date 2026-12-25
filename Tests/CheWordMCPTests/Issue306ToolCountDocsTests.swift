import XCTest
@testable import CheWordMCP

/// The blanks GFM knows inside a line: a line of other spaces (U+00A0) is not a blank line.
private let spaceAndTab = CharacterSet(charactersIn: " \t")

/// che-word-mcp#306 — the tool count and the tool tables were written by hand in several
/// documents, and nothing compared them with the tools the server registers. When the
/// server registered 248 tools, `README.md` listed 192 and claimed 234, `README_zh-TW.md`
/// listed 131 and claimed 233, and the instructions sent at MCP `initialize` said 148.
/// These tests read the documents and compare them with `allTools`, so the next drift
/// fails `swift test` instead of reaching users.
///
/// #311 made the checks stricter: one rule for what a stated tool total is, category
/// headings that must state their count, sub-table labels, a version-history check that
/// reads only the version history section, and the release pre-flight that runs these tests.
/// The checks are static functions that return the problems they find, so that the tests
/// can run them on the small documents the spec's Examples give.
///
/// Spec: capability `che-word-mcp-tool-count-docs` (docs/spectra/specs).
final class Issue306ToolCountDocsTests: XCTestCase {

    // MARK: - Fixtures

    /// Walk up from this file to the directory holding `Package.swift` (the same
    /// technique `Issue211VersionConsistencyTests` uses).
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

    private func read(_ relativePath: String) throws -> String {
        try String(contentsOf: Self.repoRoot.appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func registeredToolNames() async -> [String] {
        await WordMCPServer().toolsForTesting().map(\.name)
    }

    /// A sub-table label inside a category (`Core (6):`): the line, the count it states and
    /// the number of tool rows between it and the next label, heading or end of the section.
    struct Label {
        let line: String
        let stated: Int
        var rows: Int
    }

    /// One level-3 heading of a README tool section: the tools named in the first column of
    /// the tables under it, the number of tool rows (a row counts once, however many tools its
    /// first cell names), and the sub-table labels under it.
    struct Category {
        let heading: String
        var tools: [String]
        var rows: Int
        var labels: [Label]
        /// Lines that look like a sub-table label but do not state their count in its form.
        var labelLikeLines: [String] = []
    }

    /// A README tool section: its heading, what stands before the first level-3 heading (there
    /// should be nothing), the lines written in a form the section does not allow, and its
    /// categories.
    struct ToolSection {
        let heading: String
        let leadingTools: [String]
        let leadingRows: Int
        /// Table rows whose first cell names more than one tool.
        let crowdedRows: [String]
        /// One problem for each line the section does not allow (see `irregularity(of:)`).
        let irregularLines: [String]
        let categories: [Category]
        var allTools: [String] { leadingTools + categories.flatMap(\.tools) }
    }

    /// The two forms a README writes its counts in.
    struct CountForms {
        /// The pattern of the count of a category heading, the number as group 1.
        let categoryPattern: String
        /// How the requirement writes that form: `(N tools` or `(N 個`.
        let categoryForm: String
        /// The pattern of the total in the section heading, the number as group 1.
        let totalPattern: String
        /// How the requirement writes that form: `(N Total)` or `（共 N 個）`.
        let totalForm: String

        static let english = CountForms(
            categoryPattern: "\\(([0-9]+) tools(?![A-Za-z])", categoryForm: "(N tools",
            totalPattern: "\\(([0-9]+) Total\\)", totalForm: "(N Total)")
        static let chinese = CountForms(
            categoryPattern: "\\(([0-9]+) 個", categoryForm: "(N 個",
            totalPattern: "（共 ([0-9]+) 個）", totalForm: "（共 N 個）")
    }

    /// The tool section starts at the first line beginning with `sectionPrefix` and ends at
    /// the next level-2 heading; nil when no line begins with `sectionPrefix`. A table is a run
    /// of lines that start with `|`: a header row, a separator row, then its rows. A tool row
    /// is a row of a table, below those two, whose first cell names a tool as a backticked
    /// identifier. A sub-table label is a line that is neither a table row nor a heading, ends
    /// with `:` or `：`, and contains `(` directly followed by a number. A line in a form the
    /// section does not allow is recorded as a problem and read as nothing else: refused, not
    /// skipped.
    static func toolSection(of markdown: String, sectionPrefix: String) -> ToolSection? {
        let lines = Issue308DirectModeListTests.lines(of: markdown)
        // `sectionPrefix` is written `## Title`; any spaces and tabs may follow the marks.
        func text(_ heading: String) -> Substring { heading.dropFirst(2).drop { $0 == " " || $0 == "\t" } }
        let title = text(sectionPrefix)
        guard let start = lines.firstIndex(where: { isHeading($0, level: 2) && text($0).hasPrefix(title) }) else {
            return nil
        }
        let end = lines[(start + 1)...].firstIndex { isHeading($0, level: 2) } ?? lines.endIndex

        var leading: [String] = []
        var leadingRows = 0
        var crowded: [String] = []
        var irregular: [String] = []
        var categories: [Category] = []
        switch Issue308DirectModeListTests.openConstruct(after: lines[..<start]) {
        case .fence: irregular.append("the tool section stands inside a fenced code block opened above its heading")
        case .comment: irregular.append("the tool section stands inside an HTML comment opened above its heading")
        case nil: break
        }
        // The heading follows the same rules: a total inside a comment is not shown.
        if let problem = irregularity(of: lines[start]) { irregular.append(problem) }
        var tableLine = 0  // the position of the line in its table; 0 outside a table
        var headerCells: Int?  // the number of cells of the header row of that table; nil when it was refused
        var headerRow = ""  // the header row of that table
        var tableHasRows = true  // false when the second row of that table is not a separator row
        // A table that ends after its header row has no separator row.
        func endTable() {
            if tableLine == 1 {
                irregular.append("the row `\(headerRow)` is a table of one line: a table has a header row and a separator row")
            }
            tableLine = 0
        }
        for line in lines[(start + 1)..<end] {
            if let problem = irregularity(of: line) {
                irregular.append(problem)
                // A refused line that starts with `|` is still a line of its table; as its
                // first or second line it leaves the table without rows to read.
                if line.hasPrefix("|") {
                    tableLine += 1
                    if tableLine == 1 {
                        headerRow = line
                        headerCells = nil  // the separator row is not compared with a refused header row
                    }
                    if tableLine <= 2 { tableHasRows = false }
                } else {
                    endTable()
                }
            } else if line.hasPrefix("|") {
                // Not irregular, so the line also ends with `|` and has a first cell.
                tableLine += 1
                let tools = backticked(in: firstCell(of: line))
                if tableLine == 1 {
                    headerCells = cells(of: line).count
                    headerRow = line
                    tableHasRows = true
                }
                let cellCount = cells(of: line).count
                if tableLine == 2, !isSeparatorRow(line) || cellCount != (headerCells ?? cellCount) {
                    tableHasRows = false
                    irregular.append("the row `\(line)` is the second row of its table and is not a separator row with as many cells as its header row")
                }
                if tableLine <= 2 {
                    if tableLine == 1, !tools.isEmpty {
                        tableHasRows = false
                        irregular.append("the row `\(line)` names a tool and is the first row of its table: a tool row stands under a header row and a separator row")
                    }
                    continue
                }
                guard tableHasRows else { continue }
                // Below the separator row every row names a tool: a row that names none is
                // refused, not skipped, so that the rows a reader sees are the rows counted.
                guard !tools.isEmpty else {
                    irregular.append("the row `\(line)` names no tool in its first cell")
                    continue
                }
                if tools.count > 1 { crowded.append(line) }
                if categories.isEmpty {
                    leading += tools
                    leadingRows += 1
                } else {
                    let last = categories.count - 1
                    categories[last].tools += tools
                    categories[last].rows += 1
                    if !categories[last].labels.isEmpty {
                        categories[last].labels[categories[last].labels.count - 1].rows += 1
                    }
                }
            } else {
                let isAnyHeading = line.range(of: "^#{1,6}[ \t]", options: .regularExpression) != nil
                // GFM reads a line of text directly under a table as another row of it. Any other
                // line there is refused too, so that this check need not know what ends a table.
                if tableLine >= 1, !isAnyHeading, !line.trimmingCharacters(in: spaceAndTab).isEmpty {
                    irregular.append("the line `\(line)` stands directly under a table: a table is followed by a blank line or a heading")
                    endTable()
                    continue  // refused: not read as a label either
                }
                endTable()
                if isHeading(line, level: 3) {
                    categories.append(Category(heading: line, tools: [], rows: 0, labels: []))
                } else if !categories.isEmpty, !isAnyHeading {
                    if let stated = labelCount(in: line) {
                        categories[categories.count - 1].labels.append(Label(line: line, stated: stated, rows: 0))
                    } else if isLabelLike(line) {
                        categories[categories.count - 1].labelLikeLines.append(line)
                    }
                }
            }
        }
        endTable()
        return ToolSection(
            heading: lines[start], leadingTools: leading, leadingRows: leadingRows, crowdedRows: crowded,
            irregularLines: irregular, categories: categories)
    }

    /// The cells of a table row written between a leading and a trailing `|`; a `|` directly
    /// after a `\` is part of its cell.
    private static func cells(of row: String) -> [String] {
        var cells: [String] = []
        var cell = ""
        var escaped = false
        for character in row.trimmingCharacters(in: spaceAndTab).dropFirst() {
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

    /// A separator row: every cell is dashes, with an optional colon at either end.
    private static func isSeparatorRow(_ line: String) -> Bool {
        let cells = cells(of: line)
        return !cells.isEmpty && cells.allSatisfy { $0.range(of: "^:?-+:?\\z", options: .regularExpression) != nil }
    }

    /// Why the tool section does not allow `line`, or nil. The closed list of the requirement:
    /// an HTML comment opener, a line that starts with three backticks or tildes, an indented heading,
    /// and a line with a `|` that is not written between a leading and a trailing `|`.
    private static func irregularity(of line: String) -> String? {
        let body = line.drop { $0 == " " || $0 == "\t" }
        if line.contains("<!--") { return "the line `\(line)` contains an HTML comment opener" }
        if body.hasPrefix("```") || body.hasPrefix("~~~") { return "the line `\(line)` starts with three backticks or tildes" }
        if body.hasPrefix("#"), body.count != line.count { return "the heading `\(line)` is indented" }
        let ending = line.trimmingCharacters(in: spaceAndTab)
        if line.contains("|"), !line.hasPrefix("|") || !ending.hasSuffix("|") || ending.hasSuffix("\\|") {
            return "the line `\(line)` contains `|` but is not written between a leading and a trailing `|`"
        }
        return nil
    }

    private func toolSection(of markdown: String, sectionPrefix: String) throws -> ToolSection {
        try XCTUnwrap(
            Self.toolSection(of: markdown, sectionPrefix: sectionPrefix),
            "no line starts with \(sectionPrefix)")
    }

    /// The first cell of a table row: the text between its leading `|`, if it has one, and the
    /// next `|` that is not escaped. A `|` directly after a `\` belongs to its cell.
    private static func firstCell(of row: String) -> String {
        var cell = ""
        var escaped = false
        for character in row.hasPrefix("|") ? row.dropFirst() : Substring(row) {
            if character == "|", !escaped { break }
            escaped = character == "\\"
            cell.append(character)
        }
        return cell
    }

    private static func backticked(in text: String) -> [String] {
        let regex = try! NSRegularExpression(pattern: "`([a-z][a-z0-9_]*)`")
        let ns = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length))
            .map { ns.substring(with: $0.range(at: 1)) }
    }

    /// A heading of `level`: that many `#` characters from the first column, then a space or a tab.
    private static func isHeading(_ line: String, level: Int) -> Bool {
        let marks = String(repeating: "#", count: level)
        return line.hasPrefix(marks + " ") || line.hasPrefix(marks + "\t")
    }

    /// The number a sub-table label states, or nil when `line` is not a sub-table label: the
    /// line ends with `:` or `：` and contains `(`, a number, then `)`, `,` or `，`.
    private static func labelCount(in line: String) -> Int? {
        let trimmed = line.trimmingCharacters(in: spaceAndTab)
        guard trimmed.hasSuffix(":") || trimmed.hasSuffix("：") else { return nil }
        return firstNumber(matching: "\\(([0-9]+)[),，]", in: trimmed)
    }

    /// A label-like line: it ends with `:` or `：` once trailing `*` characters and spaces are
    /// set aside, and contains `(` or `（` directly followed by a digit, ASCII or full-width.
    private static func isLabelLike(_ line: String) -> Bool {
        var end = Substring(line)
        while let last = end.last, last == "*" || last == " " || last == "\t" { end = end.dropLast() }
        if end.hasSuffix(":") || end.hasSuffix("：") {
            return line.range(of: "[(（][0-9０-９]", options: .regularExpression) != nil
        }
        // A label that lost its colon: the line ends with the bracket that closes a `(N` or
        // `(N, …`, where N may be a decimal number and the rest may hold brackets of its own.
        // An ASCII bracket is closed by an ASCII one, a full-width bracket by a full-width one.
        let characters = Array(end)
        for open in characters.indices where characters[open] == "(" || characters[open] == "（" {
            let opener = characters[open]
            let closer: Character = opener == "(" ? ")" : "）"
            var depth = 0
            let close = characters[open...].firstIndex { character in
                if character == opener { depth += 1 }
                if character == closer { depth -= 1 }
                return depth == 0
            }
            guard let close, close == characters.count - 1 else { continue }
            let inside = String(characters[(open + 1)..<close])
            if inside.range(of: "^[0-9０-９]+([.][0-9０-９]+)*([,，]|\\z)", options: .regularExpression) != nil { return true }
        }
        return false
    }

    private static func firstNumber(matching pattern: String, in line: String) -> Int? {
        let regex = try! NSRegularExpression(pattern: pattern)
        let ns = line as NSString
        guard let match = regex.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) else { return nil }
        // A number too large to hold is still a stated number: it differs from every count.
        return Int(ns.substring(with: match.range(at: 1))) ?? Int.max
    }

    /// A stated number for a message. `Int.max` also stands for every larger number, so it is not
    /// printed: the number as written is in the line the message quotes.
    private static func shown(_ number: Int) -> String {
        number == Int.max ? "a number no count reaches" : String(number)
    }

    /// The total a section heading states in the form of `forms`, or nil.
    static func statedTotal(in heading: String, forms: CountForms) -> Int? {
        firstNumber(matching: forms.totalPattern, in: heading)
    }

    /// The stated tool totals of `text`, as the requirement "No stale tool total in
    /// instructions, skill or developer notes" defines them: a number in the digits 0 to 9 not
    /// directly preceded by such a digit or a `.`, at most one whitespace character, then at
    /// most two of the words `MCP` and `個`, each with at most one whitespace character after
    /// it, then `tools` in any letter case not directly followed by an ASCII letter, or `工具`.
    static func statedTotals(in text: String) -> [Int] {
        let regex = try! NSRegularExpression(
            pattern: "(?<![0-9.])([0-9]+)\\s?(?:(?:MCP|個)\\s?){0,2}(?:(?i:tools)(?![A-Za-z])|工具)")
        let ns = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length))
            .map { Int(ns.substring(with: $0.range(at: 1))) ?? Int.max }
    }

    /// What is wrong with the form and the counts of a tool section; an empty list means every
    /// line is in an allowed form, every category heading and sub-table label states its row
    /// count, the counts add up to the total, and the total is `registered`, the number of tools
    /// the server registers. Nil stands for a section checked without a server; every caller has to
    /// say which, so that the check of a README cannot leave the number out.
    static func countProblems(of section: ToolSection, forms: CountForms, registered: Int?) -> [String] {
        var problems = section.irregularLines
        if section.leadingRows > 0 {
            problems.append("\(section.leadingRows) tool row(s) come before the first level-3 heading of the tool section")
        }
        for row in section.crowdedRows {
            problems.append("the row `\(row)` names more than one tool in its first cell")
        }
        var sum = 0
        for category in section.categories {
            let count = firstNumber(matching: forms.categoryPattern, in: category.heading)
            // A level-3 heading without tool rows is a category only when it states a count.
            if category.rows == 0, count == nil { continue }
            if let stated = count {
                let added = sum.addingReportingOverflow(stated)
                sum = added.overflow ? Int.max : added.partialValue
                if stated != category.rows {
                    problems.append("\(category.heading) states \(shown(stated)) but has \(category.rows) tool row(s)")
                }
            } else {
                problems.append("the heading `\(category.heading)` states no count in the form `\(forms.categoryForm)`")
            }
        }
        // Labels are read under a heading that has tool rows; elsewhere such a line is prose.
        let withRows = section.categories.filter { $0.rows > 0 }
        for line in withRows.flatMap(\.labelLikeLines) {
            problems.append("the line `\(line)` looks like a sub-table label but is not written as one: `(N)`, `(N, …)` or `(N，…)` and a closing `:` or `：`")
        }
        for category in withRows where !category.labels.isEmpty {
            let underLabels = category.labels.reduce(0) { $0 + $1.rows }
            if underLabels != category.rows {
                problems.append("\(category.rows - underLabels) tool row(s) of `\(category.heading)` come before its first sub-table label")
            }
        }
        for label in withRows.flatMap(\.labels) where label.stated != label.rows {
            problems.append("the label `\(label.line)` states \(shown(label.stated)) with \(label.rows) tool row(s) under it")
        }
        if irregularity(of: section.heading) != nil {
            // The heading is refused as a whole: the total in it is compared with nothing.
        } else if let total = statedTotal(in: section.heading, forms: forms) {
            // `Int.max` also stands for every larger number: it agrees with no count.
            if sum != total || total == Int.max {
                problems.append("the category counts add up to \(shown(sum)), the section heading \(section.heading) states \(shown(total))")
            }
            if let registered, total != registered {
                problems.append("the section heading \(section.heading) states \(shown(total)), the server registers \(registered)")
            }
        } else {
            problems.append("the section heading `\(section.heading)` states no total in the form `\(forms.totalForm)`")
        }
        return problems
    }

    /// What is wrong with the version history section of a README; an empty list means there
    /// is exactly one section starting at the line `heading`, one of its lines carries the link
    /// to `CHANGELOG.md` in the form the requirement states, no line opens a comment or a
    /// fenced code block, and none of its table rows has a first cell that begins with a version.
    static func versionHistoryProblems(in markdown: String, heading: String) -> [String] {
        let lines = Issue308DirectModeListTests.lines(of: markdown)
        // The heading as written, from the first column: an indented copy is not the heading.
        let starts = lines.indices.filter { lines[$0] == heading }
        guard starts.count == 1, let start = starts.first else {
            return ["\(starts.count) lines read `\(heading)`; a README has exactly one version history section"]
        }
        let end = lines[(start + 1)...].firstIndex { isLevel2Heading($0) } ?? lines.endIndex
        let section = lines[(start + 1)..<end]
        var problems: [String] = []
        switch Issue308DirectModeListTests.openConstruct(after: lines[..<start]) {
        case .fence: problems.append("the section `\(heading)` stands inside a fenced code block opened above its heading")
        case .comment: problems.append("the section `\(heading)` stands inside an HTML comment opened above its heading")
        case nil: break
        }
        for line in section {
            let body = line.drop { $0 == " " || $0 == "\t" }
            if line.contains("<!--") {
                problems.append("the line `\(line)` of the section `\(heading)` contains an HTML comment opener")
            }
            if body.hasPrefix("```") || body.hasPrefix("~~~") {
                problems.append("the line `\(line)` of the section `\(heading)` starts with three backticks or tildes")
            }
            // Such a line can open an HTML block, and Markdown inside one is not read as Markdown.
            if body.hasPrefix("<"), !line.contains("<!--") {
                problems.append("the line `\(line)` of the section `\(heading)` starts with `<`")
            }
        }
        // The link in the one form the requirement allows: the line begins with a letter, and only
        // letters, spaces, ASCII commas and periods stand before the link. Such a line is ordinary
        // text: not a quote, a list item, code, an image or the title of another link. It is a
        // paragraph of its own, so that nothing opened on the line before it can enclose it.
        func isBlank(_ index: Int) -> Bool {
            !section.indices.contains(index) || section[index].trimmingCharacters(in: spaceAndTab).isEmpty
        }
        let linked = section.indices.contains { index in
            let line = section[index]
            return isBlank(index - 1) && isBlank(index + 1)
                && Issue308DirectModeListTests.openConstruct(after: section[..<index]) == nil
                && line.range(of: "^\\p{L}[\\p{L} ,.]*\\[CHANGELOG\\.md\\]\\(CHANGELOG\\.md\\)", options: .regularExpression) != nil
        }
        if !linked {
            problems.append("the section `\(heading)` does not link to CHANGELOG.md")
        }
        // A table row is any line with a `|`: GFM does not need the leading one.
        for row in section where row.contains("|") {
            // A quoted row is still a row: the `>` marks before it are set aside.
            var body = row.trimmingCharacters(in: spaceAndTab)
            while body.hasPrefix(">") { body = String(body.dropFirst()).trimmingCharacters(in: spaceAndTab) }
            let first = firstCell(of: body)
            // The characters Markdown can put in front of or inside a version are removed: the
            // `[` of a link, emphasis marks, backticks and backslashes.
            let cell = first.replacingOccurrences(of: "[\\[*_~`\\\\]", with: "", options: .regularExpression)
                .trimmingCharacters(in: spaceAndTab)
            if cell.range(of: "^[vV]?[0-9]+\\.[0-9]", options: .regularExpression) != nil {
                problems.append("the row `\(row)` of the section `\(heading)` begins with a version")
            }
        }
        return problems
    }

    /// A level-2 heading: at most three leading spaces, then `## `.
    private static func isLevel2Heading(_ line: String) -> Bool {
        let indent = line.prefix { $0 == " " }.count
        let body = line.dropFirst(indent)
        return indent <= 3 && (body.hasPrefix("## ") || body.hasPrefix("##\t"))
    }

    private func assertListsEachToolOnce(_ section: ToolSection, registered: [String], file: String) {
        var seen: [String: Int] = [:]
        for tool in section.allTools { seen[tool, default: 0] += 1 }
        let registeredSet = Set(registered)
        let missing = registered.filter { seen[$0] == nil }.sorted()
        let duplicated = seen.filter { $0.value > 1 }.map(\.key).sorted()
        let unregistered = seen.keys.filter { !registeredSet.contains($0) }.sorted()
        XCTAssertEqual(missing, [], "\(file) does not list these registered tools")
        XCTAssertEqual(duplicated, [], "\(file) lists these tools more than once")
        XCTAssertEqual(unregistered, [], "\(file) lists tools the server does not register")
    }

    private func assertCountsAgree(
        _ section: ToolSection, forms: CountForms, registered: [String], file: String
    ) {
        XCTAssertEqual(
            Self.countProblems(of: section, forms: forms, registered: registered.count), [],
            "\(file): the counts of the tool section")
    }

    // MARK: - Requirement: README tool tables list every registered tool once

    // spec-example: che-word-mcp-tool-count-docs / README.md lists each registered tool once
    func testReadmeListsEachRegisteredToolOnce() async throws {
        let registered = await registeredToolNames()
        let section = try toolSection(of: read("README.md"), sectionPrefix: "## Available Tools")
        assertListsEachToolOnce(section, registered: registered, file: "README.md")
    }

    // spec-example: che-word-mcp-tool-count-docs / README_zh-TW.md lists each registered tool once
    func testZhTWReadmeListsEachRegisteredToolOnce() async throws {
        let registered = await registeredToolNames()
        let section = try toolSection(of: read("README_zh-TW.md"), sectionPrefix: "## 可用工具")
        assertListsEachToolOnce(section, registered: registered, file: "README_zh-TW.md")
    }

    // MARK: - Requirement: README tool counts agree with the tables and the server

    // spec-example: che-word-mcp-tool-count-docs / README.md headings agree with their tables
    func testReadmeHeadingsAgreeWithTheirTables() async throws {
        let registered = await registeredToolNames()
        let section = try toolSection(of: read("README.md"), sectionPrefix: "## Available Tools")
        assertCountsAgree(section, forms: .english, registered: registered, file: "README.md")
    }

    // spec-example: che-word-mcp-tool-count-docs / README_zh-TW.md headings agree with their tables
    func testZhTWReadmeHeadingsAgreeWithTheirTables() async throws {
        let registered = await registeredToolNames()
        let section = try toolSection(of: read("README_zh-TW.md"), sectionPrefix: "## 可用工具")
        assertCountsAgree(section, forms: .chinese, registered: registered, file: "README_zh-TW.md")
    }

    // spec-example: che-word-mcp-tool-count-docs / Heading written with a singular noun
    func testCountCheckReportsAHeadingWrittenWithASingularNoun() throws {
        let markdown = ["## Available Tools (1 Total)", "### Forms (1 tool)", "| Tool | Description |",
                        "|---|---|", "| `apply_form` | Tidy a form |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        let problems = Self.countProblems(of: section, forms: .english, registered: nil)
        XCTAssertTrue(
            problems.contains { $0.contains("`### Forms (1 tool)`") && $0.contains("no count in the form `(N tools`") },
            "the check must report the heading as stating no count in the form `(N tools`; it reported \(problems)")
    }

    // spec-example: che-word-mcp-tool-count-docs / Headings that state no count in the documented form
    func testCountCheckReportsHeadingsThatStateNoCountInTheDocumentedForm() throws {
        for heading in ["### Forms (1 Tools)", "### Forms (1 toolsets)", "### Forms（1 tools）", "### Forms"] {
            let markdown = ["## Available Tools (1 Total)", heading, "| Tool | Description |",
                            "|---|---|", "| `apply_form` | Tidy a form |"].joined(separator: "\n")
            let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
            let problems = Self.countProblems(of: section, forms: .english, registered: nil)
            XCTAssertTrue(
                problems.contains("the heading `\(heading)` states no count in the form `(N tools`"),
                "the check must report the heading `\(heading)`; it reported \(problems)")
        }
    }

    // spec-example: che-word-mcp-tool-count-docs / Chinese heading written with full-width brackets
    func testCountCheckReportsAChineseHeadingWrittenWithFullWidthBrackets() throws {
        let markdown = ["## 可用工具（共 1 個）", "### 表格（1 個）", "| 工具 | 說明 |", "|------|------|",
                        "| `insert_table` | 插入表格 |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## 可用工具")
        XCTAssertTrue(
            Self.countProblems(of: section, forms: .chinese, registered: nil)
                .contains("the heading `### 表格（1 個）` states no count in the form `(N 個`"))
    }

    // spec-example: che-word-mcp-tool-count-docs / Heading written with a tab
    func testCountCheckReadsAHeadingWrittenWithATab() throws {
        let markdown = ["##\tAvailable Tools (1 Total)", "###\tForms (1 tools)", "| Tool | Description |", "|---|---|",
                        "| `apply_form` | Tidy a form |", "", "##\tNext", "| Tool | Description |", "|---|---|",
                        "| `classify_form` | Read a form |"].joined(separator: "\n")
        // The same argument the checks of the two READMEs pass.
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(Self.countProblems(of: section, forms: .english, registered: nil), [])
        XCTAssertEqual(section.allTools, ["apply_form"], "the section ends at the next level-2 heading")
    }

    // spec-example: che-word-mcp-tool-count-docs / Heading written with several spaces or tabs
    func testCountCheckReadsHeadingsWrittenWithSeveralSpacesOrTabs() throws {
        for gap in ["  ", " \t", "\t "] {
            let markdown = ["##\(gap)Available Tools (1 Total)", "###\(gap)Forms (1 tools)", "| Tool | Description |",
                            "|---|---|", "| `apply_form` | Tidy a form |"].joined(separator: "\n")
            let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
            XCTAssertEqual(Self.countProblems(of: section, forms: .english, registered: nil), [])
            XCTAssertEqual(section.allTools, ["apply_form"])
        }
    }

    // spec-example: che-word-mcp-tool-count-docs / Heading that states a count and has no tool row
    func testCountCheckReportsAHeadingThatStatesACountAndHasNoToolRow() throws {
        let markdown = ["## Available Tools (1 Total)", "### Forms (1 tools)", "| Tool | Description |", "|---|---|",
                        "| `apply_form` | Tidy a form |", "### Legacy (5 tools)", "Moved elsewhere."]
            .joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertTrue(
            Self.countProblems(of: section, forms: .english, registered: nil).contains("### Legacy (5 tools) states 5 but has 0 tool row(s)"))
    }

    // spec-example: che-word-mcp-tool-count-docs / Label-like line under a heading without tool rows
    func testCountCheckLeavesProseUnderAHeadingWithoutToolRows() throws {
        let markdown = ["## Available Tools (1 Total)", "### Forms (1 tools)", "| Tool | Description |", "|---|---|",
                        "| `apply_form` | Tidy a form |", "### Notes", "Remember (2):", "**Also (3):**"]
            .joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(Self.countProblems(of: section, forms: .english, registered: nil), [])
    }

    // spec-example: che-word-mcp-tool-count-docs / Label-like lines that are not labels
    func testCountCheckReportsLabelLikeLinesThatAreNotLabels() throws {
        for line in ["**Core (1):**", "Core（1）：", "Core (1.5):", "Core (1)", "Core (1, **new**)", "Core (1.5)",
                     "Core (1, [#45](https://example.invalid/45))", "Core (1, 例如）文字)"] {
            let markdown = ["## Available Tools (1 Total)", "### Forms (1 tools)", line, "| Tool | Description |",
                            "|---|---|", "| `apply_form` | Tidy a form |"].joined(separator: "\n")
            let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
            XCTAssertEqual(
                Self.countProblems(of: section, forms: .english, registered: nil),
                ["the line `\(line)` looks like a sub-table label but is not written as one: `(N)`, `(N, …)` or `(N，…)` and a closing `:` or `：`"])
        }
    }

    // spec-example: che-word-mcp-tool-count-docs / Row below the separator row that names no tool
    func testCountCheckReportsARowThatNamesNoTool() throws {
        let row = "| `list-images` | List images |"
        let markdown = ["## Available Tools (1 Total)", "### Forms (1 tools)", "| Tool | Description |", "|---|---|",
                        "| `apply_form` | Tidy a form |", row].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .english, registered: nil), ["the row `\(row)` names no tool in its first cell"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Table of one line
    func testCountCheckReportsATableOfOneLine() throws {
        for tail in [[String](), ["", "More text."]] {
            let markdown = (["## Available Tools (1 Total)", "### Forms (1 tools)", "| Tool | Description |", "|---|---|",
                             "| `apply_form` | Tidy a form |", "", "| Tool | Description |"] + tail)
                .joined(separator: "\n")
            let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
            XCTAssertEqual(
                Self.countProblems(of: section, forms: .english, registered: nil),
                ["the row `| Tool | Description |` is a table of one line: a table has a header row and a separator row"])
        }
    }

    // spec-example: che-word-mcp-tool-count-docs / Refused row inside a table
    func testCountCheckKeepsATableTogetherAcrossARefusedRow() throws {
        let refused = "| `classify_form` | Read a form"
        let markdown = ["## Available Tools (1 Total)", "### Forms (1 tools)", "| Tool | Description |", "|---|---|",
                        refused, "| `apply_form` | Tidy a form |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        let problems = Self.countProblems(of: section, forms: .english, registered: nil)
        XCTAssertEqual(problems.count, 1, "only the refused row is a problem; the check reported \(problems)")
        XCTAssertTrue(problems.first?.contains("`\(refused)`") ?? false, "\(problems)")
        XCTAssertEqual(section.allTools, ["apply_form"], "the row after the refused one is still a row of the table")
    }

    // spec-example: che-word-mcp-tool-count-docs / Refused second row of a table
    func testCountCheckReadsNoRowsUnderARefusedSecondRow() throws {
        let refused = "|---|---"
        let markdown = ["## Available Tools (1 Total)", "### Forms (1 tools)", "| Tool | Description |", refused,
                        "| `apply_form` | Tidy a form |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        let problems = Self.countProblems(of: section, forms: .english, registered: nil)
        XCTAssertTrue(problems.contains { $0.contains("`\(refused)`") }, "the refused row must be reported: \(problems)")
        XCTAssertEqual(section.allTools, [], "a table whose second row is refused has no rows to read")
    }

    // spec-example: che-word-mcp-tool-count-docs / Total inside a comment in the section heading
    func testCountCheckReportsATotalInsideAComment() throws {
        let heading = "## Available Tools <!-- (2 Total) -->"
        let markdown = [heading, "### Forms (1 tools)", "| Tool | Description |", "|---|---|",
                        "| `apply_form` | Tidy a form |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .english, registered: 1),
            ["the line `\(heading)` contains an HTML comment opener"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Total that differs from the registered tools
    func testCountCheckReportsATotalThatDiffersFromTheRegisteredTools() throws {
        let markdown = ["## Available Tools (1 Total)", "### Forms (1 tools)", "| Tool | Description |", "|---|---|",
                        "| `apply_form` | Tidy a form |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .english, registered: 2),
            ["the section heading ## Available Tools (1 Total) states 1, the server registers 2"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Label directly under a tool table
    func testCountCheckDoesNotReadALineUnderATableAsALabel() throws {
        let label = "Core (1):"
        let markdown = ["## Available Tools (2 Total)", "### Forms (2 tools)", "| Tool | Description |", "|---|---|",
                        "| `apply_form` | Tidy a form |", label, "", "| Tool | Description |", "|---|---|",
                        "| `classify_form` | Read a form |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .english, registered: 2),
            ["the line `\(label)` stands directly under a table: a table is followed by a blank line or a heading"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Label directly under a table of one line
    func testCountCheckDoesNotReadALineUnderATableOfOneLineAsALabel() throws {
        let label = "Core (1):"
        let markdown = ["## Available Tools (1 Total)", "### Forms (1 tools)", "| A | B |", label, "",
                        "| Tool | Description |", "|---|---|", "| `apply_form` | Tidy a form |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .english, registered: 1),
            ["the line `\(label)` stands directly under a table: a table is followed by a blank line or a heading",
             "the row `| A | B |` is a table of one line: a table has a header row and a separator row"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Total and counts too large to hold
    func testCountCheckDoesNotTakeTwoNumbersTooLargeToHoldForEqual() throws {
        let heading = "## Available Tools (9223372036854775809 Total)"
        let category = "### Forms (9223372036854775808 tools)"
        let markdown = [heading, category, "| Tool | Description |", "|---|---|", "| `apply_form` | Tidy a form |"]
            .joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .english, registered: nil),
            ["\(category) states a number no count reaches but has 1 tool row(s)",
             "the category counts add up to a number no count reaches, the section heading \(heading) states a number no count reaches"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Label with a number too large to hold
    func testCountCheckReportsALabelWithANumberTooLargeToHold() throws {
        let label = "Core (99999999999999999999):"
        let markdown = ["## Available Tools (1 Total)", "### Forms (1 tools)", label, "| Tool | Description |", "|---|---|",
                        "| `apply_form` | Tidy a form |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .english, registered: nil),
            ["the label `\(label)` states a number no count reaches with 1 tool row(s) under it"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Header row that names a tool
    func testCountCheckReadsNoRowsUnderAHeaderRowThatNamesATool() throws {
        let header = "| `apply_form` | Description |"
        let markdown = ["## Available Tools (0 Total)", "### Forms", header, "|---|---|",
                        "| `get_text` | Read text |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .english, registered: nil),
            ["the row `\(header)` names a tool and is the first row of its table: a tool row stands under a header row and a separator row"])
        XCTAssertEqual(section.allTools, [])
    }

    // spec-example: che-word-mcp-tool-count-docs / Refused header row of a table
    func testCountCheckReportsOnlyTheRefusedHeaderRow() throws {
        let refused = "| Tool | Description"
        for before in [[String](), ["| A | B | C |", "|---|---|---|", ""]] {
            let markdown = (["## Available Tools (0 Total)", "### Forms"] + before
                            + [refused, "|---|---|", "| `apply_form` | Tidy a form |"]).joined(separator: "\n")
            let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
            XCTAssertEqual(
                Self.countProblems(of: section, forms: .english, registered: nil),
                ["the line `\(refused)` contains `|` but is not written between a leading and a trailing `|`"])
            XCTAssertEqual(section.allTools, [])
        }
    }

    // spec-example: che-word-mcp-tool-count-docs / Text directly under a tool table
    func testCountCheckReportsTextDirectlyUnderAToolTable() throws {
        for line in ["More text.", "- a list item", "\u{00A0}"] {
            let markdown = ["## Available Tools (1 Total)", "### Forms (1 tools)", "| Tool | Description |", "|---|---|",
                            "| `apply_form` | Tidy a form |", line].joined(separator: "\n")
            let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
            XCTAssertEqual(
                Self.countProblems(of: section, forms: .english, registered: nil),
                ["the line `\(line)` stands directly under a table: a table is followed by a blank line or a heading"])
        }
    }

    // spec-example: che-word-mcp-tool-count-docs / Blank line between the separator row and a tool row
    func testCountCheckReportsAToolRowOutsideATable() throws {
        let row = "| `apply_form` | Tidy a form |"
        let markdown = ["## Available Tools (1 Total)", "### Forms (1 tools)", "| Tool | Description |",
                        "|---|---|", "", row].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        let problems = Self.countProblems(of: section, forms: .english, registered: nil)
        XCTAssertTrue(
            problems.contains { $0.contains("`\(row)`") && $0.contains("first row of its table") },
            "the check must report the row as the first row of its table; it reported \(problems)")
        XCTAssertEqual(section.allTools, [], "a row outside a table is not read as a tool row")
    }

    // spec-example: che-word-mcp-tool-count-docs / Table without a separator row
    func testCountCheckReportsATableWithoutASeparatorRow() throws {
        let second = "| `apply_form` | Tidy a form |"
        let markdown = ["## Available Tools (1 Total)", "### Forms (1 tools)", "| Tool | Description |",
                        second, "| `classify_form` | Read a form |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        let problems = Self.countProblems(of: section, forms: .english, registered: nil)
        XCTAssertTrue(
            problems.contains("the row `\(second)` is the second row of its table and is not a separator row with as many cells as its header row"),
            "the check must report the second row; it reported \(problems)")
        XCTAssertEqual(section.allTools, [], "a table without a separator row has no rows to read")
    }

    // spec-example: che-word-mcp-tool-count-docs / Separator row with fewer cells than the header row
    func testCountCheckReportsASeparatorRowWithFewerCellsThanTheHeaderRow() throws {
        let markdown = ["## Available Tools (1 Total)", "### Forms (1 tools)", "| Tool | Description |",
                        "|---|", "| `apply_form` | Tidy a form |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        let problems = Self.countProblems(of: section, forms: .english, registered: nil)
        XCTAssertTrue(
            problems.contains("the row `|---|` is the second row of its table and is not a separator row with as many cells as its header row"),
            "the check must report the separator row; it reported \(problems)")
        XCTAssertEqual(section.allTools, [], "a table whose separator row is wrong has no rows to read")
    }

    // spec-example: che-word-mcp-tool-count-docs / Category heading that counts one row too many
    func testCountCheckReportsACategoryHeadingThatCountsOneRowTooMany() throws {
        let markdown = ["## Available Tools (2 Total)", "### Forms (2 tools)", "| Tool | Description |",
                        "|---|---|", "| `apply_form` | Tidy a form |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .english, registered: nil),
            ["### Forms (2 tools) states 2 but has 1 tool row(s)"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Tool section inside a fenced code block opened above it
    func testCountCheckReportsAToolSectionInsideAFencedCodeBlock() throws {
        let markdown = ["~~~", "## Available Tools (1 Total)", "### Forms (1 tools)", "| Tool | Description |",
                        "|---|---|", "| `apply_form` | Tidy a form |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .english, registered: nil),
            ["the tool section stands inside a fenced code block opened above its heading"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Tool section inside a comment opened above it
    func testCountCheckReportsAToolSectionInsideACommentOpenedAboveIt() throws {
        let markdown = ["<!--", "## Available Tools (1 Total)", "### Forms (1 tools)", "| Tool | Description |",
                        "|---|---|", "| `apply_form` | Tidy a form |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .english, registered: nil),
            ["the tool section stands inside an HTML comment opened above its heading"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Label that counts one row too many
    func testCountCheckReportsALabelThatCountsOneRowTooMany() throws {
        let markdown = ["## Available Tools (1 Total)", "### Tables (1 tools)", "Core (2):", "| Tool | Description |",
                        "|---|---|", "| `insert_table` | Insert a table |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        let problems = Self.countProblems(of: section, forms: .english, registered: nil)
        XCTAssertEqual(
            problems, ["the label `Core (2):` states 2 with 1 tool row(s) under it"],
            "the check must report the label, and only the label")
    }

    // spec-example: che-word-mcp-tool-count-docs / Total that the categories do not reach
    func testCountCheckReportsATotalTheCategoriesDoNotReach() throws {
        let markdown = ["## Available Tools (3 Total)", "### Forms (1 tools)", "| Tool | Description |",
                        "|---|---|", "| `apply_form` | Tidy a form |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .english, registered: nil),
            ["the category counts add up to 1, the section heading ## Available Tools (3 Total) states 3"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Tool row before the first category heading
    func testCountCheckReportsAToolRowBeforeTheFirstCategoryHeading() throws {
        let markdown = ["## Available Tools (1 Total)", "| Tool | Description |", "|---|---|",
                        "| `apply_form` | Tidy a form |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        let problems = Self.countProblems(of: section, forms: .english, registered: nil)
        XCTAssertTrue(
            problems.contains("1 tool row(s) come before the first level-3 heading of the tool section"),
            "the check must report the tool row before the first category heading; it reported \(problems)")
    }

    // spec-example: che-word-mcp-tool-count-docs / Tool row before the first sub-table label
    func testCountCheckReportsAToolRowBeforeTheFirstSubTableLabel() throws {
        let markdown = ["## Available Tools (2 Total)", "### Tables (2 tools)", "| Tool | Description |", "|---|---|",
                        "| `insert_table` | Insert a table |", "", "Core (1):", "| Tool | Description |", "|---|---|",
                        "| `get_tables` | Read tables |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .english, registered: nil),
            ["1 tool row(s) of `### Tables (2 tools)` come before its first sub-table label"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Two tools in one first cell
    func testCountCheckReportsTwoToolsInOneFirstCell() throws {
        let row = "| `classify_form`, `apply_form` | Form tools |"
        let markdown = ["## Available Tools (1 Total)", "### Forms (1 tools)", "Core (1):", "| Tool | Description |",
                        "|---|---|", row].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .english, registered: nil),
            ["the row `\(row)` names more than one tool in its first cell"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Escaped pipe in a first cell
    func testCountCheckReadsAnEscapedPipeAsPartOfTheFirstCell() throws {
        let row = "| `apply_form` \\| `classify_form` | Form tools |"
        let markdown = ["## Available Tools (2 Total)", "### Forms (2 tools)", "| Tool | Description |", "|---|---|",
                        row, "| `get_text` | Read text (plain\\|formatted) |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .english, registered: nil),
            ["the row `\(row)` names more than one tool in its first cell"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Total written with another noun
    func testCountCheckReportsATotalWrittenWithAnotherNoun() throws {
        let markdown = ["## Available Tools (1 widgets)", "### Forms (1 tools)", "| Tool | Description |",
                        "|---|---|", "| `apply_form` | Tidy a form |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .english, registered: nil),
            ["the section heading `## Available Tools (1 widgets)` states no total in the form `(N Total)`"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Label that starts with a hash mark
    func testCountCheckReadsALabelThatStartsWithAHashMark() throws {
        let markdown = ["## Available Tools (1 Total)", "### Forms (1 tools)", "#tag (2):", "| Tool | Description |",
                        "|---|---|", "| `apply_form` | Tidy a form |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .english, registered: nil),
            ["the label `#tag (2):` states 2 with 1 tool row(s) under it"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Chinese sub-table label
    func testCountCheckReadsAChineseSubTableLabel() throws {
        let markdown = ["## 可用工具（共 1 個）", "### 表格 (1 個)", "基本 (2)：", "| 工具 | 說明 |",
                        "|------|------|", "| `insert_table` | 插入表格 |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## 可用工具")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .chinese, registered: nil),
            ["the label `基本 (2)：` states 2 with 1 tool row(s) under it"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Lines the tool section does not allow
    func testCountCheckRefusesLinesTheToolSectionDoesNotAllow() throws {
        let fence = String(repeating: "`", count: 3)
        let pipe = "contains `|` but is not written between a leading and a trailing `|`"
        for (line, name, reason) in [
            ("`classify_form` | Read a form", "line", pipe), ("| `classify_form` | Read a form", "line", pipe),
            ("| `classify_form` | Read a form \\|", "line", pipe),
            ("  | `classify_form` | Read a form |", "line", pipe), (" ### More", "heading", "is indented"),
            ("<!-- note -->", "line", "contains an HTML comment opener"),
            (fence, "line", "starts with three backticks or tildes"), ("~~~", "line", "starts with three backticks or tildes"),
        ] {
            let markdown = ["## Available Tools (1 Total)", "### Forms (1 tools)", "| Tool | Description |",
                            "|---|---|", "| `apply_form` | Tidy a form |", line].joined(separator: "\n")
            let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
            XCTAssertEqual(
                Self.countProblems(of: section, forms: .english, registered: nil), ["the \(name) `\(line)` \(reason)"])
            XCTAssertEqual(section.allTools, ["apply_form"], "a refused line is not read as a tool row")
        }
    }

    // spec-example: che-word-mcp-tool-count-docs / Sub-table labels of both READMEs agree with their tables
    func testSubTableLabelsOfBothReadmesAgreeWithTheirTables() throws {
        for (file, prefix, forms) in [
            ("README.md", "## Available Tools", CountForms.english),
            ("README_zh-TW.md", "## 可用工具", CountForms.chinese),
        ] {
            let section = try toolSection(of: read(file), sectionPrefix: prefix)
            XCTAssertEqual(Self.countProblems(of: section, forms: forms, registered: nil), [], "\(file): the counts of the tool section")
        }
    }

    // MARK: - Requirement: README totals outside the tool section match the server

    // spec-example: che-word-mcp-tool-count-docs / README feature line and comparison table state the registered total
    func testReadmeFeatureLineAndComparisonTableStateTheRegisteredTotal() async throws {
        let count = await registeredToolNames().count
        for (file, phrase, rowLabel) in [
            ("README.md", "MCP Tools", "Tools Count"), ("README_zh-TW.md", "MCP 工具", "工具數量"),
        ] {
            let text = try read(file)
            let featureTotals = Self.numbers(before: phrase, in: text)
            XCTAssertFalse(featureTotals.isEmpty, "\(file) has no `N \(phrase)` line to check")
            XCTAssertEqual(featureTotals.filter { $0 != count }, [], "\(file) states `N \(phrase)` other than \(count)")

            let rows = Issue308DirectModeListTests.lines(of: text).filter {
                $0.hasPrefix("|") && $0.split(separator: "|").first?.trimmingCharacters(in: spaceAndTab) == rowLabel
            }
            XCTAssertEqual(rows.count, 1, "\(file) should have exactly one `\(rowLabel)` comparison row")
            let lastCell = rows.first?.split(separator: "|").last.map(String.init) ?? ""
            let digits = lastCell.filter(\.isNumber)
            XCTAssertEqual(Int(digits), count, "\(file): the `\(rowLabel)` row ends with \(lastCell.trimmingCharacters(in: spaceAndTab))")
        }
    }

    /// Every number written directly before `phrase`, with at most one whitespace character
    /// between them (the README feature line `**248 MCP Tools**`).
    private static func numbers(before phrase: String, in text: String) -> [Int] {
        let regex = try! NSRegularExpression(pattern: "(\\d+)\\s?" + NSRegularExpression.escapedPattern(for: phrase))
        let ns = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length))
            .compactMap { Int(ns.substring(with: $0.range(at: 1))) }
    }

    // MARK: - Requirement: Version history is kept only in the changelog

    // spec-example: che-word-mcp-tool-count-docs / Version history points to CHANGELOG
    func testVersionHistoryPointsToChangelog() throws {
        for (file, heading) in [("README.md", "## Version History"), ("README_zh-TW.md", "## 版本歷史")] {
            XCTAssertEqual(
                Self.versionHistoryProblems(in: try read(file), heading: heading), [],
                "\(file): the version history section")
        }
    }

    // spec-example: che-word-mcp-tool-count-docs / Compatibility table under a heading written with a tab
    func testVersionCheckStopsAtAHeadingWrittenWithATab() {
        let markdown = ["## Version History", "", "See [CHANGELOG.md](CHANGELOG.md).", "", "##\tCompatibility", "",
                        "| Version | macOS |", "|---|---|", "| 4.10.0 | 13+ |"].joined(separator: "\n")
        XCTAssertEqual(Self.versionHistoryProblems(in: markdown, heading: "## Version History"), [])
    }

    // spec-example: che-word-mcp-tool-count-docs / Version written as a code span or a link
    func testVersionCheckReportsACodeSpanAndALink() {
        let codeSpan = "| `v4.0.0` | first |"
        let link = "| [v4.1.0](CHANGELOG.md) | second |"
        let piped = "| [v4.2.0 \\| stable](CHANGELOG.md) | third |"
        let markdown = ["## Version History", "", "See [CHANGELOG.md](CHANGELOG.md).", "", "| Version | Notes |", "|---|---|", codeSpan, link, piped]
            .joined(separator: "\n")
        let problems = Self.versionHistoryProblems(in: markdown, heading: "## Version History")
        XCTAssertEqual(
            problems,
            [codeSpan, link, piped].map { "the row `\($0)` of the section `## Version History` begins with a version" },
            "the check must report the three rows, and nothing else")
    }

    // spec-example: che-word-mcp-tool-count-docs / Compatibility table after the section
    func testVersionCheckIgnoresAVersionLedRowOutsideTheSection() {
        let markdown = ["## Version History", "", "See [CHANGELOG.md](CHANGELOG.md).", "", "## Compatibility", "",
                        "| Version | macOS |", "|---|---|", "| 4.10.0 | 13+ |"].joined(separator: "\n")
        XCTAssertEqual(Self.versionHistoryProblems(in: markdown, heading: "## Version History"), [])
    }

    // spec-example: che-word-mcp-tool-count-docs / CHANGELOG link above the section
    func testVersionCheckReportsAChangelogLinkOutsideTheSection() {
        let markdown = ["See [CHANGELOG.md](CHANGELOG.md).", "", "## Version History", "",
                        "Releases are listed elsewhere."].joined(separator: "\n")
        XCTAssertEqual(
            Self.versionHistoryProblems(in: markdown, heading: "## Version History"),
            ["the section `## Version History` does not link to CHANGELOG.md"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Version rows in plain and bold forms
    func testVersionCheckReportsPlainAndBoldVersionRows() {
        let rows = ["| v4.0.0 | first |", "| **v4.0.0** | second |", "| 4.10.0 | third |"]
        let markdown = (["## Version History", "", "See [CHANGELOG.md](CHANGELOG.md).", "", "| Version | Notes |",
                         "|---|---|"] + rows).joined(separator: "\n")
        XCTAssertEqual(
            Self.versionHistoryProblems(in: markdown, heading: "## Version History"),
            rows.map { "the row `\($0)` of the section `## Version History` begins with a version" })
    }

    // spec-example: che-word-mcp-tool-count-docs / Two version history sections
    func testVersionCheckReportsTwoSections() {
        let markdown = ["## Version History", "", "See [CHANGELOG.md](CHANGELOG.md).", "", "## Version History", "",
                        "See [CHANGELOG.md](CHANGELOG.md)."].joined(separator: "\n")
        XCTAssertEqual(
            Self.versionHistoryProblems(in: markdown, heading: "## Version History"),
            ["2 lines read `## Version History`; a README has exactly one version history section"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Version rows in other emphasis forms and in a quote
    func testVersionCheckReportsOtherEmphasisFormsAndQuotedRows() {
        let rows = ["| __v4.0.0__ | a |", "| *v4.0.0* | b |", "| _v4.0.0_ | c |", "| V4.0.0 | d |",
                    "| ~~v4.0.0~~ | e |", "> | v4.0.0 | f |"]
        let markdown = (["## Version History", "", "See [CHANGELOG.md](CHANGELOG.md).", "", "| Version | Notes |",
                         "|---|---|"] + rows).joined(separator: "\n")
        XCTAssertEqual(
            Self.versionHistoryProblems(in: markdown, heading: "## Version History"),
            rows.map { "the row `\($0)` of the section `## Version History` begins with a version" })
    }

    // spec-example: che-word-mcp-tool-count-docs / Version rows with brackets or backslashes
    func testVersionCheckReportsVersionsWithBracketsOrBackslashes() {
        let rows = ["| [v4.0.0 [stable]](release.md) | a |", "| [v4.0.0][release] | b |", "| v4\\.0\\.0 | c |"]
        let markdown = (["## Version History", "", "See [CHANGELOG.md](CHANGELOG.md).", "", "| Version | Notes |",
                         "|---|---|"] + rows).joined(separator: "\n")
        XCTAssertEqual(
            Self.versionHistoryProblems(in: markdown, heading: "## Version History"),
            rows.map { "the row `\($0)` of the section `## Version History` begins with a version" })
    }

    // spec-example: che-word-mcp-tool-count-docs / Fenced code block inside the version history section
    func testVersionCheckReportsAFencedCodeBlockInsideTheSection() {
        for fence in [String(repeating: "`", count: 3), "~~~"] {
            for gap in [[String](), [""]] {
                let markdown = (["## Version History", "", fence] + gap + ["See [CHANGELOG.md](CHANGELOG.md)."] + gap + [fence])
                    .joined(separator: "\n")
                let problem = "the line `\(fence)` of the section `## Version History` starts with three backticks or tildes"
                XCTAssertEqual(
                    Self.versionHistoryProblems(in: markdown, heading: "## Version History"),
                    [problem, problem, "the section `## Version History` does not link to CHANGELOG.md"])
            }
        }
    }

    // spec-example: che-word-mcp-tool-count-docs / Version history section inside a fenced code block opened above it
    func testVersionCheckReportsASectionInsideAFencedCodeBlock() {
        let markdown = ["~~~", "## Version History", "", "See [CHANGELOG.md](CHANGELOG.md)."].joined(separator: "\n")
        XCTAssertEqual(
            Self.versionHistoryProblems(in: markdown, heading: "## Version History"),
            ["the section `## Version History` stands inside a fenced code block opened above its heading"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Version row without a leading pipe
    func testVersionCheckReportsARowWithoutALeadingPipe() {
        let markdown = ["## Version History", "", "See [CHANGELOG.md](CHANGELOG.md).", "", "Version | Notes",
                        "---|---", "v4.0.0 | first"].joined(separator: "\n")
        XCTAssertEqual(
            Self.versionHistoryProblems(in: markdown, heading: "## Version History"),
            ["the row `v4.0.0 | first` of the section `## Version History` begins with a version"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Indented heading ends the section
    func testVersionCheckStopsAtAnIndentedLevel2Heading() {
        let markdown = ["## Version History", "", "See [CHANGELOG.md](CHANGELOG.md).", "", "  ## Compatibility", "",
                        "| Version | macOS |", "|---|---|", "| 4.10.0 | 13+ |"].joined(separator: "\n")
        XCTAssertEqual(Self.versionHistoryProblems(in: markdown, heading: "## Version History"), [])
    }

    // spec-example: che-word-mcp-tool-count-docs / CHANGELOG link only inside an HTML comment
    func testVersionCheckReportsAChangelogLinkInsideAnHtmlComment() {
        let markdown = ["## Version History", "", "<!-- [CHANGELOG.md](CHANGELOG.md) -->"].joined(separator: "\n")
        XCTAssertEqual(
            Self.versionHistoryProblems(in: markdown, heading: "## Version History"),
            ["the line `<!-- [CHANGELOG.md](CHANGELOG.md) -->` of the section `## Version History` contains an HTML comment opener",
             "the section `## Version History` does not link to CHANGELOG.md"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Text that is not the link
    func testVersionCheckDoesNotTakeOtherTextForTheLink() {
        for line in ["`[CHANGELOG.md](CHANGELOG.md)`", "![CHANGELOG.md](CHANGELOG.md)",
                     "    [CHANGELOG.md](CHANGELOG.md)", "See \\[CHANGELOG.md](CHANGELOG.md).",
                     ">     [CHANGELOG.md](CHANGELOG.md)", "> [CHANGELOG.md](CHANGELOG.md)",
                     "See [Notes](notes.md \"[CHANGELOG.md](CHANGELOG.md)\")", "See [the changelog](CHANGELOG.md).",
                     "完整紀錄，請見 [CHANGELOG.md](CHANGELOG.md)"] {
            let markdown = ["## Version History", "", line].joined(separator: "\n")
            XCTAssertEqual(
                Self.versionHistoryProblems(in: markdown, heading: "## Version History"),
                ["the section `## Version History` does not link to CHANGELOG.md"], "the line `\(line)`")
        }
    }

    // spec-example: che-word-mcp-tool-count-docs / Version history section inside a comment opened above it
    func testVersionCheckReportsASectionInsideACommentOpenedAboveIt() {
        let markdown = ["<!--", "## Version History", "", "See [CHANGELOG.md](CHANGELOG.md).", "", "-->"]
            .joined(separator: "\n")
        XCTAssertEqual(
            Self.versionHistoryProblems(in: markdown, heading: "## Version History"),
            ["the section `## Version History` stands inside an HTML comment opened above its heading"])
    }

    // spec-example: che-word-mcp-tool-count-docs / CHANGELOG link inside a code span of three lines
    func testVersionCheckReportsALinkInsideACodeSpanOfThreeLines() {
        let markdown = ["## Version History", "", "Example: `", "See [CHANGELOG.md](CHANGELOG.md).", "end`"]
            .joined(separator: "\n")
        XCTAssertEqual(
            Self.versionHistoryProblems(in: markdown, heading: "## Version History"),
            ["the section `## Version History` does not link to CHANGELOG.md"])
    }

    // spec-example: che-word-mcp-tool-count-docs / CHANGELOG link with text directly above or below it
    func testVersionCheckReportsALinkWithTextDirectlyAboveOrBelow() {
        let link = "See [CHANGELOG.md](CHANGELOG.md)."
        for lines in [["Some text.", link, ""], [link, "Some text."]] {
            XCTAssertEqual(
                Self.versionHistoryProblems(
                    in: (["## Version History", ""] + lines).joined(separator: "\n"), heading: "## Version History"),
                ["the section `## Version History` does not link to CHANGELOG.md"], "\(lines)")
        }
    }

    // spec-example: che-word-mcp-tool-count-docs / CHANGELOG link after a comment that stays open
    func testVersionCheckReportsALinkAfterACommentThatStaysOpen() {
        let markdown = ["## Version History", "", "Notes <!-- to do", "", "See [CHANGELOG.md](CHANGELOG.md).", "", "-->"]
            .joined(separator: "\n")
        XCTAssertEqual(
            Self.versionHistoryProblems(in: markdown, heading: "## Version History"),
            ["the line `Notes <!-- to do` of the section `## Version History` contains an HTML comment opener",
             "the section `## Version History` does not link to CHANGELOG.md"])
    }

    // spec-example: che-word-mcp-tool-count-docs / CHANGELOG link with a comment after it
    func testVersionCheckTakesALinkWithACommentAfterIt() {
        let link = "See [CHANGELOG.md](CHANGELOG.md). <!-- checked -->"
        XCTAssertEqual(
            Self.versionHistoryProblems(in: "## Version History\n" + link, heading: "## Version History"),
            ["the line `\(link)` of the section `## Version History` contains an HTML comment opener"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Indented line that starts with a less-than sign
    func testVersionCheckReportsAnIndentedLineThatStartsWithLessThan() {
        let line = "  < 5 is a comparison."
        let markdown = ["## Version History", "", "See [CHANGELOG.md](CHANGELOG.md).", "", line].joined(separator: "\n")
        XCTAssertEqual(
            Self.versionHistoryProblems(in: markdown, heading: "## Version History"),
            ["the line `\(line)` of the section `## Version History` starts with `<`"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Fence line that holds a comment opener
    func testVersionCheckReportsAFenceLineThatHoldsACommentOpener() {
        let line = "~~~ <!-- note -->"
        let markdown = ["## Version History", "", "See [CHANGELOG.md](CHANGELOG.md).", "", line].joined(separator: "\n")
        XCTAssertEqual(
            Self.versionHistoryProblems(in: markdown, heading: "## Version History"),
            ["the line `\(line)` of the section `## Version History` contains an HTML comment opener",
             "the line `\(line)` of the section `## Version History` starts with three backticks or tildes"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Heading with four leading spaces does not end the section
    func testVersionCheckDoesNotStopAtAHeadingWithFourLeadingSpaces() {
        let markdown = ["## Version History", "", "See [CHANGELOG.md](CHANGELOG.md).", "", "    ## Compatibility", "",
                        "| v4.0.0 | first |"].joined(separator: "\n")
        XCTAssertEqual(
            Self.versionHistoryProblems(in: markdown, heading: "## Version History"),
            ["the row `| v4.0.0 | first |` of the section `## Version History` begins with a version"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Version history section with CRLF line ends
    func testVersionCheckReadsCRLFLineEnds() {
        let markdown = ["## Version History", "", "See [CHANGELOG.md](CHANGELOG.md).", ""].joined(separator: "\r\n")
        XCTAssertEqual(Self.versionHistoryProblems(in: markdown, heading: "## Version History"), [])
    }

    // spec-example: che-word-mcp-tool-count-docs / Tool section with CRLF line ends
    func testCountCheckReadsCRLFLineEnds() throws {
        let markdown = ["## Available Tools (1 Total)", "### Forms (1 tools)", "| Tool | Description |", "|---|---|",
                        "| `apply_form` | Tidy a form |", ""].joined(separator: "\r\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(Self.countProblems(of: section, forms: .english, registered: nil), [])
        XCTAssertEqual(section.allTools, ["apply_form"])
    }

    // spec-example: che-word-mcp-tool-count-docs / CHANGELOG link inside an HTML block
    func testVersionCheckReportsAnHtmlBlock() {
        let markdown = ["## Version History", "", "<div>", "See [CHANGELOG.md](CHANGELOG.md).", "</div>"]
            .joined(separator: "\n")
        XCTAssertEqual(
            Self.versionHistoryProblems(in: markdown, heading: "## Version History"),
            ["<div>", "</div>"].map { "the line `\($0)` of the section `## Version History` starts with `<`" }
                + ["the section `## Version History` does not link to CHANGELOG.md"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Indented copy of the heading
    func testVersionCheckDoesNotTakeAnIndentedLineForTheHeading() {
        let markdown = ["    ## Version History", "", "See [CHANGELOG.md](CHANGELOG.md)."].joined(separator: "\n")
        XCTAssertEqual(
            Self.versionHistoryProblems(in: markdown, heading: "## Version History"),
            ["0 lines read `## Version History`; a README has exactly one version history section"])
    }

    // MARK: - Requirement: Manifest description names no version or tool count

    // spec-example: che-word-mcp-tool-count-docs / Manifest description names no version or count
    func testManifestDescriptionNamesNoVersionOrCount() throws {
        let data = try Data(contentsOf: Self.repoRoot.appendingPathComponent("mcpb/manifest.json"))
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let description = try XCTUnwrap(json["description"] as? String)
        let version = try NSRegularExpression(pattern: "\\bv?\\d+\\.\\d+(\\.\\d+)?\\b")
        let ns = description as NSString
        XCTAssertEqual(
            version.numberOfMatches(in: description, range: NSRange(location: 0, length: ns.length)), 0,
            "mcpb/manifest.json description names a version: \(description)")
        XCTAssertEqual(
            Self.statedTotals(in: description), [],
            "mcpb/manifest.json description names a tool count: \(description)")
    }

    // MARK: - Requirement: No stale tool total in instructions, skill or developer notes

    // spec-example: che-word-mcp-tool-count-docs / Server instructions state no stale tool total
    func testServerInstructionsStateNoStaleToolTotal() async throws {
        let count = await registeredToolNames().count
        let stale = Self.statedTotals(in: WordMCPServer.serverInstructions).filter { $0 != count }
        XCTAssertEqual(stale, [], "the server instructions state tool totals other than \(count)")
    }

    // spec-example: che-word-mcp-tool-count-docs / Skill description and CLAUDE.md state no stale tool total
    func testSkillDescriptionAndClaudeMdStateNoStaleToolTotal() async throws {
        let count = await registeredToolNames().count
        for file in ["skills/che-word-mcp/SKILL.md", "CLAUDE.md"] {
            let stale = Self.statedTotals(in: try read(file)).filter { $0 != count }
            XCTAssertEqual(stale, [], "\(file) states tool totals other than \(count)")
        }
    }

    // spec-example: che-word-mcp-tool-count-docs / server.json description states no stale tool total
    func testServerJsonDescriptionStatesNoStaleToolTotal() async throws {
        let count = await registeredToolNames().count
        let data = try Data(contentsOf: Self.repoRoot.appendingPathComponent("server.json"))
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let description = try XCTUnwrap(json["description"] as? String)
        XCTAssertEqual(
            Self.statedTotals(in: description).filter { $0 != count }, [],
            "server.json description states a tool total other than \(count): \(description)")
    }

    // spec-example: che-word-mcp-tool-count-docs / Forms that are stated tool totals
    func testFormsThatAreStatedToolTotals() {
        for (text, expected) in [
            ("148 tools", 148), ("245 Tools", 245), ("245 MCP tools", 245), ("245 MCP Tools", 245),
            ("245 工具", 245), ("245 個工具", 245), ("245 MCP 工具", 245), ("245tools", 245),
            ("245 個 MCP 工具", 245), ("245 個MCP工具", 245),
        ] {
            XCTAssertEqual(Self.statedTotals(in: text), [expected], "`\(text)` states the tool total \(expected)")
        }
    }

    /// A number too large to hold is not dropped: it is reported as a total that differs.
    func testANumberTooLargeToHoldIsStillAStatedTotal() {
        XCTAssertEqual(Self.statedTotals(in: "99999999999999999999 tools"), [Int.max])
    }

    // spec-example: che-word-mcp-tool-count-docs / Forms that are not stated tool totals
    func testFormsThatAreNotStatedToolTotals() {
        for text in ["1 tool", "Core (6):", "v3.10.0", "3 toolbars", "3 toolsets", "3.10 tools", "245  tools", "２４５ 工具"] {
            XCTAssertEqual(Self.statedTotals(in: text), [], "`\(text)` states no tool total")
        }
    }

    // MARK: - Requirement: Release pre-flight runs the documentation tests

    // spec-example: che-word-mcp-tool-count-docs / Pre-flight filter of the release script
    func testPreflightFilterOfTheReleaseScript() throws {
        let lines = try read("scripts/release.sh").components(separatedBy: "\n")
        let assignments = lines.filter { $0.hasPrefix("PREFLIGHT_TESTS=") }
        XCTAssertEqual(assignments.count, 1, "scripts/release.sh must assign PREFLIGHT_TESTS exactly once")
        let assignment = try XCTUnwrap(assignments.first)
        XCTAssertTrue(
            assignment.hasPrefix("PREFLIGHT_TESTS='") && assignment.hasSuffix("'"),
            "the assignment must read PREFLIGHT_TESTS='A|B|…': \(assignment)")
        let names = assignment.dropFirst("PREFLIGHT_TESTS='".count).dropLast()
            .components(separatedBy: "|")
        XCTAssertEqual(
            names.sorted(),
            ["Issue211VersionConsistencyTests", "Issue306ToolCountDocsTests", "Issue308DirectModeListTests",
             "Issue312DocAccuracyTests", "ScriptPipelineParityTests"],
            "PREFLIGHT_TESTS must name exactly the five classes of the requirement")

        let testsDirectory = Self.repoRoot.appendingPathComponent("Tests/CheWordMCPTests")
        let sources = try FileManager.default.contentsOfDirectory(at: testsDirectory, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" }
            .map { try String(contentsOf: $0, encoding: .utf8) }
        for name in names {
            XCTAssertTrue(
                sources.contains {
                    $0.range(of: "(?m)^final class \(name): XCTestCase", options: .regularExpression) != nil
                },
                "PREFLIGHT_TESTS names \(name), which is not a test class under Tests/CheWordMCPTests")
        }

        let commands = lines.indices.filter { lines[$0].hasPrefix("swift test --package-path \"$BUILD_TREE\"") }
        XCTAssertEqual(commands.count, 1, "scripts/release.sh must run swift test on $BUILD_TREE exactly once")
        let command = try XCTUnwrap(commands.first)
        XCTAssertEqual(
            lines[command], "swift test --package-path \"$BUILD_TREE\" --filter \"$PREFLIGHT_TESTS\" \\",
            "the pre-flight command must read exactly this, continued on the next line")
        let next = command + 1 < lines.count ? lines[command + 1] : ""
        XCTAssertNotNil(
            next.range(of: "^ +\\|\\| \\{ echo \"[^\"]*\" >&2; exit 3; \\}\\z", options: .regularExpression),
            "the line after the pre-flight must be `|| { echo \"…\" >&2; exit 3; }`: \(next)")
        let assigned = try XCTUnwrap(lines.firstIndex { $0.hasPrefix("PREFLIGHT_TESTS=") })
        let firstBuild = try XCTUnwrap(
            lines.firstIndex { $0.contains("swift build") }, "scripts/release.sh has no `swift build` line")
        XCTAssertLessThan(assigned, command, "PREFLIGHT_TESTS must be assigned before the pre-flight runs")
        XCTAssertLessThan(command, firstBuild, "the pre-flight must run before the first `swift build`")
    }

    // spec-example: che-word-mcp-tool-count-docs / Failing pre-flight stops the release before the build
    func testFailingPreflightStopsTheReleaseBeforeTheBuild() throws {
        let run = try runReleaseScript(swiftTestStatus: 1)
        XCTAssertEqual(run.status, 3, "the script must stop with exit status 3; it printed:\n\(run.output)")
        XCTAssertEqual(run.swiftCalls.count, 1, "swift must be called once, for the tests: \(run.swiftCalls)")
        let call = try XCTUnwrap(run.swiftCalls.first)
        XCTAssertEqual(call.count, 5, "the call must be `test --package-path <tree> --filter <classes>`: \(call)")
        guard call.count == 5 else { return }
        XCTAssertEqual([call[0], call[1], call[3]], ["test", "--package-path", "--filter"])
        XCTAssertEqual(
            call[4].components(separatedBy: "|").sorted(),
            ["Issue211VersionConsistencyTests", "Issue306ToolCountDocsTests", "Issue308DirectModeListTests",
             "Issue312DocAccuracyTests", "ScriptPipelineParityTests"],
            "the tests the script asks swift to run")
        // The tree the tests run on is the isolated one: a working tree of the temporary
        // repository other than its main one, checked out at the commit being released and
        // not on a branch, holding the committed script. Each fact is one git answered: a
        // question git could not answer leaves its field empty, and the comparison fails.
        XCTAssertEqual(run.tree.path, call[2])
        XCTAssertFalse(run.tree.topLevel.isEmpty, "git must name the working tree of \(call[2])")
        XCTAssertNotEqual(run.tree.topLevel, run.repositoryTopLevel, "the tests must not run on the repository itself")
        XCTAssertEqual(run.tree.gitDirectory, run.repositoryGitDirectory, "the tree must be a working tree of the temporary repository")
        XCTAssertEqual(run.tree.head, run.repositoryHead, "the tree must be checked out at the commit being released")
        XCTAssertTrue(run.tree.detached, "the isolated tree is checked out at a commit, not on a branch")
        XCTAssertTrue(run.tree.hasScript, "the isolated tree holds scripts/release.sh")
    }

    // spec-example: che-word-mcp-tool-count-docs / Passing pre-flight is followed by the build
    func testPassingPreflightIsFollowedByTheBuild() throws {
        let run = try runReleaseScript(swiftTestStatus: 0)
        XCTAssertEqual(run.swiftCalls.count, 2, "swift must be called for the tests and then for the build: \(run.swiftCalls)\n\(run.output)")
        XCTAssertEqual(run.swiftCalls.first?.first, "test")
        XCTAssertEqual(run.swiftCalls.last?.first, "build")
        XCTAssertEqual(run.status, 7, "the script must end with the status the stand-in gives `swift build`:\n\(run.output)")
    }

    /// Neither a `GIT_DIR` nor a `BASH_ENV` in the environment the fixture inherits may reach its
    /// child processes: they work on the temporary repository only. The variable is put in the dictionary handed to
    /// the fixture, not in the environment of the test process.
    func testReleaseFixtureKeepsInheritedVariablesOut() throws {
        let decoy = FileManager.default.temporaryDirectory
            .appendingPathComponent("che-word-mcp-decoy-\(UUID().uuidString).git")
        defer { try? FileManager.default.removeItem(at: decoy) }
        var inherited = ProcessInfo.processInfo.environment
        inherited["GIT_DIR"] = decoy.path
        let startup = FileManager.default.temporaryDirectory
            .appendingPathComponent("che-word-mcp-bash-env-\(UUID().uuidString).sh")
        defer { try? FileManager.default.removeItem(at: startup) }
        try "echo BASH_ENV_WAS_READ\n".write(to: startup, atomically: true, encoding: .utf8)
        inherited["BASH_ENV"] = startup.path
        let run = try runReleaseScript(swiftTestStatus: 1, inherited: inherited)
        XCTAssertEqual(run.status, 3, run.output)
        XCTAssertFalse(FileManager.default.fileExists(atPath: decoy.path), "git must not have been pointed at \(decoy.path)")
        XCTAssertFalse(run.output.contains("BASH_ENV_WAS_READ"), run.output)
    }

    private struct FixtureFailure: Error, CustomStringConvertible {
        let description: String
    }

    private struct ReleaseRun {
        /// What git answered about the tree the `swift` stand-in was asked to test; a field
        /// git could not answer stays empty or false.
        struct Tree {
            var path = ""
            var topLevel = ""
            var gitDirectory = ""
            var head = ""
            var detached = false
            var hasScript = false
        }

        let status: Int32
        /// One entry for each call of the `swift` stand-in: its arguments.
        let swiftCalls: [[String]]
        let tree: Tree
        let repositoryTopLevel: String
        let repositoryGitDirectory: String
        let repositoryHead: String
        let output: String
    }

    /// Runs a copy of `scripts/release.sh` for version 9.9.9 in a temporary repository whose
    /// version files say 9.9.9, with stand-ins for `swift`, `xcrun` and `gh` first on PATH.
    /// The `swift` stand-in records its arguments, ends `swift test` with `swiftTestStatus`
    /// and fails every other call, so nothing is built, signed or published. No `GIT_`
    /// variable of `inherited` reaches the child processes, so that git works on the
    /// temporary repository and on nothing else.
    private func runReleaseScript(
        swiftTestStatus: Int, inherited: [String: String] = ProcessInfo.processInfo.environment
    ) throws -> ReleaseRun {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent("che-word-mcp-release-\(UUID().uuidString)")
        let repo = root.appendingPathComponent("repo")
        let stubs = root.appendingPathComponent("stubs")
        let callLog = root.appendingPathComponent("swift-calls.log")
        let treeLog = root.appendingPathComponent("tree.log")
        defer { try? files.removeItem(at: root) }
        for directory in ["scripts", "Sources/CheWordMCP", "mcpb"] {
            try files.createDirectory(at: repo.appendingPathComponent(directory), withIntermediateDirectories: true)
        }
        try files.createDirectory(at: stubs, withIntermediateDirectories: true)
        try files.copyItem(
            at: Self.repoRoot.appendingPathComponent("scripts/release.sh"),
            to: repo.appendingPathComponent("scripts/release.sh"))
        let fixture = [
            "Sources/CheWordMCP/Server.swift": "static let serverVersion = \"9.9.9\"\n",
            "mcpb/manifest.json": "{\"version\": \"9.9.9\"}\n",
            "server.json": "{\"version\": \"9.9.9\", \"packages\": [{\"version\": \"9.9.9\", "
                + "\"identifier\": \"https://example.invalid/v9.9.9/CheWordMCP\"}]}\n",
        ]
        for (path, text) in fixture {
            try text.write(to: repo.appendingPathComponent(path), atomically: true, encoding: .utf8)
        }
        // Each fact about the tree is written only when git answered the question.
        let swiftStandIn = [
            "#!/bin/bash",
            "( IFS=$'\\t'; echo \"$*\" ) >> \"$STUB_SWIFT_LOG\"",
            "if [ \"$1\" = test ]; then",
            "  { echo \"path:$3\"",
            "    top=$(git -C \"$3\" rev-parse --show-toplevel) && echo \"top:$top\"",
            "    common=$(git -C \"$3\" rev-parse --path-format=absolute --git-common-dir) && echo \"common:$common\"",
            "    head=$(git -C \"$3\" rev-parse --verify HEAD) && echo \"head:$head\"",
            "    if [ -n \"$head\" ] && ! git -C \"$3\" symbolic-ref -q HEAD >/dev/null; then echo detached; fi",
            "    if [ -f \"$3/scripts/release.sh\" ]; then echo has-script; fi",
            "  } >> \"$STUB_TREE_LOG\" 2>/dev/null",
            "  exit \"$STUB_SWIFT_TEST_STATUS\"",
            "fi",
            "exit 7",
        ].joined(separator: "\n") + "\n"
        let standIns = ["xcrun": "#!/bin/bash\nexit 0\n", "gh": "#!/bin/bash\nexit 1\n", "swift": swiftStandIn]
        for (name, text) in standIns {
            let url = stubs.appendingPathComponent(name)
            try text.write(to: url, atomically: true, encoding: .utf8)
            try files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        }
        // No GIT_ variable reaches git: GIT_DIR, GIT_WORK_TREE or GIT_INDEX_FILE would point
        // it at another repository than the temporary one.
        // The child processes get a closed list of variables, so that nothing else of the
        // inherited environment can change what bash or git do: no GIT_ variable, no BASH_ENV,
        // no exported function, no SHELLOPTS.
        var environment = inherited.filter { ["PATH", "HOME", "TMPDIR", "LANG", "DEVELOPER_DIR"].contains($0.key) }
        environment["PATH"] = stubs.path + ":" + (environment["PATH"] ?? "/usr/bin:/bin")
        environment["GIT_CONFIG_GLOBAL"] = "/dev/null"
        environment["GIT_CONFIG_NOSYSTEM"] = "1"
        environment["STUB_SWIFT_LOG"] = callLog.path
        environment["STUB_TREE_LOG"] = treeLog.path
        environment["STUB_SWIFT_TEST_STATUS"] = String(swiftTestStatus)
        environment["NOTARY_PROFILE"] = "stand-in"

        func run(_ arguments: [String]) throws -> (status: Int32, output: String) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = arguments
            process.currentDirectoryURL = repo
            process.environment = environment
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return (process.terminationStatus, String(decoding: data, as: UTF8.self))
        }
        func prepare(_ arguments: [String]) throws -> String {
            let result = try run(arguments)
            guard result.status == 0 else {
                throw FixtureFailure(description: "\(arguments.joined(separator: " ")) failed: \(result.output)")
            }
            return result.output.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        func resolved(_ path: String) -> String {
            path.isEmpty ? "" : URL(fileURLWithPath: path).resolvingSymlinksInPath().path
        }
        _ = try prepare(["git", "init", "-q"])
        // The repository git now works on must be the temporary one, before anything is added.
        let topLevel = resolved(try prepare(["git", "rev-parse", "--show-toplevel"]))
        guard topLevel == resolved(repo.path) else {
            throw FixtureFailure(description: "git works on \(topLevel), not on the temporary repository")
        }
        _ = try prepare(["git", "add", "-A"])
        _ = try prepare(["git", "-c", "user.name=test", "-c", "user.email=test@example.invalid",
                         "commit", "-q", "-m", "fixture"])
        let head = try prepare(["git", "rev-parse", "--verify", "HEAD"])
        let gitDirectory = resolved(try prepare(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"]))

        let result = try run(["bash", "scripts/release.sh", "9.9.9"])
        let calls = ((try? String(contentsOf: callLog, encoding: .utf8)) ?? "")
            .split(separator: "\n").map { $0.components(separatedBy: "\t") }
        var tree = ReleaseRun.Tree()
        for line in ((try? String(contentsOf: treeLog, encoding: .utf8)) ?? "").split(separator: "\n") {
            if line.hasPrefix("path:") { tree.path = String(line.dropFirst(5)) }
            if line.hasPrefix("top:") { tree.topLevel = resolved(String(line.dropFirst(4))) }
            if line.hasPrefix("common:") { tree.gitDirectory = resolved(String(line.dropFirst(7))) }
            if line.hasPrefix("head:") { tree.head = String(line.dropFirst(5)) }
            if line == "detached" { tree.detached = true }
            if line == "has-script" { tree.hasScript = true }
        }
        return ReleaseRun(
            status: result.status, swiftCalls: calls, tree: tree, repositoryTopLevel: topLevel,
            repositoryGitDirectory: gitDirectory, repositoryHead: head, output: result.output)
    }
}
