import OOXMLSwift

/// #324: `format_text` on part of a paragraph. The text is found in the runs,
/// and a run that is only partly inside the match is split, so the rest of the
/// paragraph keeps its formatting.
enum FormatTextMatch {
    /// Splits the runs of `paragraph` so that occurrence `instance` (from 1) of
    /// `find` is made of whole runs, and returns their indices with the number
    /// of occurrences.
    ///
    /// Searches the text a reader sees in the paragraph's own runs: pending
    /// deletions are skipped, and a match does not reach across a link, a
    /// field, a tab or anything else that stands between two runs.
    static func isolate(
        _ find: String, instance: Int, in paragraph: inout Paragraph
    ) throws -> (runs: [Int], occurrences: Int) {
        let needle = Array(find)
        guard !needle.isEmpty else { throw ToolRefusal("format_text: find must not be empty") }
        guard instance >= 1 else {
            throw ToolRefusal("format_text: text_instance must be 1 or more, got \(instance)")
        }
        let text = characters(of: paragraph)
        var starts: [Int] = []
        var at = 0
        while at + needle.count <= text.count {
            let matches = needle.indices.allSatisfy { text[at + $0].character == needle[$0] }
            if matches { starts.append(at) }
            at += matches ? needle.count : 1
        }
        guard !starts.isEmpty else {
            throw ToolRefusal(
                "format_text: '\(find)' was not found in this paragraph's own text. Links, fields, content controls and deleted text are not searched, and a match cannot reach across one of them or a tab. Nothing was changed.")
        }
        guard instance <= starts.count else {
            throw ToolRefusal("format_text: text_instance \(instance) is out of range: '\(find)' occurs \(starts.count) time(s) in this paragraph")
        }

        let match = text[starts[instance - 1]..<starts[instance - 1] + needle.count]
        var covered: [Int: ClosedRange<Int>] = [:]
        for place in match {
            covered[place.run] = (covered[place.run]?.lowerBound ?? place.offset)...place.offset
        }

        var runs: [Run] = []
        var found: [Int] = []
        for (index, run) in paragraph.runs.enumerated() {
            guard let range = covered[index] else {
                runs.append(run)
                continue
            }
            let whole = Array(run.text)
            let pieces = [
                (whole[..<range.lowerBound], false), (whole[range], true), (whole[(range.upperBound + 1)...], false),
            ].filter { !$0.0.isEmpty }
            if pieces.count == 1 {
                found.append(runs.count)
                runs.append(run)
                continue
            }
            // Each piece is a copy of the run, so anything besides its text
            // would be there twice. Word's note of where a page last ended
            // stays with the first piece; most pages have one.
            guard !holdsOtherContent(run), run.formatChangeRevisionId == nil else {
                throw ToolRefusal(
                    "format_text: '\(find)' is part of run \(index), which also holds a tab, a line break, a reference or a pending format change and cannot be split. Nothing was changed.")
            }
            for (place, (characters, isMatch)) in pieces.enumerated() {
                var piece = run
                piece.text = String(characters)
                if place > 0 { piece.rawElements = nil }
                if isMatch { found.append(runs.count) }
                runs.append(piece)
            }
        }
        paragraph.runs = runs
        return (found, starts.count)
    }

    /// The visible characters of the paragraph's own runs. A nil character is
    /// something a match cannot reach across.
    private static func characters(of paragraph: Paragraph) -> [(character: Character?, run: Int, offset: Int)] {
        let removed = Set(paragraph.revisions.filter { $0.type == .deletion || $0.type == .moveFrom }.map(\.id))
        let between = positionsOfOtherContent(in: paragraph)
        var result: [(character: Character?, run: Int, offset: Int)] = []
        var previous: Int?
        for (index, run) in paragraph.runs.enumerated() {
            if let id = run.revisionId, removed.contains(id) { continue }
            if let from = previous, let to = run.position, between.contains(where: { from < $0 && $0 < to }) {
                result.append((nil, index, 0))
            }
            previous = run.position ?? previous
            let isPlain = run.rawXML == nil && run.drawing == nil
            if !isPlain || (run.text.isEmpty && holdsOtherContent(run)) {
                result.append((nil, index, 0))
                continue
            }
            for (offset, character) in run.text.enumerated() { result.append((character, index, offset)) }
        }
        return result
    }

    /// True when the run holds more than text, such as a tab. Where a page
    /// ended when Word last laid the document out is only a note.
    private static func holdsOtherContent(_ run: Run) -> Bool {
        run.rawElements?.contains { $0.name != "lastRenderedPageBreak" } ?? false
    }

    /// Where links, fields and other content stand among the runs.
    static func positionsOfOtherContent(in paragraph: Paragraph) -> [Int] {
        var positions: [Int?] = paragraph.hyperlinks.map(\.position)
        positions += paragraph.fieldSimples.map(\.position)
        positions += paragraph.alternateContents.map(\.position)
        positions += paragraph.contentControls.map(\.position)
        positions += paragraph.smartTags.map(\.position)
        positions += paragraph.customXmlBlocks.map(\.position)
        positions += paragraph.bidiOverrides.map(\.position)
        positions += paragraph.unrecognizedChildren.map(\.position)
        return positions.compactMap { $0 }
    }
}
