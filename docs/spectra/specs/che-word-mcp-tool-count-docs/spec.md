# che-word-mcp-tool-count-docs Specification

## Purpose

User-facing documents of che-word-mcp state how many tools the server offers and list them. This capability keeps those statements equal to the tools the server registers (`allTools`), keeps the wording about Direct Mode and about the track-changes default of `open_document` in line with what the server does, and lets `swift test` and the release pre-flight fail when they drift apart.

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

Inside the tool section, the lines the check reads are written in one form, and each rule of this requirement says what is refused; a line that no rule names is prose and is not read. The rules for lines are these: a line that contains `|` SHALL start with `|` and, trailing spaces aside, end with a `|` that is not escaped (a `|` directly after a `\` is an escaped pipe: it belongs to its cell and does not end it); a line whose first character other than a space or tab is `#` SHALL start with that `#` (a heading is its `#` characters from the first column followed by one or more spaces or tabs and then its text: this holds for the level-2 heading that starts the section, for the one that ends it and for a level-3 heading); no line SHALL contain `<!--`; and no line SHALL start, leading spaces or tabs aside, with three backticks or three tildes. The rules for lines hold for the heading of the tool section too. A blank line is an empty line or a line of spaces and tabs only. The heading of the tool section SHALL NOT stand inside a fenced code block or an HTML comment that the lines before it leave open, the two being read as the requirement "Direct Mode lists match the tools using source_path instead of doc_id" reads them. A table is a run of consecutive lines that start with `|`: its first line is a header row, its second line SHALL be a separator row (every cell dashes, with an optional colon at either end) with as many cells as the header row, and its rows follow, and when the second line is not such a separator row no tool row is read from that table; a line that names a tool in its first cell SHALL NOT be the first line of a table. A table SHALL have at least two lines: a header row with no line of the table after it is refused. Below the separator row, every row of a table SHALL name a tool in its first cell, so that the rows a reader sees are the rows counted. A refused line that starts with `|` is still a line of its table, and when it is the first or second line of the table no tool row is read from that table; nor is one read from a table whose first line names a tool. The separator row is not compared with a header row that is refused. Lines end at a line feed or a carriage return and a line feed. The line directly under the last line of a table, a table of one line included, SHALL be blank or a heading: GFM reads a line of text there as a row of the table. The rule refuses every other line there, a list item or a quote that would end the table included, so that the check need not know what ends a table.

The first cell of a table row is the text between its leading `|` and the next `|` that is not escaped. A tool row is a row of a table of the tool section, below the header row and the separator row, whose first cell names a tool as a backticked identifier; the first cell of a tool row SHALL name exactly one tool, and a tool row counts once however many tools its first cell names. In each README, every level-3 heading inside the tool section that has at least one tool row under it is a category heading; it SHALL state a count of tools, and that count SHALL be the number of tool rows under it. A level-3 heading that has no tool row under it and states a count in the form of its README is a category heading too: its count SHALL be the number of tool rows under it, which is zero. A level-3 heading that has no tool row and states no such count is not a category heading, and a label-like line under it is not read. `README.md` writes a category count as `(N tools`, not directly followed by an ASCII letter, and `README_zh-TW.md` writes it as `(N 個`, where N is written in the digits `0` to `9`; a category heading that states no count in that form, such as `(1 tool)`, `(6 Tools)`, `(6 toolsets)` or `（6 個）`, does not satisfy this requirement. No tool row SHALL come before the first level-3 heading of the tool section. The heading of the tool section SHALL state the number of tools in `allTools`, written as `(N Total)` in `README.md` and as `（共 N 個）` in `README_zh-TW.md`, and the counts of the category headings SHALL add up to that number. A number of 9223372036854775807 or more agrees with no count and with no other number, however it is written.

Under a category heading that has tool rows, a line that is neither a table row nor a heading is label-like when, trailing `*` characters, spaces and tabs set aside, it either ends with `:` or `：` and contains `(` or `（` directly followed by a digit, ASCII or full-width, or ends with the bracket that closes such an opening one, with nothing between the two but a number (digits, ASCII or full-width, which may have decimal parts after a `.`), alone or followed by a comma and any text, or none, which may hold brackets of its own; an ASCII bracket is closed by an ASCII one and a full-width bracket by a full-width one (a label that lost its colon). A line that starts with `#` and is not a heading is such a line like any other. A label-like line SHALL be a sub-table label: it ends, trailing spaces and tabs set aside, with `:` or `：` and contains `(` directly followed by a number written in the digits `0` to `9` and then `)`, `,` or `，`, such as `Core (6):`, `Advanced (5, **v3.11.0**):` or `基本 (6)：`. A sub-table label SHALL state the number of tool rows between it and the next sub-table label, the next level-3 heading or the end of the tool section, whichever comes first. When a category has at least one sub-table label, no tool row of that category SHALL come before its first sub-table label.

#### Scenario: A category heading states a stale count

- **WHEN** a category heading states a count different from the number of tool rows under it
- **THEN** the documentation test fails and names the heading, the stated count and the row count

##### Example: README.md headings agree with their tables

- **GIVEN** `README.md` and the number N of tools that `allTools` registers
- **WHEN** the heading of its tool section, written like `## Available Tools (248 Total)`, and each category heading, written like `### Document Management (6 tools)`, are checked against the tool rows under them
- **THEN** the check reports no problem and the total the section heading states is N

##### Example: README_zh-TW.md headings agree with their tables

- **GIVEN** `README_zh-TW.md` and the number N of tools that `allTools` registers
- **WHEN** the heading of its tool section, written like `## 可用工具（共 248 個）`, and each category heading, written like `### 文件管理 (6 個)`, are checked against the tool rows under them
- **THEN** the check reports no problem and the total the section heading states is N

##### Example: Category heading that counts one row too many

- **GIVEN** a tool section whose lines are `## Available Tools (2 Total)`, `### Forms (2 tools)`, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem: `### Forms (2 tools)` states 2 but has 1 tool row

##### Example: Heading that states a count and has no tool row

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|`, ``| `apply_form` | Tidy a form |``, `### Legacy (5 tools)` and `Moved elsewhere.`, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports `### Legacy (5 tools)` as stating 5 with 0 tool rows

##### Example: Tool section with CRLF line ends

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, each ended by a carriage return and a line feed, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports no problem and the only tool read from the section is `apply_form`

##### Example: Heading written with a tab

- **GIVEN** a README whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|`, ``| `apply_form` | Tidy a form |``, a blank line, `## Next`, `| Tool | Description |`, `|---|---|` and ``| `classify_form` | Read a form |``, each heading written with a tab in place of the space after its `#` characters
- **WHEN** the counts of its tool section are checked with the `README.md` forms, the section being looked for as the checks of the two READMEs look for it
- **THEN** the check reports no problem, and the only tool read from the section is `apply_form`

##### Example: Heading written with several spaces or tabs

- **GIVEN** a README whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, the space after the `#` characters of both headings replaced in turn by two spaces, a space and a tab, and a tab and a space
- **WHEN** the counts of its tool section are checked with the `README.md` forms, the section being looked for as the checks of the two READMEs look for it
- **THEN** in each case the check reports no problem and the only tool read from the section is `apply_form`

#### Scenario: A category heading states its count in another form

- **WHEN** a level-3 heading of the tool section has tool rows under it and states no count in the form `(N tools` (`README.md`) or `(N 個` (`README_zh-TW.md`)
- **THEN** the documentation test fails and names the heading

##### Example: Heading written with a singular noun

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tool)`, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports the heading `### Forms (1 tool)` as stating no count in the form `(N tools`

