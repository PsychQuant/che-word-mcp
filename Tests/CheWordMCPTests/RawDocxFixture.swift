import XCTest
import CheMCPKit
import OOXMLSwift
@testable import CheWordMCP

/// A file with a hand-written body, for tests about XML that the typed model
/// would not write by itself, and a session that runs tools on it.
enum RawDocxFixture {
    /// Writes a package whose `w:body` holds `body`. `parts` are added or
    /// replaced as given (path in the package → content).
    static func write(body: String, parts: [String: String] = [:]) throws -> URL {
        var doc = WordDocument()
        doc.appendParagraph(Paragraph(text: "placeholder"))
        let url = temporaryURL()
        try DocxWriter.write(doc, to: url)
        let dir = try ZipHelper.unzip(url)
        defer { ZipHelper.cleanup(dir) }
        let document = #"<?xml version="1.0" encoding="UTF-8" standalone="yes"?>"#
            + #"<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main""#
            + #" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships""#
            + #" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main""#
            + #" xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing""#
            + #" xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">"#
            + "<w:body>\(body)</w:body></w:document>"
        for (path, content) in parts.merging(["word/document.xml": document], uniquingKeysWith: { a, _ in a }) {
            let target = dir.appendingPathComponent(path)
            try FileManager.default.createDirectory(
                at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(content.utf8).write(to: target)
        }
        try FileManager.default.removeItem(at: url)
        try ZipHelper.zip(dir, to: url)
        return url
    }

    static func temporaryURL() -> URL {
        URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("raw-fixture-\(UUID().uuidString).docx")
    }

    static func text(_ result: CallTool.Result) -> String {
        result.content.compactMap { item -> String? in
            if case let .text(t, _, _) = item { return t } else { return nil }
        }.joined(separator: "\n")
    }

    static func part(_ path: String, of url: URL) throws -> String {
        let dir = try ZipHelper.unzip(url)
        defer { ZipHelper.cleanup(dir) }
        return try String(contentsOf: dir.appendingPathComponent(path), encoding: .utf8)
    }

    /// Opens `source`, runs the calls (each must succeed), saves to a new file.
    /// Returns the saved file and the replies.
    static func run(
        _ calls: [(String, [String: Value])], on source: URL
    ) async throws -> (saved: URL, replies: [String]) {
        let server = await WordMCPServer()
        let saved = temporaryURL()
        var replies: [String] = []
        let all = [("open_document", ["path": Value.string(source.path)])] + calls
            + [("save_document", ["path": Value.string(saved.path)])]
        for (name, arguments) in all {
            let result = await server.invokeToolForTesting(
                name: name, arguments: arguments.merging(["doc_id": .string("d")]) { a, _ in a })
            XCTAssertNotEqual(result.isError, true, "\(name): \(text(result))")
            replies.append(text(result))
        }
        return (saved, Array(replies.dropFirst().dropLast()))
    }
}
