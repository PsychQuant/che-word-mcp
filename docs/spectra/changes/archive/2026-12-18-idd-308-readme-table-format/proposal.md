## Problem

The README check of the Direct Mode list asks for more than its requirement states and lets through a table that does not render. It matches the count line as a whole line and requires a separator row, while the requirement only says the line begins with `**` and contains `tools support Direct Mode`. Yet a separator row such as `| --- |` under the two-column header `| Category | Tools |` still passes, although GitHub-flavoured Markdown does not render a table whose separator row has a different number of cells from its header.

## Root Cause

The requirement does not state the format of the README count line and table, so the test's format checks have no specification, and the separator check is a regular expression over the whole row that does not count cells.

## Proposed Solution

MODIFIED requirement "Direct Mode lists match the tools usable with source_path alone": `README.md` has one line that reads exactly `**N tools support Direct Mode:**`, followed by a Markdown table whose header cells are `Category` and `Tools`, a separator row and one row per category, every row with exactly two cells; the tools are collected from the `Tools` cells only. A Scenario and Example for a separator row with one cell. The test moves the README check into a function over a string, splits rows into cells, and runs it on `README.md` and on a synthetic README.

## Non-Goals

- The other lists and markers of Direct Mode tools in `README.md`, `README_zh-TW.md` and `docs/two_mode.md` (#319).
- The wording "usable with source_path alone" in the requirement title (#312).

## Success Criteria

The synthetic README whose separator row is `| --- |` makes the check report that row, and fails before the test change; `README.md` passes; `swift test --filter 'Issue308DirectModeListTests|Issue306ToolCountDocsTests'` passes.

## Impact

- Affected specs: `che-word-mcp-tool-count-docs` (modified)
- Affected code:
  - Modified: Tests/CheWordMCPTests/Issue308DirectModeListTests.swift
  - New: (none)
  - Removed: (none)
