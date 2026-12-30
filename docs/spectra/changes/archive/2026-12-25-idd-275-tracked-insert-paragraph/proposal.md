## Why

`insert_paragraph` wrote plain text even when the caller had turned track changes on (issue #275). In Word the paragraph then looked like the original author's own writing. It also ignored the formatting of the paragraph it was placed next to. And when a bulk accept or reject could not resolve a revision, the tool still reported all of them as done.

The behaviour was built before this repository kept specs, so the specs have no requirement for it.

## What Changes

- `insert_paragraph` writes a tracked insertion (runs and paragraph mark, one revision id) in a session that opted in to track changes, for every way of placing the paragraph. New optional arguments `author` and `date`; the result names the revision id.
- `insert_paragraph` placed by `after_text` or `before_text` without `style` takes the formatting Word's Enter would give the new paragraph. New optional argument `inherit_format`, default `true`. This changes untracked calls too.
- `open_document(track_changes: true)` sets the default author also on a file that is already in review mode; `enable_track_changes` refuses an author that XML cannot store.
- The opt-in and its author stay in place across `revert_to_disk`, `reload_from_disk` and `recover_from_autosave`.
- `accept_all_revisions`, `reject_all_revisions` and the `all: true` forms of `accept_revision` and `reject_revision` resolve revisions one at a time and name the ones they kept, with the reason.

## Non-Goals (optional)

- No indent parameters on `insert_paragraph` or `set_paragraph_format` (issue #278).
- No editing inside a tracked insertion (issues #276, #293), and no check of text parameters for characters XML cannot store (issue #294).
- Rejecting an inserted paragraph mark whose paragraph keeps content that cannot join the next paragraph is still refused (PsychQuant/ooxml-swift#230). This change makes the refusal visible in the bulk tools.
- Three results of accept and reject that ooxml-swift 3.22.0 reports as done stay as they are, for the single calls and the bulk calls: a format change read from a file (`w:rPrChange`, `w:pPrChange`) keeps its markup in the saved file, the text of a rejected deletion stays in `w:delText` (issue #291), and the text of a tracked move (`w:moveFrom`, `w:moveTo`) stays in both places.
- Changes that ooxml-swift 3.22.0 does not read as revisions stay in the file, are not listed by `get_revisions` and are not in the counts of the bulk tools: a deleted or moved paragraph mark (`w:del`, `w:moveFrom`, `w:moveTo` in the `w:rPr` of the mark) and an inserted or deleted table row (`w:ins`, `w:del` in `w:trPr`).
- Finding a revision by its id instead of a stored paragraph index (issue #280) came with ooxml-swift 3.20.0; this change adds tests of it through the MCP tools.
- No design document: the choices (session opt-in decides, Word's Enter rules) were made on issue #275.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `che-word-mcp-tracked-changes-tools`: requirements added for the tracked insertion of `insert_paragraph`, the author of the session, and the report of the bulk accept and reject tools.
- `che-word-mcp-insertion-tools`: requirement added for the formatting `insert_paragraph` takes from the anchor paragraph.
- `che-word-mcp-session-state-api`: requirement added on keeping the opt-in when a session reads its document again.

## Impact

- Affected specs: `che-word-mcp-tracked-changes-tools`, `che-word-mcp-insertion-tools`, `che-word-mcp-session-state-api`
- Affected code:
  - Modified: `Sources/CheWordMCP/Server.swift`, `README.md`, `README_zh-TW.md`, `CHANGELOG.md`
  - New: `Tests/CheWordMCPTests/Issue275InsertParagraphTrackChangesTests.swift`
  - Removed: (none)
