import XCTest
import CheMCPKit
import OOXMLSwift
@testable import CheWordMCP
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

/// #232 R4 root cause (`testOpenOfficialAutosave*FailureRollsBackSessionAndAllowsRetry`
/// flaked under `swift test --parallel`): ooxml-swift's `ZipHelper` extracts
/// and stages EVERY `.docx` this process reads or writes — via
/// `DocxReader.read`, `DocxWriter.writeData`, and
/// `DocxWriter.materializeTypedTrees` alike — into a single hardcoded,
/// process/user-wide namespace: `NSTemporaryDirectory()/che-word-mcp/<uuid>`
/// (`ZipHelper.readerNamespace`). `NSTemporaryDirectory()` explicitly
/// ignores `TMPDIR` (documented at its call site in ooxml-swift, to defeat
/// a same-uid namespace-planting attack — see `ZipHelper.swift`'s R8
/// comment), so this directory cannot be redirected per-test-process from
/// che-word-mcp's side; the namespace name is a `public static let`
/// constant, not configurable.
///
/// The two rollback tests snapshot that shared directory's listing before
/// and after a failing `open_document` call and assert no NEW entry
/// survived. That comparison is unconditionally racy against ANY other
/// process concurrently touching a real `.docx` at that moment — including
/// a SIBLING method of this very class: `swift test --parallel` schedules
/// individual XCTest methods into separate worker PROCESSES, confirmed
/// empirically (`swift test --parallel --filter DocumentProfileToolsTests`
/// alone reproduces the flake; the full 459-test suite shows the identical
/// two failures and no others). An in-process lock (`NSLock`,
/// `DispatchSemaphore`) cannot serialize across those separate processes;
/// only a real OS-level advisory file lock (`flock`) does, so that is what
/// `setUp`/`tearDown` below use — not a retry, not a loosened assertion:
/// every test in this file now genuinely cannot run concurrently with
/// another test in this file, which is what the two snapshot-diff
/// assertions actually require to be meaningful. This deliberately gives up
/// this ONE file's cross-worker parallelism for correctness; it does not
/// touch how `swift test --parallel` schedules any OTHER test file.
final class DocumentProfileToolsTests: XCTestCase {
    /// Held for the duration of every test in this class (see the type's
    /// doc comment). A fixed path under the system temp directory, shared
    /// by every worker process `swift test --parallel` spawns for this
    /// class's methods.
    private static let archiveNamespaceLockPath = FileManager.default.temporaryDirectory
        .appendingPathComponent("che-word-mcp-test-archive-namespace.lock").path
    private var archiveNamespaceLockFD: Int32 = -1

    override func setUp() async throws {
        try await super.setUp()
        let fd = open(Self.archiveNamespaceLockPath, O_CREAT | O_RDWR, 0o600)
        precondition(fd >= 0, "could not open the archive-namespace test lock file at \(Self.archiveNamespaceLockPath)")
        // Blocks (does not spin or poll) until any other process's hold on
        // this same lock file releases — i.e., until the previously
        // running test in this class finishes its tearDown. Retries on
        // EINTR (Codex R4 finding): flock's return value was previously
        // ignored, so a signal-interrupted acquisition would silently
        // continue WITHOUT the lock, defeating the whole fix without any
        // visible failure. Any other failure closes the descriptor and
        // throws, rather than letting the test run unprotected.
        while true {
            if flock(fd, LOCK_EX) == 0 { break }
            if errno == EINTR { continue }
            let reason = String(cString: strerror(errno))
            close(fd)
            struct LockAcquisitionFailed: Error, CustomStringConvertible {
                let description: String
            }
            throw LockAcquisitionFailed(description: "could not acquire the archive-namespace test lock (\(reason)) — refusing to run unprotected against sibling tests")
        }
        archiveNamespaceLockFD = fd
    }

    override func tearDown() async throws {
        if archiveNamespaceLockFD >= 0 {
            flock(archiveNamespaceLockFD, LOCK_UN)
            close(archiveNamespaceLockFD)
            archiveNamespaceLockFD = -1
        }
        try await super.tearDown()
    }

