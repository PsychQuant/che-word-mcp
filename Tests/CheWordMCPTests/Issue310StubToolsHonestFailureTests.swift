// Issue310StubToolsHonestFailureTests.swift
// #310 — seven tools validated their arguments and then returned a sentence
// saying the change had been made, without writing anything into the
// document. They now fail (`isError: true`) naming the OOXML they would have
// to write, the same way `protect_document` does (#172). Parameter validation
// still runs first, so a bad argument is still reported as a bad argument.

import XCTest
import MCP
import OOXMLSwift
@testable import CheWordMCP

final class Issue310StubToolsHonestFailureTests: XCTestCase {

    private func text(_ result: CallTool.Result) -> String {
        result.content.compactMap { item -> String? in
            if case .text(let text, _, _) = item { return text }
            return nil
        }.joined(separator: "\n")
    }

    /// A saved document with two paragraphs and a 2×2 table, opened as `docId`.
    private func openFixture(_ server: WordMCPServer, docId: String) async throws -> URL {
        var doc = WordDocument()
        doc.appendParagraph(Paragraph(text: "First paragraph"))
        doc.appendParagraph(Paragraph(text: "Second paragraph"))
        doc.appendTable(Table(rowCount: 2, columnCount: 2))
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("issue310-\(UUID().uuidString).docx")
        try DocxWriter.write(doc, to: url)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        let open = await server.invokeToolForTesting(name: "open_document", arguments: [
            "path": .string(url.path), "doc_id": .string(docId),
        ])
        XCTAssertNotEqual(open.isError, true, text(open))
        return url
    }

    /// Every stub tool with arguments that pass its validation, and a
    /// fragment of the OOXML its failure message must name.
    private static let validCalls: [(tool: String, arguments: [String: Value], names: String)] = [
        ("set_language", ["language": .string("zh-TW")], "<w:lang"),
        ("set_language", ["language": .string("en-US"), "paragraph_index": .int(0)], "<w:lang"),
        ("set_text_direction", ["direction": .string("tbRl")], "<w:textDirection"),
        ("set_text_direction", ["direction": .string("tbRl"), "paragraph_index": .int(1)], "<w:textDirection"),
        ("set_line_numbers", ["enable": .bool(true)], "<w:lnNumType>"),
        ("set_line_numbers", ["enable": .bool(false)], "<w:lnNumType>"),
        ("insert_index_entry", ["paragraph_index": .int(0), "main_entry": .string("term")], "XE field"),
        ("set_table_alignment", ["table_index": .int(0), "alignment": .string("center")], "<w:jc"),
        ("set_cell_vertical_alignment",
         ["table_index": .int(0), "row": .int(0), "col": .int(1), "alignment": .string("bottom")], "<w:vAlign"),
        ("insert_cross_reference",
         ["paragraph_index": .int(0), "reference_type": .string("bookmark"), "reference_target": .string("bm1")],
         "REF field"),
        // Answered with zeros, whatever the comment parts held.
        ("sync_extended_comments", [:], "<w15:commentEx>"),
        // #357: the same kind.
        ("insert_drop_cap", ["paragraph_index": .int(0)], "<w:framePr"),
        ("insert_drop_cap", ["paragraph_index": .int(0), "type": .string("none")], "<w:framePr"),
    ]

    func testValidCallsFailNamingTheMissingOOXML() async throws {
        let server = await WordMCPServer()
        _ = try await openFixture(server, docId: "d310")
        for call in Self.validCalls {
            var arguments = call.arguments
            arguments["doc_id"] = .string("d310")
            let result = await server.invokeToolForTesting(name: call.tool, arguments: arguments)
            let body = text(result)
            XCTAssertEqual(result.isError, true, "\(call.tool) must not report success: \(body)")
            XCTAssertTrue(body.contains("\(call.tool) is not implemented"), "\(call.tool): \(body)")
            XCTAssertTrue(body.contains(call.names), "\(call.tool) names the missing OOXML: \(body)")
            XCTAssertTrue(body.contains(call.tool == "insert_drop_cap" ? "#357" : "#310"), "\(call.tool): \(body)")
        }
    }

    /// None of the calls touches the document: it is not marked dirty, and a
    /// save produces the same document.xml as a save with no call at all.
    func testFailingCallsLeaveTheDocumentUntouched() async throws {
        let server = await WordMCPServer()
        let source = try await openFixture(server, docId: "d310-clean")
        for call in Self.validCalls {
            var arguments = call.arguments
            arguments["doc_id"] = .string("d310-clean")
            _ = await server.invokeToolForTesting(name: call.tool, arguments: arguments)
        }
        let state = text(await server.invokeToolForTesting(
            name: "get_session_state", arguments: ["doc_id": .string("d310-clean")]))
        XCTAssertTrue(state.contains("is_dirty: false"), state)

        let saved = source.deletingLastPathComponent()
            .appendingPathComponent("issue310-saved-\(UUID().uuidString).docx")
        addTeardownBlock { try? FileManager.default.removeItem(at: saved) }
        let save = await server.invokeToolForTesting(name: "save_document", arguments: [
            "doc_id": .string("d310-clean"), "path": .string(saved.path),
        ])
        XCTAssertNotEqual(save.isError, true, text(save))
        let before = try RawPartChannel.readAllParts(from: source)["word/document.xml"]
        let after = try RawPartChannel.readAllParts(from: saved)["word/document.xml"]
        XCTAssertEqual(before, after)
    }

