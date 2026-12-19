## Why

The second verify round of issue #311 found one place where the documentation checks refuse a README the requirement allows, and several where a README passes that should not. A section heading with two spaces after its `#` characters was not found. A version whose link text holds brackets, a count line followed by a line separator character, and a label that lost its colon and has a decimal number or a link in its brackets passed unread. The reason the requirement gave for refusing lines directly under a table was not true of list items.

## What Changes

- A heading may have any number of spaces or tabs after its `#` characters, for the heading that starts the tool section too.
- A version row is recognised after `[`, emphasis marks, backticks and backslashes are removed, so brackets in or after the link text no longer matter.
- The link to `CHANGELOG.md` has one form, `[CHANGELOG.md](CHANGELOG.md)` in a paragraph of one line that begins with a letter, so that no other text can pass for it.
- A blank line is an empty line or one of spaces and tabs, as GFM has it; the heading of the tool section follows the rules for its lines.
- A README with CRLF line ends is read as one with LF line ends.
- A count line ends at its last character; a line separator after it is reported.
- A label that lost its colon is recognised with a decimal number and with brackets of its own.
- A refused header row gives one problem, not a second one about its separator row; no row is read from a table whose header row names a tool.
- A stated tool total may name `個` before `MCP`.
- The rule for the line directly under a table keeps its effect and states its reason correctly.

## Non-Goals (optional)

- No tool, handler or server text changes; the READMEs are not rewritten.
- A Markdown parser in place of rules for lines stays in issue #339.
- No design document: each rule is stated in the requirement it belongs to.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `che-word-mcp-tool-count-docs`: four requirements corrected where the second verify round found them or their checks wrong.

## Impact

- Affected specs: `che-word-mcp-tool-count-docs`
- Affected code:
  - Modified: `Tests/CheWordMCPTests/Issue306ToolCountDocsTests.swift`, `Tests/CheWordMCPTests/Issue308DirectModeListTests.swift`, `CLAUDE.md`, `CHANGELOG.md`
  - New: (none)
  - Removed: (none)
