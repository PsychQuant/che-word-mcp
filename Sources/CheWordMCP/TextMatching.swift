import Foundation
import OOXMLSwift

/// Literal matching for the search tools and the merged-formatting warning of
/// `replace_text`, with the rules `replaceText` itself uses, so that what a
/// search finds is what a replacement changes (#151).
struct TextMatch {
    /// Character offsets in the searched text.
    let range: Range<Int>
    /// Whether the text differs from the query only in math sub/superscripts
    /// or accents (`match_options.math_script_insensitive`).
    let isMathScriptVariant: Bool
}

/// Every non-overlapping occurrence of `query` in `text`. With
/// `mathScriptInsensitive` both sides are folded, so `H₀` and `H0` find each
/// other (PsychQuant/ooxml-swift#208); the ranges are always those of `text`
/// as it stands, and cover whole characters, accents included.
func literalMatches(
    of query: String, in text: String, caseSensitive: Bool, mathScriptInsensitive: Bool
) -> [TextMatch] {
    let options: String.CompareOptions = caseSensitive ? [] : [.caseInsensitive]
    guard !query.isEmpty, !text.isEmpty else { return [] }

    guard mathScriptInsensitive else {
        return ranges(of: query, in: text, options: options).map { found in
            let lower = text.distance(from: text.startIndex, to: found.lowerBound)
            let length = text.distance(from: found.lowerBound, to: found.upperBound)
            return TextMatch(range: lower..<(lower + length), isMathScriptVariant: false)
        }
    }

    let needle = AnchorLookupOptions.canonicalizeMathScriptVariants(query)
    guard !needle.isEmpty else { return [] }
    // `origin[i]` is the character of `text` that UTF-16 unit `i` of the
    // folded string came from.
    let characters = Array(text)
    var folded = ""
    var origin: [Int] = []
    for (index, character) in characters.enumerated() {
        let part = AnchorLookupOptions.canonicalizeMathScriptVariants(String(character))
        folded += part
        origin.append(contentsOf: [Int](repeating: index, count: part.utf16.count))
    }

    var result: [TextMatch] = []
    for found in ranges(of: needle, in: folded, options: options) {
        let lower = found.lowerBound.utf16Offset(in: folded)
        let upper = found.upperBound.utf16Offset(in: folded)
        guard lower < upper, upper <= origin.count else { continue }
        let range = origin[lower]..<(origin[upper - 1] + 1)
        // Two matches can fall inside one character that folds to several.
        guard range.lowerBound >= result.last?.range.upperBound ?? 0 else { continue }
        let matched = String(characters[range])
        let isVariant = matched.compare(query, options: options) != .orderedSame
        result.append(TextMatch(range: range, isMathScriptVariant: isVariant))
    }
    return result
}

private func ranges(
    of needle: String, in text: String, options: String.CompareOptions
) -> [Range<String.Index>] {
    var result: [Range<String.Index>] = []
    var start = text.startIndex
    while start < text.endIndex,
          let found = text.range(of: needle, options: options, range: start..<text.endIndex) {
        result.append(found)
        start = found.upperBound
    }
    return result
}
