import XCTest
import CheMCPKit
import OOXMLSwift
@testable import CheWordMCP

/// PsychQuant/che-word-mcp#90 (H₀ Unicode subscript anchors) + its PR #115
/// verify follow-ups #150 (anchor-not-found hint / schema honesty), #151
/// (expose on search_text/replace_text/search_text_batch), #152 (reject
/// unknown/typo'd match_options keys), #154 (test coverage gaps: isError
/// assertions, insert_equation/insert_image_from_path E2E, explicit-false).
///
/// PR #115 itself was never merged (still open, branch `codex/math-script
/// -match-options`, depended on a since-superseded ooxml-swift feature
/// branch) — none of the `match_options` wiring existed in this repo's
/// `main` before this batch of work. Everything here tests THIS batch's
/// implementation from scratch, not PR #115's code.
final class Issue90MathScriptMatchOptionsTests: XCTestCase {

    // MARK: - Helpers

    private func textOf(_ r: CallTool.Result) -> String {
        r.content.compactMap { item -> String? in
            if case let .text(t, _, _) = item { return t } else { return nil }
        }.joined(separator: "\n")
    }

    /// One paragraph whose flattened text is the ASCII form `H0` — standing
    /// in for what real OMML's `MathSubSuperScript.visibleText` actually
    /// emits (`H0`, not `H₀`) per #90's diagnosed root cause. Building a
    /// literal plain-text paragraph is sufficient here: `match_options`
    /// operates on flattened text regardless of whether the ASCII came from
    /// OMML flatten or a literal text run — the matching logic doesn't know
    /// or care which.
    private func makeH0Fixture() throws -> URL {
        var doc = WordDocument()
        doc.body.children.append(.paragraph(Paragraph(runs: [Run(text: "Under H0 the test statistic follows a chi-square distribution.")])))
        let url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("issue90_h0_\(UUID().uuidString).docx")
        try DocxWriter.write(doc, to: url)
        return url
    }

    /// `content` in the middle one of three paragraphs, so a test can tell
    /// "right after the anchor" from "at the end" and "at the start".
    private static func surrounded(_ content: String) -> String {
        "<w:p><w:r><w:t>First paragraph.</w:t></w:r></w:p>"
            + "<w:p>\(content)</w:p>"
            + "<w:p><w:r><w:t>Last paragraph.</w:t></w:r></w:p>"
    }

    /// A package written from raw XML, for content the typed model should
    /// not have built itself (real `<m:oMath>` as an editor writes it).
    private func makeFixture(body: String) throws -> URL {
        let header = #"<?xml version="1.0" encoding="UTF-8" standalone="yes"?>"#
        let types = header
            + #"<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">"#
            + #"<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>"#
            + #"<Default Extension="xml" ContentType="application/xml"/>"#
            + #"<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>"#
            + "</Types>"
        let rels = header
            + #"<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">"#
            + #"<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>"#
            + "</Relationships>"
        let document = header
            + #"<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main""#
            + #" xmlns:m="http://schemas.openxmlformats.org/officeDocument/2006/math"><w:body>"#
            + body + "<w:sectPr/></w:body></w:document>"

        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("issue90-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }
        let staging = root.appendingPathComponent("staging")
        for (path, content) in [("[Content_Types].xml", types), ("_rels/.rels", rels), ("word/document.xml", document)] {
            let url = staging.appendingPathComponent(path)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try content.write(to: url, atomically: true, encoding: .utf8)
        }
        let docx = root.appendingPathComponent("fixture.docx")
        try ZipHelper.zip(staging, to: docx)
        return docx
    }

    /// Saves the session and returns the XML of each body paragraph, in order.
    private func savedParagraphs(_ server: WordMCPServer, docId: String) async throws -> [String] {
        let out = FileManager.default.temporaryDirectory
            .appendingPathComponent("issue90-saved-\(UUID().uuidString).docx")
        defer { try? FileManager.default.removeItem(at: out) }
        let saved = await server.invokeToolForTesting(
            name: "save_document", arguments: ["doc_id": .string(docId), "path": .string(out.path)])
        XCTAssertNotEqual(saved.isError, true, textOf(saved))
        let parts = try RawPartChannel.readAllParts(from: out)
        let xml = String(decoding: parts["word/document.xml"] ?? Data(), as: UTF8.self)
        return xml.components(separatedBy: "</w:p>").dropLast().map { $0 + "</w:p>" }
    }

    private func writeOnePixelPNG() throws -> URL {
        let png: [UInt8] = [
            0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
            0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
            0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
            0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
            0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41,
            0x54, 0x78, 0x9C, 0x62, 0x00, 0x01, 0x00, 0x00,
            0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
            0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
            0x42, 0x60, 0x82
        ]
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("issue90-\(UUID().uuidString).png")
        try Data(png).write(to: url)
        return url
    }

    // MARK: - #90 core case: Unicode needle vs ASCII (OMML-flattened) haystack

    func testInsertParagraphAfterUnicodeSubscriptNeedleMatchesASCIIHaystack() async throws {
        let fixture = try makeH0Fixture()
        defer { try? FileManager.default.removeItem(at: fixture) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("h0-1")]
        )

        // Flag OFF: "H₀" (Unicode) must NOT match "H0" (ASCII) — this IS
        // #90's original bug, still true by default (backward compatible).
        let withoutFlag = await server.invokeToolForTesting(
            name: "insert_paragraph",
            arguments: ["doc_id": .string("h0-1"), "text": .string("new"), "after_text": .string("H₀")]
        )
        XCTAssertEqual(withoutFlag.isError, true, textOf(withoutFlag))

        // Flag ON: same call now succeeds.
        let withFlag = await server.invokeToolForTesting(
            name: "insert_paragraph",
            arguments: [
                "doc_id": .string("h0-1"), "text": .string("new"), "after_text": .string("H₀"),
                "match_options": .object(["math_script_insensitive": .bool(true)]),
            ]
        )
        XCTAssertNotEqual(withFlag.isError, true, textOf(withFlag))
    }

