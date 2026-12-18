import XCTest
@testable import CheWordMCP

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

    /// One level-3 heading of a README tool section with the tool names in the first column
    /// of the tables under it, and the sub-table labels under it.
    struct Category {
        let heading: String
        var tools: [String]
        var labels: [Label]
    }

    /// A README tool section: its heading, the tools named before the first level-3 heading
    /// (there should be none) and its categories.
    struct ToolSection {
        let heading: String
        let leadingTools: [String]
        /// Table rows whose first cell names more than one tool.
        let crowdedRows: [String]
        let categories: [Category]
        var allTools: [String] { leadingTools + categories.flatMap(\.tools) }
    }

    /// The two forms a README writes its counts in.
    struct CountForms {
        /// `tools` in `(N tools`, `個` in `(N 個`.
        let categoryNoun: String
        /// The pattern of the total in the section heading, the number as group 1.
        let totalPattern: String
        /// How the requirement writes that form: `(N Total)` or `（共 N 個）`.
        let totalForm: String

        static let english = CountForms(
            categoryNoun: "tools", totalPattern: "\\(([0-9]+) Total\\)", totalForm: "(N Total)")
        static let chinese = CountForms(
            categoryNoun: "個", totalPattern: "（共 ([0-9]+) 個）", totalForm: "（共 N 個）")
    }

    /// The tool section starts at the first line beginning with `sectionPrefix` and ends at
    /// the next level-2 heading; nil when no line begins with `sectionPrefix`. A tool row is a
    /// table row whose first cell names a tool as a backticked identifier. A sub-table label
    /// is a line that is neither a table row nor a heading, ends with `:` or `：`, and
    /// contains `(` directly followed by a number.
    static func toolSection(of markdown: String, sectionPrefix: String) -> ToolSection? {
        let lines = markdown.components(separatedBy: "\n")
        guard let start = lines.firstIndex(where: { $0.hasPrefix(sectionPrefix) }) else { return nil }
        let end = lines[(start + 1)...].firstIndex { $0.hasPrefix("## ") } ?? lines.endIndex

        var leading: [String] = []
        var crowded: [String] = []
        var categories: [Category] = []
        for line in lines[(start + 1)..<end] {
            if line.hasPrefix("### ") {
                categories.append(Category(heading: line, tools: [], labels: []))
            } else if line.hasPrefix("|") {
                let cells = line.components(separatedBy: "|")
                guard cells.count > 2 else { continue }
                let tools = backticked(in: cells[1])
                guard !tools.isEmpty else { continue }
                if tools.count > 1 { crowded.append(line) }
                if categories.isEmpty {
                    leading += tools
                } else {
                    categories[categories.count - 1].tools += tools
                    let labelCount = categories[categories.count - 1].labels.count
                    if labelCount > 0 {
                        categories[categories.count - 1].labels[labelCount - 1].rows += tools.count
                    }
                }
            } else if !categories.isEmpty, !line.hasPrefix("#"), let stated = labelCount(in: line) {
                categories[categories.count - 1].labels.append(Label(line: line, stated: stated, rows: 0))
            }
        }
        return ToolSection(
            heading: lines[start], leadingTools: leading, crowdedRows: crowded, categories: categories)
    }

    private func toolSection(of markdown: String, sectionPrefix: String) throws -> ToolSection {
        try XCTUnwrap(
            Self.toolSection(of: markdown, sectionPrefix: sectionPrefix),
            "no line starts with \(sectionPrefix)")
    }

    private static func backticked(in text: String) -> [String] {
        let regex = try! NSRegularExpression(pattern: "`([a-z][a-z0-9_]*)`")
        let ns = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length))
            .map { ns.substring(with: $0.range(at: 1)) }
    }

    /// The number a sub-table label states, or nil when `line` is not a sub-table label.
    private static func labelCount(in line: String) -> Int? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasSuffix(":") || trimmed.hasSuffix("：") else { return nil }
        return firstNumber(matching: "\\(([0-9]+)", in: trimmed)
    }

    /// The number in the first `(N <noun>` of `line`, or nil when the heading states no count
    /// in that form.
    private static func statedCount(noun: String, in line: String) -> Int? {
        firstNumber(matching: "\\(([0-9]+) " + NSRegularExpression.escapedPattern(for: noun), in: line)
    }

    private static func firstNumber(matching pattern: String, in line: String) -> Int? {
        let regex = try! NSRegularExpression(pattern: pattern)
        let ns = line as NSString
        guard let match = regex.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) else { return nil }
        return Int(ns.substring(with: match.range(at: 1)))
    }

    /// The total a section heading states in the form of `forms`, or nil.
    static func statedTotal(in heading: String, forms: CountForms) -> Int? {
        firstNumber(matching: forms.totalPattern, in: heading)
    }

    /// The stated tool totals of `text`, as the requirement "No stale tool total in
    /// instructions, skill or developer notes" defines them: a number in the digits 0 to 9 not
    /// directly preceded by such a digit or a `.`, at most one whitespace character, optionally `MCP` and one
    /// whitespace character, optionally `個`, then `tools` in any letter case not directly
    /// followed by an ASCII letter, or `工具`.
    static func statedTotals(in text: String) -> [Int] {
        let regex = try! NSRegularExpression(
            pattern: "(?<![0-9.])([0-9]+)\\s?(?:MCP\\s)?(?:個)?(?:(?i:tools)(?![A-Za-z])|工具)")
        let ns = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length))
            .compactMap { Int(ns.substring(with: $0.range(at: 1))) }
    }

    /// What is wrong with the counts of a tool section; an empty list means every category
    /// heading and sub-table label states its row count and the counts add up to the total.
    static func countProblems(of section: ToolSection, forms: CountForms) -> [String] {
        var problems: [String] = []
        if !section.leadingTools.isEmpty {
            problems.append("\(section.leadingTools.count) tool row(s) come before the first level-3 heading of the tool section")
        }
        for row in section.crowdedRows {
            problems.append("the row `\(row)` names more than one tool in its first cell")
        }
        var sum = 0
        for category in section.categories where !category.tools.isEmpty {
            if let stated = statedCount(noun: forms.categoryNoun, in: category.heading) {
                sum += stated
                if stated != category.tools.count {
                    problems.append("\(category.heading) states \(stated) but lists \(category.tools.count)")
                }
            } else {
                problems.append("the heading `\(category.heading)` states no count in the form `(N \(forms.categoryNoun)`")
            }
        }
        for category in section.categories where !category.labels.isEmpty {
            let underLabels = category.labels.reduce(0) { $0 + $1.rows }
            if underLabels != category.tools.count {
                problems.append("\(category.tools.count - underLabels) tool row(s) of `\(category.heading)` come before its first sub-table label")
            }
        }
        for label in section.categories.flatMap(\.labels) where label.stated != label.rows {
            problems.append("the label `\(label.line)` states \(label.stated) with \(label.rows) tool row(s) under it")
        }
        if let total = statedTotal(in: section.heading, forms: forms) {
            if sum != total {
                problems.append("the category counts add up to \(sum), the section heading \(section.heading) states \(total)")
            }
        } else {
            problems.append("the section heading `\(section.heading)` states no total in the form `\(forms.totalForm)`")
        }
        return problems
    }

    /// What is wrong with the version history section of a README; an empty list means there
    /// is exactly one section starting at the line `heading`, it links to `CHANGELOG.md`, and
    /// none of its table rows has a first cell that begins with a version.
    static func versionHistoryProblems(in markdown: String, heading: String) -> [String] {
        let lines = markdown.components(separatedBy: "\n")
        let starts = lines.indices.filter { lines[$0].trimmingCharacters(in: .whitespaces) == heading }
        guard starts.count == 1, let start = starts.first else {
            return ["\(starts.count) lines read `\(heading)`; a README has exactly one version history section"]
        }
        let end = lines[(start + 1)...].firstIndex { isLevel2Heading($0) } ?? lines.endIndex
        let section = lines[(start + 1)..<end]
        var problems: [String] = []
        // A link a reader can follow: outside any HTML comment, with CHANGELOG.md as its target.
        let visible = section.joined(separator: "\n")
            .replacingOccurrences(of: "<!--[\\s\\S]*?-->", with: "", options: .regularExpression)
        if visible.range(of: "\\[[^\\]]+\\]\\(CHANGELOG\\.md\\)", options: .regularExpression) == nil {
            problems.append("the section `\(heading)` does not link to CHANGELOG.md")
        }
        let link = try! NSRegularExpression(pattern: "\\[([^\\]]*)\\]\\([^)]*\\)")
        // A table row is any line with a `|`: GFM does not need the leading one.
        for row in section where row.contains("|") {
            let trimmed = row.trimmingCharacters(in: .whitespaces)
            let cells = trimmed.components(separatedBy: "|")
            let first = trimmed.hasPrefix("|") ? (cells.count > 1 ? cells[1] : "") : cells[0]
            // The link's text first, then the marks around it: `**`, backticks.
            let cell = link.stringByReplacingMatches(
                in: first, range: NSRange(location: 0, length: (first as NSString).length), withTemplate: "$1")
                .replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "`", with: "")
                .trimmingCharacters(in: .whitespaces)
            if cell.range(of: "^v?[0-9]+\\.[0-9]", options: .regularExpression) != nil {
                problems.append("the row `\(row)` of the section `\(heading)` begins with a version")
            }
        }
        return problems
    }

    /// A level-2 heading: at most three leading spaces, then `## `.
    private static func isLevel2Heading(_ line: String) -> Bool {
        let indent = line.prefix { $0 == " " }.count
        return indent <= 3 && line.dropFirst(indent).hasPrefix("## ")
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
            Self.statedTotal(in: section.heading, forms: forms), registered.count,
            "\(file): the section heading \(section.heading) does not state \(registered.count)")
        XCTAssertEqual(Self.countProblems(of: section, forms: forms), [], "\(file): the counts of the tool section")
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
        let problems = Self.countProblems(of: section, forms: .english)
        XCTAssertTrue(
            problems.contains { $0.contains("`### Forms (1 tool)`") && $0.contains("no count in the form `(N tools`") },
            "the check must report the heading as stating no count in the form `(N tools`; it reported \(problems)")
    }

    // spec-example: che-word-mcp-tool-count-docs / Label that counts one row too many
    func testCountCheckReportsALabelThatCountsOneRowTooMany() throws {
        let markdown = ["## Available Tools (1 Total)", "### Tables (1 tools)", "Core (2):", "| Tool | Description |",
                        "|---|---|", "| `insert_table` | Insert a table |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        let problems = Self.countProblems(of: section, forms: .english)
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
            Self.countProblems(of: section, forms: .english),
            ["the category counts add up to 1, the section heading ## Available Tools (3 Total) states 3"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Tool row before the first category heading
    func testCountCheckReportsAToolRowBeforeTheFirstCategoryHeading() throws {
        let markdown = ["## Available Tools (1 Total)", "| Tool | Description |", "|---|---|",
                        "| `apply_form` | Tidy a form |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        let problems = Self.countProblems(of: section, forms: .english)
        XCTAssertTrue(
            problems.contains("1 tool row(s) come before the first level-3 heading of the tool section"),
            "the check must report the tool row before the first category heading; it reported \(problems)")
    }

    // spec-example: che-word-mcp-tool-count-docs / Tool row before the first sub-table label
    func testCountCheckReportsAToolRowBeforeTheFirstSubTableLabel() throws {
        let markdown = ["## Available Tools (2 Total)", "### Tables (2 tools)", "| Tool | Description |", "|---|---|",
                        "| `insert_table` | Insert a table |", "Core (1):", "| Tool | Description |", "|---|---|",
                        "| `get_tables` | Read tables |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .english),
            ["1 tool row(s) of `### Tables (2 tools)` come before its first sub-table label"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Two tools in one first cell
    func testCountCheckReportsTwoToolsInOneFirstCell() throws {
        let row = "| `classify_form`, `apply_form` | Form tools |"
        let markdown = ["## Available Tools (2 Total)", "### Forms (2 tools)", "| Tool | Description |",
                        "|---|---|", row].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .english),
            ["the row `\(row)` names more than one tool in its first cell"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Total written with another noun
    func testCountCheckReportsATotalWrittenWithAnotherNoun() throws {
        let markdown = ["## Available Tools (1 widgets)", "### Forms (1 tools)", "| Tool | Description |",
                        "|---|---|", "| `apply_form` | Tidy a form |"].joined(separator: "\n")
        let section = try toolSection(of: markdown, sectionPrefix: "## Available Tools")
        XCTAssertEqual(
            Self.countProblems(of: section, forms: .english),
            ["the section heading `## Available Tools (1 widgets)` states no total in the form `(N Total)`"])
    }

    // spec-example: che-word-mcp-tool-count-docs / Sub-table labels of both READMEs agree with their tables
    func testSubTableLabelsOfBothReadmesAgreeWithTheirTables() throws {
        for (file, prefix, forms) in [
            ("README.md", "## Available Tools", CountForms.english),
            ("README_zh-TW.md", "## 可用工具", CountForms.chinese),
        ] {
            let section = try toolSection(of: read(file), sectionPrefix: prefix)
            XCTAssertEqual(
                section.categories.flatMap(\.labels).filter { $0.stated != $0.rows }.map(\.line), [],
                "\(file): these sub-table labels do not state the number of tool rows under them")
            XCTAssertEqual(Self.countProblems(of: section, forms: forms), [], "\(file): the counts of the tool section")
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

            let rows = text.components(separatedBy: "\n").filter {
                $0.hasPrefix("|") && $0.split(separator: "|").first?.trimmingCharacters(in: .whitespaces) == rowLabel
            }
            XCTAssertEqual(rows.count, 1, "\(file) should have exactly one `\(rowLabel)` comparison row")
            let lastCell = rows.first?.split(separator: "|").last.map(String.init) ?? ""
            let digits = lastCell.filter(\.isNumber)
            XCTAssertEqual(Int(digits), count, "\(file): the `\(rowLabel)` row ends with \(lastCell.trimmingCharacters(in: .whitespaces))")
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

    // spec-example: che-word-mcp-tool-count-docs / Version written as a code span or a link
    func testVersionCheckReportsACodeSpanAndALink() {
        let codeSpan = "| `v4.0.0` | first |"
        let link = "| [v4.1.0](CHANGELOG.md) | second |"
        let markdown = ["## Version History", "", "| Version | Notes |", "|---|---|", codeSpan, link]
            .joined(separator: "\n")
        let problems = Self.versionHistoryProblems(in: markdown, heading: "## Version History")
        XCTAssertEqual(
            problems,
            [codeSpan, link].map { "the row `\($0)` of the section `## Version History` begins with a version" },
            "the check must report both rows, and nothing else")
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
            ["the section `## Version History` does not link to CHANGELOG.md"])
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
        ] {
            XCTAssertEqual(Self.statedTotals(in: text), [expected], "`\(text)` states the tool total \(expected)")
        }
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
                sources.contains { $0.contains("final class \(name): XCTestCase") },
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
            next.range(of: "^ +\\|\\| \\{ echo \"[^\"]*\" >&2; exit 3; \\}$", options: .regularExpression),
            "the line after the pre-flight must be `|| { echo \"…\" >&2; exit 3; }`: \(next)")
        let assigned = try XCTUnwrap(lines.firstIndex { $0.hasPrefix("PREFLIGHT_TESTS=") })
        let firstBuild = try XCTUnwrap(
            lines.firstIndex { $0.contains("swift build") }, "scripts/release.sh has no `swift build` line")
        XCTAssertLessThan(assigned, command, "PREFLIGHT_TESTS must be assigned before the pre-flight runs")
        XCTAssertLessThan(command, firstBuild, "the pre-flight must run before the first `swift build`")
    }
}
