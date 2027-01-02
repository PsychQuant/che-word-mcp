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

    private static func refusal(tool: String, name: String, leaf: String, value: Value) -> ToolRefusal? {
        switch value {
        case .string(let string):
            // An inserted image takes its name from the file; elsewhere a path
            // only opens or saves a file.
            let isPath = leaf == "path" || leaf.hasSuffix("_path")
            if neverWritten.contains(leaf) || (isPath && !tool.hasPrefix("insert_")) { return nil }
            return refusal(tool: tool, name: name, text: string)
        case .array(let items):
            for (index, item) in items.enumerated() {
                if let found = refusal(tool: tool, name: "\(name)[\(index)]", leaf: leaf, value: item) { return found }
            }
        case .object(let object):
            for (key, item) in object.sorted(by: { $0.key < $1.key }) {
                if let found = refusal(tool: tool, name: "\(name).\(key)", leaf: key, value: item) { return found }
            }
        default:
            break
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
