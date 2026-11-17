## ADDED Requirements

### Requirement: Direct Mode lists match the tools usable with source_path alone

A tool is a Direct Mode tool when it is registered by `allTools`, its input schema has a `source_path` property, and its input schema does not list `doc_id` as required, except `classify_form` and `apply_form`, which the server instructions describe in their own file-to-file section. The section of the server instructions (`WordMCPServer.serverInstructions`) that begins with `## Direct Mode Tools` SHALL name, as backticked identifiers, every Direct Mode tool exactly once and no other tool. In `README.md`, the table under the line that begins with `**` and contains `tools support Direct Mode` SHALL name every Direct Mode tool exactly once and no other tool, and the number at the start of that line SHALL equal the number of Direct Mode tools. The server instructions SHALL NOT state the number of Direct Mode tools as a number followed by `tools`, because the only tool total they may state is the number of tools in `allTools`.

#### Scenario: A tool usable with source_path alone is missing from a list

- **WHEN** `allTools` registers `list_content_controls` with an optional `doc_id` and a `source_path` property, and the server instructions' Direct Mode section does not name it
- **THEN** the documentation test fails and names `list_content_controls`

##### Example: Server instructions list every Direct Mode tool

- **GIVEN** `WordMCPServer.serverInstructions` and the tools registered by `allTools`
- **WHEN** the backticked identifiers in the section from `## Direct Mode Tools` to the next level-2 heading are collected
- **THEN** they equal the set of Direct Mode tools, each named once

##### Example: README.md lists every Direct Mode tool

- **GIVEN** `README.md` and the tools registered by `allTools`
- **WHEN** the backticked identifiers in the table under the `tools support Direct Mode` line are collected and the number at the start of that line is read
- **THEN** the identifiers equal the set of Direct Mode tools, each named once, and the number equals the size of that set

### Requirement: Server instructions state the track-changes default of open_document

The server instructions SHALL NOT state that `open_document` enables track changes by default. Where the instructions describe opening a document for editing, they SHALL say that track changes stay off unless `track_changes: true` is passed, which is the default of the `track_changes` parameter of `open_document`.

#### Scenario: The instructions claim track changes are on by default

- **WHEN** the server instructions contain `track changes enabled by default`
- **THEN** the documentation test fails

##### Example: Server instructions state that track changes are off by default

- **GIVEN** `WordMCPServer.serverInstructions`
- **WHEN** it is searched for `track changes enabled by default` and for `track_changes: true`
- **THEN** the first is not found and the second is found
