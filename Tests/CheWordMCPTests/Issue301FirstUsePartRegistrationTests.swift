// Issue301FirstUsePartRegistrationTests.swift
// #301 — the first comment added to a document with no comments part wrote
// `word/comments.xml` into the package without a `[Content_Types].xml`
// Override or a `word/_rels/document.xml.rels` relationship. Word showed blank
// comment cards; `list_comments` reads the part directly and reported nothing
// wrong. Footnotes, endnotes and numbering share the root cause (ooxml-swift's
// overlay writer does not notice those new parts), so they share the fix.

import XCTest
import MCP
import OOXMLSwift
import ZIPFoundation
@testable import CheWordMCP

final class Issue301FirstUsePartRegistrationTests: XCTestCase {

    private func text(_ result: CallTool.Result) -> String {
        result.content.compactMap { item -> String? in
            if case .text(let text, _, _) = item { return text }
            return nil
        }.joined(separator: "\n")
    }

    private func makeScratch() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("issue301-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return dir
    }

    /// Two paragraphs; no comments, footnotes, endnotes or numbering parts.
    private func writePlainDocx(in dir: URL, name: String = "plain.docx") throws -> URL {
        var doc = WordDocument()
        doc.body.children.append(.paragraph(Paragraph(text: "First paragraph")))
        doc.body.children.append(.paragraph(Paragraph(text: "Second paragraph")))
        let url = dir.appendingPathComponent(name)
        try DocxWriter.write(doc, to: url)
        return url
    }

    private func packageEntry(_ name: String, of url: URL) throws -> String? {
        let archive = try Archive(url: url, accessMode: .read)
        guard let entry = archive[name] else { return nil }
        var data = Data()
        _ = try archive.extract(entry) { data.append($0) }
        return String(decoding: data, as: UTF8.self)
    }

    // MARK: - The marking rule (runs anywhere)

    func testFixtureDeclaresNoneOfTheFirstUseParts() throws {
        let url = try writePlainDocx(in: makeScratch())
        let contentTypes = try XCTUnwrap(packageEntry("[Content_Types].xml", of: url))
        for part in ["comments.xml", "footnotes.xml", "endnotes.xml"] {
            XCTAssertFalse(contentTypes.contains("/word/\(part)"), "fixture must start without \(part)")
        }
    }

    func testFirstCommentMarksContentTypesAndRelationshipsDirty() throws {
        let url = try writePlainDocx(in: makeScratch())
        var doc = try DocxReader.read(from: url)
        XCTAssertEqual(WordMCPServer.markFirstUseTypedPartsDirtyIfNeeded(&doc), [],
                       "nothing to register before the first comment")
        XCTAssertFalse(doc.modifiedPartsView.contains("[Content_Types].xml"))

        _ = try doc.insertComment(text: "Please check", author: "Reviewer", paragraphIndex: 0)
        XCTAssertFalse(doc.modifiedPartsView.contains("[Content_Types].xml"),
                       "precondition: ooxml-swift's insertComment does not mark the package files itself")

        XCTAssertEqual(WordMCPServer.markFirstUseTypedPartsDirtyIfNeeded(&doc), ["comments.xml"])
        XCTAssertTrue(doc.modifiedPartsView.contains("[Content_Types].xml"))
        XCTAssertTrue(doc.modifiedPartsView.contains("word/_rels/document.xml.rels"))

        XCTAssertEqual(WordMCPServer.markFirstUseTypedPartsDirtyIfNeeded(&doc), [],
                       "once both package files are marked there is nothing left to do")
    }

