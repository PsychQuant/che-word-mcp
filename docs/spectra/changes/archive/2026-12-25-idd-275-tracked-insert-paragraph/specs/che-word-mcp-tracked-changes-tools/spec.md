## ADDED Requirements

### Requirement: insert_paragraph writes a tracked insertion in a session that opted in to track changes

A session opts in to track changes through `open_document` or `create_document` with `track_changes: true`, or through `enable_track_changes`; `disable_track_changes` ends the opt-in. The review-mode setting stored in the file does not count as opting in.

In a session that opted in, `insert_paragraph` SHALL write the new paragraph as a tracked insertion for every way of placing it: `into_table_cell`, `after_image_id`, `after_text`, `before_text`, `index`, and appending when no anchor is given. In any other session it SHALL write the paragraph without revision markup.

A tracked insertion is one revision: every run of the new paragraph SHALL be wrapped in `<w:ins>`, and the paragraph mark SHALL carry `<w:ins/>` as the first child of `<w:rPr>` in `<w:pPr>`, both with the same id, author and date. The result text SHALL end with `as a tracked insertion (revision id N)`, where N is that id.

The tool SHALL accept two optional arguments for a tracked insertion: `author`, which defaults to the session's author when it is absent or empty, and `date`, an ISO 8601 date-time with a time zone and without fractional seconds (`2026-10-01T00:00:00Z`), which defaults to the current time. When the insertion is tracked, the tool SHALL return an error and leave the document unchanged when `author` or `date` is not a string, when `author` contains a character that XML 1.0 cannot store (a control character below U+0020 other than tab, line feed and carriage return, or U+FFFE or U+FFFF), or when `date` does not have that form. When the insertion is not tracked, both arguments SHALL be ignored, whatever their type.

#### Scenario: Paragraph inserted in a session that opted in

- **WHEN** `insert_paragraph` is called in a session on which `enable_track_changes(author: "Editor B")` was called
- **THEN** the saved paragraph is a tracked insertion by "Editor B"

##### Example: Tracked insertion after an anchor text

- **GIVEN** a document whose first paragraph reads "Alpha paragraph.", opened with `track_changes: true`, and `enable_track_changes(author: "Editor B")`
- **WHEN** `insert_paragraph(after_text: "Alpha paragraph.", text: "New paragraph.")` is called and the document is saved
- **THEN** the new paragraph has its run inside `<w:ins w:id="N" w:author="Editor B" …>` and `<w:ins w:id="N" w:author="Editor B" …/>` in the `<w:rPr>` of its `<w:pPr>`

##### Example: Paragraph after an image in a new document

- **GIVEN** `create_document(track_changes: true)` and an image inserted with `insert_image_from_path`
- **WHEN** `insert_paragraph(after_image_id: <the id of the image>, text: "Caption.")` is called and the document is saved
- **THEN** the result contains `as a tracked insertion (revision id ` and the paragraph is a tracked insertion by `CheWordMCP`

#### Scenario: The file is in review mode and the session did not opt in

- **WHEN** a document whose settings turn track changes on is opened without `track_changes: true` and `insert_paragraph` is called
- **THEN** the new paragraph carries no `<w:ins>`

##### Example: Review mode in the file only

- **GIVEN** a document whose `word/settings.xml` turns track changes on, opened with `track_changes: false`
- **WHEN** `insert_paragraph(after_text: "Alpha paragraph.", text: "New paragraph.")` is called and the document is saved
- **THEN** the new paragraph contains no `<w:ins`

#### Scenario: The opt-in was ended

- **WHEN** `disable_track_changes` was called in a session that had opted in, and `insert_paragraph` is called afterwards
- **THEN** the result names no revision id, also after `revert_to_disk`

##### Example: Insert after disable_track_changes

- **GIVEN** a session opened with `track_changes: true` on which `disable_track_changes` was called
- **WHEN** `insert_paragraph` is called, then `revert_to_disk`, then `insert_paragraph` again
- **THEN** neither result contains `revision id`

#### Scenario: Invalid author or date

- **WHEN** `insert_paragraph` is called in a session that opted in, with an `author` that contains U+0001 or U+FFFF, or with a `date` that is the number 5 or has fractional seconds
- **THEN** the tool returns an error

##### Example: Author with a character XML cannot store

