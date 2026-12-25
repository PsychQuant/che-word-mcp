## MODIFIED Requirements

### Requirement: Server instructions state the track-changes default of open_document

The server instructions SHALL NOT state that `open_document` enables track changes by default. Where the instructions describe opening a document for editing, they SHALL say that `open_document` turns track changes on only when `track_changes: true` is passed, and that a document that already has track changes on keeps them on, because the default of the `track_changes` parameter is false and `open_document` never turns track changes off.

#### Scenario: The instructions claim track changes are on by default

- **WHEN** the server instructions contain `track changes enabled by default`
- **THEN** the documentation test fails

##### Example: Server instructions state when open_document turns track changes on

- **GIVEN** `WordMCPServer.serverInstructions`
- **WHEN** the line that contains `` `open_document` → get doc_id `` is read
- **THEN** that line contains `track changes are turned on only if you pass` followed by `` `track_changes: true` `` and contains `a document that already has track changes on keeps them on`, and the instructions do not contain `track changes enabled by default`
