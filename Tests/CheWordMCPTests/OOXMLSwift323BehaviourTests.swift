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

    // MARK: - #301: parts created on first use

    func testPartsCreatedOnFirstUseAreRegisteredInTheSavedPackage() async throws {
        let cases: [(tool: String, arguments: [String: Value], part: String)] = [
            ("insert_comment", ["paragraph_index": .int(0), "text": .string("note"), "author": .string("R")], "comments"),
            ("insert_footnote", ["paragraph_index": .int(0), "text": .string("note")], "footnotes"),
            ("insert_endnote", ["paragraph_index": .int(0), "text": .string("note")], "endnotes"),
            ("insert_bullet_list", ["items": .array([.string("note")])], "numbering"),
            ("add_person", ["display_name": .string("note")], "people"),
            ("update_web_settings", ["allow_png": .bool(true)], "webSettings"),
        ]
        for (tool, arguments, part) in cases {
            // The second call finds the part there; the link makes the writer
            // rewrite both package files.
            _ = try await run(Self.tail, [(tool, arguments), (tool, arguments), (
                "insert_hyperlink",
                ["paragraph_index": .int(0), "text": .string("link"), "url": .string("https://example.com/")])])
            let saved = try XCTUnwrap(lastOutput)
            let written = try packagePart("word/\(part).xml", of: saved)
            let marker = ["numbering": "w:abstractNum ", "webSettings": "w:allowPNG"][part] ?? "note"
            XCTAssertTrue(written.contains(marker), written)
            let types = try packagePart("[Content_Types].xml", of: saved)
            XCTAssertEqual(types.components(separatedBy: #"PartName="/word/\#(part).xml""#).count - 1, 1, types)
            let rels = try packagePart("word/_rels/document.xml.rels", of: saved)
            XCTAssertEqual(rels.components(separatedBy: "relationships/\(part)\"").count - 1, 1, rels)
        }
    }

    // MARK: - #187: the whitespace retry, on a text that has no whitespace at all

    func testWhitespaceRetryStillFindsAndReplacesTextWithoutWhitespace() async throws {
        let (saved, replies) = try await run(#"<w:p><w:r><w:t>ab</w:t></w:r><w:r><w:t>cd</w:t></w:r></w:p>"#, [
            ("search_text", ["query": .string("ab cd")]),
            ("replace_text", ["find": .string("ab cd"), "replace": .string("x y")]),
        ])
        XCTAssertTrue(replies[0].contains("position 0: \"abcd\" (normalized match"), replies[0])
        XCTAssertTrue(replies[1].contains("Replaced 1") && replies[1].contains("whitespace-normalized"), replies[1])
        XCTAssertTrue(saved.contains(">x y<"), saved)
    }

    // MARK: - ooxml-swift#228: section settings of an edited paragraph

    func testEditingAParagraphKeepsItsSectionSettings() async throws {
        let section = #"<w:sectPr><w:pgSz w:w="15840" w:h="12240" w:orient="landscape"/></w:sectPr>"#
        let (saved, _) = try await run(
            #"<w:p><w:pPr>"# + section + #"</w:pPr><w:r><w:t>alpha</w:t></w:r></w:p>"# + Self.tail,
            [("set_keep_lines", ["paragraph_index": .int(0), "enable": .bool(true)])])
        XCTAssertTrue(saved.contains("<w:keepLines/>"), saved)
        XCTAssertTrue(saved.contains(section), saved)
    }

    // MARK: - #279, #284: another author's tracked format changes

    /// An edit elsewhere leaves them as they are. Editing the paragraph that
    /// carries one still drops it, which is why both issues stay open.
    func testTrackedFormatChangesSurviveAnEditOfAnotherParagraph() async throws {
        let run = #"<w:p><w:r><w:rPr><w:b/><w:rPrChange w:id="7" w:author="R" w:date="2026-01-01T00:00:00Z"><w:rPr><w:i/></w:rPr></w:rPrChange></w:rPr><w:t>alpha</w:t></w:r></w:p>"#
        let paragraph = #"<w:p><w:pPr><w:jc w:val="center"/><w:pPrChange w:id="8" w:author="R" w:date="2026-01-01T00:00:00Z"><w:pPr><w:jc w:val="left"/></w:pPr></w:pPrChange></w:pPr><w:r><w:t>beta</w:t></w:r></w:p>"#
        let (saved, _) = try await self.run(
            run + paragraph + Self.tail, [("replace_text", ["find": .string("Omega"), "replace": .string("Psi")])])
        XCTAssertTrue(saved.contains(run + paragraph), saved)
        XCTAssertTrue(saved.contains("Psi"), saved)
    }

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
