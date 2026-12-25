## Problem

The server instructions returned at MCP `initialize` list 19 tools under "Direct Mode Tools (source_path supported)", and `README.md` says "19 tools support Direct Mode" with a different set of 19. The registered tools whose input schema has a `source_path` property number 38, and 34 of them can be called with `source_path` alone, without `open_document`. A client that reads the instructions opens a session for the 15 tools missing from the list. The instructions also say that `open_document` enables track changes by default, while its `track_changes` parameter defaults to false.

## Root Cause

Both lists are written by hand and no test compares them with the tools the server registers, so tools added after the lists were written were never added to them. Not every tool with `source_path` belongs in the list: `classify_form` and `apply_form` are file-to-file tools described in their own section, and the two `splice_*_from_source` tools require a session `doc_id` and use `source_path` for the document they copy from.

## Proposed Solution

A tool belongs to Direct Mode when its input schema has a `source_path` property and does not list `doc_id` as required, except `classify_form` and `apply_form`. The instructions' "Direct Mode Tools" section and the `README.md` table list exactly those tools, grouped by category, and `README.md` states their number. The instructions do not state that number as "N tools", because their only stated tool total must be the registered total. The Common Workflows line about `open_document` says that track changes are off unless `track_changes: true` is passed. A test derives the set from `allTools` and compares it with both lists and with the stated number.

## Non-Goals

- No change to any tool's schema or behaviour.
- `README_zh-TW.md` has no Direct Mode list; its per-row "支援 Direct Mode" notes and the other README wording are left to the documentation pass tracked separately.
- The `(Direct Mode)` notes inside the `README.md` tool tables are not checked by this change.

## Success Criteria

- The test that compares the Direct Mode lists with the schema fails on the current lists, naming the missing tools, and passes after the lists are rewritten.
- The instructions no longer say that track changes are enabled by default.
- Every existing `Issue306ToolCountDocsTests` case still passes, including the check that the instructions state no tool total other than the registered one.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `che-word-mcp-tool-count-docs`: adds a requirement that the Direct Mode lists match the tools usable with `source_path` alone, and a requirement that the instructions state the track-changes default of `open_document` correctly.

## Impact

- Affected specs: `che-word-mcp-tool-count-docs`
- Affected code:
  - Modified: Sources/CheWordMCP/Server.swift
  - Modified: README.md
  - New: Tests/CheWordMCPTests/Issue308DirectModeListTests.swift
