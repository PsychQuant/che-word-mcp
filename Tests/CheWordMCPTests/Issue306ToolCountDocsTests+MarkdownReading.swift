import XCTest
@testable import CheWordMCP

/// The tests that read both READMEs a second time with a Markdown parser (#339); see
/// `MarkdownReading`. They are an extension of the class the release pre-flight names, so that a
/// release runs them too.
extension Issue306ToolCountDocsTests {

    // MARK: - Both READMEs

    func testMarkdownParserReadsTheToolSectionsAsTheLineRulesDo() throws {
        for (file, prefix) in [("README.md", "## Available Tools"), ("README_zh-TW.md", "## 可用工具")] {
            let markdown = try read(file)
            let section = try XCTUnwrap(Self.toolSection(of: markdown, sectionPrefix: prefix), file)
            XCTAssertEqual(MarkdownReading(markdown).toolSectionProblems(section), [], file)
        }
    }

    func testMarkdownParserReadsTheVersionHistorySectionsAsTheLineRulesDo() throws {
        for (file, heading) in [("README.md", "## Version History"), ("README_zh-TW.md", "## 版本歷史")] {
            XCTAssertEqual(MarkdownReading(try read(file)).versionHistoryProblems(heading: heading), [], file)
        }
    }

    func testMarkdownParserReadsTheDirectModeTableAsTheLineRulesDo() throws {
        let markdown = try read("README.md")
        let byRules = Issue308DirectModeListTests.checkDirectModeTable(in: markdown)
        let count = try XCTUnwrap(byRules.stated)
        XCTAssertEqual(MarkdownReading(markdown).directModeProblems(count: count, tools: byRules.tools), [])
    }

    // MARK: - The tool section

    private static let table = ["| Tool | Description |", "|---|---|", "| `apply_form` | Tidy a form |"]
    private static let sectionLines = ["## Available Tools (1 Total)", "", "### Forms (1 tools)", ""] + table

    /// What the line rules and the parser find in a tool section of the `README.md` forms.
    private func problems(
        _ lines: [String], file: StaticString = #filePath, line: UInt = #line
    ) throws -> (rules: [String], parser: [String]) {
        let markdown = lines.joined(separator: "\n")
        let section = try XCTUnwrap(
            Self.toolSection(of: markdown, sectionPrefix: "## Available Tools"), file: file, line: line)
        return (Self.countProblems(of: section, forms: .english, registered: nil),
                MarkdownReading(markdown).toolSectionProblems(section))
    }

    func testParserAgreesOnASectionWrittenInTheAllowedForm() throws {
        for section in [
            Self.sectionLines,
            Self.sectionLines + ["", "## Next"],
            // A label directly above its table, as in both READMEs: the parser gives such a paragraph
            // no position, and the lines of one behind other lines do not count.
            ["## Available Tools (1 Total)", "### Forms (1 tools)", "Core (1, **v3.11.0**):"] + Self.table,
            ["## Available Tools (1 Total)", "### Forms (1 tools)", "Core (1):", ""] + Self.table,
            ["## Available Tools (1 Total)", "### Forms (1 tools)", "[a]: http://x.invalid", "Core (1):"] + Self.table,
            ["## Available Tools (1 Total)", "### Forms (1 tools)", "See [a](http://x.invalid \"one", "two\").", "Core (1):"] + Self.table,
            ["## Available Tools (1 Total)", "### Forms (1 tools)", "Core (1, [#4][i4], [#5]):"] + Self.table
                + ["", "[i4]: http://x.invalid/4", "[#5]: http://x.invalid/5"],
            // Prose that holds a number in brackets.
            ["## Available Tools (1 Total)", "### Forms (1 tools)", "#### Notes (2024)", "See [issue (2)](http://x.invalid)", ""]
                + Self.table,
            // Opened and closed again, or shown open: nothing is hidden.
            ["<details>", "", "More", "", "</details>", ""] + Self.sectionLines,
            ["<details open>", ""] + Self.sectionLines + ["", "## Next", "", "</details>"],
            ["<!-- <details> -->", ""] + Self.sectionLines,
            ["<details title=\"a > b\" open>", ""] + Self.sectionLines,
            ["- Note <details><summary>s</summary>", "", "  text", "", "  </details>", ""] + Self.sectionLines,
        ] {
            let found = try problems(section)
            XCTAssertEqual(found.rules, [], section.joined(separator: "\n"))
            XCTAssertEqual(found.parser, [], section.joined(separator: "\n"))
        }
    }

