import XCTest
import CheMCPKit
@testable import CheWordMCP
@testable import OOXMLSwift

/// Regression tests for [PsychQuant/che-word-mcp#275](https://github.com/PsychQuant/che-word-mcp/issues/275).
///
/// Before this fix `insert_paragraph` wrote a plain, untracked paragraph even
/// with track changes on (no `<w:ins>`, no author), and built it from scratch
/// so it did not match the surrounding body text (no first-line indent).
/// After this fix, with track changes on it writes a tracked insertion
/// (`<w:ins>` around the runs + `<w:ins/>` on the paragraph mark, session
/// author); with an `after_text` / `before_text` anchor and no `style` it
/// copies the anchor paragraph's formatting; `inherit_format: false` opts out.
final class Issue275InsertParagraphTrackChangesTests: XCTestCase {

    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("issue275-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDir)
    }

    private static let defaultBody = """
        <w:p><w:pPr><w:ind w:firstLine="720"/><w:rPr><w:color w:val="1F3864"/></w:rPr></w:pPr><w:r><w:t>Alpha paragraph.</w:t></w:r></w:p>\
        <w:p><w:r><w:t>Beta paragraph.</w:t></w:r></w:p>
        """

    /// Heading 1 is followed by Normal (`w:next`), as in Word's defaults.
    private static let headingStyles = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">\
        <w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/></w:style>\
        <w:style w:type="paragraph" w:styleId="Heading1"><w:name w:val="heading 1"/><w:basedOn w:val="Normal"/>\
        <w:next w:val="Normal"/><w:pPr><w:keepNext/><w:outlineLvl w:val="0"/></w:pPr></w:style>\
        </w:styles>
        """

    /// Default body: "Alpha paragraph." carries a first-line indent and a
    /// coloured paragraph mark; "Beta paragraph." is plain. `settingsTrackChanges`
    /// puts the document itself in review mode (the setting ooxml-swift reads).
    private func makeFixture(body: String = defaultBody, styles: String? = nil,
                             settingsTrackChanges: Bool = false, header: String? = nil) throws -> String {
        let staging = tempDir.appendingPathComponent("staging-\(UUID().uuidString)")
        let files: [(String, String)] = [
            ("[Content_Types].xml", """
                <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">\
                <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>\
                <Default Extension="xml" ContentType="application/xml"/>\
                <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>\
                </Types>
                """),
            ("_rels/.rels", """
                <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">\
                <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>\
                </Relationships>
                """),
            ("word/document.xml", """
                <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>\
                \(body)\
                <w:sectPr/></w:body></w:document>
                """),
        ]
        var parts = files
        if let styles { parts.append(("word/styles.xml", styles)) }
        if let header {
            parts.append(("word/header1.xml", """
                <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                <w:hdr xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">\(header)</w:hdr>
                """))
            parts.append(("word/_rels/document.xml.rels", """
                <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">\
                <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/header" Target="header1.xml"/>\
                </Relationships>
                """))
        }
        if settingsTrackChanges {
            parts.append(("word/settings.xml", """
                <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
                <w:settings xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:trackRevisions/><w:trackChanges/></w:settings>
                """))
        }
        for (relPath, content) in parts {
            let url = staging.appendingPathComponent(relPath)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try content.write(to: url, atomically: true, encoding: .utf8)
        }
        let docx = tempDir.appendingPathComponent("fixture-\(UUID().uuidString).docx")
        try ZipHelper.zip(staging, to: docx)
        return docx.path
    }

    private func unzipDocumentXML(at docxPath: String) throws -> String {
        let process = Process()
        process.launchPath = "/usr/bin/unzip"
        process.arguments = ["-p", docxPath, "word/document.xml"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()
        try process.run()
        process.waitUntilExit()
        return String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    }

    private func paragraph(containing marker: String, in xml: String) -> String? {
        let pattern = try! NSRegularExpression(pattern: "<w:p[ >].*?</w:p>", options: [.dotMatchesLineSeparators])
        let ns = xml as NSString
        for match in pattern.matches(in: xml, range: NSRange(location: 0, length: ns.length)) {
            let p = ns.substring(with: match.range)
            if p.contains(marker) { return p }
        }
        return nil
    }

    private func text(_ result: CallTool.Result) -> String {
        result.content.compactMap { content -> String? in
            if case .text(let t, _, _) = content { return t }
            return nil
        }.joined(separator: " ")
    }

    /// Opens the fixture, runs `insert_paragraph` with `extra` arguments,
    /// saves, and returns the new paragraph's XML.
    private func insertAndSave(trackChanges: Bool, extra: [String: Value] = [:],
                               body: String = defaultBody, styles: String? = nil,
                               anchor: String = "Alpha paragraph.") async throws -> String {
        let path = try makeFixture(body: body, styles: styles)
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(name: "open_document", arguments: [
            "path": .string(path), "doc_id": .string("d"),
            "track_changes": .bool(trackChanges), "autosave_every": .int(0),
        ])
        if trackChanges {
            _ = await server.invokeToolForTesting(name: "enable_track_changes", arguments: [
                "doc_id": .string("d"), "author": .string("Editor B"),
            ])
        }
        var args: [String: Value] = [
            "doc_id": .string("d"), "after_text": .string(anchor), "text": .string("New paragraph."),
        ]
        for (k, v) in extra { args[k] = v }
        let r = await server.invokeToolForTesting(name: "insert_paragraph", arguments: args)
        XCTAssertNotEqual(r.isError, true, text(r))
        _ = await server.invokeToolForTesting(name: "save_document", arguments: ["doc_id": .string("d")])
        return try XCTUnwrap(paragraph(containing: "New paragraph.", in: try unzipDocumentXML(at: path)))
    }

    // spec-example: che-word-mcp-tracked-changes-tools / Tracked insertion after an anchor text
    func testTrackedInsertionWrapsTheRunsAndTheParagraphMarkWithTheSessionAuthor() async throws {
        let p = try await insertAndSave(trackChanges: true)
        XCTAssertTrue(p.range(of: "<w:ins w:id=\"\\d+\" w:author=\"Editor B\" w:date=\"[^\"]+\"><w:r>",
                              options: .regularExpression) != nil, "runs must be wrapped in <w:ins> — got: \(p)")
        XCTAssertTrue(p.range(of: "<w:pPr>.*<w:rPr><w:ins w:id=\"\\d+\" w:author=\"Editor B\"",
                              options: .regularExpression) != nil, "paragraph mark must be marked inserted — got: \(p)")
        let ids = p.components(separatedBy: "<w:ins w:id=\"").dropFirst().map { $0.prefix(while: { $0 != "\"" }) }
        XCTAssertEqual(ids.count, 2, "got: \(p)")
        XCTAssertEqual(Set(ids).count, 1, "the runs and the mark are one revision — got: \(p)")
    }

    func testUntrackedInsertionCarriesNoRevisionMarkup() async throws {
        let p = try await insertAndSave(trackChanges: false)
        XCTAssertFalse(p.contains("<w:ins"), "got: \(p)")
    }

    // spec-example: che-word-mcp-insertion-tools / Indent and colour of the anchor paragraph
    func testAnchorFormattingIsInherited() async throws {
        let p = try await insertAndSave(trackChanges: true)
        XCTAssertTrue(p.contains("w:firstLine=\"720\""), "anchor first-line indent must be inherited — got: \(p)")
        XCTAssertTrue(p.range(of: "<w:r><w:rPr>[^<]*(<[^>]+>)*?<w:color w:val=\"1F3864\"", options: .regularExpression) != nil,
                      "anchor paragraph-mark colour must carry to the new RUN, not only the mark — got: \(p)")
    }

    // spec-example: che-word-mcp-insertion-tools / inherit_format false
    func testInheritFormatFalseKeepsThePlainParagraph() async throws {
        let p = try await insertAndSave(trackChanges: false, extra: ["inherit_format": .bool(false)])
        XCTAssertFalse(p.contains("w:firstLine"), "got: \(p)")
        XCTAssertFalse(p.contains("1F3864"), "got: \(p)")
    }

    // spec-example: che-word-mcp-insertion-tools / Explicit style
    func testExplicitStyleIsAppliedInsteadOfInheritance() async throws {
        let p = try await insertAndSave(trackChanges: false, extra: ["style": .string("Heading1")])
        XCTAssertTrue(p.contains("<w:pStyle w:val=\"Heading1\"/>"), "got: \(p)")
        XCTAssertFalse(p.contains("w:firstLine"), "an explicit style must not pick up the anchor's direct formatting — got: \(p)")
    }

    // MARK: - Verify round 1 (round 2 of #275)

    private func session(_ path: String, trackChanges: Bool, enableAuthor: String? = nil) async -> WordMCPServer {
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(name: "open_document", arguments: [
            "path": .string(path), "doc_id": .string("d"),
            "track_changes": .bool(trackChanges), "autosave_every": .int(0),
        ])
        if let enableAuthor {
            _ = await server.invokeToolForTesting(name: "enable_track_changes", arguments: [
                "doc_id": .string("d"), "author": .string(enableAuthor),
            ])
        }
        return server
    }

    private func call(_ server: WordMCPServer, _ name: String, _ args: [String: Value]) async -> CallTool.Result {
        var a = args; a["doc_id"] = .string("d")
        return await server.invokeToolForTesting(name: name, arguments: a)
    }

    /// Tracking follows the session opt-in, not the file's own review-mode
    /// setting (which produced "Unknown" revisions while the session reported
    /// track changes off).
    // spec-example: che-word-mcp-tracked-changes-tools / Review mode in the file only
    func testDocumentInReviewModeButSessionNotOptedInStaysUntracked() async throws {
        let path = try makeFixture(settingsTrackChanges: true)
        let server = await session(path, trackChanges: false)
        _ = await call(server, "insert_paragraph", ["after_text": .string("Alpha paragraph."), "text": .string("New paragraph.")])
        _ = await call(server, "save_document", [:])
        let p = try XCTUnwrap(paragraph(containing: "New paragraph.", in: try unzipDocumentXML(at: path)))
        XCTAssertFalse(p.contains("<w:ins"), "got: \(p)")
    }

    /// Opting in with track_changes: true on a document already in review
    /// mode must not leave the author as "Unknown".
    // spec-example: che-word-mcp-tracked-changes-tools / Default author on a file in review mode
    func testOptInOnADocumentAlreadyInReviewModeUsesTheDefaultAuthor() async throws {
        let path = try makeFixture(settingsTrackChanges: true)
        let server = await session(path, trackChanges: true)
        _ = await call(server, "insert_paragraph", ["after_text": .string("Alpha paragraph."), "text": .string("New paragraph.")])
        _ = await call(server, "save_document", [:])
        let p = try XCTUnwrap(paragraph(containing: "New paragraph.", in: try unzipDocumentXML(at: path)))
        XCTAssertTrue(p.contains("<w:ins"), "got: \(p)")
        XCTAssertFalse(p.contains("w:author=\"Unknown\""), "got: \(p)")
    }

    func testEnableTrackChangesInTheSessionTracksAndTheResultNamesTheRevision() async throws {
        let path = try makeFixture()
        let server = await session(path, trackChanges: false, enableAuthor: "Editor B")
        let r = await call(server, "insert_paragraph", ["after_text": .string("Alpha paragraph."), "text": .string("New paragraph.")])
        XCTAssertTrue(text(r).contains("revision id"), "result must name the revision — got: \(text(r))")
        _ = await call(server, "save_document", [:])
        let p = try XCTUnwrap(paragraph(containing: "New paragraph.", in: try unzipDocumentXML(at: path)))
        XCTAssertTrue(p.contains("w:author=\"Editor B\""), "got: \(p)")
    }

    func testAuthorAndDateArgumentsOverrideTheSessionAuthor() async throws {
        let p = try await insertAndSave(trackChanges: true, extra: [
            "author": .string("Reviewer X"), "date": .string("2026-10-01T00:00:00Z"),
        ])
        XCTAssertTrue(p.contains("w:author=\"Reviewer X\" w:date=\"2026-10-01T00:00:00Z\""), "got: \(p)")
    }

    /// Word's Enter at the end of a heading starts a paragraph in the style's
    /// `w:next` (Heading 1 → Normal), without the heading's direct formatting.
    // spec-example: che-word-mcp-insertion-tools / Paragraph after Heading 1
    func testAfterTextUnderAHeadingUsesTheNextStyle() async throws {
        let body = """
            <w:p><w:pPr><w:pStyle w:val="Heading1"/><w:ind w:left="360"/></w:pPr><w:r><w:t>Methods</w:t></w:r></w:p>\
            <w:p><w:r><w:t>Body.</w:t></w:r></w:p>
            """
        let p = try await insertAndSave(trackChanges: false, body: body, styles: Self.headingStyles, anchor: "Methods")
        XCTAssertFalse(p.contains("Heading1"), "a paragraph after a heading is body text — got: \(p)")
        XCTAssertTrue(p.contains("<w:pStyle w:val=\"Normal\"/>"), "got: \(p)")
        XCTAssertFalse(p.contains("w:left=\"360\""), "the heading's direct formatting does not carry — got: \(p)")
    }

    /// Enter at the start of a paragraph keeps its style for the new one.
    // spec-example: che-word-mcp-insertion-tools / Paragraph before Heading 1
    func testBeforeTextKeepsTheAnchorStyle() async throws {
        let body = """
            <w:p><w:pPr><w:pStyle w:val="Heading1"/></w:pPr><w:r><w:t>Methods</w:t></w:r></w:p>
            """
        let path = try makeFixture(body: body, styles: Self.headingStyles)
        let server = await session(path, trackChanges: false)
        _ = await call(server, "insert_paragraph", ["before_text": .string("Methods"), "text": .string("New paragraph.")])
        _ = await call(server, "save_document", [:])
        let p = try XCTUnwrap(paragraph(containing: "New paragraph.", in: try unzipDocumentXML(at: path)))
        XCTAssertTrue(p.contains("<w:pStyle w:val=\"Heading1\"/>"), "got: \(p)")
    }

    /// A client may send `after_text: null` for the anchor it does not use.
    /// Null and wrong types do not count as an anchor, so the paragraph is
    /// placed by `before_text` and takes the formatting of `before_text`.
    func testBeforeTextKeepsTheAnchorStyleWhenAfterTextIsNullOrNotAString() async throws {
        let body = """
            <w:p><w:pPr><w:pStyle w:val="Heading1"/></w:pPr><w:r><w:t>Methods</w:t></w:r></w:p>
            """
        for unused in [Value.null, .int(3)] {
            let path = try makeFixture(body: body, styles: Self.headingStyles)
            let server = await session(path, trackChanges: false)
            let r = await call(server, "insert_paragraph", [
                "after_text": unused, "before_text": .string("Methods"), "text": .string("New paragraph."),
            ])
            XCTAssertTrue(text(r).hasPrefix("Inserted paragraph before text"), "\(unused): got: \(text(r))")
            _ = await call(server, "save_document", [:])
            let p = try XCTUnwrap(paragraph(containing: "New paragraph.", in: try unzipDocumentXML(at: path)))
            XCTAssertTrue(p.contains("<w:pStyle w:val=\"Heading1\"/>"), "after_text \(unused): got: \(p)")
        }
    }

    // spec-example: che-word-mcp-insertion-tools / Hidden mark and page break before
    func testHiddenTextAndPageBreakBeforeAreNotInherited() async throws {
        let body = """
            <w:p><w:pPr><w:pageBreakBefore/><w:ind w:firstLine="720"/><w:rPr><w:vanish/></w:rPr></w:pPr><w:r><w:t>Alpha paragraph.</w:t></w:r></w:p>
            """
        let p = try await insertAndSave(trackChanges: false, body: body)
        XCTAssertTrue(p.contains("w:firstLine=\"720\""), "ordinary formatting still carries — got: \(p)")
        XCTAssertFalse(p.contains("pageBreakBefore"), "got: \(p)")
        XCTAssertFalse(p.contains("vanish"), "inserted text must not be hidden — got: \(p)")
    }

    /// Without paragraph-mark formatting, the new text takes the formatting
    /// at the insertion point: the anchor's last run (after) / first run (before).
    // spec-example: che-word-mcp-insertion-tools / Formatting of the adjacent run
    func testRunFormattingFallsBackToTheAdjacentRun() async throws {
        let body = """
            <w:p><w:r><w:rPr><w:rFonts w:ascii="Times New Roman" w:hAnsi="Times New Roman"/><w:sz w:val="24"/></w:rPr><w:t>Alpha paragraph.</w:t></w:r></w:p>
            """
        let p = try await insertAndSave(trackChanges: false, body: body)
        XCTAssertTrue(p.range(of: "<w:r><w:rPr>.*w:ascii=\"Times New Roman\".*<w:sz w:val=\"24\"/>.*</w:rPr><w:t>New paragraph.",
                              options: .regularExpression) != nil, "got: \(p)")
    }

    func testEveryAnchorKindIsTracked() async throws {
        for args: [String: Value] in [
            ["before_text": .string("Beta paragraph.")],
            ["index": .int(1)],
            [:],   // append
        ] {
            let path = try makeFixture()
            let server = await session(path, trackChanges: true, enableAuthor: "Editor B")
            var a = args; a["text"] = .string("New paragraph.")
            _ = await call(server, "insert_paragraph", a)
            _ = await call(server, "save_document", [:])
            let p = try XCTUnwrap(paragraph(containing: "New paragraph.", in: try unzipDocumentXML(at: path)), "\(args)")
            XCTAssertTrue(p.contains("<w:ins") && p.contains("w:author=\"Editor B\""), "\(args) — got: \(p)")
        }
    }

    /// The round trip the issue is about: insert tracked, save, reopen in a
    /// later session, reject — the paragraph is gone; two inserts, reject the
    /// first — the second stays and nothing else changes.
    func testRejectThroughMCPAfterReopenAndAfterASecondInsert() async throws {
        let path = try makeFixture()
        let first = await session(path, trackChanges: true, enableAuthor: "Editor B")
        _ = await call(first, "insert_paragraph", ["after_text": .string("Beta paragraph."), "text": .string("One.")])
        _ = await call(first, "insert_paragraph", ["after_text": .string("Alpha paragraph."), "text": .string("Two.")])
        _ = await call(first, "save_document", [:])
        _ = await call(first, "close_document", [:])

        let second = await session(path, trackChanges: true, enableAuthor: "Editor B")
        let revs = text(await call(second, "get_revisions", [:]))
        let ids = try NSRegularExpression(pattern: "\\[(\\d+)\\]").matches(in: revs, range: NSRange(revs.startIndex..., in: revs))
            .compactMap { Range($0.range(at: 1), in: revs).map { Int(revs[$0])! } }
        XCTAssertEqual(ids.count, 2, "both insertions must be read back — got: \(revs)")
        let rejected = ids.min()!
        _ = await call(second, "reject_revision", ["revision_id": .int(rejected)])
        _ = await call(second, "save_document", [:])
        let xml = try unzipDocumentXML(at: path)
        XCTAssertNil(paragraph(containing: "One.", in: xml), "got: \(xml)")
        // The paragraph itself is gone, not left empty with a stale mark.
        let paragraphs = try NSRegularExpression(pattern: "<w:p[ >]").numberOfMatches(in: xml, range: NSRange(xml.startIndex..., in: xml))
        XCTAssertEqual(paragraphs, 3, "Alpha, Two, Beta — got: \(xml)")
        XCTAssertFalse(xml.contains("w:id=\"\(rejected)\""), "no markup of the rejected revision may remain — got: \(xml)")
        XCTAssertNotNil(paragraph(containing: "Two.", in: xml))
        XCTAssertNotNil(paragraph(containing: "Alpha paragraph.", in: xml))
        XCTAssertNotNil(paragraph(containing: "Beta paragraph.", in: xml))
    }

    // MARK: - Verify round 2 (round 3 of #275)

    /// revert_to_disk / reload_from_disk swap in a fresh read; the session's
    /// opt-in must carry over, or the next insert is silently untracked.
    // spec-example: che-word-mcp-session-state-api / Opt-in after revert_to_disk
    func testSessionOptInSurvivesRevertToDisk() async throws {
        let path = try makeFixture()
        let server = await session(path, trackChanges: false, enableAuthor: "Editor B")
        _ = await call(server, "revert_to_disk", [:])
        let r = await call(server, "insert_paragraph", ["after_text": .string("Alpha paragraph."), "text": .string("After revert.")])
        XCTAssertTrue(text(r).contains("revision id"), "got: \(text(r))")
        _ = await call(server, "save_document", [:])
        let p = try XCTUnwrap(paragraph(containing: "After revert.", in: try unzipDocumentXML(at: path)))
        XCTAssertTrue(p.contains("w:author=\"Editor B\""), "got: \(p)")
    }

    /// An anchor whose paragraph-mark rPr holds only a revision marker (any
    /// tracked paragraph) has no mark formatting: fall back to the run.
    func testMarkerOnlyMarkRPrFallsBackToTheAdjacentRun() async throws {
        let body = """
            <w:p><w:pPr><w:rPr><w:ins w:id="5" w:author="A" w:date="2026-10-01T00:00:00Z"/></w:rPr></w:pPr>\
            <w:ins w:id="5" w:author="A" w:date="2026-10-01T00:00:00Z"><w:r><w:rPr><w:sz w:val="28"/></w:rPr><w:t>Alpha paragraph.</w:t></w:r></w:ins></w:p>
            """
        let p = try await insertAndSave(trackChanges: false, body: body)
        XCTAssertTrue(p.range(of: "<w:r><w:rPr>.*<w:sz w:val=\"28\"/>.*</w:rPr><w:t>New paragraph.", options: .regularExpression) != nil,
                      "got: \(p)")
    }

    func testAuthorWithControlCharactersIsRefused() async throws {
        let path = try makeFixture()
        let server = await session(path, trackChanges: true, enableAuthor: "Editor B")
        let r = await call(server, "insert_paragraph", [
            "after_text": .string("Alpha paragraph."), "text": .string("X."), "author": .string("Bad\u{01}Name"),
        ])
        XCTAssertEqual(r.isError, true, text(r))
    }

    func testNonStringDateIsRefusedAndDateIsIgnoredWhenUntracked() async throws {
        let path = try makeFixture()
        let tracked = await session(path, trackChanges: true, enableAuthor: "Editor B")
        let bad = await call(tracked, "insert_paragraph", [
            "after_text": .string("Alpha paragraph."), "text": .string("X."), "date": .int(5),
        ])
        XCTAssertEqual(bad.isError, true, text(bad))

        let path2 = try makeFixture()
        let untracked = await session(path2, trackChanges: false)
        let ok = await call(untracked, "insert_paragraph", [
            "after_text": .string("Alpha paragraph."), "text": .string("X."), "date": .string("not a date"),
        ])
        XCTAssertNotEqual(ok.isError, true, "date is ignored when not tracking — got: \(text(ok))")
    }

    /// The date an insertion was given is the one written; a form the parser
    /// does not read is refused, and the message shows the form it reads.
    // spec-example: che-word-mcp-tracked-changes-tools / Date with fractional seconds
    func testDateIsWrittenAndFractionalSecondsAreRefusedWithTheExpectedForm() async throws {
        let path = try makeFixture()
        let server = await session(path, trackChanges: true, enableAuthor: "Editor B")
        let insert: [String: Value] = ["after_text": .string("Alpha paragraph."), "text": .string("Dated.")]
        let refused = await call(server, "insert_paragraph", insert.merging(["date": .string("2026-10-01T08:00:00.000Z")]) { $1 })
        XCTAssertEqual(refused.isError, true, text(refused))
        XCTAssertTrue(text(refused).contains("must have the form 2026-10-01T00:00:00Z"), "got: \(text(refused))")
        let r = await call(server, "insert_paragraph", insert.merging(["date": .string("2026-10-01T08:00:00+08:00")]) { $1 })
        XCTAssertNotEqual(r.isError, true, text(r))
        _ = await call(server, "save_document", [:])
        let p = try XCTUnwrap(paragraph(containing: "Dated.", in: try unzipDocumentXML(at: path)))
        XCTAssertEqual(p.components(separatedBy: "w:date=\"2026-10-01T00:00:00Z\"").count, 3, "runs and mark — got: \(p)")
    }

    func testIntoTableCellIsTracked() async throws {
        let body = "<w:tbl><w:tr><w:tc><w:p><w:r><w:t>cell</w:t></w:r></w:p></w:tc></w:tr></w:tbl>"
        let path = try makeFixture(body: body)
        let server = await session(path, trackChanges: true, enableAuthor: "Editor B")
        _ = await call(server, "insert_paragraph", [
            "into_table_cell": .object(["table_index": .int(0), "row": .int(0), "col": .int(0)]), "text": .string("New paragraph."),
        ])
        _ = await call(server, "save_document", [:])
        let p = try XCTUnwrap(paragraph(containing: "New paragraph.", in: try unzipDocumentXML(at: path)))
        XCTAssertTrue(p.contains("<w:ins") && p.contains("w:author=\"Editor B\""), "got: \(p)")
    }

    // MARK: - Verify round 3 (round 4 of #275)

    /// author / date are documented as ignored unless the insertion is
    /// tracked — their types too.
    // spec-example: che-word-mcp-tracked-changes-tools / Author and date in an untracked insertion
    func testAuthorAndDateOfAnyTypeAreIgnoredWhenUntracked() async throws {
        let path = try makeFixture()
        let server = await session(path, trackChanges: false)
        let r = await call(server, "insert_paragraph", [
            "after_text": .string("Alpha paragraph."), "text": .string("X."), "author": .int(42), "date": .int(5),
        ])
        XCTAssertNotEqual(r.isError, true, text(r))
    }

    /// XML 1.0 has no U+FFFE / U+FFFF either.
    // spec-example: che-word-mcp-tracked-changes-tools / Author with a character XML cannot store
    func testAuthorWithANoncharacterIsRefused() async throws {
        let path = try makeFixture()
        let server = await session(path, trackChanges: true, enableAuthor: "Editor B")
        let r = await call(server, "insert_paragraph", [
            "after_text": .string("Alpha paragraph."), "text": .string("X."), "author": .string("Bad\u{FFFF}Name"),
        ])
        XCTAssertEqual(r.isError, true, text(r))
    }

    /// The session author is what insert_paragraph uses by default.
    func testEnableTrackChangesRefusesAnAuthorXMLCannotStore() async throws {
        let path = try makeFixture()
        let server = await session(path, trackChanges: false)
        let r = await call(server, "enable_track_changes", ["author": .string("Bad\u{01}Name")])
        XCTAssertEqual(r.isError, true, text(r))
    }

    private static let wordParagraphWithACommentRange = """
        <w:p><w:r><w:t>Alpha paragraph.</w:t></w:r></w:p>\
        <w:p><w:pPr><w:rPr><w:ins w:id="5" w:author="Reviewer A" w:date="2026-10-01T00:00:00Z"/></w:rPr></w:pPr>\
        <w:commentRangeStart w:id="9"/><w:ins w:id="6" w:author="Reviewer A" w:date="2026-10-01T00:00:00Z"><w:r><w:t>Word paragraph.</w:t></w:r></w:ins><w:commentRangeEnd w:id="9"/></w:p>\
        <w:p><w:r><w:t>Beta paragraph.</w:t></w:r></w:p>
        """

    /// Bulk reject used to drop the per-revision refusal and report every
    /// revision rejected.
    func testRejectAllNamesTheRevisionsItCouldNotReject() async throws {
        for (tool, args) in [("reject_all_revisions", [String: Value]()), ("reject_revision", ["all": Value.bool(true)])] {
            let path = try makeFixture(body: Self.wordParagraphWithACommentRange)
            let server = await session(path, trackChanges: true, enableAuthor: "Editor B")
            let r = text(await call(server, tool, args))
            XCTAssertTrue(r.contains("Rejected 1 of 2"), "\(tool): got: \(r)")
            XCTAssertTrue(r.contains("[5]"), "\(tool) must name the revision it kept — got: \(r)")
            let left = text(await call(server, "get_revisions", [:]))
            XCTAssertTrue(left.contains("[5]"), "got: \(left)")
        }
    }

    // spec-example: che-word-mcp-session-state-api / Opt-in after recover_from_autosave
    func testSessionOptInSurvivesRecoverFromAutosave() async throws {
        let path = try makeFixture()
        try FileManager.default.copyItem(atPath: path, toPath: path + ".autosave.docx")
        let server = await session(path, trackChanges: false, enableAuthor: "Editor B")
        let recovered = await call(server, "recover_from_autosave", ["discard_changes": .bool(true)])
        XCTAssertNotEqual(recovered.isError, true, text(recovered))
        let r = await call(server, "insert_paragraph", ["after_text": .string("Alpha paragraph."), "text": .string("After recover.")])
        XCTAssertTrue(text(r).contains("revision id"), "got: \(text(r))")
        _ = await call(server, "save_document", [:])
        let p = try XCTUnwrap(paragraph(containing: "After recover.", in: try unzipDocumentXML(at: path)))
        XCTAssertTrue(p.contains("w:author=\"Editor B\""), "got: \(p)")
    }

    // MARK: - Review of round 4 against ooxml-swift 3.22.0

    /// Text left in an inserted paragraph with a table after it: the library
    /// refuses to reject the paragraph mark. A second revision can be rejected.
    private static let refusedMarkAndADeletion = """
        <w:p><w:pPr><w:rPr><w:ins w:id="5" w:author="Reviewer A" w:date="2026-10-01T00:00:00Z"/></w:rPr></w:pPr><w:r><w:t>Kept text.</w:t></w:r></w:p>\
        <w:tbl><w:tr><w:tc><w:p><w:r><w:t>cell</w:t></w:r></w:p></w:tc></w:tr></w:tbl>\
        <w:p><w:r><w:t xml:space="preserve">Stays </w:t></w:r><w:del w:id="6" w:author="Reviewer A" w:date="2026-10-01T00:00:00Z"><w:r><w:delText>gone</w:delText></w:r></w:del></w:p>
        """

    /// The bulk tools listed a kept revision with the Swift rendering of the
    /// error (`cannotReject("…")`) instead of the text the single call gives.
    // spec-example: che-word-mcp-tracked-changes-tools / Reason of a kept revision
    func testBulkRejectGivesTheReasonOfTheSingleReject() async throws {
        for (tool, args) in [("reject_all_revisions", [String: Value]()), ("reject_revision", ["all": Value.bool(true)])] {
            let path = try makeFixture(body: Self.refusedMarkAndADeletion)
            let server = await session(path, trackChanges: false)
            let single = await call(server, "reject_revision", ["revision_id": .int(5)])
            XCTAssertEqual(single.isError, true, text(single))
            let reason = text(single).replacingOccurrences(of: "Error: ", with: "")
            XCTAssertTrue(reason.hasPrefix("Cannot reject revision"), "got: \(reason)")
            let r = text(await call(server, tool, args))
            XCTAssertEqual(r, "Rejected 1 of 2 revision(s); 1 left pending:\n  [5] \(reason)", tool)
        }
    }

    // spec-example: che-word-mcp-tracked-changes-tools / Two revisions accepted
    func testBulkAcceptReportsHowManyWereAccepted() async throws {
        for (tool, args) in [("accept_all_revisions", [String: Value]()), ("accept_revision", ["all": Value.bool(true)])] {
            let path = try makeFixture(body: Self.refusedMarkAndADeletion)
            let server = await session(path, trackChanges: false)
            let r = text(await call(server, tool, args))
            XCTAssertEqual(r, "Accepted 2 revision(s)", tool)
            _ = await call(server, "save_document", [:])
            let xml = try unzipDocumentXML(at: path)
            XCTAssertFalse(xml.contains("<w:ins") || xml.contains("<w:del"), "\(tool): got: \(xml)")
            XCTAssertNotNil(paragraph(containing: "Kept text.", in: xml), tool)
        }
    }

    /// The bulk calls act on headers, footers and notes too; the count says so.
    // spec-example: che-word-mcp-tracked-changes-tools / Revision in a header
    func testBulkRejectCountsRevisionsOutsideTheBody() async throws {
        let header = "<w:p><w:ins w:id=\"9\" w:author=\"Reviewer A\" w:date=\"2026-10-01T00:00:00Z\"><w:r><w:t>In the header.</w:t></w:r></w:ins></w:p>"
        let path = try makeFixture(body: Self.refusedMarkAndADeletion, header: header)
        let server = await session(path, trackChanges: false)
        let r = text(await call(server, "reject_all_revisions", [:]))
        XCTAssertTrue(r.hasPrefix("Rejected 2 of 3 revision(s); 1 left pending:"), "got: \(r)")
    }

    /// #280 through the MCP tools: a paragraph inserted above a revision must
    /// not move accept / reject to another paragraph.
    func testAcceptAndRejectFindTheRevisionAfterAnInsertAbove() async throws {
        let body = """
            <w:p><w:r><w:t>Alpha paragraph.</w:t></w:r></w:p>\
            <w:p><w:r><w:t xml:space="preserve">Beta </w:t></w:r><w:ins w:id="1" w:author="Reviewer A" w:date="2026-10-01T00:00:00Z"><w:r><w:t>added</w:t></w:r></w:ins></w:p>
            """
        for (tool, addedStays) in [("accept_revision", true), ("reject_revision", false)] {
            let path = try makeFixture(body: body)
            let server = await session(path, trackChanges: false)
            _ = await call(server, "insert_paragraph", ["index": .int(0), "text": .string("Zero.")])
            let r = await call(server, tool, ["revision_id": .int(1)])
            XCTAssertNotEqual(r.isError, true, text(r))
            _ = await call(server, "save_document", [:])
            let xml = try unzipDocumentXML(at: path)
            XCTAssertFalse(xml.contains("<w:ins"), "\(tool): got: \(xml)")
            XCTAssertEqual(xml.contains("added"), addedStays, "\(tool): got: \(xml)")
            XCTAssertNotNil(paragraph(containing: "Alpha paragraph.", in: xml), "\(tool): got: \(xml)")
        }
    }

    /// #280, the delete direction: removing a paragraph above shifts every
    /// stored index the other way.
    func testAcceptAndRejectFindTheRevisionAfterADeleteAbove() async throws {
        let body = """
            <w:p><w:r><w:t>Alpha paragraph.</w:t></w:r></w:p>\
            <w:p><w:r><w:t xml:space="preserve">Beta </w:t></w:r><w:ins w:id="1" w:author="Reviewer A" w:date="2026-10-01T00:00:00Z"><w:r><w:t>added</w:t></w:r></w:ins></w:p>\
            <w:p><w:r><w:t>Gamma paragraph.</w:t></w:r></w:p>
            """
        for (tool, addedStays) in [("accept_revision", true), ("reject_revision", false)] {
            let path = try makeFixture(body: body)
            let server = await session(path, trackChanges: false)
            let deleted = await call(server, "delete_paragraph", ["index": .int(0)])
            XCTAssertNotEqual(deleted.isError, true, text(deleted))
            let r = await call(server, tool, ["revision_id": .int(1)])
            XCTAssertNotEqual(r.isError, true, text(r))
            _ = await call(server, "save_document", [:])
            let xml = try unzipDocumentXML(at: path)
            XCTAssertFalse(xml.contains("<w:ins"), "\(tool): got: \(xml)")
            XCTAssertEqual(xml.contains("added"), addedStays, "\(tool): got: \(xml)")
            XCTAssertNotNil(paragraph(containing: "Gamma paragraph.", in: xml), "\(tool): got: \(xml)")
        }
    }

    /// #280: revisions the tools create themselves recorded no paragraph and
    /// always resolved to the first one.
    func testRejectFindsARevisionATrackedToolMade() async throws {
        let path = try makeFixture()
        let server = await session(path, trackChanges: true)
        let inserted = await call(server, "insert_text_as_revision", [
            "paragraph_index": .int(1), "position": .int(4), "text": .string("XYZ")])
        XCTAssertNotEqual(inserted.isError, true, text(inserted))
        let id = try XCTUnwrap(
            text(inserted).split(whereSeparator: { !$0.isNumber }).first.flatMap { Int($0) }, text(inserted))
        _ = await call(server, "insert_paragraph", ["index": .int(0), "text": .string("Zero.")])
        let rejected = await call(server, "reject_revision", ["revision_id": .int(id)])
        XCTAssertNotEqual(rejected.isError, true, text(rejected))
        _ = await call(server, "save_document", [:])
        let xml = try unzipDocumentXML(at: path)
        XCTAssertFalse(xml.contains("XYZ"), "got: \(xml)")
        XCTAssertNotNil(paragraph(containing: "Alpha paragraph.", in: xml), "got: \(xml)")
    }

    /// #274: one body edit rewrote every paragraph without its theme colour
    /// and theme font. The fixture is the one in the issue.
    func testThemeAttributesSurviveABodyEdit() async throws {
        let rPr = "<w:rPr><w:rFonts w:eastAsiaTheme=\"minorEastAsia\"/><w:color w:val=\"000000\" w:themeColor=\"text1\"/><w:lang w:eastAsia=\"ja-JP\"/></w:rPr>"
        func para(_ content: String, _ extra: String = "") -> String {
            "<w:p><w:pPr><w:ind w:firstLine=\"720\"/>\(rPr)</w:pPr><w:r>\(rPr)<w:t>\(content)</w:t></w:r>\(extra)</w:p>"
        }
        let ins = "<w:ins w:id=\"1\" w:author=\"Reviewer\" w:date=\"2026-10-01T00:00:00Z\"><w:r>\(rPr)<w:t>inserted</w:t></w:r></w:ins>"
        let path = try makeFixture(body: para("Alpha paragraph.", ins) + para("Beta paragraph.") + para("Gamma paragraph."))
        let server = await session(path, trackChanges: true)
        let r = await call(server, "insert_paragraph", [
            "after_text": .string("Alpha paragraph."), "text": .string("New paragraph."), "inherit_format": .bool(false)])
        XCTAssertNotEqual(r.isError, true, text(r))
        _ = await call(server, "save_document", [:])
        let xml = try unzipDocumentXML(at: path)
        XCTAssertNotNil(paragraph(containing: "New paragraph.", in: xml), "got: \(xml)")
        XCTAssertEqual(xml.components(separatedBy: "w:themeColor=\"text1\"").count - 1, 7, "got: \(xml)")
        XCTAssertEqual(xml.components(separatedBy: "w:eastAsiaTheme=\"minorEastAsia\"").count - 1, 7, "got: \(xml)")
    }

    // spec-example: che-word-mcp-session-state-api / Opt-in after reload_from_disk
    func testSessionOptInSurvivesReloadFromDisk() async throws {
        let path = try makeFixture()
        let server = await session(path, trackChanges: false, enableAuthor: "Editor B")
        let reloaded = await call(server, "reload_from_disk", ["force": .bool(true)])
        XCTAssertNotEqual(reloaded.isError, true, text(reloaded))
        _ = await call(server, "insert_paragraph", ["after_text": .string("Alpha paragraph."), "text": .string("After reload.")])
        _ = await call(server, "save_document", [:])
        let p = try XCTUnwrap(paragraph(containing: "After reload.", in: try unzipDocumentXML(at: path)))
        XCTAssertTrue(p.contains("<w:ins") && p.contains("w:author=\"Editor B\""), "got: \(p)")
    }

    /// Opting out ends tracking, also after the document is read again.
    // spec-example: che-word-mcp-tracked-changes-tools / Insert after disable_track_changes
    func testDisableTrackChangesEndsTheOptIn() async throws {
        let path = try makeFixture()
        let server = await session(path, trackChanges: true, enableAuthor: "Editor B")
        _ = await call(server, "disable_track_changes", [:])
        for step in ["before the revert", "after the revert"] {
            let r = await call(server, "insert_paragraph", ["after_text": .string("Alpha paragraph."), "text": .string("X.")])
            XCTAssertNotEqual(r.isError, true, text(r))
            XCTAssertFalse(text(r).contains("revision id"), "\(step): got: \(text(r))")
            _ = await call(server, "revert_to_disk", [:])
        }
    }

    /// The session opened with `track_changes: true` enforced tracking on every
    /// store, so `disable_track_changes` was undone by its own store.
    func testDisableTrackChangesStaysOffInASessionOpenedWithTracking() async throws {
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(name: "open_document", arguments: [
            "path": .string(try makeFixture()), "doc_id": .string("d"), "track_changes": .bool(true),
        ])
        _ = await server.invokeToolForTesting(name: "disable_track_changes", arguments: ["doc_id": .string("d")])
        let off = await server.isTrackChangesEnabledForTesting("d")
        XCTAssertEqual(off, false)
        _ = await server.invokeToolForTesting(name: "insert_paragraph", arguments: [
            "doc_id": .string("d"), "text": .string("Plain.")])
        let afterAnEdit = await server.isTrackChangesEnabledForTesting("d")
        XCTAssertEqual(afterAnEdit, false, "an edit must not turn tracking back on")
        _ = await server.invokeToolForTesting(name: "enable_track_changes", arguments: [
            "doc_id": .string("d"), "author": .string("Editor B")])
        let on = await server.isTrackChangesEnabledForTesting("d")
        XCTAssertEqual(on, true)
    }

    /// `create_document(track_changes: true)` opts in as `open_document` does;
    /// `after_image_id` is the anchor kind no other test tracks.
    // spec-example: che-word-mcp-tracked-changes-tools / Paragraph after an image in a new document
    func testCreateDocumentOptsInAndAfterImageIdIsTracked() async throws {
        let png = tempDir.appendingPathComponent("pixel.png")
        try XCTUnwrap(Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")).write(to: png)
        let server = await WordMCPServer()
        _ = await call(server, "create_document", ["track_changes": .bool(true)])
        let image = text(await call(server, "insert_image_from_path", [
            "path": .string(png.path), "width": .int(20), "height": .int(20),
        ]))
        let idRange = try XCTUnwrap(image.range(of: "rId\\d+", options: .regularExpression), "got: \(image)")
        let r = await call(server, "insert_paragraph", [
            "after_image_id": .string(String(image[idRange])), "text": .string("Caption."),
        ])
        XCTAssertTrue(text(r).contains("as a tracked insertion (revision id "), "got: \(text(r))")
        let saved = tempDir.appendingPathComponent("created.docx").path
        _ = await call(server, "save_document", ["path": .string(saved)])
        let p = try XCTUnwrap(paragraph(containing: "Caption.", in: try unzipDocumentXML(at: saved)))
        XCTAssertTrue(p.contains("<w:ins") && p.contains("w:author=\"CheWordMCP\""), "got: \(p)")
    }

    /// Since 3.22.0 a save rewrites only the edited blocks. A tracked insertion
    /// at an anchor adds one paragraph and leaves the bytes of the others.
    func testTrackedInsertionLeavesTheOtherParagraphsAsTheyWere() async throws {
        let anchor = "<w:p><w:pPr><w:ind w:firstLine=\"720\"/></w:pPr><w:r><w:t>Alpha paragraph.</w:t></w:r></w:p>"
        let other = "<w:p><w:r><w:rPr><w:i w:val=\"false\"/></w:rPr><w:t>Beta paragraph.</w:t></w:r><w:r><w:ptab w:relativeTo=\"margin\" w:alignment=\"right\" w:leader=\"none\"/></w:r></w:p>"
        let path = try makeFixture(body: anchor + other)
        let server = await session(path, trackChanges: true, enableAuthor: "Editor B")
        _ = await call(server, "insert_paragraph", ["after_text": .string("Alpha paragraph."), "text": .string("New paragraph.")])
        _ = await call(server, "save_document", [:])
        let xml = try unzipDocumentXML(at: path)
        XCTAssertTrue(xml.contains("<w:body>" + anchor), "got: \(xml)")
        XCTAssertTrue(xml.contains(other + "<w:sectPr"), "got: \(xml)")
        XCTAssertNotNil(paragraph(containing: "New paragraph.", in: xml))
    }

    /// Text found inside a table puts the paragraph beside the table, so there
    /// is no paragraph at the insertion point to take formatting from.
    // spec-example: che-word-mcp-insertion-tools / Anchor text in a table cell
    func testAnchorTextInsideATableIsNotInherited() async throws {
        let body = """
            <w:tbl><w:tr><w:tc><w:p><w:pPr><w:ind w:firstLine="720"/></w:pPr><w:r><w:rPr><w:b/></w:rPr><w:t>cell</w:t></w:r></w:p></w:tc></w:tr></w:tbl>\
            <w:p><w:r><w:t>Beta paragraph.</w:t></w:r></w:p>
            """
        let p = try await insertAndSave(trackChanges: false, body: body, anchor: "cell")
        XCTAssertFalse(p.contains("<w:ind") || p.contains("<w:b/>"), "got: \(p)")
    }
}