    /// #90's diagnosis comment explicitly named `X̄` (combining macron,
    /// U+0304) as a case the original #90 fix did NOT cover ("X̄ (combining
    /// macron) explicitly listed in this issue is NOT covered yet" — PR #115
    /// verify comment, 2026-05-02). ooxml-swift's `AnchorLookupOptions
    /// .canonicalizeMathScriptVariants` has since gained NFD-decompose +
    /// nonspacing-mark-stripping (its own doc comment names `X̄ ↔ X`
    /// explicitly) — confirmed end-to-end here, not just trusted from the
    /// docstring, since this is the one Unicode class #90's own history
    /// flagged as a known gap at the time.
    func testInsertParagraphAfterCombiningMacronNeedleMatchesPlainLetterHaystack() async throws {
        var doc = WordDocument()
        doc.body.children.append(.paragraph(Paragraph(runs: [Run(text: "Let X denote the sample mean.")])))
        let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("issue90_macron_\(UUID().uuidString).docx")
        try DocxWriter.write(doc, to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(url.path), "doc_id": .string("macron-1")]
        )
        let withoutFlag = await server.invokeToolForTesting(
            name: "insert_paragraph",
            arguments: ["doc_id": .string("macron-1"), "text": .string("new"), "after_text": .string("X̄")]
        )
        XCTAssertEqual(withoutFlag.isError, true, textOf(withoutFlag))

