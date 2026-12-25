// Issue320OpenDocumentTrackChangesReplyTests.swift
// #320 — `open_document` without `track_changes` always replied "Track
// changes disabled", also for a document whose settings.xml already had
// tracking on (it stays on: `open_document` only ever turns tracking on).
// `get_session_state` repeated the argument instead of the document's state,
// so it disagreed with `get_document_session_state` for the same document.

import XCTest
import MCP
import OOXMLSwift
@testable import CheWordMCP

final class Issue320OpenDocumentTrackChangesReplyTests: XCTestCase {

    private func text(_ result: CallTool.Result) -> String {
        result.content.compactMap { item -> String? in
            if case .text(let text, _, _) = item { return text }
            return nil
        }.joined(separator: "\n")
    }

    private func makeScratch() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("issue320-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return dir
    }

    /// A document saved with tracking on. `flagElement` picks the spelling of
    /// the settings.xml flag: ooxml-swift 3.22.0 writes `w:trackChanges`; Word
    /// itself writes `w:trackRevisions`, and so does ooxml-swift once
    /// PsychQuant/ooxml-swift#227 is pinned. Whichever spelling the writer
    /// used is replaced, so both fixtures keep testing the spelling they name.
    private func makeTrackedDocx(in dir: URL, flagElement: String) throws -> URL {
        var doc = WordDocument()
        doc.appendParagraph(Paragraph(text: "Body text"))
        doc.enableTrackChanges(author: "Fixture Author")
        let base = dir.appendingPathComponent("base-\(flagElement).docx")
        try DocxWriter.write(doc, to: base)

        let staging = try ZipHelper.unzip(base)
        defer { ZipHelper.cleanup(staging) }
        let settingsURL = staging.appendingPathComponent("word/settings.xml")
        var settings = try String(contentsOf: settingsURL, encoding: .utf8)
        let writtenFlag = try XCTUnwrap(
            ["<w:trackChanges/>", "<w:trackRevisions/>"].first { settings.contains($0) },
            "fixture precondition: the writer emits the tracking flag: \(settings)")
        settings = settings.replacingOccurrences(of: writtenFlag, with: "<w:\(flagElement)/>")
        try settings.write(to: settingsURL, atomically: true, encoding: .utf8)

        let fixture = dir.appendingPathComponent("tracked-\(flagElement).docx")
        try ZipHelper.zip(staging, to: fixture)
        return fixture
    }

    private func settingsXML(of docx: URL) throws -> String {
        let parts = try RawPartChannel.readAllParts(from: docx)
        return String(decoding: parts["word/settings.xml"] ?? Data(), as: UTF8.self)
    }

    private func assertOpenReportsTrackingOn(fixture: URL, flagElement: String) async throws {
        let server = await WordMCPServer()
        let open = await server.invokeToolForTesting(name: "open_document", arguments: [
            "path": .string(fixture.path),
            "doc_id": .string("d320"),
        ])
        let reply = text(open)
        XCTAssertNotEqual(open.isError, true, reply)
        XCTAssertFalse(reply.contains("Track changes disabled"),
                       "tracking is on in the document, the reply must not say disabled: \(reply)")
        XCTAssertTrue(reply.contains("Track changes enabled"), reply)

        let sessionState = text(await server.invokeToolForTesting(
            name: "get_session_state", arguments: ["doc_id": .string("d320")]))
        XCTAssertTrue(sessionState.contains("track_changes_enabled: true"), sessionState)
        let documentState = text(await server.invokeToolForTesting(
            name: "get_document_session_state", arguments: ["doc_id": .string("d320")]))
        XCTAssertTrue(documentState.contains("Track changes enabled: true"), documentState)

        let saved = fixture.deletingLastPathComponent()
            .appendingPathComponent("saved-\(flagElement).docx")
        let save = await server.invokeToolForTesting(name: "save_document", arguments: [
            "doc_id": .string("d320"),
            "path": .string(saved.path),
        ])
        XCTAssertNotEqual(save.isError, true, text(save))
        let savedSettings = try settingsXML(of: saved)
        XCTAssertTrue(
            savedSettings.contains("<w:trackChanges") || savedSettings.contains("<w:trackRevisions"),
            "the tracking flag must survive the save: \(savedSettings)")
    }

