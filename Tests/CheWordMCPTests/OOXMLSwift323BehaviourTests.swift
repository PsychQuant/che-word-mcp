import XCTest
import CheMCPKit
import OOXMLSwift
import ZIPFoundation
@testable import CheWordMCP

/// What ooxml-swift 3.23.0 changed, seen through the MCP tools: open, call,
/// save, and read the saved package.
final class OOXMLSwift323BehaviourTests: XCTestCase {
    private var scratch: URL!
    private var lastOutput: URL?

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("ox323-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: scratch) }

    private func makeDocx(_ body: String) throws -> URL {
        let url = scratch.appendingPathComponent("in-\(UUID().uuidString).docx")
        let parts = [
            ("[Content_Types].xml", """
                <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>
                """),
            ("_rels/.rels", """
                <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>
                """),
            ("word/_rels/document.xml.rels", """
                <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"></Relationships>
                """),
            ("word/document.xml", """
                <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" xmlns:w14="http://schemas.microsoft.com/office/word/2010/wordml"><w:body>\(body)</w:body></w:document>
                """),
        ]
        let archive = try Archive(url: url, accessMode: .create)
        for (path, content) in parts {
            let data = Data(content.utf8)
            try archive.addEntry(with: path, type: .file, uncompressedSize: Int64(data.count)) { position, size in
                data.subdata(in: Int(position)..<(Int(position) + size))
            }
        }
        return url
    }

    private func text(_ result: CallTool.Result) -> String {
        result.content.compactMap { item in
            if case .text(let text, _, _) = item { return text }
            return nil
        }.joined(separator: "\n")
    }

    private func run(_ body: String, track: Bool = false, _ calls: [(String, [String: Value])]) async throws -> (String, [String]) {
        let source = try makeDocx(body)
        let output = scratch.appendingPathComponent("out-\(UUID().uuidString).docx")
        lastOutput = output
        let server = await WordMCPServer()
        let id = Value.string("d")
        var replies: [String] = []
        let opened = await server.invokeToolForTesting(name: "open_document", arguments: [
            "path": .string(source.path), "doc_id": id, "track_changes": .bool(track)])
        XCTAssertNotEqual(opened.isError, true, text(opened))
        for (name, arguments) in calls {
            let reply = await server.invokeToolForTesting(name: name, arguments: arguments.merging(["doc_id": id]) { a, _ in a })
            replies.append((reply.isError == true ? "ERR " : "") + text(reply))
        }
        let saved = await server.invokeToolForTesting(name: "save_document", arguments: ["doc_id": id, "path": .string(output.path)])
        XCTAssertNotEqual(saved.isError, true, text(saved))
        let archive = try Archive(url: output, accessMode: .read)
        var data = Data()
        _ = try archive.extract(XCTUnwrap(archive["word/document.xml"])) { data.append($0) }
        return (String(decoding: data, as: UTF8.self), replies)
    }

    private func packagePart(_ path: String, of url: URL) throws -> String {
        let archive = try Archive(url: url, accessMode: .read)
        var data = Data()
        _ = try archive.extract(XCTUnwrap(archive[path], path)) { data.append($0) }
        return String(decoding: data, as: UTF8.self)
    }

    private static let tail = #"<w:p><w:r><w:t>Omega</w:t></w:r></w:p>"#

    // MARK: - export_script / execute_script: what the library added

    private func script(_ name: String, _ arguments: [String: Value]) async throws -> (json: [String: Any], reply: String, isError: Bool) {
        let server = await WordMCPServer()
        let result = await server.invokeToolForTesting(name: name, arguments: arguments)
        let reply = text(result)
        let json = (try? JSONSerialization.jsonObject(with: Data(reply.utf8))) as? [String: Any] ?? [:]
        return (json, reply, result.isError == true)
    }

    func testParagraphsOnlyNamesInlineContentItLeavesOut() async throws {
        let source = try makeDocx(
            #"<w:p><w:r><w:t>before</w:t><w:tab/><w:sym w:font="Wingdings" w:char="F0FE"/><w:t>after</w:t></w:r></w:p>"# + Self.tail)
        let output = scratch.appendingPathComponent("s.mdocx.swift")
        let (json, reply, _) = try await script("export_script", [
            "source_path": .string(source.path), "output_path": .string(output.path), "paragraphs_only": .bool(true)])
        XCTAssertEqual(json["omitted_body_blocks"] as? [String], ["inlineContent:sym"], reply)
        XCTAssertTrue(try String(contentsOf: output, encoding: .utf8).contains("Tab()"))
    }

    /// A table keeps document.xml on the raw channel, where all three kinds of
    /// slot work. The values come with execute_script, not from the script.
    func testSlotValuesFillLabelAndListSlots() async throws {
        let source = try makeDocx(
            #"<w:tbl><w:tblPr/><w:tblGrid><w:gridCol w:w="100"/></w:tblGrid><w:tr><w:tc><w:p w14:paraId="0000000A"><w:r><w:t>Title: ____</w:t></w:r></w:p></w:tc></w:tr></w:tbl>"#
            + #"<w:p w14:paraId="0000000B"><w:r><w:t>body</w:t></w:r></w:p>"#)
        let path = scratch.appendingPathComponent("slots.mdocx.swift").path
        let exported = try await script("export_script", [
            "source_path": .string(source.path), "output_path": .string(path),
            "slots": .array([
                .object(["name": .string("title"), "para_id": .string("0000000A"), "after": .string("Title: ")]),
                .object(["name": .string("lines"), "para_id": .string("0000000B"), "list": .bool(true)]),
            ])])
        XCTAssertFalse(exported.isError, exported.reply)

        func execute(_ values: Value, to name: String) async throws -> (reply: String, isError: Bool, url: URL) {
            let url = scratch.appendingPathComponent(name)
            let result = try await script("execute_script", [
                "script_path": .string(path), "output_path": .string(url.path), "slot_values": values])
            return (result.reply, result.isError, url)
        }
        let filled = try await execute(
            .object(["title": .string("A & B"), "lines": .array([.string("one"), .string("two")])]), to: "filled.docx")
        XCTAssertFalse(filled.isError, filled.reply)
        let xml = try packagePart("word/document.xml", of: filled.url)
        let texts = xml.components(separatedBy: "<w:t").dropFirst()
            .filter { $0.first == ">" || $0.first == " " }
            .compactMap { $0.components(separatedBy: "</w:t>").first?.components(separatedBy: ">").last }
        XCTAssertEqual(texts, ["Title: ", "A &amp; B", "one", "two"], xml)

        let refusals: [(value: Value, names: String)] = [
            (.object(["nope": .string("x")]), "nope"),
            (.object(["lines": .string("x")]), "lines"),
            (.object(["title": .string("a\nb")]), "title"),
            (.object(["title": .int(1)]), "slot_values"),
            (.array([]), "slot_values"),
        ]
        for (index, refusal) in refusals.enumerated() {
            let refused = try await execute(refusal.value, to: "refused-\(index).docx")
            XCTAssertTrue(refused.isError, refused.reply)
            XCTAssertTrue(refused.reply.contains(refusal.names), refused.reply)
            XCTAssertFalse(FileManager.default.fileExists(atPath: refused.url.path))
        }
    }

    func testSlotOptionsAreRefusedWhenMistypedOrCombined() async throws {
        let source = try makeDocx(Self.tail)
        let path = scratch.appendingPathComponent("never.mdocx.swift").path
        let extras: [[String: Value]] = [
            ["after": .int(1)], ["list": .string("yes")], ["after": .string("x"), "list": .bool(true)],
        ]
        for extra in extras {
            let slot = extra.merging(["name": .string("t"), "para_id": .string("0000000A")]) { given, _ in given }
            let refused = try await script("export_script", [
                "source_path": .string(source.path), "output_path": .string(path), "slots": .array([.object(slot)])])
            XCTAssertTrue(refused.isError, refused.reply)
            XCTAssertFalse(FileManager.default.fileExists(atPath: path))
        }
    }
}
