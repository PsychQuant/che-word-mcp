## MODIFIED Requirements

### Requirement: README tool counts agree with the tables and the server

Inside the tool section, the lines the check reads are written in one form, and each rule of this requirement says what is refused; a line that no rule names is prose and is not read. The rules for lines are these: a line that contains `|` SHALL start with `|` and, trailing spaces aside, end with a `|` that is not escaped (a `|` directly after a `\` is an escaped pipe: it belongs to its cell and does not end it); a line whose first character other than a space or tab is `#` SHALL start with that `#` (a heading is its `#` characters from the first column followed by one or more spaces or tabs and then its text: this holds for the level-2 heading that starts the section, for the one that ends it and for a level-3 heading); no line SHALL contain `<!--`; and no line SHALL start, leading spaces or tabs aside, with three backticks or three tildes. The rules for lines hold for the heading of the tool section too. A blank line is an empty line or a line of spaces and tabs only. The heading of the tool section SHALL NOT stand inside a fenced code block or an HTML comment that the lines before it leave open, the two being read as the requirement "Direct Mode lists match the tools using source_path instead of doc_id" reads them. A table is a run of consecutive lines that start with `|`: its first line is a header row, its second line SHALL be a separator row (every cell dashes, with an optional colon at either end) with as many cells as the header row, and its rows follow, and when the second line is not such a separator row no tool row is read from that table; a line that names a tool in its first cell SHALL NOT be the first line of a table. A table SHALL have at least two lines: a header row with no line of the table after it is refused. Below the separator row, every row of a table SHALL name a tool in its first cell, so that the rows a reader sees are the rows counted. A refused line that starts with `|` is still a line of its table, and when it is the first or second line of the table no tool row is read from that table; nor is one read from a table whose first line names a tool. The separator row is not compared with a header row that is refused. Lines end at a line feed or a carriage return and a line feed. The line directly under the last line of a table, a table of one line included, SHALL be blank or a heading: GFM reads a line of text there as a row of the table. The rule refuses every other line there, a list item or a quote that would end the table included, so that the check need not know what ends a table.

The first cell of a table row is the text between its leading `|` and the next `|` that is not escaped. A tool row is a row of a table of the tool section, below the header row and the separator row, whose first cell names a tool as a backticked identifier; the first cell of a tool row SHALL name exactly one tool, and a tool row counts once however many tools its first cell names. In each README, every level-3 heading inside the tool section that has at least one tool row under it is a category heading; it SHALL state a count of tools, and that count SHALL be the number of tool rows under it. A level-3 heading that has no tool row under it and states a count in the form of its README is a category heading too: its count SHALL be the number of tool rows under it, which is zero. A level-3 heading that has no tool row and states no such count is not a category heading, and a label-like line under it is not read. `README.md` writes a category count as `(N tools`, not directly followed by an ASCII letter, and `README_zh-TW.md` writes it as `(N 個`, where N is written in the digits `0` to `9`; a category heading that states no count in that form, such as `(1 tool)`, `(6 Tools)`, `(6 toolsets)` or `（6 個）`, does not satisfy this requirement. No tool row SHALL come before the first level-3 heading of the tool section. The heading of the tool section SHALL state the number of tools in `allTools`, written as `(N Total)` in `README.md` and as `（共 N 個）` in `README_zh-TW.md`, and the counts of the category headings SHALL add up to that number. A number of 9223372036854775807 or more agrees with no count and with no other number, however it is written.

Under a category heading that has tool rows, a line that is neither a table row nor a heading is label-like when, trailing `*` characters and spaces set aside, it either ends with `:` or `：` and contains `(` or `（` directly followed by a digit, ASCII or full-width, or ends with the bracket that closes such an opening one, with nothing between the two but a number (digits, ASCII or full-width, which may have decimal parts after a `.`), alone or followed by a comma and any text, or none, which may hold brackets of its own; an ASCII bracket is closed by an ASCII one and a full-width bracket by a full-width one (a label that lost its colon). A line that starts with `#` and is not a heading is such a line like any other. A label-like line SHALL be a sub-table label: it ends, trailing spaces and tabs set aside, with `:` or `：` and contains `(` directly followed by a number written in the digits `0` to `9` and then `)`, `,` or `，`, such as `Core (6):`, `Advanced (5, **v3.11.0**):` or `基本 (6)：`. A sub-table label SHALL state the number of tool rows between it and the next sub-table label, the next level-3 heading or the end of the tool section, whichever comes first. When a category has at least one sub-table label, no tool row of that category SHALL come before its first sub-table label.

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

##### Example: Text directly under a tool table

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|`, ``| `apply_form` | Tidy a form |`` and, with no blank line between, one of the lines `More text.`, `- a list item` and a line that holds only a no-break space (U+00A0) in turn, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** in each case the check reports exactly one problem: that line stands directly under a table

##### Example: Refused row inside a table

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|`, a row without the trailing pipe (``| `classify_form` | Read a form``) and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem, which names the row without the trailing pipe, and the only tool read from the section is `apply_form`

#### Scenario: The tool section stands inside something opened above it

- **WHEN** the lines before the heading of the tool section leave a fenced code block or an HTML comment open
- **THEN** the documentation test fails and says which of the two it is

##### Example: Total inside a comment in the section heading

- **GIVEN** a tool section whose lines are `## Available Tools <!-- (2 Total) -->`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms against a server that registers one tool
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem: the section heading contains an HTML comment opener; the total in it is compared neither with the counts nor with the registered tools

##### Example: Total that differs from the registered tools

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms against a server that registers two tools
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem: the section heading states 1 and the server registers 2

##### Example: Total and counts too large to hold

- **GIVEN** a tool section whose lines are `## Available Tools (9223372036854775809 Total)`, `### Forms (9223372036854775808 tools)`, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports exactly two problems: the category heading does not state its one tool row, and the counts do not add up to the total

##### Example: Label directly under a tool table

- **GIVEN** a tool section whose lines are `## Available Tools (2 Total)`, `### Forms (2 tools)`, `| Tool | Description |`, `|---|---|`, ``| `apply_form` | Tidy a form |``, with no blank line between `Core (1):`, then a blank line, `| Tool | Description |`, `|---|---|` and ``| `classify_form` | Read a form |``, checked with the `README.md` forms against a server that registers two tools
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem: `Core (1):` stands directly under a table; it is not read as a label

##### Example: Label directly under a table of one line

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `| A | B |`, with no blank line between `Core (1):`, then a blank line, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms against a server that registers one tool
- **WHEN** its counts are checked
- **THEN** the check reports exactly two problems: `| A | B |` is a table of one line, and `Core (1):` stands directly under a table; it is not read as a label

##### Example: Label with a number too large to hold

- **GIVEN** a tool section whose lines are `## Available Tools (1 Total)`, `### Forms (1 tools)`, `Core (99999999999999999999):`, `| Tool | Description |`, `|---|---|` and ``| `apply_form` | Tidy a form |``, checked with the `README.md` forms
- **WHEN** its counts are checked
- **THEN** the check reports exactly one problem, which quotes the label as written and gives no other number for it than its one tool row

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

### Requirement: Version history is kept only in the changelog

Each README SHALL have exactly one version history section: in `README.md` it starts at the line that reads exactly `## Version History` and in `README_zh-TW.md` at the line that reads exactly `## 版本歷史`, written from the first column, and it ends at the next level-2 heading (a line that, after at most three leading spaces, starts with `##` followed by a space or a tab) or at the end of the file, lines ending at a line feed or a carriage return and a line feed; a heading written by underlining its text with dashes is not read as the end of the section. One line of that section SHALL begin with a letter and hold only letters, spaces, ASCII commas and ASCII periods before the text `[CHANGELOG.md](CHANGELOG.md)`, and each of the lines directly before and after it SHALL be blank, the heading of the section or outside the section, and no fenced code block or HTML comment opened between the heading of the section and that line SHALL stand open before it; this is the only form the check takes for the link, because a line written so is a paragraph of ordinary text: not a quote, a list item, code, an image or the title of another link. No line of the section SHALL contain `<!--` or start, leading spaces or tabs aside, with three backticks, three tildes or `<` (such a line can open an HTML block, inside which Markdown is not read; the check refuses it without telling whether it does). A line that starts with `<` and contains `<!--` is reported for the comment opener only; any other line is reported for each of these rules it breaks. The heading of the section SHALL NOT stand inside a fenced code block or an HTML comment that the lines before it leave open, the two being read as the requirement "Direct Mode lists match the tools using source_path instead of doc_id" reads them. The section SHALL NOT keep a version history table: no table row of the section has a first cell that begins with a version. A table row here is any line of the section that contains `|`; its first cell is the text, leading spaces aside, between its leading `|` if it has one and the next `|` that is not escaped (a `|` directly after a `\`). A first cell begins with a version when, after every `[`, `*`, `_`, `~`, `\` and backtick in it is removed and leading spaces are set aside, it begins with an optional `v` or `V` followed by digits, a `.` and a digit. A row written inside a quote is a row: the `>` characters at the start of the line, and the spaces after them, are set aside before its first cell is read. Table rows outside the version history section are not checked by this requirement.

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
