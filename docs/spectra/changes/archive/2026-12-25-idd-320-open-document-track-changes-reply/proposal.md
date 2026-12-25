## Problem

`open_document` called without `track_changes` always replied "Track changes disabled", also for a document that already had track changes on (issue #320). `open_document` only ever turns track changes on, so such a document stays on and is written back that way; the reply said the opposite. `get_session_state` repeated the `track_changes` argument instead of the document's state, so it disagreed with `get_document_session_state` about the same document.

Spec `che-word-mcp-session-state-api` had the same gap: without the argument, "track changes SHALL remain disabled", and both Scenarios that open a document expected the flag to be false for any file. Spec `che-word-mcp-tool-count-docs` already says that a document that has track changes on keeps them on.

## Root Cause

Two flags were treated as one: the `track_changes` argument of the call (kept as `documentTrackChangesEnforced`), and the flag in the document's own `word/settings.xml`.

## Proposed Solution

- The reply of `open_document` and `track_changes_enabled` of `get_session_state` report the state of the open document.
- MODIFIED requirement "Session state tracks source path, disk hash, mtime, dirty bit, and track-changes flag per open document": `trackChangesEnabled` is the state of the document, not the argument; its first Scenario is limited to a file in which track changes are off.
- MODIFIED requirement "open_document defaults track_changes to false": without the argument the file's own state is kept, and the reply reports it. The Scenario "Default track_changes is off" is limited to a document in which they are off; a new Scenario covers a document in which they are already on.

## Non-Goals

- Reading `<w:trackRevisions/>`, the element Word itself writes, as track changes on. That is PsychQuant/ooxml-swift#227; the test for it skips until that change is in the pinned version.
- `disable_track_changes` on a session opened with `track_changes: true`, where the server turns track changes on again. That behaviour is older than this change and is not touched.

## Success Criteria

Opening a document that already has track changes on, without `track_changes`, gives a reply that says enabled; `get_session_state` returns `track_changes_enabled: true`; the flag is still in the saved file. A document in which they are off still gets the "disabled" reply.

## Impact

- Affected specs: `che-word-mcp-session-state-api` (modified)
- Affected code:
  - Modified: Sources/CheWordMCP/Server.swift, Sources/CheWordMCP/SessionState.swift
  - New: Tests/CheWordMCPTests/Issue320OpenDocumentTrackChangesReplyTests.swift
  - Removed: (none)
