# Two Modes: Direct Mode vs Memory Mode

che-word-mcp 提供兩種操作模式。大多數的 Direct Mode 工具也接受 `doc_id`，可以讀已經用 `open_document` 開啟的文件；兩個參數在同一次呼叫裡擇一使用。編輯工具只有 Memory Mode。Memory Mode 在 README 與 server instructions 裡叫 Session Mode，指的是同一件事。

## Direct Mode（`source_path`）

直接傳入 `.docx` 檔案路徑，一次呼叫完成。不需要先 `open_document`。

```
get_text(source_path="/path/to/file.docx")
export_markdown(source_path="/path/to/file.docx", path="/path/to/output.md")
```

### 特性

- **單次呼叫**：parse → 處理 → 回傳/寫檔
- **無狀態**：不佔用伺服器記憶體，處理完即釋放
- **不編輯文件**：只從磁碟讀取文件來回傳內容，逐步編輯要用 Memory Mode。`export_markdown` 與 `export_script` 另外會寫出輸出檔

### 支援 Direct Mode 的工具

下表與 `README.md` 的 Direct Mode 清單是同一份，`Issue308DirectModeListTests` 拿它和工具的 schema 比對（#319）。工具的其他必要參數照樣要給，例如 `search_text` 的 `query`、`export_markdown` 的 `path`。

| 分類 | 工具 |
|------|------|
| 讀取內容 | `get_text`, `get_document_text`, `get_paragraphs`, `get_document_info`, `get_cell_paragraphs`, `search_text`, `search_text_batch`, `find_inline_math_gaps`, `estimate_paragraph_for_page` |
| 列出元素 | `list_images`, `list_styles`, `get_tables`, `list_comments`, `find_unresolved_comments`, `list_hyperlinks`, `list_bookmarks`, `list_footnotes`, `list_endnotes`, `get_revisions`, `list_content_controls`, `get_content_control`, `list_custom_xml_parts`, `list_numbering_definitions`, `get_numbering_definition`, `get_style_inheritance_chain` |
| 屬性 | `get_document_properties`, `get_section_properties`, `get_all_sections`, `get_section_header_map`, `get_word_count_by_section` |
| 匯出 | `export_markdown`, `export_script`, `get_script_coverage`, `export_revision_summary_markdown`, `export_comment_threads_markdown` |

有 `source_path` 參數的工具不一定屬於 Direct Mode：`classify_form` 與 `apply_form` 是檔案到檔案的工具，不用 `doc_id`；`splice_omath_from_source` 這類工具的 `source_path` 是複製來源，仍然需要 `doc_id`。

### Fidelity Tier

| Tool | Tier | 輸出 |
|------|------|------|
| `get_text`（別名 `get_document_text`） | 1 | 純文字（回傳內容） |
| `export_markdown` | 2 | Markdown + 圖片（寫檔） |

### 效能

```
get_text:        source_path → DocxReader.read(~0.64s) → getText(<1ms) → 回傳文字
export_markdown: source_path → DocxReader.read(~0.64s) → WordConverter(<1ms) → 寫 .md + figures/
```

---

## Memory Mode（`doc_id`）

先用 `open_document` 將文件載入記憶體，再透過 `doc_id` 執行多次操作。

```
open_document(path="/path/to/file.docx", doc_id="report")
get_paragraphs(doc_id="report")
insert_paragraph(doc_id="report", text="New paragraph")
format_text(doc_id="report", ...)
save_document(doc_id="report", path="/path/to/output.docx")
close_document(doc_id="report")
```

### 特性

- **有狀態**：文件常駐記憶體，後續操作免重複 parse
- **多次操作**：開啟一次，可執行任意多次讀寫操作
- **適合編輯**：插入、刪除、格式化、表格操作等

### Tools

所有接受 `doc_id` 的 tools：`insert_paragraph`, `format_text`, `insert_table`, `save_document` 等編輯與存檔工具，以及 `get_paragraphs` 這類同時支援 Direct Mode 的讀取工具。

### 效能

```
open_document    → DocxReader.read()   → 存入記憶體（~0.64s，只做一次）
get_paragraphs   → 讀取記憶體         → <1ms
insert_paragraph → 修改記憶體         → <1ms
save_document    → DocxWriter.write()  → ~20ms
```

---

## 選擇指引

```
需要修改文件？
  ├─ 是 → Memory Mode（open → edit → save）
  └─ 否 → 需要什麼輸出？
            ├─ 純文字 → get_text(source_path=...)           Tier 1
            ├─ Markdown + 圖片 → export_markdown(...)       Tier 2
            └─ 比較差異 → 先 open 兩份，再 compare_documents(doc_id_a=..., doc_id_b=...)
```

| 需求 | 模式 | Tool | 原因 |
|------|------|------|------|
| AI 快速閱讀 | Direct | `get_text` | 一次呼叫，純文字 |
| AI 結構化閱讀 | Direct | `export_markdown` | Markdown 格式 + 圖片 |
| 修改文件 | Memory | `open` → edit → `save` | 需要多步驟 |
| 建立新文件 | Memory | `create` → 組裝 → `save` | 需要多步驟 |
| 比較兩份文件 | Memory | `open` 兩份 → `compare_documents` | 需要 `doc_id_a` 與 `doc_id_b` |
