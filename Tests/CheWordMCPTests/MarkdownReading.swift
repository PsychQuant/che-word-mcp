import Foundation
import Markdown

/// che-word-mcp#339 — a second reading of a README, by a Markdown parser (`swift-markdown`).
///
/// The checks of `Issue306ToolCountDocsTests` and `Issue308DirectModeListTests` read a README
/// line by line. They are stricter than Markdown on purpose, but they know only the ways to
/// write a heading, a table or a hidden block that somebody thought of. This type reads the same
/// document as a tree and reports where the two readings differ: a heading, a tool, a label, a
/// link or a version that a reader sees and the line rules do not, or the other way round.
///
/// What stands inside HTML is not read as Markdown by either of the two, so an HTML block in the
/// tool section is refused as a whole. Labels are compared only outside lists and quotes.
///
/// It adds to the line rules and replaces none of them. The parser cannot stand in for them: it
/// drops a cell too many in a row without a word, reads `||` and `^` as merged cells, and takes a
/// line of text directly under a table for a row of it.
///
/// The parser does not say where every block stands. A paragraph directly above a table has no
/// position, and one that follows a link reference definition is placed on the line of that
/// definition. So a position is used to tell the blocks of a section, and the lines of headings
/// written with `#`, and never to quote a line of a paragraph.
///
/// Each function gives the differences it finds; an empty list means the readings agree.
struct MarkdownReading {
    private let lines: [String]
    private let blocks: [Markup]
    /// The line each block starts on, counted from 0; that of the next block with a position when
    /// the parser gives none (the table under such a paragraph starts, for the parser, where the
    /// paragraph does).
    private let starts: [Int]

    init(_ markdown: String) {
        lines = Issue308DirectModeListTests.lines(of: markdown)
        // Quotes and dashes stay as written, so that texts can be compared.
        blocks = Self.blocks(of: lines.joined(separator: "\n"))
        var next = lines.count
        starts = blocks.reversed().map { block in
            next = Self.firstLine(of: block) ?? next
            return next
        }.reversed()
    }

    // MARK: - The three places the line rules read

    /// The tool section of a README, whose line reading is `section`.
    func toolSectionProblems(_ section: Issue306ToolCountDocsTests.ToolSection) -> [String] {
        let range = section.lineRange
        guard lineEndProblems().isEmpty else { return lineEndProblems() }
        let content = blockIndices(in: range)
        var problems = headingProblems(in: range)
        for html in content.flatMap({ Self.all(HTMLBlock.self, in: blocks[$0]) }) {
            problems.append("the tool section holds the HTML block `\(html.rawHTML.trimmingCharacters(in: .newlines))`, which neither reading looks into")
        }
        problems += detailsProblems(at: content.filter { blocks[$0] is Heading || blocks[$0] is Table })
        let read = content.flatMap { Self.all(Table.self, in: blocks[$0]) }
            .flatMap(Self.bodyRows).flatMap { Self.toolNames(in: $0.child(at: 0)) }
        problems += Self.differences(read: read, byRules: section.allTools, place: "a table of the tool section")
        problems += labelProblems(in: range)
        return problems
    }

    /// The version history section of a README, which starts at the line `heading`.
    func versionHistoryProblems(heading: String) -> [String] {
        guard let range = Issue306ToolCountDocsTests.versionHistoryRange(in: lines, heading: heading) else {
            return ["not exactly one line reads `\(heading)`"]
        }
        guard lineEndProblems().isEmpty else { return lineEndProblems() }
        let content = blockIndices(in: range)
        var problems = headingProblems(in: range)
        let linked = content.filter { index in
            Self.all(Link.self, in: blocks[index]).contains { $0.destination == "CHANGELOG.md" }
        }
        if linked.isEmpty {
            problems.append("a reader of the section `\(heading)` finds no link to CHANGELOG.md")
        }
        problems += detailsProblems(at: Array(content.prefix(1)) + linked.prefix(1))
        for table in content.flatMap({ Self.all(Table.self, in: blocks[$0]) }) {
            for row in [table.head as Markup] + Self.bodyRows(of: table) {
                let text = row.child(at: 0).map(Self.shownText)?.trimmingCharacters(in: .whitespaces) ?? ""
                if text.range(of: Issue306ToolCountDocsTests.versionPattern, options: .regularExpression) != nil {
                    problems.append("a reader of the section `\(heading)` sees a table row that begins with the version `\(text)`")
                }
            }
        }
        return problems
    }