    func testFirstFootnoteAndEndnoteAreCoveredToo() throws {
        let dir = try makeScratch()

        var withFootnote = try DocxReader.read(from: writePlainDocx(in: dir, name: "footnote.docx"))
        _ = try withFootnote.insertFootnote(text: "A note", paragraphIndex: 0)
        XCTAssertEqual(WordMCPServer.markFirstUseTypedPartsDirtyIfNeeded(&withFootnote), ["footnotes.xml"])
        XCTAssertTrue(withFootnote.modifiedPartsView.contains("[Content_Types].xml"))
        XCTAssertTrue(withFootnote.modifiedPartsView.contains("word/_rels/document.xml.rels"))

        var withEndnote = try DocxReader.read(from: writePlainDocx(in: dir, name: "endnote.docx"))
        _ = try withEndnote.insertEndnote(text: "An end note", paragraphIndex: 1)
        XCTAssertEqual(WordMCPServer.markFirstUseTypedPartsDirtyIfNeeded(&withEndnote), ["endnotes.xml"])
        XCTAssertTrue(withEndnote.modifiedPartsView.contains("[Content_Types].xml"))
        XCTAssertTrue(withEndnote.modifiedPartsView.contains("word/_rels/document.xml.rels"))
    }

    /// A part the source already declares needs nothing: the package files
    /// are left alone, so an ordinary edit does not start rewriting them.
    func testAlreadyRegisteredPartIsLeftAlone() throws {
        let dir = try makeScratch()
        var seeded = WordDocument()
        seeded.body.children.append(.paragraph(Paragraph(text: "First paragraph")))
        seeded.comments.addComment(Comment(id: 1, author: "Reviewer", text: "Existing", paragraphIndex: 0))
        let url = dir.appendingPathComponent("with-comment.docx")
        try DocxWriter.write(seeded, to: url)
        let contentTypes = try XCTUnwrap(packageEntry("[Content_Types].xml", of: url))
        XCTAssertTrue(contentTypes.contains("/word/comments.xml"), "fixture must declare comments.xml")

        var doc = try DocxReader.read(from: url)
        _ = try doc.insertComment(text: "Second", author: "Reviewer", paragraphIndex: 0)
        XCTAssertEqual(WordMCPServer.markFirstUseTypedPartsDirtyIfNeeded(&doc), [])
        XCTAssertFalse(doc.modifiedPartsView.contains("[Content_Types].xml"))
        XCTAssertFalse(doc.modifiedPartsView.contains("word/_rels/document.xml.rels"))
    }

    func testDocumentWithoutASourceArchiveNeedsNothing() throws {
        var doc = WordDocument()
        doc.body.children.append(.paragraph(Paragraph(text: "Only paragraph")))
        _ = try doc.insertComment(text: "Note", author: "Reviewer", paragraphIndex: 0)
        XCTAssertEqual(WordMCPServer.markFirstUseTypedPartsDirtyIfNeeded(&doc), [])
    }

    // MARK: - End to end: the saved package registers the part

    func testFirstInsertCommentRegistersCommentsPartInTheSavedPackage() async throws {
        let dir = try makeScratch()
        let source = try writePlainDocx(in: dir)
        let server = await WordMCPServer()

        let opened = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(source.path), "doc_id": .string("i301")])
        XCTAssertNotEqual(opened.isError, true, text(opened))
        let inserted = await server.invokeToolForTesting(name: "insert_comment", arguments: [
            "doc_id": .string("i301"), "text": .string("Please check"),
            "author": .string("Reviewer"), "paragraph_index": .int(0),
        ])
        XCTAssertNotEqual(inserted.isError, true, text(inserted))

        let output = dir.appendingPathComponent("commented.docx")
        let saved = await server.invokeToolForTesting(
            name: "save_document", arguments: ["doc_id": .string("i301"), "path": .string(output.path)])
        XCTAssertNotEqual(saved.isError, true, text(saved))

        XCTAssertNotNil(try packageEntry("word/comments.xml", of: output), "the part itself is written")
        let contentTypes = try XCTUnwrap(packageEntry("[Content_Types].xml", of: output))
        XCTAssertTrue(
            contentTypes.contains(#"PartName="/word/comments.xml""#),
            "[Content_Types].xml must declare an Override for comments.xml, got: \(contentTypes)")
        let rels = try XCTUnwrap(packageEntry("word/_rels/document.xml.rels", of: output))
        XCTAssertTrue(
            rels.contains("relationships/comments\"") && rels.contains("comments.xml"),
            "document.xml.rels must declare the comments relationship, got: \(rels)")
    }
}
