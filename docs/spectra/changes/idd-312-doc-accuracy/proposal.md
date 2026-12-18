## Why

Seven statements in the READMEs, the server instructions, a tool description and the developer notes say something the server does not do (issue #312). A caller that follows them is refused (`insert_image_watermark`, `apply_form`), expects a setting that is never written (`set_columns`), or reads Direct Mode as read-only although two Direct Mode tools write files. The requirement for `replace_content_control_content` itself says the tool rejects every element outside a whitelist; the tool has only four deny checks.

## What Changes

- Server instructions: the Direct Mode row of the mode table no longer says "read-only" or "Tools that take `source_path`"; it points to the `Direct Mode Tools` section. The Direct Mode subsection says that `export_markdown` and `export_script` write an output file.
- `README.md`: the Direct Mode heading and its paragraph say the same; the Dual-Mode feature line of both READMEs no longer says read-only.
- `README.md` and `README_zh-TW.md`: the rows of `insert_image_watermark` (save, then open again with `open_document`), `set_columns` (`equal_width` is not written either), `apply_form` (an existing `output_path` is refused without `overwrite: true`) and `replace_content_control_content` (deny list).
- Tool description of `replace_content_control_content`: "白名單" becomes "禁止清單", with the four checks.
- `CLAUDE.md`: item 3 of the version checklist lists everything `Issue306ToolCountDocsTests` checks and states the manifest rule correctly.
- Spec `che-word-mcp-tool-count-docs`: the requirement "Direct Mode lists match the tools usable with source_path alone" and its first Scenario are renamed to "…using source_path instead of doc_id"; a new requirement covers the wording of Direct Mode.
- Spec `che-word-mcp-insertion-tools`: the requirement of `replace_content_control_content` states the four deny checks that exist.

## Non-Goals (optional)

- No handler changes. `set_columns` still drops `equal_width` and `separator` (issue #336); the check of `replace_content_control_content` is not hardened (PsychQuant/ooxml-swift#254); the export tools still accept an output path equal to `source_path` (issue #322).
- `README_zh-TW.md` gets no Direct Mode section here (issue #319).
- No design document: every change is a wording change next to the behaviour it describes.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `che-word-mcp-tool-count-docs`: one requirement renamed (with its first Scenario), one requirement added on how Direct Mode is described.
- `che-word-mcp-insertion-tools`: the requirement of `replace_content_control_content` states the deny checks that exist and how the tool description names them.

## Impact

- Affected specs: `che-word-mcp-tool-count-docs`, `che-word-mcp-insertion-tools`
- Affected code:
  - Modified: `Sources/CheWordMCP/Server.swift`, `README.md`, `README_zh-TW.md`, `CLAUDE.md`, `Tests/CheWordMCPTests/Issue308DirectModeListTests.swift`
  - New: `Tests/CheWordMCPTests/Issue312DocAccuracyTests.swift`
  - Removed: (none)
