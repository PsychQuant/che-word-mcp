// Issue322ExportOutputPathIsSourceTests.swift
// #322 — `export_script` and `export_markdown` read a `.docx` through
// `source_path` and write text to an output path. With the output path naming
// the source itself they reported success and left the document replaced by
// script or Markdown text. Both now refuse before writing, and the source
// stays byte-identical.

import XCTest
import MCP
import OOXMLSwift
@testable import CheWordMCP

final class Issue322ExportOutputPathIsSourceTests: XCTestCase {

    private func text(_ result: CallTool.Result) -> String {
        result.content.compactMap { item -> String? in
            if case .text(let text, _, _) = item { return text }
            return nil
        }.joined(separator: "\n")
    }

    private func makeScratch() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("issue322-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return dir
    }

    private func makeDocx(at url: URL) throws {
        var doc = WordDocument.emptyAuthoringDocument()
        try doc.apply(operations: [
            .appendParagraph(in: nil, paragraph: ParagraphPayload(
                text: "Heading", styleId: "Heading1", paraId: "P1")),
            .appendParagraph(in: nil, paragraph: ParagraphPayload(text: "Body text", paraId: "P2")),
        ])
        try doc.writeAuthoringPackage(to: url)
    }

    /// Runs `tool` with `outputKey` set to each spelling of the source path
    /// and asserts a refusal that leaves the source byte-identical.
    private func assertRefusesEverySpelling(
        tool: String, outputKey: String, extra: [String: Value] = [:],
        file: StaticString = #filePath, line: UInt = #line
    ) async throws {
        let dir = try makeScratch()
        let source = dir.appendingPathComponent("source.docx")
        try makeDocx(at: source)
        let original = try Data(contentsOf: source)

        let sub = dir.appendingPathComponent("sub")
        try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
        let link = dir.appendingPathComponent("link-to-source.docx")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: source)

        // A hard link resolves to a different path, so only the file-identity
        // comparison (device + file number) catches it — the same comparison a
        // differently-cased spelling relies on.
        let hardLink = dir.appendingPathComponent("hardlink-to-source.docx")
        try FileManager.default.linkItem(at: source, to: hardLink)

        var spellings: [(String, String)] = [
            ("identical path", source.path),
            ("path with ..", sub.path + "/../source.docx"),
            ("symlink to the source", link.path),
            ("hard link to the source", hardLink.path),
        ]
        // Only meaningful on a case-insensitive volume (the macOS default).
        let upper = dir.appendingPathComponent("SOURCE.DOCX").path
        if FileManager.default.fileExists(atPath: upper) {
            spellings.append(("different case on a case-insensitive volume", upper))
        }

