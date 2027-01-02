import Foundation
import OOXMLSwift

/// #282: the read and search tools return the text with the tracked changes
/// accepted. These helpers let their results say so, and let a search say that
/// a match depends on a change nobody has accepted yet.
enum PendingRevisionHints {
    /// The changes in one paragraph that wait for a decision, its mark included.
    static func count(in paragraph: Paragraph) -> Int {
        // A deleted or moved mark read from a file is not a Revision.
        let marks = paragraph.properties.markRunProperties?.rawChildren ?? []
        return paragraph.revisions.count + marks.filter { ["del", "moveFrom", "moveTo"].contains($0.name) }.count
    }

    /// The paragraph with the text that a pending change removes taken out of
    /// its runs, for a tool that reads the runs one by one. `getText()` leaves
    /// that text out itself (ooxml-swift 3.23.0).
    static func shown(_ paragraph: Paragraph) -> Paragraph {
        let removed = Set(paragraph.revisions.filter { $0.type == .deletion || $0.type == .moveFrom }.map(\.id))
        guard !removed.isEmpty else { return paragraph }
        var shown = paragraph
        for (index, run) in shown.runs.enumerated() where !run.text.isEmpty {
            if let id = run.revisionId, removed.contains(id) { shown.runs[index].text = "" }
        }
        return shown
    }

    /// What a text read from `document` is, or nil without pending changes.
    /// `showsMoveSources`: the tool shows moved text in the old place too.
    static func viewNote(for document: WordDocument, showsMoveSources: Bool = false) -> String? {
        var changes = 0
        var moves = false
        var unread = 0
        forEachParagraph(in: document.body.children) { paragraph, _ in
            changes += count(in: paragraph)
            moves = moves || paragraph.revisions.contains { $0.type == .moveFrom }
            unread += paragraph.revisions.filter(\.isMixedContentWrapper).count
        }
        guard changes > 0 else { return nil }
        var note = "this document has \(changes) pending tracked change(s). The text is shown as if all of them were accepted: deleted text is left out, and inserted text looks like the rest. get_revisions lists them."
        if moves && showsMoveSources { note += " Moved text appears in both places." }
        if unread > 0 {
            note += " \(unread) of them hold other changes, links or fields inside, and the text in them is NOT shown; read those in Word."
        }
        return note
    }

    /// How a search depends on pending changes: matches in the original text
    /// only, and matches that exist only once a change is accepted. Nil when
    /// there are none.
    static func searchNote(for query: String, caseSensitive: Bool, in document: WordDocument) -> String? {
        let needle = folded(query, caseSensitive: caseSensitive)
        guard !needle.isEmpty else { return nil }
        var originalOnly: [String] = []
        var acceptedOnly: [String] = []
        forEachParagraph(in: document.body.children) { paragraph, location in
            let text = characters(of: paragraph)
            guard text.contains(where: { $0.state != .settled }) else { return }
            func search(without hidden: State) -> [(ids: [Int], context: String)] {
                let visible = text.indices.filter { text[$0].state != hidden }
                var found: [(ids: [Int], context: String)] = []
                var at = 0
                while at + needle.count <= visible.count {
                    guard needle.indices.allSatisfy({ folded(text[visible[at + $0]].character, caseSensitive) == needle[$0] })
                    else { at += 1; continue }
                    // Changed characters inside the match, and hidden ones it reaches across.
                    let span = text[visible[at]...visible[at + needle.count - 1]]
                    let ids = Set(span.filter { $0.state != .settled }.map(\.revision))
                    if !ids.isEmpty {
                        let context = visible[max(0, at - 20)..<min(visible.count, at + needle.count + 20)]
                        found.append((ids.sorted(), String(context.map { text[$0].character })))
                    }
                    at += needle.count
                }
                return found
            }
            func lines(_ matches: [(ids: [Int], context: String)]) -> [String] {
                matches.map { match in
                    "\(location): \"\(match.context)\" (\(match.ids.map { "[\($0)]" }.joined(separator: " ")))"
                }
            }
            originalOnly += lines(search(without: .inserted))
            acceptedOnly += lines(search(without: .deleted))
        }
        var parts: [String] = []
        if !originalOnly.isEmpty {
            parts.append("'\(query)' also occurs in the original text, which a pending change alters or deletes; these are NOT in the matches above:\n" + list(originalOnly))
        }
        if !acceptedOnly.isEmpty {
            parts.append("these matches exist only if a pending change is accepted:\n" + list(acceptedOnly))
        }
        return parts.isEmpty ? nil : parts.joined(separator: "\n") + "\nget_revisions lists the changes by id."
    }

