## 1. Test

- [x] 1.1 Example "Separator row with one cell": in `Tests/CheWordMCPTests/Issue308DirectModeListTests.swift`, move the README check into a static function that takes the README text and returns the stated count, the tools collected and the problems found, keeping its current checks; add `testReadmeCheckReportsARowWithoutTwoCells` with the marker `spec-example: che-word-mcp-tool-count-docs / Separator row with one cell`, which runs the function on the Example's README text. Verification: the new test fails before task 2.1, because the current separator check accepts `| --- |`.

## 2. Check

- [x] 2.1 Requirement "Direct Mode lists match the tools usable with source_path alone" (README format): the function splits every table row into cells, reports a header whose cells are not `Category` and `Tools`, a separator row whose cells are not runs of `-` with optional `:`, and any row without exactly two cells, and collects tools from the second cell only; `testReadmeListsEveryDirectModeTool` (Example "README.md lists every Direct Mode tool") uses it on `README.md` and asserts no problem. Verification: `swift test --filter 'Issue308DirectModeListTests|Issue306ToolCountDocsTests'` passes.
