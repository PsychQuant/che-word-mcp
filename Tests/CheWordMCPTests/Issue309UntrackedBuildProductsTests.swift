import XCTest

/// che-word-mcp#309: `mcpb/server/CheWordMCP` and `mcpb/che-word-mcp.mcpb` are build products.
/// `.gitignore` names them, which does nothing for a file that is already tracked, so both
/// stayed in the repository at an old version for several releases.
final class Issue309UntrackedBuildProductsTests: XCTestCase {

    func testNoBuildProductIsTrackedUnderMcpb() throws {
        // Tests/CheWordMCPTests/<this file>
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["git", "-C", root.path, "ls-files"]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        try XCTSkipIf(process.terminationStatus != 0, "the sources are not in a git checkout")

        let tracked = String(decoding: data, as: UTF8.self).split(separator: "\n").map(String.init)
        XCTAssertTrue(tracked.contains("mcpb/manifest.json"), "git listed something else than this repository")
        XCTAssertEqual(tracked.filter { $0.hasSuffix(".mcpb") }, [], "a packed .mcpb is tracked")
        XCTAssertEqual(tracked.filter { $0.hasPrefix("mcpb/server/") }, ["mcpb/server/.gitkeep"],
                       "only the placeholder of mcpb/server is tracked")
    }
}