    /// Item 1 of #339: a heading written by underlining ends a section for a reader.
    // spec-example: che-word-mcp-tool-count-docs / Underlined heading behind the tool table
    func testParserReportsAnUnderlinedHeading() throws {
        for (title, underline) in [("Notes", "-----"), ("Notes", "=="), ("Core (1):", "---")] {
            let found = try problems(Self.sectionLines + ["", title, underline])
            XCTAssertEqual(
                found.parser,
                ["the text `\(title)` is read as a heading because a line of `-` or `=` underlines it: write headings with `#`"])
        }
        XCTAssertEqual(try problems(Self.sectionLines + ["", "Notes", "-----"]).rules, [])
        // The heading is named, not the line of the definition above it.
        XCTAssertEqual(
            try problems(Self.sectionLines + ["", "[a]: http://x.invalid", "Notes", "---"]).parser,
            ["the text `Notes` is read as a heading because a line of `-` or `=` underlines it: write headings with `#`"])
    }

    /// Item 2 of #339: blocks other than a fence or a comment that keep a section from the reader.
    // spec-example: che-word-mcp-tool-count-docs / Tool section inside a closed details element
    func testParserReportsASectionInsideAnHtmlBlock() throws {
        let heading = Self.sectionLines[0]
        for opener in ["<pre>", "<div>", "<details>"] {
            let found = try problems([opener] + Self.sectionLines)
            XCTAssertEqual(found.rules, [], opener)
            XCTAssertTrue(
                found.parser.contains("the line `\(heading)` is written as a heading but not read as one: it stands inside an HTML block or a code block"),
                "\(opener): \(found.parser)")
        }
        let paragraphAboveATable = ["Intro", "| A |", "|---|", "| 1 |", ""]  // a paragraph without a position
        for opener in ["<details>", "<DETAILS class=\"is open now\">", "Text <details>"] {
            for before in [[], paragraphAboveATable] {
                let found = try problems(before + [opener, ""] + Self.sectionLines)
                XCTAssertEqual(found.rules, [], opener)
                XCTAssertEqual(
                    found.parser, ["`Available Tools (1 Total)` stands inside a `<details>` block, which a reader sees closed"], opener)
            }
        }
        // Opened behind the heading, around a table.
        XCTAssertEqual(
            try problems(["## Available Tools (1 Total)", "### Forms (1 tools)", "Text <details>", ""] + Self.table).parser,
            ["a table stands inside a `<details>` block, which a reader sees closed"])
    }

    /// Neither reading looks into HTML, so an HTML block in the tool section is refused.
    func testParserReportsAnHtmlBlockInTheToolSection() throws {
        for block in ["<h2>Next</h2>", "<p>Core (9):</p>", "<table><tr><td><code>get_text</code></td></tr></table>"] {
            let found = try problems(Self.sectionLines + ["", block])
            XCTAssertEqual(found.rules, [], block)
            let problem = ["the tool section holds the HTML block `\(block)`, which neither reading looks into"]
            XCTAssertEqual(found.parser, problem)
            XCTAssertEqual(try problems(Self.sectionLines + ["", "- Item", "", "  \(block)"]).parser, problem, "in a list item")
        }
    }

    /// Item 3 of #339: a table of another valid form is refused by the line rules, and the
    /// parser names the tool a reader sees in it.
    func testParserReportsAToolOnlyAReaderSees() throws {
        let unread = "a reader sees `classify_form` in a table of the tool section, where the line rules do not read it"
        for row in [" | `classify_form` | Read a form |", "`classify_form` | Read a form", "| `classify_form` | Read a form"] {
            let found = try problems(Self.sectionLines + [row])
            XCTAssertFalse(found.rules.isEmpty, row)
            XCTAssertEqual(found.parser, [unread], row)
        }
    }

