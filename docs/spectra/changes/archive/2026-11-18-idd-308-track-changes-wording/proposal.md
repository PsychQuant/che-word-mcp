## Problem

The requirement "Server instructions state the track-changes default of open_document" makes the instructions say that track changes stay off unless `track_changes: true` is passed. That is false for a document whose settings already turn track changes on: reading the document keeps them on, and `open_document` only ever turns track changes on, never off. The Example that pins the sentence only checks that the old phrase is gone and that `track_changes: true` appears somewhere, so another wrong wording would also pass.

## Root Cause

The requirement described the default of the `track_changes` parameter as if it were the state of the opened document.

## Proposed Solution

MODIFIED requirement: the instructions say that `open_document` turns track changes on only when `track_changes: true` is passed, and that a document that already has track changes on keeps them on. The Example reads the Common Workflows line that describes `open_document` and checks for both statements.

## Non-Goals

- The reply of `open_document`, which says track changes are disabled even when the document keeps them on, is handler behaviour and is tracked in a separate issue.
- No change to any tool's schema or behaviour.

## Success Criteria

The Common Workflows line for `open_document` contains both statements, the instructions do not contain `track changes enabled by default`, and the test fails if either statement is removed.

## Impact

- Affected specs: `che-word-mcp-tool-count-docs` (modified)
- Affected code:
  - Modified: Sources/CheWordMCP/Server.swift, Tests/CheWordMCPTests/Issue308DirectModeListTests.swift
  - New: (none)
  - Removed: (none)
