## Problem

The Direct Mode lists are derived from the tool schemas: a tool is listed when its schema has `source_path` and does not require `doc_id`. `list_custom_xml_parts` meets that rule, but its handler is a stub: it only checks that `doc_id` or `source_path` was given and returns `[]` without opening the document, so a missing path and a document with custom XML parts get the same answer. Listing it tells clients they can read a document with it, which the issue's Expected (tools that read the document through `source_path`) does not allow. The requirement's title also says "with source_path alone", which reads as if a tool needed no other parameter, while what it means is that `source_path` takes the place of `doc_id`.

## Root Cause

The schema rule cannot see whether a handler reads the file. The only tool where the two differ is a stub awaiting its implementation (#321).

## Proposed Solution

MODIFIED requirement: the definition excludes `list_custom_xml_parts` by name, with the reason, alongside `classify_form` and `apply_form`; it says `source_path` names the document in place of `doc_id` and the tool's other required parameters still apply. Both lists drop `list_custom_xml_parts`, the `README.md` count becomes 33, and the test's exclusion set gains it.

## Non-Goals

- Implementing `list_custom_xml_parts` (#321). When it reads the document, it is removed from the exclusion and returns to both lists.
- No change to any tool's schema or behaviour.

## Success Criteria

Both lists name the 33 tools the definition gives, `README.md` states 33, and the documentation test passes; adding `list_custom_xml_parts` back to either list makes it fail.

## Impact

- Affected specs: `che-word-mcp-tool-count-docs` (modified)
- Affected code:
  - Modified: Sources/CheWordMCP/Server.swift, README.md, Tests/CheWordMCPTests/Issue308DirectModeListTests.swift
  - New: (none)
  - Removed: (none)