    func testParserReportsAToolNoReaderSees() throws {
        let found = try problems(Self.sectionLines + ["", "<div>"] + Self.table)
        XCTAssertEqual(found.parser.last, "the line rules read `apply_form` in a table of the tool section, where a reader does not see it")
    }

    /// Item 14 of #339: labels the line rules set aside, as headings, or do not recognise.
    // spec-example: che-word-mcp-tool-count-docs / Label written as a heading or with underscores
    func testParserReportsALabelInAnotherForm() throws {
        for label in ["#### Core (9):", "###### Core (9, **v3.11.0**):"] {
            let found = try problems(["## Available Tools (1 Total)", "### Forms (1 tools)", label] + Self.table)
            XCTAssertEqual(found.rules, [], label)
            let shown = label.contains("v3") ? "Core (9, v3.11.0):" : "Core (9):"
            XCTAssertEqual(
                found.parser, ["the heading `\(shown)` reads like a sub-table label: a label is a line of text, not a heading"])
        }
        for label in ["__Core (2):__", "<b>Core (2):</b>"] {
            // Directly above the table, as the READMEs write labels; above a blank line; under a text.
            for lines in [[label], [label, ""], ["Text", label]] {
                let found = try problems(["## Available Tools (1 Total)", "### Forms (1 tools)"] + lines + Self.table)
                XCTAssertEqual(found.rules, [], label)
                XCTAssertEqual(found.parser, ["a reader sees the sub-table label `Core (2):`, which is not written as one"], "\(lines)")
            }
        }
        // Prose, as in the line rules: a heading without table rows, and a heading without a count.
        XCTAssertEqual(try problems(Self.sectionLines + ["", "### Notes", "#### Core (9):"]).parser, [])
        XCTAssertEqual(try problems(["## Available Tools (1 Total)", "### Forms (1 tools)", "#### Core"] + Self.table).parser, [])
    }

    /// Behind such a character the two readings count different lines, so nothing else is compared.
    func testParserReportsACarriageReturnOnItsOwn() throws {
        let problem = ["the line `Text\\rMore` holds a carriage return that no line feed follows"]
        XCTAssertEqual(try problems(Self.sectionLines + ["", "Text\rMore", "See (2)"]).parser, problem)
        XCTAssertEqual(versionProblems(Self.history + ["Text\rMore"]).parser, problem)
        XCTAssertEqual(MarkdownReading("Text\rMore").directModeProblems(count: 1, tools: []), problem)
        let crlf = Self.sectionLines.joined(separator: "\r\n")
        let section = try XCTUnwrap(Self.toolSection(of: crlf, sectionPrefix: "## Available Tools"))
        XCTAssertEqual(MarkdownReading(crlf).toolSectionProblems(section), [])
    }

    // MARK: - The version history section

    private static let history = ["## Version History", "", "See [CHANGELOG.md](CHANGELOG.md).", ""]

    private func versionProblems(_ lines: [String]) -> (rules: [String], parser: [String]) {
        let markdown = lines.joined(separator: "\n")
        return (Self.versionHistoryProblems(in: markdown, heading: "## Version History"),
                MarkdownReading(markdown).versionHistoryProblems(heading: "## Version History"))
    }

