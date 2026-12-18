## Why

The first verify round of issue #311 found that the documentation checks did things the requirement does not state, and left out things it does. A line such as `Remember (2):` under a level-3 heading without tool rows was checked as a sub-table label. A heading written with a tab after its `#` characters was not read as a heading. A heading that states a count and has no tool row was no longer checked, which the earlier requirement did. The requirement said that a label in another form is refused, yet a label in bold, in full-width brackets or with a decimal number passed unread; so did a table row whose first cell names no tool, and a table of a single line.

## What Changes

- Sub-table labels are read only under a category heading that has tool rows; under it, a label-like line that is not a sub-table label is refused. Under a heading without tool rows such a line is prose.
- A heading is its `#` characters followed by a space or a tab.
- A level-3 heading that states a count is checked even when it has no tool row.
- Below the separator row every table row names a tool; a table has at least two lines; a refused line that starts with `|` stays a line of its table.
- A version row is recognised in the other emphasis forms, with a capital `V`, and inside a quote.
- The Direct Mode check reports a table indented by four spaces once; the test of a passing pre-flight sees the script end with the status of the stand-in build.
- The opening sentence of the requirement says what the rules cover and no more.

## Non-Goals (optional)

- No tool, handler or server text changes; the READMEs are not rewritten.
- The cases recorded in issue #339 (a Markdown parser in place of rules for lines, underlined headings, HTML blocks) stay there.
- No design document: each rule is stated in the requirement it belongs to.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `che-word-mcp-tool-count-docs`: four requirements made exact where the first verify round found them looser or wider than the checks.

## Impact

- Affected specs: `che-word-mcp-tool-count-docs`
- Affected code:
  - Modified: `Tests/CheWordMCPTests/Issue306ToolCountDocsTests.swift`, `Tests/CheWordMCPTests/Issue308DirectModeListTests.swift`, `CLAUDE.md`, `CHANGELOG.md`
  - New: (none)
  - Removed: (none)
