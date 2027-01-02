import XCTest
import CheMCPKit
import OOXMLSwift
@testable import CheWordMCP

/// che-word-mcp#321 — the Direct Mode lists are derived from the tool schemas, which say
/// what a tool accepts and not what its handler does. These tests call the handlers:
/// every Direct Mode tool answers with `source_path` alone and leaves that file as it was,
/// and `list_custom_xml_parts`, a stub before, reports the custom XML parts of a document.
final class Issue321DirectModeHandlerTests: XCTestCase {

    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("Issue321-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
    }

    private func text(_ r: CallTool.Result) -> String {
        guard let first = r.content.first, case .text(let t, _, _) = first else { return "" }
        return t
    }

    private func call(_ server: WordMCPServer, _ name: String, _ args: [String: Value]) async throws -> CallTool.Result {
        try await server.handleToolCall(CallTool.Parameters(name: name, arguments: args))
    }

    private func succeed(_ server: WordMCPServer, _ name: String, _ args: [String: Value]) async throws {
        let r = try await call(server, name, args)
        XCTAssertNotEqual(r.isError, true, "fixture: \(name) failed: \(text(r))")
    }

    // MARK: - every Direct Mode handler

    /// The arguments each Direct Mode tool needs besides `source_path`. A tool with a
    /// required parameter and no entry here fails the test, so a new one cannot be skipped.
    private func otherArguments() -> [String: [String: Value]] {
        [
            "get_cell_paragraphs": ["table_index": .int(0), "row": .int(0), "col": .int(0)],
            "search_text": ["query": .string("Alpha")],
            "search_text_batch": ["queries": .array([.string("Alpha")])],
            "estimate_paragraph_for_page": ["page": .int(1)],
            "get_content_control": ["tag": .string("field-a")],
            "get_style_inheritance_chain": ["style_id": .string("Heading1")],
            "get_numbering_definition": ["num_id": .int(1)],
            "export_markdown": ["path": .string(tempDir.appendingPathComponent("out.md").path)],
            "export_script": ["output_path": .string(tempDir.appendingPathComponent("out.mdocx.swift").path)],
        ]
    }

    private func directModeTools() async -> [(name: String, required: Set<String>)] {
        let fileToFile: Set<String> = ["classify_form", "apply_form"]
        return await WordMCPServer().toolsForTesting().compactMap { tool in
            let schema = tool.inputSchema.objectValue
            let required = Set(schema?["required"]?.arrayValue?.compactMap(\.stringValue) ?? [])
            guard schema?["properties"]?.objectValue?["source_path"] != nil,
                  !required.contains("doc_id"), !fileToFile.contains(tool.name)
            else { return nil }
            return (tool.name, required)
        }
    }

    // spec-example: che-word-mcp-tool-count-docs / Every Direct Mode tool answers without a session
    func testEveryDirectModeToolAnswersWithoutASessionAndLeavesTheSourceAlone() async throws {
        let source = tempDir.appendingPathComponent("source.docx")
        let author = await WordMCPServer()
        let id: [String: Value] = ["doc_id": .string("d")]
        func with(_ args: [String: Value]) -> [String: Value] { id.merging(args) { $1 } }
        try await succeed(author, "create_document", id)
        try await succeed(author, "insert_paragraph", with(["text": .string("Alpha"), "style": .string("Heading1")]))
        try await succeed(author, "insert_table", with(["rows": .int(1), "cols": .int(1)]))
        try await succeed(author, "insert_content_control", with([
            "paragraph_index": .int(0), "type": .string("text"), "tag": .string("field-a"), "content": .string("x"),
        ]))
        try await succeed(author, "create_numbering_definition", with(["levels": .array([
            .object(["ilvl": .int(0), "num_format": .string("decimal"), "lvl_text": .string("%1.")]),
        ])]))
        try await succeed(author, "save_document", with(["path": .string(source.path)]))
        let bytes = try Data(contentsOf: source)

        let tools = await directModeTools()
        XCTAssertTrue(tools.contains { $0.name == "list_custom_xml_parts" })
        XCTAssertTrue(tools.contains { $0.name == "get_numbering_definition" })
        let others = otherArguments()
        for (name, required) in tools {
            var args = others[name] ?? [:]
            args["source_path"] = .string(source.path)
            XCTAssertEqual(required.subtracting(args.keys), [], "add the required arguments of \(name) to this test")
            // A server of its own: no session of an earlier call can answer for the tool.
            let r = try await call(WordMCPServer(), name, args)
            XCTAssertNotEqual(r.isError, true, "\(name) with source_path alone: \(text(r).prefix(200))")
            XCTAssertFalse(text(r).contains("\"error\""), "\(name) with source_path alone: \(text(r).prefix(200))")
            XCTAssertEqual(try Data(contentsOf: source), bytes, "\(name) changed the source file")
        }
    }

    // MARK: - list_custom_xml_parts

    private static let relationshipTypes = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"

