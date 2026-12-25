## 1. Tests

Each test carries the marker `spec-example: che-word-mcp-tool-count-docs / <Example title>`. The tests were written together with the rules; the mutation run of task 3.1 is the evidence that they can fail.

- [x] 1.1 `Issue306ToolCountDocsTests`: tests for "Heading written with several spaces or tabs", "Refused header row of a table", "Header row that names a tool", "Total inside a comment in the section heading", "Tool section inside a fenced code block opened above it", "Version rows with brackets or backslashes", "Fenced code block inside the version history section" and "Version history section inside a fenced code block opened above it"; "Label-like lines that are not labels", "Text directly under a tool table", "Text that is not the link", "CHANGELOG link inside a code span of three lines", "Version history section with CRLF line ends", "Tool section with CRLF line ends" and "Forms that are stated tool totals" cover the new forms
- [x] 1.2 `Issue308DirectModeListTests`: tests for "Count line followed by a line separator character" "No-break space directly under the table" and "Direct Mode table with CRLF line ends"
- [x] 1.3 The test of the release fixture also inherits a `BASH_ENV`, which must not be read

## 2. Checks and notes

- [x] 2.1 The tool-section check finds its heading after any spaces or tabs, reports a refused header row once, and reads a label that lost its colon by its brackets
- [x] 2.2 The version-history check removes marks instead of parsing links, and takes one form for the link to the changelog; whole-line patterns end at the end of the line
- [x] 2.3 A stated tool total accepts `MCP` and `個` in either order
- [x] 2.4 `CLAUDE.md` item 3 and `CHANGELOG.md` describe the rules as they now are

## 3. Evidence

- [x] 3.1 Each rule of group 2 taken out of the check in turn makes a marked test fail
- [x] 3.2 `swift test --resolver-fingerprint-checking warn`: every test passes
- [x] 3.3 The pre-flight line of `scripts/release.sh` run by hand on a detached worktree of the commit that holds the final checks: the five classes run with 0 failures