##### Example: Headings that state no count in the documented form

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, one of the headings `### Forms (1 Tools)`, `### Forms (1 toolsets)`, `### Forms（1 tools）` and `### Forms` in turn, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** in each case the check reports that heading as stating no count in the form `(N tools`

##### Example: Chinese heading written with full-width brackets

- **GIVEN** a tool section whose lines are `## 可用工具（共 1 個）`, `### 表格（1 個）`, `| 工具 | 說明 |`, `|------|------|` and ``| `insert_table` | 插入表格 |``, checked with the `README_zh-TW.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports `### 表格（1 個）` as stating no count in the form `(N 個`

#### Scenario: A sub-table label states a stale count

- **WHEN** a sub-table label states a count different from the number of tool rows under it
- **THEN** the documentation test fails and names the label, the stated count and the row count

##### Example: Label that counts one row too many

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Tables (1 tools)`, `Core (2):`, `| Tool | Description |`, `|---|---|` and ``| `insert_table` | Insert a table |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports the label `Core (2):` as stating 2 with 1 tool row under it

##### Example: Chinese sub-table label

- **GIVEN** a tool section whose lines are `## 可用工具（共 1 個）`, `### 表格 (1 個)`, `基本 (2)：`, `| 工具 | 說明 |`, `|------|------|` and ``| `insert_table` | 插入表格 |``, checked with the `README_zh-TW.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem: the label `基本 (2)：` states 2 with 1 tool row under it

##### Example: Sub-table labels of both READMEs agree with their tables

- **GIVEN** `README.md` and `README_zh-TW.md`
- **WHEN** every sub-table label of each tool section is compared with the tool rows under it
- **THEN** every sub-table label states its row count, no tool row stands before the first category heading or before the first sub-table label of its category, and the counts of the category headings add up to the total the section heading states

##### Example: Label with a number too large to hold

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `Core (99999999999999999999):`, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem, which quotes the label as written and gives no other number for it than its one tool row

#### Scenario: A label-like line is not a sub-table label

- **WHEN** a label-like line under a category heading that has tool rows is not a sub-table label: it does not state its count as `(N)`, `(N,` or `(N，` in ASCII brackets and digits, or does not end with `:` or `：`
- **THEN** the documentation test fails and names that line

##### Example: Label-like lines that are not labels

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, one of the lines `**Core (1):**`, `Core（1）：`, `Core (1.5):`, `Core (1)`, `Core (1, **new**)`, `Core (1.5)`, `Core (1, [#45](https://example.invalid/45))` and `Core (1, 例如）文字)` in turn, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** in each case the check reports exactly one problem, which names that line as label-like and not a sub-table label

#### Scenario: A label-like line stands under a heading without tool rows

- **WHEN** a line that would be label-like stands under a level-3 heading that has no tool row
- **THEN** the check does not read it

##### Example: Label-like line under a heading without tool rows

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|`, ``| `apply_form` | Tidy a form |``, `### Notes`, `Remember (2):` and `**Also (3):**`, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports no problem

#### Scenario: The category counts do not add up to the total

- **WHEN** the counts of the category headings add up to a number other than the total the section heading states
- **THEN** the documentation test fails and names both numbers

##### Example: Total that the categories do not reach

- **GIVEN** a tool section whose lines are `## Available Tools (3 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem: the category counts add up to 1 and the section heading states 3

##### Example: Total and counts too large to hold

- **GIVEN** a tool section whose lines are `## Available Tools (9223372036854775809 Total)`, `### Forms (9223372036854775808 tools)`, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports exactly two problems: the category heading does not state its one tool row, and the counts do not add up to the total

#### Scenario: The total differs from the number of registered tools

- **WHEN** the heading of the tool section states a total other than the number of tools in `allTools`
- **THEN** the documentation test fails and names both numbers

##### Example: Total that differs from the registered tools

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms against a server that registers two tools
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem: the section heading states 1 and the server registers 2

#### Scenario: A tool row stands outside the categories or the sub-table labels

- **WHEN** a tool row comes before the first level-3 heading of the tool section, or before the first sub-table label of a category that has sub-table labels
- **THEN** the documentation test fails and says how many such rows there are

##### Example: Tool row before the first category heading

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports that 1 tool row comes before the first level-3 heading of the tool section

##### Example: Tool row before the first sub-table label

- **GIVEN** a tool section whose lines are `## Available Tools (2 Total)`, `### Tables (2 tools)`, `| Tool | Description |`, `|---|---|`, ``| `insert_table` | Insert a table |``, a blank line, `Core (1):`, `| Tool | Description |`, `|---|---|` and ``| `get_tables` | Read tables |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem: 1 tool row of `### Tables (2 tools)` comes before its first sub-table label

#### Scenario: A first cell names more than one tool

- **WHEN** the first cell of a table row of the tool section names two or more tools
- **THEN** the documentation test fails and names that row

##### Example: Two tools in one first cell

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `Core (1):`, `| Tool | Description |`, `|---|---|` and ``| `classify_form`, `apply_form` | Form tools |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem: that row names more than one tool in its first cell (the row counts once for the category and for the label)

#### Scenario: A line of the tool section is written in a form the section does not allow

- **WHEN** a line of the tool section has a `|` without both a leading and a trailing `|`, is an indented heading, contains `<!--`, or starts, leading spaces or tabs aside, with three backticks or three tildes
- **THEN** the documentation test fails and names that line; the line is not read as a tool row, a heading or a label, and when it starts with `|` it still counts as a line of its table

##### Example: Lines the tool section does not allow

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, followed in turn by one of these lines: a row without the leading and trailing pipes (`` `classify_form` | Read a form ``), a row without the trailing pipe (``| `classify_form` | Read a form``), the same row ending in an escaped pipe (`\|`), the row ``| `classify_form` | Read a form |`` after two leading spaces, the heading `### More` after one leading space, `<!-- note -->`, a line of three backticks, and `~~~`
- **WHEN** its counts are checked with the `README.md` forms
- **THEN** in each case the check reports exactly one problem, which names the added line, and the only tool read from the section is `apply_form`

##### Example: Escaped pipe in a first cell

- **GIVEN** a tool section whose lines are `## Available Tools (2 Total)`, `### Forms (2 tools)`, `| Tool | Description |`, `|---|---|`, the row whose first cell is `` `apply_form` \| `classify_form` `` and whose second cell is `Form tools`, and the row whose first cell is `` `get_text` `` and whose second cell is `Read text (plain\|formatted)`, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem: the first of those rows names more than one tool in its first cell

##### Example: Total inside a comment in the section heading

- **GIVEN** a tool section whose lines are `## Available Tools <!-- (2 Total) -->`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms against a server that registers one tool
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem: the section heading contains an HTML comment opener; the total in it is compared neither with the counts nor with the registered tools

#### Scenario: A tool is named outside the rows of a table

- **WHEN** a line that names a tool in its first cell is the first line of a table, or the second line of a table is not a separator row
- **THEN** the documentation test fails and names that line, and the tool is not read from it

##### Example: Blank line between the separator row and a tool row

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|`, a blank line and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports that row as the first row of its table, and no tool is read from the section

##### Example: Table without a separator row

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, ``| `apply_form` | Tidy a form |`` and ``| `classify_form` | Read a form |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports the row that names `apply_form` as the second row of its table and not a separator row with as many cells as its header row, and no tool is read from the section

##### Example: Separator row with fewer cells than the header row

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports `|---|` as the second row of its table and not a separator row with as many cells as its header row, and no tool is read from the section

##### Example: Row below the separator row that names no tool

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|`, ``| `apply_form` | Tidy a form |`` and ``| `list-images` | List images |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem: the last row names no tool in its first cell

