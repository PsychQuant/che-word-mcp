import Foundation
import OOXMLSwift

/// #359: registers a part that a tool writes straight into the preserved
/// package directory. Word finds a part only through `[Content_Types].xml` and
/// a relationship; ooxml-swift registers the parts of its typed model, and it
/// knows nothing of `word/people.xml` or `word/webSettings.xml`.
struct ArchivePartRegistration {
    let partPath: String
    let contentType: String
    let relationshipType: String
    let relationshipId: String

    /// The parts `writeArchivePart` can create.
    static let known: [String: ArchivePartRegistration] = {
        let parts = [
            ArchivePartRegistration(
                partPath: "word/people.xml",
                contentType: "application/vnd.openxmlformats-officedocument.wordprocessingml.people+xml",
                relationshipType: "http://schemas.microsoft.com/office/2011/relationships/people",
                relationshipId: "rIdPeople"),
            ArchivePartRegistration(
                partPath: "word/webSettings.xml",
                contentType: "application/vnd.openxmlformats-officedocument.wordprocessingml.webSettings+xml",
                relationshipType: "http://schemas.openxmlformats.org/officeDocument/2006/relationships/webSettings",
                relationshipId: "rIdWebSettings"),
        ]
        return Dictionary(uniqueKeysWithValues: parts.map { ($0.partPath, $0) })
    }()

    /// Adds the missing Override and relationship; every other byte of the two
    /// files stays. Both texts are computed before either is written, so a
    /// package file that cannot be read leaves the package as it was.
    func register(in archive: URL) throws {
        let typesURL = archive.appendingPathComponent("[Content_Types].xml")
        let relsURL = archive.appendingPathComponent("word/_rels/document.xml.rels")
        let types = try String(contentsOf: typesURL, encoding: .utf8)
        let emptyRels = #"<?xml version="1.0" encoding="UTF-8" standalone="yes"?>"# + "\n"
            + #"<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"></Relationships>"#
        let hasRels = FileManager.default.fileExists(atPath: relsURL.path)
        let rels = hasRels ? try String(contentsOf: relsURL, encoding: .utf8) : emptyRels

        let newTypes = try typesWithOverride(types)
        let newRels = try relsWithRelationship(rels)
        if let newTypes { try newTypes.write(to: typesURL, atomically: true, encoding: .utf8) }
        if let newRels {
            try FileManager.default.createDirectory(
                at: relsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try newRels.write(to: relsURL, atomically: true, encoding: .utf8)
        }
    }

    /// `nil` when the part is declared already. OPC compares part names
    /// without regard to ASCII case.
    func typesWithOverride(_ xml: String) throws -> String? {
        let partName = "/" + partPath
        let declared = try Self.children(of: xml, named: "Override").contains {
            $0.attributeValue(prefix: nil, localName: "PartName")?.lowercased() == partName.lowercased()
        }
        if declared { return nil }
        return try Self.appending(
            "Override", attributes: #"PartName="\#(partName)" ContentType="\#(contentType)""#,
            to: xml, root: "Types")
    }

    /// `nil` when the main part points to the part already.
    func relsWithRelationship(_ xml: String) throws -> String? {
        let rows = try Self.children(of: xml, named: "Relationship")
        func packagePath(of target: String) -> String {
            let absolute = target.hasPrefix("/") ? target : "/word/" + target
            return (absolute as NSString).standardizingPath.lowercased()
        }
        let rowTargets = rows.map { $0.attributeValue(prefix: nil, localName: "Target") ?? "" }
        if rowTargets.contains(where: { packagePath(of: $0) == "/" + partPath.lowercased() }) { return nil }
        if let other = rows.first(where: { $0.attributeValue(prefix: nil, localName: "Type") == relationshipType }) {
            let target = other.attributeValue(prefix: nil, localName: "Target") ?? ""
            throw ToolRefusal(
                "this package keeps the part at '\(target)', not at \(partPath), which this tool does not support; nothing was changed")
        }
        let ids = Set(rows.compactMap { $0.attributeValue(prefix: nil, localName: "Id") })
        var id = relationshipId
        var suffix = 2
        while ids.contains(id) {
            id = "\(relationshipId)\(suffix)"
            suffix += 1
        }
        let target = String(partPath.dropFirst("word/".count))
        return try Self.appending(
            "Relationship", attributes: #"Id="\#(id)" Type="\#(relationshipType)" Target="\#(target)""#,
            to: xml, root: "Relationships")
    }

    private static func children(of xml: String, named name: String) throws -> [XmlNode] {
        let tree = try XmlTreeReader.parse(Data(xml.utf8))
        return tree.root.children.filter { $0.kind == .element && $0.localName == name }
    }

    /// Writes the new element as the last child of the root, with the prefix
    /// the root uses.
    private static func appending(
        _ element: String, attributes: String, to xml: String, root: String
    ) throws -> String {
        let text = xml as NSString
        let all = NSRange(location: 0, length: text.length)
        let closing = try NSRegularExpression(pattern: #"</((?:[^\s<>/:]+:)?)\#(root)\s*>"#)
        if let match = closing.matches(in: xml, range: all).last {
            let prefix = text.substring(with: match.range(at: 1))
            return text.replacingCharacters(
                in: NSRange(location: match.range.location, length: 0),
                with: "<\(prefix)\(element) \(attributes)/>")
        }
        let empty = try NSRegularExpression(pattern: #"<((?:[^\s<>/:]+:)?)\#(root)\b[^<>]*(/>)"#)
        guard let match = empty.matches(in: xml, range: all).last else {
            throw WordError.parseError("no <\(root)> element to register a part in")
        }
        let prefix = text.substring(with: match.range(at: 1))
        return text.replacingCharacters(
            in: match.range(at: 2), with: "><\(prefix)\(element) \(attributes)/></\(prefix)\(root)>")
    }
}
