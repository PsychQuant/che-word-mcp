## 1. Test

- [x] 1.1 Scenario "A stub is listed as a Direct Mode tool": in `Tests/CheWordMCPTests/Issue308DirectModeListTests.swift`, add `list_custom_xml_parts` to the set of tools excluded from the Direct Mode set (next to `classify_form` and `apply_form`), with a comment naming the stub and #321. Verification: `swift test --filter Issue308DirectModeListTests` fails on the current lists and names `list_custom_xml_parts` as extra in both, and the `README.md` count check reports 34 against 33.

## 2. Documentation

- [x] 2.1 Requirement "Direct Mode lists match the tools usable with source_path alone": remove `list_custom_xml_parts` from the `## Direct Mode Tools` section of `WordMCPServer.serverInstructions` (`Sources/CheWordMCP/Server.swift`) and from the `README.md` table, and change the `README.md` line to `**33 tools support Direct Mode:**`. Verification: `swift test --filter 'Issue308DirectModeListTests|Issue306ToolCountDocsTests'` passes.
