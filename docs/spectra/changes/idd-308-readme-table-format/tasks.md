## 1. Test

- [x] 1.1 Example "Separator row with one cell": in `Tests/CheWordMCPTests/Issue308DirectModeListTests.swift`, move the README check into a static function that takes the README text and returns the stated count, the tools collected and the problems found, keeping its current checks; add `testReadmeCheckReportsARowWithoutTwoCells` with the marker `spec-example: che-word-mcp-tool-count-docs / Separator row with one cell`, which runs the function on the Example's README text. Verification: the new test fails before task 2.1, because the current separator check accepts `| --- |`.

- [x] 1.2 Example "Text directly under the table": add `testReadmeCheckReportsTextDirectlyUnderTheTable` with the marker `spec-example: che-word-mcp-tool-count-docs / Text directly under the table`, which runs the function on the Example's README text. Verification: the test fails before task 2.2, because the check stops at the first line that does not start with `|` without reporting it.

## 2. Check

- [x] 2.1 Requirement "Direct Mode lists match the tools usable with source_path alone" (README format): the function splits every table row into cells, reports a header whose cells are not `Category` and `Tools`, a separator row whose cells are not runs of one or more `-` with optional `:`, and any row without exactly two cells, and collects tools from the second cell only; `testReadmeListsEveryDirectModeTool` (Example "README.md lists every Direct Mode tool") uses it on `README.md` and asserts no problem. Verification: `swift test --filter 'Issue308DirectModeListTests|Issue306ToolCountDocsTests'` passes.
- [x] 2.2 Requirement "Direct Mode lists match the tools usable with source_path alone" (table end and categories): the function reports a non-blank line directly after the last `|` row, a category cell that is empty or repeated, and accepts a separator cell of a single `-`. Verification: the tests of tasks 1.1 and 1.2 pass, and so does the filter of task 2.1.
