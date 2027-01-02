import XCTest
import CheMCPKit
import OOXMLSwift
@testable import CheWordMCP

/// che-word-mcp#183 — the only test that drives BOTH binaries
/// (`ScriptPipelineParityTests.testCLICrossCheckAgainstMacdocBinary`) is
/// gated on BOTH `MACDOC_TEMPLATE_DIR` (a private JPA template) AND
/// `MACDOC_CLI_PATH` (the macdoc binary), so it never runs automatically —
/// "CLI and MCP faces agree on the same script" was, in practice,
/// unexercised in every ordinary `swift test` run, CI included.
///
/// This file implements the issue's own suggested direction — "A
/// committable minimal fixture would remove the MACDOC_TEMPLATE_DIR gate"
/// — WITHOUT touching `testCLICrossCheckAgainstMacdocBinary` itself: that
/// test's JPA-template-specific assertions (a stamped slot paragraph, the
/// documented coverage baseline) are worth keeping intact and untouched,
/// and restructuring 150 lines of gated, unrunnable-in-this-sandbox
/// integration logic to fall back conditionally is a correctness risk this
/// change chooses not to take. Instead: a SEPARATE, additive cross-check
/// against `ScriptPipelineFixtures.writeWordStyleFixture` (#168's
/// committable fixture), gated on `MACDOC_CLI_PATH` alone. Once #168's
/// fixture exists, the ONLY remaining external dependency for a real
/// cross-face byte-equal comparison is the CLI binary itself — no private
/// template required.
///
/// #260 adds the second half of #183: what both faces do when the output
/// already exists and when Stage-B verification fails. The MCP half of those
/// tests runs everywhere; the comparison with `macdoc word render` needs the
/// binary too.
final class Issue183CommittableFixtureCLICrossCheckTests: XCTestCase {

    private func resultText(_ result: CallTool.Result) -> String {
        guard let first = result.content.first else { return "" }
        if case .text(let text, _, _) = first { return text }
        return ""
    }

    private func makeScratch() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("i183-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return dir
    }

