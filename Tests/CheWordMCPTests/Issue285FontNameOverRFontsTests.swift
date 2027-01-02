import XCTest
import CheMCPKit
import OOXMLSwift
@testable import CheWordMCP

/// PsychQuant/che-word-mcp#285: `font_name` reported success and changed
/// nothing when the run or style already had `<w:rFonts>`.
final class Issue285FontNameOverRFontsTests: XCTestCase {

    private func fonts(in xml: String) -> [String] {
        xml.components(separatedBy: "<w:rFonts").dropFirst().map {
            String($0.prefix { $0 != ">" })
        }
    }

    private func assertOnlyArial(_ attributes: String, file: StaticString = #filePath, line: UInt = #line) {
        for axis in ["ascii", "hAnsi", "eastAsia", "cs"] {
            XCTAssertTrue(attributes.contains(#"w:\#(axis)="Arial""#), attributes, file: file, line: line)
        }
        XCTAssertFalse(attributes.lowercased().contains("theme"), attributes, file: file, line: line)
    }

    private let sources = [
        #"<w:rFonts w:ascii="Times" w:hAnsi="Times"/>"#,
        #"<w:rFonts w:eastAsiaTheme="minorEastAsia"/>"#,
        #"<w:rFonts w:hint="eastAsia"/>"#,
        "",
    ]

    func testFormatTextReplacesTheFontOfARunThatHasOne() async throws {
        for source in sources {
            let url = try RawDocxFixture.write(body: "<w:p><w:r><w:rPr>\(source)<w:b/></w:rPr><w:t>x</w:t></w:r></w:p>")
            let (saved, _) = try await RawDocxFixture.run(
                [("format_text", ["paragraph_index": .int(0), "font_name": .string("Arial")])], on: url)
            let xml = try RawDocxFixture.part("word/document.xml", of: saved)
            let found = fonts(in: xml)
            XCTAssertEqual(found.count, 1, xml)
            if let first = found.first { assertOnlyArial(first) }
            XCTAssertTrue(xml.contains("<w:b/>"), xml)
        }
    }

    func testFormatTextAsRevisionReplacesTheFontAndRecordsTheOldOne() async throws {
        let url = try RawDocxFixture.write(body: "<w:p><w:r><w:rPr>\(sources[0])</w:rPr><w:t>x</w:t></w:r></w:p>")
        let (saved, _) = try await RawDocxFixture.run([
            ("enable_track_changes", ["author": .string("Reviewer")]),
            ("format_text", ["paragraph_index": .int(0), "font_name": .string("Arial"), "as_revision": .bool(true)]),
        ], on: url)
        let found = fonts(in: try RawDocxFixture.part("word/document.xml", of: saved))
        XCTAssertEqual(found.count, 2, "\(found)")
        if let first = found.first { assertOnlyArial(first) }
        XCTAssertEqual(found.last?.contains(#"w:ascii="Times""#), true, "\(found)")
    }

    func testFormatTextWithoutFontNameKeepsTheFont() async throws {
        let url = try RawDocxFixture.write(body: "<w:p><w:r><w:rPr>\(sources[1])</w:rPr><w:t>x</w:t></w:r></w:p>")
        let (saved, _) = try await RawDocxFixture.run(
            [("format_text", ["paragraph_index": .int(0), "bold": .bool(true)])], on: url)
        XCTAssertEqual(fonts(in: try RawDocxFixture.part("word/document.xml", of: saved)), [#" w:eastAsiaTheme="minorEastAsia"/"#])
    }

    func testUpdateStyleReplacesTheFontOfAStyleThatHasOne() async throws {
        let styles = #"<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:style w:type="paragraph" w:customStyle="1" w:styleId="Body"><w:name w:val="Body"/><w:rPr><w:rFonts w:ascii="Times" w:eastAsiaTheme="minorEastAsia"/></w:rPr></w:style></w:styles>"#
        let url = try RawDocxFixture.write(
            body: #"<w:p><w:r><w:t>x</w:t></w:r></w:p>"#, parts: ["word/styles.xml": styles])
        let (saved, _) = try await RawDocxFixture.run(
            [("update_style", ["style_id": .string("Body"), "font_name": .string("Arial")])], on: url)
        let xml = try RawDocxFixture.part("word/styles.xml", of: saved)
        let style = try XCTUnwrap(xml.components(separatedBy: #"w:styleId="Body""#).last)
        assertOnlyArial(try XCTUnwrap(fonts(in: style).first))
    }
}
