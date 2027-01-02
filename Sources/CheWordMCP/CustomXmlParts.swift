import Foundation
import OOXMLSwift
#if canImport(FoundationXML)
import FoundationXML
#endif

/// The custom XML data storage parts of an unzipped `.docx` package, for
/// `list_custom_xml_parts` (#321).
///
/// Word finds them through the `customXml` relationships of the main document
/// part, so a file under `customXml/` that no such relationship names is not
/// one of them. Each part may point at a properties part (`customXmlProps`)
/// that holds its store item id and the target namespaces of its schemas
/// (ECMA-376 Part 1 §15.2.5, §22.5.2).
enum CustomXmlParts {

    struct Entry {
        /// Package path, such as `customXml/item1.xml`. The relationship's
        /// Target as written when it names nothing inside the package.
        let part: String
        /// `ds:itemID`, as written (a GUID in braces). `nil` without a
        /// readable properties part.
        var storeItemId: String?
        /// The `ds:uri` of every `ds:schemaRef`, in file order.
        var targetNamespaces: [String] = []
        /// The root element's name as written, prefix included. `nil` when the
        /// part is missing or is not XML.
        var rootElement: String?
    }

    static func entries(in packageRoot: URL) -> [Entry] {
        let wordDir = packageRoot.appendingPathComponent("word")
        let documentRels = wordDir.appendingPathComponent("_rels/document.xml.rels")
        var found: [Entry] = []
        for rel in relationships(at: documentRels, typeSuffix: "/customXml") {
            guard !rel.isExternal, let itemURL = UntypedPartImages.resolvePackageRelativeTarget(
                rel.target, baseDir: wordDir, packageRoot: packageRoot)
            else {
                found.append(Entry(part: rel.target))
                continue
            }
            var entry = Entry(part: packagePath(of: itemURL, in: packageRoot))
            entry.rootElement = firstElements(in: itemURL, limit: 1).first?.name

            let itemDir = itemURL.deletingLastPathComponent()
            let itemRels = itemDir.appendingPathComponent("_rels/\(itemURL.lastPathComponent).rels")
            if let props = relationships(at: itemRels, typeSuffix: "/customXmlProps").first,
               !props.isExternal,
               let propsURL = UntypedPartImages.resolvePackageRelativeTarget(
                   props.target, baseDir: itemDir, packageRoot: packageRoot) {
                for element in firstElements(in: propsURL, limit: Int.max) {
                    switch localName(element.name) {
                    case "datastoreItem": entry.storeItemId = element.attribute("itemID")
                    case "schemaRef":
                        if let uri = element.attribute("uri") { entry.targetNamespaces.append(uri) }
                    default: break
                    }
                }
            }
            found.append(entry)
        }
        return found
    }

    /// The response of the tool: a JSON array, one object per part.
    static func json(_ entries: [Entry]) -> String {
        func quoted(_ text: String) -> String { "\"\(WordMCPServer.jsonEscape(text))\"" }
        let objects = entries.map { entry -> String in
            let storeItemId = entry.storeItemId.map(quoted) ?? "null"
            let rootElement = entry.rootElement.map(quoted) ?? "null"
            let namespaces = entry.targetNamespaces.map(quoted).joined(separator: ", ")
            return "{ \"part\": \(quoted(entry.part)), \"store_item_id\": \(storeItemId), "
                + "\"target_namespaces\": [\(namespaces)], \"root_element\": \(rootElement) }"
        }
        return "[\(objects.joined(separator: ", "))]"
    }

    // MARK: - Reading

    private static func packagePath(of url: URL, in packageRoot: URL) -> String {
        let root = packageRoot.standardizedFileURL.resolvingSymlinksInPath().path + "/"
        return url.path.hasPrefix(root) ? String(url.path.dropFirst(root.count)) : url.path
    }

    private static func relationships(at url: URL, typeSuffix: String) -> [(target: String, isExternal: Bool)] {
        firstElements(in: url, limit: Int.max).compactMap { element in
            guard localName(element.name) == "Relationship",
                  element.attribute("Type")?.hasSuffix(typeSuffix) == true,
                  let target = element.attribute("Target")
            else { return nil }
            return (target, element.attribute("TargetMode") == "External")
        }
    }

    private static func localName(_ name: String) -> String {
        name.split(separator: ":").last.map(String.init) ?? name
    }

    private struct Element {
        let name: String
        let attributes: [String: String]
        func attribute(_ name: String) -> String? {
            attributes.first { localName($0.key) == name }?.value
        }
    }

    /// The first `limit` start tags of the part, in file order.
    private static func firstElements(in url: URL, limit: Int) -> [Element] {
        guard let data = FileManager.default.contents(atPath: url.path) else { return [] }
        let collector = ElementCollector(limit: limit)
        let parser = XMLParser(data: data)
        parser.delegate = collector
        _ = parser.parse()
        return collector.elements
    }

    private final class ElementCollector: NSObject, XMLParserDelegate {
        let limit: Int
        var elements: [Element] = []
        init(limit: Int) { self.limit = limit }

        func parser(
            _ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
            qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]
        ) {
            guard elements.count < limit else { return parser.abortParsing() }
            elements.append(Element(name: elementName, attributes: attributeDict))
            if elements.count == limit { parser.abortParsing() }
        }
    }
}