    /// Deterministic, in-process demonstration of the root cause above —
    /// not timing-dependent like the empirical `--parallel` reproduction
    /// (see #232 R4 report for those runs' output). Shows that a
    /// before/after diff of the shared archive namespace can be non-empty
    /// purely because of an entry no che-word-mcp document-open/save
    /// operation ever created (the entry below is created directly by this
    /// test method, standing in for a concurrently-running sibling test).
    ///
    /// This test DOES run under the class's setUp/tearDown lock like every
    /// other method here (Codex R4: an earlier version of this comment
    /// incorrectly said it did not) — but its proof does not DEPEND on that
    /// lock: it demonstrates the snapshot-diff technique's flaw using only
    /// its own single-threaded before/after pair, so it would demonstrate
    /// the same thing even without the class lock. It documents *why* the
    /// real fix (the lock, plus the two tests below reading a specific
    /// archive path off `debugEventLogForTesting()` instead of diffing this
    /// namespace) was needed — it does not itself exercise that fix.
    func testSharedArchiveNamespaceSnapshotDiffIsFooledByAnUnrelatedConcurrentEntry() throws {
        let namespace = FileManager.default.temporaryDirectory.appendingPathComponent(ZipHelper.readerNamespace)
        try FileManager.default.createDirectory(at: namespace, withIntermediateDirectories: true)
        let before = Set(try FileManager.default.contentsOfDirectory(atPath: namespace.path))

        // Stands in for a sibling test's transient archive tempDir — in a
        // real race it would be created and gone within another test's own
        // operation; held here just long enough to land in the "after"
        // snapshot, which is what makes the demonstration deterministic
        // instead of dependent on real inter-process timing.
        let unrelated = namespace.appendingPathComponent("unrelated-sibling-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: unrelated, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: unrelated) }

        let after = Set(try FileManager.default.contentsOfDirectory(atPath: namespace.path))
        let apparentLeak = after.subtracting(before)

        // `contains`, not exact equality: this class's own setUp/tearDown
        // lock only serializes THIS file's methods against each other, not
        // against every other test file in the suite that also touches a
        // real .docx — so under `swift test --parallel` across the WHOLE
        // suite, `apparentLeak` may legitimately contain MORE than just
        // `unrelated` too. Either way proves the same point: a bare diff of
        // this shared namespace cannot attribute an entry to any one test.
        XCTAssertTrue(apparentLeak.contains(unrelated.lastPathComponent),
                       "an entry no che-word-mcp document-open/save operation ever created shows up as an apparent leak in a bare before/after diff of the shared namespace: \(apparentLeak)")
    }

    private func directory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("profile-mcp-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    private func template(in dir: URL, theme: String? = nil) throws -> URL {
        let source = dir.appendingPathComponent("template-parts")
        let w = "http://schemas.openxmlformats.org/wordprocessingml/2006/main"
        var parts = [
            "word/styles.xml": "<w:styles xmlns:w=\"\(w)\"><w:docDefaults><w:rPrDefault><w:rPr><w:sz w:val=\"24\"/></w:rPr></w:rPrDefault><w:pPrDefault><w:pPr/></w:pPrDefault></w:docDefaults><w:style w:type=\"paragraph\" w:default=\"1\" w:styleId=\"Normal\"><w:name w:val=\"Normal\"/></w:style></w:styles>",
            "word/document.xml": "<w:document xmlns:w=\"\(w)\"><w:body><w:sectPr><w:pgSz w:w=\"11906\" w:h=\"16838\"/><w:pgMar w:top=\"1440\" w:right=\"1800\" w:bottom=\"1440\" w:left=\"1800\" w:header=\"720\" w:footer=\"720\" w:gutter=\"0\"/></w:sectPr></w:body></w:document>"
        ]
        parts["word/theme/theme1.xml"] = theme
        // ooxml-swift 3.11.0 起 importOfficial 依 relationship 找 styles／theme（PsychQuant/macdoc#213），
        // 合成範本必須帶 document.xml.rels；真實的 Word 範本本來就有。
        let relType = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
        var rels = "<Relationship Id=\"rId1\" Type=\"\(relType)/styles\" Target=\"styles.xml\"/>"
        if theme != nil {
            rels += "<Relationship Id=\"rId2\" Type=\"\(relType)/theme\" Target=\"theme/theme1.xml\"/>"
        }
        parts["word/_rels/document.xml.rels"] = "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\">\(rels)</Relationships>"
        for (path, xml) in parts {
            let file = source.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(xml.utf8).write(to: file)
        }
        let url = dir.appendingPathComponent("Normal.dotm")
        try ZipHelper.zipToData(source).write(to: url)
        return url
    }

    private func source(in dir: URL) throws -> URL {
        let url = dir.appendingPathComponent("source.docx")
        var doc = WordDocument.emptyAuthoringDocument()
        try doc.apply(operations: [.appendParagraph(in: nil, paragraph: ParagraphPayload(text: "既有內容", paraId: "P1"))])
        try doc.writeAuthoringPackage(to: url)
        return url
    }

    private func text(_ result: CallTool.Result) -> String {
        result.content.compactMap { if case .text(let value, _, _) = $0 { return value }; return nil }.joined()
    }

    private var profileTheme: String {
        """
        <a:theme xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" name="Imported">
        <a:themeElements><a:clrScheme name="Imported"><a:accent1><a:srgbClr val="112233"/></a:accent1></a:clrScheme>
        <a:fontScheme name="Imported"><a:majorFont><a:latin typeface="Imported Major"/><a:ea typeface=""/><a:cs typeface=""/></a:majorFont>
        <a:minorFont><a:latin typeface="Imported Minor"/><a:ea typeface=""/><a:cs typeface=""/></a:minorFont></a:fontScheme></a:themeElements></a:theme>
        """
    }

    func testOfficialThemeIsVisibleImmediatelyWithAndWithoutSourceTheme() async throws {
        for sourceHasTheme in [false, true] {
            let dir = try directory(), config = dir.appendingPathComponent("config.json"), original = try source(in: dir)
            if sourceHasTheme {
                let expanded = try ZipHelper.unzip(original)
                defer { ZipHelper.cleanup(expanded) }
                let theme = expanded.appendingPathComponent("word/theme/theme1.xml")
                try FileManager.default.createDirectory(at: theme.deletingLastPathComponent(), withIntermediateDirectories: true)
                try profileTheme.replacingOccurrences(of: "Imported", with: "Old Source").write(to: theme, atomically: true, encoding: .utf8)
                try ZipHelper.zipToData(expanded).write(to: original)
            }
            try DocumentProfileStore(configURL: config).importOfficial(from: template(in: dir, theme: profileTheme))
            let server = await WordMCPServer(documentConfigURL: config)
            addTeardownBlock { _ = await server.invokeToolForTesting(name: "close_document", arguments: ["doc_id": .string("doc"), "discard_changes": .bool(true)]) }
            let opened = await server.invokeToolForTesting(name: "open_document", arguments: ["doc_id": .string("doc"), "path": .string(original.path), "profile": .string("official")])
            XCTAssertFalse(opened.isError == true, text(opened))
            let shown = await server.invokeToolForTesting(name: "get_theme", arguments: ["doc_id": .string("doc")])
            XCTAssertTrue(text(shown).contains("Imported Minor"), text(shown))
            XCTAssertTrue(text(shown).contains("DFKai-SB"), text(shown))
            XCTAssertFalse(text(shown).contains("Old Source"), text(shown))
            let saved = await server.invokeToolForTesting(name: "save_document", arguments: ["doc_id": .string("doc")])
            XCTAssertFalse(saved.isError == true, text(saved))
            let theme = String(decoding: try XCTUnwrap(RawPartChannel.readAllParts(from: original)["word/theme/theme1.xml"]), as: UTF8.self)
            XCTAssertTrue(theme.contains("Imported Minor"))
            XCTAssertTrue(theme.contains("DFKai-SB"))
        }
    }

    func testOfficialThemeToolsPersistLatestFontsColorsAndRawExtensions() async throws {
        let dir = try directory(), config = dir.appendingPathComponent("config.json"), original = try source(in: dir)
        try DocumentProfileStore(configURL: config).importOfficial(from: template(in: dir, theme: profileTheme))
        let server = await WordMCPServer(documentConfigURL: config)
        addTeardownBlock { _ = await server.invokeToolForTesting(name: "close_document", arguments: ["doc_id": .string("doc"), "discard_changes": .bool(true)]) }
        let opened = await server.invokeToolForTesting(name: "open_document", arguments: ["doc_id": .string("doc"), "path": .string(original.path), "profile": .string("official")])
        XCTAssertFalse(opened.isError == true, text(opened))

        // Each setter starts from the latest effective theme, including a
        // profile that has never yet been written into the source archive.
        for (tool, changes) in [
            ("update_theme_fonts", ["minor": Value.object(["latin": .string("Caller Minor")])]),
            ("update_theme_color", ["slot": Value.string("accent1"), "hex": .string("abcdef")])
        ] {
            let result = await server.invokeToolForTesting(name: tool, arguments: changes.merging(["doc_id": .string("doc")]) { a, _ in a })
            XCTAssertFalse(result.isError == true, text(result))
        }
        let shown = await server.invokeToolForTesting(name: "get_theme", arguments: ["doc_id": .string("doc")])
        XCTAssertTrue(text(shown).contains("Caller Minor"), text(shown))
        XCTAssertTrue(text(shown).contains("ABCDEF"), text(shown))
        XCTAssertTrue(text(shown).contains("Imported Major"), text(shown))
        let saved = await server.invokeToolForTesting(name: "save_document", arguments: ["doc_id": .string("doc")])
        XCTAssertFalse(saved.isError == true, text(saved))
        let first = String(decoding: try XCTUnwrap(RawPartChannel.readAllParts(from: original)["word/theme/theme1.xml"]), as: UTF8.self)
        XCTAssertTrue(first.contains("Caller Minor"))
        XCTAssertTrue(first.contains("ABCDEF"))

        // An explicit full theme may contain unsupported-by-snapshot extension
        // markup. Later partial edits must preserve it without sanitization.
        let raw = profileTheme.replacingOccurrences(of: "Imported Minor", with: "Raw Minor")
            .replacingOccurrences(of: "</a:theme>", with: "<x:custom xmlns:x=\"urn:caller-theme\" value=\"retain-me\"/></a:theme>")
        let replaced = await server.invokeToolForTesting(name: "set_theme", arguments: ["doc_id": .string("doc"), "full_xml": .string(raw)])
        XCTAssertFalse(replaced.isError == true, text(replaced))
        let replacementShown = await server.invokeToolForTesting(name: "get_theme", arguments: ["doc_id": .string("doc")])
        XCTAssertTrue(text(replacementShown).contains("Raw Minor"), text(replacementShown))
        let updated = await server.invokeToolForTesting(name: "update_theme_fonts", arguments: ["doc_id": .string("doc"), "major": .object(["latin": .string("Final Major")])])
        XCTAssertFalse(updated.isError == true, text(updated))
        let secondSave = await server.invokeToolForTesting(name: "save_document", arguments: ["doc_id": .string("doc")])
        XCTAssertFalse(secondSave.isError == true, text(secondSave))
        let ordinary = try XCTUnwrap(RawPartChannel.readAllParts(from: original)["word/theme/theme1.xml"])
        let ordinaryXML = String(decoding: ordinary, as: UTF8.self)
        XCTAssertTrue(ordinaryXML.contains("retain-me"))
        XCTAssertTrue(ordinaryXML.contains("Final Major"))
        XCTAssertTrue(ordinaryXML.contains("Raw Minor"))
        let authoring = dir.appendingPathComponent("authoring.docx")
        let currentDocument = await server.documentForTesting("doc")
        try XCTUnwrap(currentDocument).writeAuthoringPackage(to: authoring)
        XCTAssertEqual(try RawPartChannel.readAllParts(from: authoring)["word/theme/theme1.xml"], ordinary)
        _ = await server.invokeToolForTesting(name: "close_document", arguments: ["doc_id": .string("doc"), "discard_changes": .bool(true)])
        let reopened = await server.invokeToolForTesting(name: "open_document", arguments: ["doc_id": .string("doc"), "path": .string(original.path)])
        XCTAssertFalse(reopened.isError == true, text(reopened))
        let afterReopen = await server.invokeToolForTesting(name: "get_theme", arguments: ["doc_id": .string("doc")])
        XCTAssertTrue(text(afterReopen).contains("Final Major"), text(afterReopen))
        XCTAssertTrue(text(afterReopen).contains("Raw Minor"), text(afterReopen))
    }

    func testCreateUsesConfiguredOfficialAndExplicitInherit() async throws {
        let dir = try directory(), config = dir.appendingPathComponent("config.json")
        let store = DocumentProfileStore(configURL: config)
        try store.importOfficial(from: template(in: dir))
        try store.setDefaultProfile(.official)
        let server = await WordMCPServer(documentConfigURL: config)
        for (id, profile) in [("default", nil as Value?), ("override", .string("inherit"))] {
            var args: [String: Value] = ["doc_id": .string(id)]
            args["profile"] = profile
            let created = await server.invokeToolForTesting(name: "create_document", arguments: args)
            XCTAssertFalse(created.isError == true, text(created))
            let dirty = await server.isDocumentDirtyForTesting(id)
            XCTAssertEqual(dirty, id == "default")
            let output = dir.appendingPathComponent("\(id).docx")
            let saved = await server.invokeToolForTesting(name: "save_document", arguments: ["doc_id": .string(id), "path": .string(output.path)])
            XCTAssertFalse(saved.isError == true, text(saved))
            let styles = String(decoding: try XCTUnwrap(RawPartChannel.readAllParts(from: output)["word/styles.xml"]), as: UTF8.self)
            XCTAssertEqual(styles.contains("DFKai-SB"), id == "default")
            if id == "override" { XCTAssertFalse(styles.contains("Calibri")) }
        }
    }

    func testOfficialScriptPreservesCarriedExternalHyperlinkRelationship() async throws {
        let dir = try directory(), config = dir.appendingPathComponent("config.json")
        try DocumentProfileStore(configURL: config).importOfficial(from: template(in: dir))
        let w = "http://schemas.openxmlformats.org/wordprocessingml/2006/main"
        let r = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
        var doc = WordDocument.emptyAuthoringDocument()
        try doc.apply(operations: [
            .carryPart(partPath: "word/document.xml", xml: "<w:document xmlns:w=\"\(w)\" xmlns:r=\"\(r)\"><w:body><w:p><w:hyperlink r:id=\"rIdLink\"><w:r><w:t>既有連結</w:t></w:r></w:hyperlink></w:p><w:sectPr/></w:body></w:document>"),
            .carryPart(partPath: "word/_rels/document.xml.rels", xml: "<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rIdLink\" Type=\"\(r)/hyperlink\" Target=\"https://example.com/keep\" TargetMode=\"External\"/></Relationships>")
        ])
        let script = dir.appendingPathComponent("carried.mdocx.swift")
        try ScriptExporter.exportSwift(log: doc.operationLog).write(to: script, atomically: true, encoding: .utf8)
        let server = await WordMCPServer(documentConfigURL: config)
        let output = dir.appendingPathComponent("profiled.docx")
        let result = await server.invokeToolForTesting(name: "execute_script", arguments: [
            "script_path": .string(script.path), "output_path": .string(output.path), "profile": .string("official")])
        XCTAssertFalse(result.isError == true, text(result))
        let parts = try RawPartChannel.readAllParts(from: output)
        let rels = try XMLDocument(data: XCTUnwrap(parts["word/_rels/document.xml.rels"]))
        let matches = try rels.nodes(forXPath: "//*[local-name()='Relationship' and @Id='rIdLink']")
        XCTAssertEqual(matches.count, 1)
        let link = try XCTUnwrap(matches.first as? XMLElement)
        XCTAssertEqual(link.attribute(forName: "Target")?.stringValue, "https://example.com/keep")
        XCTAssertEqual(link.attribute(forName: "TargetMode")?.stringValue, "External")
        var reopened = try DocxReader.read(from: output)
        defer { reopened.close() }
        XCTAssertTrue(reopened.getText().contains("既有連結"))
    }

    func testBadProfileArgumentsFailBeforeSessionRegistrationOrOutput() async throws {
        let dir = try directory(), config = dir.appendingPathComponent("config.json"), original = try source(in: dir)
        let server = await WordMCPServer(documentConfigURL: config)
        let script = dir.appendingPathComponent("source.mdocx.swift"), output = dir.appendingPathComponent("output.docx")
        _ = try scriptPipelineExport(sourcePath: original.path, outputPath: script.path)
        let sentinel = Data("existing output".utf8)
        try sentinel.write(to: output)
        for profile in [Value.null, .bool(true), .int(1), .array([]), .object([:]), .string("unknown")] {
            for tool in ["create_document", "open_document", "execute_script"] {
                let result = await server.invokeToolForTesting(name: tool, arguments: [
                    "doc_id": .string("failed"), "path": .string(original.path), "profile": profile,
                    "script_path": .string(script.path), "output_path": .string(output.path), "overwrite": .bool(true)])
                XCTAssertTrue(result.isError == true, "\(tool): \(text(result))")
                XCTAssertTrue(text(result).contains("profile"))
                XCTAssertEqual(try Data(contentsOf: output), sentinel)
            }
        }
        let created = await server.invokeToolForTesting(name: "create_document", arguments: ["doc_id": .string("failed"), "profile": .string("inherit")])
        XCTAssertFalse(created.isError == true, "failed calls must not reserve doc_id: \(text(created))")
    }

    func testMissingOrCorruptProfileDoesNotRegisterSessions() async throws {
        let dir = try directory(), config = dir.appendingPathComponent("config.json"), original = try source(in: dir)
        try Data(#"{"document":{"defaultProfile":"official","officialSnapshot":"missing.json"}}"#.utf8).write(to: config)
        let server = await WordMCPServer(documentConfigURL: config)
        for tool in ["create_document", "open_document"] {
            let result = await server.invokeToolForTesting(name: tool, arguments: ["doc_id": .string(tool), "path": .string(original.path), "profile": .string("official")])
            XCTAssertTrue(result.isError == true, text(result))
            let inherited = await server.invokeToolForTesting(name: tool, arguments: ["doc_id": .string(tool), "path": .string(original.path), "profile": .string("inherit")])
            XCTAssertFalse(inherited.isError == true, text(inherited))
        }
        try Data("broken configuration".utf8).write(to: config)
        let created = await server.invokeToolForTesting(name: "create_document", arguments: ["doc_id": .string("bad-default")])
        XCTAssertTrue(created.isError == true, text(created))
        let retry = await server.invokeToolForTesting(name: "create_document", arguments: ["doc_id": .string("bad-default"), "profile": .string("inherit")])
        XCTAssertFalse(retry.isError == true, text(retry))
    }

    func testOpenNoProfileOrInheritDoesNotReadConfigMarkDirtyOrAutosave() async throws {
        let dir = try directory(), config = dir.appendingPathComponent("config.json"), original = try source(in: dir)
        let before = try Data(contentsOf: original)
        try Data("broken configuration".utf8).write(to: config)
        let server = await WordMCPServer(documentConfigURL: config)
        for (id, profile) in [("absent", nil as Value?), ("inherit", .string("inherit"))] {
            var args: [String: Value] = ["doc_id": .string(id), "path": .string(original.path), "autosave": .bool(true)]
            args["profile"] = profile
            let result = await server.invokeToolForTesting(name: "open_document", arguments: args)
            XCTAssertFalse(result.isError == true, text(result))
            let dirty = await server.isDocumentDirtyForTesting(id)
            XCTAssertFalse(dirty)
            XCTAssertEqual(try Data(contentsOf: original), before)
            XCTAssertFalse(FileManager.default.fileExists(atPath: original.path + ".autosave.docx"))
        }
    }

    func testOpenOfficialMarksDirtyAndHonorsAutosaveAfterSuccessfulApplication() async throws {
        let dir = try directory(), config = dir.appendingPathComponent("config.json"), original = try source(in: dir)
        try DocumentProfileStore(configURL: config).importOfficial(from: template(in: dir))
        let before = try Data(contentsOf: original)
        let server = await WordMCPServer(documentConfigURL: config)
        let opened = await server.invokeToolForTesting(name: "open_document", arguments: ["doc_id": .string("official"), "path": .string(original.path), "profile": .string("official")])
        XCTAssertFalse(opened.isError == true, text(opened))
        let dirty = await server.isDocumentDirtyForTesting("official")
        XCTAssertTrue(dirty)
        XCTAssertEqual(try Data(contentsOf: original), before)
        let saved = await server.invokeToolForTesting(name: "save_document", arguments: ["doc_id": .string("official")])
        XCTAssertFalse(saved.isError == true, text(saved))
        let styles = String(decoding: try XCTUnwrap(RawPartChannel.readAllParts(from: original)["word/styles.xml"]), as: UTF8.self)
        XCTAssertTrue(styles.contains("DFKai-SB"))
        let second = dir.appendingPathComponent("autosave.docx")
        try before.write(to: second)
        let autosaved = await server.invokeToolForTesting(name: "open_document", arguments: ["doc_id": .string("auto"), "path": .string(second.path), "profile": .string("official"), "autosave": .bool(true)])
        XCTAssertFalse(autosaved.isError == true, text(autosaved))
        let autoStyles = String(decoding: try XCTUnwrap(RawPartChannel.readAllParts(from: second)["word/styles.xml"]), as: UTF8.self)
        XCTAssertTrue(autoStyles.contains("DFKai-SB"))
    }

    func testOpenOfficialAutosaveWordLockFailureRollsBackSessionAndAllowsRetry() async throws {
        try await assertOpenAutosaveFailureRollsBack(useWordLock: true)
    }

    func testOpenOfficialAutosaveWriteFailureRollsBackSessionAndAllowsRetry() async throws {
        try await assertOpenAutosaveFailureRollsBack(useWordLock: false)
    }

    private func assertOpenAutosaveFailureRollsBack(useWordLock: Bool) async throws {
        let dir = try directory(), config = dir.appendingPathComponent("config.json")
        let documents = dir.appendingPathComponent("documents")
        try FileManager.default.createDirectory(at: documents, withIntermediateDirectories: true)
        let original = try source(in: documents), before = try Data(contentsOf: original)
        try DocumentProfileStore(configURL: config).importOfficial(from: template(in: dir))
        // #232 R4: forceDebugLogging so the "retry" open's specific archive
        // path can be read back from debugEventLogForTesting() below — a
        // deterministic, single-path existence check replacing the old
        // "diff ooxml-swift's shared che-word-mcp temp namespace" technique,
        // which was racy against any other concurrently-running process
        // touching a real .docx (see this file's top-level doc comment).
        let server = await WordMCPServer(forceDebugLogging: true, documentConfigURL: config)
        addTeardownBlock {
            for id in ["kept", "retry"] {
                _ = await server.invokeToolForTesting(name: "close_document", arguments: ["doc_id": .string(id), "discard_changes": .bool(true)])
            }
        }
        // Keep an unrelated session open so rollback cannot clear all sessions.
        let kept = await server.invokeToolForTesting(name: "open_document", arguments: [
            "doc_id": .string("kept"), "path": .string(original.path)])
        XCTAssertFalse(kept.isError == true, text(kept))
        let modified = await server.invokeToolForTesting(name: "insert_paragraph", arguments: [
            "doc_id": .string("kept"), "text": .string("保留這個 session 的未存修改")])
        XCTAssertFalse(modified.isError == true, text(modified))
        let keptDocument = await server.documentForTesting("kept")
        let keptArchive = try XCTUnwrap(keptDocument?.archiveTempDir)
        let lock = WordLock.lockFileURL(for: original)
        if useWordLock {
            try Data("Word lock".utf8).write(to: lock)
        } else {
            // A real filesystem write failure, after successful read/application.
            // Only this test-owned directory is made read-only.
            try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: documents.path)
        }
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: documents.path) }

