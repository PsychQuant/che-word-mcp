## 1. Tests first

Every test below carries the marker `spec-example: che-word-mcp-tool-count-docs / <Example title>` and is run once before the check it exercises is changed, to see it fail. The checks get their new entry points first, with their present behaviour, so that the new tests compile.

- [x] 1.1 `Issue306ToolCountDocsTests`: tests for the Examples "Forms that are stated tool totals" and "Forms that are not stated tool totals" (one assertion per table row); both fail on the present `(\d+)\s?tools` rule
- [x] 1.2 `Issue306ToolCountDocsTests`: tests for "Heading written with a singular noun" and "Label that counts one row too many" on the synthetic tool sections of the Examples, and "Sub-table labels of both READMEs agree with their tables" on the two READMEs; all three fail while headings without the documented form are skipped and labels are not read
- [x] 1.3 `Issue306ToolCountDocsTests`: tests for "Version written as a code span or a link" and "Compatibility table after the section"; both fail on the present whole-file row pattern
- [x] 1.4 `Issue308DirectModeListTests`: tests for "Second count line under the table", "Count written with a leading zero", "Indented table", "Escaped pipe in a cell" and "Tool named inside an HTML comment"; all five fail on the present check
- [x] 1.5 `Issue308DirectModeListTests`: test for "Category named twice". The check reports this already, so the test passes before any change; it records a behaviour that had no test on a synthetic README
- [x] 1.6 `Issue306ToolCountDocsTests`: test for "Pre-flight filter of the release script"; fails while `scripts/release.sh` has no `PREFLIGHT_TESTS` assignment

## 2. Checks

- [x] 2.1 `Issue306ToolCountDocsTests.statedTotals` implements the stated-tool-total rule of the requirement and is used for the server instructions, the skill, `CLAUDE.md`, `server.json` and the manifest; tests 1.1 pass and the five existing tests on those texts still pass
- [x] 2.2 The tool-section check reports a category heading without the documented count form, a tool row before the first level-3 heading, a sub-table label whose number differs from its rows, and category counts that do not add up to the total; tests 1.2 pass and the two existing heading tests still pass
- [x] 2.3 The version-history check reads only the version history section, requires exactly one, and recognises bold, code-span and link forms; tests 1.3 pass and "Version history points to CHANGELOG" still passes
- [x] 2.4 `checkDirectModeTable` requires exactly one line with `tools support Direct Mode`, refuses a leading zero, and names an indented row, an escaped pipe and an HTML comment; tests 1.4 and 1.5 pass and the three existing synthetic tests still pass

## 3. Release pre-flight

- [x] 3.1 `scripts/release.sh` keeps the pre-flight classes in `PREFLIGHT_TESTS='…'` and passes `"$PREFLIGHT_TESTS"` to `--filter`; test 1.6 passes
- [ ] 3.2 Run the new pre-flight line by hand against a detached worktree of HEAD (`git worktree add --detach`, then `swift test --package-path <tree> --filter "$PREFLIGHT_TESTS"`), see the five classes run with 0 failures, and remove the worktree

## 4. Notes for maintainers

- [x] 4.1 `CLAUDE.md` item 3 of the version checklist lists the checks as they now are (stated tool totals by the one rule, category headings and sub-table labels, version history section, release pre-flight); `CHANGELOG.md` gets an entry under Unreleased

## 5. Whole suite

- [ ] 5.1 `swift test --resolver-fingerprint-checking warn`: every test passes