##### Example: Table of one line

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|`, ``| `apply_form` | Tidy a form |``, a blank line and `| Tool | Description |`, once ending there and once followed by a blank line and `More text.`, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** in both cases the check reports exactly one problem: the last `| Tool | Description |` is a table of one line

##### Example: Label that starts with a hash mark

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `#tag (2):`, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem: the label `#tag (2):` states 2 with 1 tool row under it

##### Example: Header row that names a tool

- **GIVEN** a tool section whose lines are `## Available Tools (0 Total)`, `### Forms`, ``| `apply_form` | Description |``, `|---|---|` and ``| `get_text` | Read text |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem: the first row of the table names a tool; and no tool is read from the section

##### Example: Refused header row of a table

- **GIVEN** a tool section whose lines are `## Available Tools (0 Total)`, `### Forms`, a header row without its trailing pipe (`| Tool | Description`), `|---|---|` and ``| `apply_form` | Tidy a form |``, and the same section with a table of the two rows `| A | B | C |` and `|---|---|---|` and a blank line before that header row, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** in both cases the check reports exactly one problem, the header row without its trailing pipe, and no tool is read from the section

##### Example: Refused second row of a table

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, a separator row without its trailing pipe (`|---|---`) and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports the row `|---|---`, and no tool is read from the section

##### Example: Refused row inside a table

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|`, a row without the trailing pipe (``| `classify_form` | Read a form``) and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem, which names the row without the trailing pipe, and the only tool read from the section is `apply_form`

#### Scenario: A line stands directly under a table

- **WHEN** a line that is neither blank nor a heading directly follows the last line of a table
- **THEN** the documentation test fails and names that line, and the line is not read as a label

##### Example: Text directly under a tool table

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|`, ``| `apply_form` | Tidy a form |`` and, with no blank line between, one of the lines `More text.`, `- a list item` and a line that holds only a no-break space (U+00A0) in turn, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** in each case the check reports exactly one problem: that line stands directly under a table

##### Example: Label directly under a tool table

- **GIVEN** a tool section whose lines are `## Available Tools (2 Total)`, `### Forms (2 tools)`, `| Tool | Description |`, `|---|---|`, ``| `apply_form` | Tidy a form |``, with no blank line between `Core (1):`, then a blank line, `| Tool | Description |`, `|---|---|` and ``| `classify_form` | Read a form |``, checked with the `README.md` forms against a server that registers two tools
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem: `Core (1):` stands directly under a table; it is not read as a label

##### Example: Label directly under a table of one line

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| A | B |`, with no blank line between `Core (1):`, then a blank line, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms against a server that registers one tool
- **WHEN** its counts are checked
- **THEN** the check reports exactly two problems: `| A | B |` is a table of one line, and `Core (1):` stands directly under a table; it is not read as a label

#### Scenario: The tool section stands inside something opened above it

- **WHEN** the lines before the heading of the tool section leave a fenced code block or an HTML comment open
- **THEN** the documentation test fails and says which of the two it is

##### Example: Tool section inside a fenced code block opened above it

- **GIVEN** a README whose lines are `~~~`, `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem: the tool section stands inside a fenced code block opened above its heading

##### Example: Tool section inside a comment opened above it

- **GIVEN** a README whose lines are `<!--`, `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem: the tool section stands inside an HTML comment opened above its heading

#### Scenario: The section heading states its total in another form

- **WHEN** the heading of the tool section does not contain `(N Total)` (`README.md`) or `（共 N 個）` (`README_zh-TW.md`)
- **THEN** the documentation test fails and names the heading and the form

##### Example: Total written with another noun

- **GIVEN** a tool section whose lines are `## Available Tools (1 widgets)`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem: the section heading states no total in the form `(N Total)`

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

