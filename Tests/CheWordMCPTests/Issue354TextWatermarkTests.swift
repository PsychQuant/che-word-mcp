import XCTest
import CheMCPKit
import OOXMLSwift
@testable import CheWordMCP

/// PsychQuant/che-word-mcp#354: size, colour, header text beside a watermark,
/// and documents that have only a first-page or even-page header.
final class Issue354TextWatermarkTests: XCTestCase {

    private let wordWatermark = ##"<w:r><w:rPr><w:noProof/></w:rPr><w:pict><v:shape id="PowerPlusWaterMarkObject357" type="#_x0000_t136" style="position:absolute" fillcolor="silver" stroked="f"><v:textpath string="OLD"/></v:shape></w:pict></w:r>"##

    /// A file with one header part whose content is `content`, referenced from
    /// the body section with `type`.
    private func fixture(header content: String?, type: String = "default") throws -> URL {
        var parts: [String: String] = [:]
        var section = "<w:sectPr><w:titlePg/></w:sectPr>"
        if let content {
            section = #"<w:sectPr><w:headerReference w:type="\#(type)" r:id="rId20"/><w:titlePg/></w:sectPr>"#
            parts["word/header1.xml"] = #"<w:hdr xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:v="urn:schemas-microsoft-com:vml" xmlns:o="urn:schemas-microsoft-com:office:office">"# + content + "</w:hdr>"
            let base = try RawDocxFixture.write(body: "<w:p/>")
            defer { try? FileManager.default.removeItem(at: base) }
            parts["[Content_Types].xml"] = try RawDocxFixture.part("[Content_Types].xml", of: base).replacingOccurrences(
                of: "</Types>",
                with: #"<Override PartName="/word/header1.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.header+xml"/></Types>"#)
            parts["word/_rels/document.xml.rels"] = try RawDocxFixture.part("word/_rels/document.xml.rels", of: base).replacingOccurrences(
                of: "</Relationships>",
                with: #"<Relationship Id="rId20" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/header" Target="header1.xml"/></Relationships>"#)
        }
        return try RawDocxFixture.write(body: "<w:p><w:r><w:t>x</w:t></w:r></w:p>" + section, parts: parts)
    }

    private func count(_ needle: String, in text: String) -> Int {
        text.components(separatedBy: needle).count - 1
    }

    // MARK: - 1 and 2: size and colour

    func testSizeScalesTheBoxAndTheDefaultKeepsItsOwn() async throws {
        for (size, style) in [(nil, "width:415pt;height:207.5pt;"), (36, "width:207.5pt;height:103.8pt;"), (144, "width:830pt;height:415pt;")] as [(Int?, String)] {
            let url = try fixture(header: nil)
            defer { try? FileManager.default.removeItem(at: url) }
            var arguments: [String: Value] = ["text": .string("DRAFT")]
            if let size { arguments["size"] = .int(size) }
            let (saved, _) = try await RawDocxFixture.run([("insert_watermark", arguments)], on: url)
            defer { try? FileManager.default.removeItem(at: saved) }
            let header = try RawDocxFixture.part("word/header1.xml", of: saved)
            XCTAssertTrue(header.contains(style), "size \(String(describing: size)): \(header)")
        }
    }

    func testColorWithAndWithoutHash() throws {
        XCTAssertEqual(try WordMCPServer.watermarkColor("#FF0000"), "FF0000")
        XCTAssertEqual(try WordMCPServer.watermarkColor("ff0000"), "ff0000")
        for bad in ["", "#", "red", "##FF0000", "FF00", "FF00000", "ＦＦ００００"] {
            XCTAssertThrowsError(try WordMCPServer.watermarkColor(bad), bad)
        }
    }

    func testHashIsWrittenOnce() async throws {
        let url = try fixture(header: nil)
        defer { try? FileManager.default.removeItem(at: url) }
        let (saved, _) = try await RawDocxFixture.run(
            [("insert_watermark", ["text": .string("DRAFT"), "color": .string("#FF0000")])], on: url)
        defer { try? FileManager.default.removeItem(at: saved) }
        XCTAssertTrue(try RawDocxFixture.part("word/header1.xml", of: saved).contains(##"fillcolor="#FF0000""##))
    }

    // MARK: - 3: text in the paragraph of the watermark

    func testRemoveKeepsTheHeaderTextInTheSameParagraph() async throws {
        let url = try fixture(header: #"<w:p><w:pPr><w:jc w:val="right"/></w:pPr>\#(wordWatermark)<w:r><w:t>Header text</w:t></w:r></w:p>"#)
        defer { try? FileManager.default.removeItem(at: url) }
        let (saved, replies) = try await RawDocxFixture.run([("remove_watermark", [:])], on: url)
        defer { try? FileManager.default.removeItem(at: saved) }
        XCTAssertTrue(replies[0].contains("Removed"), replies[0])
        let header = try RawDocxFixture.part("word/header1.xml", of: saved)
        XCTAssertFalse(header.contains("PowerPlusWaterMarkObject"), header)
        XCTAssertTrue(header.contains("Header text"), header)
        XCTAssertTrue(header.contains(#"<w:jc w:val="right"/>"#), header)
    }

    func testInsertReplacesAWatermarkThatSharesItsParagraphWithText() async throws {
        let url = try fixture(header: "<w:p>\(wordWatermark)<w:r><w:t>Header text</w:t></w:r></w:p>")
        defer { try? FileManager.default.removeItem(at: url) }
        let (saved, _) = try await RawDocxFixture.run([("insert_watermark", ["text": .string("NEW")])], on: url)
        defer { try? FileManager.default.removeItem(at: saved) }
        let header = try RawDocxFixture.part("word/header1.xml", of: saved)
        XCTAssertEqual(count("PowerPlusWaterMarkObject", in: header), 1, header)
        XCTAssertTrue(header.contains(#"string="NEW""#) && header.contains("Header text"), header)
    }

    /// Word's gallery wraps the watermark in a content control.
    func testWatermarkInAContentControl() async throws {
        let gallery = #"<w:sdtPr><w:id w:val="7"/><w:docPartObj><w:docPartGallery w:val="Watermarks"/><w:docPartUnique/></w:docPartObj></w:sdtPr>"#
        let headers = [
            "<w:sdt>\(gallery)<w:sdtContent><w:p>\(wordWatermark)</w:p></w:sdtContent></w:sdt>",
            "<w:p><w:sdt>\(gallery)<w:sdtContent>\(wordWatermark)</w:sdtContent></w:sdt><w:r><w:t>Header text</w:t></w:r></w:p>",
        ]
        for content in headers {
            let url = try fixture(header: content)
            defer { try? FileManager.default.removeItem(at: url) }
            let (saved, _) = try await RawDocxFixture.run([("remove_watermark", [:])], on: url)
            defer { try? FileManager.default.removeItem(at: saved) }
            let header = try RawDocxFixture.part("word/header1.xml", of: saved)
            XCTAssertFalse(header.contains("PowerPlusWaterMarkObject"), header)
            XCTAssertTrue(header.contains("<w:p"), "a header part needs a paragraph: \(header)")
            XCTAssertEqual(header.contains("Header text"), content.contains("Header text"), header)
        }
    }

    // MARK: - 4: only a first-page or even-page header

    func testADefaultHeaderIsAddedBesideAnExistingOne() async throws {
        for type in ["first", "even"] {
            let url = try fixture(header: "<w:p><w:r><w:t>Header text</w:t></w:r></w:p>", type: type)
            defer { try? FileManager.default.removeItem(at: url) }
            let (saved, _) = try await RawDocxFixture.run([("insert_watermark", ["text": .string("DRAFT")])], on: url)
            defer { try? FileManager.default.removeItem(at: saved) }
            let doc = try DocxReader.read(from: saved)
            XCTAssertEqual(doc.headers.count, 2)
            for header in doc.headers {
                XCTAssertEqual(count("PowerPlusWaterMarkObject", in: try RawDocxFixture.part("word/\(header.fileName)", of: saved)), 1)
            }
            let body = try RawDocxFixture.part("word/document.xml", of: saved)
            XCTAssertEqual(count("<w:headerReference", in: body), 2, body)
            XCTAssertTrue(body.contains(#"w:type="\#(type)""#) && body.contains(#"w:type="default""#), body)
            XCTAssertTrue(body.contains("<w:titlePg"), body)
        }
    }

    func testADefaultHeaderIsNotAddedWhenThereIsOne() async throws {
        let url = try fixture(header: "<w:p><w:r><w:t>Header text</w:t></w:r></w:p>")
        defer { try? FileManager.default.removeItem(at: url) }
        let (saved, _) = try await RawDocxFixture.run([("insert_watermark", ["text": .string("DRAFT")])], on: url)
        defer { try? FileManager.default.removeItem(at: saved) }
        XCTAssertEqual(try DocxReader.read(from: saved).headers.count, 1)
    }
}
