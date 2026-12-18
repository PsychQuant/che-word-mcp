## MODIFIED Requirements

### Requirement: Direct Mode lists match the tools usable with source_path alone

A tool is a Direct Mode tool when it is registered by `allTools`, its input schema has a `source_path` property, and its input schema does not list `doc_id` as required, so that `source_path` names the document in place of `doc_id` without an open session; the tool's other required parameters still apply. The following tools are not Direct Mode tools, and this list of exceptions is closed: `classify_form` and `apply_form`, which the server instructions describe in their own file-to-file section, and `list_custom_xml_parts`, whose handler returns an empty list without reading the document until it is implemented. The section of the server instructions (`WordMCPServer.serverInstructions`) that begins with `## Direct Mode Tools` SHALL name, as backticked identifiers, every Direct Mode tool exactly once and no other tool. In `README.md`, the table under the line that begins with `**` and contains `tools support Direct Mode` SHALL name every Direct Mode tool exactly once and no other tool, and the number at the start of that line SHALL equal the number of Direct Mode tools. The server instructions SHALL NOT state the number of Direct Mode tools as a number followed by `tools`, because the only tool total they may state is the number of tools in `allTools`.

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

#### Scenario: A stub is listed as a Direct Mode tool

- **WHEN** either list names `list_custom_xml_parts`
- **THEN** the documentation test fails and names `list_custom_xml_parts` as a tool that is not a Direct Mode tool
