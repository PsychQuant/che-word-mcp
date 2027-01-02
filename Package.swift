// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CheWordMCP",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/PsychQuant/che-mcp-kit-swift.git", .upToNextMinor(from: "0.3.0")),
        // 3.21.0 (#300): the DocxForm product behind classify_form / apply_form
        // (string-level form normalization, ooxml-swift#238).
        // 3.23.0: slot values, math-script replacement, parts registered on first use.
        .package(url: "https://github.com/PsychQuant/ooxml-swift.git", from: "3.23.0"),
        .package(url: "https://github.com/PsychQuant/markdown-swift.git", from: "0.2.0"),
        .package(url: "https://github.com/PsychQuant/word-to-md-swift.git", from: "1.0.0"),
        .package(url: "https://github.com/PsychQuant/latex-math-swift.git", from: "0.2.0"),
        // R2 (#116 follow-up): DepthLimitedTransport.swift wraps swift-sdk's
        // `Transport` protocol, whose `logger: Logger` requirement is typed
        // against this package (already an existing transitive dependency
        // of swift-sdk itself — see swift-sdk's own Package.swift — added
        // here as a direct dependency because Swift requires an explicit
        // target dependency to `import Logging`, not just a transitive one).
        .package(url: "https://github.com/apple/swift-log.git", from: "1.5.0"),
        // Test target only (#339): the documentation tests read both READMEs a second
        // time with a Markdown parser. The server does not link it.
        .package(url: "https://github.com/swiftlang/swift-markdown.git", from: "0.9.0"),
    ],
    targets: [
        .executableTarget(
            name: "CheWordMCP",
            dependencies: [
                .product(name: "CheMCPKit", package: "che-mcp-kit-swift"),
                .product(name: "OOXMLSwift", package: "ooxml-swift"),
                .product(name: "DocxForm", package: "ooxml-swift"),
                .product(name: "MarkdownSwift", package: "markdown-swift"),
                .product(name: "WordToMD", package: "word-to-md-swift"),
                .product(name: "LaTeXMathSwift", package: "latex-math-swift"),
                .product(name: "Logging", package: "swift-log"),
            ]
        ),
        .testTarget(
            name: "CheWordMCPTests",
            dependencies: [
                "CheWordMCP",
                .product(name: "CheMCPKit", package: "che-mcp-kit-swift"),
                .product(name: "OOXMLSwift", package: "ooxml-swift"),
                .product(name: "DocxForm", package: "ooxml-swift"),
                .product(name: "MarkdownSwift", package: "markdown-swift"),
                .product(name: "LaTeXMathSwift", package: "latex-math-swift"),
                .product(name: "Logging", package: "swift-log"),
                .product(name: "Markdown", package: "swift-markdown"),
            ],
            resources: [
                // che-word-mcp#168: committed boilerplate XML injected into
                // Issue168WordStyleFixture's docx at test time (read by
                // #filePath-relative path, not Bundle.module — declared here
                // only so SwiftPM stops flagging them as "unhandled" files).
                .copy("Fixtures/Issue168WordStyleFixture"),
            ]
        )
    ]
)