    /// A document with three `customXml` relationships (two parts and one that leaves the
    /// package) and a file under `customXml/` that no relationship names.
    private func customXmlDocument() throws -> URL {
        var doc = WordDocument()
        doc.appendParagraph(Paragraph(text: "Body"))
        let first = tempDir.appendingPathComponent("first.docx")
        try DocxWriter.write(doc, to: first)
        let package = try ZipHelper.unzip(first)
        defer { ZipHelper.cleanup(package) }

        let itemRels = package.appendingPathComponent("customXml/_rels")
        try FileManager.default.createDirectory(at: itemRels, withIntermediateDirectories: true)
        func write(_ xml: String, _ path: String) throws {
            try xml.write(to: package.appendingPathComponent(path), atomically: true, encoding: .utf8)
        }
        try write(#"<?xml version="1.0"?><!-- x --><f:form xmlns:f="urn:example:form"><f:a/></f:form>"#, "customXml/item1.xml")
        try write("""
            <?xml version="1.0"?>
            <ds:datastoreItem ds:itemID="{00000000-0000-0000-0000-000000000001}" \
            xmlns:ds="http://schemas.openxmlformats.org/officeDocument/2006/customXml"><ds:schemaRefs>\
            <ds:schemaRef ds:uri="urn:example:form"/><ds:schemaRef ds:uri="urn:example:&quot;b&quot;"/>\
            </ds:schemaRefs></ds:datastoreItem>
            """, "customXml/itemProps1.xml")
        try write("""
            <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">\
            <Relationship Id="rId1" Type="\(Self.relationshipTypes)/customXmlProps" Target="itemProps1.xml"/></Relationships>
            """, "customXml/_rels/item1.xml.rels")
        try write("<plain/>", "customXml/item2.xml")
        try write("<unused/>", "customXml/item3.xml")

        let relsPath = package.appendingPathComponent("word/_rels/document.xml.rels")
        let rels = try String(contentsOf: relsPath, encoding: .utf8)
        let added = [("rIdX1", "../customXml/item1.xml"), ("rIdX2", "/customXml/item2.xml"), ("rIdX3", "../../outside.xml")]
            .map { #"<Relationship Id="\#($0.0)" Type="\#(Self.relationshipTypes)/customXml" Target="\#($0.1)"/>"# }
            .joined()
        XCTAssertTrue(rels.contains("</Relationships>"))
        try rels.replacingOccurrences(of: "</Relationships>", with: added + "</Relationships>")
            .write(to: relsPath, atomically: true, encoding: .utf8)

        let url = tempDir.appendingPathComponent("custom-xml.docx")
        try ZipHelper.zipToData(package).write(to: url)
        return url
    }

    private func parts(_ r: CallTool.Result) throws -> [NSDictionary] {
        XCTAssertNotEqual(r.isError, true, text(r))
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text(r).utf8)) as? [NSDictionary], text(r))
    }

    // spec-example: che-word-mcp-insertion-tools / Parts with and without properties
    func testListsThePartsTheDocumentRefersTo() async throws {
        let url = try customXmlDocument()
        let expected: [NSDictionary] = [
            ["part": "customXml/item1.xml", "store_item_id": "{00000000-0000-0000-0000-000000000001}",
             "target_namespaces": ["urn:example:form", "urn:example:\"b\""], "root_element": "f:form"],
            ["part": "customXml/item2.xml", "store_item_id": NSNull(), "target_namespaces": [String](), "root_element": "plain"],
            ["part": "../../outside.xml", "store_item_id": NSNull(), "target_namespaces": [String](), "root_element": NSNull()],
        ]
        let server = await WordMCPServer()
        let direct = try await call(server, "list_custom_xml_parts", ["source_path": .string(url.path)])
        XCTAssertEqual(try parts(direct), expected)

        // The same from an open document, before and after a save.
        let id: [String: Value] = ["doc_id": .string("d")]
        try await succeed(server, "open_document", ["path": .string(url.path), "doc_id": .string("d")])
        let opened = try await call(server, "list_custom_xml_parts", id)
        XCTAssertEqual(try parts(opened), expected)
        try await succeed(server, "insert_paragraph", ["doc_id": .string("d"), "text": .string("more")])
        try await succeed(server, "save_document", id)
        let saved = try await call(server, "list_custom_xml_parts", id)
        XCTAssertEqual(try parts(saved), expected)
        try await succeed(server, "close_document", id)
    }

    func testAMissingFileIsAnError() async throws {
        let missing = tempDir.appendingPathComponent("missing.docx").path
        for (name, args) in [("list_custom_xml_parts", [:]), ("get_numbering_definition", ["num_id": Value.int(1)])] {
            let r = try await call(WordMCPServer(), name, args.merging(["source_path": .string(missing)]) { $1 })
            XCTAssertEqual(r.isError, true, "\(name): \(text(r))")
            XCTAssertTrue(text(r).contains("missing.docx"), "\(name) must name the file: \(text(r))")
        }
    }
}
