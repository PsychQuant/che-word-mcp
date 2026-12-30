## 1. Tracked insertion

- [x] 1.1 `insert_paragraph` calls `insertParagraphAsRevision` for every anchor kind when the session opted in; `author` and `date` arguments; the result names the revision id. Requirement "insert_paragraph writes a tracked insertion in a session that opted in to track changes". Verification: the tests marked with its Examples in `Tests/CheWordMCPTests/Issue275InsertParagraphTrackChangesTests.swift`
- [x] 1.2 Session state for the opt-in and its author, set by `open_document`, `create_document`, `enable_track_changes` and `disable_track_changes`, removed when the session closes. Requirement "Opting in to track changes sets the author of the session"
- [x] 1.3 `revert_to_disk`, `reload_from_disk` and `recover_from_autosave` apply the opt-in to the document they read. Requirement "The track-changes opt-in of a session survives reading the document again"
- [x] 1.4 A `date` that the parser does not read is refused with the form it reads. Verification: the test of the Example "Date with fractional seconds" fails before this task

## 2. Formatting

- [x] 2.1 `inherit_format` and the rules of Word's Enter for `after_text` and `before_text`. Requirement "insert_paragraph takes the formatting Word's Enter would give the new paragraph"

## 3. Bulk accept and reject

- [x] 3.1 The four bulk calls resolve revisions one at a time and list the kept ones. Requirement "Bulk accept and reject report the revisions they keep"
- [x] 3.2 The reason of a kept revision is the message of the single call, not the Swift name of the error. Verification: the test of the Example "Reason of a kept revision" fails before this task

## 4. Documentation

- [x] 4.1 Tool descriptions of `insert_paragraph`, `enable_track_changes`, `open_document`, `create_document` and the four accept and reject tools; the rows of `insert_paragraph`, `enable_track_changes`, `accept_all_revisions` and `reject_all_revisions` in both READMEs; `CHANGELOG.md`

## 5. Whole suite

- [x] 5.1 The whole suite on Linux against ooxml-swift 3.22.0, without the test files that need Apple frameworks: the tests that fail are the same ones that fail for `main` there. The run on macOS is an open item of the pull request
