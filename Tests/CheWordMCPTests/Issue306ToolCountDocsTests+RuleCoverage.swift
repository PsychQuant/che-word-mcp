import XCTest
@testable import CheWordMCP

/// Rules the requirement states and no Example shows (#339, item 18): each test here fails when
/// the rule it names is taken out. `scripts/tests/docs-check-mutations.py` does that.
extension Issue306ToolCountDocsTests {

    private func openConstruct(_ lines: String...) -> Issue308DirectModeListTests.OpenConstruct? {
        Issue308DirectModeListTests.openConstruct(after: lines[...])
    }

    private func countProblems(_ lines: [String], forms: CountForms = .english) throws -> [String] {
        let section = try XCTUnwrap(Self.toolSection(
            of: lines.joined(separator: "\n"),
            sectionPrefix: forms.totalForm == CountForms.chinese.totalForm ? "## 可用工具" : "## Available Tools"))
        return Self.countProblems(of: section, forms: forms, registered: nil)
    }

    private static let toolTable = ["| Tool | Description |", "|---|---|", "| `apply_form` | Tidy a form |"]

    func testAFenceLineMayBeIndentedByThreeSpaces() {
        XCTAssertEqual(openConstruct("   ```", "text"), .fence)
        XCTAssertNil(openConstruct("    ```", "text"), "four spaces make the line code, not a fence")
        XCTAssertNil(openConstruct("```", "   ```"))
        XCTAssertEqual(openConstruct("```", "    ```"), .fence)
    }

    func testWhatClosesABlockFencedWithTildes() {
        XCTAssertNil(openConstruct("~~~", "~~~~ \t"))
        for line in ["```", "~~", "~~~ text"] {
            XCTAssertEqual(openConstruct("~~~", line), .fence, "`\(line)` does not close a block opened by `~~~`")
        }
    }

    func testABacktickLineWithAnotherBacktickOpensNoFence() {
        XCTAssertNil(openConstruct("``` a`b"))
        XCTAssertEqual(openConstruct("~~~ a`b"), .fence, "the rule holds for backticks only")
    }

    func testALabelWithFullWidthBracketsOrDigitsIsRefused() throws {
        for label in ["Core（1）：", "Core（1）", "Core (１):", "Core (１)"] {
            XCTAssertEqual(
                try countProblems(["## Available Tools (1 Total)", "### Forms (1 tools)", label, ""] + Self.toolTable),
                ["the line `\(label)` looks like a sub-table label but is not written as one: `(N)`, `(N, …)` or `(N，…)` and a closing `:` or `：`"])
        }
    }

    func testASeparatorRowMayHoldColons() throws {
        XCTAssertEqual(
            try countProblems(["## Available Tools (1 Total)", "### Forms (1 tools)", "| Tool | Description | Since |",
                               "|:---|:-:|--:|", "| `apply_form` | Tidy a form | v3.21.0 |"]), [])
    }

    func testTheChineseTotalIsWrittenInOneForm() throws {
        for heading in ["## 可用工具（1 個）", "## 可用工具 (共 1 個)", "## 可用工具（共1個）", "## 可用工具（共 1 個工具）"] {
            XCTAssertEqual(
                try countProblems([heading, "### 表單 (1 個)"] + Self.toolTable, forms: .chinese),
                ["the section heading `\(heading)` states no total in the form `（共 N 個）`"])
        }
        XCTAssertEqual(try countProblems(["## 可用工具（共 1 個）", "### 表單 (1 個)"] + Self.toolTable, forms: .chinese), [])
    }

    func testAHeadingOfAnyLevelMayStandDirectlyUnderATable() throws {
        for heading in ["### Notes", "#### Notes", "##### Notes", "###### Notes"] {
            XCTAssertEqual(
                try countProblems(["## Available Tools (1 Total)", "### Forms (1 tools)"] + Self.toolTable + [heading]), [], heading)
        }
        let line = "####### Notes"
        XCTAssertEqual(
            try countProblems(["## Available Tools (1 Total)", "### Forms (1 tools)"] + Self.toolTable + [line]),
            ["the line `\(line)` stands directly under a table: a table is followed by a blank line or a heading"])
    }

    // MARK: - Version rows

    private func versionProblems(_ row: String) -> [String] {
        Self.versionHistoryProblems(
            in: ["## Version History", "", "See [CHANGELOG.md](CHANGELOG.md).", "", row].joined(separator: "\n"),
            heading: "## Version History")
    }

    func testAFirstCellThatIsNotAVersion() {
        for cell in ["13+", "v4", "macOS 13.0", "4.x", ".5"] {
            XCTAssertEqual(versionProblems("| \(cell) | Supported |"), [], cell)
        }
    }

    func testAVersionInNestedQuotes() {
        for row in ["> > | 4.0.0 | New |", ">>| v4.0.0 | New |"] {
            XCTAssertEqual(versionProblems(row), ["the row `\(row)` of the section `## Version History` begins with a version"])
        }
    }

    /// Item 17 of #339.
    func testAVersionInFullWidthDigits() {
        for row in ["| ４.０.０ | New |", "| v４.0 | New |", "| 4.０ | New |"] {
            XCTAssertEqual(versionProblems(row), ["the row `\(row)` of the section `## Version History` begins with a version"])
        }
    }
}