    /// The count line of the Direct Mode tools, which the line rules read as stating `count`, and
    /// the table under it, from which they read `tools`.
    func directModeProblems(count: Int, tools: [String]) -> [String] {
        guard lineEndProblems().isEmpty else { return lineEndProblems() }
        let countLine = "\(count) tools support Direct Mode:"
        // The line may stand under other lines of its paragraph, and directly above the table.
        guard let position = blocks.indices.first(where: { index in
            guard let paragraph = blocks[index] as? Paragraph, let last = Array(paragraph.children).last else { return false }
            return last is Strong && Self.shownText(of: last) == countLine
        }) else {
            return ["a reader finds no paragraph, outside quotes, lists and HTML, that ends with the count line `**\(countLine)**`"]
        }
        var problems = detailsProblems(at: [position])
        guard position + 1 < blocks.count, let table = blocks[position + 1] as? Table else {
            return problems + ["what a reader sees directly under the count line `**\(countLine)**` is not a table"]
        }
        let read = Self.bodyRows(of: table).flatMap { row in
            row.child(at: 1).map { Self.all(InlineCode.self, in: $0).map(\.code) } ?? []
        }
        problems += Self.differences(read: read, byRules: tools, place: "the Direct Mode table")
        return problems
    }

    // MARK: - What a section stands in, and where it ends

    /// A carriage return on its own ends a line for a Markdown reader and not for the line rules:
    /// behind one, the two count different lines, so nothing else is compared.
    private func lineEndProblems() -> [String] {
        lines.filter { $0.contains("\r") }.map {
            "the line `\($0.replacingOccurrences(of: "\r", with: "\\r"))` holds a carriage return that no line feed follows"
        }
    }

    /// The headings of a section as the two readings find them, the heading that ends it included.
    /// A line underlined with `-` or `=` is a heading that no line rule reads, so a section goes on
    /// behind it; a line written as a heading inside an HTML block is one that no reader sees.
    private func headingProblems(in range: Range<Int>) -> [String] {
        func isWritten(_ index: Int) -> Bool {
            lines[index].range(of: "^ {0,3}#{1,6}([ \\t]|$)", options: .regularExpression) != nil
        }
        // One inside a list item is a heading too.
        let read = Set(blocks.flatMap { Self.all(Heading.self, in: $0) }.compactMap(Self.firstLine))
        let hidden = (range.lowerBound...min(range.upperBound, lines.count - 1)).filter { isWritten($0) && !read.contains($0) }
        let underlined = blockIndices(in: range).filter { blocks[$0] is Heading && !isWritten(starts[$0]) }
        return hidden.map {
            "the line `\(lines[$0])` is written as a heading but not read as one: it stands inside an HTML block or a code block"
        } + underlined.map {
            "the text `\(Self.shownText(of: blocks[$0]))` is read as a heading because a line of `-` or `=` underlines it: write headings with `#`"
        }
    }

    /// The first of the blocks `indices` that stands in a `<details>` block a reader has to open. The
    /// parser gives the tags; what stands between them, blank lines set apart, is ordinary Markdown.
    private func detailsProblems(at indices: [Int]) -> [String] {
        var closedAtFirst: [Bool] = []  // one entry for each `<details>` that is open at this point
        for (index, block) in blocks.enumerated() {
            if indices.contains(index), closedAtFirst.contains(true) {
                let text = Self.shownText(of: block)
                let what = block is Table ? "a table" : "`\(text.isEmpty ? "a block" : text)`"
                return ["\(what) stands inside a `<details>` block, which a reader sees closed"]
            }
            for text in Self.rawHTML(in: block) {
                let shown = text.replacingOccurrences(
                    of: "(?i)<!--[\\s\\S]*?(-->|\\z)|<script[\\s\\S]*?(</script>|\\z)", with: "", options: .regularExpression)
                for tag in Self.matches(of: "(?i)</?details(?=[\\s/>])(?:[^>\"']|\"[^\"]*\"|'[^']*')*>", in: shown) {
                    if tag.hasPrefix("</") {
                        _ = closedAtFirst.popLast()
                    } else {
                        let names = tag.replacingOccurrences(of: "\"[^\"]*\"|'[^']*'", with: "", options: .regularExpression)
                        closedAtFirst.append(names.range(of: "(?i)\\sopen(?=[\\s=/>])", options: .regularExpression) == nil)
                    }
                }
            }
        }
        return []
    }

    // MARK: - Labels

