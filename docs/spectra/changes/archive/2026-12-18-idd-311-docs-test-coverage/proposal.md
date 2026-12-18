## Why

The documentation tests of che-word-mcp (issue #306, #308) let several kinds of drift through (issue #311). They are not run before a release. A stale total written as `245 工具` or `245 Tools` is not recognised. The numbers on the sub-table labels of the READMEs (`Core (6):`) are not compared with anything, and a category heading whose count is written in another form is skipped without a word. The version-history check misses a version written as a code span or a link and would refuse a compatibility table elsewhere in a README. The check of the Direct Mode table of `README.md` reads only the first count line, accepts `033` as 33, and reports an indented table or an escaped pipe with a message about something else.

## What Changes

- One rule says what a stated tool total is, and the checks of the server instructions, the skill, `CLAUDE.md`, `server.json` and the manifest all use it.
- A category heading with tool rows must state its count in the documented form; sub-table labels are compared with the rows under them; the category counts add up to the total.
- The version-history check reads only the version history section of each README, and recognises bold, code-span and link forms of a version.
- The Direct Mode table check requires exactly one count line without a leading zero, does not take another line that uses the same words for a count line, reads a table indented by up to three spaces and a cell with an escaped pipe, and reports a row that contains an HTML comment and a count line inside a fenced code block or an HTML comment left open above it.
- The tool section and the version history section accept one written form: a line in another form is refused, not skipped, and a tool row is read only below the header row and the separator row of a table.
- `scripts/release.sh` runs the documentation test classes in its pre-flight, next to the script-pipeline parity tests; two tests run a copy of the script with stand-ins for `swift`, `xcrun` and `gh` to see that a failing pre-flight ends with status 3 before the build.
- `CLAUDE.md` item 3 of the version checklist describes the checks as they now are.

## Non-Goals (optional)

- No tool, handler or server text changes.
- The READMEs themselves are not rewritten: they already satisfy the stricter checks, and a check that fails on them is fixed in the check or reported, not papered over.
- No CI workflow is added; the pre-flight of the release script is the automatic path this change adds.
- No design document: each rule is stated in the requirement it belongs to.
- The items of issue #337 other than the `CLAUDE.md` wording stay there.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `che-word-mcp-tool-count-docs`: five requirements made stricter or more exact, one requirement added for the release pre-flight.

## Impact

- Affected specs: `che-word-mcp-tool-count-docs`
- Affected code:
  - Modified: `Tests/CheWordMCPTests/Issue306ToolCountDocsTests.swift`, `Tests/CheWordMCPTests/Issue308DirectModeListTests.swift`, `scripts/release.sh`, `CLAUDE.md`, `CHANGELOG.md`
  - New: (none)
  - Removed: (none)
