// Issue325ToolErrorReasonTests.swift
// #325 — a failing tool call must carry the reason. `EditError` (and every
// other plain Swift error enum) is not a `LocalizedError`, so
// `localizedDescription` collapsed it to "…(OOXMLSwift.EditError error 4.)"
// and the `underlying` string never reached the MCP caller, while the macdoc
// CLI printed it for the same script.

import XCTest
import MCP
import OOXMLSwift
@testable import CheWordMCP

final class Issue325ToolErrorReasonTests: XCTestCase {

    private enum PlainEnumError: Error {
        case somethingBroke(detail: String)
    }

    private func text(_ result: CallTool.Result) -> String {
        result.content.compactMap { item -> String? in
            if case .text(let text, _, _) = item { return text }
            return nil
        }.joined(separator: "\n")
    }

    private func makeScratch() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("issue325-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return dir
    }

    // MARK: - describeToolError

    func testOperationLogFailureCarriesUnderlyingReason() {
        let reason = "OperationReducer.materialize failed on part 'word/document.xml': "
            + "op 1234: external hyperlink missing relationshipId"
        let described = describeToolError(EditError.operationLogFailure(underlying: reason))
        XCTAssertTrue(described.contains(reason), described)
        XCTAssertTrue(described.contains("operationLogFailure"), described)
        XCTAssertFalse(described.contains("error 4"), described)
    }

    func testEveryEditErrorCaseKeepsItsPayload() {
        let cases: [(EditError, String)] = [
            (.pathNotFound(ElementID(rawString: "w14:paraId=MISSING")), "w14:paraId=MISSING"),
            (.preserveViolation(part: "word/styles.xml", expected: "aaa", actual: "bbb"), "word/styles.xml"),
            (.unsupportedOperation("setBold on a table"), "setBold on a table"),
            (.notImplemented("moveRow"), "moveRow"),
        ]
        for (error, payload) in cases {
            let described = describeToolError(error)
            XCTAssertTrue(described.contains(payload), "\(error) → \(described)")
            XCTAssertFalse(described.contains("EditError error"), described)
        }
    }

    func testLocalizedErrorsKeepTheirOwnDescription() {
        let error = WordError.missingParameter("script_path")
        XCTAssertEqual(describeToolError(error), error.localizedDescription)
        XCTAssertEqual(describeToolError(ToolRefusal("refused: reason")), "refused: reason")
    }

    func testPlainErrorEnumFallsBackToCaseAndPayload() {
        let described = describeToolError(PlainEnumError.somethingBroke(detail: "the detail"))
        XCTAssertTrue(described.contains("somethingBroke"), described)
        XCTAssertTrue(described.contains("the detail"), described)
    }

    // MARK: - through the tool surface

    /// A script whose raw `// @op` line targets a paragraph that does not
    /// exist fails while the operations are applied. The failing result must
    /// name what went wrong instead of a bare error-code line.
    func testExecuteScriptFailureNamesTheReason() async throws {
        let dir = try makeScratch()
        var doc = WordDocument.emptyAuthoringDocument()
        try doc.apply(operations: [
            .appendParagraph(in: nil, paragraph: ParagraphPayload(
                text: "", paraId: "R1",
                indentFirstLine: 180, indentFirstLineChars: 100,
                paragraphMarkRun: RunPayload(
                    text: "", fontAscii: "Times New Roman", sizeHalfPoints: 36))),
            .setRuns(target: ElementID(rawString: "w14:paraId=R1"), runs: [RunPayload(
                text: "heading text", bold: true, sizeHalfPoints: 36)]),
        ])
        let source = dir.appendingPathComponent("formatted.docx")
        try doc.writeAuthoringPackage(to: source)
        let script = dir.appendingPathComponent("formatted.mdocx.swift")

        let server = await WordMCPServer()
        let export = await server.invokeToolForTesting(name: "export_script", arguments: [
            "source_path": .string(source.path),
            "output_path": .string(script.path),
        ])
        XCTAssertNotEqual(export.isError, true, text(export))

        var scriptText = try String(contentsOfFile: script.path, encoding: .utf8)
        XCTAssertTrue(scriptText.contains("w14:paraId=R1"),
                      "fixture precondition: the raw op form names its target paragraph")
        // Retarget the setRuns op at a paragraph that is never created.
        scriptText = scriptText.components(separatedBy: "\n").map { line -> String in
            line.contains("setRuns")
                ? line.replacingOccurrences(of: "w14:paraId=R1", with: "w14:paraId=NOPE")
                : line
        }.joined(separator: "\n")
        XCTAssertTrue(scriptText.contains("w14:paraId=NOPE"),
                      "fixture precondition: the setRuns op was retargeted")
        try scriptText.write(toFile: script.path, atomically: true, encoding: .utf8)

        let output = dir.appendingPathComponent("out.docx")
        let exec = await server.invokeToolForTesting(name: "execute_script", arguments: [
            "script_path": .string(script.path),
            "output_path": .string(output.path),
        ])
        let body = text(exec)
        XCTAssertEqual(exec.isError, true, body)
        XCTAssertFalse(body.contains("EditError error"),
                       "the bridged NSError text carries no reason: \(body)")
        XCTAssertTrue(body.contains("NOPE"),
                      "the failing result must name the missing target: \(body)")
        XCTAssertFalse(FileManager.default.fileExists(atPath: output.path),
                       "a failed execute must not publish an output file")
    }
}
