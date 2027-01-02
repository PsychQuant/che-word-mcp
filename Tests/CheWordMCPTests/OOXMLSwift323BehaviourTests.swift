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

    /// `headers` become header1.xml, header2.xml, … with the ids rIdH1, rIdH2, …,
    /// `footers` likewise with rIdF1, ….
    private func makeDocx(_ body: String, headers: [String] = [], footers: [String] = []) throws -> URL {
        let url = scratch.appendingPathComponent("in-\(UUID().uuidString).docx")
        let containers = [("header", "hdr", "H", headers), ("footer", "ftr", "F", footers)].flatMap { kind, root, letter, contents in
            contents.enumerated().map { index, content in
                (part: "\(kind)\(index + 1).xml", kind: kind, id: "rId\(letter)\(index + 1)",
                 xml: #"<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:\#(root) xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">\#(content)</w:\#(root)>"#)
            }
        }
        let overrides = containers.map {
            #"<Override PartName="/word/\#($0.part)" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.\#($0.kind)+xml"/>"#
        }.joined()
        let relationships = containers.map {
            #"<Relationship Id="\#($0.id)" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/\#($0.kind)" Target="\#($0.part)"/>"#
        }.joined()
        let parts = [
            ("[Content_Types].xml", """
                <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>\(overrides)</Types>
                """),
            ("_rels/.rels", """
                <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>
                """),
            ("word/_rels/document.xml.rels", """
                <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">\(relationships)</Relationships>
                """),
            ("word/document.xml", """
                <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" xmlns:w14="http://schemas.microsoft.com/office/word/2010/wordml" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><w:body>\(body)</w:body></w:document>
                """),
        ] + containers.map { ("word/\($0.part)", $0.xml) }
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
        try await run(at: makeDocx(body), track: track, calls)
    }

    private func run(at source: URL, track: Bool = false, _ calls: [(String, [String: Value])]) async throws -> (String, [String]) {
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

    /// The same for the parts the library writes by itself. The fixture has none of them.
    func testPropertiesSettingsAndStylesAreRegisteredWhenFirstWritten() async throws {
        _ = try await run(Self.tail, [
            ("set_document_properties", ["title": .string("T")]),
            ("enable_track_changes", ["author": .string("R")]),
            ("create_style", ["style_id": .string("Mine"), "name": .string("Mine")]),
        ])
        let saved = try XCTUnwrap(lastOutput)
        let types = try packagePart("[Content_Types].xml", of: saved)
        for (part, owner) in [("docProps/core", "_rels/.rels"), ("word/settings", "word/_rels/document.xml.rels"), ("word/styles", "word/_rels/document.xml.rels")] {
            XCTAssertFalse(try packagePart("\(part).xml", of: saved).isEmpty)
            XCTAssertEqual(types.components(separatedBy: "PartName=\"/\(part).xml\"").count - 1, 1, types)
            let name = try XCTUnwrap(part.split(separator: "/").last)
            XCTAssertTrue(try packagePart(owner, of: saved).contains("\(name).xml\""), part)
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

    func testASectionBreakCanBeSetAndItsParagraphEditedAgain() async throws {
        let section = #"<w:sectPr><w:type w:val="nextPage"/><w:pgSz w:w="15840" w:h="12240" w:orient="landscape"/></w:sectPr>"#
        let (saved, replies) = try await run(
            #"<w:p><w:pPr>"# + section + #"</w:pPr><w:r><w:t>alpha</w:t></w:r></w:p>"# + Self.tail, [
                ("insert_continuous_section_break", ["paragraph_index": .int(0)]),
                ("insert_text", ["paragraph_index": .int(0), "text": .string(" beta")]),
                // The new paragraph takes the formatting of its anchor, not its section.
                ("insert_paragraph", ["after_text": .string("alpha"), "text": .string("gamma")]),
            ])
        XCTAssertFalse(replies.contains { $0.hasPrefix("ERR") }, replies.joined(separator: "\n"))
        XCTAssertTrue(saved.contains(section.replacingOccurrences(of: "nextPage", with: "continuous")), saved)
        XCTAssertEqual(saved.components(separatedBy: "landscape").count - 1, 1, saved)
    }

    // MARK: - #277, #297: what a run keeps when its paragraph is edited

    func testRunContentAndFormattingSurviveAnEditOfTheParagraph() async throws {
        let kept = #"<w:r><w:rPr><w:sz w:val="24"/><w:szCs w:val="21"/><w:u w:val="single" w:color="FF0000" w:themeColor="accent1"/></w:rPr><w:lastRenderedPageBreak/><w:t>kept</w:t><w:br/><w:t>after</w:t></w:r>"#
        let (saved, replies) = try await run(
            #"<w:p><w:r><w:t xml:space="preserve">first </w:t></w:r>"# + kept + "</w:p>", [
                ("replace_text", ["find": .string("first"), "replace": .string("1st")]),
                ("set_keep_lines", ["paragraph_index": .int(0), "enable": .bool(true)]),
            ])
        XCTAssertTrue(saved.contains("1st ") && saved.contains("<w:keepLines/>"), replies.joined() + saved)
        XCTAssertTrue(saved.contains(#"<w:sz w:val="24"/>"#) && saved.contains(#"<w:szCs w:val="21"/>"#), saved)
        XCTAssertTrue(saved.contains(#"w:color="FF0000" w:themeColor="accent1""#), saved)
        let order = ["lastRenderedPageBreak", ">kept<", "<w:br", ">after<"].map { saved.range(of: $0)?.lowerBound }
        XCTAssertFalse(order.contains(nil), saved)
        XCTAssertEqual(order.compactMap { $0 }, order.compactMap { $0 }.sorted(), saved)
    }

    // MARK: - #279, #284, #288: another author's tracked format changes

    private static let by = #"w:author="R" w:date="2026-01-01T00:00:00Z""#

    /// A run that became bold and a paragraph that became centred.
    private static let formatChanges = [
        #"<w:p><w:r><w:rPr><w:b/><w:rPrChange w:id="7" \#(by)><w:rPr><w:i/></w:rPr></w:rPrChange></w:rPr><w:t>alpha</w:t></w:r></w:p>"#,
        #"<w:p><w:pPr><w:jc w:val="center"/><w:pPrChange w:id="8" \#(by)><w:pPr><w:jc w:val="left"/></w:pPr></w:pPrChange></w:pPr><w:r><w:t>beta</w:t></w:r></w:p>"#,
    ]

    func testTrackedFormatChangesSurviveAnEditOfAnotherParagraph() async throws {
        let body = Self.formatChanges.joined()
        let (saved, _) = try await run(
            body + Self.tail, [("replace_text", ["find": .string("Omega"), "replace": .string("Psi")])])
        XCTAssertTrue(saved.contains(body), saved)
        XCTAssertTrue(saved.contains("Psi"), saved)
    }

    func testTrackedFormatChangesSurviveAnEditOfTheirOwnParagraph() async throws {
        let (saved, replies) = try await run(Self.formatChanges.joined() + Self.tail, [
            ("replace_text", ["find": .string("alpha"), "replace": .string("ALPHA")]),
            ("replace_text", ["find": .string("beta"), "replace": .string("BETA")]),
            ("get_revisions", [:]),
        ])
        XCTAssertTrue(saved.contains("ALPHA") && saved.contains("BETA"), saved)
        XCTAssertTrue(saved.contains(#"<w:rPrChange w:id="7" \#(Self.by)><w:rPr><w:i/></w:rPr></w:rPrChange>"#), saved)
        XCTAssertTrue(saved.contains(#"<w:pPrChange w:id="8" \#(Self.by)><w:pPr><w:jc w:val="left"/></w:pPr></w:pPrChange>"#), saved)
        XCTAssertTrue(replies[2].contains("[7]") && replies[2].contains("[8]"), replies[2])
    }

    func testRejectingAFormatChangeRestoresTheEarlierFormatting() async throws {
        let (saved, replies) = try await run(Self.formatChanges.joined() + Self.tail, [
            ("reject_revision", ["revision_id": .int(7)]), ("reject_revision", ["revision_id": .int(8)]),
        ])
        XCTAssertEqual(replies, ["Rejected revision 7", "Rejected revision 8"])
        XCTAssertFalse(saved.contains("Change") || saved.contains("<w:b/>") || saved.contains("center"), saved)
        XCTAssertTrue(saved.contains("<w:i/>") && saved.contains(#"<w:jc w:val="left"/>"#), saved)
    }

    /// The issue's own case: a change made with `as_revision` and taken back.
    func testRejectingAChangeMadeHereRestoresTheColour() async throws {
        let (saved, replies) = try await run(Self.tail, track: true, [
            ("format_text", ["paragraph_index": .int(0), "color": .string("FF0000"), "as_revision": .bool(true)]),
            ("reject_revision", ["revision_id": .int(1)]),
        ])
        XCTAssertEqual(replies.last, "Rejected revision 1", replies.joined(separator: "\n"))
        XCTAssertFalse(saved.contains("FF0000") || saved.contains("rPrChange"), saved)
    }

    // MARK: - #291: a rejected deletion is text again

    func testRejectingADeletionReadFromAFileRestoresTheText() async throws {
        let (saved, replies) = try await run(
            #"<w:p><w:r><w:t>a</w:t></w:r><w:del w:id="5" \#(Self.by)><w:r><w:delText xml:space="preserve"> b</w:delText></w:r></w:del></w:p>"#,
            [("reject_revision", ["revision_id": .int(5)]), ("get_paragraphs", [:])])
        XCTAssertFalse(saved.contains("delText") || saved.contains("<w:del "), saved)
        XCTAssertTrue(saved.contains(#"<w:t xml:space="preserve"> b</w:t>"#), saved)
        XCTAssertTrue(replies[1].contains("a b"), replies[1])
    }

    // MARK: - #289: both halves of a move

    func testEitherHalfOfAMoveResolvesTheWholeMoveAndTheReplySaysSo() async throws {
        let moved = #"<w:r><w:t>moved</w:t></w:r>"#
        let body = #"<w:p><w:moveFromRangeStart w:id="20" \#(Self.by) w:name="m"/><w:moveFrom w:id="21" \#(Self.by)>\#(moved)</w:moveFrom><w:moveFromRangeEnd w:id="20"/><w:r><w:t>x</w:t></w:r></w:p>"#
            + #"<w:p><w:moveToRangeStart w:id="22" \#(Self.by) w:name="m"/><w:moveTo w:id="23" \#(Self.by)>\#(moved)</w:moveTo><w:moveToRangeEnd w:id="22"/><w:r><w:t>y</w:t></w:r></w:p>"#
        for (tool, id, other) in [("accept_revision", 21, 23), ("accept_revision", 23, 21), ("reject_revision", 21, 23), ("reject_revision", 23, 21)] {
            let (saved, replies) = try await run(body, [(tool, ["revision_id": .int(id)]), ("get_revisions", [:])])
            XCTAssertTrue(replies[0].contains("revision \(id); the rest of the same move was resolved with it: [\(other)]"), replies[0])
            XCTAssertEqual(replies[1], "No revisions in document")
            XCTAssertFalse(saved.contains("<w:move"), saved)
            XCTAssertEqual(saved.components(separatedBy: "moved").count - 1, 1, saved)
            let place = try XCTUnwrap(saved.range(of: "moved")), x = try XCTUnwrap(saved.range(of: ">x<"))
            XCTAssertEqual(place.lowerBound > x.lowerBound, tool == "accept_revision", saved)
        }
        let (_, replies) = try await run(
            #"<w:p><w:moveFrom w:id="21" \#(Self.by)>\#(moved)</w:moveFrom><w:r><w:t>x</w:t></w:r></w:p>"#,
            [("accept_revision", ["revision_id": .int(21)])])
        XCTAssertTrue(replies[0].contains("other half of this move was not found"), replies[0])
    }

    // MARK: - #323: paragraph marks, rows and formatting records

    private static func table(_ rows: String, tblPr: String = "") -> String {
        #"<w:tbl><w:tblPr><w:tblW w:w="0" w:type="auto"/>\#(tblPr)</w:tblPr><w:tblGrid><w:gridCol w:w="100"/></w:tblGrid>\#(rows)</w:tbl>"#
    }

    private static func row(_ text: String, trPr: String) -> String {
        "<w:tr><w:trPr>\(trPr)</w:trPr><w:tc><w:p><w:r><w:t>\(text)</w:t></w:r></w:p></w:tc></w:tr>"
    }

    /// All five kinds of the issue: marks inserted and deleted, rows inserted
    /// and deleted, and records of earlier formatting.
    private static let structural =
        #"<w:p><w:pPr><w:rPr><w:del w:id="30" \#(by)/></w:rPr></w:pPr><w:r><w:t xml:space="preserve">one </w:t></w:r></w:p>"#
        + #"<w:p><w:pPr><w:rPr><w:ins w:id="31" \#(by)/></w:rPr></w:pPr><w:r><w:t>two</w:t></w:r></w:p>"#
        + table(
            row("new row", trPr: #"<w:ins w:id="32" \#(by)/>"#) + row("old row", trPr: #"<w:del w:id="33" \#(by)/>"#)
                + row("row", trPr: #"<w:trPrChange w:id="34" \#(by)><w:trPr/></w:trPrChange>"#),
            tblPr: #"<w:tblPrChange w:id="35" \#(by)><w:tblPr/></w:tblPrChange>"#)
        + formatChanges.joined() + tail

    func testAcceptAllLeavesNoMarkupAndCountsWhatItResolved() async throws {
        for (tool, arguments) in [("accept_all_revisions", [String: Value]()), ("accept_revision", ["all": Value.bool(true)])] {
            let (saved, replies) = try await run(Self.structural, [(tool, arguments), ("get_paragraphs", [:])])
            XCTAssertEqual(replies[0], "Accepted 8 revision(s)")
            XCTAssertNil(saved.range(of: #"<w:(ins|del|move|[A-Za-z]+Change)\b"#, options: .regularExpression), saved)
            XCTAssertTrue(saved.contains("new row") && !saved.contains("old row"), saved)
            XCTAssertTrue(replies[1].contains("one two"), replies[1])
        }
    }

    func testRejectAllNamesWhatItCannotRestore() async throws {
        let (saved, replies) = try await run(Self.structural, [("reject_all_revisions", [:])])
        XCTAssertTrue(replies[0].hasPrefix("Rejected 5 of 8 revision(s); 3 left pending:\n  [31] Cannot reject revision: "), replies[0])
        XCTAssertTrue(replies[0].contains("[34] [35] not listed by get_revisions"), replies[0])
        XCTAssertTrue(replies[0].contains("w:ins ×1, w:tblPrChange ×1, w:trPrChange ×1"), replies[0])
        XCTAssertTrue(saved.contains("old row") && !saved.contains("new row"), saved)
        XCTAssertTrue(saved.contains("trPrChange") && saved.contains("tblPrChange"), saved)
    }

    // MARK: - get_revisions: paragraph marks

    func testGetRevisionsSaysWhichRevisionIsAParagraphMark() async throws {
        let (_, replies) = try await run(
            #"<w:p><w:pPr><w:rPr><w:ins w:id="5" \#(Self.by)/></w:rPr></w:pPr><w:ins w:id="6" \#(Self.by)><w:r><w:t>new</w:t></w:r></w:ins></w:p>"# + Self.tail,
            [("get_revisions", [:])])
        let lines = replies[0].components(separatedBy: "\n")
        XCTAssertTrue(lines.contains { $0.hasPrefix("[5]") && $0.hasSuffix("(paragraph mark)") }, replies[0])
        XCTAssertTrue(lines.contains { $0.hasPrefix("[6]") && !$0.contains("paragraph mark") }, replies[0])
    }

    // MARK: - #296: formatting of tracked text

    func testInsertedRevisionTakesTheFormattingAroundIt() async throws {
        let rPr = #"<w:rPr><w:rFonts w:ascii="Times New Roman" w:eastAsia="TestFontA" w:hAnsi="Times New Roman"/><w:color w:val="4472C4"/><w:sz w:val="28"/></w:rPr>"#
        let body = #"<w:p><w:r>\#(rPr)<w:t xml:space="preserve">Alpha beta </w:t></w:r><w:r>\#(rPr)<w:t>gamma delta.</w:t></w:r></w:p>"#
        for position in [0, 6, 23] {
            let (saved, _) = try await run(body, track: true, [
                ("insert_text_as_revision", ["paragraph_index": .int(0), "position": .int(position), "text": .string("NEW ")])])
            let inserted = try XCTUnwrap(saved.components(separatedBy: "<w:ins ").last?.components(separatedBy: "</w:ins>").first)
            XCTAssertTrue(inserted.contains("NEW "), saved)
            for part in [#"w:eastAsia="TestFontA""#, #"<w:color w:val="4472C4"/>"#, #"<w:sz w:val="28"/>"#] {
                XCTAssertTrue(inserted.contains(part), inserted)
            }
        }
    }

    // MARK: - insert_text in a paragraph with more than one run

    private static let withInsertion =
        #"<w:p><w:r><w:rPr><w:b/></w:rPr><w:t xml:space="preserve">Alpha </w:t></w:r><w:ins w:id="5" \#(by)><w:r><w:t>beta</w:t></w:r></w:ins><w:r><w:tab/></w:r><w:r><w:t>gamma</w:t></w:r></w:p>"#

    /// The paragraph was rewritten as one run: bold, the tab and the `<w:ins>`
    /// around the other author's text were gone.
    func testInsertTextKeepsAnotherAuthorsInsertionAndTheOtherRuns() async throws {
        for (position, before, after) in [(3, "Alp", "ha "), (6, "Alpha ", "beta"), (nil, "gamma", "")] as [(Int?, String, String)] {
            var arguments: [String: Value] = ["paragraph_index": .int(0), "text": .string("NEW")]
            if let position { arguments["position"] = .int(position) }
            let (saved, replies) = try await run(Self.withInsertion, [("insert_text", arguments), ("get_revisions", [:])])
            XCTAssertFalse(replies[0].hasPrefix("ERR"), replies[0])
            XCTAssertTrue(saved.contains(#"<w:ins w:id="5" \#(Self.by)><w:r><w:t>beta</w:t></w:r></w:ins>"#), saved)
            XCTAssertEqual(saved.components(separatedBy: "<w:ins ").count - 1, 1, saved)
            XCTAssertTrue(saved.contains("<w:b/>") && saved.contains("<w:tab/>"), saved)
            XCTAssertTrue(replies[1].hasPrefix("Revisions in document (1)"), replies[1])
            let plain = saved.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            XCTAssertTrue(plain.contains(before + "NEW" + after), plain)
        }
    }

    func testInsertTextRefusesAPlaceItCannotKeep() async throws {
        let link = #"<w:p><w:r><w:t>see</w:t></w:r><w:hyperlink w:anchor="x"><w:r><w:t>link</w:t></w:r></w:hyperlink><w:r><w:t>.</w:t></w:r></w:p>"#
        let linkOnly = #"<w:p><w:hyperlink w:anchor="x"><w:r><w:t>link</w:t></w:r></w:hyperlink></w:p>"#
        for (body, position, reason) in [
            (Self.withInsertion, 8, "inside a tracked insertion"), (link, 6, "Use a position below 4"),
            (linkOnly, 0, "one place in it. Leave position out"),
        ] {
            let (saved, replies) = try await run(body, [
                ("insert_text", ["paragraph_index": .int(0), "position": .int(position), "text": .string("NEW")])])
            XCTAssertTrue(replies[0].hasPrefix("ERR") && replies[0].contains(reason), replies[0])
            XCTAssertTrue(saved.contains(body), saved)
        }
        let (saved, _) = try await run(link, [("insert_text", ["paragraph_index": .int(0), "text": .string("NEW")])])
        let plain = saved.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        XCTAssertTrue(plain.hasSuffix("seelink.NEW"), plain)
    }

    // MARK: - ooxml-swift#56: fields that keep their old number

    func testUpdateAllFieldsNamesTheFieldsItDidNotUpdate() async throws {
        let caption = { (number: Int) in
            #"<w:p><w:r><w:t xml:space="preserve">Figure </w:t></w:r><w:fldSimple w:instr=" SEQ Figure \* ARABIC "><w:r><w:t>\#(number)</w:t></w:r></w:fldSimple></w:p>"#
        }
        let held = #"<w:tbl><w:tblPr/><w:tblGrid><w:gridCol w:w="2000"/></w:tblGrid><w:tr><w:tc><w:tcPr><w:tcW w:w="2000" w:type="dxa"/></w:tcPr><w:sdt><w:sdtPr/><w:sdtContent>\#(caption(8))</w:sdtContent></w:sdt><w:p/></w:tc></w:tr></w:tbl>"#
        let (mixed, replies) = try await run(caption(7) + held + Self.tail, [("update_all_fields", [:])])
        XCTAssertTrue(replies[0].contains("Figure: 1") && replies[0].contains("NOT updated (1)"), replies[0])
        XCTAssertTrue(mixed.contains("<w:t>1</w:t>") && mixed.contains("<w:t>8</w:t>"), mixed)
        let (_, only) = try await run(held + Self.tail, [("update_all_fields", [:])])
        XCTAssertFalse(only[0].contains("no SEQ fields found"), only[0])
        XCTAssertTrue(only[0].contains("NOT updated (1)"), only[0])
        let (_, none) = try await run(Self.tail, [("update_all_fields", [:])])
        XCTAssertEqual(none[0], "update_all_fields completed: no SEQ fields found.")
    }

    // MARK: - #303: deleting a header or footer

    func testDeletingAHeaderOrFooterRemovesEveryReference() async throws {
        let paragraph = { (text: String) in "<w:p><w:r><w:t>\(text)</w:t></w:r></w:p>" }
        for (kind, letter) in [("header", "H"), ("footer", "F")] {
            let reference = { (type: String, n: Int) in #"<w:\#(kind)Reference w:type="\#(type)" r:id="rId\#(letter)\#(n)"/>"# }
            let first = #"<w:p><w:pPr><w:sectPr>\#(reference("default", 1))\#(reference("first", 1))<w:pgSz w:w="15840" w:h="12240" w:orient="landscape"/></w:sectPr></w:pPr></w:p>"#
            let last = #"<w:sectPr>\#(reference("default", 1))\#(reference("even", 2))<w:pgSz w:w="11906" w:h="16838"/></w:sectPr>"#
            let contents = [paragraph("one"), paragraph("two")]
            let source = try makeDocx(
                first + Self.tail + last, headers: kind == "header" ? contents : [], footers: kind == "footer" ? contents : [])
            let (saved, replies) = try await run(at: source, [
                ("delete_\(kind)", ["\(kind)_id": .string("rId\(letter)9")]),
                ("delete_\(kind)", ["\(kind)_id": .string("rId\(letter)1")]),
                ("list_\(kind)s", [:]),
            ])
            XCTAssertTrue(replies[0].hasPrefix("ERR") && replies[0].contains("rId\(letter)9"), replies[0])
            XCTAssertTrue(replies[1].hasPrefix("Deleted \(kind) rId\(letter)1 (\(kind)1.xml)"), replies[1])
            XCTAssertFalse(replies[2].contains("rId\(letter)1"), replies[2])
            XCTAssertTrue(replies[2].contains("rId\(letter)2"), replies[2])
            XCTAssertFalse(saved.contains("rId\(letter)1"), saved)
            XCTAssertTrue(saved.contains(reference("even", 2)), saved)
            XCTAssertTrue(saved.contains("landscape"), saved)
            let output = try XCTUnwrap(lastOutput)
            XCTAssertNil(try Archive(url: output, accessMode: .read)["word/\(kind)1.xml"])
            XCTAssertTrue(try packagePart("word/\(kind)2.xml", of: output).contains("two"))
            for part in ["[Content_Types].xml", "word/_rels/document.xml.rels"] {
                let xml = try packagePart(part, of: output)
                XCTAssertFalse(xml.contains("\(kind)1.xml"), xml)
                XCTAssertTrue(xml.contains("\(kind)2.xml"), xml)
            }
        }
    }

    // MARK: - Reopening the last resolved comment

    func testReopeningTheLastResolvedCommentReachesTheFile() async throws {
        _ = try await run(Self.tail, [
            ("insert_comment", ["paragraph_index": .int(0), "text": .string("note"), "author": .string("R")]),
            ("insert_comment", ["paragraph_index": .int(0), "text": .string("more"), "author": .string("R")]),
        ])
        let plain = try XCTUnwrap(lastOutput)
        let comments = try packagePart("word/comments.xml", of: plain)
        let first = try XCTUnwrap(comments.range(of: #"(?<=w:id=")\d+"#, options: .regularExpression)).lowerBound
        let commentId = try XCTUnwrap(Int(comments[first...].prefix { $0.isNumber }))

        _ = try await run(at: plain, [("resolve_comment", ["comment_id": .int(commentId)])])
        let resolved = try XCTUnwrap(lastOutput)
        XCTAssertTrue(try packagePart("word/commentsExtended.xml", of: resolved).contains(#"w15:done="1""#))
        let (_, replies) = try await run(at: resolved, [
            ("resolve_comment", ["comment_id": .int(commentId), "resolved": .bool(false)])])
        XCTAssertEqual(replies, ["Comment \(commentId) reopened"])
        let reopened = try packagePart("word/commentsExtended.xml", of: XCTUnwrap(lastOutput))
        XCTAssertFalse(reopened.contains(#"w15:done="1""#), reopened)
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