    /// The lines a reader takes for a sub-table label and the line rules do not: a heading of level
    /// 4 to 6, or a line whose marks (`__`, `<b>`) hide the form of a label. Only a text that ends
    /// with a colon counts here; one that ends with a bracket, such as `Notes (2024)`, is prose. As in
    /// the line rules, labels are read under a level-3 heading that has table rows.
    private func labelProblems(in range: Range<Int>) -> [String] {
        func isLabel(_ text: String) -> Bool {
            let end = text.trimmingCharacters(in: .whitespaces)
            return (end.hasSuffix(":") || end.hasSuffix("：")) && Issue306ToolCountDocsTests.isLabelLike(end)
        }
        // What a reader sees of each line the line rules read as a label or as one written wrongly.
        // Lines are compared by their text, because a paragraph has no reliable position. Each is
        // read together with the link reference definitions of the document, so that `[#4]` is a
        // link in both texts or in neither.
        let definitions = lines.filter { $0.range(of: "^ {0,3}\\[[^\\]]+\\]:", options: .regularExpression) != nil }
        var byRules = lines[range].filter {
            $0.range(of: "^#{1,6}[ \\t]", options: .regularExpression) == nil
                && (Issue306ToolCountDocsTests.labelCount(in: $0) != nil || Issue306ToolCountDocsTests.isLabelLike($0))
        }.map { line in
            let read = Self.blocks(of: ([line, ""] + definitions).joined(separator: "\n")).first
            return read.map(Self.shownText)?.trimmingCharacters(in: .whitespaces) ?? ""
        }
        var problems: [String] = []
        var ofCategory: [String] = []  // the problems since the last level-3 heading
        var hasRows: Bool?  // nil before the first level-3 heading
        func endCategory() {
            if hasRows == true { problems += ofCategory }
            ofCategory = []
        }
        for block in blockIndices(in: range).map({ blocks[$0] }) {
            if let table = block as? Table, hasRows != nil, table.body.childCount > 0 { hasRows = true }
            if let heading = block as? Heading, heading.level <= 3 {
                endCategory()
                if heading.level == 3 { hasRows = false }
            } else if block is Heading, isLabel(Self.shownText(of: block)) {
                ofCategory.append("the heading `\(Self.shownText(of: block))` reads like a sub-table label: a label is a line of text, not a heading")
            } else if block is Paragraph {
                for text in Self.shownText(of: block).components(separatedBy: "\n") where isLabel(text) {
                    if let known = byRules.firstIndex(of: text.trimmingCharacters(in: .whitespaces)) {
                        byRules.remove(at: known)
                    } else {
                        ofCategory.append("a reader sees the sub-table label `\(text)`, which is not written as one")
                    }
                }
            }
        }
        endCategory()
        return problems
    }

    // MARK: - The tree

    private static func blocks(of markdown: String) -> [Markup] {
        Array(Document(parsing: markdown, options: .disableSmartOpts).children)
    }

    /// The blocks of the document that start inside `range`.
    private func blockIndices(in range: Range<Int>) -> [Int] {
        blocks.indices.filter { range.contains(starts[$0]) }
    }

    private static func bodyRows(of table: Table) -> [Markup] { Array(table.body.children) }

    private static func firstLine(of markup: Markup) -> Int? { markup.range.map { $0.lowerBound.line - 1 } }

    /// `markup` and everything under it that is a `Kind`, in the order of the document.
    private static func all<Kind: Markup>(_ kind: Kind.Type, in markup: Markup) -> [Kind] {
        ((markup as? Kind).map { [$0] } ?? []) + markup.children.flatMap { all(kind, in: $0) }
    }

    /// The HTML in `markup`, blocks and tags inside text alike, in the order of the document.
    private static func rawHTML(in markup: Markup) -> [String] {
        if let block = markup as? HTMLBlock { return [block.rawHTML] }
        if let tag = markup as? InlineHTML { return [tag.rawHTML] }
        return markup.children.flatMap(rawHTML)
    }

    /// The text a reader sees: the words and the code, without the marks and tags around them and
    /// without the description of a picture.
    private static func shownText(of markup: Markup) -> String {
        if let text = markup as? Text { return text.string }
        if let code = markup as? InlineCode { return code.code }
        if markup is SoftBreak || markup is LineBreak { return "\n" }
        if markup is Image { return "" }
        return markup.children.map(shownText).joined()
    }

    /// The code spans of a cell that are written like the name of a tool.
    private static func toolNames(in cell: Markup?) -> [String] {
        guard let cell else { return [] }
        return all(InlineCode.self, in: cell).map(\.code)
            .filter { $0.range(of: "^[a-z][a-z0-9_]*\\z", options: .regularExpression) != nil }
    }

    private static func matches(of pattern: String, in text: String) -> [String] {
        let ns = text as NSString
        return try! NSRegularExpression(pattern: pattern)
            .matches(in: text, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range) }
    }

    /// How the names a reader sees in the tables differ from the ones the line rules collect.
    private static func differences(read: [String], byRules: [String], place: String) -> [String] {
        read.difference(from: byRules).map { change in
            switch change {
            case .insert(_, let name, _): return "a reader sees `\(name)` in \(place), where the line rules do not read it"
            case .remove(_, let name, _): return "the line rules read `\(name)` in \(place), where a reader does not see it"
            }
        }
    }
}