    /// Spec scenario "CLI and MCP faces agree on the same script", against
    /// the committable #168 fixture instead of the private JPA template.
    /// Mirrors `ScriptPipelineParityTests.testCLICrossCheckAgainstMacdocBinary`
    /// parts (1) and (2) — script bytes identical, then executing both
    /// scripts yields byte-identical, Stage-B-equal-to-reference rebuilds —
    /// gated ONLY on `MACDOC_CLI_PATH`.
    func testCLIAndMCPFacesAgreeOnTheCommittableFixture() async throws {
        guard let cliPath = ProcessInfo.processInfo.environment["MACDOC_CLI_PATH"] else {
            throw XCTSkip("set MACDOC_CLI_PATH — this cross-check needs the macdoc binary "
                + "(no MACDOC_TEMPLATE_DIR needed: it uses the #168 committable fixture instead)")
        }
        let dir = try makeScratch()
        let fixture = dir.appendingPathComponent("fixture.docx")
        try ScriptPipelineFixtures.writeWordStyleFixture(to: fixture)

        // CLI surface: macdoc word reverse.
        let cliScript = dir.appendingPathComponent("cli.mdocx.swift")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: cliPath)
        process.arguments = ["word", "reverse", fixture.path, "--to-mdocx", cliScript.path]
        let pipe = Pipe()
        process.standardError = pipe
        process.standardOutput = pipe
        try process.run()
        // Drain before waiting — a large combined stdout+stderr can fill the
        // pipe buffer and deadlock otherwise (same discipline
        // ScriptPipelineParityTests uses throughout its gated tests).
        let cliOutput = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0, "CLI export failed: \(cliOutput)")

        // MCP surface: export_script.
        let mcpScript = dir.appendingPathComponent("mcp.mdocx.swift")
        let server = await WordMCPServer()
        let export = await server.invokeToolForTesting(name: "export_script", arguments: [
            "source_path": .string(fixture.path),
            "output_path": .string(mcpScript.path),
        ])
        XCTAssertNotEqual(export.isError, true, resultText(export))

        // (1) Exported scripts byte-identical.
        let cliBytes = try Data(contentsOf: cliScript)
        let mcpBytes = try Data(contentsOf: mcpScript)
        XCTAssertEqual(cliBytes, mcpBytes,
                       "MCP and CLI must export byte-identical scripts (shared code path)")

        // (2) Executing both scripts yields byte-identical part sets,
        //     Stage-B equal to the reference — including the #168 fixture's
        //     injected typed-model-unmanaged raw-channel parts.
        let rebuiltFromMCP = dir.appendingPathComponent("rebuilt-mcp.docx")
        let rebuiltFromCLI = dir.appendingPathComponent("rebuilt-cli.docx")
        // Both scripts are executed through the SAME MCP execute_script
        // tool — `execute_script` just interprets a `.mdocx.swift` file
        // regardless of which face exported it, so the render/rebuild step
        // needs no separate CLI invocation (matching
        // `testCLICrossCheckAgainstMacdocBinary`'s exact pattern: only the
        // export/reverse direction is asked of the CLI binary).
        let execMCP = await server.invokeToolForTesting(name: "execute_script", arguments: [
            "script_path": .string(mcpScript.path),
            "output_path": .string(rebuiltFromMCP.path),
            "verify_byte_equal_against": .string(fixture.path),
        ])
        XCTAssertNotEqual(execMCP.isError, true, resultText(execMCP))
        XCTAssertTrue(resultText(execMCP).contains("\"verified\":true"), resultText(execMCP))
        let execCLI = await server.invokeToolForTesting(name: "execute_script", arguments: [
            "script_path": .string(cliScript.path),
            "output_path": .string(rebuiltFromCLI.path),
        ])
        XCTAssertNotEqual(execCLI.isError, true, resultText(execCLI))

        let partsMCP = try RawPartChannel.readAllParts(from: rebuiltFromMCP)
        let partsCLI = try RawPartChannel.readAllParts(from: rebuiltFromCLI)
        XCTAssertTrue(PartFidelity.stageB(reference: partsMCP, rebuilt: partsCLI),
                      "rebuilds from the two surfaces' scripts must be byte-identical")
        XCTAssertEqual(partsCLI["word/theme/theme1.xml"], partsMCP["word/theme/theme1.xml"],
                       "the injected theme part must survive both surfaces' rebuilds identically")
        XCTAssertEqual(partsCLI["word/webSettings.xml"], partsMCP["word/webSettings.xml"],
                       "the injected webSettings part must survive both surfaces' rebuilds identically")
    }

    // MARK: - #260: overwrite guard and failure signal

    /// Runs the macdoc CLI, or returns nil when `MACDOC_CLI_PATH` is not set.
    private func runCLI(_ arguments: [String]) throws -> (exitCode: Int32, output: String)? {
        guard let cliPath = ProcessInfo.processInfo.environment["MACDOC_CLI_PATH"] else { return nil }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: cliPath)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardError = pipe
        process.standardOutput = pipe
        try process.run()
        let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        return (process.terminationStatus, output)
    }

    private static let cliSkip = "MCP half passed; set MACDOC_CLI_PATH to compare it with macdoc word render"

    private func exportedFixture(in dir: URL) throws -> (docx: URL, script: URL) {
        let docx = dir.appendingPathComponent("fixture.docx")
        try ScriptPipelineFixtures.writeWordStyleFixture(to: docx)
        let script = dir.appendingPathComponent("fixture.mdocx.swift")
        _ = try scriptPipelineExport(sourcePath: docx.path, outputPath: script.path)
        return (docx, script)
    }

    /// An existing output is refused and left as it was by both faces; the
    /// opt-in each face has (`overwrite` / `--force`) replaces it with the
    /// same document.
    func testBothFacesGuardAnExistingOutputTheSameWay() async throws {
        let dir = try makeScratch()
        let (docx, script) = try exportedFixture(in: dir)
        let existing = Data("already here".utf8)
        let mcpOutput = dir.appendingPathComponent("mcp-out.docx")
        let cliOutput = dir.appendingPathComponent("cli-out.docx")
        try existing.write(to: mcpOutput)
        try existing.write(to: cliOutput)

        let server = await WordMCPServer()
        let refused = await server.invokeToolForTesting(name: "execute_script", arguments: [
            "script_path": .string(script.path), "output_path": .string(mcpOutput.path),
        ])
        XCTAssertEqual(refused.isError, true, resultText(refused))
        XCTAssertTrue(resultText(refused).contains(mcpOutput.path), resultText(refused))
        XCTAssertEqual(try Data(contentsOf: mcpOutput), existing)
        let permitted = await server.invokeToolForTesting(name: "execute_script", arguments: [
            "script_path": .string(script.path), "output_path": .string(mcpOutput.path),
            "overwrite": .bool(true),
        ])
        XCTAssertNotEqual(permitted.isError, true, resultText(permitted))
        let reference = try RawPartChannel.readAllParts(from: docx)
        let fromMCP = try RawPartChannel.readAllParts(from: mcpOutput)
        XCTAssertTrue(PartFidelity.stageB(reference: reference, rebuilt: fromMCP))

        let render = ["word", "render", script.path, "--to-docx", cliOutput.path]
        guard let cliRefused = try runCLI(render) else { throw XCTSkip(Self.cliSkip) }
        XCTAssertNotEqual(cliRefused.exitCode, 0, cliRefused.output)
        XCTAssertTrue(cliRefused.output.contains(cliOutput.path), cliRefused.output)
        XCTAssertEqual(try Data(contentsOf: cliOutput), existing)
        let cliForced = try XCTUnwrap(try runCLI(render + ["--force"]))
        XCTAssertEqual(cliForced.exitCode, 0, cliForced.output)
        let fromCLI = try RawPartChannel.readAllParts(from: cliOutput)
        XCTAssertTrue(PartFidelity.stageB(reference: fromMCP, rebuilt: fromCLI))
    }

    /// A failed Stage-B check is a failed call on both faces (`isError` /
    /// non-zero exit), names the same parts and keeps an existing output even
    /// when overwriting was allowed.
    func testBothFacesSignalAFailedVerificationTheSameWay() async throws {
        let dir = try makeScratch()
        let (reference, script) = try exportedFixture(in: dir)
        let extraParts = ["customXml/extra-a.xml", "customXml/extra-b.xml"]
        let customXML = dir.appendingPathComponent("customXml", isDirectory: true)
        try FileManager.default.createDirectory(at: customXML, withIntermediateDirectories: true)
        for part in extraParts {
            try "<extra/>".write(to: dir.appendingPathComponent(part), atomically: true, encoding: .utf8)
        }
        let zip = Process()
        zip.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        zip.currentDirectoryURL = dir
        zip.arguments = ["-q", reference.lastPathComponent] + extraParts
        try zip.run()
        zip.waitUntilExit()
        XCTAssertEqual(zip.terminationStatus, 0)

        let existing = Data("already here".utf8)
        let mcpOutput = dir.appendingPathComponent("mcp-out.docx")
        let cliOutput = dir.appendingPathComponent("cli-out.docx")
        try existing.write(to: mcpOutput)
        try existing.write(to: cliOutput)

        let server = await WordMCPServer()
        let failed = await server.invokeToolForTesting(name: "execute_script", arguments: [
            "script_path": .string(script.path), "output_path": .string(mcpOutput.path),
            "verify_byte_equal_against": .string(reference.path), "overwrite": .bool(true),
        ])
        XCTAssertEqual(failed.isError, true, resultText(failed))
        XCTAssertEqual(try Data(contentsOf: mcpOutput), existing)
        let body = try XCTUnwrap(
            try JSONSerialization.jsonObject(with: Data(resultText(failed).utf8)) as? [String: Any],
            resultText(failed))
        XCTAssertEqual(body["verified"] as? Bool, false)
        let brokenParts = try XCTUnwrap(body["broken_parts"] as? [String])
        XCTAssertTrue(Set(extraParts).isSubset(of: brokenParts), "\(brokenParts)")

        guard let cli = try runCLI([
            "word", "render", script.path, "--to-docx", cliOutput.path,
            "--verify-against", reference.path, "--force",
        ]) else { throw XCTSkip(Self.cliSkip) }
        XCTAssertNotEqual(cli.exitCode, 0, cli.output)
        XCTAssertEqual(try Data(contentsOf: cliOutput), existing)
        // The CLI prints one part per indented line.
        let cliParts = cli.output.components(separatedBy: "\n")
            .filter { $0.hasPrefix("  ") }
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { brokenParts.contains($0) || $0.contains("/") && !$0.contains(" ") }
        XCTAssertEqual(Set(cliParts), Set(brokenParts), cli.output)
    }
}
