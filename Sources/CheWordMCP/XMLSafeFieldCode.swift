import OOXMLSwift

/// A field whose instruction can go into `<w:instrText>`.
///
/// ooxml-swift 3.22.0 writes `fieldInstruction` as it is, so an IF field with
/// `<`, `<=` or `<>`, or any text with `&`, made `word/document.xml` unreadable
/// and every later save of the session failed. A library version that escapes
/// by itself is recognized by its output, and nothing is escaped twice.
struct XMLSafeFieldCode: FieldCode {
    let fieldInstruction: String
    var cachedResult: String?

    init(_ field: some FieldCode) {
        let raw = field.fieldInstruction
        let writtenRaw = field.toFieldXML().contains("> \(raw) </w:instrText>")
        fieldInstruction = writtenRaw ? Self.escaped(raw) : raw
        cachedResult = field.cachedResult
    }

    private static func escaped(_ text: String) -> String {
        var out = ""
        for character in text {
            switch character {
            case "&": out += "&amp;"
            case "<": out += "&lt;"
            case ">": out += "&gt;"
            default: out.append(character)
            }
        }
        return out
    }
}
