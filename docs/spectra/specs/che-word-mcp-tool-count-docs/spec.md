# che-word-mcp-tool-count-docs Specification

## Purpose

User-facing documents of che-word-mcp state how many tools the server offers and list them. This capability keeps those statements equal to the tools the server registers (`allTools`), and lets `swift test` fail when they drift apart.

## Requirements

### Requirement: README tool tables list every registered tool once

`README.md` and `README_zh-TW.md` SHALL each contain a tool section whose tables, taken together, name every tool in `allTools` exactly once in their first column, and SHALL NOT name a tool that `allTools` does not register. The tool section of `README.md` SHALL start at the heading `## Available Tools` and the one of `README_zh-TW.md` at the heading `## 可用工具`; it SHALL end at the next level-2 heading.

#### Scenario: A registered tool is missing from a README table

- **WHEN** `allTools` registers a tool whose name does not appear in the first column of any tool table of a README
- **THEN** the documentation test fails and names the missing tool and the README

#### Scenario: A README table names an unregistered tool

- **WHEN** the first column of a README tool table names a tool that `allTools` does not register
- **THEN** the documentation test fails and names that tool

##### Example: README.md lists each registered tool once

- **GIVEN** the tools registered by `allTools`
- **WHEN** the first-column tool names of every table in the tool section of `README.md` are collected
- **THEN** each registered tool is collected exactly once and no other name is collected

##### Example: README_zh-TW.md lists each registered tool once

- **GIVEN** the tools registered by `allTools`
- **WHEN** the first-column tool names of every table in the tool section of `README_zh-TW.md` are collected
- **THEN** each registered tool is collected exactly once and no other name is collected

---
### Requirement: README tool counts agree with the tables and the server

In each README, every level-3 heading inside the tool section that states a count of tools SHALL state the number of tool rows in the tables under it, and the heading of the tool section SHALL state the number of tools in `allTools`. `README.md` writes a category count as `(N tools` and the total as `(N Total)`; `README_zh-TW.md` writes a category count as `(N 個` and the total as `（共 N 個）`.

#### Scenario: A category heading states a stale count

- **WHEN** a category heading states a count different from the number of tool rows under it
- **THEN** the documentation test fails and names the heading, the stated count and the row count

##### Example: README.md headings agree with their tables

- **GIVEN** `README.md` whose tool section heading is `## Available Tools (248 Total)` and `allTools` registers 248 tools
- **WHEN** each category heading such as `### Document Management (6 tools)` is compared with the rows under it
- **THEN** every stated count equals its row count and the total equals 248

##### Example: README_zh-TW.md headings agree with their tables

- **GIVEN** `README_zh-TW.md` whose tool section heading is `## 可用工具（共 248 個）` and `allTools` registers 248 tools
- **WHEN** each category heading such as `### 文件管理 (6 個)` is compared with the rows under it
- **THEN** every stated count equals its row count and the total equals 248

---
### Requirement: README totals outside the tool section match the server

Outside the tool section, each README SHALL state the total number of tools only as the number of tools in `allTools`. This covers the feature line written as `**N MCP Tools**` in `README.md` and `**N MCP 工具**` in `README_zh-TW.md`, and the comparison-table row labelled `Tools Count` in `README.md` and `工具數量` in `README_zh-TW.md`, whose last cell is the che-word-mcp total.

#### Scenario: The feature line keeps an old total

- **WHEN** the feature line of `README.md` reads `**234 MCP Tools**` and `allTools` registers 248 tools
- **THEN** the documentation test fails and names the README and the stale number

##### Example: README feature line and comparison table state the registered total

- **GIVEN** `README.md`, `README_zh-TW.md` and the tools registered by `allTools`
- **WHEN** every `N MCP Tools` or `N MCP 工具` phrase and the last cell of the `Tools Count` or `工具數量` row are read
- **THEN** each number equals the number of tools in `allTools`

---
### Requirement: Version history is kept only in the changelog

`README.md` and `README_zh-TW.md` SHALL NOT keep a version history table. Each SHALL point to `CHANGELOG.md` for the history of releases.

#### Scenario: A README keeps its own version table

- **WHEN** a README contains a table row that starts with a version such as `| v4.0.0 |`, `| **v4.0.0** |` or `| 4.10.0 |`
- **THEN** the documentation test fails

##### Example: Version history points to CHANGELOG

- **GIVEN** `README.md` and `README_zh-TW.md`
- **WHEN** each is searched for a table row starting with a version number and for a link to `CHANGELOG.md`
- **THEN** neither has such a row and both link to `CHANGELOG.md`

---
### Requirement: Manifest description names no version or tool count

The `description` field of `mcpb/manifest.json` SHALL NOT contain a version number (such as `v3.17.8` or `4.10.0`) or a count of tools, because it is shown on the Claude Desktop extensions page and is not updated by the release checks.

#### Scenario: The description names a release

- **WHEN** the `description` of `mcpb/manifest.json` contains a version number or a number followed by `tools`
- **THEN** the documentation test fails

##### Example: Manifest description names no version or count

- **GIVEN** `mcpb/manifest.json`
- **WHEN** its `description` is searched for a version number and for a tool count
- **THEN** neither is found

---
### Requirement: No stale tool total in instructions, skill or developer notes

