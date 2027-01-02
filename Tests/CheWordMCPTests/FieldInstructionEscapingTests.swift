import XCTest
import CheMCPKit
import OOXMLSwift
@testable import CheWordMCP

/// Found while reviewing PsychQuant/che-word-mcp#253: the schema offers the
/// operators `<`, `<=`, `<>` and `!=`, but a document with such an IF field
/// could no longer be saved, because the instruction was written unescaped.
final class FieldInstructionEscapingTests: XCTestCase {

    private func documentXML(after calls: [(String, [String: Value])]) async throws -> String {
        let source = try RawDocxFixture.write(body: "<w:p><w:r><w:t>x</w:t></w:r></w:p>")
        defer { try? FileManager.default.removeItem(at: source) }
        let (saved, _) = try await RawDocxFixture.run(calls, on: source)
        defer { try? FileManager.default.removeItem(at: saved) }
        XCTAssertNoThrow(try DocxReader.read(from: saved))
        return try RawDocxFixture.part("word/document.xml", of: saved)
    }

    func testEveryIfOperatorCanBeSaved() async throws {
        let written = [
            "=": "=", "==": "=", "<>": "&lt;&gt;", "!=": "&lt;&gt;",
            "<": "&lt;", ">": "&gt;", "<=": "&lt;=", ">=": "&gt;=",
        ]
        for (name, expected) in written {
            let xml = try await documentXML(after: [("insert_if_field", [
                "paragraph_index": .int(0), "left_operand": .string("1"), "operator": .string(name),
                "right_operand": .string("2"), "true_text": .string("A & B"), "false_text": .string("no")])])
            XCTAssertTrue(xml.contains(#" IF "1" \#(expected) "2" "A &amp; B" "no" "#), "\(name): \(xml)")
        }
    }

    func testOtherFieldsEscapeTheirInstructionToo() async throws {
        let xml = try await documentXML(after: [("insert_calculation_field", [
            "paragraph_index": .int(0), "expression": .string("=IF(1<2,3,4)")])])
        XCTAssertTrue(xml.contains("IF(1&lt;2,3,4)"), xml)
    }

    /// A library that escapes by itself must not be escaped twice.
    func testAnInstructionTheLibraryEscapesIsLeftToIt() {
        struct Plain: FieldCode { let fieldInstruction = "IF a &lt; b"; var cachedResult: String? }
        struct Code: FieldCode { let fieldInstruction = "IF a < b"; var cachedResult: String? }
        XCTAssertEqual(XMLSafeFieldCode(Code()).fieldInstruction, "IF a &lt; b")
        XCTAssertEqual(XMLSafeFieldCode(Plain()).fieldInstruction, "IF a &amp;lt; b")
    }
}
