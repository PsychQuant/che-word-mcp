## 1. Tests first

Every test below carries the marker `spec-example: che-word-mcp-tool-count-docs / <Example title>`. The checks first get their new entry points (static functions that return the problems they find) so that the tests compile. Each new test was seen to fail before the rule it exercises existed: the tests of `Issue306ToolCountDocsTests` by putting the check back to its old behaviour, the tests of `Issue308DirectModeListTests` against the check before it was changed, and every rule added later by taking that one rule out of the check (a mutation run that names, for each rule, the marked test that fails).

- [x] 1.1 `Issue306ToolCountDocsTests`: tests for the Examples "Forms that are stated tool totals" and "Forms that are not stated tool totals", one assertion for each row of the two tables
- [x] 1.2 `Issue306ToolCountDocsTests`: tests on the synthetic tool sections of the Examples "Heading written with a singular noun", "Headings that state no count in the documented form", "Category heading that counts one row too many", "Label that counts one row too many", "Chinese sub-table label", "Escaped pipe in a first cell", "Blank line between the separator row and a tool row", "Table without a separator row", "Separator row with fewer cells than the header row", "Tool section inside a comment opened above it", "Total that the categories do not reach", "Tool row before the first category heading", "Tool row before the first sub-table label", "Two tools in one first cell", "Lines the tool section does not allow" and "Total written with another noun"; and the test of "Sub-table labels of both READMEs agree with their tables" on the two READMEs
- [x] 1.3 `Issue306ToolCountDocsTests`: tests for the version history Examples "Version written as a code span or a link", "Version rows in plain and bold forms", "Version row without a leading pipe", "CHANGELOG link inside an HTML block", "Version history section inside a comment opened above it", "Two version history sections", "Compatibility table after the section", "Indented heading ends the section", "CHANGELOG link above the section", "CHANGELOG link only inside an HTML comment", "Text that is not the link" and "Indented copy of the heading"
- [x] 1.4 `Issue308DirectModeListTests`: tests for "Second count line under the table", "Other lines that use the words of the count line", "Count written with a leading zero", the Examples of a count line inside a fenced code block or an HTML comment, "Indented table", "Table indented by four spaces", "Escaped pipe in a cell" and "Tool named inside an HTML comment"
- [x] 1.5 `Issue308DirectModeListTests`: test for "Category named twice". The check reported this before the change, so this test passed from the start; it records a behaviour that had no test on a synthetic README, and it fails when that rule is taken out of the check
- [x] 1.6 `Issue306ToolCountDocsTests`: test for "Pre-flight filter of the release script"; it fails while `scripts/release.sh` has no `PREFLIGHT_TESTS` assignment

## 2. Checks

- [x] 2.1 `Issue306ToolCountDocsTests.statedTotals` implements the stated-tool-total rule of the requirement and is used for the server instructions, the skill, `CLAUDE.md`, `server.json` and the manifest; the existing tests on those texts still pass
- [x] 2.2 The tool-section check refuses a line written in a form the section does not allow, reads tool rows only below the header row and a separator row with as many cells as the header row, refuses a tool section whose heading stands inside a fenced code block or an HTML comment left open above it, counts tool rows (a row counts once), and reports a category heading without the documented count form, a tool row before the first level-3 heading or before the first sub-table label of its category, a first cell that names more than one tool, a sub-table label whose number differs from its rows, a section heading without the documented total form, and category counts that do not add up to the total
- [x] 2.3 The version-history check reads only the version history section, requires exactly one, requires the link in the form the requirement states, refuses a comment opener, a fenced code block or a line starting with `<` inside the section, refuses a section whose heading stands inside a fenced code block or an HTML comment left open above it, and recognises a version in bold, in a code span, in a link, and in a row without a leading pipe
- [x] 2.4 `checkDirectModeTable` reports more than one count line and nothing else, does not take another line that uses the same words for a count line, refuses a leading zero, reports a fenced code block or an HTML comment left open before the count line, reads a table indented by up to three spaces and a cell with an escaped pipe, and names a row that contains an HTML comment

## 3. Release pre-flight

- [x] 3.1 `scripts/release.sh` keeps the pre-flight classes in `PREFLIGHT_TESTS='…'` and passes `"$PREFLIGHT_TESTS"` to `--filter`; test 1.6 passes, and so do the two tests that run a copy of the script with stand-ins ("Failing pre-flight stops the release before the build", "Passing pre-flight is followed by the build")
- [x] 3.2 Run the pre-flight line by hand against a detached worktree of the commit that holds the final checks and script (the commits after it change only this checklist and archive the change): `git worktree add --detach`, then `swift test --package-path <tree> --filter "$PREFLIGHT_TESTS"` with the value the script assigns; see the five classes run with 0 failures, and remove the worktree

## 4. Notes for maintainers

- [x] 4.1 `CLAUDE.md` item 3 of the version checklist lists the checks as they now are, and the paragraph under the checklist names the pre-flight; `CHANGELOG.md` gets an entry under Unreleased

## 5. Whole suite

- [x] 5.1 `swift test --resolver-fingerprint-checking warn`: every test passes
