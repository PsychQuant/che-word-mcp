## MODIFIED Requirements

### Requirement: Direct Mode lists match the tools usable with source_path alone

A tool is a Direct Mode tool when it is registered by `allTools`, its input schema has a `source_path` property, and its input schema does not list `doc_id` as required, so that `source_path` names the document in place of `doc_id` without an open session; the tool's other required parameters still apply. The following tools are not Direct Mode tools, and this list of exceptions is closed: `classify_form` and `apply_form`, which the server instructions describe in their own file-to-file section, and `list_custom_xml_parts`, whose handler returns an empty list without reading the document until it is implemented. The section of the server instructions (`WordMCPServer.serverInstructions`) that begins with `## Direct Mode Tools` SHALL name, as backticked identifiers, every Direct Mode tool exactly once and no other tool. In `README.md`, one line SHALL read exactly `**N tools support Direct Mode:**`, where N is the number of Direct Mode tools, and the first non-blank lines after it SHALL be a Markdown table that ends at a blank line or at the end of the file: a header row whose two cells are `Category` and `Tools`, a separator row, and one row per category with each category named once, every row written between a leading and a trailing `|` with exactly two cells. The backticked identifiers in the `Tools` cells of the category rows SHALL name every Direct Mode tool exactly once and no other tool. The server instructions SHALL NOT state the number of Direct Mode tools as a number followed by `tools`, because the only tool total they may state is the number of tools in `allTools`.

#### Scenario: A tool usable with source_path alone is missing from a list

- **WHEN** `allTools` registers `list_content_controls` with an optional `doc_id` and a `source_path` property, and the server instructions' Direct Mode section does not name it
- **THEN** the documentation test fails and names `list_content_controls`

##### Example: Server instructions list every Direct Mode tool

- **GIVEN** `WordMCPServer.serverInstructions` and the tools registered by `allTools`
- **WHEN** the backticked identifiers in the section from `## Direct Mode Tools` to the next level-2 heading are collected
- **THEN** they equal the set of Direct Mode tools, each named once

##### Example: README.md lists every Direct Mode tool

- **GIVEN** `README.md` and the tools registered by `allTools`
- **WHEN** the line `**N tools support Direct Mode:**` is found and the table under it is split into cells
- **THEN** N equals the number of Direct Mode tools, the header cells are `Category` and `Tools`, every row has two cells, and the backticked identifiers in the `Tools` cells equal the set of Direct Mode tools, each named once

#### Scenario: A stub is listed as a Direct Mode tool

- **WHEN** either list names `list_custom_xml_parts`
- **THEN** the documentation test fails and names `list_custom_xml_parts` as a tool that is not a Direct Mode tool

#### Scenario: A row of the README table does not have two cells

- **WHEN** a row of the table under the `**N tools support Direct Mode:**` line does not have exactly two cells
- **THEN** the documentation test fails and names that row

##### Example: Separator row with one cell

- **GIVEN** a README whose lines are `**1 tools support Direct Mode:**`, a blank line, `| Category | Tools |`, `| --- |` and ``| Read content | `get_text` |``
- **WHEN** its Direct Mode table is checked
- **THEN** the check reports the row `| --- |` as not having two cells

#### Scenario: The README table is not followed by a blank line

- **WHEN** a non-blank line directly follows the last row of the table under the `**N tools support Direct Mode:**` line
- **THEN** the documentation test fails and names that line

##### Example: Text directly under the table

- **GIVEN** a README whose lines are `**1 tools support Direct Mode:**`, a blank line, `| Category | Tools |`, `|---|---|`, ``| Read content | `get_text` |`` and `` `list_images` too ``
- **WHEN** its Direct Mode table is checked
- **THEN** the check reports the line `` `list_images` too `` as not ending the table with a blank line
