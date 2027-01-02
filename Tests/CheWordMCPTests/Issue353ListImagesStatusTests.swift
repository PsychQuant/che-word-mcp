import XCTest
import CheMCPKit
import OOXMLSwift
@testable import CheWordMCP

/// PsychQuant/che-word-mcp#353: five cases in which `list_images` gave a wrong
/// status.
final class Issue353ListImagesStatusTests: XCTestCase {

    private typealias Row = (part: String, id: String, fileName: String, widthPx: Int?, heightPx: Int?)
    private let imageType = "http://schemas.openxmlformats.org/officeDocument/2006/relationships/image"
    private let document = "word/document.xml"

    private func rels(_ rows: String) -> String {
        #"<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>"#
            + rows + "</Relationships>"
    }

    private func drawing(_ id: String) -> String {
        #"<w:p><w:r><w:drawing><wp:inline><wp:extent cx="9525" cy="9525"/><wp:docPr id="1" name="p"/><a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:pic><pic:blipFill><a:blip r:embed="\#(id)"/></pic:blipFill></pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r></w:p>"#
    }

    private func listing(of url: URL, direct: Bool) async -> String {
        let server = await WordMCPServer()
        if direct {
            return RawDocxFixture.text(await server.invokeToolForTesting(
                name: "list_images", arguments: ["source_path": .string(url.path)]))
        }
        _ = await server.invokeToolForTesting(
            name: "open_document", arguments: ["path": .string(url.path), "doc_id": .string("d")])
        return RawDocxFixture.text(await server.invokeToolForTesting(
            name: "list_images", arguments: ["doc_id": .string("d")]))
    }

    private func report(
        orphans: [ImageRelationshipRef] = [], declared: [ImageRelationshipRef] = [], unparsable: [String] = []
    ) -> ImageConsistencyReport {
        ImageConsistencyReport(
            bodyDrawingCount: 0, imageRelationshipCount: declared.count, mediaEntryCount: 0,
            orphanImageRelationshipIds: orphans.map(\.id), orphanImageRelationshipRefs: orphans,
            declaredImageRelationshipRefs: declared, unparsableParts: unparsable)
    }

    // MARK: - 1. An orphan from before the file was opened

