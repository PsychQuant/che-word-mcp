## 1. Tests first

Each test carries the marker `spec-example: che-word-mcp-tool-count-docs / <Example title>`. Each rule below is taken out of the check in turn and the named test is seen to fail (a mutation run); the tests were written together with the rules, so this run is the evidence that each test can fail.

- [x] 1.1 `Issue306ToolCountDocsTests`: tests for "Heading that states a count and has no tool row", "Heading written with a tab", "Chinese heading written with full-width brackets", "Label-like lines that are not labels", "Label-like line under a heading without tool rows", "Row below the separator row that names no tool", "Table of one line", "Refused row inside a table", "Refused second row of a table", "Text directly under a tool table", "Label that starts with a hash mark", "Version rows in other emphasis forms and in a quote" and "Compatibility table under a heading written with a tab"
- [x] 1.2 `Issue308DirectModeListTests`: "Indented table" also runs with three spaces; "Table indented by four spaces" expects exactly one problem; the two tests of forms that are read are named for reading, not for reporting
- [x] 1.3 `Issue306ToolCountDocsTests`: "Passing pre-flight is followed by the build" expects the script to end with status 7, the status of the stand-in build

## 2. Checks

- [x] 2.1 The tool-section check reads labels only under a heading that has tool rows and refuses a label-like line there that is not a sub-table label; reads a heading written with a tab; checks a heading that states a count and has no tool row; refuses a row below the separator row that names no tool, a table of one line and a line directly under a table that is neither blank nor a heading; keeps a refused line that starts with `|` in its table and reads no row when that line is its first or second; finds the section under a heading written with a tab; reads a label-like line that lost its colon as label-like
- [x] 2.2 The version-history check removes `*`, `_`, `~` and backticks, accepts `V`, sets a leading `>` aside, and ends the section at a level-2 heading written with a tab
- [x] 2.3 `checkDirectModeTable` does not report a missing blank line when it found no table
- [x] 2.4 The release fixture hands its child processes a closed list of inherited variables (`PATH`, `HOME`, `TMPDIR`, `LANG`, `DEVELOPER_DIR`), so that no `GIT_` variable, `BASH_ENV`, exported bash function or `SHELLOPTS` reaches them

## 3. Notes for maintainers

- [x] 3.1 `CLAUDE.md` item 3 and `CHANGELOG.md` describe the rules as they now are; `CLAUDE.md` no longer says how many tests run the release script

## 4. Whole suite and pre-flight

- [x] 4.1 `swift test --resolver-fingerprint-checking warn`: every test passes
- [x] 4.2 The pre-flight line of `scripts/release.sh` run by hand on a detached worktree of the commit that holds the final checks: the five classes run with 0 failures
