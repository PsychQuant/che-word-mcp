// Issue318CreateDocumentDescriptionTests.swift
// #318 — `create_document`'s tool description said tracking is on by default
// ("預設啟用追蹤修訂") while its `track_changes` parameter says the default is
// false and the handler agrees. A caller reading the description concluded a
// new document tracks its edits.

import XCTest
import CheMCPKit
@testable import CheWordMCP

final class Issue318CreateDocumentDescriptionTests: XCTestCase {

    private func text(_ result: CallTool.Result) -> String {
        result.content.compactMap { item -> String? in
            if case .text(let text, _, _) = item { return text }
            return nil
        }.joined(separator: "\n")
    }

    func testDescriptionDoesNotClaimTrackingIsOnByDefault() async throws {
        let server = await WordMCPServer()
        let tools = await server.toolsForTesting()
        let tool = try XCTUnwrap(tools.first { $0.name == "create_document" })
        let description = try XCTUnwrap(tool.description)
        XCTAssertFalse(description.contains("預設啟用追蹤修訂"), description)
        XCTAssertTrue(description.contains("track_changes: true"),
                      "the description says how to turn tracking on: \(description)")
    }

    /// The description now says what the handler does: off unless asked for.
    func testHandlerDefaultMatchesTheDescription() async throws {
        let server = await WordMCPServer()
        let created = await server.invokeToolForTesting(name: "create_document", arguments: [
            "doc_id": .string("d318-default"),
        ])
        XCTAssertNotEqual(created.isError, true, text(created))
        let defaultState = await server.isTrackChangesEnabledForTesting("d318-default")
        XCTAssertEqual(defaultState, false)

        let optedIn = await server.invokeToolForTesting(name: "create_document", arguments: [
            "doc_id": .string("d318-on"),
            "track_changes": .bool(true),
        ])
        XCTAssertNotEqual(optedIn.isError, true, text(optedIn))
        let optedInState = await server.isTrackChangesEnabledForTesting("d318-on")
        XCTAssertEqual(optedInState, true)
    }
}