    func testAnOrphanOfTheSourceIsNotSaidToBlockASave() async throws {
        let url = try RawDocxFixture.write(body: "<w:p/>", parts: [
            "word/_rels/document.xml.rels": rels(#"<Relationship Id="rId8" Type="\#(imageType)" Target="media/image1.png"/>"#),
            "word/media/image1.png": "png",
        ])
        defer { try? FileManager.default.removeItem(at: url) }
        let session = await listing(of: url, direct: false)
        XCTAssertTrue(session.contains("NO (orphan)"), session)
        XCTAssertTrue(session.contains("Already there when the file was opened"), session)
        XCTAssertFalse(session.contains("will refuse"), session)
        let direct = await listing(of: url, direct: true)
        XCTAssertTrue(direct.contains("NO (orphan)"), direct)
        XCTAssertFalse(direct.contains("save_document"), direct)
    }

    func testOldAndNewOrphansAreListedApart() {
        let rows: [Row] = [(document, "rId8", "a.png", 1, 1), (document, "rId9", "b.png", 1, 1)]
        let refs = ["rId8", "rId9"].map { ImageRelationshipRef(part: document, id: $0) }
        let text = WordMCPServer.imageListing(
            rows: rows, report: report(orphans: refs, declared: refs), inspectionFailureReason: nil,
            orphansAtOpen: [refs[0].qualified])
        let blocks = text.components(separatedBy: "\n\n")
        XCTAssertTrue(blocks.contains { $0.contains("will refuse") && $0.contains("rId9") && !$0.contains("rId8") }, text)
        XCTAssertTrue(blocks.contains { $0.contains("does not refuse") && $0.contains("rId8") && !$0.contains("rId9") }, text)
        func info(_ atOpen: Set<String>?) -> String {
            WordMCPServer.documentInfoImagesLine(
                rows: rows, report: report(orphans: refs), inspectionFailureReason: nil, orphansAtOpen: atOpen)
        }
        XCTAssertTrue(info([refs[0].qualified]).contains("allow_orphan_images"))
        XCTAssertFalse(info(Set(refs.map(\.qualified))).contains("allow_orphan_images"))
        XCTAssertFalse(info(nil).contains("allow_orphan_images"))
    }

    // MARK: - 2. Names with line breaks

    func testLineBreaksInNamesCannotAddARow() {
        let rows: [Row] = [(document, "rId8\n- part: x, referenced: yes", "a\r\u{2028}\u{202E}.png", nil, nil)]
        let text = WordMCPServer.imageListing(rows: rows, report: report(), inspectionFailureReason: nil)
        XCTAssertEqual(text.components(separatedBy: "\n- part:").count, 2, text)
        XCTAssertTrue(text.contains(#"rId8\u{a}- part"#), text)
        XCTAssertTrue(text.contains(#"a\u{d}\u{2028}\u{202e}.png"#), text)
    }

    // MARK: - 3. A part that could not be read

    func testImagesOfAnUnreadablePartAreUnknown() {
        let rows: [Row] = [(document, "rId8", "a.png", 1, 1), ("word/header1.xml", "rId1", "b.png", nil, nil), ("word/footer1.xml", "rId1", "c.png", nil, nil)]
        let scan = report(unparsable: [document, "word/_rels/header1.xml.rels"])
        let text = WordMCPServer.imageListing(rows: rows, report: scan, inspectionFailureReason: nil)
        XCTAssertTrue(text.contains("1 referenced, 0 orphan, 2 unknown"), text)
        XCTAssertEqual(text.components(separatedBy: "referenced: unknown").count, 3, text)
        XCTAssertEqual(
            WordMCPServer.documentInfoImagesLine(rows: rows, report: scan, inspectionFailureReason: nil),
            "1 referenced, 2 unknown")
    }

    // MARK: - 4. An image of the body whose file is missing

    func testMissingAndLinkedImagesAreListedUnderTheirPart() async throws {
        let url = try RawDocxFixture.write(body: drawing("rId8"), parts: [
            "word/_rels/document.xml.rels": rels(
                #"<Relationship Id="rId8" Type="\#(imageType)" Target="media/gone.png"/><Relationship Id="rId9" Type="\#(imageType)" Target="https://example.com/a.png" TargetMode="External"/>"#),
        ])
        defer { try? FileManager.default.removeItem(at: url) }
        for direct in [true, false] {
            let text = await listing(of: url, direct: direct)
            XCTAssertTrue(text.contains("- part: word/document.xml, id: rId8, file: media/gone.png (MISSING from the package), referenced: yes"), text)
            XCTAssertTrue(text.contains("- part: word/document.xml, id: rId9, file: https://example.com/a.png (linked, not stored in the package), referenced: NO (orphan)"), text)
            XCTAssertTrue(text.contains("1 referenced, 1 orphan"), text)
            XCTAssertFalse(text.contains("elsewhere"), text)
        }
    }

    // MARK: - 5. An orphan in a chart part of an open document

    func testAnOrphanInAChartIsSeenInASession() async throws {
        let url = try RawDocxFixture.write(body: "<w:p/>", parts: [
            "word/charts/chart1.xml": #"<c:chartSpace xmlns:c="http://schemas.openxmlformats.org/drawingml/2006/chart"/>"#,
            "word/charts/_rels/chart1.xml.rels": #"<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="\#(imageType)" Target="../media/fill.png"/></Relationships>"#,
            "word/media/fill.png": "png",
        ])
        defer { try? FileManager.default.removeItem(at: url) }
        for direct in [true, false] {
            let text = await listing(of: url, direct: direct)
            XCTAssertTrue(text.contains("- part: word/charts/chart1.xml, id: rId1, file: fill.png, referenced: NO (orphan)"), text)
        }
    }
}
