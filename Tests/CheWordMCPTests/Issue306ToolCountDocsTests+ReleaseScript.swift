import XCTest
@testable import CheWordMCP

/// The tests of `Issue306ToolCountDocsTests` that read or run `scripts/release.sh`, and their
/// fixture (#339). They are an extension and not a class of their own, so that the pre-flight,
/// which names the class, runs them without a change to its closed list.
extension Issue306ToolCountDocsTests {

    // MARK: - Requirement: Release pre-flight runs the documentation tests

    // spec-example: che-word-mcp-tool-count-docs / Pre-flight filter of the release script
    func testPreflightFilterOfTheReleaseScript() throws {
        let lines = try read("scripts/release.sh").components(separatedBy: "\n")
        let assignments = lines.filter { $0.hasPrefix("PREFLIGHT_TESTS=") }
        XCTAssertEqual(assignments.count, 1, "scripts/release.sh must assign PREFLIGHT_TESTS exactly once")
        let assignment = try XCTUnwrap(assignments.first)
        XCTAssertTrue(
            assignment.hasPrefix("PREFLIGHT_TESTS='") && assignment.hasSuffix("'"),
            "the assignment must read PREFLIGHT_TESTS='A|B|…': \(assignment)")
        let names = assignment.dropFirst("PREFLIGHT_TESTS='".count).dropLast()
            .components(separatedBy: "|")
        XCTAssertEqual(
            names.sorted(),
            ["Issue211VersionConsistencyTests", "Issue306ToolCountDocsTests", "Issue308DirectModeListTests",
             "Issue312DocAccuracyTests", "ScriptPipelineParityTests"],
            "PREFLIGHT_TESTS must name exactly the five classes of the requirement")

        let testsDirectory = Self.repoRoot.appendingPathComponent("Tests/CheWordMCPTests")
        let sources = try FileManager.default.contentsOfDirectory(at: testsDirectory, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" }
            .map { try String(contentsOf: $0, encoding: .utf8) }
        for name in names {
            XCTAssertTrue(
                sources.contains {
                    $0.range(of: "(?m)^final class \(name): XCTestCase", options: .regularExpression) != nil
                },
                "PREFLIGHT_TESTS names \(name), which is not a test class under Tests/CheWordMCPTests")
            // The source text can name a class inside a comment, and `swift test --filter` says
            // nothing when a name matches no test: the class has to be among the compiled ones (#339).
            XCTAssertTrue(
                NSClassFromString("CheWordMCPTests.\(name)") is XCTestCase.Type,
                "PREFLIGHT_TESTS names \(name), but the compiled tests hold no such test class")
        }

        let commands = lines.indices.filter { lines[$0].hasPrefix("swift test --package-path \"$BUILD_TREE\"") }
        XCTAssertEqual(commands.count, 1, "scripts/release.sh must run swift test on $BUILD_TREE exactly once")
        let command = try XCTUnwrap(commands.first)
        XCTAssertEqual(
            lines[command], "swift test --package-path \"$BUILD_TREE\" --filter \"$PREFLIGHT_TESTS\" \\",
            "the pre-flight command must read exactly this, continued on the next line")
        let next = command + 1 < lines.count ? lines[command + 1] : ""
        XCTAssertNotNil(
            next.range(of: "^ +\\|\\| \\{ echo \"[^\"]*\" >&2; exit 3; \\}\\z", options: .regularExpression),
            "the line after the pre-flight must be `|| { echo \"…\" >&2; exit 3; }`: \(next)")
        let assigned = try XCTUnwrap(lines.firstIndex { $0.hasPrefix("PREFLIGHT_TESTS=") })
        let firstBuild = try XCTUnwrap(
            lines.firstIndex { $0.contains("swift build") }, "scripts/release.sh has no `swift build` line")
        XCTAssertLessThan(assigned, command, "PREFLIGHT_TESTS must be assigned before the pre-flight runs")
        XCTAssertLessThan(command, firstBuild, "the pre-flight must run before the first `swift build`")
    }

    // spec-example: che-word-mcp-tool-count-docs / Failing pre-flight stops the release before the build
    func testFailingPreflightStopsTheReleaseBeforeTheBuild() throws {
        let run = try runReleaseScript(swiftTestStatus: 1)
        XCTAssertEqual(run.status, 3, "the script must stop with exit status 3; it printed:\n\(run.output)")
        XCTAssertEqual(run.swiftCalls.count, 1, "swift must be called once, for the tests: \(run.swiftCalls)")
        let call = try XCTUnwrap(run.swiftCalls.first)
        XCTAssertEqual(call.count, 5, "the call must be `test --package-path <tree> --filter <classes>`: \(call)")
        guard call.count == 5 else { return }
        XCTAssertEqual([call[0], call[1], call[3]], ["test", "--package-path", "--filter"])
        XCTAssertEqual(
            call[4].components(separatedBy: "|").sorted(),
            ["Issue211VersionConsistencyTests", "Issue306ToolCountDocsTests", "Issue308DirectModeListTests",
             "Issue312DocAccuracyTests", "ScriptPipelineParityTests"],
            "the tests the script asks swift to run")
        // The tree the tests run on is the isolated one: a working tree of the temporary
        // repository other than its main one, checked out at the commit being released and
        // not on a branch, holding the committed script. Each fact is one git answered: a
        // question git could not answer leaves its field empty, and the comparison fails.
        XCTAssertEqual(run.tree.path, call[2])
        XCTAssertFalse(run.tree.topLevel.isEmpty, "git must name the working tree of \(call[2])")
        XCTAssertNotEqual(run.tree.topLevel, run.repositoryTopLevel, "the tests must not run on the repository itself")
        XCTAssertEqual(run.tree.gitDirectory, run.repositoryGitDirectory, "the tree must be a working tree of the temporary repository")
        XCTAssertEqual(run.tree.head, run.repositoryHead, "the tree must be checked out at the commit being released")
        XCTAssertTrue(run.tree.detached, "the isolated tree is checked out at a commit, not on a branch")
        XCTAssertTrue(run.tree.hasScript, "the isolated tree holds scripts/release.sh")
    }

    // spec-example: che-word-mcp-tool-count-docs / Passing pre-flight is followed by the build
    func testPassingPreflightIsFollowedByTheBuild() throws {
        let run = try runReleaseScript(swiftTestStatus: 0)
        XCTAssertEqual(run.swiftCalls.count, 2, "swift must be called for the tests and then for the build: \(run.swiftCalls)\n\(run.output)")
        XCTAssertEqual(run.swiftCalls.first?.first, "test")
        XCTAssertEqual(run.swiftCalls.last?.first, "build")
        XCTAssertEqual(run.status, 7, "the script must end with the status the stand-in gives `swift build`:\n\(run.output)")
    }

    /// Neither a `GIT_DIR` nor a `BASH_ENV` in the environment the fixture inherits may reach its
    /// child processes: they work on the temporary repository only. The variable is put in the dictionary handed to
    /// the fixture, not in the environment of the test process.
    func testReleaseFixtureKeepsInheritedVariablesOut() throws {
        let decoy = FileManager.default.temporaryDirectory
            .appendingPathComponent("che-word-mcp-decoy-\(UUID().uuidString).git")
        defer { try? FileManager.default.removeItem(at: decoy) }
        var inherited = ProcessInfo.processInfo.environment
        inherited["GIT_DIR"] = decoy.path
        let startup = FileManager.default.temporaryDirectory
            .appendingPathComponent("che-word-mcp-bash-env-\(UUID().uuidString).sh")
        defer { try? FileManager.default.removeItem(at: startup) }
        try "echo BASH_ENV_WAS_READ\n".write(to: startup, atomically: true, encoding: .utf8)
        inherited["BASH_ENV"] = startup.path
        let run = try runReleaseScript(swiftTestStatus: 1, inherited: inherited)
        XCTAssertEqual(run.status, 3, run.output)
        XCTAssertFalse(FileManager.default.fileExists(atPath: decoy.path), "git must not have been pointed at \(decoy.path)")
        XCTAssertFalse(run.output.contains("BASH_ENV_WAS_READ"), run.output)
    }

    private struct FixtureFailure: Error, CustomStringConvertible {
        let description: String
    }

    private struct ReleaseRun {
        /// What git answered about the tree the `swift` stand-in was asked to test; a field
        /// git could not answer stays empty or false.
        struct Tree {
            var path = ""
            var topLevel = ""
            var gitDirectory = ""
            var head = ""
            var detached = false
            var hasScript = false
        }

        let status: Int32
        /// One entry for each call of the `swift` stand-in: its arguments.
        let swiftCalls: [[String]]
        let tree: Tree
        let repositoryTopLevel: String
        let repositoryGitDirectory: String
        let repositoryHead: String
        let output: String
    }

    /// Runs a copy of `scripts/release.sh` for version 9.9.9 in a temporary repository whose
    /// version files say 9.9.9, with stand-ins for `swift`, `xcrun` and `gh` first on PATH.
    /// The `swift` stand-in records its arguments, ends `swift test` with `swiftTestStatus`
    /// and fails every other call, so nothing is built, signed or published. No `GIT_`
    /// variable of `inherited` reaches the child processes, so that git works on the
    /// temporary repository and on nothing else.
    private func runReleaseScript(
        swiftTestStatus: Int, inherited: [String: String] = ProcessInfo.processInfo.environment
    ) throws -> ReleaseRun {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent("che-word-mcp-release-\(UUID().uuidString)")
        let repo = root.appendingPathComponent("repo")
        let stubs = root.appendingPathComponent("stubs")
        let callLog = root.appendingPathComponent("swift-calls.log")
        let treeLog = root.appendingPathComponent("tree.log")
        defer { try? files.removeItem(at: root) }
        for directory in ["scripts", "Sources/CheWordMCP", "mcpb"] {
            try files.createDirectory(at: repo.appendingPathComponent(directory), withIntermediateDirectories: true)
        }
        try files.createDirectory(at: stubs, withIntermediateDirectories: true)
        try files.copyItem(
            at: Self.repoRoot.appendingPathComponent("scripts/release.sh"),
            to: repo.appendingPathComponent("scripts/release.sh"))
        let fixture = [
            "Sources/CheWordMCP/Server.swift": "static let serverVersion = \"9.9.9\"\n",
            "mcpb/manifest.json": "{\"version\": \"9.9.9\"}\n",
            "server.json": "{\"version\": \"9.9.9\", \"packages\": [{\"version\": \"9.9.9\", "
                + "\"identifier\": \"https://example.invalid/v9.9.9/CheWordMCP\"}]}\n",
        ]
        for (path, text) in fixture {
            try text.write(to: repo.appendingPathComponent(path), atomically: true, encoding: .utf8)
        }
        // Each fact about the tree is written only when git answered the question.
        let swiftStandIn = [
            "#!/bin/bash",
            "( IFS=$'\\t'; echo \"$*\" ) >> \"$STUB_SWIFT_LOG\"",
            "if [ \"$1\" = test ]; then",
            "  { echo \"path:$3\"",
            "    top=$(git -C \"$3\" rev-parse --show-toplevel) && echo \"top:$top\"",
            "    common=$(git -C \"$3\" rev-parse --path-format=absolute --git-common-dir) && echo \"common:$common\"",
            "    head=$(git -C \"$3\" rev-parse --verify HEAD) && echo \"head:$head\"",
            "    if [ -n \"$head\" ] && ! git -C \"$3\" symbolic-ref -q HEAD >/dev/null; then echo detached; fi",
            "    if [ -f \"$3/scripts/release.sh\" ]; then echo has-script; fi",
            "  } >> \"$STUB_TREE_LOG\" 2>/dev/null",
            "  exit \"$STUB_SWIFT_TEST_STATUS\"",
            "fi",
            "exit 7",
        ].joined(separator: "\n") + "\n"
        let standIns = ["xcrun": "#!/bin/bash\nexit 0\n", "gh": "#!/bin/bash\nexit 1\n", "swift": swiftStandIn]
        for (name, text) in standIns {
            let url = stubs.appendingPathComponent(name)
            try text.write(to: url, atomically: true, encoding: .utf8)
            try files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        }
        // No GIT_ variable reaches git: GIT_DIR, GIT_WORK_TREE or GIT_INDEX_FILE would point
        // it at another repository than the temporary one.
        // The child processes get a closed list of variables, so that nothing else of the
        // inherited environment can change what bash or git do: no GIT_ variable, no BASH_ENV,
        // no exported function, no SHELLOPTS.
        var environment = inherited.filter { ["PATH", "HOME", "TMPDIR", "LANG", "DEVELOPER_DIR"].contains($0.key) }
        environment["PATH"] = stubs.path + ":" + (environment["PATH"] ?? "/usr/bin:/bin")
        environment["GIT_CONFIG_GLOBAL"] = "/dev/null"
        environment["GIT_CONFIG_NOSYSTEM"] = "1"
        environment["STUB_SWIFT_LOG"] = callLog.path
        environment["STUB_TREE_LOG"] = treeLog.path
        environment["STUB_SWIFT_TEST_STATUS"] = String(swiftTestStatus)
        environment["NOTARY_PROFILE"] = "stand-in"

        func run(_ arguments: [String]) throws -> (status: Int32, output: String) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = arguments
            process.currentDirectoryURL = repo
            process.environment = environment
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return (process.terminationStatus, String(decoding: data, as: UTF8.self))
        }
        func prepare(_ arguments: [String]) throws -> String {
            let result = try run(arguments)
            guard result.status == 0 else {
                throw FixtureFailure(description: "\(arguments.joined(separator: " ")) failed: \(result.output)")
            }
            return result.output.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        func resolved(_ path: String) -> String {
            path.isEmpty ? "" : URL(fileURLWithPath: path).resolvingSymlinksInPath().path
        }
        _ = try prepare(["git", "init", "-q"])
        // The repository git now works on must be the temporary one, before anything is added.
        let topLevel = resolved(try prepare(["git", "rev-parse", "--show-toplevel"]))
        guard topLevel == resolved(repo.path) else {
            throw FixtureFailure(description: "git works on \(topLevel), not on the temporary repository")
        }
        _ = try prepare(["git", "add", "-A"])
        _ = try prepare(["git", "-c", "user.name=test", "-c", "user.email=test@example.invalid",
                         "commit", "-q", "-m", "fixture"])
        let head = try prepare(["git", "rev-parse", "--verify", "HEAD"])
        let gitDirectory = resolved(try prepare(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"]))

        let result = try run(["bash", "scripts/release.sh", "9.9.9"])
        let calls = ((try? String(contentsOf: callLog, encoding: .utf8)) ?? "")
            .split(separator: "\n").map { $0.components(separatedBy: "\t") }
        var tree = ReleaseRun.Tree()
        for line in ((try? String(contentsOf: treeLog, encoding: .utf8)) ?? "").split(separator: "\n") {
            if line.hasPrefix("path:") { tree.path = String(line.dropFirst(5)) }
            if line.hasPrefix("top:") { tree.topLevel = resolved(String(line.dropFirst(4))) }
            if line.hasPrefix("common:") { tree.gitDirectory = resolved(String(line.dropFirst(7))) }
            if line.hasPrefix("head:") { tree.head = String(line.dropFirst(5)) }
            if line == "detached" { tree.detached = true }
            if line == "has-script" { tree.hasScript = true }
        }
        return ReleaseRun(
            status: result.status, swiftCalls: calls, tree: tree, repositoryTopLevel: topLevel,
            repositoryGitDirectory: gitDirectory, repositoryHead: head, output: result.output)
    }
}
