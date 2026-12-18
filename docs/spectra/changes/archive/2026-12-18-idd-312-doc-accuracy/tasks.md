## 1. Tests first

- [x] 1.1 Add `Tests/CheWordMCPTests/Issue312DocAccuracyTests.swift` with a test for the Example "Direct Mode row of the server instructions" (marker `spec-example: che-word-mcp-tool-count-docs / Direct Mode row of the server instructions`); run it and see it fail on the current row
- [x] 1.2 Add a test for the Example "Lines that name Direct Mode" (marker `spec-example: che-word-mcp-tool-count-docs / Lines that name Direct Mode`); see it fail on the current heading of `README.md`, on the feature lines of both READMEs and on the workflow heading of the server instructions
- [x] 1.3 Add a test for the Example "Description of replace_content_control_content" (marker `spec-example: che-word-mcp-insertion-tools / Description of replace_content_control_content`); see it fail on the current description
- [x] 1.4 In `Tests/CheWordMCPTests/ContentControlToolsTests.swift`, add a test for the Example "XML declaration after leading whitespace" (marker `spec-example: che-word-mcp-insertion-tools / XML declaration after leading whitespace`). The behaviour exists already, so this test passes before any change; it records the check the corrected requirement states
- [x] 1.5 Rename the MARK comment in `Tests/CheWordMCPTests/Issue308DirectModeListTests.swift` to "Requirement: Direct Mode lists match the tools using source_path instead of doc_id"

## 2. Wording

- [x] 2.1 `Sources/CheWordMCP/Server.swift`, `serverInstructions`: rewrite the Direct Mode row of the mode table (no "read-only", last cell points to the `Direct Mode Tools` section) add one sentence to the Direct Mode subsection saying that `export_markdown` and `export_script` write an output file, and drop "Read-only" from the heading of the Direct Mode workflow; test 1.1 passes
- [x] 2.2 `Sources/CheWordMCP/Server.swift`: description of `replace_content_control_content` names the deny list and its four checks; the handler's doc comment says deny list; test 1.3 passes
- [x] 2.3 `README.md`: the Dual-Mode Access feature line, the Direct Mode heading and paragraph, the heading of the Direct Mode block in the CLAUDE.md sample, the Content Controls feature line, and the rows of `insert_image_watermark`, `set_columns`, `apply_form`, `replace_content_control_content`
- [x] 2.4 `README_zh-TW.md`: the Dual-Mode feature line (test 1.2 passes with 2.3) and the rows of `insert_image_watermark`, `set_columns`, `apply_form`, `replace_content_control_content`
- [x] 2.5 `CLAUDE.md`: rewrite item 3 of the version checklist so that it lists what `Issue306ToolCountDocsTests` checks (tool tables, category numbers, totals, the "N MCP Tools" line and the comparison table of both READMEs, no version history table, the `server.json` description, stale totals in the server instructions, the skill and this file) and states that the `mcpb/manifest.json` description may name no version and no tool count at all

## 3. Whole suite

- [x] 3.1 Run `swift test --resolver-fingerprint-checking warn`; every test passes, including `Issue306ToolCountDocsTests` and `Issue308DirectModeListTests`
