## 1. Test

- [x] 1.1 Example "Server instructions state when open_document turns track changes on": in `Tests/CheWordMCPTests/Issue308DirectModeListTests.swift`, replace the track-changes test with one carrying the marker `spec-example: che-word-mcp-tool-count-docs / Server instructions state when open_document turns track changes on`; it finds exactly one line of `WordMCPServer.serverInstructions` containing `` `open_document` → get doc_id `` and asserts the two statements of the Example on that line, and asserts the old phrase is absent. Verification: the test fails on the current line (it lacks both statements).

## 2. Documentation

- [x] 2.1 Requirement "Server instructions state the track-changes default of open_document": the Common Workflows line for `open_document` in `WordMCPServer.serverInstructions` (`Sources/CheWordMCP/Server.swift`) reads `` 1. `open_document` → get doc_id (track changes are turned on only if you pass `track_changes: true`; a document that already has track changes on keeps them on) ``. Verification: the test of task 1.1 passes and `swift test --filter 'Issue308DirectModeListTests|Issue306ToolCountDocsTests'` passes.