    /// The lines of `get_paragraph_runs` about the change a run belongs to.
    static func runLines(_ run: Run, in paragraph: Paragraph) -> String {
        var lines = ""
        for id in [run.revisionId, run.formatChangeRevisionId].compactMap({ $0 }) {
            guard let revision = paragraph.revisions.first(where: { $0.id == id }) else { continue }
            lines += "    Revision: [\(id)] \(describe(revision))\n"
        }
        let deleted = deletedText(of: run)
        if !deleted.isEmpty { lines += "    Deleted text: \"\(deleted)\"\n" }
        return lines
    }

    /// The changes whose content is not among the paragraph's runs.
    static func unreadLines(in paragraph: Paragraph) -> String {
        paragraph.revisions.filter(\.isMixedContentWrapper).map {
            "  Not shown: [\($0.id)] \(describe($0)) holds other changes, links or fields inside; read it in Word\n"
        }.joined()
    }

    private static func describe(_ revision: Revision) -> String {
        let date = ISO8601DateFormatter().string(from: revision.date)
        return "\(revision.type.rawValue.uppercased()) by \(revision.author), \(date)"
    }

    private static func list(_ lines: [String]) -> String {
        let shown = lines.prefix(20).map { "  - \($0)" }.joined(separator: "\n")
        return lines.count > 20 ? shown + "\n  … and \(lines.count - 20) more" : shown
    }

    // MARK: - Text with its changes

    private enum State { case settled, inserted, deleted }

    private static func characters(of paragraph: Paragraph) -> [(character: Character, state: State, revision: Int)] {
        let types = Dictionary(paragraph.revisions.map { ($0.id, $0.type) }, uniquingKeysWith: { first, _ in first })
        let between = FormatTextMatch.positionsOfOtherContent(in: paragraph)
        var previous: Int?
        var result: [(character: Character, state: State, revision: Int)] = []
        for run in paragraph.runs {
            // U+FFFC stands for a link or field between two runs, so that a
            // match does not reach across it.
            if let from = previous, let to = run.position, between.contains(where: { from < $0 && $0 < to }) {
                result.append(("\u{FFFC}", .settled, 0))
            }
            previous = run.position ?? previous
            var state = State.settled
            switch run.revisionId.flatMap({ types[$0] }) {
            case .insertion?, .moveTo?: state = .inserted
            case .deletion?, .moveFrom?: state = .deleted
            default: break
            }
            let text = state == .deleted ? run.text + deletedText(of: run) : run.text
            result += text.map { ($0, state, run.revisionId ?? 0) }
        }
        return result
    }

    /// `<w:delText>` of a run read from a file; its `text` is empty.
    private static func deletedText(of run: Run) -> String {
        (run.rawElements ?? []).filter { $0.name == "delText" }.map { element in
            guard let open = element.xml.firstIndex(of: ">"), let close = element.xml.lastIndex(of: "<"), open < close
            else { return "" }
            return String(element.xml[element.xml.index(after: open)..<close])
                .replacingOccurrences(of: "&lt;", with: "<").replacingOccurrences(of: "&gt;", with: ">")
                .replacingOccurrences(of: "&quot;", with: "\"").replacingOccurrences(of: "&apos;", with: "'")
                .replacingOccurrences(of: "&amp;", with: "&")
        }.joined()
    }

    private static func folded(_ text: String, caseSensitive: Bool) -> [String] {
        text.map { folded($0, caseSensitive) }
    }

    private static func folded(_ character: Character, _ caseSensitive: Bool) -> String {
        caseSensitive ? String(character) : character.lowercased()
    }

    /// Every body paragraph with the location `search_text` gives it.
    private static func forEachParagraph(in children: [BodyChild], _ visit: (Paragraph, String) -> Void) {
        var paragraphs = 0
        var tables = 0
        func walk(_ table: Table, _ path: String) {
            for (row, tableRow) in table.rows.enumerated() {
                for (column, cell) in tableRow.cells.enumerated() {
                    let place = "\(path), row \(row), col \(column)"
                    for paragraph in cell.paragraphs { visit(paragraph, place) }
                    for (index, nested) in cell.nestedTables.enumerated() {
                        walk(nested, "\(place) > nested table \(index)")
                    }
                }
            }
        }
        func walk(_ children: [BodyChild]) {
            for child in children {
                switch child {
                case .paragraph(let paragraph):
                    visit(paragraph, "Paragraph \(paragraphs)")
                    paragraphs += 1
                case .table(let table):
                    walk(table, "Table \(tables)")
                    tables += 1
                case .contentControl(_, let inner):
                    walk(inner)
                case .bookmarkMarker, .rawBlockElement:
                    break
                }
            }
        }
        walk(children)
    }
}
