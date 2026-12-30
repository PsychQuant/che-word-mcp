## ADDED Requirements

### Requirement: insert_paragraph takes the formatting Word's Enter would give the new paragraph

`insert_paragraph` SHALL accept an optional boolean `inherit_format`, default `true`. The rules below apply when the paragraph is placed by `after_text` or `before_text`, `style` is absent, `inherit_format` is not `false`, and the anchor text was found in a paragraph of the document body; that paragraph is the anchor paragraph. In every other case the new paragraph SHALL take no formatting from its surroundings: when `style` is given it has that style only, and when the anchor text was found inside a table or a content control the new paragraph stands beside that table or content control. The rules apply to tracked and untracked insertions alike.

- With `after_text`, when the style of the anchor paragraph names a different style in `w:next`, the new paragraph SHALL have that style and nothing else of the anchor paragraph.
- Otherwise the new paragraph SHALL have the paragraph properties of the anchor paragraph, its style, numbering and outline level included.
- In that second case the text of the new paragraph SHALL have the run formatting of the anchor paragraph's mark; when the mark has none, that of the last run with text (`after_text`) or the first run with text (`before_text`) of the anchor paragraph.
- A section break, page break before, hidden-text marks (`w:vanish`, `w:specVanish`, `w:webHidden`) and revision markers SHALL NOT be copied.

#### Scenario: Insert after body text

- **WHEN** a paragraph is inserted after the text of a paragraph with a first-line indent
- **THEN** the new paragraph has the same first-line indent

##### Example: Indent and colour of the anchor paragraph

- **GIVEN** a paragraph "Alpha paragraph." with `w:firstLine="720"` and the colour `1F3864` on its paragraph mark
- **WHEN** `insert_paragraph(after_text: "Alpha paragraph.", text: "New paragraph.")` is called and the document is saved
- **THEN** the new paragraph has `w:firstLine="720"` and its run has the colour `1F3864`

##### Example: Formatting of the adjacent run

- **GIVEN** a paragraph "Alpha paragraph." without paragraph-mark formatting, whose run is Times New Roman in 12 pt
- **WHEN** `insert_paragraph(after_text: "Alpha paragraph.", text: "New paragraph.")` is called and the document is saved
- **THEN** the run of the new paragraph is Times New Roman in 12 pt

#### Scenario: Insert after a heading

- **WHEN** a paragraph is inserted after the text of a heading whose style names `Normal` in `w:next`
- **THEN** the new paragraph has the style `Normal` and none of the heading's direct formatting

##### Example: Paragraph after Heading 1

- **GIVEN** a paragraph "Methods" with the style `Heading1` and a left indent of 360, where `Heading1` has `<w:next w:val="Normal"/>`
- **WHEN** `insert_paragraph(after_text: "Methods", text: "New paragraph.")` is called and the document is saved
- **THEN** the new paragraph contains neither `Heading1` nor `w:left="360"`

#### Scenario: Insert before a heading

- **WHEN** a paragraph is inserted before the text of a heading
- **THEN** the new paragraph has the style of the heading, as Enter at the start of a heading does in Word

##### Example: Paragraph before Heading 1

- **GIVEN** a paragraph "Methods" with the style `Heading1`
- **WHEN** `insert_paragraph(before_text: "Methods", text: "New paragraph.")` is called and the document is saved
- **THEN** the new paragraph contains `<w:pStyle w:val="Heading1"/>`

#### Scenario: The anchor paragraph is hidden or starts a page

- **WHEN** the anchor paragraph has page break before and a hidden paragraph mark
- **THEN** the new paragraph has neither, and keeps the other paragraph properties

##### Example: Hidden mark and page break before

- **GIVEN** a paragraph with `<w:pageBreakBefore/>`, `w:firstLine="720"` and `<w:vanish/>` on its mark
- **WHEN** a paragraph is inserted after its text and the document is saved
- **THEN** the new paragraph has `w:firstLine="720"` and contains neither `pageBreakBefore` nor `vanish`

#### Scenario: Inheritance is turned off or a style is given

- **WHEN** `inherit_format: false` or `style` is given
- **THEN** the new paragraph has nothing of the anchor paragraph's formatting

##### Example: inherit_format false

- **GIVEN** the paragraph of the Example "Indent and colour of the anchor paragraph"
- **WHEN** a paragraph is inserted after its text with `inherit_format: false` and the document is saved
- **THEN** the new paragraph contains neither `w:firstLine` nor `1F3864`

##### Example: Explicit style

- **GIVEN** the paragraph of the Example "Indent and colour of the anchor paragraph"
- **WHEN** a paragraph is inserted after its text with `style: "Heading1"` and the document is saved
- **THEN** the new paragraph contains `<w:pStyle w:val="Heading1"/>` and no `w:firstLine`

#### Scenario: The anchor text is inside a table

- **WHEN** the anchor text is found in a table cell
- **THEN** the new paragraph stands after the table and has none of the cell's formatting

##### Example: Anchor text in a table cell

- **GIVEN** a table whose only cell reads "cell", bold and with a first-line indent
- **WHEN** `insert_paragraph(after_text: "cell", text: "New paragraph.")` is called and the document is saved
- **THEN** the new paragraph contains neither `<w:ind` nor `<w:b/>`
