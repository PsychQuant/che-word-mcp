import Foundation
import MCP

/// #294: text that XML 1.0 cannot store (C0 controls other than tab / LF / CR,
/// U+FFFE, U+FFFF) is written as it is, and the saved file is one Word cannot
/// open. It is refused here, before any handler runs, so a tool added later is
/// covered too.
enum XMLStorableText {
    /// Read and export tools write no XML.
    private static let readOnlyPrefixes = [
        "get_", "list_", "search_", "export_", "compare_", "check_", "validate_",
    ]

    /// Parameters that never reach the document: session ids, search text
    /// (document text cannot hold such a character, so it is only not found)
    /// and base64 data.
    private static let neverWritten: Set<String> = ["doc_id", "source_doc_id", "find", "base64"]

    /// The refusal for the first such character in `args`, naming the
    /// parameter, or nil.
    static func refusal(tool: String, args: [String: Value]) -> ToolRefusal? {
        guard !readOnlyPrefixes.contains(where: tool.hasPrefix) else { return nil }
        for (name, value) in args.sorted(by: { $0.key < $1.key }) {
            // insert_paragraph reads these only for a tracked insertion, and
            // checks the author itself (#275).
            if tool == "insert_paragraph", name == "author" || name == "date" { continue }
            // apply_form's other strings are paraIds to look up.
            if tool == "apply_form", name != "insertions", name != "checkbox_font" { continue }
            if let found = refusal(tool: tool, name: name, leaf: name, value: value) { return found }
        }
        return nil
    }

    /// Walks the value with a list of its own, not by recursion: this runs
    /// before the handlers and their depth limits (#116), so a deeply nested
    /// argument must not use up the call stack here.
    private static func refusal(tool: String, name: String, leaf: String, value: Value) -> ToolRefusal? {
        // Each step of a path once, with the step above it: the name is only
        // put together for a refusal.
        var steps: [(parent: Int, text: String)] = [(-1, name)]
        var pending: [(step: Int, leaf: String, value: Value)] = [(0, leaf, value)]
        while let next = pending.popLast() {
            switch next.value {
            case .string(let string):
                // An inserted image takes its name from the file; elsewhere a path
                // only opens or saves a file.
                let isPath = next.leaf == "path" || next.leaf.hasSuffix("_path")
                if neverWritten.contains(next.leaf) || (isPath && !tool.hasPrefix("insert_")) { continue }
                guard firstIllegalScalar(in: string) != nil else { continue }
                var path: [String] = []
                var step = next.step
                while step >= 0 {
                    path.append(steps[step].text)
                    step = steps[step].parent
                }
                return refusal(tool: tool, name: path.reversed().joined(), text: string)
            case .array(let items):
                // Last one first, so that they are taken in order.
                for (index, item) in items.enumerated().reversed() {
                    steps.append((next.step, "[\(index)]"))
                    pending.append((steps.count - 1, next.leaf, item))
                }
            case .object(let object):
                for (key, item) in object.sorted(by: { $0.key > $1.key }) {
                    steps.append((next.step, ".\(key)"))
                    pending.append((steps.count - 1, key, item))
                }
            default:
                break
            }
        }
        return nil
    }

    static func refusal(tool: String, name: String, text: String) -> ToolRefusal? {
        guard let bad = firstIllegalScalar(in: text) else { return nil }
        let hex = String(bad.value, radix: 16, uppercase: true)
        let code = String(repeating: "0", count: max(0, 4 - hex.count)) + hex
        return ToolRefusal("\(tool): \(name) contains U+\(code), which XML 1.0 cannot store; nothing was changed")
    }

    static func firstIllegalScalar(in string: String) -> Unicode.Scalar? {
        string.unicodeScalars.first { scalar in
            (scalar.value < 0x20 && scalar != "\t" && scalar != "\n" && scalar != "\r")
                || scalar.value == 0xFFFE || scalar.value == 0xFFFF
        }
    }
}
