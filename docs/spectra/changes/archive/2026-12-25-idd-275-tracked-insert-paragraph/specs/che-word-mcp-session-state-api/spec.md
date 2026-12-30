## ADDED Requirements

### Requirement: The track-changes opt-in of a session survives reading the document again

When a session has opted in to track changes, `revert_to_disk`, `reload_from_disk` and `recover_from_autosave` SHALL leave the opt-in and the session's author in place: the document they read SHALL have track changes on with that author. When the session has not opted in, or the opt-in was ended by `disable_track_changes`, these tools SHALL NOT turn track changes on.

#### Scenario: Insert after revert_to_disk

- **WHEN** `enable_track_changes(author: "Editor B")` was called, then `revert_to_disk`, then `insert_paragraph`
- **THEN** the new paragraph is a tracked insertion by "Editor B"

##### Example: Opt-in after revert_to_disk

- **GIVEN** a document opened with `track_changes: false`, `enable_track_changes(author: "Editor B")`, and `revert_to_disk`
- **WHEN** `insert_paragraph(after_text: "Alpha paragraph.", text: "After revert.")` is called and the document is saved
- **THEN** the result contains `revision id` and the new paragraph contains `w:author="Editor B"`

##### Example: Opt-in after reload_from_disk

- **GIVEN** a document opened with `track_changes: false`, `enable_track_changes(author: "Editor B")`, and `reload_from_disk(force: true)`
- **WHEN** `insert_paragraph(after_text: "Alpha paragraph.", text: "After reload.")` is called and the document is saved
- **THEN** the new paragraph contains `<w:ins` and `w:author="Editor B"`

##### Example: Opt-in after recover_from_autosave

- **GIVEN** a document with an autosave file next to it, opened with `track_changes: false`, `enable_track_changes(author: "Editor B")`, and `recover_from_autosave(discard_changes: true)`
- **WHEN** `insert_paragraph(after_text: "Alpha paragraph.", text: "After recover.")` is called and the document is saved
- **THEN** the result contains `revision id` and the new paragraph contains `w:author="Editor B"`
