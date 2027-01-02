import XCTest
import CheMCPKit
import OOXMLSwift
@testable import CheWordMCP

/// Found while reviewing PsychQuant/che-word-mcp#261: `merge_cells` with the
/// same start and end cell, or a negative column, stopped the server process
/// and with it every open document.
final class MergeCellsRangeTests: XCTestCase {

    private func merge(_ arguments: [String: Value]) async -> CallTool.Result {
        let server = await WordMCPServer()
        let doc = Value.string("merge")
        _ = await server.invokeToolForTesting(name: "create_document", arguments: ["doc_id": doc])
        _ = await server.invokeToolForTesting(
            name: "insert_table", arguments: ["doc_id": doc, "rows": .int(3), "cols": .int(3)])
        return await server.invokeToolForTesting(
            name: "merge_cells", arguments: arguments.merging(["doc_id": doc, "table_index": .int(0)]) { a, _ in a })
    }

    func testRangesThatMergeNothingAreRefusedByName() async {
        let cases: [(name: String, direction: String, row: Int, col: Int, end: Int)] = [
            ("end_col", "horizontal", 0, 1, 1), ("end_col", "horizontal", 0, 2, 1),
            ("end_row", "vertical", 1, 0, 1), ("end_row", "vertical", 2, 0, 1),
            ("col", "vertical", 0, -1, 1), ("col", "vertical", 0, 3, 1),
        ]
        for c in cases {
            let end = c.direction == "horizontal" ? "end_col" : "end_row"
            let r = await merge([
                "direction": .string(c.direction), "row": .int(c.row), "col": .int(c.col), end: .int(c.end)])
            XCTAssertEqual(r.isError, true, "\(c)")
            XCTAssertTrue(RawDocxFixture.text(r).contains("'\(c.name)'"), "\(c): \(RawDocxFixture.text(r))")
        }
    }

    func testOrdinaryMergesStillWork() async {
        for (direction, end) in [("horizontal", "end_col"), ("vertical", "end_row")] {
            let r = await merge(["direction": .string(direction), "row": .int(0), "col": .int(0), end: .int(2)])
            XCTAssertNotEqual(r.isError, true, RawDocxFixture.text(r))
        }
    }
}
