The `swift test` run on macOS is tracked in the checklist of the pull request, not here.

## 1. Tests

- [x] 1.1 Scenario "A document that already has track changes on keeps them on": add `Tests/CheWordMCPTests/Issue320OpenDocumentTrackChangesReplyTests.swift` with a document whose `word/settings.xml` has track changes on, once spelled `<w:trackChanges/>` and once `<w:trackRevisions/>`; it checks the reply, `get_session_state`, `get_document_session_state` and the saved file
- [x] 1.2 Scenarios "Default track_changes is off" and "Opt-in track_changes preserves prior-version behavior": the same file checks the reply and `get_session_state` for a document in which track changes are off, opened with and without `track_changes: true`
- [x] 1.3 Requirement "Session state tracks source path, disk hash, mtime, dirty bit, and track-changes flag per open document": the same file checks that `get_session_state` follows `enable_track_changes` and `disable_track_changes`
- [x] 1.4 The fixture accepts either spelling of the flag from the writer, so that the tests of 1.1 keep testing the spelling they name after ooxml-swift is updated

## 2. Behaviour

- [x] 2.1 `Sources/CheWordMCP/Server.swift`: the reply of `openDocument` and `sessionStateView` read `isTrackChangesEnabled()` of the open document
- [x] 2.2 `Sources/CheWordMCP/SessionState.swift`: the comment of `SessionStateView` names where `trackChangesEnabled` comes from