        let withFlag = await server.invokeToolForTesting(
            name: "insert_paragraph",
            arguments: [
                "doc_id": .string("macron-1"), "text": .string("new"), "after_text": .string("X̄"),
                "match_options": .object(["math_script_insensitive": .bool(true)]),
            ]
        )
        XCTAssertNotEqual(withFlag.isError, true, textOf(withFlag))
    }

    // MARK: - #90: anchors inside real formulas

    private static func mathRun(_ text: String) -> String {
        "<m:r><m:t>\(text)</m:t></m:r>"
    }

    private static func subscripted(_ base: String, _ sub: String) -> String {
        "<m:oMath><m:sSub><m:e>\(mathRun(base))</m:e><m:sub>\(mathRun(sub))</m:sub></m:sSub></m:oMath>"
    }

    /// The three anchors #90 names, each typed the way a reader sees it
    /// while the document holds a formula, not text that looks like one.
    func testAnchorsNamedInTheIssueMatchRealFormulas() async throws {
        let macron = #"<m:oMath><m:acc><m:accPr><m:chr m:val="\#u{0304}"/></m:accPr><m:e><m:r><m:t>X</m:t></m:r></m:e></m:acc></m:oMath>"#
        let cases: [(name: String, formula: String, needle: String)] = [
            ("subscript digit", Self.subscripted("H", "0"), "Under H₀ we"),
            ("Greek base", Self.subscripted("α", "1"), "Under α₁ we"),
            ("combining macron", macron, "Under X̄ we"),
        ]
        for (index, item) in cases.enumerated() {
            let content = #"<w:r><w:t xml:space="preserve">Under </w:t></w:r>"# + item.formula
                + #"<w:r><w:t xml:space="preserve"> we expect no effect.</w:t></w:r>"#
            let fixture = try makeFixture(body: Self.surrounded(content))
            let server = await WordMCPServer()
            let docId = "omml-\(index)"
            _ = await server.invokeToolForTesting(
                name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string(docId)])

            let withFlag = await server.invokeToolForTesting(name: "insert_paragraph", arguments: [
                "doc_id": .string(docId), "text": .string("NEW"), "after_text": .string(item.needle),
                "match_options": .object(["math_script_insensitive": .bool(true)]),
            ])
            XCTAssertNotEqual(withFlag.isError, true, "\(item.name): \(textOf(withFlag))")
            let paragraphs = try await savedParagraphs(server, docId: docId)
            XCTAssertEqual(paragraphs.firstIndex { $0.contains("NEW") }, 2, "\(item.name): \(paragraphs)")
            XCTAssertTrue(paragraphs[1].contains(item.formula), "\(item.name): the formula must stay: \(paragraphs[1])")
        }
    }

    /// Without the option a formula's subscript still reads as plain digits:
    /// the ASCII spelling matches and the Unicode one does not.
    func testFormulaAnchorStaysExactByDefault() async throws {
        let content = #"<w:r><w:t xml:space="preserve">Under </w:t></w:r>"# + Self.subscripted("H", "0")
        let fixture = try makeFixture(body: Self.surrounded(content))
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("omml-off")])
        for (needle, matches) in [("Under H₀", false), ("Under H0", true)] {
            let r = await server.invokeToolForTesting(name: "insert_paragraph", arguments: [
                "doc_id": .string("omml-off"), "text": .string("NEW"), "after_text": .string(needle),
            ])
            XCTAssertEqual(r.isError != true, matches, "\(needle): \(textOf(r))")
        }
    }

    // MARK: - #154: result.isError assertions (not just text content)

    func testInsertParagraphMathScriptFlagOnIsNotError() async throws {
        let fixture = try makeH0Fixture()
        defer { try? FileManager.default.removeItem(at: fixture) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("iserr-1")]
        )
        let r = await server.invokeToolForTesting(
            name: "insert_paragraph",
            arguments: [
                "doc_id": .string("iserr-1"), "text": .string("new"), "after_text": .string("H₀"),
                "match_options": .object(["math_script_insensitive": .bool(true)]),
            ]
        )
        XCTAssertNotEqual(r.isError, true, textOf(r))
    }

    // MARK: - #154: end-to-end for insert_equation

    func testInsertEquationAfterUnicodeSubscriptNeedleWithFlagOn() async throws {
        let fixture = try makeFixture(body: Self.surrounded("<w:r><w:t>Under H0 the test statistic follows a distribution.</w:t></w:r>"))
        defer { try? FileManager.default.removeItem(at: fixture) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("eq-1")]
        )

        let withoutFlag = await server.invokeToolForTesting(
            name: "insert_equation",
            arguments: [
                "doc_id": .string("eq-1"), "latex": .string("x^2"),
                "after_text": .string("H₀"),
            ]
        )
        XCTAssertEqual(withoutFlag.isError, true, textOf(withoutFlag))

        let withFlag = await server.invokeToolForTesting(
            name: "insert_equation",
            arguments: [
                "doc_id": .string("eq-1"), "latex": .string("x^2"),
                "after_text": .string("H₀"),
                "match_options": .object(["math_script_insensitive": .bool(true)]),
            ]
        )
        XCTAssertNotEqual(withFlag.isError, true, textOf(withFlag))
        XCTAssertTrue(textOf(withFlag).contains("Inserted equation"), textOf(withFlag))

        let paragraphs = try await savedParagraphs(server, docId: "eq-1")
        XCTAssertEqual(paragraphs.count, 4, "one new paragraph, the equation: \(paragraphs)")
        XCTAssertEqual(paragraphs.firstIndex { $0.contains("<m:oMath") }, 2,
                       "the equation must come right after the paragraph with H0: \(paragraphs)")
    }

    // MARK: - #154: end-to-end for insert_image_from_path

    func testInsertImageFromPathAfterUnicodeSubscriptNeedleWithFlagOn() async throws {
        let fixture = try makeFixture(body: Self.surrounded("<w:r><w:t>Under H0 the test statistic follows a distribution.</w:t></w:r>"))
        defer { try? FileManager.default.removeItem(at: fixture) }
        let png = try writeOnePixelPNG()
        defer { try? FileManager.default.removeItem(at: png) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("img-1")]
        )

        let withoutFlag = await server.invokeToolForTesting(
            name: "insert_image_from_path",
            arguments: ["doc_id": .string("img-1"), "path": .string(png.path), "after_text": .string("H₀")]
        )
        XCTAssertEqual(withoutFlag.isError, true, textOf(withoutFlag))

        let withFlag = await server.invokeToolForTesting(
            name: "insert_image_from_path",
            arguments: [
                "doc_id": .string("img-1"), "path": .string(png.path), "after_text": .string("H₀"),
                "match_options": .object(["math_script_insensitive": .bool(true)]),
            ]
        )
        XCTAssertNotEqual(withFlag.isError, true, textOf(withFlag))

        let paragraphs = try await savedParagraphs(server, docId: "img-1")
        XCTAssertEqual(paragraphs.count, 4, "one new paragraph, the image: \(paragraphs)")
        XCTAssertEqual(paragraphs.firstIndex { $0.contains("<w:drawing") }, 2,
                       "the image must come right after the paragraph with H0: \(paragraphs)")
    }

    // MARK: - #154: explicit false === omitted default

    func testExplicitFalseSameAsOmittedDefault() async throws {
        let fixture = try makeH0Fixture()
        defer { try? FileManager.default.removeItem(at: fixture) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("false-1")]
        )
        let omitted = await server.invokeToolForTesting(
            name: "insert_paragraph",
            arguments: ["doc_id": .string("false-1"), "text": .string("new"), "after_text": .string("H₀")]
        )
        let explicitFalse = await server.invokeToolForTesting(
            name: "insert_paragraph",
            arguments: [
                "doc_id": .string("false-1"), "text": .string("new"), "after_text": .string("H₀"),
                "match_options": .object(["math_script_insensitive": .bool(false)]),
            ]
        )
        XCTAssertEqual(omitted.isError, true, textOf(omitted))
        XCTAssertEqual(explicitFalse.isError, true, textOf(explicitFalse))
        XCTAssertEqual(textOf(omitted).contains("not found"), textOf(explicitFalse).contains("not found"))
    }

    // MARK: - #154: empty match_options: {} behaves as .exact

    func testEmptyMatchOptionsIsExactDefault() async throws {
        let fixture = try makeH0Fixture()
        defer { try? FileManager.default.removeItem(at: fixture) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("empty-1")]
        )
        let r = await server.invokeToolForTesting(
            name: "insert_paragraph",
            arguments: [
                "doc_id": .string("empty-1"), "text": .string("new"), "after_text": .string("H₀"),
                "match_options": .object([:]),
            ]
        )
        XCTAssertEqual(r.isError, true, textOf(r))
    }

    // MARK: - #152: reject typo'd / unknown match_options keys

    func testRejectsTypoedMatchOptionsKey() async throws {
        let fixture = try makeH0Fixture()
        defer { try? FileManager.default.removeItem(at: fixture) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("typo-1")]
        )
        let r = await server.invokeToolForTesting(
            name: "insert_paragraph",
            arguments: [
                "doc_id": .string("typo-1"), "text": .string("new"), "after_text": .string("H₀"),
                "match_options": .object(["math_script_insensitve": .bool(true)]),  // missing 'i'
            ]
        )
        XCTAssertEqual(r.isError, true, textOf(r))
        XCTAssertTrue(textOf(r).contains("match_options"), textOf(r))
        XCTAssertTrue(textOf(r).contains("math_script_insensitve"), "must name the unknown key: \(textOf(r))")
    }

    func testRejectsUnknownMatchOptionsKey() async throws {
        let fixture = try makeH0Fixture()
        defer { try? FileManager.default.removeItem(at: fixture) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("unknown-1")]
        )
        let r = await server.invokeToolForTesting(
            name: "insert_paragraph",
            arguments: [
                "doc_id": .string("unknown-1"), "text": .string("new"), "after_text": .string("H0"),
                "match_options": .object(["case_insensitive": .bool(true)]),
            ]
        )
        XCTAssertEqual(r.isError, true, textOf(r))
    }

    func testRejectsMatchOptionsWrongType() async throws {
        let fixture = try makeH0Fixture()
        defer { try? FileManager.default.removeItem(at: fixture) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("wrongtype-1")]
        )
        let r = await server.invokeToolForTesting(
            name: "insert_paragraph",
            arguments: [
                "doc_id": .string("wrongtype-1"), "text": .string("new"), "after_text": .string("H0"),
                "match_options": .string("true"),
            ]
        )
        XCTAssertEqual(r.isError, true, textOf(r))
    }

    func testRejectsMathScriptInsensitiveWrongType() async throws {
        let fixture = try makeH0Fixture()
        defer { try? FileManager.default.removeItem(at: fixture) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("wrongtype-2")]
        )
        let r = await server.invokeToolForTesting(
            name: "insert_paragraph",
            arguments: [
                "doc_id": .string("wrongtype-2"), "text": .string("new"), "after_text": .string("H0"),
                "match_options": .object(["math_script_insensitive": .string("yes")]),
            ]
        )
        XCTAssertEqual(r.isError, true, textOf(r))
    }

    // MARK: - #150: anchor-not-found hint

    func testAnchorNotFoundHintWhenNeedleHasMathScriptCharsAndFlagOff() async throws {
        let fixture = try makeH0Fixture()
        defer { try? FileManager.default.removeItem(at: fixture) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("hint-1")]
        )
        let r = await server.invokeToolForTesting(
            name: "insert_paragraph",
            arguments: ["doc_id": .string("hint-1"), "text": .string("new"), "after_text": .string("H₀")]
        )
        XCTAssertEqual(r.isError, true, textOf(r))
        XCTAssertTrue(textOf(r).contains("math_script_insensitive"), textOf(r))
    }

    func testAnchorNotFoundNoHintWhenNeedleIsPureASCII() async throws {
        let fixture = try makeH0Fixture()
        defer { try? FileManager.default.removeItem(at: fixture) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("hint-2")]
        )
        let r = await server.invokeToolForTesting(
            name: "insert_paragraph",
            arguments: ["doc_id": .string("hint-2"), "text": .string("new"), "after_text": .string("this text does not exist anywhere")]
        )
        XCTAssertEqual(r.isError, true, textOf(r))
        XCTAssertFalse(textOf(r).contains("math_script_insensitive"), "pure-ASCII not-found should not get the hint (avoid false hint spam): " + textOf(r))
    }

    /// R2 fix (independent review MEDIUM-2, exact reproduction case): the
    /// review's end-to-end repro was a document containing "xi", searching
    /// `after_text: "xᵢ"` (U+1D62, subscript i — outside the old hand-
    /// maintained `U+2070...U+209C` range) with the flag OFF. Before the
    /// fix this got isError with NO hint, identical to a genuinely-absent
    /// ASCII needle — indistinguishable to the caller from "this just isn't
    /// in the document at all". `containsMathScriptChars` now derives from
    /// `canonicalizeMathScriptVariants` itself (single source of truth), so
    /// this must now get the hint.
    func testAnchorNotFoundHintForSubscriptLetterOutsideOldHandMaintainedRange() async throws {
        var doc = WordDocument()
        doc.body.children.append(.paragraph(Paragraph(runs: [Run(text: "the term xi is defined as index i.")])))
        let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("issue150_xi_\(UUID().uuidString).docx")
        try DocxWriter.write(doc, to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(url.path), "doc_id": .string("hint-xi")]
        )
        let withoutFlag = await server.invokeToolForTesting(
            name: "insert_paragraph",
            arguments: ["doc_id": .string("hint-xi"), "text": .string("new"), "after_text": .string("xᵢ")]  // ᵢ = U+1D62
        )
        XCTAssertEqual(withoutFlag.isError, true, textOf(withoutFlag))
        XCTAssertTrue(textOf(withoutFlag).contains("math_script_insensitive"), "U+1D62 subscript i must trigger the hint: " + textOf(withoutFlag))

        let withFlag = await server.invokeToolForTesting(
            name: "insert_paragraph",
            arguments: [
                "doc_id": .string("hint-xi"), "text": .string("new"), "after_text": .string("xᵢ"),
                "match_options": .object(["math_script_insensitive": .bool(true)]),
            ]
        )
        XCTAssertNotEqual(withFlag.isError, true, textOf(withFlag))
    }

    /// Same class of gap, but for a SUPERSCRIPT letter — the old range also
    /// missed all 44 of these (they span 5+ disjoint Unicode blocks, see
    /// `MatchOptionsTools.swift`'s schema description). `ʸ` (U+02B8,
    /// Spacing Modifier Letters) stands in for the whole class.
    func testAnchorNotFoundHintForSuperscriptLetterOutsideOldHandMaintainedRange() async throws {
        var doc = WordDocument()
        doc.body.children.append(.paragraph(Paragraph(runs: [Run(text: "let xy denote the product.")])))
        let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("issue150_xy_\(UUID().uuidString).docx")
        try DocxWriter.write(doc, to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(url.path), "doc_id": .string("hint-xy")]
        )
        let r = await server.invokeToolForTesting(
            name: "insert_paragraph",
            arguments: ["doc_id": .string("hint-xy"), "text": .string("new"), "after_text": .string("xʸ")]  // ʸ = U+02B8
        )
        XCTAssertEqual(r.isError, true, textOf(r))
        XCTAssertTrue(textOf(r).contains("math_script_insensitive"), "U+02B8 superscript y must trigger the hint: " + textOf(r))
    }

    func testAnchorNotFoundNoHintWhenFlagAlreadyOn() async throws {
        let fixture = try makeH0Fixture()
        defer { try? FileManager.default.removeItem(at: fixture) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("hint-3")]
        )
        let r = await server.invokeToolForTesting(
            name: "insert_paragraph",
            arguments: [
                "doc_id": .string("hint-3"), "text": .string("new"), "after_text": .string("H₁"),  // genuinely absent even with flag on
                "match_options": .object(["math_script_insensitive": .bool(true)]),
            ]
        )
        XCTAssertEqual(r.isError, true, textOf(r))
        XCTAssertFalse(textOf(r).contains("try match_options.math_script_insensitive"), "flag already on — hint would be pointless: " + textOf(r))
    }

    // MARK: - #150: schema description honesty

    private func matchOptionsDescription() throws -> String {
        let schema = WordMCPServer.matchOptionsSchema
        guard case .object(let obj) = schema,
              case .object(let props)? = obj["properties"],
              case .string(let desc)? = props["math_script_insensitive"]?.objectValue?["description"] else {
            XCTFail("could not read match_options schema")
            return ""
        }
        return desc
    }

    func testMatchOptionsSchemaDescriptionEnumeratesSupportedRange() throws {
        let desc = try matchOptionsDescription()
        XCTAssertTrue(desc.contains("支援範圍"), desc)
        XCTAssertTrue(desc.contains("完整逐字元 mapping 見"), desc)
    }

    /// R2 fix (independent review MEDIUM-1, exact reproduction): the first
    /// version's description named `ᵢ ⱼ` as examples of "U+2090–U+209C" —
    /// neither is actually in that range (`ᵢ` = U+1D62, `ⱼ` = U+2C7C). This
    /// test closes the gap the review found: EVERY example glyph quoted in
    /// the description text must (a) actually be present as a literal
    /// character in that text (proves the test's list matches what's
    /// printed, not a list drifted from it) and (b) actually canonicalize
    /// to something different under `AnchorLookupOptions
    /// .canonicalizeMathScriptVariants` (proves it is genuinely supported,
    /// not just asserted to be). Covers one representative glyph from every
    /// bullet in the description, including the two glyphs the review
    /// caught (`ᵢ`, `ⱼ`) and the outlier superscript-letter blocks.
    func testEveryExampleGlyphInSchemaDescriptionActuallyCanonicalizes() throws {
        let desc = try matchOptionsDescription()
        let exampleGlyphs: [Character] = [
            // subscript / superscript digits
            "₀", "₉", "⁰", "⁴", "¹", "²", "³",
            // subscript / superscript operators
            "₊", "⁺", "₋", "⁻", "₌", "⁼", "₍", "⁽", "₎", "⁾",
            // subscript letters inside the contiguous U+2090–U+209C block
            "ₐ", "ₑ", "ₕ", "ₖ", "ₗ", "ₘ", "ₙ", "ₒ", "ₚ", "ₛ", "ₜ", "ₓ", "ₔ",
            // subscript letters OUTSIDE that block — the review's exact finding
            "ᵢ", "ᵣ", "ᵤ", "ᵥ", "ⱼ",
            // Greek subscripts
            "ᵦ", "ᵧ", "ᵨ", "ᵩ", "ᵪ",
            // superscript letters — one from each disjoint block the description names
            "ʰ", "ʷ",       // Spacing Modifier Letters
            "ᵃ", "ᴬ",       // Phonetic Extensions
            "ᶜ", "ᶠ",       // Phonetic Extensions Supplement
            "ⁱ", "ⁿ",       // Superscripts and Subscripts
            "ⱽ",            // Latin Extended-C
        ]
        for glyph in exampleGlyphs {
            XCTAssertTrue(desc.contains(glyph), "example glyph '\(glyph)' is claimed to be quoted in the description but is not actually present in it")
            let s = String(glyph)
            let canonicalized = AnchorLookupOptions.canonicalizeMathScriptVariants(s)
            XCTAssertNotEqual(canonicalized, s, "example glyph '\(glyph)' (U+\(String(glyph.unicodeScalars.first!.value, radix: 16))) is quoted as supported but does not actually canonicalize to anything different")
        }
    }

    /// The two glyphs the independent review specifically caught as
    /// mis-cited (claimed inside U+2090–U+209C, actually outside it) must
    /// no longer be described that way. Pinned so a future edit cannot
    /// silently reintroduce the same false claim.
    func testSchemaDescriptionDoesNotMisplaceSubscriptIAndJInCoreBlock() throws {
        let desc = try matchOptionsDescription()
        XCTAssertFalse(
            desc.contains("U+2090–U+209C（如 ᵢ"),
            "ᵢ (U+1D62) must not be cited as an example of the U+2090–U+209C range — it is outside that range: " + desc
        )
        // The corrected description explicitly calls out ᵢ/ⱼ as OUTSIDE the
        // core block, in the same breath as their real codepoints.
        XCTAssertTrue(desc.contains("U+1D62"), desc)
        XCTAssertTrue(desc.contains("U+2C7C"), desc)
    }

    // MARK: - #151: search_text / replace_text / search_text_batch

    func testSearchTextFindsUnicodeSubscriptWithFlagOn() async throws {
        let fixture = try makeH0Fixture()
        defer { try? FileManager.default.removeItem(at: fixture) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("search-1")]
        )
        let withoutFlag = await server.invokeToolForTesting(
            name: "search_text", arguments: ["doc_id": .string("search-1"), "query": .string("H₀")]
        )
        XCTAssertTrue(textOf(withoutFlag).contains("No matches"), textOf(withoutFlag))

        let withFlag = await server.invokeToolForTesting(
            name: "search_text",
            arguments: [
                "doc_id": .string("search-1"), "query": .string("H₀"),
                "match_options": .object(["math_script_insensitive": .bool(true)]),
            ]
        )
        XCTAssertTrue(textOf(withFlag).contains("Found 1 match"), textOf(withFlag))
        XCTAssertTrue(textOf(withFlag).contains("matched_form: math_script_normalized"), textOf(withFlag))
    }

    func testSearchTextBatchInheritsTopLevelMatchOptions() async throws {
        let fixture = try makeH0Fixture()
        defer { try? FileManager.default.removeItem(at: fixture) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("batch-1")]
        )
        let r = await server.invokeToolForTesting(
            name: "search_text_batch",
            arguments: [
                "doc_id": .string("batch-1"),
                "queries": .array([.string("H₀")]),
                "match_options": .object(["math_script_insensitive": .bool(true)]),
            ]
        )
        XCTAssertTrue(textOf(r).contains("Found 1 match"), textOf(r))
    }

    func testReplaceTextReplacesUnicodeSubscriptNeedleAgainstASCIIHaystackWithFlagOn() async throws {
        let fixture = try makeH0Fixture()
        defer { try? FileManager.default.removeItem(at: fixture) }
        let savePath = fixture.path + ".out.docx"
        defer { try? FileManager.default.removeItem(atPath: savePath) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("replace-1")]
        )

        let withoutFlag = await server.invokeToolForTesting(
            name: "replace_text",
            arguments: ["doc_id": .string("replace-1"), "find": .string("H₀"), "replace": .string("X")]
        )
        XCTAssertTrue(textOf(withoutFlag).contains("Replaced 0"), textOf(withoutFlag))

        let withFlag = await server.invokeToolForTesting(
            name: "replace_text",
            arguments: [
                "doc_id": .string("replace-1"), "find": .string("H₀"), "replace": .string("X"),
                "match_options": .object(["math_script_insensitive": .bool(true)]),
            ]
        )
        XCTAssertNotEqual(withFlag.isError, true, textOf(withFlag))
        XCTAssertTrue(textOf(withFlag).contains("Replaced 1"), textOf(withFlag))
        XCTAssertTrue(textOf(withFlag).contains("math_script_insensitive normalization"), textOf(withFlag))

        _ = await server.invokeToolForTesting(
            name: "save_document", arguments: ["doc_id": .string("replace-1"), "path": .string(savePath)]
        )
        var saved = try DocxReader.read(from: URL(fileURLWithPath: savePath))
        defer { saved.close() }
        XCTAssertTrue(saved.getText().contains("Under X the test statistic"), saved.getText())
    }

    func testReplaceTextBatchPerItemMatchOptionsOverride() async throws {
        let fixture = try makeH0Fixture()
        defer { try? FileManager.default.removeItem(at: fixture) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("batchreplace-1")]
        )
        let r = await server.invokeToolForTesting(
            name: "replace_text_batch",
            arguments: [
                "doc_id": .string("batchreplace-1"),
                "replacements": .array([
                    .object([
                        "find": .string("H₀"), "replace": .string("X"),
                        "match_options": .object(["math_script_insensitive": .bool(true)]),
                    ])
                ]),
            ]
        )
        XCTAssertTrue(textOf(r).contains("1 applied"), textOf(r))
    }

    /// #151 as asked: with the flag on, both spellings are found and replaced,
    /// whichever one the caller typed (ooxml-swift#208), and a search reports
    /// positions in the document's own text.
    func testBothSpellingsAreFoundAndReplacedWhicheverIsTyped() async throws {
        let flag = Value.object(["math_script_insensitive": .bool(true)])
        for typed in ["H₀", "H0"] {
            var doc = WordDocument()
            doc.body.children.append(.paragraph(Paragraph(runs: [Run(text: "X̄ and H₀, then H0.")])))
            let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("issue151_\(UUID().uuidString).docx")
            try DocxWriter.write(doc, to: url)
            defer { try? FileManager.default.removeItem(at: url) }
            let server = await WordMCPServer()
            _ = await server.invokeToolForTesting(
                name: "open_document", arguments: ["path": .string(url.path), "doc_id": .string("both")])

            let found = textOf(await server.invokeToolForTesting(name: "search_text", arguments: [
                "doc_id": .string("both"), "query": .string(typed), "match_options": flag]))
            XCTAssertTrue(found.contains("Found 2 match"), found)
            XCTAssertTrue(found.contains("position 6: \"H₀\""), found)
            XCTAssertTrue(found.contains("position 15: \"H0\""), found)
            XCTAssertEqual(found.components(separatedBy: "math_script_normalized").count - 1, 1,
                           "only the spelling the caller did not type is marked: \(found)")

            let formatted = textOf(await server.invokeToolForTesting(name: "search_text_with_formatting", arguments: [
                "doc_id": .string("both"), "query": .string(typed), "match_options": flag]))
            XCTAssertTrue(formatted.contains("Found 2 match"), formatted)
            XCTAssertTrue(formatted.contains("X̄ and H₀"), "the context is the document's own text: \(formatted)")

            let replaced = textOf(await server.invokeToolForTesting(name: "replace_text", arguments: [
                "doc_id": .string("both"), "find": .string(typed), "replace": .string("Z"), "match_options": flag]))
            XCTAssertTrue(replaced.contains("Replaced 2"), replaced)
            let after = textOf(await server.invokeToolForTesting(name: "search_text", arguments: [
                "doc_id": .string("both"), "query": .string("X̄ and Z, then Z.")]))
            XCTAssertTrue(after.contains("Found 1 match"), after)
        }
    }

    // MARK: - #355: the gaps left in the tests and the documents

    private static let flagOn: Value = .object(["math_script_insensitive": .bool(true)])

    /// A document of three paragraphs, the second of which holds `anchor`.
    private func makeThreeParagraphFixture(anchor: String) throws -> URL {
        var doc = WordDocument()
        for text in ["First paragraph.", "Under \(anchor) the statistic is centred.", "Last paragraph."] {
            doc.body.children.append(.paragraph(Paragraph(runs: [Run(text: text)])))
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("issue355_\(UUID().uuidString).docx")
        try DocxWriter.write(doc, to: url)
        return url
    }

    /// The body paragraphs of the open document `docId`, saved and read back.
    private func savedParagraphs(_ server: WordMCPServer, _ docId: String) async throws -> [String] {
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("issue355_out_\(UUID().uuidString).docx")
        defer { try? FileManager.default.removeItem(at: out) }
        let save = await server.invokeToolForTesting(
            name: "save_document", arguments: ["doc_id": .string(docId), "path": .string(out.path)])
        XCTAssertNotEqual(save.isError, true, textOf(save))
        var saved = try DocxReader.read(from: out)
        defer { saved.close() }
        return saved.getParagraphs().map { $0.getText() }
    }

    func testInsertCaptionAfterUnicodeSubscriptNeedleWithFlagOn() async throws {
        let fixture = try makeThreeParagraphFixture(anchor: "H0")
        defer { try? FileManager.default.removeItem(at: fixture) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("caption-1")])
        var arguments: [String: Value] = [
            "doc_id": .string("caption-1"), "label": .string("Figure"), "caption_text": .string("Sample"),
            "after_text": .string("H₀"),
        ]
        let withoutFlag = await server.invokeToolForTesting(name: "insert_caption", arguments: arguments)
        XCTAssertEqual(withoutFlag.isError, true, textOf(withoutFlag))

        arguments["match_options"] = Self.flagOn
        let withFlag = await server.invokeToolForTesting(name: "insert_caption", arguments: arguments)
        XCTAssertNotEqual(withFlag.isError, true, textOf(withFlag))
        let texts = try await savedParagraphs(server, "caption-1")
        XCTAssertEqual(texts.count, 4, "\(texts)")
        XCTAssertTrue(texts[2].hasPrefix("Figure") && texts[2].contains("Sample"), "the caption stands below its anchor: \(texts)")
    }

    func testInsertParagraphWithFlagOnLandsDirectlyAfterItsAnchor() async throws {
        // The document form and the anchor form, in both directions.
        for (document, needle) in [("H0", "H₀"), ("H₀", "H0")] {
            let fixture = try makeThreeParagraphFixture(anchor: document)
            defer { try? FileManager.default.removeItem(at: fixture) }
            let server = await WordMCPServer()
            _ = await server.invokeToolForTesting(
                name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("place-1")])
            var arguments: [String: Value] = [
                "doc_id": .string("place-1"), "text": .string("New paragraph."), "after_text": .string(needle),
            ]
            let withoutFlag = await server.invokeToolForTesting(name: "insert_paragraph", arguments: arguments)
            XCTAssertEqual(withoutFlag.isError, true, textOf(withoutFlag))

            arguments["match_options"] = Self.flagOn
            let withFlag = await server.invokeToolForTesting(name: "insert_paragraph", arguments: arguments)
            XCTAssertNotEqual(withFlag.isError, true, textOf(withFlag))
            let texts = try await savedParagraphs(server, "place-1")
            XCTAssertEqual(
                texts,
                ["First paragraph.", "Under \(document) the statistic is centred.", "New paragraph.", "Last paragraph."])
        }
    }

    /// The READMEs say that every tool matches in both directions (replacing too, since ooxml-swift#208).
    func testASCIINeedleAgainstUnicodeSubscriptInTheDocument() async throws {
        let fixture = try makeThreeParagraphFixture(anchor: "H₀")
        defer { try? FileManager.default.removeItem(at: fixture) }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(fixture.path), "doc_id": .string("reverse-1")])
        for name in ["search_text", "search_text_with_formatting"] {
            let found = await server.invokeToolForTesting(
                name: name,
                arguments: ["doc_id": .string("reverse-1"), "query": .string("H0"), "match_options": Self.flagOn])
            XCTAssertTrue(textOf(found).contains("math_script_normalized"), "\(name): \(textOf(found))")
        }
        let batch = await server.invokeToolForTesting(
            name: "search_text_batch",
            arguments: ["doc_id": .string("reverse-1"), "queries": .array([.string("H0")]), "match_options": Self.flagOn])
        XCTAssertTrue(textOf(batch).contains("math_script_normalized"), textOf(batch))
        let replaced = await server.invokeToolForTesting(
            name: "replace_text",
            arguments: ["doc_id": .string("reverse-1"), "find": .string("H0"), "replace": .string("X"),
                        "match_options": Self.flagOn])
        XCTAssertTrue(textOf(replaced).contains("Replaced 1"), textOf(replaced))
    }

    /// The tools whose schema takes `match_options`, and the line of each README that names them.
    func testSchemasAndREADMEsNameTheSameToolsForMatchOptions() async throws {
        let tools = await WordMCPServer().toolsForTesting()
        let withOption = Set(tools.filter {
            $0.inputSchema.objectValue?["properties"]?.objectValue?["match_options"] != nil
        }.map(\.name))
        for name in ["insert_paragraph", "insert_equation", "insert_image_from_path", "insert_caption"] {
            XCTAssertTrue(withOption.contains(name), "the schema of \(name) does not take match_options")
        }
        let registered = Set(tools.map(\.name))
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        for file in ["README.md", "README_zh-TW.md"] {
            let readme = try String(contentsOf: root.appendingPathComponent(file), encoding: .utf8)
            let lines = readme.components(separatedBy: "\n").filter { $0.contains("math_script_insensitive") }
            XCTAssertEqual(lines.count, 1, "\(file) explains the option in one line")
            let named = Set((lines.first ?? "").components(separatedBy: "`")).intersection(registered)
            XCTAssertEqual(named, withOption, file)
        }
    }
}