    func testParserReadsTheVersionHistorySection() {
        let other = ["| Tool | Since |", "|---|---|", "| `apply_form` | v3.21.0 |"]
        XCTAssertEqual(versionProblems(Self.history + other + ["", "- Item", "", "  ### Heading in it", "", "## Next"]).parser, [])
        let underlined = versionProblems(Self.history + ["Compatibility", "---", "", "| 4.0.0 | macOS 13 |", "|---|---|"])
        XCTAssertTrue(
            underlined.parser.contains("the text `Compatibility` is read as a heading because a line of `-` or `=` underlines it: write headings with `#`"),
            "\(underlined.parser)")
        XCTAssertEqual(
            versionProblems(["<details>", ""] + Self.history).parser,
            ["`Version History` stands inside a `<details>` block, which a reader sees closed"])
        XCTAssertEqual(
            versionProblems(["## Version History", "", "See `[CHANGELOG.md](CHANGELOG.md)`."]).parser,
            ["a reader of the section `## Version History` finds no link to CHANGELOG.md"])
        XCTAssertEqual(
            versionProblems(["## Version History", "", "Text <details>", "", "See [CHANGELOG.md](CHANGELOG.md)."]).parser,
            ["`See CHANGELOG.md.` stands inside a `<details>` block, which a reader sees closed"])
        XCTAssertEqual(
            versionProblems(Self.history + ["Text <details>", "", "Also [CHANGELOG.md](CHANGELOG.md)."]).parser, [],
            "the first link is not hidden")
        XCTAssertEqual(
            versionProblems(Self.history + ["| ![4.0.0](badge.png) | New |", "|---|---|"]).parser, [], "a picture is not text")
    }

    /// Item 11 of #339: a version inside inline HTML, which the line rules do not recognise.
    // spec-example: che-word-mcp-tool-count-docs / Version inside inline HTML
    func testParserReportsAVersionInsideInlineHtml() {
        for cell in ["<b>v4.0.0</b>", "<a href=\"#v4\">4.0.0</a>", "&#118;4.0.0"] {
            let found = versionProblems(Self.history + ["| Version | Changes |", "|---|---|", "| \(cell) | New |"])
            XCTAssertEqual(found.rules, [], cell)
            let shown = cell.contains("href") ? "4.0.0" : "v4.0.0"
            XCTAssertEqual(
                found.parser,
                ["a reader of the section `## Version History` sees a table row that begins with the version `\(shown)`"])
        }
    }

    // MARK: - The Direct Mode table

    func testParserReadsTheDirectModeTable() {
        let countLine = "**1 tools support Direct Mode:**"
        let table = [countLine, "", "| Category | Tools |", "|---|---|", "| Read content | `get_text` |"]
        func problems(_ lines: [String]) -> (rules: [String], parser: [String]) {
            let markdown = lines.joined(separator: "\n")
            let checked = Issue308DirectModeListTests.checkDirectModeTable(in: markdown)
            return (checked.problems,
                    MarkdownReading(markdown).directModeProblems(count: checked.stated ?? -1, tools: checked.tools))
        }
        XCTAssertEqual(problems(table).parser, [])
        // The table may stand directly under the count line, and the line under other text.
        for lines in [[countLine] + table.dropFirst(2), ["Text"] + table, ["[a]: http://x.invalid"] + table,
                      ["1 tools support Direct Mode:", ""] + table] {
            let found = problems(lines)
            XCTAssertEqual(found.rules, [], "\(lines)")
            XCTAssertEqual(found.parser, [], "\(lines)")
        }
        for (opener, message) in [
            (["<pre>"], "a reader finds no paragraph, outside quotes, lists and HTML, that ends with the count line `\(countLine)`"),
            (["<details>", ""], "`1 tools support Direct Mode:` stands inside a `<details>` block, which a reader sees closed"),
        ] {
            let found = problems(opener + table)
            XCTAssertEqual(found.rules, [])
            XCTAssertEqual(found.parser, [message])
        }
        // A separator row with one cell: the line rules name the row, and a reader sees no table.
        XCTAssertEqual(
            problems([countLine, "", "| Category | Tools |", "| --- |", "| Read content | `get_text` |"]).parser,
            ["what a reader sees directly under the count line `\(countLine)` is not a table"])
        XCTAssertEqual(
            problems([countLine, "", "Text", ""] + table.dropFirst(2)).parser,
            ["what a reader sees directly under the count line `\(countLine)` is not a table"])
        // Backticks behind a backslash are not code.
        XCTAssertEqual(
            problems(Array(table.dropLast()) + ["| Read content | \\`get_text\\` |"]).parser,
            ["the line rules read `get_text\\` in the Direct Mode table, where a reader does not see it"])
    }
}
