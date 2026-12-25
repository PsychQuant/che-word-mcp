## 1. Tests

Each test carries the marker `spec-example: che-word-mcp-tool-count-docs / <Example title>`. The tests were written together with the rules; the mutation run of task 3.1 is the evidence that they can fail.

- [x] 1.1 `Issue306ToolCountDocsTests`: tests for "Total that differs from the registered tools", "Total and counts too large to hold", "Label directly under a tool table", "Label directly under a table of one line", "Label with a number too large to hold", "CHANGELOG link with text directly above or below it", "CHANGELOG link after a comment that stays open", "CHANGELOG link with a comment after it", "Indented line that starts with a less-than sign", "Fence line that holds a comment opener" and "Heading with four leading spaces does not end the section"; "Total inside a comment in the section heading" also gives the number of registered tools, and "Text that is not the link" covers a full-width comma; "Lines the tool section does not allow" compares the reason given for each line

## 2. Checks and notes

- [x] 2.1 The comparison with the registered tools moves into the count check, behind the rule that refuses the heading; every caller has to give the number or say there is none
- [x] 2.2 The link check drops the condition on comments in its own line; the messages for a `<` line and for a number too large to hold say what was read
- [x] 2.3 `CLAUDE.md` item 3 and `CHANGELOG.md` describe the rules as they now are

## 3. Evidence

- [x] 3.1 These rules taken out of the check one at a time each make a marked test fail: the refused heading, the registered total, the line above the link, the line below it, an open comment before it, a comment after it, the indented `<` line, the four-space heading, the label under a table, two numbers too large to hold, each refused form of line and the number too large to hold
- [x] 3.2 `swift test --resolver-fingerprint-checking warn`: every test passes
- [x] 3.3 The pre-flight line of `scripts/release.sh` run by hand on a detached worktree of the commit that holds the final checks: the five classes run with 0 failures
