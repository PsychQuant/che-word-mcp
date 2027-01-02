## MODIFIED Requirements

### Requirement: Session state tracks source path, disk hash, mtime, dirty bit, and track-changes flag per open document

The `che-word-mcp` server SHALL maintain per-`doc_id` session metadata covering: (a) `sourcePath: String` — file path from which the doc was read; (b) `diskHash: Data` — SHA256 of file bytes as of last successful read or write; (c) `diskMtime: Date` — file modification timestamp as of last successful read or write; (d) `isDirty: Bool` — true iff in-memory doc has been mutated since last write; (e) `trackChangesEnabled: Bool` — whether edit tools emit tracked revisions, which is the state of the open document itself (`WordDocument.isTrackChangesEnabled()`) and not the `track_changes` argument that `open_document` received. Implementation MAY use separate parallel dictionaries keyed by `doc_id` (matching the existing Server.swift pattern for `documentOriginalPaths` / `documentDirtyState` / `documentAutosave` / `documentTrackChangesEnforced`) or a single struct — either satisfies the requirement. A read-only `SessionStateView` struct SHALL be used for tool response serialization.

Every handler that mutates the document SHALL set the session's `isDirty` to `true`. Every successful `save_document` / `finalize_document` SHALL refresh `diskHash` + `diskMtime` from the just-written file and set `isDirty` to `false`.

#### Scenario: Opening a document initializes session metadata with hash and mtime

- **WHEN** `open_document(path: "doc.docx", doc_id: "d1")` is called on an existing .docx file in which track changes are off
- **THEN** `get_session_state(doc_id: "d1")` returns `source_path == "doc.docx"`, `disk_hash_hex == SHA256(fileBytes) hex`, `disk_mtime_iso8601 == file's modification date ISO8601`, `is_dirty == false`, `track_changes_enabled == false` (default per separate requirement)

#### Scenario: Mutation flips isDirty

- **WHEN** `insert_paragraph(doc_id: "d1", text: "x")` is called after `open_document`
- **THEN** `get_session_state(doc_id: "d1")` returns `is_dirty == true` and `disk_hash_hex` still equals the on-open value (not yet re-hashed — disk hasn't been written)

#### Scenario: Save resets dirty and refreshes hash

- **WHEN** `save_document(doc_id: "d1", path: "d1.docx")` succeeds after one or more mutations
- **THEN** `get_session_state(doc_id: "d1")` returns `is_dirty == false`, `disk_hash_hex == SHA256(newly-written bytes) hex`, `disk_mtime_iso8601 == freshly-written file's mtime`

### Requirement: open_document defaults track_changes to false

The `che-word-mcp` server's `open_document` MCP tool SHALL accept an optional `track_changes: Bool` parameter defaulting to `false`. When `true`, the server SHALL enable track changes on the opened document (equivalent to calling `enable_track_changes` immediately after open). When `false` or absent, `open_document` SHALL leave track changes as the file has them: a document in which they are off stays off, and a document in which they are already on stays on, because `open_document` never turns track changes off. Whether track changes are on is what `WordDocument.isTrackChangesEnabled()` returns for the file that was read; until the pinned ooxml-swift reads `<w:trackRevisions/>` (PsychQuant/ooxml-swift#227), a file that turns them on with that element counts as off here. The reply SHALL report the state of the document after opening: it SHALL contain `Track changes enabled` when track changes are on, and `Track changes disabled` only when they are off. This is a BREAKING change from prior versions where track changes was enabled unconditionally.

#### Scenario: Default track_changes is off

- **WHEN** `open_document(path: "doc.docx", doc_id: "d1")` is called without `track_changes` argument on a document in which track changes are off
- **THEN** `openDocuments["d1"].trackChangesEnabled == false`, the reply contains `Track changes disabled`, and edits subsequently made via other tools do NOT produce `<w:ins>` / `<w:del>` revision marks

#### Scenario: A document that already has track changes on keeps them on

- **WHEN** `open_document(path: "doc.docx", doc_id: "d1")` is called without `track_changes` argument on a document in which track changes are already on
- **THEN** the reply contains `Track changes enabled` and does not contain `Track changes disabled`
- **AND** `get_session_state(doc_id: "d1")` returns `track_changes_enabled == true`, the same state that `get_document_session_state(doc_id: "d1")` reports
- **AND** after `save_document`, track changes are still on in `word/settings.xml` of the saved file

#### Scenario: Opt-in track_changes preserves prior-version behavior

- **WHEN** `open_document(path: "doc.docx", doc_id: "d1", track_changes: true)` is called
- **THEN** `openDocuments["d1"].trackChangesEnabled == true` and subsequent edits are recorded as tracked revisions