        let server = await WordMCPServer()
        for (label, output) in spellings {
            var arguments = extra
            arguments["source_path"] = .string(source.path)
            arguments[outputKey] = .string(output)
            let result = await server.invokeToolForTesting(name: tool, arguments: arguments)
            let body = text(result)
            XCTAssertEqual(result.isError, true, "\(tool) [\(label)] must refuse: \(body)",
                           file: file, line: line)
            XCTAssertTrue(body.contains("Invalid parameter '\(outputKey)'"),
                          "\(tool) [\(label)] names the parameter: \(body)",
                          file: file, line: line)
            XCTAssertTrue(body.contains("已拒絕"), "\(tool) [\(label)] says it refused: \(body)",
                          file: file, line: line)
            XCTAssertEqual(try Data(contentsOf: source), original,
                           "\(tool) [\(label)] must leave the source byte-identical",
                           file: file, line: line)
        }
    }

    func testExportScriptRefusesOutputPathEqualToSource() async throws {
        try await assertRefusesEverySpelling(tool: "export_script", outputKey: "output_path")
    }

    func testExportScriptParagraphsOnlyRefusesOutputPathEqualToSource() async throws {
        try await assertRefusesEverySpelling(
            tool: "export_script", outputKey: "output_path",
            extra: ["paragraphs_only": .bool(true)])
    }

    func testExportScriptFromOplogRefusesOutputPathEqualToSource() async throws {
        try await assertRefusesEverySpelling(
            tool: "export_script", outputKey: "output_path",
            extra: ["from_oplog": .bool(true)])
    }

    func testExportMarkdownRefusesPathEqualToSource() async throws {
        try await assertRefusesEverySpelling(tool: "export_markdown", outputKey: "path")
    }

    /// A relative output path through a symlinked directory and `..` has two
    /// readings: the file system follows the symlink first and ends at the
    /// source, a file URL drops `ln/..` first and ends beside it. The guard
    /// compares file URLs, so the write has to go through one as well; a write
    /// through the raw path string replaced the source. Either answer, a
    /// refusal or an output file elsewhere, is fine as long as the source stays
    /// byte-identical.
    func testRelativePathThroughSymlinkedDirectoryNeverReplacesSource() async throws {
        for (tool, outputKey) in [("export_script", "output_path"), ("export_markdown", "path")] {
            let dir = try makeScratch()
            let sub = dir.appendingPathComponent("real/sub")
            try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
            let source = dir.appendingPathComponent("real/source.docx")
            try makeDocx(at: source)
            let original = try Data(contentsOf: source)
            try FileManager.default.createSymbolicLink(
                at: dir.appendingPathComponent("ln"), withDestinationURL: sub)

            // Relative to the current directory without changing it: up to the
            // root, then down to the scratch directory.
            let current = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            let output = String(repeating: "../", count: current.pathComponents.count - 1)
                + dir.path.dropFirst() + "/ln/../source.docx"
            XCTAssertTrue(FileManager.default.fileExists(atPath: output),
                          "the file system must read this spelling as the source: \(output)")

            let server = await WordMCPServer()
            let result = await server.invokeToolForTesting(name: tool, arguments: [
                "source_path": .string(source.path),
                outputKey: .string(output),
            ])
            XCTAssertEqual(try Data(contentsOf: source), original,
                           "\(tool) must leave the source byte-identical: \(text(result))")
        }
    }

    /// The oplog sidecar is `from_oplog`'s other input; the script must not
    /// be written over it either.
    func testExportScriptFromOplogRefusesOutputPathEqualToSidecar() async throws {
        let dir = try makeScratch()
        let source = dir.appendingPathComponent("source.docx")
        try makeDocx(at: source)
        let sidecar = SidecarStore.oplogURL(for: source)
        let sidecarBytes = Data("sidecar placeholder".utf8)
        try sidecarBytes.write(to: sidecar)

        let server = await WordMCPServer()
        let result = await server.invokeToolForTesting(name: "export_script", arguments: [
            "source_path": .string(source.path),
            "output_path": .string(sidecar.path),
            "from_oplog": .bool(true),
        ])
        XCTAssertEqual(result.isError, true, text(result))
        XCTAssertTrue(text(result).contains("output_path"), text(result))
        XCTAssertEqual(try Data(contentsOf: sidecar), sidecarBytes,
                       "the sidecar must be left byte-identical")
    }

    /// `SidecarStore.loadLog` falls back to the legacy `<name>.oplog.jsonl`
    /// when the canonical sidecar is absent, so that file is an input too.
    func testExportScriptFromOplogRefusesOutputPathEqualToLegacySidecar() async throws {
        let dir = try makeScratch()
        let source = dir.appendingPathComponent("source.docx")
        try makeDocx(at: source)
        let legacySidecar = dir.appendingPathComponent("source.oplog.jsonl")
        let sidecarBytes = Data("legacy sidecar placeholder".utf8)
        try sidecarBytes.write(to: legacySidecar)

        let server = await WordMCPServer()
        let result = await server.invokeToolForTesting(name: "export_script", arguments: [
            "source_path": .string(source.path),
            "output_path": .string(legacySidecar.path),
            "from_oplog": .bool(true),
        ])
        XCTAssertEqual(result.isError, true, text(result))
        XCTAssertTrue(text(result).contains("已拒絕"), text(result))
        XCTAssertEqual(try Data(contentsOf: legacySidecar), sidecarBytes,
                       "the legacy sidecar must be left byte-identical")
    }

    /// Control: a different output path still exports, and still overwrites
    /// an existing file at that path.
    func testDifferentOutputPathStillExports() async throws {
        let dir = try makeScratch()
        let source = dir.appendingPathComponent("source.docx")
        try makeDocx(at: source)
        let original = try Data(contentsOf: source)
        let script = dir.appendingPathComponent("source.mdocx.swift")
        try Data("stale".utf8).write(to: script)
        let markdown = dir.appendingPathComponent("source.md")

        let server = await WordMCPServer()
        let exportScript = await server.invokeToolForTesting(name: "export_script", arguments: [
            "source_path": .string(source.path),
            "output_path": .string(script.path),
        ])
        XCTAssertNotEqual(exportScript.isError, true, text(exportScript))
        XCTAssertNotEqual(try String(contentsOf: script, encoding: .utf8), "stale",
                          "an existing output file is still overwritten")

        let exportMarkdown = await server.invokeToolForTesting(name: "export_markdown", arguments: [
            "source_path": .string(source.path),
            "path": .string(markdown.path),
        ])
        XCTAssertNotEqual(exportMarkdown.isError, true, text(exportMarkdown))
        XCTAssertTrue(try String(contentsOf: markdown, encoding: .utf8).contains("Body text"))
        XCTAssertEqual(try Data(contentsOf: source), original)
    }

    func testPathsNameSameFile() throws {
        let dir = try makeScratch()
        let a = dir.appendingPathComponent("a.txt")
        let b = dir.appendingPathComponent("b.txt")
        try Data("a".utf8).write(to: a)
        try Data("b".utf8).write(to: b)
        XCTAssertTrue(pathsNameSameFile(a.path, a.path))
        XCTAssertTrue(pathsNameSameFile(a.path, dir.path + "/./a.txt"))
        XCTAssertFalse(pathsNameSameFile(a.path, b.path))
        let hardLink = dir.appendingPathComponent("a-hardlink.txt")
        try FileManager.default.linkItem(at: a, to: hardLink)
        XCTAssertTrue(pathsNameSameFile(a.path, hardLink.path),
                      "same file identity under a different path")
        XCTAssertFalse(pathsNameSameFile(a.path, dir.appendingPathComponent("missing.txt").path))
    }
}