    /// Validation still comes first: a bad argument is reported as such, not
    /// as "not implemented".
    func testInvalidArgumentsAreStillParameterErrors() async throws {
        let server = await WordMCPServer()
        _ = try await openFixture(server, docId: "d310-bad")
        let invalidCalls: [(String, [String: Value])] = [
            ("set_text_direction", ["direction": .string("sideways")]),
            ("set_text_direction", ["direction": .string("tbRl"), "paragraph_index": .int(99)]),
            ("set_line_numbers", ["enable": .bool(true), "restart": .string("bogus")]),
            ("insert_index_entry", ["paragraph_index": .int(99), "main_entry": .string("term")]),
            ("set_table_alignment", ["table_index": .int(0), "alignment": .string("justify")]),
            ("set_table_alignment", ["table_index": .int(7), "alignment": .string("center")]),
            ("set_cell_vertical_alignment",
             ["table_index": .int(0), "row": .int(9), "col": .int(0), "alignment": .string("top")]),
            ("insert_cross_reference",
             ["paragraph_index": .int(0), "reference_type": .string("page"), "reference_target": .string("bm1")]),
            ("insert_cross_reference",
             ["paragraph_index": .int(99), "reference_type": .string("bookmark"), "reference_target": .string("bm1")]),
            ("set_language", [:]),
            ("insert_drop_cap", ["paragraph_index": .int(0), "type": .string("sideways")]),
            ("insert_drop_cap", ["paragraph_index": .int(99)]),
        ]
        for (tool, callArguments) in invalidCalls {
            var arguments = callArguments
            arguments["doc_id"] = .string("d310-bad")
            let result = await server.invokeToolForTesting(name: tool, arguments: arguments)
            let body = text(result)
            XCTAssertEqual(result.isError, true, "\(tool) \(callArguments): \(body)")
            XCTAssertFalse(body.contains("is not implemented"),
                           "\(tool) \(callArguments) must be rejected for its argument: \(body)")
        }
    }

    /// An unknown document is still "document not found".
    func testUnknownDocumentIsStillReportedAsSuch() async throws {
        let server = await WordMCPServer()
        for call in Self.validCalls {
            var arguments = call.arguments
            arguments["doc_id"] = .string("no-such-doc")
            let result = await server.invokeToolForTesting(name: call.tool, arguments: arguments)
            XCTAssertEqual(result.isError, true)
            XCTAssertFalse(text(result).contains("is not implemented"), "\(call.tool): \(text(result))")
        }
    }

    /// The tool list tells a caller before the call, not after.
    func testDescriptionsDiscloseTheToolsAreNotImplemented() async throws {
        let server = await WordMCPServer()
        let tools = Dictionary(uniqueKeysWithValues: await server.toolsForTesting().map { ($0.name, $0) })
        for name in Set(Self.validCalls.map(\.tool)) {
            let description = try XCTUnwrap(tools[name]?.description, name)
            XCTAssertTrue(description.contains("未實作"), "\(name): \(description)")
            XCTAssertTrue(description.contains("isError"), "\(name): \(description)")
        }
    }

    /// Both READMEs say the same thing the tools now do.
    func testReadmesNoLongerSayTheseToolsReportSuccess() throws {
        var repoRoot = URL(fileURLWithPath: #filePath)
        while repoRoot.pathComponents.count > 1 {
            repoRoot = repoRoot.deletingLastPathComponent()
            if FileManager.default.fileExists(atPath: repoRoot.appendingPathComponent("Package.swift").path) {
                break
            }
        }
        let english = try String(contentsOf: repoRoot.appendingPathComponent("README.md"), encoding: .utf8)
        let chinese = try String(contentsOf: repoRoot.appendingPathComponent("README_zh-TW.md"), encoding: .utf8)
        XCTAssertFalse(english.contains("reports success but writes nothing"))
        XCTAssertFalse(chinese.contains("回報成功但不寫入"))
        for name in Set(Self.validCalls.map(\.tool)) {
            for (label, readme) in [("README.md", english), ("README_zh-TW.md", chinese)] {
                let row = readme.components(separatedBy: "\n").first { $0.hasPrefix("| `\(name)` |") }
                let line = try XCTUnwrap(row, "\(label) has a row for \(name)")
                XCTAssertTrue(line.contains("isError"), "\(label) \(name): \(line)")
            }
        }
    }
}