The server instructions returned at MCP `initialize` (`WordMCPServer.serverInstructions`), `skills/che-word-mcp/SKILL.md`, `CLAUDE.md` and the `description` of `server.json` SHALL NOT state a total number of tools other than the number of tools in `allTools`. A phrase of a number followed by `tools` (or `個工具`) counts as a stated total.

#### Scenario: The instructions state an old total

- **WHEN** the server instructions contain `148 tools` and `allTools` registers 248 tools
- **THEN** the documentation test fails and names the stale number

##### Example: Server instructions state no stale tool total

- **GIVEN** `WordMCPServer.serverInstructions` and the tools registered by `allTools`
- **WHEN** every number followed by `tools` in the instructions is collected
- **THEN** each collected number equals the number of tools in `allTools`

##### Example: Skill description and CLAUDE.md state no stale tool total

- **GIVEN** `skills/che-word-mcp/SKILL.md`, `CLAUDE.md` and the tools registered by `allTools`
- **WHEN** every number followed by `tools` or `個工具` in those files is collected
- **THEN** each collected number equals the number of tools in `allTools`

##### Example: server.json description states no stale tool total

- **GIVEN** the `description` of `server.json` and the tools registered by `allTools`
- **WHEN** every number followed by `tools` in it is collected
- **THEN** each collected number equals the number of tools in `allTools`

---
### Requirement: Direct Mode lists match the tools using source_path instead of doc_id

A tool is a Direct Mode tool when it is registered by `allTools`, its input schema has a `source_path` property, and its input schema does not list `doc_id` as required, so that `source_path` names the document in place of `doc_id` without an open session; the tool's other required parameters still apply. The following tools are not Direct Mode tools, and this list of exceptions is closed: `classify_form` and `apply_form`, which the server instructions describe in their own file-to-file section, and `list_custom_xml_parts`, whose handler returns an empty list without reading the document until it is implemented. The section of the server instructions (`WordMCPServer.serverInstructions`) that begins with `## Direct Mode Tools` SHALL name, as backticked identifiers, every Direct Mode tool exactly once and no other tool. In `README.md`, one line SHALL read exactly `**N tools support Direct Mode:**`, where N is the number of Direct Mode tools, and the first non-blank lines after it SHALL be a Markdown table that ends at a blank line or at the end of the file: a header row whose two cells are `Category` and `Tools`, a separator row, and one row per category with each category named once, every row written between a leading and a trailing `|` with exactly two cells. The backticked identifiers in the `Tools` cells of the category rows SHALL name every Direct Mode tool exactly once and no other tool. The server instructions SHALL NOT state the number of Direct Mode tools as a number followed by `tools`, because the only tool total they may state is the number of tools in `allTools`.

#### Scenario: A tool using source_path instead of doc_id is missing from a list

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

---
### Requirement: Server instructions state the track-changes default of open_document

The server instructions SHALL NOT state that `open_document` enables track changes by default. Where the instructions describe opening a document for editing, they SHALL say that `open_document` turns track changes on only when `track_changes: true` is passed, and that a document that already has track changes on keeps them on, because the default of the `track_changes` parameter is false and `open_document` never turns track changes off.

#### Scenario: The instructions claim track changes are on by default

- **WHEN** the server instructions contain `track changes enabled by default`
- **THEN** the documentation test fails

##### Example: Server instructions state when open_document turns track changes on

- **GIVEN** `WordMCPServer.serverInstructions`
- **WHEN** the line that contains `` `open_document` → get doc_id `` is read
- **THEN** that line contains `track changes are turned on only if you pass` followed by `` `track_changes: true` `` and contains `a document that already has track changes on keeps them on`, and the instructions do not contain `track changes enabled by default`

---
### Requirement: Direct Mode is not described as read-only

`export_markdown` and `export_script` are Direct Mode tools and write output files, and some tools that take `source_path` are not Direct Mode tools. In the server instructions (`WordMCPServer.serverInstructions`), the mode table is the first Markdown table after the heading `## Two Modes of Operation`. The row of that table whose first cell is `**Direct Mode**` SHALL name the section `Direct Mode Tools` in its last cell, and SHALL contain neither the text `Tools that take` nor the text `read-only`, in any letter case. In the server instructions, `README.md` and `README_zh-TW.md`, a line that contains `Direct Mode` SHALL contain neither `read-only`, in any letter case, nor `唯讀`.

#### Scenario: The mode table calls Direct Mode read-only

- **WHEN** the Direct Mode row of the mode table in the server instructions contains `Quick read-only access`
- **THEN** the documentation test fails and quotes that row

##### Example: Direct Mode row of the server instructions

- **GIVEN** `WordMCPServer.serverInstructions`
- **WHEN** the row whose first cell is `**Direct Mode**` is read from the first table after `## Two Modes of Operation`
- **THEN** its last cell contains `Direct Mode Tools`, and the row, compared in lower case, contains neither `tools that take` nor `read-only`

#### Scenario: A line calls Direct Mode read-only

- **WHEN** a line of the server instructions, `README.md` or `README_zh-TW.md` contains `Direct Mode` and also `read-only` or `唯讀`
- **THEN** the documentation test fails and quotes that line

##### Example: Lines that name Direct Mode

- **GIVEN** `WordMCPServer.serverInstructions`, `README.md` and `README_zh-TW.md`
- **WHEN** every line that contains `Direct Mode` is read
- **THEN** each of the three texts has at least one such line, and none of them contains `read-only`, compared in lower case, or `唯讀`