    func testAlreadyTrackedDocumentIsReportedAsEnabled() async throws {
        let dir = try makeScratch()
        let fixture = try makeTrackedDocx(in: dir, flagElement: "trackChanges")
        try await assertOpenReportsTrackingOn(fixture: fixture, flagElement: "trackChanges")
    }

    /// Word's own spelling. Reading it as "tracking on" is ooxml-swift's job
    /// (PsychQuant/ooxml-swift#227); until the pinned ooxml-swift does, this
    /// skips by name instead of failing for a reason outside this repo.
    func testWordSpelledTrackRevisionsIsReportedAsEnabled() async throws {
        let dir = try makeScratch()
        let fixture = try makeTrackedDocx(in: dir, flagElement: "trackRevisions")
        var probe = try DocxReader.read(from: fixture)
        let readerSeesTracking = probe.isTrackChangesEnabled()
        probe.close()
        guard readerSeesTracking else {
            throw XCTSkip("the pinned ooxml-swift does not read <w:trackRevisions/> as tracking on "
                + "(PsychQuant/ooxml-swift#227); this half of #320 can only pass once that fix is pinned")
        }
        try await assertOpenReportsTrackingOn(fixture: fixture, flagElement: "trackRevisions")
    }

    func testUntrackedDocumentStillReportsDisabled() async throws {
        let dir = try makeScratch()
        var doc = WordDocument()
        doc.appendParagraph(Paragraph(text: "Body text"))
        let fixture = dir.appendingPathComponent("plain.docx")
        try DocxWriter.write(doc, to: fixture)

        let server = await WordMCPServer()
        let open = await server.invokeToolForTesting(name: "open_document", arguments: [
            "path": .string(fixture.path),
            "doc_id": .string("plain"),
        ])
        XCTAssertTrue(text(open).contains("Track changes disabled"), text(open))
        let sessionState = text(await server.invokeToolForTesting(
            name: "get_session_state", arguments: ["doc_id": .string("plain")]))
        XCTAssertTrue(sessionState.contains("track_changes_enabled: false"), sessionState)
    }

    func testExplicitTrackChangesTrueStillReportsEnabled() async throws {
        let dir = try makeScratch()
        var doc = WordDocument()
        doc.appendParagraph(Paragraph(text: "Body text"))
        let fixture = dir.appendingPathComponent("plain.docx")
        try DocxWriter.write(doc, to: fixture)

        let server = await WordMCPServer()
        let open = await server.invokeToolForTesting(name: "open_document", arguments: [
            "path": .string(fixture.path),
            "doc_id": .string("opt-in"),
            "track_changes": .bool(true),
        ])
        XCTAssertTrue(text(open).contains("Track changes enabled."), text(open))
        let sessionState = text(await server.invokeToolForTesting(
            name: "get_session_state", arguments: ["doc_id": .string("opt-in")]))
        XCTAssertTrue(sessionState.contains("track_changes_enabled: true"), sessionState)
    }

    /// `get_session_state` follows the document, not the open-time argument:
    /// toggling tracking with the dedicated tools is reflected.
    func testSessionStateFollowsEnableAndDisableTools() async throws {
        let dir = try makeScratch()
        var doc = WordDocument()
        doc.appendParagraph(Paragraph(text: "Body text"))
        let fixture = dir.appendingPathComponent("plain.docx")
        try DocxWriter.write(doc, to: fixture)

        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(name: "open_document", arguments: [
            "path": .string(fixture.path),
            "doc_id": .string("toggle"),
        ])
        _ = await server.invokeToolForTesting(name: "enable_track_changes", arguments: [
            "doc_id": .string("toggle"), "author": .string("A"),
        ])
        var sessionState = text(await server.invokeToolForTesting(
            name: "get_session_state", arguments: ["doc_id": .string("toggle")]))
        XCTAssertTrue(sessionState.contains("track_changes_enabled: true"), sessionState)

        _ = await server.invokeToolForTesting(name: "disable_track_changes", arguments: [
            "doc_id": .string("toggle"),
        ])
        sessionState = text(await server.invokeToolForTesting(
            name: "get_session_state", arguments: ["doc_id": .string("toggle")]))
        XCTAssertTrue(sessionState.contains("track_changes_enabled: false"), sessionState)
    }
}