- **GIVEN** a session on which `enable_track_changes(author: "Editor B")` was called
- **WHEN** `insert_paragraph` is called with `author` equal to `Bad`, U+FFFF and `Name`
- **THEN** the result is an error

##### Example: Date with fractional seconds

- **GIVEN** a session on which `enable_track_changes(author: "Editor B")` was called
- **WHEN** `insert_paragraph` is called with `date: "2026-10-01T08:00:00.000Z"`, then with `date: "2026-10-01T08:00:00+08:00"`, and the document is saved
- **THEN** the first result is an error that contains `must have the form 2026-10-01T00:00:00Z`, and the paragraph of the second call has `w:date="2026-10-01T00:00:00Z"` on its runs and its mark

##### Example: Author and date in an untracked insertion

- **GIVEN** a session opened with `track_changes: false`
- **WHEN** `insert_paragraph` is called with `author: 42` and `date: 5`
- **THEN** the paragraph is inserted and the result is not an error

### Requirement: Opting in to track changes sets the author of the session

`open_document` and `create_document` with `track_changes: true` SHALL set the session's author to `CheWordMCP`. `open_document` SHALL do so also when the file itself already turns track changes on, because the file does not carry an author. `enable_track_changes` SHALL set the session's author to its `author` argument, or to `Unknown` when the argument is absent, and SHALL return an error when that argument contains a character that XML 1.0 cannot store, as defined for `insert_paragraph`.

#### Scenario: Opting in on a file that is already in review mode

- **WHEN** `open_document(track_changes: true)` is called on a document whose settings turn track changes on, and a paragraph is inserted
- **THEN** the insertion is not attributed to "Unknown"

##### Example: Default author on a file in review mode

- **GIVEN** a document whose `word/settings.xml` turns track changes on, opened with `track_changes: true`
- **WHEN** `insert_paragraph` is called without `author` and the document is saved
- **THEN** the new paragraph contains `<w:ins` and does not contain `w:author="Unknown"`

#### Scenario: Author with a control character

- **WHEN** `enable_track_changes` is called with an `author` that contains U+0001
- **THEN** the tool returns an error

### Requirement: Bulk accept and reject report the revisions they keep

`accept_all_revisions`, `reject_all_revisions`, and `accept_revision` and `reject_revision` with `all: true` SHALL resolve the revisions of every part of the document (body, headers, footers, footnotes and endnotes) one at a time. A revision that cannot be resolved SHALL stay in the document and SHALL NOT stop the others.

With M the number of revisions of the document before the call, the result SHALL read `Accepted M revision(s)` or `Rejected M revision(s)` when every revision was resolved. Otherwise it SHALL read `Accepted N of M revision(s); K left pending:` or `Rejected N of M revision(s); K left pending:`, followed by one line `  [id] reason` for each revision that was kept, where the reason is the message that `accept_revision` or `reject_revision` gives for that id. The two calls that do the same thing SHALL give the same result text.

#### Scenario: One revision cannot be rejected

- **WHEN** a document has a revision that `reject_revision` refuses and one that it can reject, and `reject_all_revisions` is called
- **THEN** the second is rejected, the first stays, and the result names the id of the first and the reason

##### Example: Reason of a kept revision

- **GIVEN** a document with revision 5, an inserted paragraph mark whose paragraph keeps text and is followed by a table, and revision 6, a deletion
- **WHEN** `reject_all_revisions`, or `reject_revision(all: true)`, is called
- **THEN** the result is `Rejected 1 of 2 revision(s); 1 left pending:` and a second line made of two spaces, `[5] ` and the message `reject_revision(revision_id: 5)` returns, without its leading `Error: `

##### Example: Revision in a header

- **GIVEN** the document of the previous Example with a third revision, an insertion in the header
- **WHEN** `reject_all_revisions` is called
- **THEN** the result starts with `Rejected 2 of 3 revision(s); 1 left pending:`

#### Scenario: Every revision is resolved

- **WHEN** every revision can be accepted and `accept_all_revisions` or `accept_revision(all: true)` is called
- **THEN** the result states the number of revisions and no revision markup is left

##### Example: Two revisions accepted

- **GIVEN** the document with revisions 5 and 6 of the Example "Reason of a kept revision"
- **WHEN** `accept_all_revisions`, or `accept_revision(all: true)`, is called and the document is saved
- **THEN** the result is `Accepted 2 revision(s)` and `word/document.xml` contains neither `<w:ins` nor `<w:del`
