import XCTest
import CheMCPKit
@testable import CheWordMCP

/// PsychQuant/che-word-mcp#294 — text with a character XML 1.0 cannot store was
/// written as it was, and the saved file was one Word cannot open. Every tool
/// that writes refuses it, by parameter name, and changes nothing.
final class Issue294XMLIllegalTextTests: XCTestCase {

    private func text(_ r: CallTool.Result) -> String {
        guard let first = r.content.first, case .text(let t, _, _) = first else { return "" }
        return t
    }

    private func call(_ server: WordMCPServer, _ tool: String, _ args: [String: Value]) async -> CallTool.Result {
        await server.invokeToolForTesting(name: tool, arguments: ["doc_id": "i294"].merging(args) { $1 })
    }

    private func session() async -> WordMCPServer {
        let server = await WordMCPServer()
        _ = await call(server, "create_document", [:])
        _ = await call(server, "insert_paragraph", ["text": .string("Alpha beta.")])
        return server
    }

    func testTextToolsRefuseAndChangeNothing() async throws {
        let server = await session()
        let before = text(await call(server, "get_text", [:]))
        for bad in ["\u{01}", "\u{0B}", "\u{1F}", "\u{FFFE}", "\u{FFFF}"] {
            let value = Value.string("x\(bad)y")
            let cases: [(String, [String: Value], String)] = [
                ("insert_paragraph", ["text": value], "text"),
                ("update_paragraph", ["index": .int(0), "text": value], "text"),
                ("insert_text", ["paragraph_index": .int(0), "text": value], "text"),
                ("replace_text", ["find": .string("beta"), "replace": value], "replace"),
                ("replace_text_batch", ["replacements": .array([
                    .object(["find": .string("Alpha"), "replace": .string("A")]),
                    .object(["find": .string("beta"), "replace": value]),
                ])], "replacements[1].replace"),
                ("insert_table", ["rows": .int(1), "cols": .int(1), "data": .array([.array([value])])], "data[0][0]"),
                ("insert_bullet_list", ["items": .array([.string("ok"), value])], "items[1]"),
                ("insert_comment", ["paragraph_index": .int(0), "text": value, "author": .string("A")], "text"),
                ("insert_hyperlink", ["paragraph_index": .int(0), "url": .string("https://example.com"), "text": value], "text"),
                ("set_document_properties", ["title": value], "title"),
            ]
            for (tool, args, parameter) in cases {
                let r = await call(server, tool, args)
                XCTAssertEqual(r.isError, true, "\(tool): \(text(r))")
                XCTAssertTrue(text(r).contains("\(tool): \(parameter) contains U+"), "\(tool): \(text(r))")
            }
        }
        let after = text(await call(server, "get_text", [:]))
        XCTAssertEqual(after, before)
    }

    /// A tool added later is covered without doing anything for it.
    func testEveryWritingToolRefusesItInItsTextParameter() async throws {
        let server = await session()
        var checked = 0
        for tool in await server.toolsForTesting() {
            guard let properties = tool.inputSchema.objectValue?["properties"]?.objectValue, properties["text"] != nil
            else { continue }
            let r = await call(server, tool.name, ["text": .string("a\u{01}b")])
            XCTAssertEqual(r.isError, true, tool.name)
            XCTAssertTrue(text(r).contains("text contains U+0001"), "\(tool.name): \(text(r))")
            checked += 1
        }
        XCTAssertGreaterThan(checked, 20)
    }

    func testTabsLineBreaksAndTextThatIsOnlyLookedForStillWork() async throws {
        let server = await session()
        let inserted = await call(server, "insert_paragraph", ["text": .string("a\tb\nc\u{7F}\u{1F600}")])
        XCTAssertNotEqual(inserted.isError, true, text(inserted))
        // Not in the document, so it is not found; that is not an error.
        let searched = await call(server, "search_text", ["query": .string("a\u{01}b")])
        XCTAssertNotEqual(searched.isError, true, text(searched))
    }

    /// The check runs before the handlers and their depth limits (#116), so a
    /// deeply nested argument must not use up the call stack. The small stack
    /// is the one a task has on macOS.
    func testADeeplyNestedArgumentIsCheckedWithoutRecursion() {
        func nested(_ text: String) -> Value {
            var value: Value = .object(["type": .string("run"), "text": .string(text)])
            for _ in 0..<2_000 { value = .object(["radicand": .array([value])]) }
            return value
        }
        let clean = nested("x"), illegal = nested("a\u{1}")
        nonisolated(unsafe) var refusals: [ToolRefusal?] = []
        let done = DispatchSemaphore(value: 0)
        let thread = Thread {
            refusals = [clean, illegal].map {
                XMLStorableText.refusal(tool: "insert_equation", args: ["components": $0])
            }
            done.signal()
        }
        thread.stackSize = 512 * 1024
        thread.start()
        done.wait()
        XCTAssertEqual(refusals.count, 2)
        XCTAssertNil(refusals.first ?? nil)
        let message = refusals.last??.message ?? ""
        XCTAssertTrue(message.hasPrefix("insert_equation: components.radicand[0].radicand[0]."), String(message.prefix(80)))
        XCTAssertTrue(message.contains("[0].text contains U+0001"), String(message.suffix(120)))
    }
}
