import XCTest
import CheMCPKit
import OOXMLSwift
@testable import CheWordMCP

/// PsychQuant/che-word-mcp#359: `add_person` and `update_web_settings` wrote a
/// new part into the package without an Override and a relationship, so Word
/// did not see it. The checks read the saved package, not the readback tools.
final class Issue359PartRegistrationTests: XCTestCase {

    private func textOf(_ r: CallTool.Result) -> String {
        r.content.compactMap { item -> String? in
            if case let .text(t, _, _) = item { return t } else { return nil }
        }.joined(separator: "\n")
    }

    private struct Package {
        var types: String
        var rels: String
        var part: String?
    }

    private func package(at url: URL, part: String) throws -> Package {
        let dir = try ZipHelper.unzip(url)
        defer { ZipHelper.cleanup(dir) }
        func read(_ path: String) throws -> String {
            try String(contentsOf: dir.appendingPathComponent(path), encoding: .utf8)
        }
        return Package(
            types: try read("[Content_Types].xml"),
            rels: try read("word/_rels/document.xml.rels"),
            part: try? read(part))
    }

    /// Opens a one-paragraph file, runs the calls, saves, and returns the
    /// package before and after.
    private func run(
        _ calls: [(String, [String: Value])], part: String
    ) async throws -> (before: Package, after: Package) {
        var doc = WordDocument()
        doc.appendParagraph(Paragraph(text: "Body"))
        let base = NSTemporaryDirectory() + "issue359_\(UUID().uuidString)"
        let source = URL(fileURLWithPath: base + ".docx")
        let saved = URL(fileURLWithPath: base + "_out.docx")
        try DocxWriter.write(doc, to: source)
        defer {
            try? FileManager.default.removeItem(at: source)
            try? FileManager.default.removeItem(at: saved)
        }
        let server = await WordMCPServer()
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(source.path), "doc_id": .string("d")])
        for (name, arguments) in calls {
            let result = await server.invokeToolForTesting(
                name: name, arguments: arguments.merging(["doc_id": .string("d")]) { a, _ in a })
            XCTAssertNotEqual(result.isError, true, textOf(result))
        }
        let save = await server.invokeToolForTesting(
            name: "save_document", arguments: ["doc_id": .string("d"), "path": .string(saved.path)])
        XCTAssertNotEqual(save.isError, true, textOf(save))
        return (try package(at: source, part: part), try package(at: saved, part: part))
    }

    private func assertRegistered(
        _ result: (before: Package, after: Package), override: String, relationship: String,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertNil(result.before.part, file: file, line: line)
        XCTAssertNotNil(result.after.part, file: file, line: line)
        // Exactly one new element; every other byte is the source's.
        XCTAssertEqual(result.after.types.components(separatedBy: override).count, 2, file: file, line: line)
        XCTAssertEqual(result.after.types.replacingOccurrences(of: override, with: ""), result.before.types, file: file, line: line)
        XCTAssertEqual(result.after.rels.components(separatedBy: relationship).count, 2, file: file, line: line)
        XCTAssertEqual(result.after.rels.replacingOccurrences(of: relationship, with: ""), result.before.rels, file: file, line: line)
    }

    private let peopleOverride = #"<Override PartName="/word/people.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.people+xml"/>"#
    private let peopleRelationship = #"<Relationship Id="rIdPeople" Type="http://schemas.microsoft.com/office/2011/relationships/people" Target="people.xml"/>"#

    func testAddPersonRegistersThePeoplePartOnce() async throws {
        let result = try await run([
            ("add_person", ["display_name": .string("Reviewer A")]),
            ("add_person", ["display_name": .string("Reviewer B")]),
        ], part: "word/people.xml")
        assertRegistered(result, override: peopleOverride, relationship: peopleRelationship)
    }

    func testUpdateWebSettingsRegistersThePartAndKeepsSchemaOrder() async throws {
        let result = try await run([
            ("update_web_settings", ["allow_png": .bool(true)]),
            ("update_web_settings", ["optimize_for_browser": .bool(true)]),
        ], part: "word/webSettings.xml")
        assertRegistered(
            result,
            override: #"<Override PartName="/word/webSettings.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.webSettings+xml"/>"#,
            relationship: #"<Relationship Id="rIdWebSettings" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/webSettings" Target="webSettings.xml"/>"#)
        XCTAssertEqual(result.after.part?.contains("<w:optimizeForBrowser/><w:allowPNG/></w:webSettings>"), true)
    }

    /// The registration survives a save in which ooxml-swift rewrites the two
    /// files for a part of its own.
    func testRegistrationSurvivesARewriteOfThePackageFiles() async throws {
        let result = try await run([
            ("add_person", ["display_name": .string("Reviewer A")]),
            ("add_header", ["text": .string("Header")]),
        ], part: "word/people.xml")
        for element in ["/word/people.xml", "/word/header1.xml"] {
            XCTAssertTrue(result.after.types.contains(element), result.after.types)
        }
        XCTAssertTrue(result.after.rels.contains("people.xml"), result.after.rels)
        XCTAssertTrue(result.after.rels.contains("header1.xml"), result.after.rels)
    }

    /// A name is an XML attribute value: now that Word reads the part, an
    /// unescaped `&` would make the file unreadable.
    func testPersonNameIsEscapedAndFoundAgain() async throws {
        let name = #"A & "B" <C>"#
        let added = try await run([("add_person", ["display_name": .string(name)])], part: "word/people.xml")
        let part = try XCTUnwrap(added.after.part)
        let tree = try XmlTreeReader.parse(Data(part.utf8))
        let authors = tree.root.children.compactMap { $0.attributeValue(prefix: "w15", localName: "author") }
        XCTAssertEqual(authors, [name])

        let renamed = try await run([
            ("add_person", ["display_name": .string(name)]),
            ("update_person", ["person_id": .string(name), "display_name": .string("$1 D & E")]),
        ], part: "word/people.xml")
        XCTAssertEqual(renamed.after.part?.contains(#"w15:author="$1 D &amp; E""#), true, renamed.after.part ?? "")

        let deleted = try await run([
            ("add_person", ["display_name": .string(name)]),
            ("delete_person", ["person_id": .string(name)]),
        ], part: "word/people.xml")
        XCTAssertEqual(deleted.after.part?.contains("<w15:person "), false, deleted.after.part ?? "")
    }

    // MARK: - The two files as other programs write them

    private let registration = ArchivePartRegistration.known["word/people.xml"]!

    func testSelfClosingAndPrefixedRoots() throws {
        let rels = try registration.relsWithRelationship(
            #"<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"/>"#)
        XCTAssertEqual(
            rels, #"<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">"#
                + peopleRelationship + "</Relationships>")
        let types = try registration.typesWithOverride(
            #"<ct:Types xmlns:ct="http://schemas.openxmlformats.org/package/2006/content-types"></ct:Types>"#)
        XCTAssertEqual(types?.contains("<ct:Override PartName=\"/word/people.xml\""), true, types ?? "nil")
    }

    func testDeclaredPartIsLeftAlone() throws {
        let rels = #"<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id='rId9' Type='http://schemas.microsoft.com/office/2011/relationships/people' Target='/word/people.xml'/></Relationships>"#
        XCTAssertNil(try registration.relsWithRelationship(rels))
        let types = #"<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Override PartName='/word/People.xml' ContentType='x/y'/></Types>"#
        XCTAssertNil(try registration.typesWithOverride(types))
    }

    func testTakenIdGetsASuffixAndAnotherLocationIsRefused() throws {
        let taken = #"<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rIdPeople" Type="t" Target="other.xml"/></Relationships>"#
        XCTAssertEqual(try registration.relsWithRelationship(taken)?.contains(#"Id="rIdPeople2""#), true)
        let elsewhere = taken.replacingOccurrences(of: "\"t\"", with: "\"\(registration.relationshipType)\"")
        XCTAssertThrowsError(try registration.relsWithRelationship(elsewhere))
    }
}
