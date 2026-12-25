## Why

The third verify round of issue #311 found no check that passes a wrong README, but two places where the requirement and the check say different things. A tool section heading that is refused was still compared with the number of registered tools when the real README is read. The requirement refuses a link to the changelog after any open fenced code block, while its own Examples and the check read only the lines of the section. Several rules for that link also had no test of their own.

## What Changes

- The total in the section heading is compared with the tools the server registers in the same place as the other counts, so a refused heading gives one problem on every path.
- The link to the changelog is read from the lines of its section only; its line may hold an HTML comment after the link, which is reported on its own. The commas and periods before it are ASCII.
- A line of the version history section that starts with `<` is refused without calling it an HTML block.
- A line of that section that breaks two rules gives one problem for each, also a fence that holds a comment opener: the requirement said one, the check gave two, and the requirement is the one changed, because both problems are true of the line.
- A table of one line is followed by a blank line or a heading too. A line refused for standing directly under a table is not read as a label as well.
- Two numbers too large to hold are never taken for equal.
- The message for a line that starts with three backticks or tildes says that, not that it opens a code block.
- A label whose number is too large to hold is reported without another number in its place.
- The rules for the lines above and below the link, for a comment open before it, for indented lines and for an indented heading each get a test of their own.

## Non-Goals (optional)

- No tool, handler or server text changes; the READMEs are not rewritten.
- Labels written as headings or with underscores stay unchecked; they are recorded in issue #339.
- No design document: each rule is stated in the requirement it belongs to.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `che-word-mcp-tool-count-docs`: two requirements corrected where the third verify round found them and their checks apart.

## Impact

- Affected specs: `che-word-mcp-tool-count-docs`
- Affected code:
  - Modified: `Tests/CheWordMCPTests/Issue306ToolCountDocsTests.swift`, `CLAUDE.md`, `CHANGELOG.md`
  - New: (none)
  - Removed: (none)