        let args: [String: Value] = ["doc_id": .string("retry"), "path": .string(original.path),
                                    "profile": .string("official"), "autosave": .bool(true)]
        let failed = await server.invokeToolForTesting(name: "open_document", arguments: args)
        XCTAssertTrue(failed.isError == true, text(failed))
        let failedDocument = await server.documentForTesting("retry")
        XCTAssertTrue(failedDocument == nil, "a failed open must not register a session")
        let failedDirty = await server.isDocumentDirtyForTesting("retry")
        XCTAssertFalse(failedDirty)
        XCTAssertEqual(try Data(contentsOf: original), before)

        // The failed "retry" open's own archive, and only that one path —
        // not a diff of the whole shared namespace — must be gone.
        let retryArchiveEvents = await server.debugEventLogForTesting().filter {
            $0.event == "openDocument.archiveExtracted" && $0.keyValues.contains { $0.0 == "doc_id" && $0.1 == "retry" }
        }
        XCTAssertEqual(retryArchiveEvents.count, 1, "expected exactly one archive-extracted event for the failed retry open")
        let retryArchivePath = try XCTUnwrap(retryArchiveEvents.first?.keyValues.first { $0.0 == "archive_temp_dir" }?.1)
        XCTAssertNotEqual(retryArchivePath, "nil", "the retry open must have successfully extracted an archive before the later failure")
        XCTAssertFalse(FileManager.default.fileExists(atPath: retryArchivePath),
                        "a failed open must release its own extracted archive")
        XCTAssertFalse(try FileManager.default.contentsOfDirectory(atPath: documents.path).contains { $0.contains(".tmp.") || $0.contains(".autosave.") })