Each README SHALL have exactly one version history section: in `README.md` it starts at the line that reads exactly `## Version History` and in `README_zh-TW.md` at the line that reads exactly `## 版本歷史`, written from the first column, and it ends at the next level-2 heading (a line that, after at most three leading spaces, starts with `##` followed by a space or a tab) or at the end of the file, lines ending at a line feed or a carriage return and a line feed; a heading written by underlining its text with dashes is not read as the end of the section (the requirement "A Markdown parser reads the README sections as the line rules do" refuses such a heading). One line of that section SHALL begin with a letter and hold only letters, spaces, ASCII commas and ASCII periods before the text `[CHANGELOG.md](CHANGELOG.md)`, and each of the lines directly before and after it SHALL be blank, the heading of the section or outside the section, and no fenced code block or HTML comment opened between the heading of the section and that line SHALL stand open before it; this is the only form the check takes for the link, because a line written so is a paragraph of ordinary text: not a quote, a list item, code, an image or the title of another link. No line of the section SHALL contain `<!--` or start, leading spaces or tabs aside, with three backticks, three tildes or `<` (such a line can open an HTML block, inside which Markdown is not read; the check refuses it without telling whether it does). A line that starts with `<` and contains `<!--` is reported for the comment opener only; any other line is reported for each of these rules it breaks. The heading of the section SHALL NOT stand inside a fenced code block or an HTML comment that the lines before it leave open, the two being read as the requirement "Direct Mode lists match the tools using source_path instead of doc_id" reads them. The section SHALL NOT keep a version history table: no table row of the section has a first cell that begins with a version. A table row here is any line of the section that contains `|`; its first cell is the text, leading spaces aside, between its leading `|` if it has one and the next `|` that is not escaped (a `|` directly after a `\`). A first cell begins with a version when, after every `[`, `*`, `_`, `~`, `\` and backtick in it is removed and leading spaces are set aside, it begins with an optional `v` or `V` followed by digits, a `.` and a digit, each digit ASCII or full-width. A row written inside a quote is a row: the `>` characters at the start of the line, and the spaces after them, are set aside before its first cell is read. Table rows outside the version history section are not checked by this requirement.

#### Scenario: A README keeps its own version table

- **WHEN** the version history section of a README contains a table row whose first cell begins with a version, such as `| v4.0.0 |`, `| **v4.0.0** |`, `| 4.10.0 |`, `` | `v4.0.0` | `` or `| [v4.0.0](CHANGELOG.md) |`
- **THEN** the documentation test fails

##### Example: Version history points to CHANGELOG

- **GIVEN** `README.md` and `README_zh-TW.md`
- **WHEN** the version history section of each is searched for a table row whose first cell begins with a version and for a link to `CHANGELOG.md`
- **THEN** each has exactly one version history section, neither section has such a row, and both sections link to `CHANGELOG.md`

##### Example: Version written as a code span or a link

- **GIVEN** a README whose lines are `## Version History`, a blank line, `See [CHANGELOG.md](CHANGELOG.md).`, a blank line, `| Version | Notes |`, `|---|---|`, `` | `v4.0.0` | first | ``, `| [v4.1.0](CHANGELOG.md) | second |` and the row whose first cell is the link `[v4.2.0 \| stable](CHANGELOG.md)` and whose second cell is `third`
- **WHEN** its version history section is checked
- **THEN** the check reports exactly those three rows as beginning with a version

##### Example: Version rows in plain and bold forms

- **GIVEN** a README whose lines are `## Version History`, a blank line, `See [CHANGELOG.md](CHANGELOG.md).`, a blank line, `| Version | Notes |`, `|---|---|`, `| v4.0.0 | first |`, `| **v4.0.0** | second |` and `| 4.10.0 | third |`
- **WHEN** its version history section is checked
- **THEN** the check reports exactly those three rows as beginning with a version

##### Example: Version rows in other emphasis forms and in a quote

- **GIVEN** a README whose lines are `## Version History`, a blank line, `See [CHANGELOG.md](CHANGELOG.md).`, a blank line, `| Version | Notes |`, `|---|---|`, and six rows whose first cells are `__v4.0.0__`, `*v4.0.0*`, `_v4.0.0_`, `V4.0.0`, `~~v4.0.0~~` and, in a row that starts with `> `, `v4.0.0`
- **WHEN** its version history section is checked
- **THEN** the check reports exactly those six rows as beginning with a version

##### Example: Version rows with brackets or backslashes

- **GIVEN** a README whose lines are `## Version History`, a blank line, `See [CHANGELOG.md](CHANGELOG.md).`, a blank line, `| Version | Notes |`, `|---|---|`, and three rows whose first cells are `[v4.0.0 [stable]](release.md)`, `[v4.0.0][release]` and `v4\.0\.0`
- **WHEN** its version history section is checked
- **THEN** the check reports exactly those three rows as beginning with a version

##### Example: Version row without a leading pipe

- **GIVEN** a README whose lines are `## Version History`, a blank line, `See [CHANGELOG.md](CHANGELOG.md).`, a blank line, `Version | Notes`, `---|---` and `v4.0.0 | first`
- **WHEN** its version history section is checked
- **THEN** the check reports exactly one problem: the row `v4.0.0 | first` begins with a version

#### Scenario: A version-led table row outside the section

- **WHEN** a table row whose first cell begins with a version stands outside the version history section
- **THEN** this requirement does not report it

##### Example: Compatibility table after the section

- **GIVEN** a README whose lines are `## Version History`, a blank line, `See [CHANGELOG.md](CHANGELOG.md).`, a blank line, `## Compatibility`, a blank line, `| Version | macOS |`, `|---|---|` and `| 4.10.0 | 13+ |`
- **WHEN** its version history section is checked
- **THEN** the check reports no problem

##### Example: Compatibility table under a heading written with a tab

- **GIVEN** a README whose lines are `## Version History`, a blank line, `See [CHANGELOG.md](CHANGELOG.md).`, a blank line, `## Compatibility` written with a tab after its `#` characters, a blank line, `| Version | macOS |`, `|---|---|` and `| 4.10.0 | 13+ |`
- **WHEN** its version history section is checked
- **THEN** the check reports no problem

##### Example: Indented heading ends the section

- **GIVEN** a README whose lines are `## Version History`, a blank line, `See [CHANGELOG.md](CHANGELOG.md).`, a blank line, `  ## Compatibility` (two leading spaces), a blank line, `| Version | macOS |`, `|---|---|` and `| 4.10.0 | 13+ |`
- **WHEN** its version history section is checked
- **THEN** the check reports no problem

#### Scenario: The link to the changelog stands outside the section

- **WHEN** a README links to `CHANGELOG.md` only outside its version history section
- **THEN** the documentation test fails and says that the section does not link to `CHANGELOG.md`

##### Example: CHANGELOG link above the section

- **GIVEN** a README whose lines are `See [CHANGELOG.md](CHANGELOG.md).`, a blank line, `## Version History`, a blank line and `Releases are listed elsewhere.`
- **WHEN** its version history section is checked
- **THEN** the check reports exactly one problem: the section does not link to `CHANGELOG.md`

##### Example: CHANGELOG link only inside an HTML comment

- **GIVEN** a README whose lines are `## Version History`, a blank line and `<!-- [CHANGELOG.md](CHANGELOG.md) -->`
- **WHEN** its version history section is checked
- **THEN** the check reports two problems: that line contains an HTML comment opener, and the section does not link to `CHANGELOG.md`

##### Example: Text that is not the link

- **GIVEN** a README whose lines are `## Version History`, a blank line and, in turn, one of these lines: the link inside a code span (`` `[CHANGELOG.md](CHANGELOG.md)` ``), the image `![CHANGELOG.md](CHANGELOG.md)`, the link after four leading spaces, `See \[CHANGELOG.md](CHANGELOG.md).` with its bracket escaped, the link after `>` and five spaces and after `>` and one space, the link as the title of another (`See [Notes](notes.md "[CHANGELOG.md](CHANGELOG.md)")`), a link with another text (`See [the changelog](CHANGELOG.md).`), and the link after a full-width comma (`完整紀錄，請見 [CHANGELOG.md](CHANGELOG.md)`)
- **WHEN** its version history section is checked
- **THEN** in each case the check reports exactly one problem: the section does not link to `CHANGELOG.md`

##### Example: Fenced code block inside the version history section

- **GIVEN** a README whose lines are `## Version History`, a blank line, a fence, `See [CHANGELOG.md](CHANGELOG.md).` and the same fence, the fence being three backticks and `~~~` in turn, and again with a blank line before and after the line of the link
- **WHEN** its version history section is checked
- **THEN** in each case the check reports exactly three problems: each of the two lines starts with three backticks or tildes, and the section does not link to `CHANGELOG.md`

##### Example: CHANGELOG link inside a code span of three lines

- **GIVEN** a README whose lines are `## Version History`, a blank line, ``Example: ` ``, `See [CHANGELOG.md](CHANGELOG.md).` and ``end` ``
- **WHEN** its version history section is checked
- **THEN** the check reports exactly one problem: the section does not link to `CHANGELOG.md`

##### Example: CHANGELOG link with text directly above or below it

- **GIVEN** a README whose lines are `## Version History`, a blank line, `Some text.`, `See [CHANGELOG.md](CHANGELOG.md).` and a blank line, and one whose lines are `## Version History`, a blank line, `See [CHANGELOG.md](CHANGELOG.md).` and `Some text.`
- **WHEN** the version history section of each is checked
- **THEN** in both cases the check reports exactly one problem: the section does not link to `CHANGELOG.md`

##### Example: CHANGELOG link after a comment that stays open

- **GIVEN** a README whose lines are `## Version History`, a blank line, `Notes <!-- to do`, a blank line, `See [CHANGELOG.md](CHANGELOG.md).`, a blank line and `-->`
- **WHEN** its version history section is checked
- **THEN** the check reports exactly two problems: `Notes <!-- to do` contains an HTML comment opener, and the section does not link to `CHANGELOG.md`

##### Example: CHANGELOG link with a comment after it

- **GIVEN** a README whose lines are `## Version History`, directly followed by `See [CHANGELOG.md](CHANGELOG.md). <!-- checked -->`
- **WHEN** its version history section is checked
- **THEN** the check reports exactly one problem: that line contains an HTML comment opener

##### Example: Version history section with CRLF line ends

- **GIVEN** a README whose lines are `## Version History`, a blank line and `See [CHANGELOG.md](CHANGELOG.md).`, each ended by a carriage return and a line feed
- **WHEN** its version history section is checked
- **THEN** the check reports no problem

##### Example: CHANGELOG link inside an HTML block

- **GIVEN** a README whose lines are `## Version History`, a blank line, `<div>`, `See [CHANGELOG.md](CHANGELOG.md).` and `</div>`
- **WHEN** its version history section is checked
- **THEN** the check reports three problems: the lines `<div>` and `</div>` each start with `<`, and the section does not link to `CHANGELOG.md`

##### Example: Indented line that starts with a less-than sign

- **GIVEN** a README whose lines are `## Version History`, a blank line, `See [CHANGELOG.md](CHANGELOG.md).`, a blank line and, after two leading spaces, `< 5 is a comparison.`
- **WHEN** its version history section is checked
- **THEN** the check reports exactly one problem: that line starts with `<`

##### Example: Fence line that holds a comment opener

- **GIVEN** a README whose lines are `## Version History`, a blank line, `See [CHANGELOG.md](CHANGELOG.md).`, a blank line and `~~~ <!-- note -->`
- **WHEN** its version history section is checked
- **THEN** the check reports exactly two problems: that line contains an HTML comment opener, and it starts with three tildes

##### Example: Heading with four leading spaces does not end the section

- **GIVEN** a README whose lines are `## Version History`, a blank line, `See [CHANGELOG.md](CHANGELOG.md).`, a blank line, `## Compatibility` after four leading spaces, a blank line and `| v4.0.0 | first |`
- **WHEN** its version history section is checked
- **THEN** the check reports exactly one problem: the row `| v4.0.0 | first |` begins with a version

#### Scenario: The section stands inside something opened above it

- **WHEN** the lines before the heading of the version history section leave a fenced code block or an HTML comment open
- **THEN** the documentation test fails and says which of the two it is

##### Example: Version history section inside a fenced code block opened above it

- **GIVEN** a README whose lines are `~~~`, `## Version History`, a blank line and `See [CHANGELOG.md](CHANGELOG.md).`
- **WHEN** its version history section is checked
- **THEN** the check reports exactly one problem: the section stands inside a fenced code block opened above its heading

##### Example: Version history section inside a comment opened above it

- **GIVEN** a README whose lines are `<!--`, `## Version History`, a blank line, `See [CHANGELOG.md](CHANGELOG.md).`, a blank line and `-->`
- **WHEN** its version history section is checked
- **THEN** the check reports exactly one problem: the section stands inside an HTML comment opened above its heading

#### Scenario: The heading is not written from the first column

- **WHEN** no line of a README reads exactly `## Version History` (`README.md`) or `## 版本歷史` (`README_zh-TW.md`)
- **THEN** the documentation test fails and says that it found no version history section

##### Example: Indented copy of the heading

- **GIVEN** a README whose lines are `## Version History` after four leading spaces, a blank line and `See [CHANGELOG.md](CHANGELOG.md).`
- **WHEN** its version history section is checked
- **THEN** the check reports exactly one problem: 0 lines read `## Version History`

##### Example: Two version history sections

- **GIVEN** a README whose lines are `## Version History`, a blank line, `See [CHANGELOG.md](CHANGELOG.md).`, a blank line, and the same three lines again
- **WHEN** its version history section is checked
- **THEN** the check reports exactly one problem: 2 lines read `## Version History`

---
### Requirement: Manifest description names no version or tool count

The `description` field of `mcpb/manifest.json` SHALL NOT contain a version number (such as `v3.17.8` or `4.10.0`) or a stated tool total, as the requirement "No stale tool total in instructions, skill or developer notes" defines it, because it is shown on the Claude Desktop extensions page and is not updated by the release checks.

#### Scenario: The description names a release

- **WHEN** the `description` of `mcpb/manifest.json` contains a version number or a stated tool total
- **THEN** the documentation test fails

##### Example: Manifest description names no version or count

- **GIVEN** `mcpb/manifest.json`
- **WHEN** its `description` is searched for a version number and for a stated tool total
- **THEN** neither is found

---
### Requirement: No stale tool total in instructions, skill or developer notes

The server instructions returned at MCP `initialize` (`WordMCPServer.serverInstructions`), `skills/che-word-mcp/SKILL.md`, `CLAUDE.md` and the `description` of `server.json` SHALL NOT state a total number of tools other than the number of tools in `allTools`. A stated tool total is a number written in the digits `0` to `9` that is not directly preceded by such a digit or a `.`, followed by at most one whitespace character, then by at most two words, each of them `MCP` or `個` and each followed by at most one whitespace character, then by either the word `tools` in any letter case that is not directly followed by an ASCII letter, or `工具`. So `148 tools`, `245 Tools`, `245 MCP tools`, `245 工具`, `245 個工具`, `245 MCP 工具` and `245 個 MCP 工具` are stated tool totals, and `1 tool`, `Core (6):`, `v3.10.0`, `3 toolbars` and `3 toolsets` are not. A number too large to compare is still a stated tool total, and it differs from the number of tools in `allTools`. A stale total is reported as the document writes it.

#### Scenario: The instructions state an old total

- **WHEN** the server instructions contain `148 tools` and `allTools` registers 248 tools
- **THEN** the documentation test fails and names the stale number

##### Example: Server instructions state no stale tool total

- **GIVEN** `WordMCPServer.serverInstructions` and the tools registered by `allTools`
- **WHEN** every stated tool total in the instructions is collected
- **THEN** each collected number equals the number of tools in `allTools`

##### Example: Skill description and CLAUDE.md state no stale tool total

- **GIVEN** `skills/che-word-mcp/SKILL.md`, `CLAUDE.md` and the tools registered by `allTools`
- **WHEN** every stated tool total in those files is collected
- **THEN** each collected number equals the number of tools in `allTools`

##### Example: server.json description states no stale tool total

- **GIVEN** the `description` of `server.json` and the tools registered by `allTools`
- **WHEN** every stated tool total in it is collected
- **THEN** each collected number equals the number of tools in `allTools`

#### Scenario: An old total is written in another form

- **WHEN** one of those texts contains `245 工具`, `245 Tools` or `245 MCP tools` and `allTools` registers 248 tools
- **THEN** the documentation test fails and names the stale number

##### Example: Forms that are stated tool totals

| Text | Stated tool totals collected |
|---|---|
| `148 tools` | 148 |
| `245 Tools` | 245 |
| `245 MCP tools` | 245 |
| `245 MCP Tools` | 245 |
| `245 工具` | 245 |
| `245 個工具` | 245 |
| `245 MCP 工具` | 245 |
| `245tools` | 245 |
| `245 個 MCP 工具` | 245 |
| `245 個MCP工具` | 245 |

- **GIVEN** each text in the first column
- **WHEN** its stated tool totals are collected
- **THEN** the collected numbers are those in the second column

##### Example: Forms that are not stated tool totals

| Text |
|---|
| `1 tool` |
| `Core (6):` |
| `v3.10.0` |
| `3 toolbars` |
| `3 toolsets` |
| `3.10 tools` |
| `245  tools` (two spaces) |
| `２４５ 工具` (full-width digits) |

- **GIVEN** each text in the table
- **WHEN** its stated tool totals are collected
- **THEN** nothing is collected

---
### Requirement: Direct Mode lists match the tools using source_path instead of doc_id

A tool is a Direct Mode tool when it is registered by `allTools`, its input schema has a `source_path` property, and its input schema does not list `doc_id` as required, so that `source_path` names the document in place of `doc_id` without an open session; the tool's other required parameters still apply. The following tools are not Direct Mode tools, and this list of exceptions is closed: `classify_form` and `apply_form`, which the server instructions describe in their own file-to-file section. The section of the server instructions (`WordMCPServer.serverInstructions`) that begins with `## Direct Mode Tools` SHALL name, as backticked identifiers, every Direct Mode tool exactly once and no other tool. A count line of `README.md` is a line that begins with `**N tools support Direct Mode:**`, N being one or more of the digits `0` to `9`, and a line ending at a line feed, at a carriage return and a line feed, or at the end of the file; other lines may use the same words. `README.md` SHALL have exactly one count line, that line SHALL hold no character after those (a line separator such as U+2028 included), and its N SHALL be the number of Direct Mode tools written without a leading zero. The first non-blank lines after it SHALL be a Markdown table that ends at a blank line or at the end of the file: a header row whose two cells are `Category` and `Tools`, a separator row, and one row per category with each category named once, every row written, after at most three leading spaces, between a leading and a trailing `|` with exactly two cells, a `|` directly after a `\` being part of its cell. No row of that table SHALL contain an HTML comment (`<!--`). The count line SHALL NOT stand inside a fenced code block or an HTML comment that the lines of `README.md` before it leave open, the two being read as follows. A fenced code block opens at a line that, after at most three spaces, starts with three or more backticks and has no other backtick, or starts with three or more tildes; it closes at the next line that, after at most three spaces, has at least as many of the same character and nothing else but spaces or tabs. Outside a fenced code block, each line is read from left to right: a code span runs from a run of backticks to the next run of exactly as many backticks on the line (backticks with no such closing run are plain text), and an HTML comment runs from a `<!--` outside a code span to the next `-->`, which may stand on a later line. Other ways of hiding text from a reader, such as an indented code block or an HTML block, are not checked by this requirement; the requirement "A Markdown parser reads the README sections as the line rules do" covers them. The backticked identifiers in the `Tools` cells of the category rows SHALL name every Direct Mode tool exactly once and no other tool. The server instructions SHALL NOT state the number of Direct Mode tools as a number followed by `tools`, because the only tool total they may state is the number of tools in `allTools`.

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

#### Scenario: A file-to-file tool is listed as a Direct Mode tool

- **WHEN** either list names `classify_form`
- **THEN** the documentation test fails and names `classify_form` as a tool that is not a Direct Mode tool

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

##### Example: Direct Mode table with CRLF line ends

- **GIVEN** a README whose lines are `**1 tools support Direct Mode:**`, a blank line, `| Category | Tools |`, `|---|---|` and ``| Read content | `get_text` |``, each ended by a carriage return and a line feed
- **WHEN** its Direct Mode table is checked
- **THEN** the check reports no problem and reads the tool `get_text`

##### Example: No-break space directly under the table

- **GIVEN** a README whose lines are `**1 tools support Direct Mode:**`, a blank line, `| Category | Tools |`, `|---|---|`, ``| Read content | `get_text` |``, a line that holds only a no-break space (U+00A0) and `More text.`
- **WHEN** its Direct Mode table is checked
- **THEN** the check reports exactly one problem: the line of the no-break space must be a blank line

##### Example: Text directly under the table

- **GIVEN** a README whose lines are `**1 tools support Direct Mode:**`, a blank line, `| Category | Tools |`, `|---|---|`, ``| Read content | `get_text` |`` and `` `list_images` too ``
- **WHEN** its Direct Mode table is checked
- **THEN** the check reports the line `` `list_images` too `` as not ending the table with a blank line

#### Scenario: A second line states a Direct Mode count

- **WHEN** more than one line of `README.md` is a count line
- **THEN** the documentation test fails and reports how many such lines it found, and nothing else, because it cannot tell which of them states the count

##### Example: Second count line under the table

- **GIVEN** a README whose lines are `**1 tools support Direct Mode:**`, a blank line, `| Category | Tools |`, `|---|---|`, ``| Read content | `get_text` |``, a blank line and `**2 tools support Direct Mode:**`
- **WHEN** its Direct Mode table is checked
- **THEN** the check reports exactly one problem: 2 lines are count lines

#### Scenario: Another line uses the words of the count line

- **WHEN** a line that is not a count line contains the words `tools support Direct Mode`
- **THEN** the check does not take it for a count line

##### Example: Other lines that use the words of the count line

- **GIVEN** a README whose first line is, in turn, `Older releases: 3 tools support Direct Mode.` and `**These tools support Direct Mode on local files.**`, followed by a blank line, `**1 tools support Direct Mode:**`, a blank line, `| Category | Tools |`, `|---|---|` and ``| Read content | `get_text` |``
- **WHEN** its Direct Mode table is checked
- **THEN** in each case the check reports no problem, reads the count 1 and reads the tool `get_text`

#### Scenario: The count line is misspelt

- **WHEN** `README.md` has no count line, and the last non-blank line before its first line with the two cells `Category` and `Tools` is not a heading and names Direct Mode in any letter case
- **THEN** the documentation test fails and names that line as the count line, whatever other line uses the words of the count line

##### Example: Misspelt count line next to a bold remark

- **GIVEN** a README whose lines are `**Some tools support Direct Mode and take a path.**`, a blank line, one of the lines `**1 tool supports Direct Mode:**`, `**l tools support Direct Mode:**`, `1 tools support Direct Mode:` and `**1 tools support direct mode:**` in turn, a blank line, `| Category | Tools |`, `|---|---|` and ``| Read content | `get_text` |``
- **WHEN** its Direct Mode table is checked
- **THEN** in each case the check reports exactly one problem: the third line does not read `**N tools support Direct Mode:**`

#### Scenario: The count is written with a leading zero

- **WHEN** the count line writes its number with a leading zero
- **THEN** the documentation test fails, reports the count line and reads no count from it

##### Example: Count written with a leading zero

- **GIVEN** a README whose lines are `**01 tools support Direct Mode:**`, a blank line, `| Category | Tools |`, `|---|---|` and ``| Read content | `get_text` |``
- **WHEN** its Direct Mode table is checked
- **THEN** the check reports the count line as not reading `**N tools support Direct Mode:**`, and states no count

#### Scenario: A character follows the count line

- **WHEN** a count line holds a further character after `**N tools support Direct Mode:**`
- **THEN** the documentation test fails: it names that line when it is the only count line, and reports the number of count lines otherwise

##### Example: Count line followed by a line separator character

- **GIVEN** a README whose lines are `**1 tools support Direct Mode:**` followed by the character U+2028, a blank line, `| Category | Tools |`, `|---|---|` and ``| Read content | `get_text` |``
- **WHEN** its Direct Mode table is checked
- **THEN** the check states no count and reports exactly one problem: that line does not read `**N tools support Direct Mode:**`; and for a README whose count line is written correctly and that holds, a blank line after its table, `**2 tools support Direct Mode:**` followed by U+2028, the check reports exactly one problem: 2 lines are count lines

#### Scenario: The count line is hidden from the reader

- **WHEN** the lines of `README.md` before the count line leave a fenced code block or an HTML comment open
- **THEN** the documentation test fails and says which of the two it is

##### Example: Table inside an HTML comment

- **GIVEN** a README whose lines are `<!--`, `**1 tools support Direct Mode:**`, a blank line, `| Category | Tools |`, `|---|---|`, ``| Read content | `get_text` |``, a blank line and `-->`
- **WHEN** its Direct Mode table is checked
- **THEN** the check reports exactly one problem: the count line stands inside an HTML comment

##### Example: Table inside a fenced code block

- **GIVEN** a README whose lines are a line of three backticks, `**1 tools support Direct Mode:**`, a blank line, `| Category | Tools |`, `|---|---|`, ``| Read content | `get_text` |``, a blank line and a line of three backticks
- **WHEN** its Direct Mode table is checked
- **THEN** the check reports exactly one problem: the count line stands inside a fenced code block

##### Example: Table inside a block fenced with tildes

- **GIVEN** a README whose lines are `~~~`, `**1 tools support Direct Mode:**`, a blank line, `| Category | Tools |`, `|---|---|`, ``| Read content | `get_text` |``, a blank line and `~~~`
- **WHEN** its Direct Mode table is checked
- **THEN** the check reports exactly one problem: the count line stands inside a fenced code block

##### Example: Shorter fence does not close a longer one

- **GIVEN** a README whose lines are a line of four backticks, a line of three backticks, `**1 tools support Direct Mode:**`, a blank line, `| Category | Tools |`, `|---|---|` and ``| Read content | `get_text` |``
- **WHEN** its Direct Mode table is checked
- **THEN** the check reports exactly one problem: the count line stands inside a fenced code block

##### Example: Comment opener inside a code span

- **GIVEN** a README whose lines are ``A comment starts with `<!--` in HTML.``, a blank line, `**1 tools support Direct Mode:**`, a blank line, `| Category | Tools |`, `|---|---|` and ``| Read content | `get_text` |``
- **WHEN** its Direct Mode table is checked
- **THEN** the check reports no problem

##### Example: Comment closed next to backticks

- **GIVEN** a README whose lines are ``<!-- a `-->` b``, a blank line, `**1 tools support Direct Mode:**`, a blank line, `| Category | Tools |`, `|---|---|` and ``| Read content | `get_text` |``
- **WHEN** its Direct Mode table is checked
- **THEN** the check reports no problem, because the comment ends at its `-->`

##### Example: Backtick runs of different lengths

- **GIVEN** a README whose first line is `x`, a space, two backticks, a space, `<!--`, a space, one backtick, a space and `z`, followed by a blank line, `**1 tools support Direct Mode:**`, a blank line, `| Category | Tools |`, `|---|---|` and ``| Read content | `get_text` |``
- **WHEN** its Direct Mode table is checked
- **THEN** the check reports exactly one problem: the count line stands inside an HTML comment, because a run of two backticks and a run of one do not make a code span around the `<!--`

#### Scenario: A row of the README table is written in another valid form

- **WHEN** the rows of the table under the count line are indented by one to three spaces, or a cell contains an escaped pipe
- **THEN** the check reads the table as it reads one written without them

##### Example: Indented table

- **GIVEN** a README whose lines are `**1 tools support Direct Mode:**`, a blank line, ` | Category | Tools |`, ` |---|---|` and `` | Read content | `get_text` | `` (each table line starting with one space, and again with each starting with three spaces)
- **WHEN** its Direct Mode table is checked
- **THEN** in both cases the check reports no problem and reads the tool `get_text`

##### Example: Table indented by four spaces

- **GIVEN** a README whose lines are `**1 tools support Direct Mode:**`, a blank line, and the three table lines of the Example "Indented table", each after four leading spaces
- **WHEN** its Direct Mode table is checked
- **THEN** the check reports exactly one problem, that the Direct Mode table needs a header, a separator and rows, and reads no tool, because lines indented by four spaces are code

##### Example: Escaped pipe in a cell

- **GIVEN** a README whose lines are `**1 tools support Direct Mode:**`, a blank line, `| Category | Tools |`, `|---|---|` and ``| Read \| write | `get_text` |``
- **WHEN** its Direct Mode table is checked
- **THEN** the check reports no problem and reads the tool `get_text`, the row having two cells

#### Scenario: A row of the README table contains an HTML comment

- **WHEN** a row of the table under the count line contains `<!--`
- **THEN** the documentation test fails and names that row

##### Example: Tool named inside an HTML comment

- **GIVEN** a README whose lines are `**1 tools support Direct Mode:**`, a blank line, `| Category | Tools |`, `|---|---|` and ``| Read content | `get_text` <!-- `list_images` --> |``
- **WHEN** its Direct Mode table is checked
- **THEN** the check reports that row as containing an HTML comment

#### Scenario: A category is named twice in the README table

- **WHEN** two category rows of the table under the count line have the same first cell
- **THEN** the documentation test fails and names that category

##### Example: Category named twice

- **GIVEN** a README whose lines are `**2 tools support Direct Mode:**`, a blank line, `| Category | Tools |`, `|---|---|`, ``| Read content | `get_text` |`` and ``| Read content | `get_paragraphs` |``
- **WHEN** its Direct Mode table is checked
- **THEN** the check reports the category `Read content` as named more than once

---
### Requirement: A Markdown parser reads the README sections as the line rules do

The documentation tests SHALL read the tool section and the version history section of both READMEs, and the count line and table of the Direct Mode tools in `README.md`, a second time with a Markdown parser. This reading adds to the line rules of the other requirements and replaces none of them: a README satisfies the requirements only when both readings accept it. The tests SHALL fail when one of the following holds, and this list is closed:

1. Inside the tool section or the version history section, a text is read as a heading because a line of `-` or `=` underlines it, or a line written as a heading with `#` is not read as one.
2. The heading of the tool section, a heading or a table inside it, the heading of the version history section, the first link of that section to `CHANGELOG.md` or the count line stands inside a `<details>` element that is not open at first.
3. The tool section holds an HTML block, because neither reading looks inside HTML.
4. The tools named as code spans in the first cells of the tables of the tool section, or in the second cells of the Direct Mode table, are not the ones the line rules read, in the same order.
5. Under a level-3 heading of the tool section that has table rows, a heading of level 4 to 6, or a line of text outside lists and quotes, reads like a sub-table label that ends with `:` or `：`, and the line rules do not read that label.
6. The version history section holds no link to `CHANGELOG.md`, or a row of one of its tables whose first cell, without its marks and tags, begins with a version.
7. The count line is not the bold end of a paragraph, or the block after it is not a table.
8. A carriage return that no line feed follows stands anywhere in the file; the two readings count different lines after one, so nothing else is compared.

#### Scenario: A heading is written by underlining it

- **WHEN** a line of the tool section or of the version history section is underlined with `-` or `=`
- **THEN** the documentation test fails and names the text that is read as a heading

##### Example: Underlined heading behind the tool table

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, a blank line, `### Forms (1 tools)`, a blank line, `| Tool | Description |`, `|---|---|`, ``| `apply_form` | Tidy a form |``, a blank line, `Notes` and `-----`
- **WHEN** both readings check it
- **THEN** the line rules report no problem and the parser reports exactly one: `Notes` is read as a heading

#### Scenario: A section is hidden in a way the line rules do not know

- **WHEN** a section the tests read stands inside an HTML block or a closed `<details>` element
- **THEN** the documentation test fails

##### Example: Tool section inside a closed details element

- **GIVEN** the tool section of the Example "Underlined heading behind the tool table" without its last three lines, after the lines `<details>` and a blank line
- **WHEN** both readings check it
- **THEN** the line rules report no problem and the parser reports exactly one: the heading of the section stands inside a `<details>` block

#### Scenario: A version or a label is written in a form the line rules do not know

- **WHEN** the version of a table row stands inside HTML tags, or a sub-table label is written as a heading of level 4 to 6 or with `__` around it
- **THEN** the documentation test fails and names what a reader sees

##### Example: Version inside inline HTML

- **GIVEN** a README whose lines are `## Version History`, a blank line, `See [CHANGELOG.md](CHANGELOG.md).`, a blank line, `| Version | Changes |`, `|---|---|` and `| <b>v4.0.0</b> | New |`
- **WHEN** both readings check its version history section
- **THEN** the line rules report no problem and the parser reports exactly one: a row begins with the version `v4.0.0`

##### Example: Label written as a heading or with underscores

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, in turn `#### Core (9):` and `__Core (2):__`, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``
- **WHEN** both readings check it
- **THEN** in each case the line rules report no problem and the parser reports exactly one, which names that label

---
### Requirement: Direct Mode tools need no session and do not change the source file

Every Direct Mode tool, as the requirement "Direct Mode lists match the tools using source_path instead of doc_id" defines it, SHALL answer a call that gives `source_path` and its other required parameters, without `doc_id`, while no document is open, and SHALL NOT change the file that `source_path` names. Writing another file, as `export_markdown` and `export_script` do, is allowed.

#### Scenario: The handler of a Direct Mode tool needs a session

- **WHEN** the schema of a tool makes it a Direct Mode tool, and its handler refuses a call without `doc_id`
- **THEN** the handler test fails and names the tool

##### Example: Every Direct Mode tool answers without a session

- **GIVEN** a document on disk that holds a heading, a table, a content control and a numbering definition, and for each Direct Mode tool a server without open documents
- **WHEN** the tool is called with `source_path` and its other required parameters
- **THEN** the result is not an error, and the bytes of the document are what they were

---
### Requirement: Direct Mode marks and the two-mode guide match the Direct Mode tools

A Direct Mode tool is what the requirement "Direct Mode lists match the tools using source_path instead of doc_id" says it is, its closed list of exceptions included. In `README.md` and `README_zh-TW.md`, a table row whose first cell is one backticked identifier and nothing else is the row of that tool, and it is marked when a later cell of it contains the text `Direct Mode`. In each of the two files, the marked rows SHALL name every Direct Mode tool exactly once and no other tool. `docs/two_mode.md` SHALL have exactly one line that reads `### 支援 Direct Mode 的工具`; the table rows between that line and the next line that starts with `#` SHALL be one table with the header cells `分類` and `工具` and exactly two cells in every row, and the backticked identifiers in the last cells of its rows below the separator row SHALL name every Direct Mode tool exactly once and no other tool.

#### Scenario: The row of a Direct Mode tool has no mark

- **WHEN** the row of `get_text` in `README.md` or `README_zh-TW.md` does not contain `Direct Mode`
- **THEN** the documentation test fails and names `get_text` and the file

#### Scenario: The row of another tool is marked

- **WHEN** the row of `classify_form`, which is not a Direct Mode tool, contains `Direct Mode`
- **THEN** the documentation test fails and names `classify_form` and the file

##### Example: Marks of both READMEs

- **GIVEN** `README.md`, `README_zh-TW.md` and the tools registered by `allTools`
- **WHEN** the tools of the marked rows of each file are collected
- **THEN** in both files they equal the set of Direct Mode tools, each named once

##### Example: Row with and without the mark

- **GIVEN** a README whose lines are `Direct Mode`, a blank line, `| Tool | Description |`, `|---|---|`, ``| `get_text` | Read text (Direct Mode) |``, ``| `insert_table` | Insert a table |``, a blank line, `| Category | Tools |`, `|---|---|` and ``| Direct Mode | `list_images` |``
- **WHEN** its marks are read
- **THEN** the row of `get_text` is marked, the row of `insert_table` is not, and no other row is the row of a tool

#### Scenario: The two-mode guide misses a tool

- **WHEN** the table under `### 支援 Direct Mode 的工具` in `docs/two_mode.md` does not name `get_tables`, or names `compare_documents`
- **THEN** the documentation test fails and names that tool

##### Example: Two-mode guide lists every Direct Mode tool

- **GIVEN** `docs/two_mode.md` and the tools registered by `allTools`
- **WHEN** the backticked identifiers in the last cells of the table under `### 支援 Direct Mode 的工具` are collected
- **THEN** they equal the set of Direct Mode tools, each named once

---
### Requirement: Server instructions state the track-changes default of open_document

The server instructions SHALL NOT state that `open_document` enables track changes by default. The line of their Common Workflows section that contains `` `open_document` → get doc_id `` SHALL say that `open_document` turns track changes on only when `track_changes: true` is passed, and that a document that already has track changes on keeps them on, because the default of the `track_changes` parameter is false and `open_document` never turns track changes off.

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
- **THEN** each of the three texts has at least one such line, and none of those lines contains `read-only`, compared in lower case, or `唯讀`

---
### Requirement: Release pre-flight runs the documentation tests

Before it builds, `scripts/release.sh` SHALL run `swift test` on its isolated build tree with a filter that names exactly these test classes, and this list is closed: `ScriptPipelineParityTests`, `Issue211VersionConsistencyTests`, `Issue306ToolCountDocsTests`, `Issue308DirectModeListTests` and `Issue312DocAccuracyTests`. The script SHALL keep the list in one assignment `PREFLIGHT_TESTS='A|B|…'`. The one line that starts with `swift test --package-path "$BUILD_TREE"` SHALL read exactly `swift test --package-path "$BUILD_TREE" --filter "$PREFLIGHT_TESTS" \`, and the line after it SHALL have the form `|| { echo "<message>" >&2; exit 3; }` after its leading spaces, so that the script stops with exit status 3 when the tests fail. The assignment SHALL come before that line, and that line before the first line that contains `swift build`. Each class the list names SHALL exist as a test class under `Tests/CheWordMCPTests`.

#### Scenario: A documentation test class is left out of the pre-flight

- **WHEN** the `PREFLIGHT_TESTS` assignment of `scripts/release.sh` does not name `Issue306ToolCountDocsTests`
- **THEN** the documentation test fails and names the missing class

##### Example: Pre-flight filter of the release script

- **GIVEN** `scripts/release.sh` and the Swift files under `Tests/CheWordMCPTests`
- **WHEN** the one `PREFLIGHT_TESTS='…'` assignment is read and split at `|`, and the one line that starts with `swift test --package-path "$BUILD_TREE"` is read together with the line after it
- **THEN** the names are exactly the five classes of the requirement, each is declared at the start of a line as `final class <name>: XCTestCase` in a file under `Tests/CheWordMCPTests`, the `swift test` line reads exactly as the requirement states, the line after it has the form `|| { echo "<message>" >&2; exit 3; }`, and the assignment, the `swift test` line and the first `swift build` line stand in that order

#### Scenario: The pre-flight tests fail

- **WHEN** the `swift test` call of the pre-flight ends with a non-zero status
- **THEN** the script stops with exit status 3 and does not call `swift build`

##### Example: Failing pre-flight stops the release before the build

- **GIVEN** a copy of `scripts/release.sh` in a temporary git repository whose version files say 9.9.9, with stand-ins for `swift`, `xcrun` and `gh` first on `PATH`: the `swift` stand-in records its arguments and ends `swift test` with status 1
- **WHEN** the script is run for version 9.9.9
- **THEN** it ends with status 3, and `swift` was called once, with the five arguments `test`, `--package-path`, the tree, `--filter` and exactly the five classes of the requirement joined by `|`; git reports the tree as a working tree of the temporary repository other than its main one, checked out at the commit being released and not on a branch, and the tree holds `scripts/release.sh`

##### Example: Passing pre-flight is followed by the build

- **GIVEN** the same copy and stand-ins, the `swift` stand-in ending `swift test` with status 0 and every other call with status 7
- **WHEN** the script is run for version 9.9.9
- **THEN** `swift` was called twice, first with `test` and then with `build`, and the script ends with status 7, the status the stand-in gives `swift build`
