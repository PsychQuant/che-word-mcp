## MODIFIED Requirements

### Requirement: replace_content_control_content replaces rich-text SDT content

The MCP tool `replace_content_control_content` SHALL replace the full XML content of a rich-text or group SDT identified by id. The tool accepts `doc_id`, `id`, and `content_xml` arguments.

The tool SHALL reject `content_xml` in exactly these four cases, and this list is closed: with leading and trailing whitespace removed it begins with `<?xml`; it contains the text `<w:sdt`; it contains the text `<w:body`; it contains the text `<w:sectPr`. The tool applies no other check to `content_xml`: it does not check that the fragment is well-formed, or that it contains only runs, paragraphs or tables. Supplying such a fragment is the caller's responsibility. The checks are a deny list, not an allow list: the description of the tool in `allTools` SHALL call them `禁止清單`, and SHALL NOT contain `白名單`, `whitelist` or `allowlist` in any letter case.

When `content_xml` is rejected, the tool SHALL return an error `disallowed_element` naming what was found: `<?xml`, `w:sdt`, `w:body` or `w:sectPr`.

#### Scenario: Replace succeeds with paragraph fragment

- **GIVEN** a rich-text SDT id=100000 with placeholder content
- **WHEN** the tool is invoked with `id: 100000, content_xml: "<w:p><w:r><w:t>Hello</w:t></w:r></w:p>"`
- **THEN** the SDT's `<w:sdtContent>` now contains the supplied paragraph
- **AND** the SDT's `<w:sdtPr>` is unchanged

#### Scenario: Replace rejects nested SDT

- **WHEN** the tool is invoked with `content_xml` that contains `<w:sdt>`
- **THEN** the tool returns error code `disallowed_element` naming `w:sdt`

#### Scenario: Replace rejects an XML declaration

- **WHEN** the tool is invoked with `content_xml` that, with leading and trailing whitespace removed, begins with `<?xml`
- **THEN** the tool returns error code `disallowed_element` naming `<?xml`

##### Example: XML declaration after leading whitespace

- **GIVEN** a document with one content control
- **WHEN** the tool is invoked with the id of that control and `content_xml` equal to two spaces followed by `<?xml version="1.0"?><w:p/>`
- **THEN** the result is an error whose text contains `disallowed_element` and `<?xml`

#### Scenario: The tool description calls the check a deny list

- **WHEN** the description of `replace_content_control_content` in `allTools` is read
- **THEN** it names the checks `禁止清單` and uses none of the words for an allow list

##### Example: Description of replace_content_control_content

- **GIVEN** the description of the tool `replace_content_control_content` registered by `allTools`
- **WHEN** it is read
- **THEN** it contains `禁止清單` and contains none of `白名單`, `whitelist` and `allowlist` in any letter case