        // A duplicate-id refusal must not dispose of the pre-existing session.
        var duplicateArgs = args
        duplicateArgs["doc_id"] = .string("kept")
        let duplicate = await server.invokeToolForTesting(name: "open_document", arguments: duplicateArgs)
        XCTAssertTrue(duplicate.isError == true, text(duplicate))
        let keptAfter = await server.documentForTesting("kept")
        XCTAssertEqual(keptAfter, keptDocument)
        let keptDirty = await server.isDocumentDirtyForTesting("kept")
        XCTAssertTrue(keptDirty)
        XCTAssertTrue(FileManager.default.fileExists(atPath: keptArchive.path))

        if useWordLock { try FileManager.default.removeItem(at: lock) }
        else { try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: documents.path) }
        let retried = await server.invokeToolForTesting(name: "open_document", arguments: args)
        XCTAssertFalse(retried.isError == true, text(retried))
        if retried.isError != true {
            let styles = String(decoding: try XCTUnwrap(RawPartChannel.readAllParts(from: original)["word/styles.xml"]), as: UTF8.self)
            XCTAssertTrue(styles.contains("DFKai-SB"), "retry must perform the requested official autosave")
        }
        let retryDirty = await server.isDocumentDirtyForTesting("retry")
        XCTAssertFalse(retryDirty, "successful autosave should clear dirty state")
    }

    func testExecuteIgnoresDefaultAndAppliesBeforeVerificationAndPublication() async throws {
        let dir = try directory(), config = dir.appendingPathComponent("config.json"), original = try source(in: dir)
        let store = DocumentProfileStore(configURL: config)
        try store.importOfficial(from: template(in: dir))
        try store.setDefaultProfile(.official)
        let server = await WordMCPServer(documentConfigURL: config)
        let script = dir.appendingPathComponent("source.mdocx.swift"), output = dir.appendingPathComponent("output.docx")
        _ = try scriptPipelineExport(sourcePath: original.path, outputPath: script.path)
        var args: [String: Value] = ["script_path": .string(script.path), "output_path": .string(output.path), "verify_byte_equal_against": .string(original.path), "overwrite": .bool(true)]
        let unchanged = await server.invokeToolForTesting(name: "execute_script", arguments: args)
        XCTAssertFalse(unchanged.isError == true, text(unchanged))
        let before = try Data(contentsOf: output)
        args["profile"] = .string("official")
        let rejected = await server.invokeToolForTesting(name: "execute_script", arguments: args)
        XCTAssertTrue(rejected.isError == true, text(rejected))
        // #182: a failing verdict's body is now the structured JSON payload
        // (verified:false / broken_parts), not "驗證失敗" prose.
        XCTAssertTrue(text(rejected).contains("\"verified\":false"), text(rejected))
        XCTAssertEqual(try Data(contentsOf: output), before)
        args.removeValue(forKey: "verify_byte_equal_against")
        let applied = await server.invokeToolForTesting(name: "execute_script", arguments: args)
        XCTAssertFalse(applied.isError == true, text(applied))
        let expected = dir.appendingPathComponent("direct.docx")
        _ = try scriptPipelineExecute(scriptPath: script.path, outputPath: expected.path, formattingProfile: store.resolve(explicit: .official, context: .existingDocument))
        XCTAssertEqual(try RawPartChannel.readAllParts(from: output), try RawPartChannel.readAllParts(from: expected))
        try Data("broken configuration".utf8).write(to: config)
        args.removeValue(forKey: "profile")
        args["verify_byte_equal_against"] = .string(original.path)
        let ignored = await server.invokeToolForTesting(name: "execute_script", arguments: args)
        XCTAssertFalse(ignored.isError == true, text(ignored))
    }
}
