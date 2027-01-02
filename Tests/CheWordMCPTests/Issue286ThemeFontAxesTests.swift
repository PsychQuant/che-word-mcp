import XCTest
import CheMCPKit
import OOXMLSwift
@testable import CheWordMCP

/// PsychQuant/che-word-mcp#286 (and the theme part of #255): a theme font on
/// an axis wins over the named font beside it. These tests are about which
/// font name is looked up, so they need no installed fonts.
final class Issue286ThemeFontAxesTests: XCTestCase {

    private let theme = """
        <a:theme xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" name="T"><a:themeElements>\
        <a:fontScheme name="F"><a:majorFont><a:latin typeface="Major Latin"/><a:ea typeface="Major EA"/><a:cs typeface=""/></a:majorFont>\
        <a:minorFont><a:latin typeface="Minor Latin"/><a:ea typeface=""/><a:cs typeface="Minor CS"/></a:minorFont></a:fontScheme>\
        </a:themeElements></a:theme>
        """

    private func resolve(
        _ fonts: RFontsProperties?, _ slot: FontSlot, style: RFontsProperties? = nil
    ) -> String? {
        var doc = WordDocument()
        doc.styles = []
        if let style {
            var properties = RunProperties()
            properties.rFonts = style
            doc.styles = [Style(id: "S", name: "S", type: .paragraph, runProperties: properties)]
        }
        var properties = RunProperties()
        properties.rFonts = fonts
        return resolveDeclaredFont(
            run: Run(text: "x", properties: properties), paragraphStyleId: style == nil ? nil : "S",
            doc: doc, slot: slot, themeFonts: ThemeFontTable(themeXML: Data(theme.utf8)))
    }

    func testThemeFontWinsOverTheNamedFontOnItsAxisOnly() {
        let fonts = RFontsProperties(ascii: "Arial", hAnsi: "Arial", asciiTheme: "minorHAnsi")
        XCTAssertEqual(resolve(fonts, .ascii), "Minor Latin")
        XCTAssertEqual(resolve(fonts, .hAnsi), "Arial")
    }

    func testEveryAxisReadsItsOwnThemeSlot() {
        let fonts = RFontsProperties(
            asciiTheme: "majorAscii", hAnsiTheme: "minorHAnsi", eastAsiaTheme: "majorEastAsia", csTheme: "minorBidi")
        XCTAssertEqual(resolve(fonts, .ascii), "Major Latin")
        XCTAssertEqual(resolve(fonts, .hAnsi), "Minor Latin")
        XCTAssertEqual(resolve(fonts, .eastAsia), "Major EA")
        XCTAssertEqual(resolve(fonts, .cs), "Minor CS")
    }

    /// The theme names no font: the result is "not known", neither the
    /// overridden name nor a font from a lower level.
    func testEmptyThemeTypefaceIsNotReplacedByAnotherFont() {
        let fonts = RFontsProperties(eastAsia: "PMingLiU", eastAsiaTheme: "minorEastAsia")
        XCTAssertNil(resolve(fonts, .eastAsia, style: RFontsProperties(eastAsia: "SimSun")))
    }

    func testAnAxisTheRunDoesNotNameComesFromTheStyle() {
        let style = RFontsProperties(ascii: "Arial", eastAsia: "PMingLiU", asciiTheme: "majorHAnsi")
        XCTAssertEqual(resolve(RFontsProperties(eastAsia: "SimSun"), .ascii, style: style), "Major Latin")
        // The nearer named font wins over a theme font further away.
        XCTAssertEqual(resolve(RFontsProperties(ascii: "Times"), .ascii, style: style), "Times")
    }

    func testDocumentDefaultsAreTheLastLevel() throws {
        let styles = #"<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii="Arial" w:asciiTheme="minorHAnsi" w:eastAsia="SimSun" w:cstheme="minorBidi"/></w:rPr></w:rPrDefault></w:docDefaults><w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/></w:style></w:styles>"#
        let url = try RawDocxFixture.write(
            body: "<w:p><w:r><w:t>x</w:t></w:r></w:p>", parts: ["word/styles.xml": styles])
        defer { try? FileManager.default.removeItem(at: url) }
        let doc = try DocxReader.read(from: url)
        let table = ThemeFontTable(themeXML: Data(theme.utf8))
        func font(_ slot: FontSlot) -> String? {
            resolveDeclaredFont(run: Run(text: "x"), paragraphStyleId: nil, doc: doc, slot: slot, themeFonts: table)
        }
        XCTAssertEqual(font(.ascii), "Minor Latin")
        XCTAssertEqual(font(.eastAsia), "SimSun")
        XCTAssertEqual(font(.cs), "Minor CS")
        XCTAssertNil(font(.hAnsi))
    }

    func testTheThemeOfTheDocumentIsRead() throws {
        let url = try RawDocxFixture.write(
            body: "<w:p/>", parts: ["word/theme/theme1.xml": theme])
        defer { try? FileManager.default.removeItem(at: url) }
        let doc = try DocxReader.read(from: url)
        XCTAssertEqual(ThemeFontTable(doc: doc).typeface(for: "minorAscii"), "Minor Latin")
    }

    // MARK: - update_cell

    func testFontAxesForUpdateCell() {
        var themed = RunProperties()
        themed.rFonts = RFontsProperties(ascii: "Arial", eastAsia: "SimSun", asciiTheme: "minorHAnsi")
        XCTAssertEqual(WordMCPServer.effectiveFontAxes(themed), ["theme:minorHAnsi", nil, "SimSun", nil])
        XCTAssertEqual(WordMCPServer.effectiveFontAxes(RunProperties()), [nil, nil, nil, nil])
    }

    /// A neighbour whose font comes only from the theme is a declared font.
    func testUpdateCellInheritsAThemeOnlyFontFromTheRow() async throws {
        let body = #"<w:tbl><w:tblPr/><w:tblGrid><w:gridCol/><w:gridCol/></w:tblGrid><w:tr><w:tc><w:p><w:r><w:rPr><w:rFonts w:eastAsiaTheme="majorEastAsia"/></w:rPr><w:t>label</w:t></w:r></w:p></w:tc><w:tc><w:p/></w:tc></w:tr></w:tbl><w:p><w:r><w:rPr><w:rFonts w:ascii="Arial"/></w:rPr><w:t>body</w:t></w:r></w:p>"#
        let url = try RawDocxFixture.write(body: body)
        let (saved, _) = try await RawDocxFixture.run(
            [("update_cell", ["table_index": .int(0), "row": .int(0), "col": .int(1), "text": .string("value")])], on: url)
        let xml = try RawDocxFixture.part("word/document.xml", of: saved)
        XCTAssertEqual(xml.components(separatedBy: #"w:eastAsiaTheme="majorEastAsia""#).count, 3, xml)
    }
}
