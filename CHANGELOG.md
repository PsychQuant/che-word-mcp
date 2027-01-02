# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- **`get_revisions` 標出只在段落標記上的修訂**：Word 給新段落的標記與文字各一個 id，清單因此有兩筆，其中一筆沒有文字。
  那一筆現在註明 `(paragraph mark)`。
- **`execute_script` 可以直接填 slot 的值**（PsychQuant/macdoc#328）：新參數 `slot_values`，key 是 slot 名，value 是字串，
  清單 slot 是字串陣列，不必改腳本。沒寫到的 slot 用腳本的值；腳本沒有宣告的名稱、型別不符、含換行或 tab 的值
  都拒絕，不寫出檔案。
- **`export_script` 的 slot 可以只取代標籤之後的文字，也可以收一串段落**（PsychQuant/macdoc#326、PsychQuant/macdoc#327）：
  `slots` 的每一項新增選填的 `after`（標籤文字）與 `list`（布林值），兩者不能並用，只適用 `word/document.xml`
  走 raw channel 的文件。
- **讀取與搜尋工具會說明文件有待處理的修訂**（#282 的一部分）：這些工具顯示的是修訂全部接受後的文字，原本沒有說。沒有修訂的文件輸出不變。
  - `get_text`／`get_document_text`、`get_paragraphs`、`get_text_with_formatting`、`export_markdown` 附一則 Advisory，寫出修訂筆數；`get_paragraphs` 另在有修訂的段落標註 `[2 pending revisions]`。
  - `search_text` 另外列出只出現在原文（已刪除的字，或跨過刪除處）的地方，以及接受修訂後才成立的符合，附修訂 id。
  - `get_paragraph_runs` 寫出 run 所屬修訂的 id、類型、作者、日期，以及被刪除的文字。
  - **行為改變**：本 session 內以追蹤修訂刪除的文字，這些工具在存檔前也不再顯示，和重新開啟之後一樣。
  - 還沒有：選擇原文或標記視圖的 `view` 參數；插入裡另有刪除（或連結、欄位）的修訂，文字仍讀不到，現在會明說。
- **`format_text` 可以只改段落裡的一段文字**（#324）：新參數 `find` 指定要格式化的文字，`text_instance` 選第幾個（預設第 1 個）；前後文字的格式不變，必要時把 run 切開，也可以搭配 `as_revision: true`。沒有 `find` 時和以前一樣改整個段落。
  - 連結、欄位、內容控制項與已刪除的文字不搜尋，比對也不跨過它們。找不到、`text_instance` 超出範圍、或文字只占一個含 tab／換行／參照的 run 的一部分時拒絕，不改任何內容。
- **`list_custom_xml_parts` 真的列出 CustomXml parts**（#321）。原本不論文件內容都回 `[]`。現在依 `word/document.xml` 的 customXml 關係列出每個部件的 `part`、`store_item_id`、`target_namespaces`、`root_element`，讀不到的欄位是 `null`；檔案不存在時回 `isError`。它因此列進 Direct Mode 清單。
- **`get_numbering_definition` 可以用 `source_path` 代替 `doc_id`**（#321），和 `list_numbering_definitions` 一樣。Direct Mode 工具現在是 35 個，新的測試逐一呼叫它們，確認不需要開檔、也不改動來源檔案。
- **`set_paragraph_format` 可以設定縮排**（#278）：新參數 `first_line_indent`、`hanging_indent`、`left_indent`、`right_indent`，單位 twips，也可以搭配 `as_revision: true`。首行縮排與凸排不能同時給；設定其中一個會清掉段落原有的另一個。
  - **行為改變**：這個工具現在只改有給的參數。原本只給段前距離時，段落原有的行距與段後距離會消失；`as_revision: true` 時，樣式、編號等其他段落格式也會消失。
- **`enable_track_changes` 遇到只差大小寫或前後空白的既有作者時會說明**（#287）：作者和 `word/people.xml` 裡的人、或既有修訂的作者，是同一個名字的不同寫法時，回覆附上 Advisory 並寫出既有的寫法。Word 把兩種寫法當成兩個人。名字照呼叫端給的使用，不自動改。

### Fixed

- **`delete_header` 與 `delete_footer` 一併移除所有參照**（#303，ooxml-swift 3.23.0）：以前存出的 `word/document.xml`
  還引用已刪除的 relationship，Word 可能回報檔案損毀。現在最後一節與以段落結束的各節，default／first／even 三種參照都移除；
  某一節少了某種參照時，顯示前一節的頁首或頁尾，這是格式本身的規則。
- **`update_all_fields` 列出沒有更新的 SEQ 欄位**（PsychQuant/ooxml-swift#56）：原樣保留的內容裡的編號（例如儲存格裡的
  區塊內容控制項）仍是舊的，以前回報完成，或回報文件沒有 SEQ 欄位。現在逐一列出。
- **`insert_text` 只加字，不再把整段重寫成一個 run**：以前段落其他文字的格式、tab、圖，以及別人的 `<w:ins>` 都會不見，
  回覆仍說成功。現在文字放進指定位置，沿用該處的格式，其餘原樣。
  - **行為改變**：位置落在別人的追蹤插入裡面、會切開含 tab 或圖的 run，或段落有放在連結、欄位、內容控制項裡的文字而位置
    無法對應時，拒絕並說明原因，文件不變。不給 `position` 時照舊加在段尾。
  - 工具說明寫明會拒絕的位置；段落只有連結的文字時，錯誤訊息不再建議「小於 0 的位置」。
- **接受或拒絕搬移的其中一半，兩半一起處理，回覆也說明**（#289，ooxml-swift 3.23.0）：以前只清掉標記，文字在原處與新處
  都留著。現在文字只留在一處，回覆列出一併處理的 id；檔案裡找不到另一半時也會說。
- **全部接受與全部拒絕也處理段落標記、表格列與格式變更紀錄，並說出沒有處理的**（#323，ooxml-swift 3.23.0）：
  `accept_all_revisions`、`reject_all_revisions`，以及 `accept_revision`／`reject_revision` 的 `all: true`。以前略過這些，
  仍回報全部成功。
  - **行為改變**：筆數改成實際處理的修訂標記數，處理前後各數一次文件裡的標記；以前只數 `get_revisions` 列得出的。
    搬移的兩端各算一個。
  - 留下的逐筆列出 id 與原因；`get_revisions` 不列的，列出 id 與文件裡剩下的標記種類和數量。
  - 還不能處理、會列為留下的：拒絕時表格與分節的舊格式；格式不同的兩段要因段落標記刪除而合併；被刪的段落標記後面
    沒有段落；被刪的列是垂直合併的開頭；儲存格的插入、刪除與合併。標準沒有規定 Word 怎麼做，也還沒有量過。
- **把最後一個已解決的註解改回未解決，存檔後不再變回已解決**：`resolve_comment(resolved: false)` 之後沒有任何回覆或
  已解決的註解時，以前不標記 `word/commentsExtended.xml`，舊檔原樣留下。現在每次都標記，由 ooxml-swift 3.23.0 決定要不要重寫。
- **別人的修訂與格式在編輯後留得住，拒絕也真的還原**（ooxml-swift 3.23.0）。修正在函式庫，這裡加上從開檔到存檔的測試：
  - Word 寫的格式變更紀錄（`w:rPrChange`、`w:pPrChange`），在編輯同一段之後仍在（#279、#284）。
  - 拒絕格式變更時恢復原來的格式（#288）；拒絕從檔案讀入的刪除時，文字恢復成 `<w:t>`（#291）。
  - `insert_text_as_revision` 插入的文字沿用插入點的格式（#296）。
  - 編輯過的段落裡，底線顏色與 `w:szCs` 自己的值留著（#277），`<w:lastRenderedPageBreak/>` 等子元素維持原來的順序（#297）。
- **第一個註解、註腳、尾註會登記進套件**（#301，PsychQuant/ooxml-swift#203）：文件原本沒有註解時，第一次
  `insert_comment` 寫出的 `word/comments.xml` 以前沒有列進 `[Content_Types].xml` 與 `word/_rels/document.xml.rels`，
  Word 顯示空白的註解。修正在 ooxml-swift 3.23.0；這裡加上從開檔到存檔的測試，並移除 #134 為
  `commentsExtended.xml` 自行標記那兩個檔的作法。
- **編輯帶有分節設定的段落，該節的版面設定不再遺失**（PsychQuant/ooxml-swift#228）：`w:pPr` 裡的 `w:sectPr` 以前
  在任何段落工具改過那一段之後消失，紙張方向、邊界與頁首頁尾參照併入下一節。
- **Word 存成審閱模式的文件，開檔後回報追蹤修訂是開著的**（#320，PsychQuant/ooxml-swift#227）：Word 寫的是
  `<w:trackRevisions/>`，以前讀不到，`open_document` 回報 disabled、`get_session_state` 回報 false。
- **`apply_form` 不再把檔案裡不合格式的 paraId 帶進回覆**（#302）：`skipped_cleanups` 只列 8 位十六進位的 `para_id`，其他的記在新欄位 `skipped_invalid_para_ids`，與 `classify_form` 相同。
  - `classify_form`／`apply_form` 的工具說明、README 與 4.10.0 的更新紀錄改得更準確：`checkbox_font` 改的是整份本文的方框、哪些 run 會略過、拒絕條件不是完整清單、兩個工具不檢查 Word 是否正開著檔案，以及編輯不一定要開 session。
- **XML 1.0 不能存的字元不再寫進文件**（#294，**行為改變**）：控制字元（tab、換行、歸位除外）、U+FFFE 與 U+FFFF 原本照寫，存出的檔案 Word 打不開。現在所有會寫入的工具都在動作之前拒絕，訊息寫出參數名稱（陣列與物件寫到哪一項，例如 `replacements[1].replace`）與字元代碼，不改任何內容。`find` 的搜尋文字、檔案路徑與唯讀工具不檢查；定位用的 `after_text`、`before_text` 會檢查。
- **`insert_column_break` 寫出真正的分欄符號**（`<w:br w:type="column"/>`）。原本寫的是 U+000C，XML 1.0 不能存這個字元，存出的檔案打不開。
- **`insert_caption` 的 `paragraph_index` 超出範圍時，錯誤訊息寫出呼叫端給的索引**（#216）。位置是 `below`（預設）時，原本寫的是加 1 之後的數字。
- **拒絕訊息補上測試**（#216）：新的表格式測試直接走協定入口，逐字比對各個拒絕的訊息與 `isError`，涵蓋原本沒有測試的各處；少數任何呼叫都走不到的拒絕列在測試檔開頭。
- **文字浮水印的四個問題**（#354）：
  - `insert_watermark` 的 `size` 現在會改變大小：文字撐滿外框，所以外框依 `size` 等比例縮放，預設值 72 的外框不變。**行為改變**：以前給了別的 `size`，畫面都和 72 一樣大；超過 1638 的值現在拒絕。
  - `color` 接受有 `#` 與沒有 `#` 的六位十六進位色碼，寫進檔案時只有一個 `#`。**行為改變**：其他寫法（例如 `red`）現在拒絕，原本會寫出 `#red`。
  - 浮水印和頁首文字在同一段、或包在 Word 圖庫的內容控制項裡時，`remove_watermark` 只拿掉浮水印，文字保留；再插入一次是取代，不會變成兩個。
  - 文件只有首頁或偶數頁頁首時，文字與圖片浮水印都會補一個 default 頁首，讓一般頁也有浮水印。已有分節的文件補在最後一節。
- **`list_images`（與 `get_document_info` 的圖片列）五種錯的狀態**（#353）：
  - 開檔時就有的孤兒不再說成會擋存檔，和這次編輯新增的分開列；以 `source_path` 讀檔時不預告存檔結果。
  - id 與檔名裡的換行與控制字元先跳脫，不能在清單裡多出一列。
  - 讀不到的 part 裡的圖片標 `unknown`，不再標 `yes`。
  - `word/document.xml` 宣告、但套件裡沒有圖檔的圖片列在它自己的 part 下，註明缺檔或外部連結，以及有沒有被引用。
  - 開啟中的文件用存檔會寫出的內容檢查，圖表 part 裡的孤兒現在認得出來。
- **字形提醒與 `update_cell` 的字型繼承認得佈景主題字型**（#286、#255）。同一軸有佈景主題字型時，它優先於旁邊寫的字型名稱（ECMA-376 §17.3.2.26）；原本查的是被蓋掉的那個名稱。
  - `replace_text` 的字形提醒現在依文件佈景主題查出實際字型，並一路查到 `<w:docDefaults>`。佈景主題沒有寫出字型（東亞字型常是空的）時不提醒，也不改查別的字型。
  - `update_cell` 填入沒有文字的儲存格時，只有佈景主題字型的鄰格也算有宣告字型。
- **`format_text` 與 `update_style` 的 `font_name` 對已有 `<w:rFonts>` 的文字與樣式有效**（#285）。原本回報成功卻沒有變，因為存檔時既有的 `rFonts` 優先於新的字型；Word 產生的文件裡幾乎每個 run 都有它，只寫 `w:hint` 也算。現在四個軸（ascii、hAnsi、eastAsia、cs）都設成指定的字型，蓋住它的佈景主題字型一併移除；`as_revision: true` 也一樣，原本的字型記在 `w:rPrChange`。
- **`add_person` 與 `update_web_settings` 第一次建立的 part 會登記進套件**（#359）。原本只把 `word/people.xml`、`word/webSettings.xml` 放進套件，`[Content_Types].xml` 沒有 Override，`word/_rels/document.xml.rels` 沒有 relationship，Word 看不到它們。兩個檔的其他位元組不變；舊版存出的檔案在下一次編輯同一個 part 時補上登記。
  - `add_person`／`update_person` 的名字含 `&`、`<`、`"` 時先跳脫再寫入，之後也找得到同一個人；原本會寫出壞掉的 XML。
  - `update_web_settings` 依 schema 的順序放元素。
  - `docProps/core.xml`、`word/settings.xml`、`word/styles.xml` 由 ooxml-swift 寫出，3.23.0 起第一次建立時也會登記（PsychQuant/ooxml-swift#203）。
- **11 個編輯工具在開啟既有檔案後的改動會寫進存檔**（#357）。原本工具與存檔都回報成功，存出的檔案卻沒有變：`add_row_to_table`、`add_column_to_table`、`delete_row_from_table`、`delete_column_from_table`、`insert_symbol`、`insert_horizontal_line`、`insert_continuous_section_break`、`set_keep_with_next`、`set_keep_lines`、`set_page_break_before`、`set_widow_orphan`。原因與 #245 相同；加了一個測試，直接改本文而沒有標記的 handler 會讓它失敗。
- **`set_widow_orphan` 寫的是 `<w:widowControl>`**（#357）。原本設定的是「段落中不分頁」（`keepLines`），`enable: false` 還會把既有的 `keepLines` 拿掉；現在不再碰 `keepLines`。
- **上面這些工具的改動開始寫進存檔後，另外四處會寫錯的地方**（#357）：`insert_symbol` 的 `position: "start"` 在開啟的檔案上把符號放到段尾；`insert_horizontal_line` 蓋掉段落原有的上、左、右等邊框，現在只設下邊框；`delete_row_from_table` 刪掉最後一列、`delete_column_from_table` 刪掉某一列的最後一格，會留下不合規格的空表格，現在回 `isError` 並指向 `delete_table`。
- **7 個只回報成功、不寫入的工具改回 `isError`**（#310，行為變更）：`set_language`、`set_text_direction`、`set_line_numbers`、`insert_index_entry`、`set_table_alignment`、`set_cell_vertical_alignment`、`insert_cross_reference` 現在回報尚未實作，並寫出缺少的是哪個 OOXML 元素；工具說明與 README 同步。
- **`sync_extended_comments` 也改回 `isError`**（#310，行為變更）：它沒有比對或修補任何註解 part，卻固定回報新增 0、移除 0。規格裡的修補行為仍未實作。
- **`insert_drop_cap` 也改回 `isError`**（#357，行為變更）：它把段落原樣存回去，從來沒有寫入或移除 `<w:framePr>`，卻回報首字放大已套用。
- **`insert_paragraph` 在本 session 開啟修訂時改為追蹤修訂插入**（#275）。過去即使
  `open_document(track_changes: true)` 並呼叫 `enable_track_changes(author:)`，新段落仍以原文寫入——
  沒有 `<w:ins>`、沒有作者，在 Word 裡看起來就是原作者寫的。現在新段落的 run 包在 `<w:ins>` 內，
  段落記號標上 `<w:pPr><w:rPr><w:ins …/></w:rPr></w:pPr>`，兩者共用一個修訂 id；每一種定位方式都一樣。
  作者是新參數 `author`，省略時用 session 作者；時間可用新參數 `date` 指定；結果訊息附上修訂 id。
  觸發條件是**本 session 的明確開啟**（`open_document`／`create_document` 傳 `track_changes: true`，
  或呼叫 `enable_track_changes`）；只看文件本身的修訂設定不會觸發，避免 session 沒有要求修訂，
  卻寫出作者為 "Unknown" 的修訂。
  - `author`／`date` 只在追蹤時讀取與驗證：必須是字串，`author` 不能含 XML 1.0 存不下的字元（tab／換行
    以外的控制字元、U+FFFE、U+FFFF），`date` 必須是帶時區、不帶小數秒的 ISO 8601 日期時間
    （`2026-10-01T00:00:00Z`）。`enable_track_changes` 的 `author` 也擋同一批字元。未追蹤時這兩個
    參數不論型別都忽略。
- **批次接受／拒絕會列出沒有處理成功的修訂**（#275）：`accept_all_revisions`、`reject_all_revisions`，以及
  `accept_revision`／`reject_revision` 的 `all: true`。過去函式庫拒絕處理的修訂留在文件裡，工具仍回報全部
  完成（4.10.0 記載的已知缺陷）；現在逐筆處理，寫成「Rejected N of M revision(s); K left pending」並列出
  每筆留下的修訂 id 與原因，原因與單筆 `accept_revision`／`reject_revision` 的說法相同。全部成功時四條路徑
  都回報「Accepted N revision(s)」／「Rejected N revision(s)」（`all: true` 過去回報「Accepted all revisions」／
  「Rejected all revisions」）；筆數包含頁首、頁尾、註腳與尾註的修訂，過去只算內文。
- **`open_document(track_changes: true)` 開啟本身已在修訂模式的文件時，作者不再是 "Unknown"**（#275）：
  檔案不帶作者（Word 依使用者記錄），過去因為文件已啟用就略過設定作者；現在補上預設作者。
- **`disable_track_changes` 對以 `track_changes: true` 開啟或新建的文件有效**（#275）：過去它回報「Track changes
  disabled」，但同一次呼叫存回文件時又被自動開啟，存檔仍是修訂模式。
- **`revert_to_disk`／`reload_from_disk`／`recover_from_autosave` 之後，session 開啟的修訂與作者仍然有效**
  （#275）。過去重新讀檔就回到檔案本身的設定。
- 補上 #280 的 MCP 端回歸測試：在修訂上方插入段落後，`accept_revision`／`reject_revision` 仍作用在同一筆修訂。
  修正本身在 4.10.0（函式庫端）。
- **`insert_image_watermark` 的拒絕訊息改寫成做得到的步驟**（#337，**行為改變**：只有訊息文字）。以 `create_document` 新建、還沒從磁碟讀回的文件，訊息原本叫人存檔後用 `open_document` 重新開啟，但同一個 `doc_id` 還開著時 `open_document` 會拒絕；現在寫 `save_document` 之後對同一個 `doc_id` 呼叫 `reload_from_disk`，或 `close_document` 之後再 `open_document`。規格同時補上這一條，並訂正 `replace_content_control_content`（不檢查 SDT 的類型）與文件測試規格的措辭。
- **`search_text`／`search_text_batch` 開啟 `match_options.math_script_insensitive` 時，查詢 `H0` 找得到文件裡的 `H₀`**（#355，**行為改變**）。原本查詢文字本身沒有上下標字元時，不會再做正規化比對，只有 `H₀` 找 `H0` 這個方向有效；定位文字與 `search_text_with_formatting` 本來就兩個方向都能對到。
- **`export_script` 讀到損毀的 oplog sidecar 時，錯誤會寫出檔案與行號**（#346）：過去只回通用文字。行號是檔案裡的實際行號（含空行）；`from_oplog` 與 `paragraphs_only` 都適用。
- **只接受固定值的字串參數，值或型別不合時回 `isError` 並寫出參數名稱**（#253，**行為改變**）。過去會安靜套用別的值並回報成功的有：`set_paragraph_format`／`create_style`／`update_style` 的 `alignment`、`set_table_style` 的 `border_style`、`set_paragraph_shading` 的 `pattern`、`insert_if_field` 的 `operator`（未知的運算子寫成 `=`）、`list_all_formatted_text` 的 `format_type`（回報找不到文字）、`create_numbering_definition` 的 `num_format`（寫成 `decimal`）、`insert_page_number` 的 `format`，以及 `restrict_editing_region` 的 `editor`／`editor_group`（型別不對時開放給所有人）。
- **說明裡寫了、實際卻不能用的值改為可用**（#253）：`set_table_style` 的 `border_style: "none"`（過去畫成單線）、`set_paragraph_border` 的 `border_type`（過去只讀沒有寫在 schema 裡的 `type`，兩個名稱現在都接受）、`insert_content_control` 的 `type: "plainText"` 與 `lock_type: "unlocked"`、`set_table_conditional_style` 的 `bandedRows`／`bandedCols`。
- **過去被忽略的參數改為回 `isError` 並寫出參數名稱**（#261，**行為改變**）。逐一檢查 `scripts/fuzz-extreme-params.py` 走不到的參數時發現，下列呼叫沒有照要求做，卻回報成功：
  - `insert_hyperlink`、`insert_internal_link` 的 `paragraph_index` 指到不存在的段落：連結沒有寫入。
  - `add_row_to_table` 的 `position: "after_row"`、`add_column_to_table` 的 `position: "after_col"` 沒有給 `row_index`／`col_index`，或超出範圍：加到最後。
  - `update_cell` 只給 `nested_row`／`nested_col`、沒有 `nested_table_index`：改到外層儲存格。
  - `set_table_style` 的 `cell_row`、`cell_col`、`shading_color` 沒有給齊，同時又設定邊框：略過底色。
  - `insert_dropdown` 的 `selected_index` 不在選項之內；`insert_sequence_field` 的 `reset_level` 不在 1 到 9 之間。
  - `set_paragraph_border` 的 `size`、`set_table_style` 的 `border_size`、`set_page_number_format` 與 `set_line_numbers_for_section` 的 `start`：寫入超出該屬性型別的數值。
- **`merge_cells` 的起點與終點相同，或直向合併的 `col` 是負數時，不再讓伺服器當掉**（#261，**行為改變**）。原本整個程序停止，所有開啟中的文件都會消失；現在回 `isError` 並寫出參數名稱。直向合併的範圍裡有某一列沒有 `col` 這一欄時也拒絕，原本會略過那一列並回報成功。
- **`insert_if_field` 用 `<`、`<=`、`<>`、`!=` 之後文件可以存檔**（#253）。原本欄位指令沒有跳脫就寫進 `<w:instrText>`，`word/document.xml` 因此壞掉，這份文件之後每次存檔都失敗。六個欄位工具都改了，文字裡的 `&` 也一樣處理。

- **`insert_text_as_revision` 把文字寫在指定位置，並真的追蹤**（#276）。過去從檔案讀進來的段落，新字會被寫到段尾、
  沒有 `<w:ins>`，`get_revisions` 存檔前列得到、存檔後就不見；現在寫在指定偏移處、包在 `<w:ins>` 內，回傳的修訂 id
  存檔重開後仍在。偏移量一律以讀取工具顯示的文字為準：已插入的字算、已刪除的字不算（同一 session 內刪除的字，讀取
  工具也不再顯示），行內方程式算它的可見文字；`delete_text_as_revision`、`move_text_as_revision` 用同一規則。
  不能安全完成的編輯在改動任何內容前拒絕：位置或範圍落在追蹤插入或搬移的內部（巢狀修訂見 #293）、刪除範圍內含欄位
  字元、註腳參照、tab 等零長度內容（過去會被未追蹤地丟掉）、會切開含非文字內容的 run、空範圍，以及含有以 raw XML
  保存之修訂的段落。插在欄位結果結尾時，新字放在欄位之後。`delete_text_as_revision` 的範圍檢查改用同一個可見長度
  （ooxml-swift `Paragraph.textRevisionLength`）。`text`／`author` 含 XML 1.0 不能存的字元時拒絕。
- **`replace_text`／`replace_text_batch` 在本 session 開啟修訂時拒絕**（#276）。過去一律直接改字、不留修訂，在別人的
  `<w:ins>` 裡取代時新字會掛在對方名下。stage 1 曾改成修訂取代，驗證發現比對會跨過超連結、欄位與零長度 run，刪掉的
  內容沒有被追蹤，所以這一階段先拒絕並指向 `delete_text_as_revision`／`insert_text_as_revision`；修訂取代另見 #292。
  未開修訂時行為不變。

### Changed

- **配合 ooxml-swift 3.23.0 的回傳內容**：
  - `export_script(paragraphs_only: true)` 帶出超連結與內容控制項裡的文字、定位字元與換行，以前無聲漏掉
    （PsychQuant/ooxml-swift#284）。段落裡仍沒帶出的內容列在 `omitted_body_blocks`，寫成 `inlineContent:<元素名>`，
    例如 `inlineContent:drawing`，每段每種元素一筆。
  - `classify_form(include_grid: true)`：屬於表格但不在任何儲存格裡的段落，`position` 是 `t1:-`，`cell` 是
    `{table, not_on_grid: true}`；這張表不再列入 `unreadable_tables`（PsychQuant/ooxml-swift#255）。
  - `execute_script` 遇到不認得的操作時拒絕，以前略過那項內容仍寫出檔案（PsychQuant/macdoc#324）。
- **跨 run 的等長取代由 ooxml-swift 保留格式，這裡的修補層移除**（#190，PsychQuant/ooxml-swift#193，
  **行為改變**）：regex、同一段落有多個這種 match，以及超連結、頁首頁尾、註腳裡的文字，現在也逐字保留原本的
  格式；以前只處理一個段落裡的單一 match。取代文字與原文不等長時仍整段沿用起點那個 run 的格式，並附 WARNING；
  這項檢查現在也涵蓋巢狀表格。回傳訊息不再寫「preserved per-run formatting」。
- **`match_options.math_script_insensitive` 兩個方向都比對得到，且一次找出全部寫法**（#151、#153，
  PsychQuant/ooxml-swift#208，**行為改變**）：`search_text`、`search_text_batch`、`search_text_with_formatting`、
  `replace_text`、`replace_text_batch` 開啟這個選項時，不論打 `H₀` 或 `H0`，文件裡的 `H₀` 與 `H0` 都會找到、
  都會取代。以前只在逐字找不到時才把查詢轉成 ASCII 再試一次，所以打 `H0` 找不到 `H₀`，兩種寫法並存時也只處理
  其中一種。搜尋回報的位置與文字改為文件原文的，以前是轉換後字串的座標；和查詢字面不同的命中仍標註
  `matched_form: math_script_normalized`。沒有開啟時結果不變。
  - 比對的成本隨 ooxml-swift 下降（PsychQuant/ooxml-swift#207）；`Issue153` 的基準測試與說明改為新的量測。
- **`estimate_paragraph_for_page` 給了 `chars_per_page`、但文件含表格、圖片或顯示公式時，`confidence` 是 `medium`**（#247，**行為改變**）。原本一律 `high`，但 `chars_per_page` 只校準頁面密度，這三種結構的權重是固定常數。`confidence_reason` 是新值 `caller_chars_per_page_uncalibrated_structural_weights`，`warning` 列出文件裡有哪些權重沒有校準。
- **`tools/list` 對只接受固定值的字串參數一律列出 `enum`**（#253，60 個參數），並補上 `set_paragraph_shading` 的 `pattern` 與 `insert_content_control` 的 `lock_type`。測試會逐一呼叫每個列出的值，也會檢查程式裡拿來和固定值比對的參數都有列出。
- **`source_path` 的說明**（#321）：伺服器說明與 README 寫明 `source_path` 與 `doc_id` 只給一個，兩個都給時各工具的取捨不同；`splice_omath_from_source`、`splice_paragraph_omath_from_source` 的參數說明不再寫「Direct mode」。沒有工具的行為改變。
- **`insert_paragraph` 以 `after_text`／`before_text` 定位且未給 `style` 時，照 Word 按 Enter 的
  規則沿用 anchor 格式**（#275）。`after_text`（在段尾按 Enter）：anchor 樣式有 `w:next`（例如
  標題 1 → 內文）時改用該樣式，不帶 anchor 的直接格式；否則沿用段落屬性（編號、大綱層級延續）。
  `before_text`（在段首按 Enter）：沿用同一樣式與段落屬性。新文字的 run 格式取段落記號的 rPr，
  沒有時取插入點旁的 run（after 取最後一個、before 取第一個）。分節符號、段落前分頁、隱藏文字
  （`vanish`／`specVanish`／`webHidden`）與修訂標記一律不複製。過去新段落不帶任何格式，插在
  內文中間時缺首行縮排等。給了 `style` 時只套用該樣式；`inherit_format: false` 取回舊行為；
  `index`／`into_table_cell`／`after_image_id`／附加到最後的定位方式不受影響；anchor 文字在表格或
  內容控制項裡時，新段落落在它旁邊，也不沿用格式。此預設也適用於未開修訂的呼叫。縮排參數另見 #278。
- **兩份 README 的工具表與 `docs/two_mode.md` 的 Direct Mode 說明和 33 個工具一致**（#319）。沒有工具的行為改變。
  - 支援 Direct Mode 的工具，在兩份 README 的工具表裡都寫上 `Direct Mode`（英文版補 17 列，中文版補 21 列）；測試從 schema 推導工具清單，比對每一列有沒有標、有沒有標錯。
  - `docs/two_mode.md` 不再說每個工具只屬於一種模式，工具表改成和 `README.md` 相同的分組清單，也有測試比對。`compare_documents` 移到 Memory Mode：它要 `doc_id_a` 與 `doc_id_b`，不接受檔案路徑。
- **文件測試規格補齊**（#339）。沒有工具的行為改變。
  - 規格寫進「用 Markdown parser 再讀一次 README」這一條（測試已經在做，規格原本沒有寫），並把放錯 Scenario 的 Example 移到正確的地方，補上漏寫的 Tab、檔案結尾與全形數字。
  - Direct Mode 計數行打錯字時，少了粗體記號或大小寫寫錯也會指向那一行，不再指向別處用到同樣字眼的粗體說明。
- **停止追蹤 `mcpb/server/CheWordMCP` 與 `mcpb/che-word-mcp.mcpb`**（#309）。兩個都是建置產物，`.gitignore` 早就列了，但它們在規則加進來之前已被追蹤，一直停在 v3.18.0。發版腳本重新編譯 binary，不讀這兩個檔案；有測試擋住再把建置產物加進版控。既有的 clone 下次 `git pull` 會刪掉這兩個檔案，需要時照 `CLAUDE.md` 的步驟重新編譯。
- **`match_options` 與 `estimate_paragraph_for_page` 的說明補齊**（#355）。
  - 兩份 README 說明 `match_options.math_script_insensitive`：哪些工具支援、兩個方向都能對到的是哪些，以及 `replace_text`／`replace_text_batch` 只轉換要尋找的文字。
  - `estimate_paragraph_for_page` 的參數說明寫出範圍：`page` 1 到 100000、`chars_per_page` 1 到 200000、`context_paragraphs` 0 到 1024，並寫出英文單欄等版面怎麼量 `chars_per_page`。

## [5.0.0] - 2026-12-26

### Changed

- **改用 swift-sdk 1.x**（經由 `che-mcp-kit-swift`）與 Swift 6 語言模式，支援 MCP 2026-07-28 與舊版本。**需要 macOS 15**；macOS 13 與 14 最後支援的版本是 4.10.0。
  - 閒置時不再每 10 毫秒醒來一次。
  - 輸入結束後，先等已讀到的請求都有回覆，至多 30 秒，再寫回未存的文件並結束。
  - 沒有錯誤的工具結果不再帶 `isError: false`（MCP 的預設值就是 `false`）。

- **文件測試加嚴，發版前會跑**（#311）。沒有工具的行為改變。
  - `scripts/release.sh` 的前置檢查除了 `ScriptPipelineParityTests`，也跑 `Issue211VersionConsistencyTests`、`Issue306ToolCountDocsTests`、`Issue308DirectModeListTests`、`Issue312DocAccuracyTests`；任何一個失敗就不發版；有測試用替身指令實際執行腳本，確認失敗時以 3 結束、不會進到建置。
  - 過期工具總數的比對改成一條規則：`245 工具`、`245 Tools`、`245 MCP tools`、`245 個 MCP 工具` 這些寫法現在都認得出來。
  - README 工具段落：有工具列的分類標題一定要寫 `(N tools`／`(N 個`；子表標籤（例如 `Core (6):`）的數字要等於底下的工具列數；各分類的數字加起來要等於總數，總數要寫成 `(N Total)`／`（共 N 個）`；每一列的第一格只寫一個工具。工具段落只接受一種寫法：含 `|` 的行以 `|` 開頭與結尾、標題不縮排、不放 HTML 註解與程式碼區塊；別的寫法會讓測試失敗，不會被略過。分隔列以下每一列的第一格都要是工具，表格正下方要空一行或接標題；有工具列的分類裡，看起來像子表標籤的行（標題不算）一定要寫成 `(N)`、`(N, …)` 或 `(N，…)`。
  - 版本歷史的檢查只看版本歷史段落，認得粗體、斜體、刪除線、行內程式碼與連結寫法的版本號，也認得大寫 `V` 與放在 `>` 引用裡的表格列；段落以外的表格不再被擋。段落裡要有連到 `CHANGELOG.md` 的連結，只認一種寫法：自成一段、以文字開頭的一行，寫著 `[CHANGELOG.md](CHANGELOG.md)`，前面只能有文字、空格、半形逗號與句號；段落裡也不能放 HTML 註解、程式碼區塊與以 `<` 開頭的行。
  - Direct Mode 表格的檢查：恰有一行計數行、不接受補零的數字；計數行不能在前面沒關上的 HTML 註解或程式碼區塊（反引號或 `~` 圍欄）裡；縮排一到三格的表格與儲存格裡的 `\|` 現在讀得出來（原本會失敗，訊息也不對）；其他行用到同樣的字眼不再被當成計數行；儲存格裡的 HTML 註解會報錯。

- **說明文字與實際行為對齊**（#312）。沒有工具的行為改變。
  - server instructions 的 mode 表不再把 Direct Mode 說成唯讀，也不再說它的工具是「帶 `source_path` 的工具」：`export_markdown`、`export_script` 會寫輸出檔，帶 `source_path` 的工具也不全是 Direct Mode 工具。那一列改成指向下方的 Direct Mode Tools 清單。`README.md` 的小節標題與兩份 README 開頭的 Dual-Mode 功能列同步。
  - `replace_content_control_content` 的工具說明把檢查稱為「禁止清單」並列出四項（去掉前後空白後以 `<?xml` 開頭，或內容含 `<w:sdt`、`<w:body`、`<w:sectPr`）；原本寫「白名單」，但其他內容一律接受。檢查本身沒有變（PsychQuant/ooxml-swift#254）。
  - 兩份 README：`insert_image_watermark`（以 `create_document` 新建的文件要先 `save_document`，再對同一個 `doc_id` 呼叫 `reload_from_disk`，或關閉後重新 `open_document`）、`set_columns`（`equal_width` 也不會寫入）、`apply_form`（`output_path` 已存在時要帶 `overwrite: true`）。

## [4.10.0] - 2026-11-11

> 新增表單整理工具 `classify_form`／`apply_form`。相依升到 ooxml-swift 3.22.0：開啟既有文件後若只做定點編輯，存檔時只重寫被編輯的 body 區塊（同一個 session 做過「加在文件尾端」的操作就不適用，見 Changed）；表格儲存格維持段落與巢狀表格的來源順序。用 `replace_text` 遮蔽內容的人請看 Changed 的說明。

### Added

- **`classify_form`／`apply_form`：表單整理工具**（#300）。macdoc `word form classify|apply` 背後的函式庫 DocxForm 在 ooxml-swift 3.21.0 成為 library product（PsychQuant/ooxml-swift#238），這兩個工具是它的 MCP 介面，整理的結果與 CLI 相同，介面上的差異列在下面。兩者都直接以檔案路徑操作，不用 `doc_id`：DocxForm 只以字串修改 `word/document.xml`，只動被點名的段落與所在的儲存格（`checkbox_font` 則是本文所有方框字元），其他 part 逐位元組照抄，表單不經過 typed model 重新序列化。它們讀的是磁碟上的檔案，session 裡還沒存檔的編輯看不到。
  - `classify_form`（`source_path`、`include_grid`）回傳 JSON：帶 `w14:paraId` 的段落的 `para_id`、`kind`、全文。`kind` 依序判定、先符合者為準：`list-checkbox`（段落自己的清單編號是 □■☐☑☒ 之一）、`checkbox-line`（文字含這些方框字元）、`table-field`（在儲存格內）、`body`。沒有 `w14:paraId` 的段落不列出也不計數；paraId 不是 8 位十六進位的段落略過，數量記在 `skipped_invalid_para_ids`。`numbering_readable` 為 false 時表示 numbering part 無法解析、`list-checkbox` 沒有判定（CLI 對應的是 note 行；沒有這個 part 時為 true）。`include_grid` 為 true 時，表格內段落另附 `position`（例 `t1:r2c3`）與 `cell`，格線無法判讀的表格列在 `unreadable_tables`；表號在檢查 paraId 之前就記下，所以整張表都是無效 paraId 時也會列出（macdoc CLI 的 classify 會漏掉這種表，PsychQuant/macdoc#277）；整張表都沒有 `w14:paraId` 時列不出來。
  - `apply_form` 整理已填寫的表單，寫到 `output_path`：`fields` 統一儲存格裡填寫欄的格式（字級、靠左、所在儲存格垂直置中，去掉段落樣式、縮排與同格空段落；文字不變），`table_defaults` 以表格為單位點名填寫欄，`checkbox_font` 把本文所有方框字元改用同一字型（不限 paraId），`tick_list` 拿掉段落自己的清單編號並加上 ■，`insertions` 在錨點後插入沿用錨點格式的段落，`removals` 刪除段落，`removed_tables` 刪除整張表，`truncate_from` 從一段刪到本文結尾。任何一項不成立就整份拒絕、不寫出檔案；輸出已存在時要帶 `overwrite`。成功時回傳 JSON（`written`、只在有填寫欄時出現的 `field_size`、`field_size_derived`、`table_defaults` 每個錨點的 `fill_cells`／`partial_cells`／`skipped_cells`、`skipped_cleanups`、`skipped_checkbox_runs`、`added_final_paragraph`）。
  - 參數名稱跟著函式庫 `FormPlan` 的欄位，不沿用 CLI 旗標；`table_defaults` 是 `{anchor, columns: [{from, to}], rows: [{from, to}]}` 物件陣列，不是 CLI 的字串語法，範圍寫法錯誤時拒絕訊息會寫出 `table_defaults` 與 `columns`／`rows`；超出表格欄列數的範圍由函式庫拒絕，訊息仍是 CLI 的 `--table-defaults` 寫法。`field_size` 是 JSON 數值（12、10.5）；省略時取指定欄位明確字級的眾數、同票取大，指定的欄位都沒有明確字級時才拒絕。布林與數值參數走 #232 的嚴格讀取，型別錯一律具名拒絕。拒絕訊息裡來自呼叫端或檔案的文字，控制字元與雙向排版字元換成空白（與 CLI 相同）。
  - **已知限制**：
    - 拒絕訊息照錄函式庫 `FormError`／`DocxPackageError` 的原文，其中有些寫著 macdoc CLI 的旗標名稱，例如輸出檔已存在時寫「使用 --force 覆寫」（這裡對應 `overwrite`）、無法推得字級時寫「請用 --field-size 指定」（對應 `field_size`），另有 `--remove-table`、`--table-defaults`、`classify --grid` 等；旗標與參數的對照寫在 `apply_form` 的工具描述裡。訊息由函式庫產生，要改得在 ooxml-swift 讓訊息不綁定單一呼叫端的介面（PsychQuant/ooxml-swift#240）。
    - `apply_form` 在輸出檔旁建立名為 `.macdoc-form-<UUID>` 的暫存目錄（寫完即刪，寫入中途被中止時會留下）；讀取上限是解壓後 512 MB，`apply_form` 無法調低。`classify_form` 也用同一個上限，回傳的全文沒有長度上限。
    - `output_path` 與 `source_path` 是同一個檔案且帶 `overwrite` 時，原檔會被取代（與 CLI `--force` 相同）。

### Changed

- **相依升到 ooxml-swift 3.22.0**（#305）。這次升級本身沒有新增或修改工具；以下是既有工具可觀察到的變化。che-word-mcp 不使用函式庫的 tree-backed 讀法，函式庫發布說明裡 tree-backed 的部分不適用。
  - **只做定點編輯時，存檔只重寫被編輯的 body 區塊**（PsychQuant/ooxml-swift#133）。過去任何會讓 `word/document.xml` 標成已修改的編輯（`update_paragraph`、`delete_paragraph`、帶位置的 `insert_paragraph`、`insert_table`、`replace_text`、頁面設定等）都讓整份 `word/document.xml` 由 typed model 重寫，typed model 讀不進來的內容會從沒人碰過的段落與表格消失。現在沒被編輯的段落與表格，以及 `word/document.xml` 裡 `<w:body>` 以外的部分（XML 宣告、根元素、`w:background` 等），沿用原檔的 bytes。
    - **這只在同一個 session 沒有做過「加在文件尾端」的操作時成立**，條件與做法見下方「函式庫端仍開著的限制」第一條。存檔時不會提示走的是哪一條路。
    - 沒被編輯的區塊因此保留 typed model 讀不進來的形態，例如 DrawingML 文字方塊（含文字方塊 run 裡的公式）、段落層的分節符（`w:pPr/w:sectPr`）、`w:gridCol`、核取方塊內容控制項的狀態，以及特定位置（巢狀表格儲存格內等）的純空白 `w:t`。
    - **用 `replace_text`／`replace_text_batch` 遮蔽內容時要注意**：取代不會進入文字方塊與公式（`m:oMath`），`scope: "all"` 也一樣，這兩處的原文可能留在存檔裡。沒被取代命中的段落現在沿用原 bytes，所以其中文字方塊與公式的原文會原樣保留。被命中的那一段仍整段重寫，段內的 DrawingML 文字方塊仍會被丟掉，裡面的公式會被移到段落本身。同一個 session 若先做過加在文件尾端的操作，存檔會退回整份重寫。遮蔽後請另外檢查存檔裡的 `word/document.xml`，不要只看工具回報的取代筆數。
    - 沒被編輯的區塊不再被正規化，例如 `<w:i w:val="false"/>` 不會改寫成 `w:val="0"`。來源沒有 body 層 `sectPr`、也沒改過頁面設定時，不再自動補上預設的 `sectPr`。
    - 不同種類的修訂共用同一個 id 的文件：沒被編輯的段落存檔時保留來源的 id，重新開啟後會再被分開編號，兩筆修訂都仍可用 `revision_id` 指定。
    - 不變的部分：開啟後沒有任何編輯就存檔，`word/document.xml` 本來就逐位元組保留。
  - **表格儲存格裡段落與巢狀表格的順序，重寫時維持來源順序**（PsychQuant/ooxml-swift#248）。過去編輯表格的任何一格，同一張表格裡含巢狀表格的其他儲存格會被改成「全部段落、再全部巢狀表格、結尾補一個空段」。
    - **行為改變**：對以巢狀表格開頭的儲存格用 `update_cell`，文字現在留在表格後面的段落；過去會被搬到表格前面，並另補一個空段。
    - 儲存格內部有讀不進 typed model 的區塊層內容控制項時，它之後整份文件的保留空白不再對錯位置。過去讀檔當下就會錯位，讀取與存檔的結果都受影響，純空白的 `w:t` 可能變成空字串。包住整列或整格的內容控制項仍會造成錯位（PsychQuant/ooxml-swift#249）。
  - 函式庫端仍開著的限制：
    - **同一個 session 裡，只要做過一次「加在文件尾端」的操作，之後的任何編輯都會退回整份重寫**，上面的損失會再出現（PsychQuant/ooxml-swift#241）。會加在尾端的操作：不帶位置參數的 `insert_paragraph`、`insert_bullet_list`、`insert_page_break`、`insert_hyperlink`（以上四個實測過），以及依函式庫呼叫點推得的 `insert_numbered_list`、`insert_section_break`、`insert_image`、`insert_image_from_path`、`insert_internal_link`。`open_document` 帶 `profile: "official"` 時，依程式碼整個 session 都是整份重寫。要保留沒被編輯的內容，先做完所有定點編輯、最後才在尾端加內容，或給插入工具明確的位置（`index`、`after_text` 等）。只在尾端加內容、之後不再編輯就存檔，內容會保留。
    - 被編輯的那個區塊仍由 typed model 整塊重寫，單位是 body 層的區塊：改表格裡的一格，整張表格都會重寫，表格內 typed model 讀不進來的內容仍會遺失（PsychQuant/ooxml-swift#249）。
    - 對某個儲存格加減段落或巢狀表格之後，那一格退回舊的輸出形狀，內容仍會重排（PsychQuant/ooxml-swift#252）。把同一個 block 移除再放回去也算；這個操作序列在上一版會保留原 bytes，這一版會重排。
    - 區塊被移動（刪掉後在別處插入同一個值），或同一個區塊有兩個沒改過的複本時，這些區塊改由 typed model 重寫；相鄰兩段對調時，被重寫的可能是沒被移動的那一段。其他退回整份重寫的條件見函式庫 3.22.0 的發布說明。
    - `delete_header` 沒有清掉分節屬性裡的 `w:headerReference`（#303），存檔後會留下懸空的參照。過去若同一個 session 還有其他正文編輯，整份重寫會順帶丟掉段落層的 `sectPr`（連同分節符本身），懸空的參照也跟著消失；現在沒被編輯的段落層 `sectPr` 原樣保留，參照也會留下。

- **相依升到 ooxml-swift 3.21.0**（#300，為了 `DocxForm` product）。中間的 3.20.0 也一起帶進來，對既有工具可觀察的影響：
  - 任何編輯後存檔，`<w:color>` 的 `w:themeColor`／`w:themeTint`／`w:themeShade` 與 `<w:rFonts>` 的 theme 字型不再從整份文件消失（函式庫端修正，追蹤於 #274）。連帶影響：編輯過的 Word 文件保留這些屬性之後，`export_script`／`get_script_coverage` 對這類段落改走 raw channel，覆蓋率數字會比過去低（回到與未編輯原檔一致）。只有 theme 顏色、沒有明確 `w:val` 的 run，存檔一次後讀回的 `color` 是 `"auto"`。
  - `accept_revision`／`reject_revision` 依修訂 id 找目標，不再依記錄下來的段落索引與文字比對（函式庫端修正，追蹤於 #280）。讀檔時不同種類的修訂共用同一個 id 會被重新編號；已沒有任何段落帶著的孤兒修訂，接受或拒絕時只移除記錄、不動文字。
  - 帶 `revision_id` 的 `reject_revision` 遇到還不支援的段落記號插入（段落裡有超連結、書籤、註解範圍、欄位、內容控制項、註腳參照或分頁符號，或沒有下一段可以併入）時改為回錯誤，不再悄悄刪除內容或變成接受（PsychQuant/ooxml-swift#230 追蹤實作 Word 的合併行為）。**`reject_revision(all: true)` 與 `reject_all_revisions` 不是這樣**：它們呼叫的批次拒絕會吞掉這個錯誤，修訂留在文件裡、工具仍回報全部拒絕。批次拒絕吞掉錯誤是原本就有的，這次升級因此讓這兩個工具多了一種不處理也不說明的情況；#275 改成逐筆處理並列出留下的修訂。
  - `insert_text_as_revision`／`delete_text_as_revision` 拒絕在另一筆追蹤修訂的內部編輯，插入、搬移與先前的追蹤刪除都算（巢狀修訂見 #293）。
  - 3.20.0 帶進、仍開著的函式庫缺陷：Word 寫的段落記號插入從 model 重新輸出時遺失屬性與日期，並多列一筆沒有文字的修訂（PsychQuant/ooxml-swift#231）；accept-all／reject-all 改依 id 解析後慢 3 到 8 倍，處理期間會擋住其他工具呼叫（PsychQuant/ooxml-swift#233）。
  - 這次只升相依、補 #300 的工具；#274、#280 的 MCP 端回歸測試與結案在各自的 issue。

## [4.9.0] - 2026-09-28

> **安全修正：`remove_watermark`／`insert_watermark`／`insert_image_watermark` 在 4.7.0–4.8.0 可被惡意 .docx 誘導刪除封裝外的本機檔案或整個目錄（見 Security）。** header／footer／chart 的圖片可以列出與匯出，並對這些位置的圖片關係做封裝內含檢查；anchor／搜尋／取代新增 `match_options.math_script_insensitive`；`replace_text` 對缺字形的字元發 advisory；`set_page_borders` 改為真的寫入；一批字串參數改為嚴格驗證；相依升到 ooxml-swift 3.19.0（見文末「升級注意」）。依本專案先例 bump minor。

### Security

- **`remove_watermark`／`insert_watermark`／`insert_image_watermark` 不再能被惡意 .docx 誘導刪除封裝外的檔案（4.7.0、4.8.0 受影響）**（#219）。4.7.0 新增的浮水印媒體清理（`cleanupOrphanedWatermarkMedia`，#208）把 header 圖片關係的 `Target`——來自文件內容、可由文件作者任意指定——未經任何收斂檢查就交給 `FileManager.removeItem`。惡意文件只要在 header 放一個浮水印形狀，並讓它的圖片關係 `Target` 以足夠的 `../` 指向封裝外，使用者對這份文件呼叫 `remove_watermark`，或用 `insert_watermark`／`insert_image_watermark` 替換既有浮水印時，伺服器就會刪除該路徑；**`Target` 指向目錄時會遞迴刪除整個目錄**。可刪除的範圍是執行 MCP server 的使用者有權刪除的任何路徑。以下載的 4.7.0 與 4.8.0 release binary 實測，三個工具都刪除了封裝外的測試檔案，`remove_watermark` 在 `Target` 指向目錄時刪除了整個測試目錄（含其內容）；4.6.0 沒有這段清理程式碼，不受影響。現在刪除前一律經過與圖片匯出相同的封裝內含檢查，逃出封裝的 `Target` 會被略過、不刪除；新增三個回歸測試分別涵蓋檔案、目錄與 `insert_watermark` 路徑。**建議所有 4.7.0／4.8.0 使用者升級，升級前不要對來源不明的文件執行上述三個工具。**

### Added

- **`match_options.math_script_insensitive`：anchor／搜尋／取代比對可忽略 Unicode 數學上下標與重音差異**（#90／#150／#151／#152／#153／#154，#115 驗證後續）。`insert_paragraph`／`insert_image_from_path`／`insert_equation`／`insert_caption` 的 `after_text`／`before_text`，以及 `search_text`／`search_text_batch`／`search_text_with_formatting`／`replace_text`／`replace_text_batch` 都新增 `match_options: { math_script_insensitive: bool }`。開啟後 `H₀`（Unicode 下標）與 `H0`（ASCII）視為相同，涵蓋 ooxml-swift `AnchorLookupOptions.mathScriptVariantMap` 逐字元列舉的 97 個字元（數字/運算符號上下標、13 個落在 U+2090–U+209C 連續區塊內的下標字母、另外 5 個不在此區塊內的下標字母、44 個分散在至少 5 個不相連 Unicode 區塊的上標字母、5 個 Greek 下標；schema 描述逐段列出實際碼位，不用單一範圍概括所有字母）、以及重音符號（如 `X̄` 的 combining macron，經 NFD 分解後去除）；預設 `false`，不影響既有呼叫端。`search_text`／`search_text_with_formatting` 是雙向正規化（needle 與 haystack 都正規化）；`replace_text`／`replace_text_batch` 受限於需要對文件做位元組級定位替換，只在逐字（含既有的去空白備援）都找不到時，額外嘗試「只正規化 find」的單方向備援——涵蓋「find 打 Unicode、文件內容是 OMML 攤平出的 ASCII」這個 #90 原始案例，不涵蓋反方向。`match_options` 內打錯或未知的 key（如缺一個字母的 `math_script_insensitve`）一律回 `isError` 並具名，不再靜默忽略；**執行期行為等同 `additionalProperties: false`，但 schema 本身依 #236 既有政策不宣告這個 JSON Schema keyword**（Gemini 的 function-declaration Schema 欄位清單不支援它，宣告了會讓 `tools/list` 被這類 client 拒絕），只在描述文字與執行期強制。Anchor 找不到、旗標未開、且 needle 含相關 Unicode 字元時，錯誤訊息會附上提示旗標存在的 hint（判斷依據與實際正規化邏輯同一來源，不是另一份手動維護的字元範圍）；schema 描述誠實列舉支援的 Unicode 碼位與完整 mapping 位置，不再籠統宣稱「等價」。#90 原始的 H₀/H0 案例與診斷過程中額外點名但當時未涵蓋的 `X̄`（combining macron）皆已驗證涵蓋。#153 新增 benchmark：實測開啟旗標的 anchor 查找延遲約為關閉時的 2.7 倍（未達 issue 原訂的 2 倍），根因是 `canonicalizeMathScriptVariants` 對不含任何相關字元的文字仍會做完整 NFD 分解，沒有短路判斷；修法屬於 ooxml-swift，已開 [PsychQuant/ooxml-swift#207](https://github.com/PsychQuant/ooxml-swift/issues/207) 追蹤，本 repo 測試只守 10 倍的災難性回歸門檻，不宣稱已達 2 倍目標。
- **`list_images`／`export_all_images`／`export_image` 現在涵蓋 header／footer／chart 的圖片**（#219）。`list_images` 新增列出 chart part（`word/charts/chartN.xml`）的圖片關係；`export_all_images`／`export_image` 過去只匯出 document part 的圖片，只有 header／footer／chart 圖片的文件會回「No images to export」或「找不到圖片 ID」——現在兩者都會走訪 header／footer（既有的 typed 關係）與 chart（直接讀取 package 內的 `_rels/chartN.xml.rels`）的圖片。不同 part 若剛好宣告了同檔名的媒體檔，`export_all_images` 匯出時會替後匯出者加上 `_2`／`_3`…後綴避免覆寫，結果文字會具名列出哪些檔案被重新命名。
- **`replace_text`／`replace_text_batch` 的替換文字若含有宣告字型缺字形的字元，現在會以 advisory 提示呼叫端**（#255）。接上 #189 的 `GlyphCoverageProbe`：依字元所屬 script 選出實際生效的 `<w:rFonts>` slot（ascii／hAnsi／eastAsia／cs），並解析 run 直接格式 → 字元樣式 → 段落樣式 → 文件預設樣式的繼承鏈找出宣告字型。只有確定「本機能解析該字型、且該字型缺這個字形」（`noGlyph`）才發 advisory；字型在本機無法解析（`unknown`，含在地化名稱、跨命名空間比對等既有的探測器邊界情況）絕不發出、更不會被說成「沒有字形」。Advisory 內容具名字元、宣告字型、建議改用 `■`(U+25A0)，並明說：只測過本機字型集、量測的是 regular 面（不隨 run 的粗斜體調整）、字型名稱比對可能因跨命名空間巧合誤判。

### Fixed

- **`set_page_borders` 接上 ooxml-swift 3.18.1 的 `SectionProperties.pageBorders`，真的寫入 `<w:pgBorders>`**（#256）。4.7.0（#245）當時 ooxml-swift 的 `SectionProperties` 沒有頁面框線對應欄位，這個工具驗證完參數後直接回一句描述成功的字串、從未寫入任何 OOXML，只能誠實改回 `isError`；欄位補上後改為真的寫出四邊（`w:val`／`w:sz`／`w:space`／`w:color`）與 `w:offsetFrom`。同時把每個參數的驗證從「型別錯就默默套用預設值」升級成 #240 那套嚴格驗證：`style` 只接受既有 6 個值（`single`／`double`／`dotted`／`dashed`／`thick`／`none`，不含 ECMA-376 另外定義的 ~150 種具名 art border 樣式）且拒絕非字串型別；`color` 必須是 6 位十六進位 RRGGBB 或 `auto`；`size`（1/8 點）限制在線邊框合法範圍 2–96；新增的 `space`（邊框與起算位置的距離，點數）限制為非負整數；`offset_from` 只接受 `page`／`text`。不合法一律回 `isError` 並具名參數。
- **`list_images`／`export_all_images`／`export_image` 對 header／footer／chart 圖片關係 `Target` 做封裝內含檢查**（#219）。上一條「涵蓋 header／footer／chart 圖片」在開發過程中的初版實作（未發布）把不可信 `.docx` 內容裡 header／footer／chart 的 relationship `Target` 直接接上檔案路徑，未檢查結果是否仍在解壓封裝之內，惡意文件可藉此讓 `export_all_images`／`export_image` 讀出封裝外的檔案；發布前已修正，已發布版本不受這一半影響。刪除端（`remove_watermark` 等浮水印工具）的同類問題**已發布**，見上方 Security。**此條僅涵蓋 header／footer／chart 這三個 part；document part 本體的圖片關係由 ooxml-swift 3.18.1 在函式庫端修正（見 4.8.0 的 Security，不是同一段程式碼）。** 現在 header／footer／chart 的 Target 解析都經過同一個收斂檢查（收斂字面上的 `..`、偵測並拒絕 URL 百分比編碼的穿越序列、追蹤封裝內指向封裝外的 symlink、`TargetMode="External"` 一律拒絕、解析到目錄一律拒絕），逃出封裝或無法安全解析的關係會被具名拒絕、列在結果文字裡（`list_images` 也一併核對，不會讓同一個關係在列表裡看起來安全、匯出時卻被拒絕），不會被讀取或刪除，也不會靜默消失。
- **一批未宣告 `enum`、但以固定值比對的字串參數，型別錯誤時不再靜默套用預設值**（#253）。涵蓋 `replace_text.scope`、`create_style.type`、`insert_section_break.type`、`add_header.type`、`add_footer.type`、`splice_omath_from_source`／`splice_paragraph_omath_from_source` 的 `rpr_mode`／`namespace_policy`、`set_paragraph_border.type`、`insert_date_field.type`、`insert_page_field.type`、`set_line_numbers.restart`、`set_line_numbers_for_section.restart`、`insert_symbol.position`、`insert_drop_cap.type`、`insert_horizontal_line.style`、`insert_caption.position`、`insert_tab_stop.alignment`／`.leader`、`add_row_to_table.position`、`add_column_to_table.position`、`set_cell_width.width_type`、`set_row_height.height_rule`（19 個工具、20 個參數位置）。其中 `create_style.type`／`add_header.type`／`add_footer.type`／`set_line_numbers.restart`／`set_line_numbers_for_section.restart`／`add_row_to_table.position`／`add_column_to_table.position` 過去連辨識不出的字串「值」都沒有拒絕路徑，現在型別與值皆會被拒絕；其餘工具過去已拒絕不合法的值，本次補上型別檢查。約 470 個其餘、以固定值比對的字串參數本輪未逐一盤點（盤點方法與完整清單見交付紀錄）。

### Changed

- **相依升到 ooxml-swift 3.19.0**。對 che-word-mcp 可觀察的影響：跨文件 OMath splice（`splice_omath_from_source`／`splice_paragraph_omath_from_source`）的 rPr 模式、`.atStart`／`.atEnd` 定位、批次定位與直接子層 `oMathPara` 元素名修正（PsychQuant/ooxml-swift#117、#122、#124、#125）；讀入深層巢狀表格的文件時 debug build 不再 stack 溢位（PsychQuant/ooxml-swift#153）；空白表格的記憶體用量大幅降低（PsychQuant/ooxml-swift#180）；批次建立清單改為線性時間（PsychQuant/ooxml-swift#88）。
- **補記：4.8.0 隨 ooxml-swift 3.18.1 帶進、但當時 CHANGELOG 漏記的 3.18.0 變更**。typed 重寫時保留表格列的未建模子元素、段落與 run 的 rsid 屬性、儲存格的 theme 底色、頁面框線與欄設定；styles／settings／fontTable／numbering 的關係 id 不再寫死（原本會讓把 `rId1` 用在圖片的文件無法存檔）；rels 合併不再重複跳脫；關閉底線改寫明確的 `<w:u w:val="none"/>`（見升級注意）。（PsychQuant/ooxml-swift#184、#185、#188、#191、#83、#140、#148、#189）

### 升級注意

- 新增 `match_options` 參數影響的九個工具（見上方 Added）：anchor 找不到時的錯誤訊息，在 needle 含 Unicode 數學上下標／重音字元且旗標未開時，現在會多附一句 hint；`search_text`／`search_text_with_formatting` 找到的結果現在可能多一行「(matched_form: math_script_normalized …)」標註（只在旗標開啟且逐字備援都落空時出現，此時 position／text 是正規化後座標）；`replace_text`／`replace_text_batch` 的回應／per-item 結果可能多一句「used match_options.math_script_insensitive normalization」的 NOTE。只讀取數量／是否成功的既有呼叫端不受影響；逐字解析整段訊息的呼叫端可能需要更新（#90／#150／#151）。
- `set_page_borders` 過去（4.7.0 起）呼叫一律回 `isError`（未實作 stub）；現在會真的寫入 `<w:pgBorders>` 並回成功。過去能接受的寬鬆輸入（任意型別的 `color`、任意範圍的 `size`、未驗證的 `offset_from`）現在會被嚴格拒絕；新增 `space` 參數（點數，預設 24）（#256）。
- `replace_text`／`replace_text_batch` 的回應現在可能在主要 content 區塊之後多出一個以 `Advisory: ` 開頭的獨立 content 區塊，當替換文字含有宣告字型缺字形的字元時觸發。`isError` 不受影響；只讀第一個 content 區塊的呼叫端不受影響（#255）。
- `export_all_images` 過去只匯出 document part 的圖片；現在也匯出 header／footer／chart 的圖片，輸出檔名可能因跨 part 撞名而被加上 `_2`／`_3` 等後綴——過去「輸出檔名＝原始檔名」的假設不再保證成立（#219）。
- `list_images`／`export_all_images` 的結果文字現在可能多出一段「⚠ N image relationship(s) refused for security」——header／footer／chart 的圖片關係宣告了跨出封裝、URL 編碼穿越、指向目錄、或 `TargetMode="External"` 時觸發；這類關係本來就無法安全讀取，只是新增了明確揭露而非靜默略過。過去 `list_images` 的 header／footer 行只顯示 `rel.target` 的檔名，不會反映這類關係其實無法匯出——現在會從一般列表移除、改列進這段拒絕清單，`list_images` 與 `export_all_images` 對同一個關係的判斷因此保持一致（#219）。
- 上面列出的字串參數過去接受任意 JSON 型別（數字、布林、陣列……）並靜默套用預設值，現在型別錯誤會回 `isError`；`create_style.type`／`add_header.type`／`add_footer.type`／`set_line_numbers.restart`／`set_line_numbers_for_section.restart`／`add_row_to_table.position`／`add_column_to_table.position` 額外收緊：過去連拼字錯誤的值都會靜默套用預設值，現在也會回 `isError`（#253）。
- 讀入內容控制項（`<w:sdt>`）巢狀超過 5 層的文件，`open_document` 改為回 `isError`（ooxml-swift 3.19.0，PsychQuant/ooxml-swift#55），與表格的讀取深度上限一致；存檔時表格巢狀超過 10 層改為回 `isError` 而不是靜默略過多出的層（PsychQuant/ooxml-swift#196）。`insert_nested_table` 本身限制 5 層，一般使用不會碰到。
- 補記（4.8.0 起生效）：`format_text` 等工具關閉底線時，輸出由「移除 `<w:u>`」改為 `<w:u w:val="none"/>`，讓關閉真的覆蓋樣式的底線（PsychQuant/ooxml-swift#189）。依賴舊輸出的位元組比對會看到差異。

## [4.8.0] - 2026-09-28

> 32 個寫側工具的 JSON 字面拒絕改為 `isError`；`execute_script` 驗證失敗的 body 改為 JSON；工具回應可能在主要內容之後多出 `Advisory: ` 區塊；讀取 .docx 套用解壓大小上限；`restrict_editing_region` 改為真的寫入（見文末「升級注意」）。另外修正一個 4.7.0 已出貨的安全漏洞（見「Security」）。依本專案先例 bump minor。

### Security

- **`export_all_images`／`export_image` 不再能被惡意 .docx 用來讀取並匯出本機檔案**（ooxml-swift 3.18.1）。4.7.0 以前，document 本體的圖片關係 `Target` 若帶足夠的 `../`，`open_document` 會把封裝之外的本機檔案讀進記憶體，`export_all_images`／`export_image` 再把它寫進呼叫端指定的輸出目錄。現在 `Target` 依 OPC 規則解析，解開符號連結後必須落在封裝內且是一般檔案，`TargetMode="External"` 一律不讀；被拒絕的圖片不會出現在列表與匯出結果中。以真實 MCP 行程和惡意文件實測：修正前哨兵檔被匯出，修正後只匯出合法圖片；存檔後的 .docx 在修正前後都沒有嵌入這類內容。

### Added

- **`StructuredToolFailure`：讓 handler 能同時設 `isError: true` 並回傳結構化 JSON body**（#182）。
  過去 `handleToolCall` 只有兩種形狀：`throw`（`isError: true`，但 body 是 `error.localizedDescription`
  的散文）或 `return`（JSON body，但 `isError` 永遠不會被設）——沒有辦法讓一次失敗的呼叫同時保有
  成功時的 schema。任何型別遵循新的 `StructuredToolFailure` protocol（提供一個已編碼好的
  `jsonPayload: String`）並被 `throw` 出來時，`handleToolCall` 會把 `jsonPayload` 逐字當作
  content 文字（**不**加 `Error: ` 前綴——因為 payload 本身就是 body，不是要包裝的訊息），
  同時設 `isError: true`。已套用到 `execute_script` 的 Stage-B 驗證失敗
  （`ScriptVerificationFailure`）：失敗時 body 現在是 `{"broken_parts":[...],"verified":false}`，
  跟驗證通過時同一組欄位名稱，呼叫端不必再解析「以 `Error: ` 開頭的散文列出不符 part」。

- **Advisory 通道：非致命建議現在能傳回呼叫端，不再只寫進 stderr**（#192）。過去 tool handler
  遇到「做完了，但有一件事你該知道」的情境（例如 `storeDocument` 的 autosave checkpoint 失敗）
  只能寫 `FileHandle.standardError`——在 MCP stdio transport 下這進的是 client 自己的 log 檔
  （例如 `~/Library/Logs/Claude/mcp-server-<name>.log`），呼叫端（模型或使用者）永遠看不到。
  現在這類建議會以**附加在 `CallTool.Result.content` 的獨立文字區塊**傳回，固定前綴
  `Advisory: `，排在主要內容區塊之後；`isError` 不受影響，只讀第一個 content 區塊的既有 client
  行為不變。內部提供 `recordAdvisory(_:)` 給 handler 呼叫，透過 `@TaskLocal` 的 `AdvisoryBox`
  以「每次工具呼叫各自的累積範圍」隔離——`WordMCPServer` 允許 actor reentrancy（`await`
  期間可能有另一次呼叫插進來執行），共用一個 actor-isolated 陣列會讓不同呼叫的 advisory 互相
  混進對方的回應，task-local 則天生只在同一個呼叫的 async 呼叫鏈內可見。目前已套用到
  `storeDocument` 的兩處：autosave checkpoint 寫入失敗（issue 具名的既有失效案例）、autosave
  被 image-consistency gate 拒絕改寫 sidecar；兩處 stderr 輸出保留不變，advisory 是**新增**的
  第二個通道，不是取代。`flushDirtyDocumentsOnShutdown` 的三處 `Warning:`（啟動／shutdown flush）
  刻意維持只寫 stderr——那不是在一次 tool call 期間發生，沒有 `CallTool.Result` 可以附加。
  `GlyphCoverageProbe`（#189）尚未接上這個通道，留給後續 issue。

- **`export_script` 新增 `from_oplog` 參數，對齊 CLI 的 `macdoc word reverse --from-oplog`**（#169）。原本 `export_script` 只有一條路徑：對目前的 docx 位元組跑 `ReverseExtractor.reverse` 重新推導腳本；CLI 另外還有「改從來源檔旁的 oplog sidecar（`<docx>.oplog.jsonl`）匯出實際編輯歷史」這條路徑，MCP 端一直沒有對應參數——介面對等的小缺口（primary path 早已對等，這是 secondary path）。`from_oplog: true` 時直接把 `SidecarStore.loadLog` 讀到的操作紀錄丟給 `ScriptExporter.exportSwift`，不跑反向擷取；沒有 sidecar 時明確報錯（`OplogSidecarMissing`），不會悄悄退回一般匯出——這點刻意不對齊 CLI 不帶旗標時「有 sidecar 就優先用」的預設行為，`from_oplog` 是明確 opt-in，呼叫端要求了 sidecar 匯出就一定要嘛拿到、要嘛看到明確失敗。回傳 JSON 改用獨立形狀（`from_oplog`／`op_count`／`slot_count`／`output_path`），不含 `dsl_parts`／`form_gaps_empty`（那兩個欄位是反向擷取的 part-level channel 分類，對一份沒經過那條路徑的腳本沒有意義）。與既有的 `paragraphs_only` 互斥（兩者對「旁邊有 sidecar 時該怎麼做」的立場相反，同時給會明確報錯）。

### Fixed

- **`StructuredRefusal`：32 個寫側工具的 JSON 字面拒絕改為 `isError: true`**（#214）。#202
  （PR #213）修過 115 個 `return "Error: …"` 拒絕，但另有 37 處拒絕寫成
  `return "{ \"error\": … }"` JSON 字面——不帶 `Error: ` 前綴，既不在 #202 的站點盤點內、也不
  被 #202 新增的 sweep test 涵蓋。逐站點盤點後分兩類：**5 處是讀側查詢落空**
  （`getContentControl`、`listRepeatingSectionItems`、`getStyleInheritanceChain`、
  `getNumberingDefinition`）——回應的是查詢結果不是拒絕，維持原樣、繼續 `return`；**32 處是寫側
  拒絕**（`update_content_control_text`、`link_styles`、`delete_content_control`、
  `assign_numbering_to_paragraph`、`set_table_indent` 等 23 個 handler，橫跨內容控制、樣式、
  編號、分節、表格五類），`return` 都排在對文件的任何實際寫入之前——文件一個位元組沒改，
  client 卻拿到 `isError` 未設的 success。這 32 處現在借用 #182 的 `StructuredToolFailure`
  機制，把原本 `return` 的那段 JSON 字面**逐位元組不變**地改成 `throw StructuredRefusal(...)`：
  body 完全相同，只有協定層的 `isError` 旗標翻轉。

- **版本字串的三個盲點：`server.json` 沒有任何 checklist 或 gate 覆蓋、MCP handshake 版本靠內嵌字面量、發版流程不驗證三處是否一致**（#211）。`Sources/CheWordMCP/Server.swift` 新增 `static let serverVersion` 常數作為 MCP `initialize` handshake 回報版本的單一來源（`Server(...)` 建構時直接讀這個常數，不再是內嵌字面量——這個字面量過去曾經漏改超過兩個大版本）；新增 `Issue211VersionConsistencyTests` 把它跟 `mcpb/manifest.json` 的 `version` 欄位鎖在一起，`swift test` 每次都驗。`scripts/release.sh` 新增 `[0.3/7]` 前置步驟，建置前 fail-fast 檢查 `Server.swift` 的 `serverVersion`、`mcpb/manifest.json` 的 `version`、`server.json` 的 `version`／`packages[0].version`／`packages[0].identifier` 是否都與要發的 tag 一致。`server.json` 的 `packages[0].fileSha256` 則無法事先檢查：它是簽章後 binary 的 sha256，而 `codesign --timestamp` 每次簽章都嵌入新的時間戳（實測同一份 bytes 簽兩次 sha 就不同），任何事先 commit 的值都不可能等於這次發版建出的 binary；所以改在發版成功後的 `[post]` 步驟把實際值寫回 `server.json`，留下需要 commit 的變更，下一次發版的乾淨工作樹檢查會擋住漏 commit 的情況。`CLAUDE.md` 的版本更新 checklist 補上這兩項與對應的 gate 說明。**以此次修正驗證了 gate 確實會擋下真實存在的落差**：`server.json` 目前仍停在 `1.17.0`（本次未動它——沒有真正跑一次發版就沒有正確的 `fileSha256` 可填，硬填舊值只會讓檔案內部自相矛盾），下次執行 `scripts/release.sh` 會在 `[0.3/7]` 明確報錯而不是靜默過關，逼著在那之前先把 `server.json` 三個欄位補上。

- **`restrict_editing_region` 不再回報「未實作」，實際寫入 `<w:permStart>`/`<w:permEnd>` 限制可編輯區域**（#184）。ooxml-swift 早已能 round-trip 這兩個標記（`Paragraph.permissionRangeMarkers`），缺的只是 che-word-mcp 這一側建立標記的程式；#172 當初把它跟另外兩個「真的缺上游能力」的保護工具（`protect_document`／`set_document_password`）歸在同一類是誤判。`start_paragraph` 必須 `>= 1`：ooxml-swift 只能把 API 附加的權限標記放在「某段落內容之後」，沒有前一段落時無法正確表達「從第 0 段開始」，遇到這個情況會明確拒絕、不做近似。範圍跨越表格（`get_paragraphs()` 的扁平索引會讓表格兩側的段落看起來相鄰，其實中間隔著表格）與頭尾顛倒的範圍同樣一律拒絕，不做靜默夾取。新增 `editor_group` 參數（`w:edGrp`，僅接受 `everyone`／`administrators`／`contributors`／`editors`／`owners`／`current`）與既有的 `editor`（`w:ed`）互斥，兩者都不給時預設 `editor_group="everyone"`——不會依字串內容用啟發式猜測呼叫端給的是使用者名稱還是群組名稱。

- **儲存前的圖片一致性守門現在檢查的是「即將寫出的位元組」，不再是 `writeData` 的 scratch 序列化**（#220）。`save_document` 實際走 `DocxWriter.write(_:to:)` 的 overlay 模式，會保留來源檔案裡 typed model 管不到的 parts（例如 charts）；守門過去改用 `writeData`，這條路徑永遠是 scratch 模式，只吐出 typed model 認得的 parts。一份文件如果只在 chart part 裡帶著孤兒圖片關聯，守門過去完全看不到——不是「判斷錯」，是那個 part 在守門檢查的位元組裡根本不存在。現在守門改成把文件寫到一個拋棄式暫存路徑（用 `persistDocumentToDisk` 同一個 `DocxWriter.write(_:to:)` 入口）再讀回來檢查，看到的位元組與實際存檔完全一致。

- **讀取不受信任的 .docx 時有解壓大小上限與一致的路徑安全檢查**（ooxml-swift 3.17.0）。`open_document` 與所有 Direct Mode（`source_path`）工具都經過 `DocxReader.read`，現在對謊報大小的 zip bomb 在解壓進行中就中止，不會先把整份內容寫到磁碟或讀進記憶體；entry 路徑一律經過同一套安全相對路徑檢查；解析錯誤訊息中嵌入的檔案內容會被跳脫並限制長度。

### Testing

- **新增 `StructuredJSONRefusalSweepTests`**（#214），比照 #202 的 `RefusalIsErrorSweepTests` 寫法，
  針對 JSON 字面拒絕（`return "{ \"error\": …`）這個不同的字串外衣做同一件事：(A) 原始碼掃描——
  列出每個這種站點，enclosing function 不在 4 個讀側白名單（`walkBody` 代表
  `getContentControl`、`listRepeatingSectionItems`、`getStyleInheritanceChain`、
  `getNumberingDefinition`）內就判定失敗，防止下一個寫側拒絕又用 `return` 溜回去；
  另一個測試反向鎖住白名單本身剛好是這 4 個，白名單漂移（例如某個讀側函式改名）一樣會被抓到。
  (B) 協定層案例——內容控制／樣式／編號／分節／表格五類各取一個代表站點，斷言
  `isError: true` 且 body 逐位元組等於修正前 `return` 的內容；並保留一個正控制組
  （`get_content_control` 查無結果）確認讀側查詢不受影響、仍是 success。

- **新增 `AdvisoryChannelTests`**（#192）。端到端案例：把 autosave checkpoint 的目的目錄設成
  唯讀，逼出 issue 具名的那個既有失效（`dispatchAutosaveCheckpointIfDue` 的 `catch`），斷言
  觸發那次 checkpoint 的**同一個** tool call 回應多出第二個 content 區塊，`Advisory: ` 開頭、
  具名文件 id 與失敗原因，第一個區塊仍是原本的成功文字、`isError` 不受影響；正控制組確認一般
  呼叫仍然只有一個 content 區塊；另一案例確認 shutdown flush（沒有作用中的 tool-call scope）
  呼叫 `recordAdvisory` 的等效路徑不會 crash，維持設計上的「無 scope 時安全 no-op」。

- **新增一個只需要 macdoc CLI binary（不需要私有 JPA 模板）就能跑的 MCP↔CLI cross-face byte-equal 測試**（#183）。唯一同時驅動兩個 binary 的測試（`testCLICrossCheckAgainstMacdocBinary`）過去雙重 gated（`MACDOC_TEMPLATE_DIR` 與 `MACDOC_CLI_PATH` 都要），在任何一般 `swift test`（含 CI）裡實際上從未跑過。新增 `Issue183CommittableFixtureCLICrossCheckTests`，用 #168 的 committable fixture 取代私有模板，只掛 `MACDOC_CLI_PATH` 一個 gate；刻意不改動既有的 `testCLICrossCheckAgainstMacdocBinary`（JPA 模板特定的斷言——slot 段落搜尋、涵蓋率基準線——值得原樣保留，而重構一段 150 行、在本次任務環境裡跑不起來驗證的 gated 整合測試去加條件式 fallback，風險大於效益）。**殘留（明確未處理）**：#183 另一半訴求——擴充 cross-face 斷言涵蓋 #180／#181 新增的介面（overwrite gate、failure-signal 是否兩面一致）——需要用 CLI 的 `--force` 旗標實際驅動並比對終止碼／stderr 形狀，CLI 原始碼在另一個不在本次任務範圍內的 repo，未能查證確切旗標語意，留待下一輪處理；`ScriptPipelineParityTests` 既有的 `testExecuteScriptToolFailedVerificationIsAToolError`／`testExecuteScriptToolRefusesExistingOutputWithoutOverwrite` 兩個 ungated 測試目前只覆蓋 MCP 這一面。

- **兩個 env-gated cross-check 測試新增 ooxml-swift 版本對齊守門，並移除 `testGetScriptCoverageJPATemplateParity` 對硬編碼 `0.535±0.01` 的依賴**（#175）。`testCLICrossCheckAgainstMacdocBinary`／`testParagraphsOnlyCLICrossCheckAgainstMacdocBinary`／`testGetScriptCoverageJPATemplateParity` 三個測試現在都會在開頭檢查 `MACDOC_CLI_OOXML_SWIFT_VERSION`（選擇性環境變數，由維護者在跑 gated 套件時一併宣告 CLI 端建置用的 ooxml-swift 版本）是否與本套件 `Package.resolved` 解析出的版本一致，不一致時 `XCTSkip` 並具名兩邊版本——MCP 與 CLI binary 分別建置於不同 ooxml-swift 版本時，「位元組完全相同」的比對本來就沒有意義，過去這種情況會被誤判成真正的 regression（false failure）。這個守門是選擇性強化：沒設定 `MACDOC_CLI_OOXML_SWIFT_VERSION` 時行為與修正前相同（沒有能力判斷 CLI 端版本，不強制新增門檻）。`testGetScriptCoverageJPATemplateParity` 過去把 JPA 模板的 aggregate coverage 斷言死在 `0.535 ± 0.01`，upstream ooxml-swift 版本更新後這個數字會漂移，卻沒有東西會去更新它；現在改成：`MACDOC_CLI_PATH` 也可用時，抽出並重用 `testCLICrossCheckAgainstMacdocBinary` 已有的「即時比對 CLI `--coverage` 實際輸出」邏輯（`liveCLICoverageAggregate`），只有在 CLI 不可用、真的沒有東西可即時比對時才退回寬鬆的 sanity bound（0～1 之間），並具名原因跳過嚴格相等斷言——不再有任何寫死的比例數字。

- **CI 現在有一份 committable fixture 能驗真實 Word 文件的 raw-channel 位元組保真，不再只靠 env-gated 的私有模板測試**（#168）。既有的 ungated Layer-1 fixture（`makeFiveLayerDocx`）是 authoring-built——用同一套 ooxml-swift writer 產生、同一套 reader 讀回，永遠只能驗證這一組 writer/reader 自己就同意的內容，碰不到真實 Word 文件會有、但 typed model 不管的 raw-channel 長尾（`DocxWriter` 自己的說明就點名 theme／webSettings／people／glossary 是 overlay 模式存在的理由）；能驗證這件事的測試過去只有 env-gated 的 `testCLICrossCheckAgainstMacdocBinary`／`testGetScriptCoverageJPATemplateParity`，兩者都需要私有的 JPA 模板，CI 上從未跑過。新增 `ScriptPipelineFixtures.writeWordStyleFixture`：typed-model 層（標題、編號清單、書籤、註解、表格）用 `WordDocument` 自己的 authoring API 建立，再用 zip 注入兩個 typed model 完全不管、但真實 Word 一定會有的 part（`word/theme/theme1.xml`、`word/webSettings.xml`）——這兩個 part 的內容是委託人自己手寫的標準 OOXML 樣板 XML（不是任何人的文件、不含機密或第三方內容），存成 `Tests/CheWordMCPTests/Fixtures/Issue168WordStyleFixture/` 底下可審閱的純文字檔，不是簽入版控的二進位 .docx。**誠實揭露**：這不是真實 Word 產生的文件——本任務執行環境跑不了真正的 Microsoft Word，即使跑得了，簽入 Word 產生的檔案也會牴觸本 repo 對第三方文件的 git 隱私邊界；這是「自己手寫最小 XML」的替代方案，覆蓋面是這兩個具名 part，不是真實 Word 輸出的完整長尾。新增 `Issue168CommittableWordStyleFixtureTests`（3 個 ungated 測試）：fixture 前提檢查、reverse→execute→Stage-B byte-equal（含兩個注入 part 的獨立逐位元組比對，用 `XCTUnwrap` 而非直接比較 Optional——mutation 驗證過：把兩側都變成 `nil` 時，直接 `XCTAssertEqual` 會靜默通過，`XCTUnwrap` 才會正確炸開）、MCP 工具面（`export_script`／`execute_script`）的同一組驗證。mutation 驗證：暫時讓 fixture 建構跳過注入步驟，前提測試與逐 part 比對測試立即由 GREEN 轉 RED，改回後轉綠。

- **`scripts/fuzz-extreme-params.py` 的覆蓋率判定不再把任何成功回應（`isError: false`）當成「有走到目標參數」的證據**（#239）。獨立審查在 14 個參數上找到三種誤判：`isError: false` 但內容其實是另一個參數的錯誤（例如 `start_new_list` 其實被 `abstract_num_id=1` 擋下）；工具什麼都沒做就回 OK（例如 `set_table_style`）；用到該參數的分支根本沒被選到（例如 `set_line_numbers` 的 `enable` 預設 false）。三種都共用同一個根因：判定式有一條 `out.startswith("OK")` 的分支，任何成功回應都算數，不管內容跟目標參數有沒有關係。移除這條分支後，判定改成純正面證據：錯誤訊息指名參數／回顯數值，或回應內容含目標參數的 key 或 value。判定邏輯抽成獨立的 `parameter_reached()` 函式，新增 `scripts/tests/fuzz-coverage-judgment.py`（9 個案例，透過 `ast` 抽出函式原始碼獨立執行——腳本本體是頂層直接跑的程序化腳本，`import` 會在載入時就吃 argv 噴掉，不能直接 import）；mutation 驗證：暫時復原 `out.startswith("OK")` 分支，3 個案例立即由 GREEN 轉 RED（三個誤判 shape 各自對應一個案例），改回後轉綠。修正後針對目前的 245→255 個 schema 參數實際跑一次：`probes=1338 crashes=0 timeouts=0 other_failures=0`，`coverage: 216/255 (84.7%)`——誠實的覆蓋率確實比先前回報的數字低（獨立審查當時量到約 92.7%；schema 參數總數與那次審查時也已不同）。逐一核對 unreached 清單後修好一個明確可修的 `OV` 前置條件錯誤：`start_new_list` 的 `abstract_num_id` 被 `base_args` 的正則預設值（1）填成錯的，實際上文件裡唯一的編號定義是 `abstractNumId=0`（`Numbering.nextAbstractNumId` 對空清單從 0 起算），導致每個探測都在 `paragraph_index`（真正的目標參數）自己的驗證之前就被 `abstract_num_id: 1 not_found` 擋下；補上 `"start_new_list": {"abstract_num_id": 0}` 後這個參數轉為 reached（217/255）。**其餘 38 個 unreached 參數多數是「工具真的走到目標、也接受了極端值，但成功訊息剛好沒有回顯參數名或數值」（例如 `set_columns` 會把超大值夾到上限再回報夾過的數字，不是原始輸入值）——這不是 `OV`／`PRE` 能修的前置條件缺口，需要深入個別工具的回應語意或修改工具本身的訊息內容，超出本次腳本層修正的範圍，留待下一輪**。`FUZZ_MIN_COVERAGE` 預設值從 0.97 下修到 0.80（低於量到的 85.1% 留安全邊際，同時仍能擋下覆蓋率真正崩潰的迴歸）——0.97 是校準給舊的（會誤判的）判定式用的，換成誠實判定式後從未真正達到過。

- **`(mem)` 序列的記憶體檢查改成量測整段序列期間的峰值，不再只讀最後一步結束時的單一數值**（#239）。過去 `resident_mb()` 只在所有步驟跑完、`save_document` 也回傳之後呼叫一次；如果真正的記憶體高峰發生在存檔中途（例如把 65,536 格的表格序列化成 XML 再壓縮成 zip 的過程），這個高峰永遠量不到。新增 `PeakMemSampler`：背景執行緒每 50ms 輪詢一次常駐記憶體，從序列第一步開始到 `Session.close()` 前結束，取樣期間的最大值取代單一讀數。

- **`FuzzExtremeParamsGateTests` 的過期檢查現在也涵蓋 `Package.resolved`／`Package.swift`，不再只看 `Sources/`**（#239）。過去只比較 binary 的修改時間與 `Sources/` 底下最新的 `.swift` 檔案，依賴版本更新（例如 ooxml-swift bump）不會觸及 `Sources/` 任何檔案，binary 沒重編也能通過這個檢查，讓 fuzzer 實際上是在對舊版依賴跑、卻回報「對照目前程式碼零當機」。

### 升級注意

- `execute_script` 的 Stage-B byte-equal 驗證失敗，body 從純文字散文（`Error: byte-equal 驗證
  失敗，未寫出任何檔案。以下 part 與參考檔不符：\n  - word/document.xml`）改為結構化 JSON
  （`{"broken_parts":["word/document.xml"],"verified":false}`）；`isError: true` 不變。過去用
  字串比對（例如找「byte-equal 驗證失敗」或逐行解析 `  - ` 開頭的 part 清單）的呼叫端需要改成
  解析 JSON、讀 `verified`／`broken_parts` 欄位（#182）。

- 23 個寫側工具（`update_content_control_text`／`replace_content_control_content`／
  `delete_content_control`／`update_repeating_section_item`／`link_styles`／
  `add_style_name_alias`／`override_numbering_level`／`assign_numbering_to_paragraph`／
  `continue_list`／`start_new_list`／`set_line_numbers_for_section`／
  `set_section_vertical_alignment`／`set_page_number_format`／`set_section_break_type`／
  `set_title_page_distinct`／`set_section_header_footer_references`／
  `set_table_conditional_style`／`insert_nested_table`／`set_table_layout`／
  `set_header_row`／`set_table_indent`／`link_section_header_to_previous`／
  `unlink_section_header_from_previous`）在特定拒絕分支（32 個站點，例如目標
  id／num_id／table_index／section_index 不存在或越界）過去回報成功（`isError` 未設），
  body 是帶 `"error"` 欄位的 JSON 字面；本版起這些分支改為 `isError: true`，**body 文字逐位元組
  不變**。只檢查 `isError` 的呼叫端過去會把這些拒絕誤判為成功，現在會正確拿到失敗；解析 JSON
  找 `error` key 的呼叫端不受影響，因為 body 沒有變（#214）。讀側查詢（`get_content_control`、
  `list_repeating_section_items`、`get_style_inheritance_chain`、`get_numbering_definition`）
  查無結果時仍是 `isError` 未設的 success，未受影響。

- 部分工具的回應現在可能在主要 content 區塊之後多出一個或多個以 `Advisory: ` 開頭的獨立
  content 區塊（`CallTool.Result.content[1...]`），例如 `open_document` 帶 `autosave_every`
  時若後續某次呼叫的 autosave checkpoint 寫入失敗。`isError` 不受影響，只讀 `content.first`／
  `content[0]` 的呼叫端完全不受影響；讀取整個 `content` 陣列並假設「一律只有一個區塊」的呼叫端
  需要改成只信任第一個區塊是主要結果，其餘視為附加建議（#192）。

- **`save_document`／`finalize_document`／`checkpoint` 的圖片一致性守門變嚴格：過去看不到、現在看得到 overlay 模式保留但 typed model 不管理的 parts（例如 chart）裡的孤兒圖片關聯**（#220）。方向明確：只會讓過去被放過的存檔現在被 `E_IMAGE_CONSISTENCY` 擋下，不會反過來讓過去被擋的存檔通過。會被新擋下的情況僅限於：文件在 session 中對某個 typed-model 不管理的 part 新增了孤兒圖片關聯（目前沒有任何 MCP 工具能編輯 chart 等此類 part，所以一般使用情境下不會觸發）；開檔當下就已存在的孤兒（含 chart part 裡的）不受影響，`documentImageOrphanBaseline` 一律以開檔時的真實磁碟位元組為基準。呼叫端若真的遇到這個新的擋下：可用既有的 `allow_orphan_images: true` 逃生閥，或先用 `list_images`／Direct Mode 讀回實際檔案確認孤兒是否為預期後再決定是否覆寫。

- 讀取 .docx 時套用 ooxml-swift 3.17.0 的預設上限：單一 entry 512 MB、解壓總量 4 GiB、壓縮比 500×、entry 數 50000。超過任一上限的文件會被拒絕並回 `isError`（訊息指名是哪一項上限與實際值）。一般文件遠低於這些值；內嵌大量未壓縮高解析圖片、總量超過 4 GiB 的文件目前無法開啟。

## [4.7.0] - 2026-09-28

> 多個過去回報成功卻沒有真的寫入的工具（六個格式工具、浮水印三件組、欄位代碼與內容控制的越界索引）改為真的寫入或回 `isError`；JSON-RPC batch 內有請求超過深度上限時整批不執行；`list_images`／`get_document_info` 的輸出多了欄位；字串參數的型別與列舉值改為嚴格驗證（見文末「升級注意」）。依本專案先例 bump minor。

### Added

- **`replace_text` / `replace_text_batch` 現在說明該用哪個勾選字元**（#189）。把表單的 `□`
  換成 `☑` 會產生一份文字層完全正確、外觀完全錯誤的文件：逐格比對全過，但沒有任何實測字型
  帶有 U+2611 的字形，渲染器改用彩色 emoji 字體，勾選框於是與表單其餘部分格格不入。工具沒有
  動過 run 的字型宣告——**被換掉的是實際繪製的字型**，而那一層文字比對看不到。

  指引改推 `■`(U+25A0)。**不限 CJK 字型**：實測 U+2611 在 Times New Roman 與 Arial 同樣缺字形，
  把這條寫成 CJK 的注意事項等於告訴呼叫者拉丁字型的表單是安全的。

- **`GlyphCoverage` / `GlyphCoverageProbe`（內部）**（#189）。回答「某字元在某個*宣告*字型的
  cmap 裡有沒有字形」，答案是**三值**而非布林：`hasGlyph(resolvedFont:)` /
  `noGlyph(resolvedFont:)` / `unknown(declaredFont:reason:)`。

  `unknown` 是這個設計的重點，而它有**兩種**來源、都會靜默給出反向答案：

  1. **字型未安裝**。`CTFontCreateWithName` 遇到未安裝字型不會失敗，它回傳 Helvetica——而
     Helvetica 連 `■` 都沒有字形。兩值探測因此會對「`■` 在某個未安裝的 CJK 字型中」回答
     「無字形」，**指控的正是本文件建議使用的那個字元**。
  2. **解析到別的字型家族**。`CTFontDescriptorCreateMatchingFontDescriptor` 在
     `mandatoryAttributes` 為 `nil` 時是「找最佳匹配」而非查表——實測請求 `System Font` 會拿到
     `.SF NS` 家族。對它的判決不是對宣告字型的判決，所以也必須回 `unknown`，並具名它落在哪個
     家族以便稽核。

  兩個已決case 因此都攜帶**實際被量測的家族名**；沒有它，呼叫端分不出「對宣告字型的判決」與
  「對 CoreText 認為夠接近的東西的判決」，而那個差別正是 `unknown` 存在的全部理由。

  接受性以字型的**名稱集合**（family / full / PostScript / 本機化 family）比對，而非
  `CTFontCopyFamilyName` 字面比較：後者以英文作答，會把宣告為 `標楷體` 的已安裝字型判成不存在。

  **能力邊界寫在型別名稱與註解裡**：這是 nominal cmap 覆蓋查詢，**不是**對渲染結果的預測。
  shaping、normalization、GSUB、variation selector 序列（`☑️` 是 scalar **對**）都在這一層之上；
  `hasGlyph` 也不排除渲染器因 emoji presentation 改用別的字面。它另外只收**一個**字型名，而
  OOXML 一個 run 宣告四個（`ascii`/`hAnsi`/`eastAsia`/`cs`），哪個生效取決於字元 script——
  #189 的 CJK 表單走的是 `eastAsia`。**選 slot 與解析 style/theme 繼承是呼叫端的責任，此處不做。**

### 誠實邊界

**沒有任何呼叫端使用這個探測。** 三種接法（附加在回傳字串、獨立 advisory 工具、專用
`toggle_checkbox`）都會新增或改變對外的 MCP tool surface，那是需要人決定的事；其中「附加在
回傳字串」另外還卡在 #192——工具回傳目前沒有 advisory 通道，既有的 `Warning:` 只寫 stderr，
呼叫端根本看不到。

探測本身也只能量到**本機**的字型集。文件是在讀者的機器上、用讀者的字型渲染的，所以每個答案
都是建議性質；`unknown` 會是常態而非例外——診斷這個 issue 的機器上，PMingLiU 系列的三種寫法
全部無法解析。真正降低風險的是改用 `■`，探測只能把「可能出事」提早講出來。

### Fixed

- **`set_columns`／`set_row_height`／`set_cell_width`／`insert_tab_stop`／`clear_tab_stops`／`set_outline_level` 不再回報成功卻沒有寫入；`set_page_borders` 改為誠實失敗**（#245）。這六個格式工具過去只驗證參數、拼一句描述成功的字串，實際上沒有寫進文件（`set_columns` 例外：只在新建文件時部分生效，開啟既有文件時 `columns`／`space` 都沒寫入——ooxml-swift 開啟既有文件走 overlay 模式，`word/document.xml` 只有在被標記 dirty 時才會從 typed model 重新產生，過去沒有任何地方呼叫標記）。現在都會呼叫 `doc.markPartDirty(_:)`（ooxml-swift 公開給外部呼叫端使用的 dirty 標記 API）並實際存入對應的 typed 欄位：`set_columns` 補上 `columnSpacing`；`set_row_height`／`set_cell_width` 走跟 `set_table_borders`／`set_cell_shading` 內部一致的 `body.children` 定位方式；`insert_tab_stop`／`clear_tab_stops`／`set_outline_level` 透過 ooxml-swift 既有的 `rawChildren`／`RawElement` 機制寫入 `<w:tabs>`／`<w:outlineLvl>`（這兩個元素的 typed 欄位本來就不存在，但被登記在 schema 已知子元素表中，因此會被正確保留在 `<w:pPr>` 的正確 schema 位置）。`insert_tab_stop`／`clear_tab_stops`／`set_outline_level` 的 `paragraph_index` 邊界檢查同時改為與實際寫入一致的 top-level-only（同 #139），不再對只在 readback 家族內合法的索引靜默無作用。`set_page_borders` 找不到可用的公開 API——ooxml-swift 的 `SectionProperties` 完全沒有 `<w:pgBorders>` 對應欄位——依 #201／#172 的慣例改為 `isError: true` 並具名缺少的 OOXML。`insert_tab_stop` 解析既有 `<w:tabs>` 內容改用真正的 XML 解析（`XMLDocument`），取代原本只認自我關閉形式（`<w:tab .../>`）的正規表達式；無法解析的既有內容（如缺少 `w:pos`）現在會回 `isError`，不再靜默漏掉那筆定位點後重建整個 `<w:tabs>`。
- **JSON-RPC batch（頂層陣列）內只要有一個請求超過巢狀深度上限，整批一律不執行，每個帶 `id` 的請求都會在單一一則回應陣列裡收到錯誤**（#242）。#116 的深度防護（`DepthLimitedTransport`）原本把整則訊息當一個單位檢查，batch 內一個請求過深就整則回單一 `{"id": null, ...}` 錯誤（非陣列、`id` 恆為 `null`），同一批裡其他本來合法的請求得不到任何回應。中間兩版（R1／R2）試過「拆開 batch、把合法部分轉交給 swift-sdk 正常執行、只讓過深的部分被拒絕」，但兩輪獨立審查各用真實 binary 抓到這個方向本質上的問題：轉交出去的子批只要有一個元素是物件形狀但 schema 不合法（例如缺 `method`），會讓 swift-sdk 對整個子批的 decode 整批失敗（非逐項容錯），導致該子批**所有** id 都拿不到回應；而為了把「先拒絕的錯誤」與「後執行的合法回應」湊成一則訊息所引入的暫存機制，在兩個並行 batch 剛好用到相同 id 集合時會互相覆蓋，其中一批的錯誤直接消失不會補發。現在改採無狀態的保守版本：**batch 內只要有任何一個元素超過深度上限，整批都不會被執行、也不會有任何部分被轉交出去**——逐一針對頂層元素量測（沿用不遞迴的位元組掃描，避免外層陣列本身多算一層深度造成誤判），只要有一個超標，就直接組一則回應陣列送出：超標的元素回深度錯誤（帶自己的 `id`）；其餘帶 `id` 的元素回「整批因某個元素超過深度上限而未執行」的錯誤（同樣帶自己的 `id`，並具名是哪個索引超標）；notification（沒有 `id`）不回應；非物件或抽不出 `id` 的元素依 JSON-RPC 規定以 `id: null` 回 Invalid Request；若整批都是 notification 則不送出任何訊息。反過來，**batch 內沒有任何元素超過深度上限時，整則訊息原封不動轉交給 swift-sdk，行為與這層防護不存在時完全相同**（含 swift-sdk 自己對非物件元素等既有行為，不在這層防護的處理範圍內）。這個設計不保留任何跨訊息的狀態，不會有東西可以殘留、過期或被覆蓋。行程存活與非 batch 路徑的既有拒絕語意不受影響。
- **`get_document_text`（及其別名 `get_text`）的 Direct Mode（`source_path`）呼叫不再每次留下一個解壓暫存目錄**（#244）。這個工具有自己一條手寫的開檔路徑，不經過 #221 修過的 `resolveDocument`／`loadDocumentFromArgs`，所以那次修正沒有涵蓋到它；重複呼叫會在系統暫存目錄持續累積解壓目錄，直到 server 行程結束才釋放。現在讀完文字內容前就釋放暫存目錄，跟 #221／#221 H2 修過的其他 Direct Mode 路徑一致。

- **`estimate_paragraph_for_page` 的 `confidence` 不再把 caller 提供的 `chars_per_page` 判成比預設啟發式更不可信**（#143）。舊邏輯只在 `layout_basis == "section_properties"`（沒覆寫、用預設推導）時才可能給到 `"medium"`；caller 自己量測過、明確傳入 `chars_per_page` 的呼叫，反而永遠只能拿到 `"low"`——語意反轉：校準越明確，信心標籤越低。現在改成三級（`high`／`medium`／`low`）並新增 `confidence_reason` 欄位具名每一級的判斷依據：`beyond_estimated_document`（目標頁超出估計總頁數，優先於其他判斷）→ `caller_provided_chars_per_page`（`high`）→ `complex_layout_default_heuristic`（預設推導＋文件含表格／圖片／顯示公式，`low`）→ `default_heuristic_simple_layout`（預設推導＋簡單版面＋`paragraph_count >= 10`，`medium`）→ `short_doc_or_fallback_layout`（其餘情況，`low`）。分級細節與判斷順序見 [docs/estimate-paragraph-for-page.md](docs/estimate-paragraph-for-page.md)。**已知殘留風險（獨立審查 F1，另開 issue 追蹤，本版不改行為）**：`confidence: "high"` 只檢查 `layout_basis == "caller_chars_per_page"`，不檢查文件是否含表格／圖片／顯示公式——caller 提供的 `chars_per_page` 只校準了「整體頁面密度」這一個維度，表格／圖片／顯示公式段落的結構權重（`imageCharsPerDrawing`／`displayEquationChars`／表格逐格字元）仍是伺服器端固定常數，不受 caller 校準影響；複雜版面文件即使 caller 有校準，仍會拿到 `"high"`，但這個標籤只驗證了頁面密度、沒有驗證結構權重的準確度。此行為逐字對齊 issue #143 原始 Strategy pseudocode（caller 校準檢查排在複雜版面檢查之前），非本次修正引入。此縫隙追蹤於 #247。
- **`estimate_paragraph_for_page` 對空文件（0 個 body-stream 段落）不再回報成功**（#145）。過去這個分支 `return` 一個帶 `"error": "empty_document"` 欄位的 JSON 字串，`isError` 從未設定——跟 #238 修過的 `create_numbering_definition` 同一類 bug：只檢查 `isError` 的呼叫端會以為呼叫成功；而且這個分支的 JSON 形狀（缺 `confidence_reason`／`layout_basis`／`page`／`structural_breakdown` 等欄位）跟正常回應不一致，schema 也從未文件化過這個 `error` key。現在改成 `throw`，跟這個函式其他所有拒絕（頁碼／`chars_per_page`／`context_paragraphs` 超出範圍）走同一條錯誤路徑：`isError: true` 加 `Error: ` 前綴。
- **欄位代碼工具（`insert_if_field`／`insert_calculation_field`／`insert_date_field`／`insert_page_field`／`insert_merge_field`／`insert_sequence_field`）與 `insert_content_control` 對超出頂層段落範圍的 `paragraph_index` 不再靜默在文件結尾附加段落並回報成功**（#250）。文件含表格或 block-level SDT 時，過去 `paragraph_index` 落在「頂層段落數」與「讀取回報段落數」之間會通過邊界檢查，卻在文件末尾附加一個全新段落，從未命中呼叫端實際指定的段落。現在明確拒絕並指名 `paragraph_index`；`insert_content_control` 保留既有的「`paragraph_index` 等於目前頂層段落數即附加為新的最後一段」慣例，只有嚴格超出這個範圍才拒絕。
- **`insert_column_break` 對含表格或 SDT 的文件不再把分欄符插到目標段落之前**（#251）。過去邊界檢查用讀取回報索引，實際插入卻用 `body.children` 位置，兩者對不上時分欄符可能插到呼叫端指定段落的「之前」而非「之後」，或超出頂層段落範圍的 `paragraph_index` 仍靜默成功。現在邊界檢查與插入位置一律改用同一套頂層段落序數。
- **`resolve_comment`／`bulk_resolve_comments` 不再讓單一回覆（reply）被單獨標記為已解決**（#252）。Word 的已解決狀態是討論串根留言層級的旗標，單獨標記一則回覆會產生 Word 無法一致顯示的狀態。與 4.6.0（#137）對 `add_comment_reply`／`reply_to_comment` 的規則一致：`resolve_comment` 對回覆 id 一律回錯誤並指名應改用哪一則根留言；`bulk_resolve_comments` 對批次中的回覆 id 計入 `failed`（`error: is_reply`），不中斷整批呼叫。
- **`insert_floating_image` 的 `wrap_type`，以及 `compare_documents` 的 `mode`、`export_revision_summary_markdown` 的 `group_by`、`compare_documents_markdown` 的 `diff_format`、`export_comment_threads_markdown` 的 `format`、`wrap_caption_seq` 的 `format`／`scope`，型別錯誤或不在合法值清單內時不再被默默忽略、套用預設值後回報成功**（#240）。例如 `wrap_type: 5` 或 `wrap_type: "bogus"` 過去都會悄悄變成 `"square"`；現在型別錯誤或值不合法都會回 `isError` 並指名參數與允許值。這是目前 schema 已宣告 `enum` 的一批，其餘字串參數不在本次範圍。**R2 修正（獨立審查 F1）**：`replace_text_batch.replacements[]` 陣列項目裡的 `scope` 同樣宣告了 `enum` 卻完全沒被驗證（`scope: 5` 或 `"bogus"` 過去都靜默套用 body 範圍）；守門測試原本只掃頂層參數、註解誤稱此欄位「已經獨立驗證」，該註解不實已一併更正——測試現在會遞迴掃進陣列項目內的巢狀 `enum`。`replace_text_batch` 本身是「不中斷於單筆失敗」的批次工具，型別或值錯誤只讓該筆項目失敗（列進回應的 `Details`），不影響整批呼叫。
- **`tools/list` 補齊 14 個陣列參數缺少的 `items`，並移除三處超出 OpenAPI 3.0 子集的寫法**（#236）：`export_comment_threads_markdown` 的 `author_aliases` 不再宣告 `additionalProperties`（改在說明文字裡描述）；`list_open_documents` 不再宣告空的頂層 `properties`；`add_comment_reply`／`reply_to_comment` 不再宣告頂層 `oneOf`（**R2 修正，獨立審查 F2**）。部分把 MCP 工具轉成其他格式（如 Gemini function declaration）的 client 只接受 OpenAPI 3.0 的子集，先前的寫法可能導致整份 `tools/list` 被這類 client 拒絕；守門測試新增掃描 `oneOf`／`anyOf`／`allOf` 的檢查。
- **`list_images`／`get_document_info` 不再把孤兒圖片 relationship 當成存在的圖片，也補上 header／footer 圖片**（#199、#217、#219）。過去 `list_images` 只列 rels 層，圖片被刪除但 relationship 殘留（macdoc#175 的靜默丟圖訊號）時仍列成一張正常圖片；`get_document_info` 完全沒有圖片統計。現在兩者改吃 `PackageInspector.imageConsistencyReport`——與 `save_document` 的 `E_IMAGE_CONSISTENCY` 閘門同一份真相來源：每列標示 `referenced: yes|NO (orphan)|unknown`，`get_document_info` 回報「K referenced, M orphan」而非裸 relationship 數；`list_images` 現在也列出每個 header／footer 自己的圖片 relationship（只有 body 圖片時仍維持「No images in document」逐位元組不變）。**R2 補強**（獨立審查 F2）：兩者現在也會列出 `word/media/` 裡沒有任何 relationship 指向的殘留檔案（例如浮水印圖片被移除後遺留的媒體檔）——這是既有孤兒偵測的反方向（relationship 已不存在、只剩檔案），`PackageInspector` 原本的孤兒偵測看不到。
- **`insert_floating_image` 接上 `relative_to_h`／`relative_to_v`，schema 改宣告 `path`**（#233）。這兩個參數過去在 schema 裡宣告卻完全沒被 handler 讀取（`relative_to_v` 甚至沒有對應的程式碼路徑），依 schema 傳 `relative_to_h: "page"` 會被默默忽略；schema 的 `required` 也錯寫成 `base64`／`file_name`，但 handler 只讀 `path`，完全照 schema 呼叫必然收到「Missing required parameter: path」。現在兩個參數正確寫進 `<wp:positionH>`／`<wp:positionV>` 的 `relativeFrom`，非法值回 `invalidParameter` 並指名參數；schema 改為宣告 `path` 為必填。
- **`insert_watermark`／`insert_image_watermark`／`remove_watermark` 現在真的會寫入與移除浮水印**（#208）。三個工具過去回成功字串但零寫入（之後改成誠實的 `ToolNotImplemented`），現在會把對應的 VML `<w:pict>` shape 寫進每個 header part（`insert_watermark` 的文字浮水印；`insert_image_watermark` 的圖片浮水印，含 `word/media/`、header 自己的 image relationship、副檔名＋魔數雙重檢查、10MB 上限），`remove_watermark` 移除兩種浮水印並清掉圖片浮水印遺留的 relationship（文件本來沒有浮水印時回成功、不報錯）。**R2 修正兩處獨立審查發現**：(1)（CRITICAL）`list_headers`／`get_header`／`list_watermarks`／`get_watermark` 過去讀的是 session 開檔當下的磁碟位元組，同一個 session 內「插入後立刻查詢」（未存檔，或 `create_document` 建立的文件即使存檔後仍在同一 session）一律讀到插入前的舊內容，甚至永遠是「沒有浮水印」；現在改為每次呼叫時重新序列化目前的 typed model 再讀取。(2)（HIGH）`insert_image_watermark` → `remove_watermark` 反覆循環過去會在存出的 `.docx` 永久留下沒有任何 relationship 指向的媒體檔（見上一條的 R2 補強）；現在移除浮水印時，該媒體檔若已無任何 relationship 引用就一併刪除。
- **`list_watermarks`／`get_watermark` 補上 Word 圖片浮水印的 VML 指紋**（#209）。過去只認文字浮水印的 `PowerPlusWaterMarkObject`／`o:spt="136"`，Word 自己產生的圖片浮水印（`WordPictureWatermark`）兩個指紋都不中，讀回一律回「沒有浮水印」。
- **`insert_image_from_path` 新增 PDF 來源支援**（#16）。過去傳 `.pdf` 進去會直接報不支援的格式；現在原生 PDFKit／CoreGraphics 把指定頁（`page` 參數，1-based，預設第 1 頁）點陣化成 150dpi PNG 再嵌入，不呼叫任何外部 CLI；向量內嵌（OLE `<w:object>`）不在本次範圍內，需要保留向量可先用 `pdftocairo -emf` 轉 EMF 再插入。`page` 超出實際頁數或用在非 PDF 來源上會回 `invalidParameter`。**R2 修正**（獨立審查 F3）：加密（需要密碼）的 PDF 過去不會被任何檢查攔下——`PDFDocument(url:)` 對此不回傳 `nil`，而是回傳一個鎖定但非 nil 的物件，導致內嵌出一張尺寸錯誤（固定 612×792pt，與 PDF 實際頁面尺寸無關）且全白的圖片，卻回報成功。現在會先檢查是否鎖定，鎖定就明確拒絕並具名原因（受密碼保護），不再靜默產出錯誤內容。
- **`update_cell` 寫入沒有任何 run 的儲存格（常見的表單待填欄位）時，新 run 不再是空白 `rPr`**（#191）。ooxml-swift 的 `updateCell` 對「已有 run」與「完全沒有 run」是兩條路徑：前者沿用既有 run 的 `rPr`（正確，未改動），後者建立一個沒有任何格式宣告的新 run——渲染時落到 `docDefaults`，跟表單其餘內容宣告的字型（實測案例：890 處 `eastAsia="標楷體"` vs docDefaults 新細明體）不一致，且文字層比對看不出差異。ooxml-swift 本身不在本次修改範圍內；che-word-mcp 在呼叫 `updateCell` 前先判斷目標儲存格是否真的沒有任何 run，若是，寫入後依序找：(1) 同一列其他儲存格中，帶有宣告字型（`rFonts` 任一軸或 `fontName`）的第一個非空 run；(2) 找不到就取文件內（含巢狀表格）所有非空 run 裡最常見的宣告字型。兩者都找不到（文件完全沒有任何字型宣告）則維持原本行為，不憑空捏造字型。**R2 修正（獨立審查 CRITICAL）**：初版實作把 donor run 的**整個** `RunProperties` 都複製過去，粗體／顏色／底線／highlight 等會一併帶進新內容——官方表單的「*必填」這類提示語常見就是粗體紅字，一旦它是同列唯一帶字型宣告的 run，填入的答案就會靜默變成粗體紅字。現在只複製字型相關欄位（`rFonts` 四軸、`fontName`、`fontSize`、`lang`），其餘全部維持預設；頂層與巢狀表格（#188）兩條路徑共用同一個函式，一併修正。
- **`replace_text`／`replace_text_batch` 跨 run 的 match 不再無條件把格式合併成第一個 run 的樣子**（#190）。實際案例：表單的勾選列常是「符號 run（宣告 `ascii`／`hAnsi`／`cs`）＋標籤 run（宣告 `eastAsia="標楷體"`）」兩個 run，替換 `□免除審查`→`■免除審查` 這種橫跨兩個 run 的 match 時，ooxml-swift 的 `TextReplacementEngine`（依賴套件，本次未修改）會把整段取代文字塞進第一個 run、把其餘 run 清空，導致「免除審查」四字從標楷體變成符號 run 宣告的字型（或 docDefaults）——文字層比對完全看不出來。che-word-mcp 在呼叫 `doc.replaceText` 前後加一層修復：find／replace 字元數相等（勾選符號互換這類單字元置換必然等長）、且該段落內只有這一個跨 run 且格式不同的 match、且被吃掉的中間 run 都是可安全移除的一般文字 run 時，會把取代後的文字依照原本各 run 的字數比例拆回去，讓每個字元保留原本所屬 run 的格式；不滿足這些條件（字數不等長、regex、同段落內有一個以上這種 match、中間夾了帶特殊酬載的 run）則維持舊的合併行為，但回傳字串會附上 WARNING 說明合併發生、請自行檢查外觀。
- **`search_text`／`replace_text`／`replace_text_batch` 對「查詢字串含真實存在於原始 XML、但解析後遺失的純空白」不再一律 0 命中**（#187）。實測確認：ooxml-swift 依賴的 Foundation `XMLDocument` 會把純空白 `<w:t>` 文字節點的內容清空，官方表單常見的 `否 □是` 這類文字，其中間的空白因此從解析後的文字模型消失，逐字比對（從原始 XML／pandoc／python-docx 擷取出來的查詢字串）因而找不到、去空格才找得到，兩者無法區分「這段文字不存在」與「空白被吃掉了」。ooxml-swift 本身不在本次修改範圍內。che-word-mcp 加一層備援：逐字比對 0 命中、且查詢字串含空白字元時，自動改用去除空白後的比對再試一次；`search_text` 命中時標註「(normalized match ...)」並回報對應到（已遺失空白的）原文位置；`replace_text`／`replace_text_batch` 命中時回傳訊息附 NOTE，且 **replace 的內容一律照字面寫入**（不受正規化影響）——取代文字是直接寫進 typed model、不會重新經過同一條會遺失空白的解析路徑，因此呼叫端在 `replace` 裡給的空白會正確保留在存檔後的文件裡，即使原文那段空白已經在解析時遺失。既有的逐字命中（多數情況）完全走原本程式碼，不受影響。**R2 修正（獨立審查 MEDIUM）**：初版的 `search_text` 備援把查詢字串**與**段落文字兩邊都去空白再比對，導致「文件空白其實完好、呼叫端只是打錯空白數量」也會被標成 `(normalized match)`，且與 `replace_text`（只對 `find` 去空白、比對未去空白的段落文字）語意不一致——同一個查詢可能 search 說找到、replace 說找不到。現在兩者統一只對查詢／`find` 去空白，比對對象都是段落**未經處理**的解析後文字，`(normalized match)` 只在文件解析後的文字在查詢期待有空白之處完全沒有空白時才會出現，訊息措辭也改成明確描述這個情況。
- **巢狀表格（儲存格內再放一個 `<w:tbl>`）不再對 `get_tables`／`update_cell`／`search_text` 不可見或座標錯置**（#188）。官方表單常見「表格 cell 內再放一個小表格」承載子檢核清單（例如「是否涉及以下弱勢族群」的巢狀勾選列）；`WordDocument.getTables()`（ooxml-swift，未修改）只列舉 `body.children` 的頂層 `.table`，`TableCell.nestedTables` 完全不在列，`update_cell` 的 `table_index`／`row`／`col` 也構不到巢狀表格的任何儲存格，`search_text` 更是完全不走訪 `cell.nestedTables`——巢狀內容對這三個工具等同不存在。che-word-mcp 在自己端補上：`get_tables` 在巢狀表格所在的列下方，用「Nested table at Table N, row R, col C > nested table K」標示遞迴列出其內容（支援多層嵌套）；`search_text` 同樣遞迴走訪並回報同樣格式的座標；`update_cell` 新增選填的 `nested_table_index`／`nested_row`／`nested_col` 三個參數（需一併提供），定址巢狀表格內的儲存格並套用與頂層儲存格相同的寫入與格式繼承邏輯（含 #191 的格式備援）。目前只支援一層巢狀定址（覆蓋所有已知的真實案例）；更深層嵌套的**尋找**（`get_tables`／`search_text`）已支援，**寫入**（`update_cell`）標記為 DEFERRED——真的遇到需要時可用同樣模式擴充 `nested_table_index` 為路徑陣列。**R2 修正（獨立審查 LOW）**：`nested_table_index`/`nested_row`/`nested_col` 定址到的儲存格若自己又內含更深一層巢狀表格，現在會明確拒絕並說明只支援一層巢狀，不會再靜默把文字寫進去、留下使用者看不見的未定址內容。

  兩層以上巢狀表格的文件在編輯外層儲存格後存檔會讓行程當掉的問題，已隨 ooxml-swift 3.16.2 一併修正（見下一條）。`update_cell` 的巢狀定址目前只支援一層：定址到的巢狀儲存格自己又含更深一層表格時會明確拒絕（見上）。

- **兩層以上巢狀表格的文件，編輯外層儲存格後存檔不再讓行程當掉**（PsychQuant/ooxml-swift#195）。對一份兩層巢狀表格文件的最外層儲存格呼叫 `update_cell` 再 `save_document`，debug build 會因 stack 溢位（SIGBUS）結束整個行程，同一行程裡其他文件尚未存檔的修改一起遺失。根因在 ooxml-swift 的表格序列化：存檔跑在 Swift concurrency 的工作執行緒上（stack 約 512 KB），而序列化路徑的 frame 過大，三層遞迴就耗盡。ooxml-swift 3.16.2 縮小了這條路徑的 frame，本版把相依升到 3.16.2，並新增在同類執行緒上重現此情境的回歸測試（修正前整個測試行程以 signal 10 結束）。實測 release build 在五層（讀取端上限）以內修正前後都能存檔。

### Testing

- **`estimate_paragraph_for_page` 補上三個測試缺口**（#144）：Session Mode（`doc_id` via `open_document`）的專屬 smoke test（過去只有 #234 的邊界測試附帶用過一次，只檢查「沒有 error」，沒斷言回應形狀）；`page` 剛好等於估計總頁數 +1 的精確邊界（跟既有的「超大 `page`／`Int.max`」邊界測試不同一個量級）；`empty_document` 路徑（過去零覆蓋，grep 全 repo 確認過）。表格／圖片／混合論文版面的 real-shape fixture 已由 `Issue142EstimateParagraphForPageStructuralWeightsTests` 涵蓋，不重複新增。
- **`estimate_paragraph_for_page` 補上真正合成 `<m:oMathPara>` rawXML 的 display-equation fixture**（#159）。#142（PR #158）的 `testEstimateParagraphForPageMixedThesisLayout` 只斷言 `display_equations >= 0`，沒有任何 fixture 真的觸發過這條路徑——heuristic 本身（`classifyParagraph()` 比對 `unrecognizedChildren` 的 `<m:oMathPara` 子字串＋所有 run 皆空文字）在程式碼審查時已確認正確，這次補的是端到端覆蓋：手動建構帶 `UnrecognizedChild(name: "oMathPara", rawXML: "<m:oMathPara ...>...")` 的段落，寫入再讀回實際 `.docx`（驗證寫入／讀回的 round-trip 也保留這個 direct-child 標記），斷言 `structural_breakdown.display_equations == 1`。
- **新增 `Issue199ListImagesBodyReferenceTests`／`Issue233FloatingImageRelativeToTests`／`Issue16PDFImageInsertionTests`／`Issue209ImageWatermarkFingerprintTests`，`WatermarkToolsHonestFailureTests` 改寫成正向案例**，涵蓋 session／Direct Mode 孤兒圖片偵測、header-only 圖片列舉、浮動圖片相對參照點寫入、PDF 分頁點陣化與邊界拒絕、Word 真實圖片浮水印 fixture 的讀側辨識、文字／圖片浮水印寫入與移除（含取代而非疊加、移除後不留孤兒 relationship）等端到端行為。
- **R2（獨立審查後）`WatermarkToolsHonestFailureTests` 補上六案例、`Issue16PDFImageInsertionTests` 補上兩案例**：同一 session 內插入文字浮水印後不存檔立刻查詢、`create_document` 建立並存檔後在同一 session（不重開檔）查詢、移除浮水印後立刻查詢、`get_header` 的 `xml` 欄位反映同一 session 的插入；三輪 `insert_image_watermark` → `remove_watermark` 循環後存出的 `.docx` 沒有殘留媒體檔、手造殘留檔案確認 `list_images` 的偵測機制本身；`PDFImageRasterizer` 與 `insert_image_from_path` 對加密 PDF 一律拒絕（加密 fixture 以原生 `CGContext` 的 `kCGPDFContextUserPassword` 建構，不依賴外部工具）。

### Documentation

- **新增 `docs/estimate-paragraph-for-page.md`**，並從 README 與工具的 schema `description` 連過去（#146、#147）。內容包含 `chars_per_page` 預設推導公式（含 US Letter／A4 的實測值）、confidence 分級表、`assumed_chars_per_page` 欄位命名取捨的說明（決定不改名，改用既有 `layout_basis` 欄位區分來源）、結構權重常數表、以及**誠實標記的已知限制**——目前沒有拿真實 document／paper `.docx` 做過校準測量，「±N 段落準確度」這類數字目前不存在，不應該被當作已驗證的事實。另外記錄 Option A（本工具，伺服器端算好估計值）vs Option B（caller 自算用的 raw per-paragraph char breakdown 工具）的設計取捨：Option B **本次未實作**——需要獨立的 schema／權重揭露／測試設計，值得另開 issue 評估，不在這波修正範圍內。**R2 修正**（獨立審查 F2）：A4 的 `default_chars_per_page` 原寫成 1178，用真實 binary 重新量測（`set_page_size size:"a4"` → `estimate_paragraph_for_page`）與手算（`usable_width=9026`／`usable_height=13958`／`41×29`）皆為 **1189**，已修正並補上完整推導欄位（US Letter／A4 的 usable_width／usable_height／chars_per_line／lines_per_page 逐項列出，不再只給最終數字）。

### 升級注意

- `estimate_paragraph_for_page` 回應新增 `confidence_reason` 欄位（字串），只解析既有欄位的呼叫端不受影響；但若呼叫端曾經依賴「caller 提供 `chars_per_page` 時 `confidence` 是 `"low"`」這個（錯誤的）行為，本版起會拿到 `"high"`。
- `estimate_paragraph_for_page` 對 0 段落的文件，過去回報成功（`isError` 未設、body 是帶 `"error": "empty_document"` 欄位的 JSON），本版起改為 `isError: true` 且 body 是純文字 `Error: estimate_paragraph_for_page: document has no paragraphs to estimate against (empty_document)`——只檢查 `isError` 的呼叫端過去會誤判為成功，現在會正確拿到失敗；改成解析 JSON 找 `error` key 的呼叫端需要改成看 `isError`／錯誤文字。
- `insert_tab_stop`／`clear_tab_stops`／`set_outline_level` 的 `paragraph_index` 邊界檢查，從 `get_paragraphs` readback family（含遞迴 block-level SDT）改為與實際寫入一致的 top-level paragraph ordinal（同 #139 的既有慣例）。這三個工具修正前是完全無效的 stub，任何 `paragraph_index` 都會回報成功但什麼也不寫；某個過去落在「readback 合法但 top-level 不合法」區間的索引，過去會回報成功（因為整個 handler 本來就不做事），本版起會明確回 `isError: true`（`WordError.invalidIndex`）。依賴這三個工具過去「任何索引都成功」這個（本來就沒有任何效果的）行為的呼叫端，需要改成只傳 top-level 段落序號。
- JSON-RPC batch（頂層陣列、一次送多個請求）內只要有任何一個請求超過深度上限，**整批都不會執行**——即使批次裡其他請求原本完全合法、之前的版本會讓它們照常執行並拿到真正的結果，現在也一律得到「整批因某個元素超過深度上限而未執行」的錯誤，需要移除超標的元素後重新整批送出。這是為了讓回應形狀穩定可預期（每個帶 `id` 的請求，不論成敗，都在單一一則回應陣列裡拿到明確答案，不會有請求「查無此 id」）所做的取捨；沒有任何請求超標的 batch 不受影響，行為與過去相同。**MCP 2025-06-18 起的協定已移除 JSON-RPC batch**，照新版協定運作的 client 不會送出 batch，不受此變更影響；受影響的只有沿用舊版協定、而且真的會送出 batch 的 client。
- 含表格或 block-level SDT 的文件裡，`insert_if_field`／`insert_calculation_field`／`insert_date_field`／`insert_page_field`／`insert_merge_field`／`insert_sequence_field`／`insert_content_control`／`insert_column_break` 若曾經對超出頂層段落範圍的 `paragraph_index` 呼叫（過去靜默附加段落或插到錯誤位置並回報成功），本版起會改為 `isError: true`；依賴舊行為（附加到文件末尾）的呼叫端需要改傳有效範圍內的 `paragraph_index`。
- 曾經對一則回覆（reply）的 comment id 呼叫 `resolve_comment` 或把它放進 `bulk_resolve_comments` 的 `comment_ids`（過去會靜默把該回覆標記為已解決），本版起 `resolve_comment` 回 `isError: true`，`bulk_resolve_comments` 把該筆計入 `failed`（`error: is_reply`）而不計入 `resolved`；依賴舊行為的呼叫端需要改成對討論串的根留言呼叫。
- 曾經對 `insert_floating_image` 的 `wrap_type`、`compare_documents` 的 `mode`、`export_revision_summary_markdown` 的 `group_by`、`compare_documents_markdown` 的 `diff_format`、`export_comment_threads_markdown` 的 `format`、`wrap_caption_seq` 的 `format`／`scope` 傳型別錯誤或不在合法值清單內的值（過去會靜默套用預設值並回報成功），本版起一律回 `isError: true`；依賴舊行為（送錯值仍拿到預設值的結果）的呼叫端需要改傳合法值。
- 曾經對 `replace_text_batch` 的 `replacements[].scope` 傳型別錯誤或不在合法值清單內的值（過去會靜默套用 body 範圍），本版起該筆項目改列入回應的失敗清單（不影響批次中其他項目、呼叫本身仍不設 `isError`）；依賴舊行為的呼叫端該筆項目需要改傳合法值。
- `add_comment_reply`／`reply_to_comment` 的 schema 不再宣告頂層 `oneOf`（`comment_id`／`parent_comment_id` 擇一必填）；執行期行為不變（未提供任一別名仍會回 `isError` 並指名 `comment_id`），但依賴 schema 層 `oneOf` 提示（例如某些 client 會在送出呼叫前先用 schema 驗證參數）的呼叫端，這道提示現在只在實際呼叫後才會出現。
- `list_images` 每列輸出多了 `part:`／`referenced:` 欄位，標題列從「Found N image(s):」改成「Found N image(s) — K referenced, M orphan (...):」；只解析既有 `id:`／`file:`／`size:` 欄位或用整行文字比對的呼叫端會不匹配。無圖文件仍回「No images in document」逐位元組不變。
- `get_document_info` 新增 `- Images:` 一行，只解析既有四行（Paragraphs／Characters／Words／Tables）的呼叫端不受影響。
- `insert_floating_image` 的 schema `required` 從 `base64`／`file_name` 改成 `path`；過去完全照 schema 呼叫的呼叫端一律失敗（缺 `path`），現在改為成功。`base64`／`file_name` 兩個從未被讀取過的參數已從 schema 移除。
- `insert_watermark`／`insert_image_watermark`／`remove_watermark` 不再拋出 `ToolNotImplemented`；過去依賴這三個工具回 isError 的呼叫端（例如判斷「浮水印功能尚未支援」的分支）本版起會改為真的寫入或移除。
- `list_images`／`get_document_info` 在 `word/media/` 有殘留檔案時會多出一段 `⚠ Unreferenced media file(s)` 警告／`; N unreferenced media file(s)` 附註；只比對既有欄位或整段文字的呼叫端在遇到殘留檔案的套件時會不匹配（沒有殘留檔案時輸出不變）。

## [4.6.0] - 2026-09-27

> 幾個過去回報成功或靜默處理的呼叫改為回 `isError`，comment 相關工具的 JSON 輸出形狀改變，`update_cell` 對多段落儲存格的行為改變（見文末「升級注意」）。依本專案先例 bump minor。

### Fixed

- **`insert_equation` 傳 `{components: {...}, latex: null}`（或反過來）不再被誤判成「兩個都給了」；`components`／`latex` 型別錯誤時一律明確報錯，不再落到另一個參數或「兩者都沒給」**（#122、#125）。過去的衝突檢查只看兩個欄位有沒有這個 key，JSON 的 `null` 也算「有給」——會把每個 schema 欄位都序列化出來、缺的填 `null` 的 client，錯誤地擋下來，回「請只給 components 或 latex 其中一個」，但呼叫端其實只給了一個。現在的規則分兩層：(1) **是否提供**＝該欄位存在且不是 JSON `null`（明確 `null` 視同沒給，會改用另一個真正給了值的欄位；兩者都是 `null`（或都沒給）時，回原本的「兩者都要有一個」錯誤，不是衝突錯誤）；(2) **已提供但型別不對**（`components` 不是物件、`latex` 不是字串）→ 一律明確報錯，指名參數並附上收到的值，**絕不會**被當成沒給、也絕不會落到另一個參數或預設路徑靜默使用。真的同時提供兩個非 null 值時（不論型別對不對），仍然回衝突錯誤，訊息附上實際收到的值（見下）。
- **`insert_equation` 的 `components`＋`latex` 衝突錯誤、型別錯誤、`display_mode` 型別錯誤，現在會附上實際收到的值**（#129）。過去這些錯誤只講「不能兩個都給」「必須是物件／字串」或「必須是布林值」，沒有回顯呼叫端到底送了什麼；agent 想自我修正時只能猜。現在錯誤訊息會加上「received ...」，附上收到的值（字串會截斷到 80 字元，避免超長值把錯誤訊息灌爆）。
- **`insert_text` 在含 block-level SDT 的文件裡不再把 SDT 內段落的文字寫進不相關的頂層段落**（#140）。過去 `paragraph_index` 的邊界檢查用 `get_paragraphs()`（readback family，會遞迴 SDT 內段落），但實際插入是 `updateParagraph(at:)`（只認 top-level `.paragraph`），兩者對不上時，讀到的「目前文字」來自 SDT 內段落、寫回去的目標卻是某個 top-level 段落——回報成功，但該 top-level 段落原本的文字被整段覆蓋成「SDT 內文字＋新插入的文字」，SDT 內段落本身反而沒被動到。現在邊界檢查與讀取「目前文字」都改用跟 `updateParagraph` 一致的 top-level 段落清單；`paragraph_index` 落在 SDT 之後、只在 readback 數得到的範圍內時，改為明確拒絕。
- **`set_paragraph_border`／`set_paragraph_shading`／`set_character_spacing`／`set_text_effect` 對含 block-level SDT 的文件不再靠「剛好落在同一格」蒙對目標，`paragraph_index` 落在 SDT 之後、超出 top-level 段落數時不再靜默無作用卻回報成功**（#139）。這四個工具在 ooxml-swift 內部的邊界檢查用 `getParagraphs().count`（readback family，遞迴 SDT），但緊接著的套用迴圈只認 top-level `.paragraph`（跳過 `.contentControl` 時完全不遞增自己的計數器）；che-word-mcp 不能改 ooxml-swift 原始碼，所以在呼叫進函式庫之前，這一側先用跟套用迴圈同一套計數模型（只算 top-level `.paragraph`）擋一次，超出就明確拒絕。
- **五個數值參數依實際寫入的 OOXML 屬性型別補上範圍驗證，超出範圍回 `invalidParameter` 並指名參數**（#235）：`set_image_style` 的 `border_width`（`<a:ln w>`，`ST_LineWidth`，0–20,116,800 EMU）；`set_character_spacing` 的 `spacing`／`position`（`ST_SignedTwipsMeasure`／`ST_SignedHpsMeasure`，Word 只讀 32 位元整數）與 `kern`（`ST_HpsMeasure`，無號，不接受負值）；`insert_floating_image` 的 `width`／`height`（`<wp:extent cx/cy>`，`ST_PositiveCoordinate`，1–27,273,042,316,900 EMU——**同時修正 schema 文字寫錯單位的既有問題**：先前寫「像素」，但 handler 從未做像素換算，數字直接寫進 EMU 屬性，照 schema 字面傳像素值會產生近乎看不見的圖片，曾經這樣呼叫且數值超出新上限的呼叫本版起會被拒絕，而不是再產出那種看不見的圖片）；`insert_cross_reference`／`set_text_direction` 的 `paragraph_index`（先前完全沒有邊界檢查，`Int.max` 直接回報成功，兩個工具本身仍是 stub，只補了邊界檢查）。
- **`set_character_spacing` 的 `position`／`kern` 補進 schema**（#235 附帶發現）。這兩個參數 handler 原本就會讀取，但 `tools/list` 的 `properties` 從未列出，呼叫端看不到、也拿不到型別說明。
- **`link_section_header_to_previous` 的 `section_index` 補上上界檢查**（獨立審查 R2 發現）。先前只檢查下界（`>= 1`），跟同樣是 stub、同樣掛著索引型參數的 `insert_cross_reference`／`set_text_direction` 處理不一致——那兩個工具已經會拒絕 `Int.max`，這個沒有。現在的上界綁在 `doc.getAllSections().count`（目前的單一 section 模型下永遠是 1），超出就回 `invalidParameter`；唯一合法值 `section_index: 1` 不受影響。
- **`list_comments`／`find_unresolved_comments`／`find_inline_math_gaps` 加上輸出筆數上限，不再靜默截斷**（#131）。三個工具原本沒有任何筆數上限：文件裡有幾百則註解，或掃描出上萬筆疑似遺失符號的 gap，就會回傳等比例大小的單次 JSON。現在都加上 `limit`（`list_comments`／`find_unresolved_comments` 預設 200、上限 2000；`find_inline_math_gaps` 預設 500、上限 5000）與 `offset` 兩個選用參數，JSON 輸出改包成 `{"total", "offset", "returned", "truncated", "comments"/"gaps": [...]}`，明講總筆數與本次回傳範圍，不再讓呼叫端自己猜有沒有被截斷。`limit` 傳 0 或負數會直接回錯誤。每筆 `flattened_text` 另加 `summarize`（預設 `false`，維持完整文字），依既有的截斷政策（#178）超過 5000 字才省略成頭尾各 30 字。
- **`bulk_resolve_comments` 對重複 ID 不再重複計數，一次呼叫也加上筆數上限**（#132）。`comment_ids: [5, 5, 5]` 過去會回 `{"resolved":3}`，實際上只解決了一則註解；現在去重後只算一次。上限是對**去重後**的不重複 ID 數量檢查（最多 1000 筆）：帶 1001 個不同的 ID 會整次回 `isError`，但帶 1001 個重複的同一個 ID（去重後只有 1 筆）仍會成功。另外，`comment_ids` 陣列本身（含重複與型別錯的元素）最多 100,000 個元素，超過就整次拒絕，避免一個超長陣列產生同樣超長的失敗清單。查找方式也從線性掃描改成雜湊表，大文件加大量 ID 的呼叫不再卡住。
- **`add_comment_reply`／`reply_to_comment` 現在都接受 `comment_id` 與 `parent_comment_id` 兩個別名，且至少要給一個**（#133）。過去兩邊 schema 不對稱：`add_comment_reply` 只列 `comment_id`、`reply_to_comment` 只列 `parent_comment_id`，實際上 handler 兩個別名都收；現在兩邊 schema 都列出兩個別名，並要求至少提供其中一個，嚴格驗證 schema 的呼叫端才不會被擋在門外。
- **批次解決或回覆註解後，Word 有機會忽略剛寫入的已解決／回覆狀態的問題已修正**（#134）。文件原本沒有任何已解決或回覆過的註解時，第一次呼叫 `bulk_resolve_comments`／`add_comment_reply`／`resolve_comment` 會寫出 `word/commentsExtended.xml`，但沒有同步在 `[Content_Types].xml`／`word/_rels/document.xml.rels` 宣告這個部件——Word 開啟文件時會忽略沒被宣告的部件，剛標記的已解決／回覆狀態因此可能不會顯示。現在三個工具都會在文件第一次出現已解決／回覆狀態時，同步宣告這兩處。
- **`list_comments`／`find_unresolved_comments` 統一了回覆（reply）的顯示規則，並補上 `parent_id` 欄位**（#135）。過去 `list_comments` 在 `include_context: true` 時會連 reply 一起列出（reply 的 anchor 相關欄位全部是 `null`，卻沒有任何欄位說明「這是一則 reply」），`find_unresolved_comments` 則一律排除 reply——兩個工具行為不一致。現在兩者預設都只列 thread root，加上 `include_replies: true` 才會列出 reply；每筆註解（不論是不是 reply）都多一個 `parent_id` 欄位，thread root 固定是 `null`。
- **`add_comment_reply`／`reply_to_comment` 拒絕「回覆一則回覆」與「把一則回覆標記為已解決」**（#137）。Word 的註解討論串只有一層：一則回覆不能再有自己的回覆，`commentsExtended.xml` 也只能記錄一個直接上層。過去這兩個工具沒檢查，允許對一則 reply 呼叫，寫入的巢狀關係存進文件後 Word 的顯示會跟實際請求不一致。現在對 reply 呼叫這兩個工具（無論是否帶 `resolve: true`）一律回 `isError`，並具名說明要回覆／解決的是 thread root，不是這則 reply。

- **`update_cell` 對多段落儲存格不再刪掉第一段以外的段落**（PsychQuant/ooxml-swift#182）。過去儲存格有多個段落時，`update_cell` 只留下被改寫的那一段，其餘段落靜默消失；本版依賴升到 ooxml-swift 3.15.0，改為只替換第一段的文字、其餘段落保留，工具說明也寫明這個語意，要改其他段落請用 `update_cell_paragraph`。同版的 ooxml-swift 另修掉多項 typed 重寫時遺失格式的問題（未建模的文字格式、屬性值中的換行、段落框線的 theme 色、巢狀表格多出空段落等），這些修正對所有會存檔的工具都生效。

### Testing

- **`Issue97ParagraphIndexConventionTests` 的 fixture 擴充為 5 個 body child，mega-test 拆成具名 per-family test**（#141）。舊 fixture `[paragraph, table, blockSDT, paragraph]`（4 個）在「索引 1」處無法區分 `body.children` 插入索引與 top-level paragraph ordinal——兩者剛好指到同一段。新 fixture `[paragraph0, table, paragraph2, blockSDT(paragraph_inSDT), paragraph4]`（5 個）讓 inline-mode `insert_equation`（top-level ordinal 1 → `paragraph2`）與 `insert_paragraph`（`body.children` 索引 1 → 插在 table 前）在同一個索引值上給出可驗證的不同結果。原本一個方法涵蓋三個 family＋三個 doc/schema substring 斷言的 mega-test，拆成六個具名方法（`testInsertParagraphAtIndex1UsesBodyChildrenIndex`、`testInsertEquationDisplayModeUsesBodyChildrenIndex`、`testInsertEquationInlineModeUsesTopLevelParagraphOrdinal`、`testSetParagraphBorderRejectsIndexPastTopLevelCount`、`testSetParagraphBorderAppliesToTopLevelOrdinalNotSDTInner`、`testGetParagraphsRecursesIntoSDTButSkipsTables`），並補上 #139 修完後 `set_paragraph_border` 的兩個案例（超出 top-level 範圍的拒絕、命中正確目標而非誤中 SDT 內段落）。原本的快照測試重新命名為 `testPinCurrentBehaviorPendingConventionPick`，並加上文件註解：等 PsychQuant/ooxml-swift#10 選定跨工具的統一慣例、程式碼因此改變行為時，這個測試理應開始失敗——那時要改的是測試本身去反映新慣例，不是把它當回歸修回舊行為。

### Documentation

- **`paragraph_index` schema 說明補完 18 處殘留的「段落索引（從 0 開始）」，`docs/paragraph-index-conventions.md` 的 Tool Inventory 補上 field-code／content-control 家族與四個 stub 工具**（#138）。#113 導入 index-family 文件時已修掉大部分舊有的模糊說明，這次補完剩下的 18 處：`insert_if_field`／`insert_calculation_field`／`insert_date_field`／`insert_page_field`／`insert_merge_field`／`insert_sequence_field`／`insert_content_control` 標為 top-level paragraph ordinal（並註記函式庫本身在超出 top-level 範圍但仍在 readback 範圍內時，會靜默改成附加新段落到文件末尾，不會報錯——已知殘留缺口，本次只記錄不修）；`insert_symbol`／`insert_drop_cap`／`insert_horizontal_line`／`set_widow_orphan`／`set_keep_with_next`／`set_keep_lines`／`set_page_break_before` 標為 top-level paragraph ordinal（bounds-check 與 mutation 用同一份 top-level 清單，內部一致，沒有 cross-family 落差）；`insert_column_break` 標為 get_paragraphs readback index（bounds-check 用 readback，但插入位置是該 readback index 之後的 body.children 位置，混合家族，超出 #139／#140 範圍只記錄）；`insert_tab_stop`／`clear_tab_stops`／`set_outline_level` 標為 get_paragraphs readback index，並記錄這三個工具其實是 stub——`paragraph_index` 會驗證，但描述的變更（`<w:tabs>`／`<w:outlineLvl>`）從未真正寫進文件（同一形狀的 stub 另見 `set_page_borders`／`set_row_height`／`set_cell_width`／`insert_cross_reference`，一併記在文件內，disclosure 修正列為後續追蹤；`set_columns` 是不同形狀，見 R2 更正，另追蹤於 #245）。新增 grep 守門測試 `testSchemaDescriptionsHaveNoVagueParaIndex`，擋住未來新工具再度只寫「段落索引（從 0 開始）」不指名家族。
- **`insert_equation` 的 `paragraph_index` schema 補上兩處說明**（#123、#128）。(1) inline 模式（`display_mode=false`）的上界是**不含**既有段落數（必須指向既存段落，沒有 append-at-end 語意），跟 display 模式（`display_mode=true`）**含**上界（`idx == body.children.count` 視為附加到結尾）不對稱——過去這個不對稱只存在於程式行為，schema 沒寫。(2) 舊措辭「若搭配其他 anchor 則 anchor 衝突會回錯」暗示 `paragraph_index` 自己不是 anchor，但 anchor 白名單其實把它算作 anchor 之一；現在明講 `paragraph_index` 本身是索引型 anchor，並列出會跟它衝突的四個 anchor 名稱（`after_text`／`before_text`／`after_image_id`／`into_table_cell`）。純文件澄清，行為不變。

### 升級注意

- `update_cell` 對多段落儲存格：過去只剩一段，本版起其餘段落保留。若你的流程依賴「呼叫 `update_cell` 就把整格換成一段文字」，現在需要先用 `update_cell_paragraph` 或刪除段落的工具清掉其餘段落。
- `insert_equation` 同時給 `components` 與 `latex`、其中一個型別不對時（例如 `components` 給了陣列、`latex` 給了合法字串），過去會**靜默丟棄型別錯的那一邊、用另一邊的值成功插入**（不報任何錯誤，呼叫端可能以為送出的 `components`生效了，其實根本沒被使用）；現在一律回衝突錯誤（「pass either 'components' OR 'latex', not both」），不會再靜默丟棄任一邊、也不會再回報成功。只有其中一邊是合法值、另一邊完全沒給（或給的是 JSON `null`）的呼叫不受影響。
- `list_comments`（`include_context: true` 時）／`find_unresolved_comments`／`find_inline_math_gaps` 的 JSON 輸出，本版起一律包成 `{"total", "offset", "returned", "truncated", "comments"/"gaps": [...]}`，不再是裸陣列。
- 純文字模式的 `list_comments`（`include_context` 省略或為 `false`）：一旦 `offset`／`limit` 造成只顯示部分結果，標頭本身會從 `"Comments (N):"` 變成 `"Comments (total N, showing A-B):"`，並在最後多一行「還有幾筆沒顯示」的提示；`offset` 超過總筆數時改印一行明講「offset 超出範圍、共 N 筆、本次 0 筆」，不會再印出容易誤讀成「有結果」的 `showing 0-N`。未觸發分頁的一般呼叫，文字內容不變。
- `list_comments`／`find_unresolved_comments`（JSON 模式）預設不再列出 reply（回覆），需傳 `include_replies: true` 才會列出；`list_comments` 過去在 `include_context: true` 時會連 reply 一起列出，本版起預設排除。
- `bulk_resolve_comments` 的 `comment_ids` 去重後超過 1000 筆不重複 ID 時，本版起整次呼叫回 `isError`；過去沒有上限，會全部處理。
- `add_comment_reply`／`reply_to_comment` 對「已經是 reply 的 comment_id」呼叫，本版起一律回 `isError`（不論是否帶 `resolve: true`）；過去會成功寫入巢狀 reply。

## [4.5.0] - 2026-09-27

> 幾個過去回報成功、實際上什麼都沒做或做錯的呼叫，本版起回 `isError: true`（見文末「升級注意」）；其餘呼叫行為不變。依 4.4.0 的先例 bump minor。

### Fixed

- **任何工具呼叫只要帶一個巢狀很深的 JSON 引數，就會讓整個 server 行程當掉——現在改回錯誤，不再當掉**（#116）。當機發生在 swift-sdk 解碼 JSON-RPC 訊息的階段，早於任何工具的處理，所以跟呼叫哪個工具無關。現在每則訊息在解碼之前，先用不遞迴、不建樹的方式掃描巢狀深度；深度以整則訊息的原始括號層數計算（含 JSON-RPC 外層與 `params`），超過 64 層就直接回 JSON-RPC 錯誤（`code: -32600`），訊息不交給解碼器，行程與其他 session 都不受影響。`insert_equation` 的 `components` 公式樹另有自己的上限，改為 24 層：這樣過深的公式樹會拿到指名 `components` 的具體錯誤，而不是被 transport 層的通用錯誤先擋下。
  **已知限制**：JSON-RPC batch（一則訊息內含多個請求的陣列）裡只要有一個請求超過深度，整則 batch 會被當成一個單位拒絕，只回一個 `id` 為 `null` 的錯誤物件，同批其他請求得不到回應（追蹤於 #242）。MCP 2025-06-18 起的協定已移除 JSON-RPC batch，照新版協定運作的 client 不受影響。
- **用 `update_cell` 改一格之後存檔，表格其他地方的格式不再被靜默改掉**（#185、#224）。只要文件裡有任何一次編輯，存檔時就會依內部模型重寫整份 `document.xml`；模型讀不進來的格式因此從**所有**表格一起消失，不只是被編輯的那一格——沒編輯就存檔則一切正常，這正是難以察覺的原因。修掉的三處：垂直合併的續格（Word 寫成不帶 `w:val` 的 `<w:vMerge/>`）不再被剝掉，合併不會斷開；`update_cell` 填寫一個原本沒有文字的段落時，保留該段落自己的對齊、行距等段落格式（官方表單的待填欄位常是這種段落）；表格列的水平對齊（`<w:trPr><w:jc>`）不再遺失，原本沒寫高度規則的列也不再被加上 `w:hRule="auto"`。修正在 ooxml-swift 3.14.0，本版升級該依賴。已知限制：儲存格內有多個段落時，`update_cell` 仍只保留第一段（追蹤於 PsychQuant/ooxml-swift#182）；來源若以明確的 `w:val="continue"` 寫續格，存檔後會改成等義的 `<w:vMerge/>`，檔案位元組會變。
- **`estimate_paragraph_for_page` 對讀進來的頁面尺寸／邊界做範圍檢查，不再因為文件本身帶著超界值而當掉**（#237）。這個工具是唯讀的,但它讀的頁面尺寸與邊界是文件本身帶的欄位,不是這次呼叫的參數——`set_page_margins`／`set_page_size` 在輸入端做的範圍驗證(見 4.4.0 的 #234)擋不到這條路徑。一份手動編輯過(或損毀)的 .docx 若帶著超出範圍的頁面尺寸或邊界,呼叫這個工具就會讓 server 當掉,即使呼叫本身只是要讀資訊。現在會先驗證這些欄位,超出範圍就回報 `Error: Invalid parameter 'pageSize.width': ...` 之類的錯誤,不再當掉;一般文件(含各種內建紙張大小)的估算結果不受影響。
- **Direct Mode（`source_path`）唯讀工具呼叫完畢後不再洩漏一個解壓暫存目錄**（#221）。用 `source_path` 而不開 session 呼叫任何唯讀工具(如 `list_images`、`get_document_info`)時,過去每次呼叫都會在系統暫存目錄留下一份完整解壓的文件內容,直到 server 行程結束才釋放;對同一份大檔重複呼叫會持續佔用磁碟。現在每次呼叫結束就釋放,不再累積。同一根因的姊妹洩漏：`revert_to_disk`／`reload_from_disk`／`recover_from_autosave` 三個工具重新讀取文件、覆蓋當前 session 內容時，被取代的那一份也從未釋放（即使之後正常呼叫 `close_document` 也碰不到，因為它早已跟 session 失去關聯）；連同另外三個唯讀讀取路徑（`splice_omath_from_source`／`splice_paragraph_omath_from_source` 的來源文件、`list_content_controls` 等 7 個共用同一段讀取邏輯的工具、`export_markdown`）一併修正。
- **`set_table_style` 沒有任何樣式參數命中時改為明確拒絕，不再先存檔再回「No style changes applied」**（#215，同 #201／#202 stub 家族處置）。過去這種呼叫會先 `storeDocument`（把 session 標成 dirty）再回一個 `isError` 未設的成功字串；現在在 `storeDocument` 之前 `throw ToolRefusal`。真正命中至少一項樣式（`border_style`，或 `cell_row`＋`cell_col`＋`shading_color`）的呼叫行為不變。
- **`splice_paragraph_omath_from_source`（批次 OMath splice）來源段落沒有 OMath 時改為明確拒絕**（#215）。ooxml-swift 的批次 splice 對「來源沒有 OMath」回傳 `0`（設計上給 driver loop 用的優雅 no-op），過去 wrapper 沒檢查就存檔、回「Spliced 0 OMath block(s)」當作成功；現在 `n == 0` 時拒絕，不存檔。**同時補上一個驗證缺口**：函式庫只在逐個 OMath 的內部呼叫裡驗證 `target_paragraph_index`，0-OMath 的路徑完全不會走到那段驗證——只要來源沒有 OMath，`target_paragraph_index` 越界（如文件只有 2 段卻傳 99）過去也會被當成功放過；現在無論來源有無 OMath 都會驗證。
- **`delete_text_as_revision` 的錯誤訊息不再永遠指向 `end`**（#238）。ooxml-swift 把 `start >= 0, end >= start, end <= totalLength` 寫成一個複合條件，任何一項不成立都一律回報 `end` 的值——`start: -1, end: 3` 與 `start: 1000, end: 3` 都回「Invalid index: 3」，指的是 `end`，但錯的是 `start`。現在錯誤訊息指名真正超出範圍的參數與其值；`end` 本身超出段落長度時仍正確指名 `end`。
- **`create_numbering_definition` 的 `levels` 全部無效時改為 `isError: true`**（#238）。過去每個 level 都缺 `ilvl`／`num_format`／`lvl_text`（或 level 數超過 9）時，會 `return` 一個含 `"error"` 欄位的字串，`isError` 未設——只看 `isError` 判斷成敗的 client 會以為建立成功。現在 `throw ToolRefusal`，具名 `levels` 參數與失敗原因。

### Documentation

- **`tools/list` 與 README 的「未實作」揭露補齊**（#210）。#201 立的慣例是「未實作的工具在 description 就講明」，但 `protect_document`／`unprotect_document`／`set_document_password`／`remove_document_password`／`restrict_editing_region`（#172）五個保護工具的 description 一直沒跟上，仍是無保留的可用敘述——runtime 早已誠實（throw `ToolNotImplemented`），缺口只在呼叫前的廣告。五個 description 補上「目前未實作，呼叫會回 isError…」註記；`README.md`／`README_zh-TW.md` 把「Watermark CRUD」改為「Watermark read（寫側未實作，見 #201／#208）」。
- **v3.18.0 的 `insert_equation` 輸入驗證收緊補標 BREAKING**（#118）。PR #111 的兩個行為改變（`components`＋`latex` 同時給改為報錯、字串 `display_mode` 改為報錯）原本放在 `### Added` 下沒標 BREAKING；現補上明確的 BREAKING 段落。

### 升級注意

- 依 `isError` 分流的 client：`create_numbering_definition` 的 `levels` 全部無效時，4.4.0 及以前回 `isError` 未設的成功字串（body 是 `{ "error": "invalid_levels", ... }`），本版起回 `isError: true`。若你的呼叫端曾經檢查 body 裡的 `"error"` 欄位而不是 `isError`，行為不變；只依賴 `isError` 的呼叫端會在這個情境從「以為成功」變成「正確看到失敗」。
- `set_table_style` 傳入完全沒被辨識的參數組合（例如只給 `shading_color` 卻沒給 `cell_row`／`cell_col`）過去回成功字串「No style changes applied」，本版起回 `isError: true`。真正命中至少一項樣式的呼叫不受影響。
- `splice_paragraph_omath_from_source` 對「來源段落沒有 OMath」的呼叫過去回成功字串「Spliced 0 OMath block(s)…」，本版起回 `isError: true`。同時，若你曾經在來源沒有 OMath 時傳入越界的 `target_paragraph_index`（過去不會被抓到），本版起一律會被拒絕。

## [4.4.0] - 2026-09-25

> 含 BREAKING 的輸入驗證收緊：型別錯的值過去被默默忽略，現在回報錯誤；型別正確的呼叫行為不變。依本專案先例（3.16.0 的「BREAKING (input validation only)」），bump minor。

### Changed

- **BREAKING：整數、布林、number 參數改為嚴格 JSON 型別**（#232，比照 che-pptx-mcp #5／#10）。過去型別不符的值會被當成沒給，套用預設值後照樣回報成功；例如 `set_header_row` 傳 `"row_count": "3"`（字串）會默默退回 `row_index=0`。現在的規則：
  - 整數參數只接受 JSON 整數，或能無損轉成整數的小數（`3.0` 可以；`0.5`、超出 `Int` 範圍的值不行）。布林參數只接受 `true`／`false`。number 參數接受任何有限的 JSON 數字。
  - 字串、陣列、物件等其他型別一律回 `invalidParameter` 並指名參數。`null` 與缺漏仍視為未提供，必填／選填的判斷不變。
  - **不論這次呼叫會不會用到該參數都會驗證**。所以下列過去會成功（型別錯的值從未被讀到）的呼叫，現在整次失敗：
    - `insert_paragraph`／`insert_image_from_path` 的 `index`，同時給了優先序更高的錨點（`into_table_cell`、`after_image_id`、`after_text`、`before_text`）時
    - `set_latent_styles` 的項目缺 `name`、又帶了型別錯的 `ui_priority`／`semi_hidden`／`unhide_when_used`／`q_format` 時（過去整個項目被跳過、其餘照常寫入）
    - `create_numbering_definition` 的 `levels[].start`，項目缺 `num_format` 或 `lvl_text` 時
    - `get_paragraphs`／`get_tables`／`list_footnotes`／`list_endnotes`／`list_all_formatted_text` 的 `summarize`，文件沒有對應內容時
    - `checkpoint` 的 `allow_orphan_images`，沒給 `path` 時
    - `set_table_style` 的 `border_size`（沒給 `border_style`）與 `cell_col`（沒給 `cell_row`）
    - `format_text` 的 `run_index`（沒有 `as_revision: true`）
    - `set_page_margins` 的 `top`／`right`／`bottom`／`left`（同時給了 `preset`）
    - `accept_revision`／`reject_revision` 的 `revision_id`（同時給了 `all: true`）
    - `reply_to_comment` 的 `parent_comment_id`（同時給了 `comment_id`）
    - `merge_cells` 的 `end_row`／`end_col`（不適用於該方向時）
  - 下列情況修正前後都會失敗，只是錯誤訊息改成指名型別錯的參數：
    - `replace_text_batch` 項目缺 `find`／`replace` 又帶型別錯的 `regex`／`match_case`
    - `search_text_batch` 項目缺 `query` 又帶型別錯的 `case_sensitive`
    - `insert_paragraph`／`insert_image_from_path`／`insert_equation` 的 `into_table_cell` 欄位
    - `update_style` 在 `style_id` 不存在時的 `q_format`／`hidden`／`semi_hidden`
    - `insert_caption` 以 `paragraph_index`／`after_table_index` 為唯一錨點時
  - `replace_text_batch`／`search_text_batch` 的逐項型別錯誤只讓該項失敗，符合這兩個工具「逐項回報、不回滾」的既有契約。過去會中止整批，連已套用的項目也一併遺失。
  - 刻意不套用新規則的例外：`ScriptPipelineTools` 與 `checkpoint` 既有的手寫嚴格檢查、`insert_equation` 的 `display_mode`（措辭有測試固定），以及 `insert_watermark`／`insert_image_watermark` 從未被讀取的幾何參數（#201 的 stub）。
  - 字串參數還沒套用同樣的規則：型別錯誤（例如 `wrap_type: 5`）或不在合法清單內的列舉值，仍被當成沒給而套用預設值（#240）。
  - 守門測試：`tools/list` 裡每個 integer／boolean／number 參數都必須有嚴格讀取；原始碼裡不得再出現裸 `.intValue`／`.boolValue`／`.doubleValue` 讀取參數。已知限制：前者以參數鍵名比對，不是逐一比對工具的 handler。
- 修正嚴格型別化過程中找到的幾個既有問題：
  - `set_paragraph_format` 的 `line_spacing` 傳整數（例如 `2`）過去會被默默丟掉、完全不套用，現在正常套用。換算成 twips 時改為四捨五入（過去截斷，例如 `2.05` 寫成 491 而不是 492）。非有限值、非正值、換算後小於 1 twip，以及超出 Word 可讀的 32 位元整數範圍（MS-OI29500 §17.18.81）的值回 `invalidParameter`；過去傳極大值（例如 `1e300`）會讓整個 server 行程當掉。
  - `insert_sequence_field` 改讀 schema 宣告的 `reset_level`（過去讀 `reset_on_heading`），`insert_checkbox` 改讀 `checked`（過去讀 `is_checked`）。這兩個參數過去不論傳什麼都被忽略。
  - `insert_equation` 的 `display_mode: null` 視為未提供（過去會報錯）。
  - `insert_floating_image` 的位置改成每一軸兩個單一型別的參數：`horizontal_position`／`vertical_position` 是 JSON 整數的 EMU 偏移（寫出 `wp:posOffset`，須在 `xsd:int` 範圍內）；`horizontal_align`／`vertical_align` 是字串對齊關鍵字（寫出 `wp:align`；水平 `left`／`center`／`right`／`inside`／`outside`，垂直 `top`／`center`／`bottom`／`inside`／`outside`）。同一軸兩者都給會被拒絕；對齊參數傳非字串會被拒絕；對 `*_position` 傳非數字的字串時，錯誤訊息會指向對應的 `*_align`（傳數字字串，例如 `"914400"`，則回報型別錯誤）。**遷移**：4.3.x 的 schema 把 `*_position` 宣告為字串（「left、center、right 或偏移」），但字串從來沒有生效（一律被當成偏移 0）；原本傳整數偏移的呼叫照舊有效，原本傳對齊字串的呼叫請改用 `*_align`。同一工具的 `relative_to_h`／`relative_to_v` 與寬高單位問題見 #233。
  - `bulk_resolve_comments` 的 `comment_ids` 接受整數值小數；失敗的項目回報陣列索引。
- 依賴 ooxml-swift 3.13.0（4.3.0 是 3.11.0）：
  - typed 編輯後重新序列化的段落格式 `w:pPr`，子元素依 schema（`CT_PPr`）順序寫出；過去 `w:jc` 會排在 `w:spacing`、`w:ind` 之前（PsychQuant/ooxml-swift#175）。
  - 段落框線 `w:pBdr` 與網底 `w:shd` 讀進 typed 欄位。過去任何 typed 編輯都會讓整份文件的段落框線與網底消失；現在沒被改到的段落原樣保留。改動框線或網底時走 typed 輸出，theme 色等 typed 模型表達不了的屬性在這條路上仍會遺失（PsychQuant/ooxml-swift#179）（PsychQuant/ooxml-swift#176）。
  - typed 編輯不再讓未被編輯的段落遺失未建模的 `w:pPr` 子元素，例如 `w:kinsoku`、`w:snapToGrid`（PsychQuant/ooxml-swift#168）；讀取 Word 文件時所有 part 一致解碼，非 UTF-8 宣告依宣告轉碼（PsychQuant/ooxml-swift#171）；依 relationship 解析格式 part 與主 part（PsychQuant/ooxml-swift#173）。
- `export_script(paragraphs_only: true)` 改呼叫 ooxml-swift 的 `ReverseExtractor.paragraphsOnly`（PsychQuant/ooxml-swift#172），刪除原本逐行照抄自 macdoc CLI 的實作；與 CLI 的一致性從此由共用程式碼保證。`omitted_body_blocks` 的字串維持不變（`table`、`contentControl`、`bookmarkMarker`、`rawBlockElement`）。以真實範本與 macdoc 0.13.0（以 ooxml-swift 3.12.0 建置；本版是 3.13.0）跑 `ScriptPipelineParityTests`，19 個測試全過，兩者匯出的腳本逐位元組相同。

### Fixed

- **單一參數能讓 server 行程當掉的輸入全部改為回報錯誤**（#234）。過去把使用者給的數值做單位換算、索引運算或配置時沒有範圍檢查，傳入極大值、負值或順序顛倒的值，會讓 Swift 的溢位檢查直接結束整個行程，所有已開啟文件的未存檔修改一起消失。現在一律先驗證範圍，超出就回 `invalidParameter` 並指名參數：
  - 字級 `font_size`：1–1638 pt（Word 的上限）；段落間距 `space_before`／`space_after`：0–1584 pt。適用於 `format_text` 等四個工具。
  - `set_page_margins`：`top`／`bottom` 為 ±31680 twips；`left`／`right` 為 0–31680（OOXML 型別是無號整數，負值會寫出不合 schema 的檔案）。
  - 圖片尺寸（`insert_image`、`insert_image_from_path`、`update_image`）：1–2,863,311,529 像素（換算成 EMU 後須在 `ST_PositiveCoordinate` 範圍內）。只給寬或高、依長寬比換算另一邊時改為四捨五入且至少 1 像素；換算結果超出範圍時，錯誤指名呼叫端提供的參數。
  - 表格（`insert_table`、`insert_nested_table`）：欄數 1–63（Word 的上限），總格數 `rows × cols` ≤ 65,536。過去一個合法範圍內的大表格（65,536 × 63）就會佔用約 9 GB 記憶體、存檔峰值 14 GB。
  - `create_numbering_definition` 的 `ilvl`：0–8；`insert_toc` 的 `min_level`／`max_level`：1–9，且 `min_level` 不可大於 `max_level`，錯誤指名實際超出範圍的參數。
  - `insert_caption` 的 `paragraph_index` 過大、`insert_text` 的 `position` 為負值：回報錯誤。`insert_text` 的 `position` 超出段落長度時仍插在段落末尾，回覆改為報告實際插入的位置。
  - `search_text_with_formatting` 的 `context_chars`：夾在 0–4096（唯讀的顯示截斷長度，夾住與呼叫端意圖一致）。
  - 開發工具：`scripts/fuzz-extreme-params.py` 對 `tools/list` 每個整數／number 參數送極端值，每次探測開一個真實 binary 行程，並在探測後存檔；並在最大合法表格的探測結束時檢查常駐記憶體。`RUN_FUZZ=1 swift test --filter FuzzExtremeParamsGateTests` 是它的 gate。本版跑 1,287 個探測，零當機、零逾時。腳本另有一道「參數確實被探測到」的覆蓋率門檻（97%），但判定方式會高估：本版回報 241/245，獨立審查逐一核對後實際約 227/245（約 93%），其餘參數的探測被別的參數先擋下、或根本沒走到用到它的分支。審查者替這些參數補上正確的前置條件重送極端值，同樣零當機。判定方式的修正、峰值記憶體的量法，見 #239。
  - 已知仍未處理：開啟頁面尺寸被竄改成極端值的 docx 後呼叫 `estimate_paragraph_for_page` 仍會當掉（#237）；有些超出 OOXML 範圍的值仍會被接受並寫進檔案（#235）；ooxml-swift 的 `Drawing.from` 等公開 API 本身仍未防護（PsychQuant/ooxml-swift#178），經由本 server 呼叫時已先擋下。

- **`set_header_row` 只保留一個註冊，`tools/list` 不再有兩份互相矛盾的 schema**（#230）。原本
  `Server.swift` 註冊了兩次：`switch` on tool name 的 dispatch 只執行第一個符合的 `case`（已用最小
  重現腳本驗證），所以第二份 schema（`row_count`，標記前 N 列）發布給 client 卻從未真的執行——實際
  永遠是第一份（`row_index`，標記單一列）在跑；帶第二份參數呼叫時 `row_count` 被靜默忽略。
  現在合併成一份 schema：`row_index` 標記單一列（未提供任一參數時預設 0，與先前唯一會執行的行為
  完全相同）；`row_count` 現在真的實作了「標記前 N 列」語意；兩者同時提供回傳參數錯誤，不再有任何
  參數被靜默忽略。加了 `tools/list` 名稱不得重複的一般性測試，以及兩種語意各自對照實際
  `<w:tblHeader/>` 輸出的行為測試，並驗證錯誤路徑不會造成任何文件變更（`row_count` 越界、為 0、為
  負值、與 `row_index` 同時提供時皆同）。
  當時記錄的已知限制（`row_index`／`row_count` 沿用檔案既有的 `args["x"]?.intValue` 慣例，型別不符
  的值與缺漏視為相同）已由上方 #232 解決。

- **`DocumentProfileToolsTests` 兩個測試在 `swift test --parallel` 下不穩定**
  （`testOpenOfficialAutosaveWordLockFailureRollsBackSessionAndAllowsRetry`、
  `...WriteFailureRollsBackSessionAndAllowsRetry`）。根因：兩者透過「快照 ooxml-swift 的
  `ZipHelper` 解壓縮暫存命名空間（`NSTemporaryDirectory()/che-word-mcp/`，一個寫死、跨行程共用、
  無法從 che-word-mcp 這端重新導向的路徑——`NSTemporaryDirectory()` 刻意忽略 `TMPDIR`）前後兩次
  目錄列表、比對新增項目是否為空」來驗證「失敗的 open 有釋放它解壓出來的暫存目錄」。`swift test
  --parallel` 會把同一個測試 class 的不同測試方法（甚至只跑這一個 class）拆進不同的 worker
  **行程**執行（已用 `swift test --parallel --filter DocumentProfileToolsTests` 反覆重現驗證），
  而任何同時在跑、且會開啟／儲存任一份真實 `.docx` 的測試（包含同一個 class 的其他 10 個測試）都會
  在同一個共用命名空間留下短暫的目錄項目，讓這個快照比對把「別人的暫時項目」誤判為「自己的洩漏」。
  修法（非 retry、非放寬斷言）：(1) 新增一個跨行程的 `flock` advisory lock，`DocumentProfileToolsTests`
  的 `setUp`／`tearDown` 一律持有，讓這個 class 的所有測試方法彼此互斥——`swift test --parallel`
  仍可平行跑其他檔案，只有這一個 class 內部退回序列執行；(2) 把兩個測試原本「比對整個共用命名空間
  的新增項目」的斷言，換成一個確定性的、只看單一路徑的檢查：`Server.swift` 的 `openDocument` 新增
  一個 debug-log 事件（`openDocument.archiveExtracted`，只在 debug logging 開啟時記錄——測試裡是
  `forceDebugLogging: true`，正式環境是 `CHE_WORD_MCP_LOG_LEVEL=debug`），
  在 `DocxReader.read` 成功的當下記錄這次呼叫實際拿到的 `archiveTempDir` 路徑；測試改成透過
  `debugEventLogForTesting()` 取出這次失敗呼叫真正對應的那一個路徑，直接斷言「這個路徑不存在」，
  不再依賴對整個共用目錄做前後 diff。另外新增一個獨立、非計時相依的示範測試
  （`testSharedArchiveNamespaceSnapshotDiffIsFooledByAnUnrelatedConcurrentEntry`），在同一個
  行程內人為製造一個「與 che-word-mcp 無關」的暫存項目，證明舊技術（前後 diff 整個共用目錄）在
  結構上就分辨不出「別人的雜訊」與「自己的洩漏」——這個測試本身不受 lock 保護（故意的），驗證的是
  機制本身，不是修法本身。修法後以 `swift test --parallel`（全套件與單獨 filter 這個 class 兩種）
  各連續跑 5 次以上皆為綠燈；`swift test`（不帶 `--parallel`）同樣全綠。

## [4.3.0] - 2026-09-24

> 新增一個選填欄位與一個選填參數，屬於向下相容的新功能，bump minor。

### Added

- **`get_script_coverage` 的每個 raw part 帶上 `raw_reason`**（#227，PsychQuant/macdoc#193）。值是
  `ReverseExtractor` 算出的根因，原樣透傳（例如 `sibling-part`、`table`、`paragraph-no-paraId`、`byte-mismatch`）。
  DSL part 沒有根因，不帶這個欄位，回傳形狀與先前相同；既有欄位都沒有改變。
  過去只有 macdoc CLI 的 `--coverage` 講得出根因，純走 MCP 的呼叫端看不到 `document.xml` 為什麼落 raw。
- **`export_script` 的可選參數 `paragraphs_only`**（boolean，預設 `false`；#227）。對應 macdoc CLI 的
  `word reverse --paragraphs-only`：只匯出段落文字與 styleId，缺 `w14:paraId` 的段落依序合成 `p1`、`p2`…
  （`slots` 可指定這些 id）。
  - **不保證 byte-equal。** 表格等非段落 body 內容、run／段落格式、節設定、頁首頁尾、樣式定義與其他 parts
    都不在腳本裡；重播只還原段落文字與 styleId。來源只要含被省略或改寫的內容，`execute_script` 的
    `verify_byte_equal_against` 就會回報不符。
  - 回傳 JSON 另成一形：`paragraphs_only`、`byte_equal: false`、`omitted_body_blocks`（被略過的 body 區塊，
    依出現順序）、`slot_count`、`output_path`。不含 `dsl_parts` 與 `form_gaps_empty`：這條路徑沒有任何 part 經過
    byte-equal 證明，也沒有量 form gap。
  - 來源檔旁有 oplog sidecar 時拒絕執行、不寫檔。CLI 在這種情況會改匯出 sidecar、忽略 `--paragraphs-only`，
    而 `export_script` 不讀 sidecar，產不出同一份腳本。
  - 預設路徑（不帶參數或 `false`）的腳本與回傳都和先前完全相同。
  - 段落反向的迴圈目前住在 macdoc CLI、不在 ooxml-swift，所以 MCP 端是照抄的一份。兩邊的腳本是否逐位元組相同，
    由 `ScriptPipelineParityTests.testParagraphsOnlyCLICrossCheckAgainstMacdocBinary` 對真的 macdoc binary 檢查
    （需 `MACDOC_CLI_PATH`；有 `MACDOC_TEMPLATE_DIR` 時連 JPA 範本一起比）。這項檢查只比兩個入口產出的腳本，
    不代表腳本重播後與原檔 byte-equal。

### Changed

- ooxml-swift 下限提高到 **3.11.0**（PsychQuant/macdoc#212、#213、#214）。格式 profile 的 `importOfficial` 改依
  `word/_rels/document.xml.rels` 解析 styles／theme／fontTable；匯入只接受 UTF-8；缺欄位的錯誤會指名欄位並附修法。
  **沒有 rels part 的合成範本現在會被拒絕**（真實的 Word 範本都有 rels）；本 repo 的測試 fixture 已補上。

## [4.2.0] - 2026-09-24

> 新增兩個工具，屬於向下相容的新功能，bump minor。

### Added

- **表格儲存格的段落級定址：`get_cell_paragraphs`、`update_cell_paragraph`**（#194，PsychQuant/macdoc#156）。
  - `get_cell_paragraphs`（支援 Direct Mode）：列出某一格內的段落，格式是 `[k] 文字`，`k` 從 0 開始。
  - `update_cell_paragraph`：只改寫該格第 `paragraph_index` 個段落。同格其他段落、各段落已建模的段落格式（縮排、對齊、間距…），
    以及其他列的同字串都不動。該段落的 runs 換成單一 run，沿用原本第一個 run 的格式。
  - 過去多段落的格子只能用 `update_cell` 整格覆寫（N 段塌成一段）或 `replace_text` 全域取代（同字串的其他列一起被改）。
  - 座標（表格、列、欄、段落）在寫入前全部檢查，越界即失敗，文件不變。
  - 限制：typed model 未建模的 pPr 子元素（例如 `w:kinsoku`）經 typed 寫入後會消失，屬既有限制，見 PsychQuant/ooxml-swift#168。

### Changed

- ooxml-swift 下限提高到 **3.10.0**。除了 cell 段落 API，也帶上格式 profile 的 OPC relationship 檢查、設定檔跨程序鎖，
  以及快照清理（PsychQuant/macdoc#194、#195、#196、#204）。
- **`scripts/release.sh` 改從隔離的建置樹建置**（#195，PsychQuant/macdoc#163）。先在 HEAD commit 建立 detached worktree，
  建置完成後、簽章之前，再次確認來源沒有漂移（檔案、HEAD、並行的主樹編輯）；binary 路徑以 `--show-bin-path` 取得。
  簽章與公證的 bytes 因此一定對應到 release tag 所指的 commit。

## [4.1.0] - 2026-09-24

> 版號從 4.0.x 跳到 **4.1.0**：這一版替三個工具加了新的可選參數，屬於向下相容的新功能。
> 依 semver 應該 bump minor；舊呼叫端不給 `profile` 時行為不變。

### Added

- **`create_document`、`open_document`、`execute_script` 的可選 `profile`**（`inherit` / `official`；#223，
  PsychQuant/macdoc#185）。與 macdoc CLI 0.9.0+ 共用 `~/.config/macdoc/config.json` 的 `document` 區段。
  - `create_document`：未指定時用設定檔的 `defaultProfile`，再退回 `inherit`；明確指定時優先於設定。
  - `open_document`：未指定時保留原格式，不讀新文件的預設值。明確給 `official` 時套用快照並標示為已修改；
    明確給 `inherit` 不改文件，也不觸發 dirty 或 autosave。
  - `execute_script`：未指定時照腳本重播；指定時在驗證與發布之前套用。
  - 錯誤型別、`null`、未知名稱、official 快照缺失或損毀都會明確失敗；套用失敗不註冊新 session、不發布輸出。
  - 自訂設定檔路徑可經 server constructor 的 `documentConfigURL` 注入。

### Fixed

- **套用 profile 之後，theme 工具的修改會真的保存下來**（#223）。`update_theme_color` / `update_theme_fonts` / `set_theme`
  過去直接改解壓出來的 `theme1.xml`，而套用過 profile 的文件由 writer 從記憶體中的有效 theme 輸出，修改因此被蓋掉。
  現在讀取走 `effectiveThemeData()`、寫入走 `carryPart`，與 writer 看的是同一份來源；`get_theme` 也改讀這份有效 theme。
- **`open_document` 套用 official 後 autosave 失敗時回滾整個 session**（#223）。過去會留下一個半初始化、
  已登記 doc_id 的 session。

### Changed

- ooxml-swift 下限提高到 **3.9.0**。除了 profile API，也帶上 raw-channel slot 填入空白段落時 run 繼承段落標記 rPr 的修正
  （PsychQuant/ooxml-swift#166、PsychQuant/macdoc#199）：`execute_script` 填官方表單的空白欄位時，字型與表單一致，
  不再落到 docDefaults。

## [4.0.11] - 2026-09-23

### Fixed

- **`format_text` 的 `bold: false`、`italic: false`、`underline: false` 真的會取消格式**（#197；upstream
  PsychQuant/ooxml-swift#115）。過去這三個 `false` 是 no-op：回報成功，原格式仍留在文件。現在 `false` 寫成明確的關
  （`<w:b w:val="0"/>` 等），段落樣式本身是粗體／斜體時也會蓋過；省略的欄位維持不變。`as_revision: true` 先以既有
  run properties 為起點套用 partial patch，取消粗體時不再順帶清掉沒指定的斜體、字型等屬性。
  `paragraph_index` 在 revision 路徑與非 revision 路徑一樣只計 body 直屬段落（tool 描述的契約）。
- `format_text` 的 `bold` / `italic` / `underline` 參數描述寫明三態：`true` 加上、`false` 明確取消、省略不變。
- **三個浮水印寫側工具改為誠實失敗**（#201，與 #172 同款處置）。`insert_watermark` / `insert_image_watermark` /
  `remove_watermark` 過去驗完參數就回「Watermark inserted / removed」，而每個 header part 一個位元組都沒動——
  讀側 `list_watermarks` / `get_watermark` 是真的 VML parser，所以「插完再列」看得到矛盾，但不列就不會知道。
  現在三者在既有的參數與 `documentNotFound` 檢查之後拋 `ToolNotImplemented`（`isError: true`），訊息具名它
  本該寫入的 OOXML：文字浮水印是每個 `word/header*.xml` 內的 VML `<w:pict><v:shape id="PowerPlusWaterMarkObject…"
  o:spt="136"><v:textpath string=…/></v:shape></w:pict>` run；圖片浮水印另需 `<v:imagedata r:id=…/>` 與 header
  的 image relationship 加 media part；移除則是拿掉 header parts 內的這些 shape。三個 tool 的 description 也註明
  「目前未實作，呼叫會回 isError」。讀側行為不變（`WatermarkToolsHonestFailureTests` 同時鎖住讀側與「stub 不
  弄髒 session」）。真正的文字浮水印實作屬 Plan 量級，另立 #208；讀側對 Word 自己產生的**圖片**浮水印
  （`WordPictureWatermark` / `type="#_x0000_t75"`）目前是假陰性，另見 #209。
- **`insert_image_watermark` 的檔案存在性檢查一併移除**（#201 verify）。它從不讀位元組，而「不存在」回一般字串（`isError` 未設）、
  「存在」拋錯的組合，讓這個工具變成極性反轉的存在性 oracle；現在任何輸入都以同一種方式失敗。
- **`ToolNotImplemented` 的訊息帶各自的 issue 號**（#172 五個保護工具、#201 三個浮水印工具），不再一律指向 #172。
- **通道契約有測試釘住**：`handleToolCall` 改為 internal，`WatermarkToolsHonestFailureTests` 直接呼叫它，斷言 throw 在協定層變成
  `isError: true`、不逸出成 JSON-RPC error（`invokeToolForTesting` 自帶的 catch 會遮住這種回歸）。

### Corrected（對 4.0.8 條目的更正）

- 4.0.8 寫「#201 修好時本項已就位」（header 圖片孤兒偵測路徑）——#201 的修法是誠實失敗，`insert_image_watermark` 仍不寫任何東西，
  那條路徑要到 #208 才可達。

### Changed

- ooxml-swift 依賴下限升到 **3.8.0**：run 的 bold / italic / strikethrough / noProof 分得出「沒寫」「開」「明確關」，
  `format_text` 的 `false` 靠它才寫得出明確的關（PsychQuant/ooxml-swift#115）。
- **每一個以 `Error: ` 字串回傳的拒絕在協定層都是 `isError: true`**（#202）。`handleToolCall` 只在 handler throw 時設 `isError`；過去有
  115 個拒絕以 `return "Error: …"` 字串回傳（Server.swift 106 + ReadbackTools.swift 4 個單行，加上 `E_DIRTY_DOC` /
  `E_IMAGE_CONSISTENCY` / `E_IMAGE_CONSISTENCY_INSPECTION` / reload-dirty 5 個多行 `"""` gate），client 拿到的是
  success result——依 `isError` 分流的 client 會把「拒絕存檔」讀成「存檔成功」。現在全部改為 `throw ToolRefusal(message)`，
  catch 補回 `Error: ` 前綴，**client 看到的文字逐字元不變**，只有 `isError` 從缺變 `true`。
  `RefusalIsErrorSweepTests` 兩層：source-level sweep（Sources/ 內不得再出現 `return "Error:`、以 `Error:` 開頭的
  字面、拋出時仍帶 `Error:` 前綴的字面（雙前綴）、或 `return refusal` / `return formatSpliceError(` 這種 helper 建字串再回傳
  的形態）與 protocol-level 案例（直接打 `handleToolCall`）。**守備範圍要講清楚**：sweep 擋的是**新寫的**字串拒絕；已轉換
  的站點若被改回 `return`，只有帶協定層 `isError` 釘的站點會被抓（目前約 11 站），其餘靠 #216 逐站補釘。5 個 `No matches found…` 類資訊性回覆不是拒絕，
  維持 success。**範圍邊界**：另有 37 處拒絕以 JSON 字面回傳（32 處寫側、在 `storeDocument` 之前 return）仍是 success，
  處置是 API-shape 決定，另立 #214；拒絕訊息的機器可讀碼另見 #212。

### 升級注意

- `format_text` 的 `bold` / `italic` / `underline: false` 由 no-op 變成真的取消格式。曾經傳 `false`、實際上依賴「什麼都不改」
  的呼叫端會看到格式被移除；要保持不變請省略該欄位。
- `update_style` 與 `create_style` 的 `bold` / `italic: false` 同理（同一套 ooxml-swift 3.8.0 語意）：`update_style` 過去不會取消樣式
  既有的粗體／斜體，現在會；`create_style` 傳 `false` 會寫成明確的關，蓋過 basedOn 樣式。兩個工具的參數描述已寫明三態。
- 三個浮水印寫側工具由「必回成功字串」變成「必回 `isError`」。依賴舊成功字串、從不檢查內容的自動化流程會在 4.0.10 → 4.0.11 硬失敗；
  沒有真能用的行為被拿掉，故仍走 patch 版號。
- 依 `isError` 分流的 client 從 4.0.11 起會看到**所有以 `Error: ` 字串回傳的拒絕**變成 error（4.0.10 只有 throw 路徑會）（#202）；
  JSON 字面形態的 37 處尚未納入（#214），對那些工具仍不能只信 `isError`。這是修正不是回歸：
  拒絕的文字沒變，只是協定旗標終於對了；只讀文字的 client 不受影響。


## [4.0.10] - 2026-09-03

### Fixed

- **無圖短路改為封包級**（PsychQuant/macdoc#175 verify R3，logic N4）。4.0.8 的 `documentMayCarryImages` 列舉
  body / header / footer 三個 typed 來源，仍會把 3.6.2 起 inspector 對 footnotes / charts / diagrams 的覆蓋整片取消。
  現在 open / revert / reload / 通過 gate 的存檔時一併記下 `PackageInspector` 在整個封包數到的 image relationship
  數；只要開檔時封包任何 part 宣告過圖片，或 session 內 typed 集合有圖，就不短路。封包無法檢查時視為「有圖」，永不短路。

### Changed

- ooxml-swift 依賴下限升到 **3.6.4**：graft 的命名空間宣告改放在移植的段落上、不再動 root——3.6.3 的作法讓 root 變 dirty，
  70/80 份真實文件的 CRLF prolog 被改成 LF、epilog 被丟（3.6.2 沒有這個問題）；3.6.4 起 graft 之外的每個位元組都不變。

### Corrected（對 4.0.8 條目的更正）

- 「append-image 不再觸發 lossy 路徑」需加條件：只有當插圖是該 session 對 `document.xml` 的**第一個** typed 變更時
  才走 graft；先 `insert_paragraph`（帶 index）再插圖、或任何 anchored 插圖（`after_text` / `before_text` / `index` /
  `into_table_cell` / `after_image_id`），仍走整份 typed 重序列化（PsychQuant/ooxml-swift#133）。
- 4.0.8 申報的 autosave 成本（每次 mutation 約 +0.7 s）是在 ooxml-swift 3.6.1 上量的；R3 在 3.6.3 重測約低 2.4–2.8 倍，
  含圖文件每次 mutation 約 +0.25–0.3 s。

## [4.0.9] - 2026-09-03

### Changed

- ooxml-swift 依賴下限升到 **3.6.3**（PsychQuant/macdoc#175 verify R3）：3.6.2 的 graft 在 root 只宣告 `xmlns:w`
  的文件上會寫出未宣告 `w14:/wp:/a:/pic:` 前綴的 `document.xml`（Word 拒開）；3.6.3 會在 root 補宣告。
  真實 Word 文件的 root 本來就宣告齊全、不受影響；`create_document` 產出的文件 root 亦含 w14。
  另修 `PackageInspector` 巢狀 part 的 OPC rels 路徑公式（`<dir>/_rels/<name>.rels`）。
  本版無 server 端程式碼變更。

## [4.0.8] - 2026-09-03

### Fixed

- **`checkpoint` 的 gate 改為「依意圖」而非「依路徑字串」**（PsychQuant/macdoc#175 verify R2）。4.0.7 用
  `standardizedFileURL` 字串比對判斷是否指向來源檔，R2 以下載回來的公證 binary 實打：大小寫變體
  （APFS 預設大小寫不敏感）與任意路徑都不過 gate，正本被覆寫、破損交付檔靜默產出——而拒絕訊息還宣稱
  checkpoint 繞不過。現在**任何顯式 `path` 的 checkpoint 都過 gate**（同 `allow_orphan_images` 逃生口，
  新增於 checkpoint schema）；只有預設 recovery sidecar（不帶 path，寫 `<source>.autosave.docx`）維持不 gate。
- **`.unsaved.docx` sidecar 不再無條件覆寫既有檔**（R2 security S4，實測曾毀掉一個使用者檔）。名稱已被占用時
  改寫 `<source>.unsaved-<timestamp>.docx`；本 server 寫下的 sidecar 會在下一次通過 gate 的存檔後清除，
  使用者自己的檔案永不動。
- **無圖短路改看整個封包**：4.0.7 的 `images.isEmpty` 短路把 3.6.1 剛加的 header/footer 孤兒偵測整片關掉
  （header 圖不在 `document.images`）。現在 header/footer 的 image relationship 也算「可能帶圖」。
  今天此路徑只因 `insert_image_watermark` 是 no-op（#201）而不可達；#201 修好時本項已就位。

### Changed

- ooxml-swift 依賴下限升到 **3.6.2**：不可投影的 append（含插圖）改為把新段落 graft 進 live tree、
  其餘位元組原樣 blob-copy，不再整份 `document.xml` 走 typed 序列化——R2 regression 對 27 份真實文件 A/B
  發現 typed fallback 讓 4 份正文被靜默改寫（文件掉 73 段），本版起 append-image 不再觸發那條路徑。
  另補 Run 層 tree-backed guard、inspector 註解／`>`／巢狀 parts 三修。
- 誠實申報 4.0.7 未寫的成本：`autosave: true` 每次 mutation 多一次完整序列化＋封包檢查（19 圖文件約
  +0.7 s、阻塞 actor），且 autosave 被 gate 拒絕時 mutation 仍回成功（狀態在 sidecar、stderr 有警告）。
  `open_document` 另多一次封包解析（約 0.2 s）建立 baseline。

### Tests

- `Issue175R3CheckpointSidecarTests`（6）：大小寫變體與任意路徑被擋、allow 放行、預設 sidecar 不擋、既有
  `.unsaved.docx` 不被覆寫、成功存檔後清理、header 圖不短路。

## [4.0.7] - 2026-09-03

### Fixed

- **image-consistency gate 的三條側門與 baseline 設計**（PsychQuant/macdoc#175 verify R1，
  4.0.6 出貨後由 6-AI 交叉驗證抓到）。4.0.6 的 baseline 是「每次 save 當下重讀來源檔的孤兒集合」，
  所以任何未經 gate 的寫回（`autosave: true`、`checkpoint` 指向原檔、shutdown flush）都會把
  session 新產生的孤兒洗成「開檔時就有」，gate 隨即永久解除——而拒絕訊息本身還會把 agent 誘導到
  `checkpoint`。現在：
  - baseline 是 **開檔時的快照**（revert / reload / 通過 gate 的存檔後更新），存在 session state，
    不再從可變磁碟檔重建。一個修法同時消掉 R1 的 security S2、DA N2、codex F6、logic L5/L6。
  - `autosave: true` 覆寫的是使用者的正本，不是 sidecar——現在過同一道 gate；拒絕時狀態寫到
    `<source>.unsaved.docx` 並在 stderr 告警，正本不動。
  - shutdown flush（正常 transport 結束後就會跑）同樣過 gate；拒絕時寫 `<source>.unsaved.docx`。
    4.0.6 會在使用者收到「No file was written」幾秒後，由同一支 binary 無 gate 覆寫原檔且不留 `.bak`。
  - `checkpoint` 指向來源檔時視同存檔、過 gate；sidecar 目標維持不設 gate。
- **gate 改為 fail-closed**：序列化或封包檢查本身失敗時回 `E_IMAGE_CONSISTENCY_INSPECTION` 並拒絕，
  不再以 `try?` 把「檢查失敗」當「檢查通過」（R1 codex F3 / logic M5）。
- **`allow_orphan_images` 型別嚴檢**：非 boolean（如字串 `"true"`）回錯誤，不再安靜當 false。
- **拒絕訊息重寫**：先列兩種可能原因（圖被丟 vs 刻意刪圖）並要求先比對 `list_images` 與
  `get_paragraphs` 再重插，明言 checkpoint / autosave / 換路徑都繞不過。
- 存檔路徑錯誤現在先於 gate 回報（`effectiveSavePath` 先跑）。

### Changed

- ooxml-swift 依賴下限升到 **3.6.1**：`PackageInspector` 改 per-part 比對（header/footer 圖的孤兒
  現在看得到、跨 part 同號 rId 不再遮蔽）；`appendParagraph` 白名單補齊 Paragraph 層 7 個集合與
  `rFonts.cs`。拒絕訊息中的孤兒改以 `part:rId` 表示。
- 無圖片的文件跳過 gate（R1 實測 gate 讓存檔成本翻倍；session-new 孤兒必經 `insertImage`，
  短路不漏 #175 簽名）。
- `mcpb/manifest.json` 由 4.0.6 起與 release 版號對齊（4.0.6 那次是把停在 3.18.0 的欄位一次補正，
  當時未記錄）。

### Tests

- `Issue175R2SaveGateTests`（8）：baseline 快照與通過 gate 後更新、checkpoint 指向原檔被擋且不解除 gate、
  finalize 拒絕後 session 存活、autosave 拒絕寫 sidecar 不寫正本、非 boolean 旗標報錯、fail-closed 訊息。

## [4.0.6] - 2026-09-01

### Fixed

- **append 模式插圖不再於存檔時靜默消失**（PsychQuant/macdoc#175）。ooxml-swift 依賴下限
  升到 **3.6.0**：`appendParagraph` 的 op-emission 快路徑改由正面白名單
  `isOpPayloadRepresentable` 把關，含 `<w:drawing>`（或任何 op payload 無法表示的內容）的
  段落一律走 typed fallback，不再被投影成丟失 drawing 的 `RunPayload`（ooxml-swift#128）。
  實際事故：7 張圖的交付文件少了 4 張，`insert_image_from_path` / `list_images` /
  `save_document` 全程回報成功。

### Added

- **存檔前 image-consistency gate**（`E_IMAGE_CONSISTENCY`，defense-in-depth）。
  `save_document` / `finalize_document` 在寫檔前先序列化並以 ooxml-swift 3.6.0 的
  `PackageInspector.imageConsistencyReport` 檢查：若這次存檔會寫出**本 session 新產生的**
  孤兒 image relationship（rels/media 存在但無任何 XML part 引用——#175 的簽名），拒絕
  寫檔並回報孤兒 rId 與三計數（bodyDrawings / imageRelationships / mediaEntries）。
  - 開檔時就存在的孤兒（第三方 writer 的合法殘留）以 open-baseline diff 放行，不誤傷。
  - 刻意刪除含圖段落想保留殘留 relationship 時，新參數 `allow_orphan_images: true` 放行。
  - 拒絕發生在任何磁碟寫入之前（含 `.bak` 搬移），且 session 存活可繼續修復。
  - autosave 與 shutdown-flush 路徑刻意不設 gate——最後防線寧可寫出去。
- 矩陣列 1/2/6 的 MCP 層 regression tests（`Issue175SaveImageConsistencyTests`，10 tests：
  斷言一律讀「存檔後的 bytes」而非 session 記憶體——後者正是原事故中說謊的那一面）。

### Changed

- `describeTranscodeError` 補上 ooxml-swift 3.5.0 新增的 `.rawSlotExecutionFailure` case
  （pin bump 帶入的 exhaustive-switch 要求）。

## [4.0.5] - 2026-08-20

### Fixed

- **五個文件保護工具不再回報成功卻什麼都沒做**（#172）。`protect_document` /
  `unprotect_document` / `set_document_password` / `remove_document_password` /
  `restrict_editing_region` 過去都是驗證參數後回傳一句有把握的字串，然後把文件原封不動地
  放著。每一個都帶著註解寫出自己沒寫的 OOXML——程式碼記錄了自己的不誠實。

  其中 `set_document_password` 後果最嚴重：它把**密碼長度**回傳出來，讀起來像是密碼已經
  被接收並套用。

  五個現在都會失敗，並在錯誤訊息中**指名缺少的 OOXML**，讓錯誤成為起點而非死路。訊息也
  區分「還沒寫」與「這個 stack 搆不到」：開啟密碼是整個容器的 OLE Compound Document
  加密、不是 OOXML part，再多 settings.xml 的工作也到不了。

  **失敗比能用差，但比說謊好。** 錯誤讓呼叫者多繞一步；假的成功讓他失去他正想保護的東西，
  而且是從別人口中得知。

### 誠實邊界

需要真正保護功能的呼叫者仍然沒有路徑。這一版沒有補上那個缺口，只是讓它可見——那正是這次
改動的全部目的。可實作的部分已分開追蹤：`restrict_editing_region` 今天就做得到（#184，
`permStart`/`permEnd` 已能 round-trip）；`protect_document` 需要上游先支援
`<w:documentProtection>`（PsychQuant/ooxml-swift#113）。

## [4.0.4] - 2026-08-20

### Fixed

- **四個工具不再截斷沒人要求截斷的文字**（#178）。`get_paragraphs` / `list_footnotes` /
  `list_endnotes` 過去砍在 50 字，並且**無條件**補上省略號 —— 於是內容只有 `Hi` 的段落
  印成 `Hi...`，讀者無從分辨「短」與「被截斷」。靜默截斷是**該說沒說**；無條件省略號是
  **不該說卻說了**。兩者都讓輸出不可信，只是方向相反。

  `list_all_formatted_text` 的省略號本來就依長度判斷、從未謊報，它違反的是另一半：一個
  沒人要求的 60 字上限。

  四者現在都讀 `summarize` 並改走共用的 `truncateText`（5000 字門檻、` [...] ` 標記），
  schema 也補上該參數，讓契約對呼叫者可見而非隱含。

- **`<w:cols w:space>` 不再被固定改寫成 720**（#176 的最後一項實質損壞，隨
  ooxml-swift **3.4.0** 帶進）。A4 表單只做 `update_cell` / `replace_text` 這類非版面
  編輯，欄間距 425 仍會在存檔時變成 720。

- **新建文件不再以「追蹤修訂模式 ON」出貨**（#170）。`create_document` 無條件開啟追蹤
  修訂，於是它產出的每一份文件都在 `settings.xml` 帶著 `<w:trackChanges/>`——收件人在
  Word 打開時「追蹤修訂」按鈕是亮的，一動手就變紅字。

  症狀不是交付檔裡有紅字（插入的內容是乾淨的、`get_revisions` 也回報沒有修訂），而是
  **模式**被一起交出去。全新文件沒有東西需要被追蹤：審閱模式的語意是「標記對既有內容的
  變更」，而新文件沒有既有內容。

  v3.0.0（#13）其實已經翻過這個預設——只翻了 `open_document`。兩個開啟 session 的入口
  修了一個，而且兩邊都各自宣稱有預設值、只是值不同，這個分岔撐了兩個 major 版本沒被發現。

  **只改 handler 不夠**，這點是測試抓到的：`enforceTrackChangesIfNeeded` 在每次 dirty
  存檔都會依 `documentTrackChangesEnforced` 重新開啟，而該旗標由 `initializeSession`
  硬寫成 true。`open_document` 隨後覆寫，`create_document` 從來沒有。現在兩邊一致。

  測試斷言的是**存出來的位元組**而非記憶體旗標——收件人拿到的是 `settings.xml`，只驗旗標
  的測試會在缺陷仍然出貨時通過。另有一條釘住「兩個入口回報相同預設」，那正是這次真正
  失效的性質。

### 驗證方式（因為測試是在修法之後寫的）

`TruncationPolicySweepTests` 九條，**雙向驗證**：stash 掉原始碼改動 → 9 條全紅；還原 →
9 條全綠。綠燈本身不構成證據，紅過才算。

其中一條不是行為測試而是 #178 自己的 sweep 驗收：掃 `Server.swift` 的硬寫數字 `prefix(`，
只准剩三處 UUID slice。這條才是防止下一個 50 字上限被手寫回來的東西 —— 這個缺陷的成本
從來不是修法（每處一行），而是**記得其他幾處存在**。

全套：338 tests、11 skipped、0 failures（對 ooxml-swift 3.4.0）。

## [4.0.3] - 2026-08-20

### Changed

- 依賴更新至 ooxml-swift **3.3.0**（含 ooxml-swift#106 的部分修法：body-level
  bookmark marker 不再於 typed-view resync 時從 `body.children` 消失）。

### 誠實邊界：這一版對現有工具表面沒有行為改變

上游修的是 **typed view**，不是位元組——bookmark 的 XML 在修法前就完好地留在
`xmlTrees` 裡、存檔照樣寫出來。受害的一直是 `body.children` 這個投影。

而本 server 觸及該修法的唯一路徑是 `execute_script`（其他工具都不走
`apply(operations:)`），且 `execute_script` 只回傳 `written` / `verified` /
`broken_parts`，**從不讀 `body.children`**。

所以：**不要**把這一版當成「修好了什麼」。它是一次乾淨的依賴前移，價值在於下一個真正
的修法不必同時扛一次未經測試的依賴跳版。上游修法真正有意義的消費者，是會在 apply 之後
讀 `body.children` 的呼叫者——目前本 server 不是。

驗證：325 tests、11 skipped、0 failures（對 ooxml-swift 3.3.0）。

## [4.0.2] - 2026-08-19

### Fixed

- 帶進 ooxml-swift **3.2.0**（ooxml-swift#99 的兩個殘留）：

  - **儲存格的 `insideH` / `insideV` 邊框在 mutation 後不再消失**。`CellBorders` model
    原本沒有這兩個欄位，所以 reader 讀不進、writer 也寫不出——與 `<w:tcMar>` 當初
    （#101）是同一種「三側皆無」。實測：帶六個子元素的儲存格經 `update_cell` + save
    後只剩四個。
  - **`<w:tcBorders>` 子元素改依 `CT_TcBorders` 的 `xsd:sequence` 輸出**。原本輸出
    `top, bottom, left, right`——四個邊都在、看起來沒遺失，但那是 schema-invalid；Word
    容忍它，所以一直沒被發現。

### Notes

- 同族的 ooxml-swift#101（`tcMar`）與 PsychQuant/macdoc#142（`tblPr` 子元素）經同一輪
  驗證確認**已修好**，本版不含它們的修正——它們早就在了。
- **驗證方法**：該輪先後用「數元素個數」與「regex 抓自閉合標籤」檢查，各自給出一個有
  信心而且相反的錯誤答案。writer 從自閉合改成顯式結束標籤就足以讓 regex 全盤誤判。
  要複驗表格屬性，請解析 XML。
- tool schema 與回應形狀零改動。

## [4.0.1] - 2026-08-19

### Fixed

- 帶進 ooxml-swift **3.1.0**：`execute_script` 的 `output_path` 指向**既有目錄**時不再把
  該目錄換成檔案並回報成功（ooxml-swift#109）。舊行為在 `overwrite: true` 下會讓目錄
  連同內容變成一份 docx、回傳成功。已確認是長期潛伏而非近期迴歸——完全早於覆寫閘與
  staging 的 0.6.0 CLI 行為相同。

### Changed

- 依賴 `word-to-md-swift` **1.0.0**，其 module 由 `WordToMDSwift` 更名為 `WordToMD`
  （repo 名帶語言、module 名不帶，對齊 Swift 生態系慣例）。純內部依賴變更，**tool
  schema 與回應形狀零改動**。

## [4.0.0] - 2026-08-19

### Breaking

- **`execute_script` 驗證失敗改為 tool error**（#180）。舊行為把 `verified: false` 放進一個
  **成功**回應，所以只判斷「呼叫有沒有成功」的 client 會把 byte-inequality 讀成通過。實測
  修正前的回應：

  ```
  isError: nil
  {"broken_parts":["customXml/extra.xml"],"verified":false,"written":null}
  ```

  現在不符時整個 tool call 失敗，錯誤文字列出每一個不符的 part。代價是該清單降級成字串
  而非結構化陣列——要同時保留錯誤旗標與 JSON body，得改動每個 tool 都經過的 dispatch
  形狀，追蹤於 #182。

- **`execute_script` 新增 `overwrite`，預設拒絕**（#181）。`output_path` 已存在時不再無條件
  覆寫；未帶 `overwrite: true` 即失敗並具名該路徑，檔案不動。把同一路徑同時當 `output_path`
  與 `verify_byte_equal_against` 時必須帶 `overwrite: true`，因為那必然指向既有檔案。

  這道閘刻意放在共用入口 `scriptPipelineExecute` 而非本 wrapper。CLI 早有 `--force`、本面
  完全沒有保護，正是因為它長在 wrapper 上——「兩個 face 共用實作所以行為一致」這句保證
  **只涵蓋共用函式內部**。

### Fixed

- **驗證失敗不再破壞輸出路徑**（#181）。舊實作先把重建結果寫到最終路徑再讀回比對，所以
  「驗證失敗」這個結論永遠在原檔已被摧毀之後才抵達。現在重建結果寫到輸出檔**同目錄**的
  暫存路徑，驗過才搬進位。

- **回應不再出現 `"written": null`**。沒 publish 時該欄位整個缺席，與 verdict 欄位同一規則。

### Notes

- 需要 ooxml-swift 3.0.1（含覆寫閘的 publish-branch 修正）。
- 本版經 #180/#181 的 5-lens 驗證輪；該輪另抓到一條本 repo 的空轉測試（宣稱守護 `if let`
  unwrap，實測還原修正後仍會通過）並已修正。跨模型 Codex 驗證因配額未執行，該輪報告有記載。

## [3.23.0] - 2026-08-18

### Changed

- **`get_tables` 預設回傳完整內容**（#177，PR #179）。先前它不接受 `summarize`，
  並用四個硬寫常數無條件截斷：header 取首列欄數、3 列、3 欄、每格 15 字。三種截斷裡
  **只有列會印 `... (N more rows)`**，欄與字數截斷完全靜默——造成工具自己的輸出前後矛盾
  （一個規則的 2×5 表格，header 說 5 欄、body 只給 3 欄，中間沒有交代）。

  這違反 spec `word-mcp-markdown-export` 的 normative SHALL：「on **every** tool that
  returns potentially long text」預設須回傳完整內容、無上界。修法照 repo 既有 doctrine
  （#1 → #5 建立、`truncateText` helper、`summarize` 已在 5 個工具的 schema）：

  - schema 加 `summarize: Bool`（預設 false）
  - 預設輸出所有列、所有欄、每格完整文字
  - `summarize: true` 才省略，且**三種省略都標示**（列／欄／cell 文字走 `truncateText`）
  - header 改報**最寬列**而非首列，不規則時標 `(ragged: min..max columns per row)`

  **行為變更（刻意）**：既有呼叫端會看到更長的輸出。需要精簡輸出者傳 `summarize: true`。
  規則表格的 header 輸出不變。

  同型缺陷仍在另外四個工具（`get_paragraphs` / `list_footnotes` / `list_endnotes` /
  `list_all_formatted_text`）→ #178。

- **bump ooxml-swift 1.5.0 → 2.0.1** — Word round-trip fidelity。一次 mutation 不再
  靜默改寫文件。以真實 A4 官方表單走一次 `update_cell` 實測：

  | 元素 | 升級前 | 升級後 |
  |---|---|---|
  | `<w:tcBorders>` | 40 → **0** | 40 |
  | `<w:tcMar>` | 40 → **0** | 40 |
  | `<w:tblCellMar>` / `<w:tblLook>` | 1 → **0** | 1 |
  | `<w:tblLayout>` | 1 → **2**（重複，無效 OOXML） | 1 |
  | `<w:pgSz>` | A4 → **US Letter** | A4 |
  | `<w:footerReference>` | **消失** | 保留 |
  | `<w:docGrid>` | `type` 掉失、`linePitch` 571 → 360 | 原樣 |

  上游 refs：ooxml-swift #99（`tcBorders`）、#101（`tcMar`）、#97（`tblPr`）、
  #84（`sectPr`）、#271（`appendParagraph` typed-view 迴歸）。
  升級鏈另含 latex-math-swift v0.3.0 與 word-to-md-swift v0.8.0。

### Verification

- 全套 322 tests / 11 skipped / 0 failures（清乾淨重建，從 GitHub 解析真實 tag）
- 真實表單端到端走完整 MCP 工具鏈（`open_document` → `update_cell` → `save_document`）：
  十個元素與原檔全數相符
- `get_tables`：8 個新測試（含兩個防「修過頭」的控制組）＋三份真實官方表單的 header 驗證

## [3.22.0] - 2026-07-18

### Changed

- **Self-produced docx now upgrades to the typed DSL channel** — bumps
  ooxml-swift 1.4.0 → 1.5.0 (upstream PsychQuant/ooxml-swift#85: authoring
  path emits transcoder-canonical document.xml with chokepoint-stamped
  `w14:paraId`). `export_script` on MCP-authored pure-paragraph documents
  reports `word/document.xml` on the `dsl` channel (per-part ratio 1.0) and
  named content `slots` anchor on the stamped paraIds. Previously all parts
  fell to the raw carryPart floor (`dsl_ratio: 0`). Refs #173 (PR #174,
  6-AI verify PASS, tag `idd-173-verified`).
- **DSL-upgrade honesty boundary in tool descriptions** —
  `export_script` / `get_script_coverage` now state the part-level
  all-or-nothing semantics: only `word/document.xml` attempts DSL upgrade;
  a rich table (or legacy paraId-less paragraph) demotes the whole part to
  raw. Mixed documents (e.g. the original 8-table reproduction) stay raw
  until upstream rich-table canonical coverage lands
  (PsychQuant/ooxml-swift#86).

## [3.21.1] - 2026-07-16

### Fixed — 6-AI verify findings (R1 blocking + R2 in-scope; Refs [PsychQuant/macdoc#134](https://github.com/PsychQuant/macdoc/issues/134))

- **execute_script verification integrity**: the reference is now pinned in
  memory BEFORE the output is written — `output_path ==
  verify_byte_equal_against` no longer produces a guaranteed-true
  output-vs-output comparison, and a mistyped reference path errors before
  any write side effect (R1 B1).
- **Location-bearing parse errors**: TranscodeError now maps to MCP errors
  carrying line/column and the transcoder's reason (R1 B2); export-side
  errors are attributed to the correct parameter (slots vs source_path,
  R2 #1).
- **Strict typing on optional params**: present-but-mistyped `slots` /
  `verify_byte_equal_against` error loudly; explicit JSON null counts as
  absent (R1 F1, R2 #11). Verdict fields ride the execute response only
  when verification actually ran (R1 F2).
- **Deterministic arrays**: coverage parts and broken_parts are sorted at
  the MCP layer (R2 #5).
- **Test hardening**: raw-form op-level slot demonstrated through the MCP
  surface; gated cross-check gains the slot step AND a live CLI --coverage
  aggregate comparison; part-set-asymmetry regression pins compareParts'
  union semantics (R1 F5/F6, R2 #2/#4). Suite: 312 tests.
- **CHANGELOG**: restored the 3.20.0 header eaten during the 3.21.0 entry
  insertion (R1 B3). Ungated suite count at 3.21.0 release time was 306;
  the number grew to 312 with the verify-round tests in this release.

## [3.21.0] - 2026-07-16

### Added — script-pipeline tools: word-imitation parity with the macdoc CLI (Refs [PsychQuant/macdoc#134](https://github.com/PsychQuant/macdoc/issues/134))

Three MCP tools riding the exact ooxml-swift transcoder code path that
`macdoc word reverse` uses — parity by construction (zero reimplemented
transcode logic; Spectra change che-word-mcp-script-pipeline-parity):

- **`export_script`** — docx → full-fidelity `.mdocx.swift` rebuild script
  (raw byte-equal floor + typed DSL upgrades). Optional strict-mode content
  slots (`{name, para_id}`): designation failure = tool error naming the
  slot, no file written.
- **`get_script_coverage`** — dual-track coverage (per-part DSL/raw channel,
  bytes, ratio + aggregate), same numbers as the CLI `--coverage` report.
- **`execute_script`** — script → rebuilt docx, optional Stage-B byte-equal
  verification against a reference (broken-part list on mismatch).

Two-layer parity guard: ungated in-process export→execute Stage-B test, plus
a dual-gated cross-check (`MACDOC_TEMPLATE_DIR` + `MACDOC_CLI_PATH`) proving
MCP and CLI export byte-identical scripts for a real Word template.

### Changed — dependency line: ooxml-swift 0.24 → 1.4.0

Cross-major bump (with word-to-md-swift 0.7.0, latex-math-swift 0.2.0)
measured empty: zero source changes. Full suite green (306 tests).



## [3.20.0] - 2026-05-04

### Added — `splice_omath_from_source` + `splice_paragraph_omath_from_source` MCP tools (closes [#273](https://github.com/PsychQuant/che-word-mcp/issues/273))

Two new MCP tools wrapping ooxml-swift v0.24.0's [`spliceOMath`](https://github.com/PsychQuant/ooxml-swift/issues/211) API for cross-document verbatim copy of `<m:oMath>` XML blocks. Unblocks the <private-repo> Phase 7 inline-math restoration pipeline.

#### `splice_omath_from_source` (single-OMath, low-level)

```typescript
{
  // Source side (one of):
  source_path?: string,        // Direct mode (read-only, opens temporarily)
  source_doc_id?: string,      // Session mode (already-open doc)
  source_paragraph_index: number,    // body-paragraph index in source

  // Target side (Session mode required):
  doc_id: string,
  target_paragraph_index: number,

  // Splice config:
  position: "atStart" | "atEnd" | "afterText" | "beforeText",
  anchor?: string,             // required when position="afterText" / "beforeText"
  instance?: number,           // 1-based anchor occurrence (default 1)
  omath_index?: number,        // 0-based, default 0 (joint document-order across both source carriers)
  rpr_mode?: "full" | "omathOnly" | "discard",  // default "full"
  namespace_policy?: "lenient" | "strict"        // default "lenient"
}
```

Returns `Spliced 1 OMath block (...)` on success or structured `Error: splice_omath_from_source: ...` on failure (covers `sourceHasNoOMath` / `omathIndexOutOfRange` / `targetParagraphOutOfRange` / `anchorNotFound` / `namespaceMismatch`).

#### `splice_paragraph_omath_from_source` (paragraph-level batch, high-level)

Same surface as `splice_omath_from_source` minus `position` / `anchor` / `instance` / `omath_index` — splices ALL OMath blocks from source paragraph in source-document order, auto-deriving anchor for each from ~10 chars of source-text-context. Returns `Spliced N OMath block(s) into target_paragraph_index=K` or `Error: ...: context anchor not found for omath_index=I, snippet='...'` (with partial-success state remaining in target).

#### Tests

`Issue160SpliceOMathFromSourceTests` — 8 cases covering Direct/Session source modes, atEnd / afterText positions, missing-arg / out-of-range / no-OMath errors, batch mode, and rPr `.discard` mode.

#### Dependencies

- ooxml-swift bumped from `0.21.0` → `0.24.0` (required by new splice API)
- Full suite: 297 tests, 0 failures, 9 pre-existing skips

## [3.19.0] - 2026-05-04

### Fixed — `find_inline_math_gaps` caption detection (closes [#136](https://github.com/PsychQuant/che-word-mcp/issues/136))

Two-layer caption detection upgrade. Previous text-only heuristic produced both false negatives (`Figure 1` / `Tab. 1` / `表3-1` / `表　1` / `Caption`-styled body text) AND false positives (`Table reservations are required...` mistaken as caption).

**Layer 1 (primary)**: `Paragraph.style?.lowercased().contains("caption")` — Word's canonical OOXML signal. Catches `Caption` / `ImageCaption` / `TableCaption` etc.

**Layer 2 (fallback)**: 7 English prefixes + 9 CJK prefixes (incl. U+3000 ideographic space) + CJK no-separator regex `^[表圖图]\d` + label-only `表格` / `图表`. Digit-after-prefix guard rejects body sentences like `Table reservations...`.

`isLikelyTableCaption(_ text: String) -> Bool` → `(_ paragraph: Paragraph) -> Bool` (private → internal for `@testable`).

#### Document impact

- 「圖 1.1」「圖 1.2」 → Layer 2 CJK + U+0020 + digit ✓
- 「表 3.2」 → same path ✓
- Caption-styled paragraphs without 圖/表 prefix → Layer 1 catches via `style` ✓
- Body sentences "Table" / "Figure" → Layer 2 digit guard rejects ✓

PR [#157](https://github.com/PsychQuant/che-word-mcp/pull/157) (commit `b40d600`). 17 new tests in `Issue136CaptionDetectionTests.swift`.

### Fixed — `estimate_paragraph_for_page` structural weights v2 (closes [#142](https://github.com/PsychQuant/che-word-mcp/issues/142))

Pre-fix heuristic walked `doc.getParagraphs()` directly, treating each paragraph as `text.count + 1` chars. Three failure modes:

1. Tables silently skipped (`getParagraphs()` has `case .table: break` — correct semantically for paragraph-index purposes, but undercounts vertical space)
2. Inline images contributed ~2 chars (`flattenedDisplayText()` doesn't walk `Run.drawing`)
3. Display equations under-counted (OMath transliteration ~10 chars vs visual height 1.5-2 lines)

**Walker upgrade**: new `collectStructuralBlocks()` returning `[StructuralBlock]` enum (`.paragraph` / `.table` / `.imageOnlyParagraph(drawingCount:)` / `.displayEquationParagraph`). Body-paragraph blocks remain the indexable unit (`paragraph_index` semantics preserved).

**Per-block weights** (12pt document calibration):
- text paragraph: `text.count + 1` (unchanged)
- table: `tableRows × avgCellChars` (200/row fallback for empty layout-only)
- image: +200 chars per drawing
- display equation: 120 chars

**API additions** (additive, non-breaking):
- New `structural_breakdown` field with 9 sub-fields (paragraphs_with_text / tables_counted / tables_total_chars / image_only_paragraphs / image_chars_added / display_equations / equation_chars_added / estimated_total_chars / char_breakdown_method)
- `method` field: `"char_count_heuristic"` → `"char_count_heuristic_v2"` (callers can detect upgrade)

#### Document impact (concrete)

| Element | Pre-fix weight | Post-fix weight | Improvement |
|---|---|---|---|
| 23 figures | ~50 chars total | ~4600 chars | **~95×** |
| 14 tables | 0 (silently skipped) | ~1400 chars (cell-precise) | from 0 to detected |
| 18 display equations | ~10 chars | ~120 chars | ~12× |

Reviewer's "在第14頁，公式不一致" workflow now gets a usable page-to-paragraph mapping on formula-heavy document docs.

PR [#158](https://github.com/PsychQuant/che-word-mcp/pull/158) (commit `0f1bd60`). 6 new tests in `Issue142EstimateParagraphForPageStructuralWeightsTests.swift` + `Issue89` regression check (text-only fixtures unchanged, just `method` literal updated to `_v2`).

#### Backward compatibility

- `getParagraphs()` UNCHANGED — 30+ other callers (paragraph-index family, find_inline_math_gaps, etc.) unaffected
- `paragraph_count` semantics: still body-paragraph blocks only — `paragraph_index` math invariant preserved
- `chars_per_page` override path UNCHANGED
- Pre-existing #266 tests pass unchanged (only `method` literal v1→v2)

### Verification

- `swift build`: clean
- `swift test`: 289 pass, 9 pre-existing skips, 0 failures
- 1 P3 follow-up filed: [#159](https://github.com/PsychQuant/che-word-mcp/issues/159) (display-equation fixture limitation, non-blocking)

## [3.18.1] - 2026-05-03

### Fixed (transitive) — `search_text` includes inline OMath text content (auto-resolves [#272](https://github.com/PsychQuant/che-word-mcp/issues/272))

Transitive dependency bump only. `Package.resolved` pinned at `ooxml-swift v0.21.11` → `v0.22.1` ([release notes](https://github.com/PsychQuant/ooxml-swift/releases/tag/v0.22.1)). Closes [PsychQuant/ooxml-swift#210](https://github.com/PsychQuant/ooxml-swift/issues/210) which collapses the `Paragraph.getText()` vs `flattenedDisplayText()` divergence.

Effect on `che-word-mcp__search_text`: callers can now grep for inline math symbols (α / β / γ / θ / λ / t) that previously fell into silent zero gaps because the legacy `getText()` path stripped OMath. Position arithmetic now matches anchor-matching (`before_text` / `after_text`) paths.

No MCP source change. `Server.swift:10310` still calls `para.getText()`, but that method now delegates to the canonical text-extraction path.

#### Downstream

- **`<private-repo>#6`** (document 30 inline math symbols): unblocked from automation. Re-running `search_text "進行t檢定"` against `document.docx` para 324 now returns a match.
- **`PsychQuant/che-word-mcp#272`** (parent / mirror): auto-resolves.

#### How this release was made

`/idd-all #43 --cwd /Users/che/Developer/macdoc/packages/ooxml-swift` (cross-repo IDD orchestration v2.40.0). Closing summary at [ooxml-swift#210](https://github.com/PsychQuant/ooxml-swift/issues/210#issuecomment-4365430488).

## [3.18.0] - 2026-05-03

### Added — `insert_equation` argument-contract hardening (closes #105 #106 #107)

PR [#111](https://github.com/PsychQuant/che-word-mcp/pull/111) closes three sister tickets surfaced by `#98` verify follow-up:

- **#106 (P2)** — `insert_equation` no longer silently picks a winner when both `components` and `latex` are passed. The handler now returns a structured error before either parser runs:
  > `Error: insert_equation: pass either 'components' (JSON tree) OR 'latex' (LaTeX subset), not both`
- **#107 (P2)** — `display_mode` rejects non-boolean values (e.g., `"true"` string from a misconfigured agent caller). Pre-fix, `args["display_mode"]?.boolValue` returned `nil` for strings and silently fell back to `?? true`, routing inline-intent calls as display-mode. Post-fix:
  > `Error: insert_equation: display_mode must be a boolean true/false, not a string or other JSON type`
- **#105 (P3)** — `paragraph_index` schema description clarified to distinguish display-mode (body.children index) from inline-mode (top-level paragraph ordinal) per the post-#91 inline branch behavior. The dedicated handler-level guard `args["paragraphIndex"]!` replaces the now-unreachable defensive `guard case .paragraphIndex(let idx)` arm; the `InsertLocationError.inlineModeRequiresParagraphIndex` catch arm is removed.

#### BREAKING — 輸入驗證收緊（#106、#107）

上面兩項（#106、#107）不只是新增檢查，是**行為改變**：兩種過去會靜默成功的
呼叫，升級後會直接失敗。

- **同時傳 `components` 與 `latex`**：過去 handler 會靜默選一個執行（不報
  錯，也不告知呼叫者另一個參數被忽略）；升級後直接收到
  `Error: insert_equation: pass either 'components' (JSON tree) OR 'latex' (LaTeX subset), not both`，
  不產生任何公式。
- **`display_mode` 傳非布林值**（例如字串 `"true"` / `"false"`）：過去
  `args["display_mode"]?.boolValue` 對非布林值回傳 `nil`，靜默退回
  `?? true`（一律當成 display mode，不論呼叫者原意）；升級後直接收到
  `Error: insert_equation: display_mode must be a boolean true/false, not a string or other JSON type`，
  不再猜測呼叫者的意圖。

呼叫端若曾經（有意或無意）依賴上述兩種寬鬆行為，同樣的呼叫參數會從**過去
成功**變成**現在失敗**，需要改成正確型別、或兩者只傳一個，才能繼續運作。

#### What changed

- `Server.swift:8843` `insertEquation(args:)` — added two pre-check guards (components+latex conflict, display_mode strict-bool) before entering the existing parsing logic.
- `Server.swift:2521-2570` `insert_equation` tool schema — `description` documents the MCP-vs-lib `display_mode` default divergence (MCP defaults to true because agent callers normally want block equations); `paragraph_index` description split into display-mode + inline-mode semantics.
- `Server.swift` — removed unreachable `throw InsertLocationError.inlineModeRequiresParagraphIndex` and its catch arm (post-#98 the pre-check already returns early before that path is hit).

#### Tests

`Issue98InsertEquationLibBypassTests` extended with 6 new tests pinning the contract:

- `testInsertEquationRejectsComponentsAndLatexTogether` — runtime conflict-error
- `testInsertEquationRejectsStringDisplayMode` — runtime type-error for `"false"` string
- `testParagraphIndexSchemaDocumentsDisplayAndInlineOrdinals` — schema text contract
- `testDisplayModeSchemaDocumentsMCPDefaultDivergence` — MCP-vs-lib default note
- `testHandlerDocumentsDisplayAppendFallback` — append-at-end semantics doc-comment
- `testServerNoLongerThrowsOrCatchesDeadInlineModeRequiresParagraphIndex` — dead-code removal

Full suite: 243 → 249 tests, 0 failures, 9 pre-existing skips.

#### 6-AI verify findings addressed

PR went through 5 Claude reviewers + Codex (gpt-5.5 xhigh). Verdict: PASS with follow-up. 0 blocking, 5 P2 follow-up findings, 6 P3 nits. Six follow-up issues opened from the review:

- [#124](https://github.com/PsychQuant/che-word-mcp/issues/124) — sibling fail-open hardening (`paragraph_index` / `text_instance` / `into_table_cell.*` `intValue` accepts strings → silent default)
- [#125](https://github.com/PsychQuant/che-word-mcp/issues/125) — JSON null vs absent semantics for `latex` / `display_mode`
- [#126](https://github.com/PsychQuant/che-word-mcp/issues/126) — runtime regression test for #105 with `[paragraph, table/SDT, paragraph]` fixture
- [#127](https://github.com/PsychQuant/che-word-mcp/issues/127) — `paragraphIndex!` force-unwrap → defensive guard or narrowed type
- [#128](https://github.com/PsychQuant/che-word-mcp/issues/128) — schema "若搭配其他 anchor" phrasing alignment with #71 anchor whitelist
- [#129](https://github.com/PsychQuant/che-word-mcp/issues/129) — echo received value in argument-validation error messages

## [3.17.8] - 2026-05-01

### Fixed — `insert_equation` MCP tool now uses lib `InsertLocation` overload + structured errors (closes #98)

[#98](https://github.com/PsychQuant/che-word-mcp/issues/98) — `insert_equation` handler bypassed the lib `WordDocument.insertEquation(at: InsertLocation, latex:, displayMode:)` overload (added in #84/#91) and called the non-throwing `insertParagraph(_:at: Int)` overload directly. Three bug surfaces:

1. **Silent-clamp** on out-of-range `paragraph_index` — `insertParagraph(_:at: Int)` clamps to last paragraph (`Document.swift:266-270`). Tool reported success but inserted at the wrong location.
2. **Lib overload bypass** — handler self-built OMML and routed through `insertParagraph` for all anchor types instead of delegating to the lib overload that handles bounds-check + structured errors centrally.
3. **Inline mode structural bug** — handler always created a NEW `Paragraph(runs: [eqRun])` regardless of `display_mode`. Lib semantics (matching `#84`/`#91` design): inline mode appends OMML run to the EXISTING paragraph at `paragraph_index`.

#### What changed

`Server.swift:8843+` `insertEquation(args:)` handler refactored. Both `latex` and `components` invocation paths now use the same insertion mechanic:

- **OMML build**: both paths feed into `[MathComponent]` (via `parseLatex` or `parseMathComponent`), then `MathComponent.toOMML()` produces structurally correct OMML (e.g., `\frac{a}{b}` → `<m:f><m:num>a</m:num><m:den>b</m:den></m:f>`). The handler does NOT delegate to lib's `Document.insertEquation(at:latex:displayMode:)` overload because that internally uses `MathEquation` which is `@available(*, deprecated, ...)` flat output (Field.swift:301): emits `<m:r><m:t>processed_string</m:t></m:r>` (Word renders as plain text, not as a live equation), and worse, wraps in `<w:p>` for displayMode causing nested `<w:p><w:p>` invalid OOXML when used inside a Paragraph context.
- **Display mode insert**: build new `Paragraph` carrying the OMML, route through lib's throwing `insertParagraph(_:at: InsertLocation)` for centralized bounds-check + structured errors.
- **Inline mode insert**: handler-side append OMML run to the existing paragraph at `paragraph_index` (lib has no structured-OMML inline-append API). Bounds-check replicates lib's `topLevelParagraphCount` pattern (Document.swift:3990-3997).
- **Both paths set `eqRun.rawXML` AND `eqRun.properties.rawXML`** to match lib's #85 BLOCKING #2 pattern — post-cluster #99-#103 flatten walker sees freshly-inserted equations before the next save→reload cycle.
- **Catch chain extended** with two new arms:
  - `InsertLocationError.inlineModeRequiresParagraphIndex` → `Error: insert_equation: inline mode requires paragraph_index anchor`
  - `InsertLocationError.invalidParagraphIndex(idx)` → `Error: insert_equation: paragraph_index N out of range`
- **Pre-check added**: `!displayMode && paragraphIndex == nil` returns a clearer message than letting it fall through to `invalidParagraphIndex(body.children.count)`.
- Existing `Inserted equation (display mode: <bool>, <anchorInfo>)` success-message format preserved (CHANGELOG-stable substring contract).

#### BREAKING — inline mode semantics changed (both paths)

> **Pre-fix**: `insert_equation(display_mode: false, paragraph_index: 5)` inserted a NEW `Paragraph(runs: [eqRun])` at index 5.
>
> **Post-fix**: `insert_equation(display_mode: false, paragraph_index: 5)` appends the OMML run to the EXISTING paragraph at index 5 (matching lib's #84/#91 design intent for inline equations).

This applies to **both `latex` and `components` invocation paths** uniformly post-v2 unification.

**Migration for callers depending on the pre-fix "new paragraph for inline" behavior**:

- Use `display_mode: true` for "new paragraph containing equation" (display equation = new paragraph by definition)
- Or call `insert_paragraph` separately followed by `insert_equation` with the new paragraph's index

This is a structural correctness fix — the pre-fix behavior was a bug, not a backward-compat surface worth preserving.

#### Tests

- `Issue98InsertEquationLibBypassTests` (NEW): 7 tests pinning the post-fix contract:
  - `testInlineModeWithOutOfRangeIndexReturnsStructuredError` — inline + bad index → structured error
  - `testInlineModeWithoutParagraphIndexReturnsStructuredError` — inline + no anchor → structured error
  - `testDisplayModeWithOutOfRangeIndexReturnsStructuredError` — display + bad index → structured error (no silent clamp)
  - `testInlineModeWithValidIndexAppendsOMMLRunToExistingParagraph` — pins BREAKING new behavior for latex path (no new paragraph; OMML survives in runs/unrecognizedChildren)
  - `testComponentsPathSilentClampReplaced` — components path also rejects bad index
  - `testComponentsPathInlineModeAppendsToExistingParagraph` — pins BREAKING new behavior for components path (matches latex path post-v2)
  - `testLatexPathProducesStructuredOMMLForFraction` — saved doc must contain `<m:f>` (math fraction) for `\frac{a}{b}`, NOT deprecated MathEquation flat `(a)/(b)` — pins the OMML quality regression Codex caught in 6-AI verify

Full suite: 236 → 243 tests, 0 failures, 9 pre-existing skips.

#### 6-AI verify findings addressed

- **P1 (Codex)**: latex path was using lib's deprecated `MathEquation` flat output → handler now keeps `MathComponent` AST for both paths
- **P1 (Logic + Devil's Advocate + Codex)**: components path inline mode still created new paragraph → handler-side inline append unifies both paths
- **P2 (Devil's Advocate)**: bounds-check counter asymmetry between paths → both paths use same `topLevelParagraphCount` pattern post-v2
- **P2 (Devil's Advocate)**: test 4 weak assertion + hidden cluster #99-#103 dependency → strengthened to inspect either runs[].rawXML or unrecognizedChildren OMML

#### Reference

- Lib `MathComponent.toOMML()` produces structurally correct OMML (`Sources/OOXMLSwift/Models/MathComponent.swift`)
- Lib's deprecated `MathEquation` (Field.swift:301) — observed defective: truncates `\frac{a}{b}` → `(a)/(b` (missing `)`) AND emits nested `<w:p>` for displayMode
- Sibling cluster #99-#103 (shipped in v3.17.7) — bilateral mirror coverage for direct-child OMML

## [3.17.7] - 2026-05-01

### Changed — ooxml-swift dep bump 0.21.10 → 0.21.11 (transitive only, no MCP source changes)

Closes 5-issue cluster [PsychQuant/che-word-mcp#99](https://github.com/PsychQuant/che-word-mcp/issues/99) + [#100](https://github.com/PsychQuant/che-word-mcp/issues/100) + [#101](https://github.com/PsychQuant/che-word-mcp/issues/101) + [#102](https://github.com/PsychQuant/che-word-mcp/issues/102) + [#103](https://github.com/PsychQuant/che-word-mcp/issues/103) — bilateral mirror coverage for direct-child OMML at 4 wrapper positions, plus library-wide design principles.

#### Cluster scope

Pre-fix `Paragraph.flattenedDisplayText` and `Document.replaceInParagraphSurfaces` shared a symmetric blind spot: direct-child OMML (`<m:oMath>` / `<m:oMathPara>` not wrapped in `<w:r>`) was silently dropped at 4 wrapper positions:

- Position 1 (`<w:p>` direct child) — Pandoc `$$...$$` display math (#99)
- Position 2 (`<w:hyperlink>` direct child) — LaTeX→docx hyperlink-wrapped math (#100)
- Position 3 (`<mc:Fallback>` direct child) — Office.js fallback emit (#101)
- Position 4 nested wrapper (e.g. `<w:hyperlink><w:fldSimple>...<m:oMath>`) (#102)
- Plus #103 docstring sync (DA-5 docstring claimed mirror invariant; pre-fix that claim was broken in the OMML axis)

Real-world impact: anchor lookups against paragraphs containing display math silently 0-matched → `replace_text` / `insert_paragraph` / `insert_image_from_path` / `insert_caption` `before_text` / `after_text` failed to find paragraphs that contained inline math.

#### Two ooxml-swift artifacts land via this dep bump

- `7db7fe6` — `feat: bilateral mirror coverage for direct-child OMML at 4 wrapper positions`
- 2 NEW spec capabilities promoted to `openspec/specs/`:
  - `ooxml-paragraph-text-mirror` — defines mirror invariant + `ReplaceResult` informative refusal contract
  - `ooxml-library-design-principles` — Correctness primacy + Human-like operations as foundational normative invariants for all `ooxml-swift` mutators

#### MCP impact

- `replace_text` (and other anchor-lookup tools using `findBodyChildContainingText`) — now find paragraphs containing direct-child OMML at all 4 wrapper positions
- NEW `ReplaceResult` enum (in `OOXMLSwift`) — public type carrying `.replaced(count:)` / `.refusedDueToOMMLBoundary(occurrences:)` / `.mixed(replacedCount:, refusedOccurrences:)` cases. The boundary-detection variant (new public `WordDocument.replaceTextWithBoundaryDetection` API) refuses replacements crossing OMML boundaries with informative occurrence info instead of producing structurally valid but semantically incorrect output.
- Existing `replace_text` MCP tool unchanged in this release (remains backward-compatible); future MCP-layer adapter to expose `replaceTextWithBoundaryDetection` semantics tracked separately.

#### Mirror invariant — asymmetric by design

`flattenedDisplayText` and `replaceTextWithBoundaryDetection` walk the same wrapper surfaces and detect direct-child OMML at the same 4 positions, but diverge on detected OMML — by design:

- Reads include OMML `visibleText` (anchor lookup universe extends to math)
- Writes treat OMML as opaque structural units (refuse cross-OMML mutation rather than silently delete equations or produce visible artifacts like `"see δref X"`)

#### Verification

Spectra change `flatten-replace-omml-bilateral-coverage` (now archived). 16 new tests in `Issue99FlattenReplaceOMMLBilateralTests`. ooxml-swift suite: 813 → 829 tests, 0 failures, 1 pre-existing skip. Round-trip fidelity matrix-pin unchanged (Decision 4 raw passthrough preserved).

#### Tests

- ooxml-swift: 813 → 829 (+16 sub-tests)
- che-word-mcp: 236 passing (no new MCP tests, pure transitive bump)

Backward compatible. Strict superset of pre-fix behavior.

## [3.17.6] - 2026-04-30

### Changed — ooxml-swift dep bump 0.21.9 → 0.21.10 (transitive only, no MCP source changes)

Closes [PsychQuant/che-word-mcp#271](https://github.com/PsychQuant/che-word-mcp/issues/271) — `update_all_fields` returned silent no-op (`"no SEQ fields found"`) on docs containing valid SEQ paragraphs at body top level when the fldChar block was emitted in **canonical 5-run form** (each `<w:fldChar>` / `<w:instrText>` / `<w:t>` in its own `<w:r>` sibling — what DocxReader produces post-roundtrip and what native Word always emits). Pre-fix worked only on in-memory `wrapCaptionSequenceFields` output before save.

#### Form-level vs container-level distinction

This fix is **form-level** (baked vs canonical fldChar emission), orthogonal to v3.17.5's #268 **container-level** fix (`.table` / `.contentControl` recursion). The two address independent walker dimensions.

#### Two ooxml-swift commits land via this dep bump

- `a579d68` — `fix: FieldParser detects canonical 5-run fldChar form` — two-phase parse: Phase-1 baked form (existing) + Phase-2 `parseFiveRunSpan` state machine (idle → seenBegin → seenInstrText → seenSeparate → seenCached → emit). Probes BOTH `Run.rawXML` AND `Run.rawElements` (DocxReader stores fldChar/instrText as `RawElement` per allowlist `recognizedRunChildren = ["rPr", "t", "drawing", "oMath", "oMathPara"]`).
- `2e3096f` — `fix: canonical-form cached run rawXML splice + P1 verify follow-up` — Logic + Devil's Advocate runtime test surfaced a P1: the first canonical-branch implementation only mutated `Run.text`, but `Run.toXML()` short-circuits on non-nil rawXML — would silently no-op rewrite while reporting populated counter dict. Fixed via new `rewriteCanonicalCachedText` helper that splices new value into embedded `<w:t>` while preserving `<w:rPr>` siblings and `xml:space="preserve"`, AND keeps `Run.text` in sync.

#### MCP impact

- `update_all_fields` → now finds and updates SEQ fields in canonical 5-run form (post-roundtrip / native Word emission). Previously only worked on in-memory `wrapCaptionSequenceFields` output before save.
- `list_captions` → benefits transitively via shared `FieldParser`.

#### Verification

6-AI ensemble verify (5 Claude + Codex gpt-5.5 xhigh) — 4 PASS / 2 WARN / 0 BLOCK. Production reproducer (rescue-swift-v317.docx via DocxReader path) confirmed working. P1 sub-bug surfaced and fixed in-scope. 5 P3 follow-ups filed in ooxml-swift (#29 SEQ Table coverage / #30 multi-paragraph counter / #31 multi-SEQ same paragraph / #32 DoS hardening / #33 discriminator invariant). Verify report: [comment-4346442620](https://github.com/PsychQuant/che-word-mcp/issues/271#issuecomment-4346442620). Closing summary: [comment-4348201118](https://github.com/PsychQuant/che-word-mcp/issues/271#issuecomment-4348201118).

#### Tests

- ooxml-swift: 813 tests, 0 failures, 1 pre-existing skip (was 809 → 813, +4 sub-tests in `Issue104FieldParserCanonicalFormTests`)
- che-word-mcp: 236 passing (no new MCP tests, pure transitive bump)

Backward compatible. Strict superset of pre-fix behavior.

## [3.17.5] - 2026-04-30

### Changed — ooxml-swift dep bump 0.21.8 → 0.21.9 (transitive only, no MCP source changes)

Triple release of [PsychQuant/che-word-mcp#265](https://github.com/PsychQuant/che-word-mcp/issues/265) + [PsychQuant/che-word-mcp#267](https://github.com/PsychQuant/che-word-mcp/issues/267) + [PsychQuant/che-word-mcp#268](https://github.com/PsychQuant/che-word-mcp/issues/268), all lib-only fixes verified by 6-AI ensemble (5 Claude reviewers + Codex gpt-5.5 xhigh).

#### #265 — `Comment.paragraphIndex` linker uses flat-paragraph counter (observable behavior change)

`DocxReader`'s comment-link pass previously wrote `Comment.paragraphIndex = body.children.enumerated() index`. With the new flat-paragraph counter walker (mirrors `Document.collectTopLevelParagraphs`), the invariant `comment.paragraphIndex == getParagraphs().firstIndex { contains commentId }` now holds for all body layouts.

**MCP impact**: `list_comments` `paragraph_index` field now consistently 0-indexed against `get_paragraphs()` flat list, regardless of how many tables / SDTs precede the commented paragraph. Pre-fix off-by-N (where N = number of non-paragraph BodyChild siblings before the commented paragraph). Callers using documented `get_paragraphs()[paragraph_index]` pattern: now correct. Callers manually compensating with `paragraph_index - 1` (or `- N`) to work around the bug: **will over-correct** and need to remove their compensation.

#### #267 — `wrap_caption_seq` SEQ run inherits source `position` (caption visual format fix)

Pre-fix caption like 「圖 4-1：xxx」 became 「圖 4-：xxx1」 after `wrap_caption_seq` because the new SEQ run had `position = nil` while source-loaded `preText` / `postText` had `position > 0`. `Paragraph` emit bifurcates by position field — positioned section vs legacy post-content section — so SEQ landed at end of paragraph instead of spliced at match position.

**MCP impact**: `wrap_caption_seq` now produces visually-correct captions on real Word docs (where source-loaded paragraphs have `position > 0` runs). The pre-existing test pattern used `Paragraph(text: "...")` (which produces `position = nil`) and shared the legacy emit path — bug only visible on real docx data.

**Known incompleteness**: `insert_bookmark=true` × source-loaded paragraph still has the same gap on `bookmarkStart`/`bookmarkEnd` markers (filed as **PsychQuant/ooxml-swift#24**). Default `insert_bookmark=false` unaffected.

#### #268 — `update_all_fields` traverses `.table` and `.contentControl` containers

Pre-fix body loop only processed top-level `.paragraph` BodyChild — silently skipped `.table` and `.contentControl(_, children:)`. SEQ fields anchored inside table cells or block-level SDTs were never updated, returning `update_all_fields completed: 0 SEQ fields found` for document docs (where caption paragraphs commonly live inside the table they describe). Same gap that #68 (v0.20.6) closed for `findBodyChildContainingText`.

**MCP impact**: `update_all_fields` now finds and updates SEQ fields inside body-level table cells / block-level SDT children — automates the "User opens Word → Ctrl+A → F9" workflow step for document pipelines. Heading-count semantics: only top-level direct `.paragraph` body children count toward chapter-reset (container-nested headings do NOT trigger SEQ resets — conservative choice documented and pinned by test).

**Known incompleteness** (filed as follow-ups):
- **PsychQuant/ooxml-swift#25** — header / footer / footnote / endnote SEQ scans still walk flat `.paragraphs` view (drops `.table` / `.contentControl` siblings). SEQ inside header/footer table cells, footer SDT children, footnote/endnote tables still silently skipped.
- **PsychQuant/ooxml-swift#26** — `FieldParser.parse(paragraph:)` only walks `para.runs[*].rawXML`. Misses `para.contentControls` (inline SDT containing fields), `para.hyperlinks[*].runs[*].rawXML`, `para.fieldSimples` (`<w:fldSimple>` wrappers), `para.alternateContents[*].fallbackRuns[*].rawXML`. Same recipe as #92's OMML wrapper-paths fix.
- **PsychQuant/ooxml-swift#209** — verify-with-user-fixture: real document docx roundtrip test (no fixture from <private-repo>#5).

Plus **PsychQuant/ooxml-swift#28** — refactor follow-up: extract `BodyChildVisitor` protocol to dedupe 5+ near-identical body-children walkers (consensus P3 from regression + devils-advocate reviewers).

#### Test status

- ooxml-swift suite: 805 → 809 (+4 from #268 only — #265 and #267 add tests under their own test files which were counted separately in 791→796→800→805 progression). 0 failures, 1 pre-existing skip.
- che-word-mcp suite: 236 passing (no new MCP tests, no regressions, 9 pre-existing skips).
- Backward compatible (except #265 documented behavior change).

## [3.17.4] - 2026-04-29

### Changed — ooxml-swift dep bump 0.21.7 → 0.21.8 (transitive only, no MCP source changes)

Paired release of [PsychQuant/che-word-mcp#91](https://github.com/PsychQuant/che-word-mcp/issues/91) + [PsychQuant/che-word-mcp#92](https://github.com/PsychQuant/che-word-mcp/issues/92), both lib-only post-#85 verify follow-ups.

#### #91 — `insertEquation` inline-mode error semantics

`WordDocument.insertEquation(at: InsertLocation, latex:, displayMode:)` previously silently no-op'd or accepted out-of-bounds indices in two failure classes. Both now surface dedicated `InsertLocationError` cases:

- `InsertLocationError.inlineModeRequiresParagraphIndex` — thrown when inline mode is requested with `.atEnd` / `.bookmark` / `.contentControlByTag` etc.
- `InsertLocationError.invalidParagraphIndex(Int)` — thrown when `paragraphIndex` is negative or `≥ topLevelParagraphCount`

**MCP impact**: `insert_equation` calls with `paragraph_index` out of bounds, or with anchors that are semantically invalid for inline math, now return structured errors instead of silent fallthrough/no-op. Same v3.15.x family `Error: <tool>: <body>` prefix discipline.

#### #92 — `flattenedDisplayText` OMML wrapper-path coverage

`Paragraph.flattenedDisplayText()` walked OMML in the top-level `runs` loop only after #85's v0.21.5 fix. The 3 sibling surface paths (`hyperlinks[].runs` / `fieldSimples[].runs` / `alternateContents[].fallbackRuns`) used `runs.map { $0.text }.joined()` and silently dropped any `<m:oMath>` inside those wrappers.

Solution: extracted the OMML walk into `flattenRunsWithOMML(_:)` private static helper at `Sources/OOXMLSwift/Models/InsertLocation.swift:310-320` and routed all 4 wrapper paths through it. `contentControls` path remains on its `flattenContentControlText` helper (different recursion strategy, established in #63). Cheap `raw.contains("oMath")` short-circuit avoids `OMMLParser` invocation on plain runs.

**MCP impact**: anchor lookups (`replace_text` / `insert_paragraph` / `insert_image_from_path` / `insert_caption` `before_text`/`after_text`) against paragraphs containing inline math inside hyperlink/fldSimple/AC fallback wrappers now succeed where they previously silently 0-matched. Strict superset of pre-fix behavior — anchors that previously found text continue to find it.

#### Follow-ups filed (out of v3.17.4 scope)

Devils-advocate verify of #92 surfaced 4 sibling bugs at neighboring container levels (DA-1..DA-4) + 1 docstring qualifier (DA-5). Filed as #99-#103 for separate disposition. NOT regressions introduced by v3.17.4.

#### Test status

- 236 passing (no new MCP tests, no regressions, 9 pre-existing skips)
- Backward compatible

## [3.17.3] - 2026-04-29

### Changed — ooxml-swift dep bump 0.21.6 → 0.21.7 (transitive only, no MCP source changes)

Pure dep bump exposing the public anchor lookup API from [PsychQuant/ooxml-swift#86](https://github.com/PsychQuant/che-word-mcp/issues/86):

- `WordDocument.findBodyChildContainingText(_:nthInstance:)` is now `public` (was `private`)
- `WordDocument.bodyChildContainsText(_:needle:)` is now `public static` (was `private static`)
- `WordDocument.tableContainsText(_:needle:)` is now `public static` (was `private static`)

#### Why this matters for MCP consumers

External Swift SPM consumers (rescue scripts, dxedit CLI, third-party tooling) previously had to reimplement anchor lookup with diverging semantics:
- Some skipped `.contentControl(_, children:)` recursion
- Some skipped `.table` cell traversal (pre-#68 default)
- Some used different `nthInstance` counting rules (top-level body child vs flattened paragraph)

Now they can call the canonical `WordDocument.findBodyChildContainingText` directly, getting *exactly* what `che-word-mcp`'s `insert_paragraph` / `insert_image_from_path` / `insert_caption` etc. tools see when they resolve `after_text` / `before_text` anchors.

#### Internal cleanup follow-up

The MCP layer (`Server.swift`) currently has its own `anchorIndex` resolution helpers that mirror parts of the lib's logic. A future internal refactor can de-duplicate by routing those helpers through the now-public `WordDocument.findBodyChildContainingText`. Out of scope for this dep bump; will be tracked as a separate refactor issue if/when it surfaces friction.

#### Test status

236 tests passing (0 failures, 9 pre-existing skips). No new tests added; no regressions surfaced by ooxml-swift dep bump.

#### Backward compatibility

Pure additive (private → public visibility change). No API removals, no behavioral changes for existing callers. Backward compatible.

## [3.17.2] - 2026-04-29

### Changed — ooxml-swift dep bump 0.21.2 → 0.21.6 (transitive only, no MCP source changes)

Pure dep bump pulling in 4 ooxml-swift releases worth of hardening + new APIs. No MCP tool surface changes; behavior is mostly identical for typical callers, with new typed errors surfacing on edge cases (malicious input, dirty fallback edits) and 2 deprecation warnings firing on previously-supported lossy mutation APIs.

#### v0.21.3 — XML hardening (closes [PsychQuant/ooxml-swift#7](https://github.com/PsychQuant/ooxml-swift/issues/7))

- DTD reject — pre-scans document XML for `<!DOCTYPE` and throws `XMLHardeningError.dtdNotAllowed` (OOXML disallows DTD; no false positives on legitimate input)
- 64KB attribute-value cap — throws `XMLHardeningError.attributeValueTooLarge(name:limit:)` on multi-MB `mc:Ignorable` payloads (DoS amplification defense)
- SAX-based root-element attribute parsing — handles `<wordml:document>` / default-namespace docs without regression to original #56 bug
- Attribute-name whitelist on emit — throws `XMLHardeningError.invalidAttributeName(name:)` instead of letting malformed names from source transit to Writer output

#### v0.21.4 — roundtrip loud-fail (closes [PsychQuant/ooxml-swift#6](https://github.com/PsychQuant/ooxml-swift/issues/6))

- `AlternateContent.fallbackRunsModified` dirty flag — throws `RoundtripError.unserializedFallbackEdit(position:)` when in-memory fallbackRuns mutation isn't propagated to rawXML. Closes the #56 silent UX failure where `replace_text` reported success but disk write was stale.
- `Run.commentIds` `@available(*, deprecated)` with migration guidance to `commentRangeMarkers` (single source of truth since Phase 4). Stored `commentIds` no longer populated by Reader since v0.21.4; full removal scheduled for v0.22.

#### v0.21.5 — insertEquation flexibility (closes [PsychQuant/che-word-mcp#84 #85](https://github.com/PsychQuant/che-word-mcp/issues/84))

- New `Document.insertEquation(at: InsertLocation, ...)` overload — replaces the legacy `at: String` paragraph-text resolver with the unified InsertLocation enum. The String overload is `@available(*, deprecated)` until v0.22.
- `flattenedDisplayText` extension covers OMML — anchor-text resolution (used by `insertEquation`, `insert_paragraph` `after_text` / `before_text`) now traverses display-mode equations and surfaces their visible text. Previously, insert calls anchored on text inside equations would fail with `textNotFound`.

#### v0.21.6 — mutation surface fix (closes [PsychQuant/ooxml-swift#5](https://github.com/PsychQuant/ooxml-swift/issues/5))

- `Hyperlink.text` setter `@available(*, deprecated, message: "Mutates runs destructively (loses formatting / rawElements). Use .runs directly to preserve formatting; assign a single Run to replace, append/insert Runs to extend.")` — pre-fix, calling `hyperlink.text = "new"` discarded all `RunProperties` (bold/italic/color/font/size/rStyle) and `Run.rawElements` (e.g., embedded VML). Removal scheduled for v0.22.
- Position field cascade `Int = 0` → `Int? = nil` across 13 typed-child models (`Hyperlink`, `Run`, `AlternateContent`, `FieldSimple`, `Field`, `ParagraphChildMarkers` + subtypes). Tri-state semantics: `nil` (unset, new mutations), `0` (legacy front-pinned default — preserved for backward compatibility), `> 0` (explicit ordering from XML round-trip). 27 Paragraph.swift sites bulk-transformed via `(position ?? 0) > 0` patterns.
- `Run.toXMLThrowing` autosense for `xml:space="preserve"` — fires only when text starts/ends with whitespace OR contains consecutive whitespace runs. Avoids attribute bloat on the common case.

#### Plus 3 unreleased docs commits on ooxml-swift main

- [PsychQuant/ooxml-swift#17](https://github.com/PsychQuant/ooxml-swift/issues/17) — Bidirectional reference comments at both `needsPPr` emit gates pointing to `Issue4PPrRegressionGuardTests.testEmptyPPrSelfClosingProducesNoUnrecognizedAndDropsEmptyBlock` (lock-in test for drop-empty-pPr invariant)
- [PsychQuant/ooxml-swift#15](https://github.com/PsychQuant/ooxml-swift/issues/15) — Pattern divergence documented at both walker sites (parseRun's function-local `recognizedRunChildren` vs parseParagraph's static `walkerPreConsumed` — different mental models, complementary mechanisms)
- [PsychQuant/ooxml-swift#14](https://github.com/PsychQuant/ooxml-swift/issues/14) — Foreign-namespace pPr asymmetry documented at `parseParagraphProperties` consumer (`<x:pPr xmlns:x="other-ns">` is silently dropped — intentional conservative response to spec-illegal input)

#### Test status

236 tests passing (0 failures, 9 pre-existing skips). No new tests added; no regressions surfaced by ooxml-swift dep bump.

#### Backward compatibility

- Deprecation warnings: `Hyperlink.text` setter, `Run.commentIds` (both fire only when callers actively use the lossy/legacy API; no behavioral change unless caller writes to those properties)
- New typed errors: `XMLHardeningError.*` (only on malicious/malformed input), `RoundtripError.unserializedFallbackEdit` (only on dirty AlternateContent edits) — code that previously silently lost data now throws fail-fast
- No API removals (all v0.21.x deprecations queued for v0.22)

## [3.17.0] - 2026-04-28

### Added — wrap_caption_seq MCP tool (Refs #62)

Phase 2 of the cross-repo `wrap_caption_seq` work — exposes the lib API (ooxml-swift v0.21.0 `WordDocument.wrapCaptionSequenceFields`) as an MCP tool. Phase 1 shipped the lib in v3.16.2. This release wires the MCP wrapper.

#### Real-world need

Documents pasted from external sources (LaTeX-converted Word, Google Docs, Pandoc) carry caption numbering as **plain text** instead of real Word SEQ fields. As a result, `insert_table_of_figures` / `insert_table_of_tables` produce empty TOFs because there are no SEQ fields to scan. `wrap_caption_seq` rescues these documents in one bulk pass: regex-match the caption text, replace the numeric portion with a real SEQ field whose `cachedResult` preserves the user-typed numeral.

#### Tool surface

```jsonc
{
  "name": "wrap_caption_seq",
  "args": {
    "doc_id":            "p1",                         // required
    "pattern":           "圖 4-(\\d+)：",                // required — regex with EXACTLY ONE capture group
    "sequence_name":     "Figure",                     // required — SEQ identifier (matches insert_caption / list_captions)
    "format":            "ARABIC",                     // optional — ARABIC | ROMAN | ALPHABETIC (default ARABIC)
    "scope":             "body",                       // optional — body | all (default body; all → scope_not_implemented in v3.17.0)
    "insert_bookmark":   false,                        // optional — opt-in bookmark wrap
    "bookmark_template": "fig${number}"                // required when insert_bookmark=true; must contain literal ${number}
  }
}
```

Returns JSON with snake_case keys:

```json
{
  "matched_paragraphs":  3,
  "fields_inserted":     3,
  "paragraphs_modified": [0, 1, 2],
  "skipped":             []
}
```

Each `skipped` entry carries `paragraph_index` + `reason` (e.g. `"already wraps SEQ Figure"`). Top-level `paragraphs_modified` indices are body.children-relative — same convention as `insert_paragraph`.

#### Idempotency contract

Re-running on the same document reports already-wrapped paragraphs in `skipped` with `reason: "already wraps SEQ <name>"` and never double-wraps. Detection covers BOTH typed `FieldSimple` SEQ emissions AND `Run.rawXML`-embedded 5-run `<w:fldChar>` blocks. The lib's match-counter inlines existing SEQ `cachedResult` digits when matching, so the regex still recognizes wrapped captions on re-runs.

#### Pre-mutation validation (Error: wrap_caption_seq: ...)

All preconditions checked BEFORE document mutation, returning `"Error: wrap_caption_seq: <body>"` per #70 tool-prefix convention:

- `pattern failed to compile: <NSError reason>`
- `pattern must contain exactly one capture group, got <N>`
- `format '<X>' not recognized. Valid: ARABIC / ROMAN / ALPHABETIC.`
- `scope '<X>' not recognized. Valid: body / all.`
- `bookmark_template required when insert_bookmark is true`
- `bookmark_template must contain literal '${number}' placeholder, got '<X>'`
- `scope_not_implemented: all (Phase 1 ships .body only; .all lands in v3.17.x)`

`doc_id` not opened throws `WordError.documentNotFound` per existing convention.

#### Phase 1 scope deferral

`scope: "all"` (cross-container — headers/footers/footnotes/endnotes) returns `Error: wrap_caption_seq: scope_not_implemented: all` and lands in v3.17.x alongside an integration test. The Phase 1 `body` walk does already recurse into `.table` (rows × cells × paragraphs + nestedTables) and `.contentControl(_, children:)` (recursive).

#### Bookmark wrap (opt-in)

Default off — passing 23 plain captions through with `insert_bookmark: false` adds zero bookmarks (avoids polluting `list_bookmarks`). When on, `bookmark_template` MUST contain literal `${number}` placeholder; the captured numeric replaces it (e.g. `fig${number}` → `fig7` for `Figure 7.`).

#### Tests

5 sub-tests in `Issue62WrapCaptionSeqTests`:
- `testWrapCaptionSeqEndToEndOnThreeFigureCaptions` (Scenario 1)
- `testWrapCaptionSeqIdempotentReRun` (Scenario 2)
- `testWrapCaptionSeqRejectsZeroCaptureGroupPattern` (Scenario 3, exact error string)
- `testWrapCaptionSeqRejectsBookmarkTrueWithoutTemplate` (Scenario 5)
- `testWrapCaptionSeqAfterCallEnablesUpdateAllFieldsAndTOF` (end-to-end value test)

Suite: `231 → 236` (+5, 0 fail / 9 skip). No ooxml-swift dep bump (still v0.21.0 from v3.16.2).

#### Backward compatibility

Pure addition. No tool removed, no schema change to existing tools, no error-message format change. New tool name `wrap_caption_seq`; dispatcher chain unchanged for all other cases.

## [3.16.2] - 2026-04-28

### Changed — bump ooxml-swift dep 0.20.5 → 0.21.0 (Refs #62 #68)

Pure dep bump; no MCP-layer source changes. Picks up two ooxml-swift fixes that surface transparently to MCP callers via the existing tool dispatch:

#### #68 — text anchor lookup recurses into table cells + block-level SDT (ooxml-swift v0.20.6)

`InsertLocation.findBodyChildContainingText` now traverses `.table` (rows × cells × paragraphs + nestedTables) and `.contentControl(_, children:)` (recursive). Pre-fix anchor text inside a table cell or block-level `<w:sdt>` was silently skipped → `textNotFound` thrown even though the text was present.

**MCP impact** — `insert_paragraph` / `insert_image_from_path` / `insert_equation` / `insert_caption` calls using `before_text` / `after_text` now succeed when the anchor text lives inside a table cell or block-level SDT (common in document docs with figure/table captions inside table cells). Returned position is the **top-level** `body.children` index of the containing table/SDT — insert lands at body level adjacent to the entire structure, not inside cells. Use `into_table_cell` for inside-cell inserts.

Also picks up empty-needle guard: passing `before_text: ""` / `after_text: ""` now returns `textNotFound` instead of silently inserting at index 1.

#### #62 — wrapCaptionSequenceFields lib API available (ooxml-swift v0.21.0)

`WordDocument.wrapCaptionSequenceFields(...)` is now linked into the binary. **Not yet exposed as an MCP tool** — the `wrap_caption_seq` MCP wrapper ships in v3.17.0 (Phase 2 of the cross-repo work). Existing MCP tools are unaffected.

### Tests

Suite unchanged: `231 → 231` (0 fail / 9 skip). Dep bump is exercised end-to-end via the existing test surface; ooxml-swift itself ships 716 tests of which 10 cover the #62 lib API and 10 cover the #68 traversal fix.

### Backward compatibility

Strict superset of v3.16.1 behavior. The only externally observable change is that previously-`textNotFound` calls (anchor text in table cells / block SDT) now succeed. No tool removed, no schema change, no error-message format change.

## [3.16.1] - 2026-04-28

### Changed — anchor-presence whitelist drift prevention (Refs #80)

Pure refactor; no runtime behavior change. Closes #80 forward-looking risk surfaced during /idd-verify of #71 (security + devil's advocate).

#### Pre-fix risk

`anchorPresence` static dict (7 anchor name → predicate map at `Server.swift:58`) was synced manually with 4 per-tool literal anchor arrays at lines ~6649 / ~7897 / ~8829 / ~12181. Future PR adding new anchor to one tool's call-site array but forgetting `anchorPresence` → `detectPresentAnchors` silently skips unknown name → conflict-detection regresses to silent priority winner for that anchor. NO drift in v3.16.0; risk forward-looking only.

#### Fix

- New `static let toolAnchorWhitelists: [String: [String]]`: single source of truth keyed by MCP tool name (snake_case) → accepted anchor list.
- New `detectPresentAnchors(_:tool:)` overload: looks up dict, delegates to existing `(args, anchors:)` overload. Defensive: unknown tool returns `[]`.
- 4 conflict-detection call sites switched to `(args, tool: "insert_paragraph")` form, replacing duplicated literal arrays.
- 4 new tests in `AnchorDXConsistencyTests`:
  - `testToolAnchorWhitelistsSubsetOfAnchorPresence` — invariant: every name in any tool's whitelist must exist in `anchorPresence.keys`. Catches the documented drift mode.
  - `testToolAnchorWhitelistsCoversFourTargetTools` — pin: dict must cover exactly the 4 #61-target tools.
  - `testDetectPresentAnchorsByToolMatchesByExplicitAnchors` — overload parity.
  - `testDetectPresentAnchorsByUnknownToolReturnsEmpty` — defensive.

Old `(args, anchors:)` overload preserved (no breaking change to API surface). Doc note added recommending the new `(tool:)` overload for #61-target tools.

Suite: `227 → 231` (+4, 0 fail / 9 skip). No `ooxml-swift` dep bump (still v0.20.5).

#### Out of scope (follow-up surfaces)

Verify-80 Devil's Advocate flagged two remaining drift surfaces NOT closed by this refactor:
- Schema descriptions in `inputSchema.properties.*.description` text still hardcode anchor names (3rd duplicate copy)
- Dispatcher `if let / else if let` chain at handlers (lines ~5698 / 5776 / 5854 / 6128) reads `args["anchor_name"]` directly, not via dict

Removing an anchor from `toolAnchorWhitelists` would silently disable conflict detection but the dispatcher would still process it. These are pre-existing risks, not introduced by this PR. Track as separate enhancement if pursued.

## [3.16.0] - 2026-04-28

### Changed — Bundle B anchor DX consistency (Refs #70 #71 #72)

**BREAKING (input validation only)** — three coordinated MCP-layer changes across the 4 `#61`-target tools (`insert_paragraph` / `insert_equation` display mode / `insert_image_from_path` / `insert_caption`). Behavior change ONLY for callers passing 2+ anchors or explicit `text_instance` ≤ 0; single-anchor and omitted-text_instance paths unchanged.

Spectra change: `anchor-dx-consistency`. SemVer rationale (minor not major): no schema break, no tool removal, no required-param additions — restricting previously-undefined behavior (silent priority order was an implementation detail that leaked, never documented as contract). See `openspec/changes/anchor-dx-consistency/design.md` *Cross-cutting: backward-compat note + SemVer rationale* for full reasoning.

#### #71 (behavior) — silent priority on conflicting anchors → structured error

Pre-fix: `insert_paragraph(after_text="foo", index=3)` silently picked `after_text` per a hardcoded priority chain and ignored `index`. AI callers got a misleading "success" message and assumed both args were honored.

Post-fix: returns `"Error: insert_paragraph: received conflicting anchors: after_text + index. Specify exactly one."` (anchors alphabetically sorted). Same pattern applied to all 4 tools. New static helper `WordMCPServer.detectPresentAnchors(_:anchors:)` with per-anchor type-aware predicates — JSON `null` and wrong-type values do NOT count as present (matches existing dispatcher semantics).

Per-tool anchor sets:

| Tool | Anchor set |
|---|---|
| `insert_paragraph` | `into_table_cell` / `after_image_id` / `after_text` / `before_text` / `index` |
| `insert_equation` (display mode) | `into_table_cell` / `after_image_id` / `after_text` / `before_text` / `paragraph_index` |
| `insert_equation` (inline mode) | _no anchors accepted_ — pre-existing v3.15.1 rejection unchanged |
| `insert_image_from_path` | `into_table_cell` / `after_image_id` / `after_text` / `before_text` / `index` |
| `insert_caption` | `paragraph_index` / `after_image_id` / `after_table_index` / `after_text` / `before_text` |

Modifiers (`text_instance`, `position`, `style`) are NOT anchors and don't count toward conflict.

`insert_caption`'s pre-existing `anchorCount == 1` check is replaced by the unified helper-based check. Side effect: zero-anchor error format changed from `"Error: exactly one of paragraph_index / ... must be provided (got N)"` to `"Error: insert_caption: at least one anchor required (...). Specify exactly one."` — semantically identical, format aligned with new convention.

#### #72 (validation) — `text_instance ≤ 0` rejected when explicitly specified

Pre-fix: schema accepted any Int; explicit `text_instance: 0` or negative passed through to lib without validation.

Post-fix: explicit `text_instance < 1` returns `"Error: <tool>: text_instance must be ≥ 1, got <N>."` Omitted `text_instance` continues to default to `1` (silent — that's coalescing, not user input). Reason: `instance: 0` has no defined lib semantics ("zeroth match" is undefined); rejecting pushes callers toward the documented contract.

#### #70 (DX) — tool-prefix all `return "Error: ..."` lines in 4 tools

Pre-fix: half of error paths used `throw WordError.*` (structured, gets tool name from caller's catch handler at `dispatch()` level); the other half used raw `return "Error: ..."` strings (no tool identifier). When 5 tools all returned `"Error: text 'foo' not found"` an AI parsing the response couldn't tell which call failed.

Post-fix: all 32 `return "Error: ..."` lines in the 4 `#61`-target tools rewritten as `"Error: <tool>: <body>"`. `throw WordError.*` paths unchanged.

Examples:
- `"Error: text 'foo' not found (instance 1)"` → `"Error: insert_paragraph: text 'foo' not found (instance 1)"`
- `"Error: image rId 'rId99' not found"` → `"Error: insert_image_from_path: image rId 'rId99' not found"`
- `"Error: into_table_cell requires all three fields"` → `"Error: insert_equation: into_table_cell requires all three fields"`

**Scope deliberately limited to 4 tools.** The remaining 41 `return "Error: ..."` lines elsewhere in `Server.swift` (~50 unfamiliar handlers) are tackled by a separate `error-prefix-sweep` follow-up change. Rationale in design §3 *Phasing*: bundling them would push past the 15-task scope guideline and risk subtle handler-name mistakes.

#### Tests

`AnchorDXConsistencyTests.swift` — 25 new sub-tests:
- 9 helper unit tests (presence detection, null / wrong-type / modifier exclusion, whitelist)
- 4 conflict-rejection integration tests (across 4 tools, including the alphabetical-sort 3-anchor case)
- 4 backward-compat happy-path tests (single anchor still dispatches; insertEquation inline rejection preserved; modifier params don't count)
- 6 `text_instance` validation tests (explicit 0 / -1 / -3 across 4 tools + 1 omitted-default)
- 1 grep-based regression pin asserting zero un-prefixed `return "Error: ..."` lines in the 4 target tools

Suite: `201 → 227` (+26, 0 fail / 9 skip). No `ooxml-swift` dep bump (still v0.20.5).

#### Verify-71 hot-fix (2026-04-28)

Devil's Advocate caught DX inconsistency in `insertImageFromPath`: conflict-detection sat after `fileExists` guard + `resolveImageDimensions(throws)` + entry log write, so a "bad path + 2 anchors" call surfaced the file-IO error instead of the conflict error. Bundle is literally named `anchor-dx-consistency` — moved conflict check to be the FIRST validation after parameter guards. Other 3 tools were already correct. New regression pin `testInsertImageFromPathConflictReportedBeforeBadPathError`.

#### Migration guidance

If your existing prompts pass 2+ anchors expecting silent priority winner: drop the redundant ones. Error message itemizes the conflict. Example:

```
Before (worked silently): insert_paragraph({ doc_id, text, after_text: "foo", index: 3 })
                          → silently picked after_text, ignored index, returned success message

After (v3.16.0+):         insert_paragraph({ doc_id, text, after_text: "foo", index: 3 })
                          → "Error: insert_paragraph: received conflicting anchors: after_text + index. Specify exactly one."
```

If your prompts pass `text_instance: 0` expecting "find any": drop the param entirely (defaults to 1 = first match).

If you grep tool outputs for un-prefixed error strings (`"text '...' not found"`): update grep to match `"Error: <tool>: text '...' not found"` — body is unchanged, only prefix added.

#### Out of scope (deferred)

- `error-prefix-sweep` (separate change) — 41 remaining `return "Error: ..."` lines in non-`#61`-target handlers across `Server.swift`. Mechanical, low-risk, ships as v3.16.x patch.
- `#67` (insert_equation inline anchors) — closing as wontfix-with-rationale outside Spectra. Inline equations are a structurally different shape (run-inside-paragraph); paragraph-level anchor set semantics are ill-defined for inline mode.
- Lib-layer index-convention unification — PsychQuant/ooxml-swift#10, separate process.

## [3.15.3] - 2026-04-28

### Fixed — Bundle A2 polish from v3.15.2 verify R3-R6 follow-ups (Refs #76 #77 #78 #79)

Cleanup release for the four P3-level findings opened during /idd-verify of v3.15.2 Bundle A. All trivial; no production behavior change; `196 → 201` tests.

#### #76 (docs) — schema description doc rot

Two adjacent schema description fixes in `Server.swift`:

- `insert_caption` (line 4781): description said `'三種 anchor (paragraph_index / after_image_id / after_table_index)'` but the schema has exposed 5 anchors (+ `after_text` + `before_text`) for several releases. Updated to enumerate all 5.
- `insert_equation.paragraph_index` (line 2491): description said `'段落索引'` (which reads as paragraph-only index) but the handler passes to `Document.insertParagraph(_:at:Int)` which is `body.children`-indexed. Now explicitly notes it is a `body.children` index distinct from `get_paragraphs`'s paragraph-only count, and cross-references [PsychQuant/ooxml-swift#10](https://github.com/PsychQuant/ooxml-swift/issues/10) for the lib-layer convention split.

Schema description text only — no schema field additions / removals, no behavior change.

#### #77 (docs) — `insert_caption` shared/unique anchor split wording

v3.15.2 wording `"insert_caption is a 4th insert tool with its own anchor set including after_table_index"` implied a disjoint set. In reality `insert_caption` shares 3 of 5 anchors (`after_image_id` / `after_text` / `before_text`) with the unified set + `paragraph_index`. Unique to caption: `after_table_index` + `position` modifier. Replaced 3 occurrences with the explicit shared / adds / lacks enumeration: `"shares after_image_id / after_text / before_text / paragraph_index, adds after_table_index + position, lacks into_table_cell"`.

#### #78 (test) — extend #69 append-index regression pin

`testInsertParagraphAppendMessageUsesBodyChildrenIndex` (added in v3.15.2) only covered `[para, table, para]`. The same `getParagraphs() vs body.children.count` divergence applies to ALL non-paragraph BodyChild variants, not just `.table`. Added 3 new sub-tests covering `.bookmarkMarker` / `.rawBlockElement` / block-level `.contentControl` to lock against future regression to `getParagraphs().count - 1` that might pass the table case but break for SDT / TOC bookmark anchors / vendor extensions.

#### #79 (test) — round-trip depth + cross-family negative

The original v3.15.2 #69 test only asserted message format; it never actually called `insert_paragraph` again with the reported index to demonstrate true round-trip. Two new tests:

- `testInsertParagraphAppendIndexRoundTripsForInsertCalls` — append, parse reported index from message, call `insert_paragraph(index=N+1)`, verify via `get_paragraphs` that the new paragraph lands after the appended one. Demonstrates the insert-family round-trip the #69 fix optimizes for.
- `testInsertParagraphAppendIndexCannotRoundTripToUpdate` — append, parse index, call `update_paragraph(index=N)` and assert it throws `WordError.invalidIndex`. Pins the cross-family trade-off acknowledged in the v3.15.2 CHANGELOG (where N is body.children index but `update_paragraph` interprets it as paragraph-only count). Tracks PsychQuant/ooxml-swift#10 as the deeper unification path.

### Tests

`swift test --disable-sandbox` — `196 → 201` (+5 from this release: 3 BodyChild variants for #78 + 2 round-trip variants for #79). 0 fail / 9 pre-existing skips.

### Backward compatibility

Pure docs + tests. No production code change. No schema field additions or removals. No behavioral surface affected.

### No ooxml-swift dep bump

Still v0.20.5 (unchanged).

---

## [3.15.2] - 2026-04-28

### Fixed — Bundle A polish from v3.15.1 R2 verify (Refs #69 #73 #74 #75)

Cleanup release for the four P3-level findings left over from #61's R2 verify (codex + devil's advocate) plus #69 (pre-existing index mis-report exposed by #61 follow-ups). All trivial; no behavior change in normal call paths; `194 → 196` tests.

#### #69 (bug) — `insert_paragraph` append message reports `body.children` index

`Server.swift:6659` reported `getParagraphs().count - 1` for the append branch. `getParagraphs()` is recursive over `body.children` but skips tables and SDT markers (`Document.swift:205-228`), so in a doc with body `[para, table, para]` + appended para, it reported `at index 2` while `body.children.count - 1` was `3`. Since `Document.insertParagraph(_:at:Int)` interprets its int as a `body.children` index (`Document.swift:266-270`), the reported number was not round-trippable as `paragraph_index` for subsequent **`insert_*`** calls. Now uses `body.children.count - 1`, matching the convention `insert_equation` already used at `Server.swift:8799`. See "Backward compatibility" below for the cross-tool-family trade-off and link to the underlying lib-layer issue.

#### #74 (bug) — `insert_image_from_path` debug log mis-labeled `after_image_id`

v3.15.1 wired `after_image_id` into `insert_image_from_path`'s dispatch (`Server.swift:7891`) but the structured-entry log's `anchorKind` detection (`Server.swift:7844-7848`) only checked `into_table_cell` / `after_text` / `before_text`. Calls using `after_image_id` were silently labeled `index` in debug output. Detection priority now mirrors dispatch priority. Debug-log only; no behavior change.

#### #73 (test) — `insert_equation` F5 partial-dict regression pin

v3.15.1 added F5 partial-dict guards to all three insert tools at `Server.swift:8762` (equation), but the test sweep only covered paragraph + image_from_path. Adds `testInsertEquationMalformedIntoTableCellReportsError` to pin the equation guard.

#### #75 (docs) — `'3 insert tools'` wording precision

CHANGELOG / manifest / marketplace.json / plugin.json described scope as `'across the 3 insert tools'` / `'across all 3 tools'`, but the repo has a 4th insert tool (`insert_caption`) which has a partially-overlapping anchor set (shares `after_image_id` / `after_text` / `before_text` / `paragraph_index` with the unified set, adds `after_table_index` + `position`, lacks `into_table_cell`). v3.15.1's anchor unification scope was the 3 #61-target tools (`insert_paragraph` / `insert_equation` / `insert_image_from_path`). Replaced ambiguous phrasing with explicit enumeration.

### Tests

`swift test --disable-sandbox` — `185 → 194 → 196` (+2 from this release: `testInsertEquationMalformedIntoTableCellReportsError` for #73 + `testInsertParagraphAppendMessageUsesBodyChildrenIndex` for #69). 0 fail / 9 pre-existing skips.

### Backward compatibility

- `insert_paragraph` append message changed from `'at index N'` (where N counted via `getParagraphs().count - 1`) to `'at index M'` (where M = `body.children.count - 1`). For docs without tables / SDTs, N == M (no observable change). For docs with tables / SDTs, M and N differ.
- **The change is a trade-off, not a strict correctness fix.** che-word-mcp has TWO `paragraph_index` semantic families across ~23 tools: (a) the 4 `insert_*` tools interpret int as `body.children` index; (b) `update_paragraph` / `delete_paragraph` / `format_text` / `insert_text_as_revision` / etc. (~19 tools, via lib `Document.bodyIndexForParagraph` at `Document.swift:2528`) interpret int as paragraph-only count (skip tables / SDTs). Pre-fix message N matched family (b); post-fix M matches family (a). Pipeline `insert_paragraph (append) → insert_paragraph (index=N+1)` is now correct; pipeline `insert_paragraph (append) → update_paragraph (index=M+1)` now throws `WordError.invalidIndex` (where it previously succeeded). The fix optimizes for the more common "append then insert near end" workflow at the cost of the cross-family pipeline.
- The deeper lib-layer inconsistency is tracked in [PsychQuant/ooxml-swift#10](https://github.com/PsychQuant/ooxml-swift/issues/10) — a unified semantic for the int parameter would close the trade-off entirely.
- `insert_image_from_path` debug-log label change is observable only when `CHE_WORD_MCP_LOG_LEVEL=debug`.
- All other changes are docs / tests; no behavioral surface affected.

### No ooxml-swift dep bump

Still v0.20.5 (unchanged).

---

## [3.15.1] - 2026-04-28

### Added / Fixed — Verify findings F1+F2+F3+F5 closed (Refs #61)

Verify ensemble (5 Claude reviewers + Codex gpt-5.5 xhigh) on v3.15.0 caught 4 in-scope gaps. v3.15.1 closes all 4 symmetrically across the 3 #61-target insert tools (`insert_paragraph` / `insert_equation` / `insert_image_from_path`). Note: `insert_caption` is a 4th insert tool with a partially-overlapping anchor set (shares `after_image_id` / `after_text` / `before_text` / `paragraph_index` with the unified set, adds `after_table_index` + `position`, lacks `into_table_cell`); it is intentionally outside this unification scope.

#### F1 (P1) — `after_image_id` anchor wired into 3 tools

`InsertLocation.afterImageId(String)` existed in lib since #44 but only `insert_caption` exposed it as an MCP-layer parameter. v3.15.0 inherited that gap. v3.15.1 wires it into:

- `insert_paragraph` — schema + handler dispatch (display path is N/A for paragraph)
- `insert_equation` — display mode only (inline rejects, see F2)
- `insert_image_from_path` — schema + handler dispatch

```jsonc
// Pre-fix v3.15.0:
{ "tool": "insert_paragraph", "args": { "doc_id": "d", "text": "...", "after_image_id": "rId5" } }
// → Silent fallthrough — paragraph appended at end (after_image_id arg dropped)

// Post-fix v3.15.1:
{ "tool": "insert_paragraph", "args": { "doc_id": "d", "text": "...", "after_image_id": "rId5" } }
// → "Inserted paragraph after image 'rId5'"
```

Anchor priority unified across all 3 #61-target tools:
```
into_table_cell > after_image_id > after_text > before_text > index > append
```

#### F2 (P1) — `into_table_cell` wired into `insert_equation`

Display-mode equation is structurally a new paragraph (handler line 8708 `let eqPara = Paragraph(runs: [eqRun])`), so cell placement is well-defined. ≤10 LOC + 1 test.

```jsonc
{ "tool": "insert_equation", "args": { "doc_id": "d", "latex": "\\frac{a}{b}", "display_mode": true, "into_table_cell": { "table_index": 0, "row": 0, "col": 0 } } }
// → "Inserted equation (display mode: true, into table[0] cell (row: 0, col: 0))"
```

Inline mode (`display_mode=false`) rejects with structured error — anchor semantics ambiguous when appending OMML run into existing paragraph; use `paragraph_index` for inline placement.

#### F3 (P2) — equation success message includes anchor info

Closes the same v3.14.4 LOOKUP over-claim pattern. Pre-fix v3.15.0 returned `"Inserted equation (display mode: true)"` regardless of which anchor path ran — caller couldn't distinguish anchor hit vs append fallthrough. Now mirrors `insert_paragraph`:

```
"Inserted equation (display mode: true, after text 'EQ_HERE' (instance 1))"
"Inserted equation (display mode: true, into table[0] cell (row: 0, col: 0))"
"Inserted equation (display mode: true, after image 'rId5')"
"Inserted equation (display mode: true, before text 'X' (instance 2))"
"Inserted equation (display mode: true, at index 17)"
```

This avoids the v3.14.4 翻車 pattern where CHANGELOG claimed observable behavior that wasn't verifiable from the response.

#### F5 (P2) — malformed `into_table_cell` partial dict returns structured error

Pre-fix in all 3 #61-target insert tools (`insert_paragraph` / `insert_equation` / `insert_image_from_path`): passing `into_table_cell: { "table_index": 0 }` (missing `row` + `col`) silently fell through to next anchor or append, leading to wrong-position insertion that the caller couldn't detect. Post-fix:

```jsonc
{ "tool": "insert_paragraph", "args": { "doc_id": "d", "text": "...", "into_table_cell": { "table_index": 0 } } }
// → "Error: into_table_cell requires all three fields (table_index, row, col); got partial dict"
```

Same fix in `insert_paragraph` + `insert_equation` + `insert_image_from_path` (cross-cutting consistency).

#### Inline equation reject expanded

Inline mode now rejects **all** anchor params (after_text / before_text / after_image_id / into_table_cell), not just the 2 in v3.15.0. Mirror error message updated.

#### Tests

`Tests/CheWordMCPTests/Issue61V315PointReleaseTests.swift` (9 sub-tests):
- F1: `testInsertParagraphAfterImageIdResolvesAnchor`, `testInsertParagraphAfterImageIdNotFoundReturnsError`
- F1+F2: `testInsertEquationAfterImageIdDisplayModeResolvesAnchor`, `testInsertEquationIntoTableCellDisplayMode`, `testInsertEquationIntoTableCellRejectedInInlineMode`
- F1: `testInsertImageFromPathAfterImageIdResolvesAnchor`
- F3: `testInsertEquationMessageIncludesAfterTextAnchor`
- F5: `testInsertParagraphMalformedIntoTableCellReportsError`, `testInsertImageFromPathMalformedIntoTableCellReportsError`

#### Test suite

- 185 → 194 tests / 0 fail / 9 pre-existing skips

#### No ooxml-swift dep bump

Still on v0.20.5 — all needed lib APIs (`InsertLocation.afterImageId`, `.intoTableCell`) existed since #44.

#### Backward compatibility

All schema additions optional. Existing v3.15.0 callers unchanged. Only behavior change: malformed `into_table_cell` partial dict (new structured error) and richer equation success message (suffix added; substring `"Inserted equation"` still present).

#### Follow-up issues opened

- F4 (P2): Inline equation should support more general design (e.g. `into_paragraph_with_text`)
- F6 (P2): Text anchor doesn't traverse table-cell paragraphs / block-level SDT
- F7 (P3): `getParagraphs().count - 1` mis-reports index when doc has tables (pre-existing)
- F8 (P3): Error message lacks tool-prefix — `"Error: text 'X' not found"` shared across 5 callers
- F9 (P3): Multiple anchor params silently picks priority winner (cross-cutting DX trap)
- F10 (P3): `text_instance ≤ 0` returns opaque `textNotFound` instead of normalized

---

## [3.15.0] - 2026-04-28

### Added — `insert_paragraph` / `insert_equation` accept anchor parameters (Refs #61)

Closes the MCP-side wire-up gap where `insert_paragraph` and `insert_equation` accepted only `index` / `paragraph_index`, while `insert_image_from_path` already supported the rich anchor set (`after_text` / `before_text` / `text_instance` / `into_table_cell`). Pre-fix the anchor JSON arguments were silently dropped — handler dispatch ignored them, falls through to legacy index path or appends at end. Lib API `Document.insertParagraph(_: at: InsertLocation)` has supported all six anchor cases since #44; this release closes the MCP-layer plumbing.

#### What this fixes for MCP users

```jsonc
// Pre-fix (silent fallthrough — anchor dropped, paragraph appended at end):
{ "tool": "insert_paragraph", "args": { "doc_id": "d", "text": "...", "after_text": "abstract" } }
// → "Inserted paragraph at index 569" (NOT after the abstract anchor)

// Post-fix v3.15.0:
{ "tool": "insert_paragraph", "args": { "doc_id": "d", "text": "...", "after_text": "abstract" } }
// → "Inserted paragraph after text 'abstract' (instance 1)"

// Same anchor set now also works for display-mode equations:
{ "tool": "insert_equation", "args": { "doc_id": "d", "latex": "a^2+b^2=c^2", "display_mode": true, "after_text": "Equation 4-1:" } }
// → "Inserted equation (display mode: true)" — equation lands in correct position
```

#### Anchor priority (mirrors `insert_image_from_path`)

1. `into_table_cell` (insert_paragraph only)
2. `after_text` (with `text_instance`)
3. `before_text` (with `text_instance`)
4. `index` / `paragraph_index`
5. append at end

#### Inline equation rejects anchors (scope guard)

`insert_equation` with `display_mode=false` (inline) **rejects** `after_text` / `before_text` with structured error — semantics ambiguous between "append OMML run into the existing para containing this text" vs "insert a new para before/after the target para". Inline placement still uses `paragraph_index`. Display-mode equations build a new paragraph, so anchor semantics are unambiguous.

#### Errors

`textNotFound` / `tableIndexOutOfRange` / `tableCellOutOfRange` now return structured error messages instead of silent fallthrough — AI callers can surface the failure instead of getting a misleading "success" with paragraph at the wrong position.

#### Implementation

- `Sources/CheWordMCP/Server.swift` — `insert_paragraph` schema (line 720) gains `into_table_cell` / `after_text` / `before_text` / `text_instance`; handler `insertParagraph(args:)` (line 6550) wires anchor priority dispatch to `Document.insertParagraph(_: at: InsertLocation)`. `insert_equation` schema (line 2436) gains `after_text` / `before_text` / `text_instance`; handler `insertEquation(args:)` (line 8591) accepts anchors only in display mode.
- No `ooxml-swift` dep bump — v0.20.5 has all needed lib APIs from #44.

#### Tests

- `Tests/CheWordMCPTests/Issue61InsertParagraphAnchorsSmokeTests.swift` — 5 sub-tests:
  - `testInsertParagraphAfterTextResolvesAnchor` — verifies INSERTED_AFTER lands between anchor and tail
  - `testInsertParagraphBeforeTextResolvesAnchor` — verifies INSERTED_BEFORE lands before anchor
  - `testInsertParagraphTextInstanceDisambiguates` — `text_instance: 2` targets the second of two duplicate anchors
  - `testInsertParagraphIntoTableCellAppendsToCell` — paragraph appends inside the specified cell
  - `testInsertParagraphAfterTextNotFoundReturnsError` — missing anchor reports `textNotFound`
- `Tests/CheWordMCPTests/Issue61InsertEquationAnchorsSmokeTests.swift` — 4 sub-tests:
  - `testInsertEquationAfterTextDisplayModeResolvesAnchor`
  - `testInsertEquationBeforeTextDisplayModeResolvesAnchor`
  - `testInsertEquationAnchorRejectedInInlineMode`
  - `testInsertEquationMissingAnchorReportsTextNotFound`

#### Test suite

- 176 → 185 tests / 0 fail / 9 skipped (pre-existing skips, unrelated to #61)

#### Backward compatibility

All anchor parameters are optional. Existing callers using `index` / `paragraph_index` continue to work unchanged. No schema removal, no behavior change for non-anchor calls.

#### Real-world impact

Closes the inconsistency that forced document-rescue / template-population workflows to fall back to "insert at end + manual cut/paste in Word UI" or binary-search guessing on `paragraph_index`. AI callers can now reliably target anchor points by surrounding context across the 3 #61-target insert tools (`insert_paragraph` / `insert_equation` / `insert_image_from_path`); `insert_caption` retains a partially-overlapping anchor set (shares `after_image_id` / `after_text` / `before_text` / `paragraph_index`, adds `after_table_index` + `position`, lacks `into_table_cell`).

---

## [3.14.5] - 2026-04-28

### Fixed — `findBodyChildContainingText` covers all editable surfaces (Refs #63 verify F1)

Bumps `ooxml-swift` v0.20.4 → v0.20.5. Closes the v3.14.4 CHANGELOG over-claim about `insert_image_from_path before_text/after_text` coverage.

#### What this fixes for MCP users

v3.14.4's CHANGELOG explicitly listed `insert_image_from_path(after_text: "[tab:foo]")` against an inline-SDT-wrapped anchor as fixed. Verify caught that the **REPLACE** path (`replace_text`) was fixed but the **LOOKUP** path (`findBodyChildContainingText`, used by `InsertLocation.afterText` / `.beforeText` resolution) was NOT — it only inspected `para.runs`, ignoring `paragraph.contentControls` / `hyperlinks` / `fieldSimples` / `alternateContents`.

So `insert_image_from_path` / `insert_paragraph` / `insert_caption` `before_text`/`after_text` against an SDT-wrapped anchor still threw `textNotFound` post-v3.14.4.

Post-fix v3.14.5: lookup mirrors REPLACE surface coverage. All inline wrappers (fldSimple / hyperlink / alternateContents / inlineSDT) work for both REPLACE and LOOKUP paths.

#### Implementation

ooxml-swift v0.20.5 adds:
1. `TextReplacementEngine.flatTextOfContentXML(_:)` — read-only XML walker mirroring `replaceInContentXML` flattening rules (skips `<w:delText>` / `<w:instrText>` / nested `<w:sdt>` subtrees), returns joined display text.
2. `Paragraph.flattenedDisplayText()` extension — concatenates display text across runs + hyperlinks + fieldSimples + alternateContents + contentControls (recursive into nested SDT children).
3. `findBodyChildContainingText` now uses `flattenedDisplayText()` instead of `para.runs.map { $0.text }.joined()`.

#### Test coverage

| Suite | Tests | Status |
|---|---|---|
| `OOXMLSwiftPackageTests` | 693 → **696** | pass / 0 fail / 1 skip |
| `CheWordMCPPackageTests` | 174 → **176** | pass / 0 fail / 9 skip |

New regression tests:
- `Issue63InsertAnchorInlineSDTTests` (lib): 3 wrappers × `afterText`/`beforeText`/`insertImage` resolution
- `Issue63InsertAnchorInlineSDTSmokeTests` (MCP): 2 smoke tests pinning the lib-layer fix

#### Backward compatibility

Surgical fix — adds new code paths only:
- `findBodyChildContainingText` now finds MORE anchors (a strict superset of pre-fix behavior)
- Existing call sites that anchor on plain `para.runs` text still work identically
- New helpers (`flatTextOfContentXML`, `flattenedDisplayText`) are additive

---

## [3.14.4] - 2026-04-27

### Fixed — `replace_text` reaches text inside inline `<w:sdt>` content controls (closes #63)

Bumps `ooxml-swift` v0.20.3 → v0.20.4. Closes GitHub issue #63 (`replace_text` / `replace_text_batch` / `before_text` / `after_text` silently 0-matched on text wrapped in inline SDT content controls).

**No che-word-mcp source changes** — fix architecture lives in `ooxml-swift`. See [PsychQuant/ooxml-swift v0.20.4 release notes](https://github.com/PsychQuant/ooxml-swift/releases/tag/v0.20.4) for full details.

#### What this fixes for MCP users

Pre-fix v3.14.3 `Document.replaceInParagraphSurfaces` covered `paragraph.runs` / `hyperlinks` / `fieldSimples` / `alternateContents` but **not** `paragraph.contentControls`. Text wrapped in inline `<w:sdt>` (common in docx output from external converters: pandoc / Quarto / LaTeX→docx wrap cross-ref placeholders `[tab:foo]` / `[fig:bar]` / `[Smith 2020]` in inline SDTs by convention) was silently 0-matched.

User-visible symptoms (issue body `Repro` table):
- `replace_text(find: "[tab:foo]")` returned `"Replaced 0 occurrence(s)"` even though the text was visually present in the document
- `insert_image_from_path(after_text: "[tab:foo]")` raised "text '[tab:foo]' not found"
- Bracket-free needle (`tab:foo`) also failed — confirming the bug was the SDT wrapper, not bracket characters
- Workaround required anchoring on bracketless prose suffix (less stable across docx revisions)

Post-fix v3.14.4: all 4 inline wrappers (`<w:fldChar>` paired field / `<w:fldSimple>` REF / `<w:hyperlink>` / **`<w:sdt>` inline SDT**) yield 1 match for the same payload. Differential test in [Issue63InlineSDTReplaceTests.swift](https://github.com/PsychQuant/ooxml-swift/blob/v0.20.4/Tests/OOXMLSwiftTests/Issue63InlineSDTReplaceTests.swift) covers all 4 wrappers × 4 needles + nested SDT recursion + round-trip wrapper preservation.

#### Root-cause clarification (issue title was misleading)

Issue title called out "literal `[ ]` brackets". The brackets are **coincidence** — external converters happen to wrap bracketed cross-refs in inline SDTs. The actual trigger is the SDT wrapping itself; bracket-free text inside inline SDTs failed too. Fix architecture targets the wrapper coverage gap, not bracket-as-regex-char escaping.

#### Implementation

`ooxml-swift` adds:
1. `TextReplacementEngine.replaceInContentXML` — XML DOM walker that parses `ContentControl.content` (raw inline-XML fragment), flattens `<w:t>` descendants in document order with offset map (mirroring `flattenRuns`), runs the same literal/regex find logic, splices replacements back into `<w:t>` string content.
2. `Document.replaceInContentControl` — recursive helper covering `cc.content` + `cc.children` (nested SDT).
3. Wired into `Document.replaceInParagraphSurfaces` after the `alternateContents` loop.

Skipped during the walk (correct by design):
- `<w:delText>` (TC deletion text — not displayed)
- `<w:instrText>` (field instruction code — not display)
- nested `<w:sdt>` subtrees (typed `cc.children`, handled by outer recursion to avoid double-replacement)

Round-trip discipline: only `<w:t>` element string content is mutated; `xml:space="preserve"` and other attributes survive verbatim because attribute sets are never touched.

#### Test coverage

| Suite | Tests | Status |
|---|---|---|
| `OOXMLSwiftPackageTests` | 690 → **693** | pass / 0 fail / 1 skip |
| `CheWordMCPPackageTests` | 172 → **174** | pass / 0 fail / 9 skip |

#### Backward compatibility

Surgical fix — adds new code paths only. No existing behavior changed:
- `paragraph.runs` / `hyperlinks` / `fieldSimples` / `alternateContents` replacement paths untouched.
- `ContentControl` model unchanged (`content: String` storage preserved). Future SDD-warranted refactor toward typed inner runs tracked separately.

#### Out of scope (separate follow-ups)

- `ContentControl` model upgrade from `content: String` (raw XML) to typed `[Run]` / mixed-element list. SDD-warranted refactor; current surgical fix maintains model invariant.
- `paragraph.smartTags` / `bidiOverrides` / `customXmlBlocks` / `unrecognizedChildren` (raw-carriers) — designed to be byte-equivalent passthrough, must not be modified by `replace_text`.

---

## [3.14.3] - 2026-04-27

### Added — Sub-stack E of paragraph-level content-equality (closes #66)

Bumps `ooxml-swift` v0.20.2 → v0.20.3. Closes GitHub issue #66 (paragraph `w14:paraId` / `w14:textId` attributes silently dropped at parse time).

**No che-word-mcp source changes** — fix architecture lives entirely in `ooxml-swift`. See [PsychQuant/ooxml-swift v0.20.3 release notes](https://github.com/PsychQuant/ooxml-swift/releases/tag/v0.20.3) for full details.

#### What this fixes for MCP users

Pre-fix v3.14.2 silently dropped Word's revision-tracking GUIDs (`w14:paraId` / `w14:textId`) on `<w:p>` opening tags. User-visible symptoms:
- Paragraph identity lost across collaborative-edit sessions
- Comment threading anchors broken on round-trip (Word uses w14:paraId to bind comments to specific paragraphs)
- Document revision history annotations not preserved

Post-fix v3.14.3:
- `w14:` retention: 10.55% → **93.98%**
- `document.xml` size loss: 10.95% → **8.02%**

#### Combined sub-stack D + E impact (since v3.14.1)

| Preservation class | v3.14.1 | v3.14.3 | Total |
|---|---|---|---|
| `<w:lang>` retention | 50% | 98.89% | (D) +48.89 pp |
| `w14:` retention | 5% | 93.98% | (E) +88.98 pp |
| `document.xml` size loss | 16.66% | 8.02% | (D+E) -8.64 pp |

#### Architecture

Sub-stack E of the `che-word-mcp-paragraph-level-content-equality` Spectra change. Plain attribute passthrough — two new optional `String?` fields on `Paragraph`. Word's GUIDs are 8-character hex tokens (NOT RFC 4122 UUIDs), so opaque-string round-trip is correct.

The cross-cutting matrix-pin `testDocumentContentEqualityInvariant` is now LOAD-BEARING across **5 preservation classes** (rFonts / noProof / lang / kern / w14:) spanning run-level + paragraph-level + paragraph-mark scope. Any future regression in any class fails CI.

#### Defensive design (R2 review fixes)

- **XML attribute escaping**: `openingPTag()` helper routes attribute values through `escapeXMLAttribute` even though Word's GUIDs are constrained to hex.
- **Empty-string-as-absent guard**: `parseParagraph` rejects `w14:paraId=""` source attrs (schema-invalid per ECMA-376 ST_LongHexNumber; Word's repair path silently drops them).

#### Backward compatibility

`Paragraph.w14ParaId` and `Paragraph.w14TextId` are optional (default nil). All pre-existing API consumers continue to work unchanged.

## [3.14.2] - 2026-04-27

### Added — Sub-stack D of paragraph-level content-equality (closes #65)

Bumps `ooxml-swift` v0.20.1 → v0.20.2. Closes GitHub issue #65 (paragraph-mark `<w:pPr><w:rPr>` silently dropped at parse time).

**No che-word-mcp source changes** — fix architecture lives entirely in `ooxml-swift`. See [PsychQuant/ooxml-swift v0.20.2 release notes](https://github.com/PsychQuant/ooxml-swift/releases/tag/v0.20.2) for full details.

#### What this fixes for MCP users

Pre-fix v3.14.1 silently dropped paragraph-mark formatting — the `<w:rPr>` nested inside `<w:pPr>` that controls the pilcrow ¶ glyph appearance (font, size, color, language tag, kerning). User-visible symptoms: traditional Chinese pilcrow font (DFKai-SB) being replaced with Latin font on round-trip; document language tags being silently lost; w14:* paragraph-mark effects (textOutline, glow, etc.) disappearing.

Post-fix v3.14.2:
- `<w:lang>` retention: 50% → **98.89%**
- `<w:rFonts>` retention: 88% → 98.77%
- `<w:noProof>` retention: 92% → 100%
- `<w:kern>` retention: 84% → 99.93%
- `document.xml` size loss: 16.66% → **10.95%**

#### Architecture

Sub-stack D of the `che-word-mcp-paragraph-level-content-equality` Spectra change. Reuses `parseRunProperties` verbatim — `<w:rPr>` schema inside `<w:pPr>` is identical to run-level CT_RPr per ECMA-376 §17.3.1.27, so all of sub-stack C's typed extraction (4-axis rFonts, noProof, kern, 3-axis lang) and `rawChildren` passthrough (w14:* effects) come for free.

The cross-cutting matrix-pin `testDocumentContentEqualityInvariant` ratchets in lockstep: `<w:lang>` floor 0.45→0.95; `<w:rFonts>`/`<w:noProof>`/`<w:kern>` 0.95; sizeLossRatio ceiling 0.175→0.12. Any future regression in run-level OR paragraph-level `RunProperties` handling now fails the matrix-pin.

#### Backward compatibility

`ParagraphProperties.markRunProperties` is optional (default nil). All pre-existing API consumers continue to work — paragraphs without source `<w:pPr><w:rPr>` emit no synthetic empty wrappers.

#### Coming next

Sub-stack E (#66 w14:paraId/textId on `<w:p>`) ships as v3.14.3 — completes the path to `< 5%` round-trip loss and enables the strong demo claim「edit 一個字 → document.xml shrinks <1%」.

## [3.14.1] - 2026-04-27

### Fixed — Sub-stack C-CONT of #58/#59/#60 (closes triple-confirmed P0 from sub-stack C verify)

Bumps `ooxml-swift` v0.20.0 → v0.20.1. Closes triple-confirmed P0 from R2 + R5 + Codex independent verify of v0.20.0.

**No che-word-mcp source changes** — fix architecture lives entirely in `ooxml-swift`. See [PsychQuant/ooxml-swift v0.20.1 release notes](https://github.com/PsychQuant/ooxml-swift/releases/tag/v0.20.1) for full details.

#### What MCP users see (vs v3.14.0)

The following common Word-document elements were silently lost on round-trip in v3.14.0; v3.14.1 restores them:

- **`<w:spacing>`** (character spacing — typeset documents)
- **`<w:caps>` / `<w:smallCaps>`** (small-caps formatting)
- **`<w:position>`** (vertical position offset)
- **`<w:shd>`** (run-level shading / highlighting)
- **`<w:bdr>`** (run-level border)
- **`<w:em>`** (CJK emphasis marks)
- **`<w:effect>`** (text effects: shimmer, blink, etc.)
- **`<w:vanish>` / `<w:specVanish>` / `<w:webHidden>`** (visibility flags)
- **`<w:outline>` / `<w:shadow>` / `<w:emboss>` / `<w:imprint>`** (legacy text effects)
- **`<w:bCs>` / `<w:iCs>` / `<w:dstrike>`** (complex-script + double-strikethrough)

Any tool that opens + saves a document with these elements (e.g., `delete_text`, `replace_text`, `format_text`, `insert_paragraph`) no longer silently strips them.

#### Bug

`parseRunProperties` had a `recognizedRprChildren` Set that listed 16+ rPr child kinds as "recognized" — meaning rawChildren capture would skip them. But parseRunProperties had NO typed extraction for those kinds → they neither become typed fields NOR get captured into rawChildren → silent drop.

#### Fix

Trimmed Set to ONLY actually-typed-extracted-or-emitted kinds. Everything else falls through to rawChildren and round-trips byte-equivalent.

#### Round-trip size impact

Document fixture `document.xml`:
- Pre-fix v3.13.x: 32% loss
- v3.14.0: 17.75% loss (+14.25 pp from typed-rPr extraction)
- **v3.14.1: 16.66% loss** (additional 1.09 pp from rawChildren capture of previously-silent-dropped elements)

Matrix-pin floor tightened from 0.19 → 0.175.

#### Methodology lesson (6th refinement)

R2 found this as P2 ('inline comment is false; pre-existing parity gap'). R5 escalated to P0 by recognizing the affected elements are common. Codex confirmed the P0 + identified 3 additional P1 (deferred to follow-up SDD).

**P2 from one reviewer can become P0 when another applies real-world impact lens.** Severity = bug presence + blast radius. Use 6-AI verify diversity to surface maximum blast radius for each bug class.

### Deferred (Codex P1, separate follow-up SDD)

- Schema-order rawChildren tail-append (CT_RPr order constraints)
- `characterSpacing` / `textEffect` parser-side extraction gap
- Static `recognizedRprChildren` Set allocation (perf optimization)
- Ratio-floor maintenance burden

### Spectra change

Ships sub-stack C-CONT of `che-word-mcp-issue-58-59-60-document-content-preservation`. After this hotfix, sub-stack C's #60 closure is verified clean for the ACTUAL field-loss audit scope.

## [3.14.0] - 2026-04-27

### Added — Sub-stack C of #58/#59/#60 (closes #60 RunProperties field-loss audit)

Bumps `ooxml-swift` v0.19.13 → v0.20.0. Closes [#60](https://github.com/PsychQuant/che-word-mcp/issues/60). **Architectural completion of the "if not typed, preserve as raw" principle** that started in sub-stack A (#58 BodyChild) and continued in sub-stack B (#59 WhitespaceOverlay).

**No che-word-mcp source changes** — fix architecture lives entirely in `ooxml-swift`. See [PsychQuant/ooxml-swift v0.20.0 release notes](https://github.com/PsychQuant/ooxml-swift/releases/tag/v0.20.0) for the architectural deep-dive.

#### What MCP users see (vs v3.13.13)

- **`<w:rFonts>` 4-axis preservation** — Chinese theses, multi-script documents, and any file using different fonts for Latin / High-ANSI / East-Asian / Complex Script axes round-trip correctly. Pre-fix `eastAsia="DFKai-SB"` (traditional Chinese) was silently replaced with the `ascii` value on save.
- **`<w:noProof/>`** (suppress spell/grammar check) preserved through round-trip — any tool that opens + saves a document with no-proof runs no longer enables Word's red squigglies on previously-suppressed text.
- **`<w:kern w:val="N"/>`** (font kerning threshold) preserved — Office.js-emitted documents with kerning settings round-trip correctly.
- **`<w:lang>` 3-axis preservation** (Latin val + East-Asian eastAsia + Bidi bidi) — multi-script language tags survive intact.
- **`<w14:*>` namespace effects** preserved as raw rPr children — `<w14:textOutline>`, `<w14:textFill>`, `<w14:glow>`, `<w14:shadow>`, `<w14:reflection>`, `<w14:scene3d>`, `<w14:props3d>`, `<w14:ligatures>`, etc. Pre-fix silently dropped on read.

#### Architectural recap (from ooxml-swift v0.20.0)

- New typed structs `RFontsProperties` (4 axes + hint) and `LanguageProperties` (3 axes)
- New `RunProperties.rFonts`, `noProof`, `kern`, `lang`, `rawChildren` fields
- `parseRunProperties` extended with extraction + recognized-rPr-children Set covering 30+ typed kinds
- `RunProperties.toXML()` emits new typed fields then replays rawChildren in source-document order
- Backward compat: legacy `fontName` retained; mirrors `rFonts.ascii`

#### Matrix-pin extension (LOAD-BEARING)

`testDocumentContentEqualityInvariant` gains preservation-class-3 ratio-floor assertions. Any regression in run-level rPr preservation trips the matrix-pin before the bug class can ship.

#### Round-trip size impact

Document fixture `document.xml`:
- Pre-fix (v3.13.x): 32% loss
- Post-sub-stack-C: 17.75% loss (improvement of 14.25 percentage points)
- Future paragraph-mark rPr fix (separate follow-up SDD) should drop loss to < 5%

#### Out-of-scope (revealed by matrix-pin, separate follow-up)

The matrix-pin uncovered two pre-existing bugs NOT in #60 scope:

1. `ParagraphProperties` lacks `markRunProperties` field — `<w:pPr><w:rPr>` paragraph-mark formatting silently dropped at parse time
2. `Paragraph` parser doesn't preserve `w14:paraId`/`w14:textId` attributes on `<w:p>`

Both tracked as follow-up SDD.

### Spectra change

This release closes the cross-cutting `che-word-mcp-issue-58-59-60-document-content-preservation` Spectra change (sub-stacks A/B/B-CONT/B-CONT-2/B-CONT-2-CONT/C complete) and the cross-cutting matrix-pin (`testDocumentContentEqualityInvariant`).

## [3.13.13] - 2026-04-27

### CRITICAL HOTFIX — Sub-stack B-CONT-2-CONT of #58/#59/#60 (reverts v3.13.12 TIER-0 over-fix)

Bumps `ooxml-swift` v0.19.12 → v0.19.13. **CRITICAL**: v3.13.12 silently stripped `<w:del>` deleted-text content on every round-trip. Triple-confirmed by R2 + R5 + Codex 6-AI verify on v0.19.12.

**Affected version: v3.13.12** (DO NOT USE in production for any document with tracked-change deletions).

**No che-word-mcp source changes** — fix architecture lives entirely in `ooxml-swift`. See [PsychQuant/ooxml-swift v0.19.13 release notes](https://github.com/PsychQuant/ooxml-swift/releases/tag/v0.19.13) for full deep-dive.

#### What MCP users see (vs v3.13.12 — MANDATORY UPGRADE)

- **`<w:del>` round-trip preserves deleted text content**. Pre-v3.13.13 (i.e., v3.13.12), opening any `.docx` with tracked deletions, mutating any part to mark it dirty, then saving → all `<w:delText>` content silently destroyed (only the opening/closing tags remained, with empty content). `accept_revision` would commit nothing; `reject_revision` would have nothing to restore.
- **Affected workflows**: any tool sequence that touches a tracked-change document — `delete_text` / `replace_text` / `format_text` / `insert_paragraph` etc. on documents with prior `<w:del>` revisions.

#### Bug analysis

v3.13.12 added `"delText"` to `parseRun`'s `recognizedRunChildren` Set to fix the v3.13.11 counter-desync (R5 P0-1). Mechanically correct for the desync, but broke a load-bearing invariant in the writer:

- Pre-v3.13.12: parseRun captured `<w:delText>` into `Run.rawElements`. Writer's gate at `Paragraph.swift:787` skipped synthetic emission because rawElements covered it; rawElements loop emitted `<w:delText>content</w:delText>` verbatim.
- v3.13.12 (BROKEN): rawElements stayed empty; writer's gate fired synthetic emission with run.text="" → empty `<w:delText></w:delText>` written.

The §2.33 test only counted opening tags (1=1 pre/post), and §2.34 only checked in-memory `Revision.originalText` (populated independently). Both passed falsely.

#### Fix

Reverted `"delText"` from `recognizedRunChildren`. Added `includeDelText: Bool = true` parameter to `advanceWhitespaceCounter(forSkippedXML:)`. parseRun's rawElements loop passes `includeDelText: false` when capturing `<w:delText>` — explicit `<w:del>` loop already advances delTextCounter, preventing double-advance without removing delText from rawElements (which writer needs).

New test `testDelTextContentPreservedThroughRoundTrip` is a **payload-parity** test (asserts actual content survives) — distinguishes from the prior counter-parity tests that missed this regression.

#### Methodology lesson (5th refinement, Codex insight)

Operationalize 6-AI verify cycle by splitting predictions into **counter-parity** tests (opening-tag counts) AND **payload-parity** tests (actual content). Future predictions about duplicate/loss scenarios should require a payload-parity test before the prediction is accepted as falsified.

### Spectra change

Ships sub-stack B-CONT-2-CONT of `che-word-mcp-issue-58-59-60-document-content-preservation`. Sub-stack C (#60 RunProperties audit) ships next as v3.14.0.

## [3.13.12] - 2026-04-27 — DO NOT USE (silently strips <w:del> content)

### Fixed — Sub-stack B-CONT-2 of #58/#59/#60 (closes 6 P0 + 3 P1 from sub-stack B-CONT 6-AI verify)

Bumps `ooxml-swift` v0.19.11 → v0.19.12. Closes 6 P0 + 3 P1 from the [sub-stack B-CONT 6-AI verify](https://github.com/PsychQuant/che-word-mcp/issues/59#issuecomment-4324076688) — 4-reviewer convergence.

**No che-word-mcp source changes** — fix architecture lives entirely in `ooxml-swift`. See [PsychQuant/ooxml-swift v0.19.12 release notes](https://github.com/PsychQuant/ooxml-swift/releases/tag/v0.19.12) for the architectural deep-dive.

#### What MCP users see (vs v3.13.11)

- **Tracked-deletion of whitespace across multiple `<w:del>` blocks** now round-trips correctly. Pre-fix v3.13.11 silently lost the second (and subsequent) deletion's whitespace because `parseRun`'s `recognizedRunChildren` Set didn't include `"delText"` — `delTextCounter` advanced twice per delText (once via rawElements path's `countDelTextElements`, once via explicit loop), so the second deletion's overlay-recovery query landed at the wrong index.
- **Whitespace recovery now works in documents containing**: unrecognized container body-level elements (vendor extensions in headers/footers), hyperlinks with nested `<w:fldSimple>` / `<mc:AlternateContent>` / `<w:smartTag>`, fieldSimple containing non-`<w:r>` children, smart-tagged paragraphs, customXml wrappers, bidirectional override blocks. Pre-fix all 5+ sites missed `advanceWhitespaceCounter` and silently corrupted post-element whitespace.

#### Important note on R5 finding

R5 Devil's Advocate predicted a CRITICAL data corruption bug in v3.13.11 (`<w:delText>` duplicate emission via writer-side amplification of the parseRun rawElements path). **This prediction was FALSIFIED** by code trace + targeted regression test (§2.33): `Paragraph.swift:787` gate (`!run.text.isEmpty || (run.rawElements?.isEmpty ?? true)`) skips explicit `<w:delText>` emission when rawElements covers it. v3.13.11 was NOT corrupting `<w:del>` round-trips — the fix is for the underlying counter desync (R5 P0-1) which DID exist. v3.13.12 retains the test as a regression guard for the writer-gate invariant.

**Methodology refinement**: adversarial reviewers can correctly identify a bug class but mis-grade severity by missing protective gates elsewhere in the codebase. Verify-cycle response should TEST predictions, not assume them — this saved us from a misframed BLOCK and added a regression guard for the writer-gate behavior.

#### Architectural recap (sub-stack B-CONT-2 changes)

- TIER-0 (R5 P0-1): added `"delText"` to `recognizedRunChildren` Set at `DocxReader.swift:1847`. parseRun's rawElements loop now skips delText (already captured by explicit `<w:del>` loop). Eliminates double-count.
- TIER-1 (R2 + Codex 5 P0): `Self.advanceWhitespaceCounter(forSkippedXML: ...)` call added at parseContainerChildBodyChildren raw fallback, parseHyperlink rawChildren else-branch, parseFieldSimple non-`<w:r>` else-branch (also documents independent content-loss bug for non-run fldSimple children), parseParagraph smartTag/customXml/dir/bdo (4 raw-carrier blocks).

### Deferred (B-CONT-2 TIER-2)

- §2.43 central raw-capture helper refactor — high-value but adds touchpoint risk; future raw-capture additions still require manual `advanceWhitespaceCounter` call. Tracked.
- §2.44 `buildAllPartsWhitespaceFixture` upgrade with real-world content classes — sterile fixture remains; per-test class coverage suffices for now. Long-term consolidation tracked.
- §2.45/§2.46 container-part + delText parity in matrix-pin — sub-stack C scope addition.
- B-CONT MAY-tier carries forward (concurrency, single-quoted attr, perf gate).

### Spectra change

Ships sub-stack B-CONT-2 of `che-word-mcp-issue-58-59-60-document-content-preservation`. Sub-stack C (#60 RunProperties audit) ships next as v3.14.0.

## [3.13.11] - 2026-04-27

### Fixed — Sub-stack B-CONT of #58/#59/#60 (closes 4 P0 + 3 P1 from sub-stack B 6-AI verify)

Bumps `ooxml-swift` v0.19.10 → v0.19.11. Closes 4 P0 + 3 P1 from the [sub-stack B 6-AI verify](https://github.com/PsychQuant/che-word-mcp/issues/59#issuecomment-4323956207) — 4-reviewer convergence (R2 Logic + R5 Devil's Advocate + Codex; R1 PASS-WITH-WARNINGS) on a counter-desync class with two root causes.

**No che-word-mcp source changes** — fix architecture lives entirely in `ooxml-swift`. See [PsychQuant/ooxml-swift v0.19.11 release notes](https://github.com/PsychQuant/ooxml-swift/releases/tag/v0.19.11) for the architectural deep-dive.

#### What MCP users see (vs v3.13.10)

- **Whitespace recovery now works in real-world documents** — pre-fix v3.13.10 worked only for documents WITHOUT tables, tabs, mc:AlternateContent, or tracked-change wrappers (i.e., almost no real Word file). v3.13.10's tests passed because matrix-pin fixtures were sterile (bare `<w:r><w:t>` with no surrounding OOXML). v3.13.11's prefix-match boundary fix + raw-capture counter sync correctly handle all document types.
- **`get_paragraph_runs` for tables, tracked-change documents, and Office.js-emitted content** now returns whitespace-only runs intact. Pre-fix returned `""` for whitespace-only `<w:t xml:space="preserve">` whenever the surrounding XML contained any `<w:tab>` / `<w:tbl>` / etc. — silently dropped indentation in dialogue, alignment runs, leading/trailing whitespace.
- **Tracked-deletion of whitespace** (`<w:delText xml:space="preserve">`) now round-trips. Pre-fix `accept_revision` would commit the deletion correctly but `reject_revision` couldn't restore the deleted whitespace bytes.
- **Whitespace-only comments preserved verbatim** — pre-fix `parseComments` trimmed recovered overlay text, destroying whitespace-only comment annotations.
- **Entity-encoded whitespace** (`&#x09;`, `&nbsp;`, etc.) now decoded and recovered correctly — pre-fix scanner ran whitespace check on raw entity bytes which fail `Character.isWhitespace`.

#### Architectural recap

Two root causes triple-confirmed by sub-stack B 6-AI verify:

1. **Prefix-match collision** — `WhitespaceOverlay.swift:54`'s `xml.range(of: "<w:t")` was a prefix match. Also fired on `<w:tab>`, `<w:tbl>`, `<w:tc>`, `<w:tr>`, `<w:tblPr>`, `<w:tcPr>`, `<w:trPr>`, etc. DOM walker is exact-match. Counter desynced immediately in any document with tables or tabs. **Fix**: tag-name boundary check (next char must be `>`, ` `, `\t`, `\n`, `\r`, or `/`).

2. **Skipped raw subtrees** — scanner counted `<w:t>` inside raw-captured wrappers but parseRun never visited them. Affected sites: `parseAlternateContent` `<mc:Choice>` skip; `parseInsRevisionWrapper` non-run-child paths × 4; `parseBodyChildren` `.rawBlockElement` capture; `parseParagraph` unrecognized-child catch-all; `parseRun` `rawElements` capture for nested `<mc:AlternateContent>` etc. **Fix**: parser-side counter advance via new `DocxReader.advanceWhitespaceCounter(forSkippedXML:)` at 7 sites.

Plus 3 SHOULD-tier P1 closures: `<w:delText>` overlay coverage (R5), comments trimming removed (Codex), entity-encoded whitespace decoded (R5).

#### Methodology lesson refined

Sub-stack A taught: matrix-pin needs symmetric assertions baked in from design (across container variants). Sub-stack B taught: matrix-pin baked in from design ≠ matrix-pin fixtures with real content (sterile fixtures hid every P0). Sub-stack B-CONT confirms: real-world OOXML content classes (tables, alternate-content, revision wrappers, entity-encoded chars) must be IN the fixtures.

### Deferred (B-CONT MAY-tier)

- Static state concurrency hazard (R5 + Codex P1) — `currentWhitespaceContext` is unsynchronized process-wide state. Documented; works only because DocxReader is single-threaded by convention. Tracked for follow-up.
- Single-quoted `xml:space='preserve'` (R5 P2) — Word doesn't emit, accepted limitation.
- Performance gate (Codex P2) — no benchmark.

### Spectra change

Ships sub-stack B-CONT of `che-word-mcp-issue-58-59-60-document-content-preservation`. Sub-stack C (#60 RunProperties audit) ships next as v3.14.0.

## [3.13.10] - 2026-04-27

### Fixed — Sub-stack B of #58/#59/#60 (closes #59 whitespace preservation)

Bumps `ooxml-swift` v0.19.9 → v0.19.10. Closes [#59](https://github.com/PsychQuant/che-word-mcp/issues/59) — Foundation `XMLDocument` strips whitespace-only `<w:t xml:space="preserve">[whitespace]</w:t>` text node `stringValue` to `""` regardless of the `xml:space` attribute or `nodePreserveWhitespace` parse option. Structural Foundation/libxml2 limitation, not a configuration bug.

**No che-word-mcp source changes** — fix architecture lives entirely in `ooxml-swift`. See [PsychQuant/ooxml-swift v0.19.10 release notes](https://github.com/PsychQuant/ooxml-swift/releases/tag/v0.19.10) for the architectural deep-dive.

#### What MCP users see (vs v3.13.9)

- **Whitespace-only text now survives `get_paragraph_runs`, `get_text`, `export_markdown`** — pre-fix the run text came back as `""` for any whitespace-only `<w:t xml:space="preserve">` (5+ space indents in dialogue, alignment runs, leading/trailing whitespace). Post-fix the recovered whitespace bytes are returned verbatim.
- **Round-trip preservation** — opening a `.docx`, mutating something, and saving no longer silently strips whitespace runs. Document-fixture probe: source has 346 whitespace-only `<w:t>` elements totalling 683 chars; pre-fix Reader recovered 190 (349 chars) — **334 chars silently lost on read alone**. Post-fix: 100% recovery.
- **Coverage extends across all 6 `<w:t>`-bearing parts**: `document.xml`, `header*.xml`, `footer*.xml`, `footnotes.xml`, `endnotes.xml`, `comments.xml`. Each gets its own `WhitespaceParseContext` (overlay + monotonic counter) — applies to every operation that traverses runs in any of those parts.

#### Architectural approach (recap from ooxml-swift v0.19.10)

Pre-parse byte-stream scan via new internal `WhitespaceOverlay`. Records whitespace content keyed by element sequence index in DOM document order. `parseRun` consults the overlay when `t.stringValue.isEmpty`. Same shape as the v0.13.0 `WordDocument.modifiedParts` byte-preservation overlay — contained, surgical, no parser swap.

**Why not switch parsers**: 1-2 weeks of work + new dependency + affects all 10 `XMLDocument(data:)` call sites in DocxReader.swift. Whitespace overlay is contained, surgical, follows existing patterns.

#### Methodology — comprehensive matrix-pin from design

Sub-stack A's 4 sub-cycles (A → A-CONT → A-CONT-2 → A-CONT-3, mirroring R5→R5-CONT-4 for #56) demonstrated that matrix-pins added reactively to verify findings always lag the bug by one round. Sub-stack B's matrix-pin (`testWhitespacePreservedAcrossAllSixPartTypes`) exercises ALL 6 part types in 1 fixture from design — symmetric assertions baked in, not added after the fact. The next-round verify can't surface symmetric-sibling regressions because all 6 are exercised by the same test.

### Spectra change

Ships sub-stack B of `che-word-mcp-issue-58-59-60-document-content-preservation`. Sub-stack C (#60 RunProperties audit) ships next as v3.14.0. Sub-stack A's deferred A-CONT-4 follow-ups (paragraph-level container delete state-inconsistency + body SDT recursion asymmetry + insertBookmark perf) tracked but out of scope for sub-stack B/C.

## [3.13.9] - 2026-04-27

### Fixed — Sub-stack A-CONT-3 mini-cycle of #58 (silent correctness regression + API symmetry)

Bumps `ooxml-swift` v0.19.8 → v0.19.9. Closes 3 P0 from the [sub-stack A-CONT-2 6-AI verify](https://github.com/PsychQuant/che-word-mcp/issues/58#issuecomment-4323715199), **including a critical silent-correctness fix** for v3.13.8.

**No che-word-mcp source changes** — fix architecture lives entirely in `ooxml-swift`. Sub-cycle 4 for #58 (A → A-CONT → A-CONT-2 → A-CONT-3). Same convergence-cycle pattern as R5 → R5-CONT-4 (5 sub-cycles for #56).

#### What MCP users see (vs v3.13.8)

- **`delete_bookmark` for header/footer bookmarks ACTUALLY PERSISTS to disk.** v3.13.8 silently lost the deletion: in-memory model showed bookmark gone, `getBookmarks()` returned no match, but the saved `.docx` still contained the bookmark. Triple-confirmed by R2 + R5 + Codex during A-CONT-2 verify. Critical correctness regression — must-upgrade for any v3.13.8 user calling `delete_bookmark` on container bookmarks.
- **`list_bookmarks` returns paragraph-level bookmarks inside header/footer paragraphs**, not just body-level container markers. Pre-A-CONT-3 only the rarer body-level case was surfaced.
- **`insert_bookmark` rejects names that already exist anywhere** — including in headers, footers, footnotes, endnotes. Pre-A-CONT-3 a TOC anchor in a header survived `insert_bookmark(name: ...)` and produced silent duplicate-name violations.

### Tests

172 tests pass / 9 skipped / 0 failures (against released ooxml-swift v0.19.9).

### Spectra change

Sub-stack A-CONT-3 mini-cycle. Re-numbers planned sub-stack B → v3.13.10 (sub-stack C unchanged at v3.14.0).

## [3.13.8] - 2026-04-27

### Fixed — Sub-stack A-CONT-2 mini-mini-cycle of #58 (API-layer + SDT recursion + matrix-pin fixture)

Bumps `ooxml-swift` v0.19.7 → v0.19.8. Closes 2 P0 + 1 P1 from the [sub-stack A-CONT 6-AI verify](https://github.com/PsychQuant/che-word-mcp/issues/58#issuecomment-4323658377) which returned BLOCK with v3.13.7 shipping a partial fix (parser-side mirror landed but API-layer + SDT recursion gaps remained).

**No che-word-mcp source changes** — fix architecture lives entirely in `ooxml-swift`. Sub-cycle 3 for #58 (A → A-CONT → A-CONT-2). Same convergence-cycle pattern as R5 → R5-CONT-4 (5 sub-cycles for #56).

#### What MCP users see (vs v3.13.7)

- **`list_bookmarks` returns body-level TOC anchors inside headers / footers / footnotes / endnotes** (not just body). v3.13.7 preserved them on disk but only surfaced body-scope ones to MCP.
- **`delete_bookmark` can delete those names successfully**. v3.13.7 threw `notFound` despite `list_bookmarks` returning them — state inconsistency now resolved.
- **Block-level SDTs (Structured Document Tags) inside headers are visible to typed-model walkers** (incl. `nextBookmarkId` calibration on nested bookmark ids). v3.13.7 captured them as `.rawBlockElement` — XML byte-preserved but typed-model invisible.

### Tests

172 tests pass / 9 skipped / 0 failures (against released ooxml-swift v0.19.8).

### Spectra change

Sub-stack A-CONT-2 mini-mini-cycle. Re-numbers planned sub-stack B → v3.13.9 (sub-stack C unchanged at v3.14.0).

## [3.13.7] - 2026-04-27

### Fixed — Sub-stack A-CONT mini-cycle of #58 (parser asymmetry)

Bumps `ooxml-swift` v0.19.6 → v0.19.7. Closes 2 P0 + 1 P1 + 1 P2 from the [sub-stack A 6-AI verify](https://github.com/PsychQuant/che-word-mcp/issues/58#issuecomment-4323205184) which returned BLOCK with the sub-stack A v3.13.6 release shipping a partial fix.

**No che-word-mcp source changes** — fix architecture lives entirely in `ooxml-swift`. Same convergence-cycle pattern as the #56 R5-CONT-4 stack: per-task gate caught the body.xml parser entry point; 6-AI verify caught the symmetric sibling in the container parser entry point that the per-task gate missed.

#### What MCP users see

- **`list_bookmarks` now returns body-level TOC anchors** (e.g., `_Toc<digits>` patterns). Previously: preserved on disk by v3.13.6 but invisible to MCP discovery.
- **Body-level bookmarks in headers / footers / footnotes / endnotes survive body-mutating saves on those parts.** Previously: silently dropped on save (same data-loss class #58 was meant to close, just in a different parser entry point).

### Tests

172 tests pass / 9 skipped / 0 failures (against released ooxml-swift v0.19.7).

### Spectra change

Sub-stack A-CONT mini-cycle. Re-numbers planned sub-stack B → v3.13.8 (sub-stack C unchanged at v3.14.0).

## [3.13.6] - 2026-04-27

### Fixed — Sub-stack A of #58/#59/#60 document-content-preservation

Bumps `ooxml-swift` v0.19.5 → v0.19.6 + `word-to-md-swift` v0.6.0 → v0.6.1. Closes [PsychQuant/che-word-mcp#58](https://github.com/PsychQuant/che-word-mcp/issues/58) — body-level `<w:bookmarkStart>` / `<w:bookmarkEnd>` (e.g., TOC `_Toc<digits>` anchors) now survive body-mutating save. Reproduced on the document fixture pre-fix: 1 of 45 bookmarks lost on round-trip.

**No che-word-mcp source changes** — fix architecture lives entirely in `ooxml-swift` (`BodyChild` enum extension under "if not typed, preserve as raw" principle). Three internal switch sites in `Server.swift` got new no-op cases for `.bookmarkMarker` / `.rawBlockElement` to satisfy compiler exhaustiveness.

#### What MCP users see

- `list_bookmarks` now returns the full bookmark count on docs with body-level (multi-paragraph-spanning) bookmarks. Previously TOC anchors going through Word's `_Toc<digits>` pattern were silently lost on save.
- All `replace_text` / `insert_paragraph` / `format_text` / etc. body-mutating tools preserve body-level bookmark structure across the save.

### Tests

172 tests pass / 9 skipped / 0 failures (against released ooxml-swift v0.19.6 + word-to-md-swift v0.6.1).

### Spectra change

This release implements sub-stack A of `che-word-mcp-issue-58-59-60-document-content-preservation`. Sub-stacks B (#59 whitespace overlay) and C (#60 RunProperties audit) ship as v3.13.7 / v3.14.0 in subsequent releases under the same Spectra change.

## [3.13.5] - 2026-04-27

### Fixed — R5 stack-completion (6 P0 + 5 P1 + R5-CONT 7 P0 + 5 P1 + R5-CONT-2 5 P0 + 4 P1 + R5-CONT-3 1 P0 + 4 P1 + R5-CONT-4 1 P0 + 3 P1 from #56 rounds 4-8 verify)

Bumps `ooxml-swift` dependency from `0.19.3` → `0.19.5` (v0.19.4 was held back per verify-gate; see [ooxml-swift v0.19.5 release notes](https://github.com/PsychQuant/ooxml-swift/releases/tag/v0.19.5)). **No che-word-mcp source changes** — the regressions and their fixes all live in ooxml-swift.

The R3 stack landed in `ooxml-swift` v0.19.4 but each subsequent 6-AI verify round caught additional structural-pattern findings (walker asymmetry, sentinel collision, attribute-escape gaps, block-level SDT propagation, container-symmetric `replace_text`, container `<w:tbl>` capture in round 4 → bodyChildren canonical container storage migration in round 5 → paragraphIndex semantics + accept/reject + update/delete mirror invariants in round 6 → `reject_revision` typed-case clearMarker in round 7 → `accept_revision` typed-case clearMarker + matrix-pin asymmetry-guard removal in round 8). v3.13.5 ships the entire stack as a single coordinated bump.

#### R5 round-by-round summary

| Round | Verify ID | Findings | What it fixed for MCP users |
|-------|-----------|----------|------------------------------|
| 4 | R5 stack | 6 P0 + 5 P1 | `accept_revision` / `reject_revision` / `accept_all_revisions` / `reject_all_revisions` now find wrappers in headers/footers/footnotes/endnotes (not body-only); `get_hyperlinks` walks all parts; `replace_text` recurses into container bodyChildren; SDT children in container tables / nested tables / contentControls no longer silently dropped on save |
| 5 | R5-CONT | 7 P0 + 5 P1 | Per-container relationships round-trip (`update_hyperlink` URL sync targets owning part rels, not document-scope); container `toXML()` emits `.contentControl` arm; `getHyperlinks` walks all parts; readers populate typed `Revision` for container-scoped wrappers |
| 6 | R5-CONT-2 | 5 P0 + 4 P1 | `delete_hyperlink` targets owning part rels (mirror of update side); `reject_revision` typed `.insertion` routes by source; container `<w:tbl>` capture preserved through round-trip; per-paragraph counter unifies writer's `paragraphIndex` vs lookup helper's flat-counter semantics |
| 7 | R5-CONT-3 | 1 P0 + 4 P1 | `reject_revision` typed cases (`.deletion` / `.formatting` / `.paragraphChange` / `.formatChange` / `.moveFrom` / `.moveTo`) clear paragraph-level + run-level revision state — file persistence converges with API state; `sourceToPartKey` throws on orphan container source; multi-instance same-type container collision repair |
| 8 | R5-CONT-4 | 1 P0 + 3 P1 | `accept_revision` typed cases mirror the reject-side clearMarker pattern across all 7 typed branches; matrix-pin tightening removes the asymmetry guard + ternary anti-pattern that hid prior P0s; `Document.repairContainerFileNames()` marks `word/_rels/document.xml.rels` + `[Content_Types].xml` dirty after rename — Word can open the saved file |

#### Convergence

R5-CONT-4 closes the cycle. The matrix-pin tightening removes the `if operation == "reject"` guard and `XCTAssertNil(<bool> ? 1000 : nil)` ternary anti-pattern that hid prior P0s. Devil's Advocate wrote 5 adversarial tests targeting the convergence-cycle pattern; all PASSED. Verify report: https://github.com/PsychQuant/che-word-mcp/issues/56#issuecomment-4322610741

### Tests

172 tests pass / 9 skipped / 0 failures (vs v3.13.4 baseline; no test additions since this release is pure dep bump).

### Caveats

- `ooxml-swift` R5-CONT-4 deferred §17.5 (legacy doc-scope sweep in `removeHyperlinkRelTarget`) per Codex disagreement with one Logic reviewer's "over-aggressive" assessment. Documented in [ooxml-swift CHANGELOG.md](https://github.com/PsychQuant/ooxml-swift/blob/v0.19.5/CHANGELOG.md) Caveats section. No MCP-tool-visible behavior change either way.
- 3 R2-Logic MEDIUM findings tracked as R6 follow-ups in the verify report: matrix-pin text-preservation coverage, `accept .deletion` `replacingOccurrences` scope (pre-existing pattern from reject side), 3+ header same-fileName collision edge case in `repairContainerFileNames`.

## [3.13.4] - 2026-04-26

### Fixed — 6 P0 + 2 P1 from #56 round 3 verify (ooxml-swift v0.19.4)

Bumps `ooxml-swift` dependency from `0.19.3` → `0.19.4`. **No che-word-mcp source changes** — the regressions and their fixes all live in ooxml-swift.

The v3.13.3 release went through a third 6-AI cross-verification round ([report](https://github.com/PsychQuant/che-word-mcp/issues/56#issuecomment-4321007538)). Five of six reviewers (logic / regression / security / codex / devil's advocate) returned BLOCK — the R2 fixes themselves introduced 6 new P0 regressions (anti-pattern: "fixes that save absence but break preserve-order / sync mutation paths"). v3.13.4 closes those 6 P0 plus 2 P1 follow-ups via the spectra change `che-word-mcp-issue-56-r3-stack-completion`. Each fix shipped as an independent commit with its own failing-test → fix → scoped Codex verify gate, breaking the bundle-and-regress cycle.

#### R3-NEW-1 — `replace_text` / `update_hyperlink` round-trip on source-loaded hyperlinks

The MCP `replace_text` tool's edits inside source-loaded `<w:hyperlink>` were silently lost on save (writer prioritized cached `children` over mutated `runs`). v0.19.4 makes the writer mutation-aware (compares run-text from both surfaces). The pre-existing canary `testReplaceTextInsideHyperlinkAppliesAndPersists` (added in v3.13.1) now passes — was failing in v3.13.3.

#### R3-NEW-2 — `<w:sdt>` (content control) round-trips at source position

Paragraph-level `<w:sdt>` always emitted at end-of-paragraph regardless of source order. v0.19.4 adds `ContentControl.position` and routes through positioned-entry sort. Affects MCP `list_content_controls` / `update_content_control_text` / `replace_content_control_content` users whose source documents have inline SDTs between runs.

#### R3-NEW-3 — `insert_comment` emits anchor markers on source paragraphs

`insert_comment` on a paragraph that already had source comment ranges (e.g., `<w:commentRangeStart w:id="3"/>`) silently dropped the new commentId's anchor markers — comment side-bar showed the comment but no scope highlight. v0.19.4 changes the writer's gate from blanket `commentRangeMarkers.isEmpty` to per-id covered-set check.

#### R3-NEW-4 — Mixed-content revision wrappers visible to MCP revision tools

`<w:ins>` / `<w:del>` / `<w:moveFrom>` / `<w:moveTo>` wrappers containing non-run children (e.g., a hyperlink inside `<w:ins>`) were captured as raw XML but invisible to MCP `get_revisions` / `accept_revision` / `reject_revision` / `accept_all_revisions` / `reject_all_revisions` tools. v0.19.4 publishes a typed `Revision` alongside the raw capture and adds accept/reject support for the wrapper case.

#### R3-NEW-5 — `insert_bookmark` no longer collides with source ids in tables / headers / footers / notes

`nextBookmarkId` calibration only saw body top-level paragraphs and ran before headers/footers/notes were even loaded. A document with bookmark id 99 inside a table cell or header → calibration false-success → `insert_bookmark` allocates id 1 → silent collision with the source id. v0.19.4 calibration recursively walks all bookmark-bearing parts (body + tables + nested tables + content controls + headers + footers + footnotes + endnotes).

#### R3-NEW-6 — XML attribute escape closes injection sink

`RunProperties.toXML` (and the parallel `toChangeXML` for `<w:rPrChange>`) interpolated `rStyle` / `color` / `fontName` String values directly into XML attributes. A malicious source `<w:rStyle w:val='x"/><inj/>'/>` round-tripped as additional sibling elements → Word schema reject. v0.19.4 routes all three through a 5-character escape (`& < > " '`). Audit table in ooxml-swift's R3 test suite enumerates every direct-emit site across both packages.

### Fixed — 1 P1 follow-up

- **D-3 (vendor xmlns)** — `<w:hyperlink xmlns:vendor="..." vendor:custom="x">` round-trips with the namespace declaration intact (was losing `xmlns:vendor` while keeping `vendor:custom` → Word schema reject of unbound prefix).

### Breaking changes

- **D-8 / Hyperlink.id format change introduced in v3.13.3 (P1-7)** — `Hyperlink.id` follows `<rId-or-anchor-or-hl>@<position>` (e.g. `rId5@7`) instead of the v3.13.2 format `<rId-or-anchor-or-hl>` (e.g. `rId5`). Callers of MCP tools that find / edit / delete hyperlinks by id and stored pre-v3.13.3 ids will get not-found errors after upgrade. Mitigation: re-call `list_hyperlinks` to refresh the id cache.

### Tests

- 12 new ooxml-swift tests in `Issue56R3StackTests.swift` covering each P0 / P1 fix
- ooxml-swift suite: 582 tests pass / 1 skipped / 0 failures (570 v3.13.3 baseline + 12 new R3 tests)
- che-word-mcp suite: 172 tests pass / 9 skipped / **0 failures** (was 172 / 9 / **1** in v3.13.3 — the R3-NEW-1 canary `testReplaceTextInsideHyperlinkAppliesAndPersists` is now green)
- Codex CLI scoped verify after each P0 fix; flagged P1s fixed inline before commit (R3-NEW-4 nested w:id substring match, R3-NEW-5 nested-table walker, R3-NEW-6 toChangeXML color escape parity)

## [3.13.3] - 2026-04-26

### Fixed — 8 P0 + 3 must-fix P1 from #56 round 2 verify (ooxml-swift v0.19.3)

Bumps the `ooxml-swift` dependency from `0.19.2` → `0.19.3`. **No che-word-mcp source changes.**

The v3.13.2 release went through a second 6-AI cross-verification round ([report](https://github.com/PsychQuant/che-word-mcp/issues/56#issuecomment-4320157395)). Five of six reviewers (codex / logic / regression / security / devil's advocate) returned BLOCK — the requirements reviewer's PASS was overturned on every F1–F4 with concrete refutations. v3.13.3 ships the fixes for the 8 P0 + 3 must-fix P1 in four batches.

#### Batch A — Hyperlink suite

- **P0-1** — All 5 MCP `insert_*hyperlink` tools again render with blue + underline + Hyperlink character style. v0.19.2's writer rewrite walked `runs` directly without applying the legacy hardcoded `<w:rStyle Hyperlink>` / color / underline; new `RunProperties.rStyle` field carries the style.
- **P0-2** — Hyperlinks with `w:tgtFrame` / `w:docLocation` now round-trip these vendor / browser-target attributes (Reader's `recognizedAttrs` previously filtered them but no typed field stored them).
- **P0-3** — New ordered `HyperlinkChild` preserves source-document order between `<w:r>` and non-run children. `<w:hyperlink><w:r>A</w:r><w:sdt>X</w:sdt><w:r>B</w:r></w:hyperlink>` round-trips A→SDT→B (was A→B→SDT).
- **P1-7** — `Hyperlink.id` is unique per source position (`<rId-or-anchor>@<position>`) so MCP find / edit / delete by id no longer misroutes when two hyperlinks share a relationship id.

#### Batch B — Sort path completeness

- **P0-4** — Source paragraphs with `<w:sdt>` + any positioned child no longer drop the SDT on save (sort path now emits `contentControls`).
- **P0-5** — `insert_comment` / `insert_footnote` on a bookmarked source paragraph no longer silently lost: sort path emits the legacy `commentIds` / `footnoteIds` / `endnoteIds` / `hasPageBreak` / legacy `bookmarks` collections (skipped per-collection only when their positioned variants are populated, to avoid double-emit).
- **P0-8** — Source paragraphs with `<w:r>A</w:r><w:hyperlink>L</w:hyperlink><w:r>B</w:r>` round-trip with the visible text in source order; the legacy path's "all runs first then all hyperlinks" reordering is gone.

#### Batch C — Revision wrapper coverage

- **P0-6** — Track Changes insertion of pure non-text content (`<w:tab/>`, `<w:br/>`, `<w:drawing>`, `<w:fldChar>`) no longer drops the `<w:ins>` / `<w:del>` wrapper — Reader always creates the `Revision` entry regardless of inner text.
- **P0-7** — Track Changes insertion of nested `<w:hyperlink>` / `<w:sdt>` / `<w:fldSimple>` / `<mc:AlternateContent>` round-trips byte-equivalent (Reader captures the whole wrapper verbatim into `unrecognizedChildren` at the wrapper position; trade-off: per-run editing lost for these mixed wrappers).

#### Batch D — Bookmark hardening

- **P1-1** — `insert_bookmark` on a source-loaded document no longer collides with existing source bookmark ids; `DocxReader` calibrates `nextBookmarkId` past the max source id on load.
- **P1-4** — `insert_bookmark` on a pure API-built paragraph again wraps the existing run text (legacy `<w:bookmarkStart/><w:r>Hello</w:r><w:bookmarkEnd/>`), restoring v3.12.0 semantics. F2 had downgraded API-path bookmarks to zero-width point bookmarks at paragraph end.

### Test coverage

172 che-word-mcp tests pass + 570 ooxml-swift tests pass (557 from v0.19.2 + 13 new in `Issue56RoundtripCompletenessTests`). New cases are end-to-end Reader → Writer round-trip (vs v0.19.2's API-only construction), so Reader-side filter bugs are now exercised.

### Follow-up items deferred

The round 2 verify also surfaced 5 non-must-fix P1 + 9 P2 + 8 P3 items (devil's advocate NEW-A through NEW-G plus security defense-in-depth and pre-existing non-blocking items). These are filed as separate follow-up issues for staged remediation; v3.13.3 ships only the must-fix subset to land #56's lossless round-trip contract on the v3.13.x line.

## [3.13.2] - 2026-04-26

### Fixed — 4 blocking findings from #56 verification (ooxml-swift v0.19.2)

Bumps the `ooxml-swift` dependency from `0.19.1` → `0.19.2`. **No che-word-mcp source changes.**

The v3.13.1 release went through 6-AI cross-verification ([report](https://github.com/PsychQuant/che-word-mcp/issues/56#issuecomment-4319691177)). Five reviewers initially marked all four #56 Expected requirements as FULLY addressed; the Devil's Advocate reviewer downgraded all four to PARTIAL after surfacing 4 blocking sub-issues:

- **F1** — `Hyperlink.toXML()` ignored Reader-collected `runs` / `rawAttributes` / `rawChildren` (multi-run formatting + vendor attrs + nested children silently dropped on every round-trip)
- **F2** — `addBookmark` / `deleteBookmark` didn't sync `bookmarkMarkers` (new bookmarks silently dropped on save for source-loaded paragraphs; deletes left zombie `<w:bookmarkStart w:name=""/>` markers)
- **F3** — `<w:ins>` / `<w:moveFrom>` / `<w:moveTo>` Reader didn't assign `position` or `revisionId` to inner runs (sort-by-position emit collapsed all wrapper-internal runs to paragraph front; revision wrappers themselves dropped because sort path didn't regroup runs by `revisionId`)
- **F4** — Namespace preservation only covered `word/document.xml` (headers/footers/footnotes/endnotes still used hardcoded namespace templates; document-class headers with VML watermarks declaring `mc`/`wp`/`w14`/`w15` beyond the 5-namespace template silently regressed to the original #56 unbound-prefix bug)

All four fixes ship in `ooxml-swift` v0.19.2. che-word-mcp consumes them transparently via the dependency bump — no Server.swift changes.

### Test coverage

172 che-word-mcp tests pass + 557 ooxml-swift tests pass (548 from v0.19.1 + 9 new in `Issue56FollowupTests` covering each F1–F4 fix and their fallback behaviors).

### No breaking changes

233 existing MCP tools unchanged. All ooxml-swift v0.19.2 changes are additive (new fields default to empty; API-built objects produce byte-identical pre-fix output).

## [3.13.1] - 2026-04-25

### Fixed — `pPr` double-emission silent regression on sort-by-position round-trip (ooxml-swift v0.19.1)

Hot-fix bumping the `ooxml-swift` dependency from `0.19.0` → `0.19.1`. No che-word-mcp source changes.

**Symptom (caught during document verification of #56):** After v3.13.0 round-trip, paragraph properties were emitted twice — once via `parseParagraphProperties` and once via the position-sorted writer's `unrecognizedChildren` path. `xmllint --noout` accepted the output (legal XML), but `<w:p>` element size grew ~1 KB per round-trip and unrecognized-child counts climbed from 799 → 1333 (+67%) on the same fixture.

**Root cause (ooxml-swift):** `parseParagraph` consumed `<w:pPr>` via `parseParagraphProperties` BEFORE the child walker, but the child walker had no explicit `case "pPr"` — so on the second pass the same `<w:pPr>` node fell into the `default` branch and got re-captured into `unrecognizedChildren`. The sort-by-position writer then emitted both copies in source order.

**Fix:** 1-line `case "pPr": break` skip in `DocxReader.parseParagraph` child walker (PsychQuant/ooxml-swift@73629cd). Added regression test `testParseParagraphSkipsPPrInChildWalker`.

**Verification (document, 169 KB, 570 paragraphs):**

| Metric | v3.13.0 (broken) | v3.13.1 (fixed) |
|---|---|---|
| Unrecognized children | 799 → 1333 | 229 → 229 |
| `<w:p>` byte growth per round-trip | ~1 KB | 0 |
| `xmllint --noout` | clean | clean |
| Bookmark / hyperlink / fldSimple count parity | ✓ | ✓ |
| Text SHA256 parity | ✓ | ✓ |

**No source changes** in che-word-mcp itself. Only `Package.swift` dependency bump and re-build. 173 che-word-mcp tests + 548 ooxml-swift tests pass.

## [3.13.0] - 2026-04-25

### Fixed — `document.xml` lossless round-trip + tool-mediated wrapper edits (Closes PsychQuant/che-word-mcp#56, P0)

Critical bug fix. Pre-v3.13.0, `save_document` silently corrupted `word/document.xml` on every body-mutating MCP call:

- **Strip 32 of 34 namespace declarations** from the `<w:document>` root → libxml2 reports "unbound prefix" on every body element that referenced `mc:`, `wp:`, `w14:`, etc.
- **Wipe 100% of `<w:bookmarkStart>` bookmarks** (a typical academic document loses all 45 cross-reference anchors).
- **Drop 354 `<w:t>` text nodes / 191 unique strings** — every text node living inside `<w:hyperlink>` (TOC entries, cross-refs), `<w:fldSimple>` (SEQ Table captions, REF), or `<mc:AlternateContent>` (math fallbacks) was silently dropped along with its wrapper.
- **`replace_text` silently failed** for any text inside the above wrappers — returned "Replaced 0 occurrence(s)" when the text was right there in the visible document.

Reporter (#56) caught the bug while attempting `open → insert_paragraph → save` on an document (169 KB, 42 OOXML parts, 45 bookmarks, 13 fonts including DFKai-SB).

### How v3.13.0 fixes it (built on ooxml-swift v0.19.0)

- **Document root namespace preservation** — Reader captures every source `xmlns:*` + `mc:Ignorable`; Writer rebuilds the root open tag verbatim.
- **Bookmark Reader parsing** — `<w:bookmarkStart>` / `<w:bookmarkEnd>` populate `Paragraph.bookmarks` + `Paragraph.bookmarkMarkers` (position-indexed for source-order Writer emit).
- **Wrapper hybrid model** — `Hyperlink` / `FieldSimple` / `AlternateContent` gain typed editable surfaces (`runs` / `fallbackRuns`) so MCP tools find content inside, plus raw passthrough fields (`rawAttributes` / `rawChildren` / `rawXML`) so unrecognized attributes / non-Run children survive byte-equivalent.
- **`<w:p>` schema completeness** — 6 raw-carrier types (`CommentRangeMarker`, `PermissionRangeMarker`, `ProofErrorMarker`, `SmartTagBlock`, `CustomXmlBlock`, `BidiOverrideBlock`) plus a fallback `unrecognizedChildren` collection ensure every legal `<w:p>` direct child round-trips.
- **Sort-by-position Writer emit** — `Paragraph.toXML()` collects `(position, xml)` tuples from every parallel array and emits in source order. Triggered when any source-loaded marker collection is non-empty; API-built paragraphs use the legacy emit path (zero breaking changes).
- **Tool-mediated wrapper edits** — `replace_text` / `replace_text_batch` now walk `Hyperlink.runs`, `FieldSimple.runs`, `AlternateContent.fallbackRuns`. Edits inside structural wrappers SHALL apply (no silent failure).

### New tests

- **`ToolMediatedWrapperEditTests`** (2 tests) — verifies `replace_text` finds text inside `<w:hyperlink>` and `<w:fldSimple>` and persists changes through save / reload while wrapper attributes (`w:anchor`, `w:instr` whitespace) are preserved.
- **`RealWorldDocxRoundTripSmokeTests`** — iterates `mcp/che-word-mcp/test-files/*.docx` (gitignored) and runs `xmllint --noout` + bookmark/hyperlink/fldSimple/AlternateContent count parity + SHA256 of concatenated `<w:t>` content per fixture. Silently `XCTSkip`s when the directory is empty (clean-clone CI safe).

### Breaking changes

None. `Hyperlink.text` is now a computed property but observationally equivalent for read access; the setter collapses to single-Run (matching pre-fix multi-run-overwrite behavior). 218 existing MCP tools unchanged.

### Built on ooxml-swift v0.19.0

## [3.12.0] - 2026-04-25

### Added — Programmatic Track Changes generation: 3 new tools + 2 extended args (Closes PsychQuant/che-word-mcp#45)

Closes the last P0 of the Office.js OOXML Roadmap (#43). v3.11.x had read-side Track Changes (`enable_track_changes`, `accept_revision`, `reject_revision`, `get_revisions`) but no WRITE-side surface — mutation tools rewrote silently, never producing `<w:ins>` / `<w:del>` markup. v3.12.0 adds the missing write side so AI assistants can produce auditable redline edits.

**3 new tools:**

- `insert_text_as_revision(doc_id, paragraph_index, position, text, author?, date?)` — inserts text wrapped in `<w:ins>` revision markup. Splits straddling runs at `position` (preserves prior + post text + formatting).
- `delete_text_as_revision(doc_id, paragraph_index, start, end, author?, date?)` — marks `[start, end)` runs with `<w:del>` and substitutes `<w:t>` → `<w:delText>`. Single-paragraph only (cross-paragraph delete out of scope).
- `move_text_as_revision(doc_id, from_paragraph_index, from_start, from_end, to_paragraph_index, to_position, author?, date?)` — emits paired `<w:moveFrom>` / `<w:moveTo>` with adjacent revision ids. Single-paragraph moves rejected (callers should use delete + insert).

**2 extended args (additive, default `false`):**

- `format_text` gains `as_revision: bool` — when `true`, produces `<w:rPrChange>` revision instead of silent format mutation. Also accepts `run_index`, `author`, `date` for revision-mode invocations.
- `set_paragraph_format` gains `as_revision: bool` — when `true`, produces `<w:pPrChange>` revision.

**Side-effect avoidance:** All revision-tracked operations require `enable_track_changes` to have been called first. When `as_revision: true` is passed but track changes is off, the tool returns `track_changes_not_enabled` error WITHOUT auto-enabling track changes. Avoids hidden state mutation per design decision.

**Author resolution:** 3-tier fallback — explicit non-empty `author` arg → `revisions.settings.author` (set by `enable_track_changes`) → literal `"Unknown"`.

### Built on ooxml-swift v0.18.0

This release pulls ooxml-swift v0.18.0 which adds 6 new `WordDocument` methods (`allocateRevisionId`, `insertTextAsRevision`, `deleteTextAsRevision`, `moveTextAsRevision`, `applyRunPropertiesAsRevision`, `applyParagraphPropertiesAsRevision`) and writer-side `Paragraph.toXML()` extensions that emit revision markup correctly (groups consecutive runs sharing `revisionId`, substitutes `<w:t>` → `<w:delText>` for deletions, embeds `<w:rPrChange>` / `<w:pPrChange>` properties).

### Tests

- 156 baseline + 13 net new = **169/169 tests pass**, 9 skipped (test scaffolds for future expansion):
  - 3 `ContractRedlineE2ETests` covering full redline workflow (insert + delete + format change), multi-author interleaving (settings vs explicit override), and side-effect avoidance guard
  - 24 `RevisionGenerationTests` at the ooxml-swift layer (multi-run wrapping, delText substitution, allocator semantics, all 5 generators)

### Migration

Additive — no breaking changes. `format_text` and `set_paragraph_format` defaults preserve v3.11.x behavior exactly.

## [3.11.0] - 2026-04-25

### Added — Tables / Hyperlinks / Headers extensions (closes [#49](https://github.com/PsychQuant/che-word-mcp/issues/49) [#50](https://github.com/PsychQuant/che-word-mcp/issues/50) [#51](https://github.com/PsychQuant/che-word-mcp/issues/51))

Implements the `che-word-mcp-tables-hyperlinks-headers-builtin` SDD. Brings 16 new MCP tools completing the dependent triplet of the Office.js Roadmap P0 set (built on v3.10.0 styles + sections foundation).

#### 1. Table tools (5 new)

- `set_table_conditional_style` — apply firstRow / lastRow / bandedRows etc. (10 region types) via `<w:tblStylePr>`
- `insert_nested_table` — insert table-in-cell (depth-limited to 5 — surfaces `nested_too_deep` error)
- `set_table_layout` — switch fixed / autofit
- `set_header_row` — mark row as `<w:tblHeader/>` for repeat-on-page-break
- `set_table_indent` — table-level left indent (`<w:tblInd>`)

#### 2. Hyperlink tools (3 new typed)

- `insert_url_hyperlink` — external URL with optional tooltip + history flag
- `insert_bookmark_hyperlink` — internal anchor link (`w:anchor`, no rId)
- `insert_email_hyperlink` — `mailto:` with optional URL-encoded subject
- All 3 auto-create the `Hyperlink` character style if missing (idempotent)

#### 3. Header tools (4 new)

- `enable_even_odd_headers` — toggle document-level `<w:evenAndOddHeaders/>` flag
- `link_section_header_to_previous` / `unlink_section_header_from_previous` — Word-compat clone semantics
- `get_section_header_map` — return per-section header / footer file assignments

### Foundation: ooxml-swift v0.17.0

- Table model: `conditionalStyles`, `tableIndent`, `explicitLayout`, `nestedTables` per cell, diagonal borders (`tl2br` / `tr2bl`)
- New types: `TableConditionalStyleType` (10 cases), `TableConditionalStyleProperties`, `TableConditionalStyle`
- Hyperlink model: `history: Bool` field (`w:history="0"` only when false)
- Document model: `evenAndOddHeaders: Bool` for settings.xml round-trip
- WordDocument 9 new mutation methods (Table 5 + Hyperlink 1 + Header 3), all explicitly mark relevant XML parts dirty
- Reader: recursive parseTable with depth limit 5 (throws `WordError.invalidDocx`)
- Writer: extendedTablePropertiesXML, cell.toXML emits nested tables + trailing empty paragraph (OOXML compliance)
- New WordError cases: `nestedTooDeep(depth:max:)`, `hyperlinkNotFound(String)`

### Tests

- ooxml-swift: 507/507 pass (+16 new across TableAdvancedTests / HyperlinkTypedTests / HeaderMultiTypeTests)
- che-word-mcp: 157/157 pass (+11 new TablesHyperlinksHeadersToolsTests, +3 new MeetingMinutesE2ETests covering financial report / academic paper / corporate proposal scenarios)

### Backwards compatibility

All new tools are additive. No existing tool signatures changed.

### Office.js Roadmap progress

After this release, P0 set has only #45 (Track Changes — independent) remaining. Roadmap moves to P1 territory.

## [3.10.0] - 2026-04-24

### Added — Styles + Numbering + Sections foundation (closes [#46](https://github.com/PsychQuant/che-word-mcp/issues/46) [#47](https://github.com/PsychQuant/che-word-mcp/issues/47) [#48](https://github.com/PsychQuant/che-word-mcp/issues/48))

Implements the `che-word-mcp-styles-sections-numbering-foundations` SDD. Brings 19 new MCP tools + 6 extended args completing the Office.js Roadmap P0 foundation triplet.

#### 1. Style tools (4 new + 6 extended args)

- `get_style_inheritance_chain` — traverse `basedOn` chain upward to root with cycle detection
- `link_styles` — bidirectional `<w:link>` between paragraph and character style pair
- `set_latent_styles` — control Quick Style Gallery defaults via `<w:latentStyles>` block
- `add_style_name_alias` — localized `<w:name>` alias per BCP 47 lang code
- `create_style` / `update_style` extended with: `based_on`, `linked_style_id`, `next_style_id`, `q_format`, `hidden`, `semi_hidden`

#### 2. Numbering tools (8 new)

- `list_numbering_definitions` — enumerate every abstractNum + num pair
- `get_numbering_definition` — fetch single num by id
- `create_numbering_definition` — new abstractNum + paired num (max 9 levels)
- `override_numbering_level` — `<w:lvlOverride>` for per-level start values
- `assign_numbering_to_paragraph` — `<w:numPr>` attachment by paragraph index
- `continue_list` / `start_new_list` — manage list continuity
- `gc_orphan_numbering` — sweep unreferenced num definitions (abstractNums preserved)

#### 3. Section tools (7 new)

- `set_line_numbers_for_section` — `<w:lnNumType>` for legal documents
- `set_section_vertical_alignment` — `<w:vAlign>` for cover pages
- `set_page_number_format` — `<w:pgNumType w:fmt>` for Roman numerals etc.
- `set_section_break_type` — `nextPage` / `continuous` / `evenPage` / `oddPage`
- `set_title_page_distinct` — toggle `<w:titlePg/>` per section
- `set_section_header_footer_references` — assign per-type rId (default/first/even)
- `get_all_sections` — return SectionInfo array per section in document order

### Foundation: ooxml-swift v0.16.0

- Style model gains `linkedStyleId` / `hidden` / `semiHidden` / `aliases` + new `WordDocument.latentStyles`
- Numbering model gains `Num.lvlOverrides` + 3 new `NumberFormat` cases (ordinal / cardinalText / decimalZero)
- Section model gains 8 new fields on SectionProperties + 5 new types (HeaderFooterReferences / LineNumbers / LineNumberRestart / SectionVerticalAlignment / SectionPageNumberFormat)
- WordDocument: 16 new mutation methods, all explicitly marking the relevant XML part dirty
- WordError additions: `styleNotFound`, `typeMismatch`, `numIdNotFound`, `abstractNumIdNotFound`

### Tests

- ooxml-swift: 491/491 pass (+26 new across StylesInheritanceTests / NumberingLifecycleTests / SectionPropertiesExtendedTests)
- che-word-mcp: 143/143 pass (+21 new StylesNumberingSectionsToolsTests, +3 new CorporateTemplateE2ETests covering corporate template / academic preface / tiered list scenarios)

### Backwards compatibility

All new tools are additive. Existing `create_style` / `update_style` callers see no breaking changes (new args are all optional). One internal note: ooxml-swift v0.16.0 introduces `SectionVerticalAlignment` and `SectionPageNumberFormat` as new types (not renames — `Image.VerticalAlignment` and `Footer.PageNumberFormat` are unchanged).

## [3.9.0] - 2026-04-24

### Added — Content Controls (SDT) read/write tool suite (closes [#44](https://github.com/PsychQuant/che-word-mcp/issues/44))

Implements the `che-word-mcp-content-controls-read-write` SDD. Enables full lifecycle management of Word's Structured Document Tags (SDTs / Content Controls): discover, read, modify, delete, plus advanced insert with new SDT types.

#### 1. New read tools (3)

- `list_content_controls` — enumerate every SDT in a document, flat (default) or nested tree mode. Supports both session (`doc_id`) and direct (`source_path`) modes.
- `get_content_control` — fetch a single SDT by `id`, `tag`, or `alias`. Returns full metadata + `<w:sdtContent>` XML. Surfaces `not_found` / `multiple_matches` errors.
- `list_repeating_section_items` — enumerate items inside a repeating-section SDT in document order.

#### 2. New write tools (4)

- `update_content_control_text` — replace text content of plain-text / rich-text / date / bibliography / citation SDTs. Preserves `<w:sdtPr>` byte-identical. Returns `unsupported_type` for picture / dropdown / combo / checkbox / group / repeating-section.
- `replace_content_control_content` — replace the full `<w:sdtContent>` XML with whitelist validation. Rejects input containing `<w:sdt>`, `<w:body>`, `<w:sectPr>`, or XML declaration.
- `delete_content_control` — remove an SDT, optionally unwrapping children (`keep_content: true` default). Block-level wrappers unwrap into the body container.
- `update_repeating_section_item` — replace text of a single item by index. Surfaces `out_of_bounds` for invalid index.

#### 3. Tool extensions

- `insert_content_control` accepts 4 new types: `bibliography`, `citation`, `group`, `repeatingSectionItem`. New optional args: `list_items` (required for `dropDownList` / `comboBox`), `date_format`, `lock_type`. The `repeatingSection` type is now explicitly rejected with a redirect to `insert_repeating_section`.
- `insert_repeating_section` accepts new optional `allow_insert_delete_sections: bool` arg (default `true`).
- SDT id allocation now uses deterministic max-plus-one (was `Int.random(in: 100000...999999)` with collision risk).

#### 4. Stub for forward compatibility

- `list_custom_xml_parts` ships as an empty-list stub so tooling can target the schema today; real implementation lands in Change B (`che-word-mcp-customxml-databinding`).

### Foundation: ooxml-swift v0.15.0 / v0.15.1

- New `SDTParser` surfaces `<w:sdt>` as first-class `Paragraph.contentControls: [ContentControl]` (was opaque `Run.rawXML` blob)
- 12-type discrimination (richText / plainText / picture / date / dropDownList / comboBox / checkbox / bibliography / citation / group / repeatingSection / repeatingSectionItem)
- Nested SDT tree preservation (children + parentSdtId)
- New `BodyChild.contentControl(ContentControl, children: [BodyChild])` enum case for block-level SDTs at `<w:body>` / `<w:tc>` level
- WordDocument mutation methods: `updateContentControl(id:newText:)`, `replaceContentControlContent(id:contentXML:)`, `deleteContentControl(id:keepContent:)`, `allocateSdtId() -> Int`
- New `WordError` cases: `contentControlNotFound`, `unsupportedSDTType`, `disallowedElement`, `repeatingSectionItemOutOfBounds`
- v0.15.1 patch: `RepeatingSection.toXML()` emits `<w:id>` so MCP tools can locate sections by SDT id

### Tests

- ooxml-swift: 465/465 pass (+14 ContentControlMutationTests, +6 SDTParserTests)
- che-word-mcp: 117/117 pass (+17 ContentControlToolsTests, +1 InvoiceTemplateE2ETests)

### Backwards compatibility

All new tools are additive. Existing `insert_content_control` / `insert_repeating_section` callers see no breaking changes (new args are optional). One internal behavior change: SDT ids are now deterministic sequential (max+1) instead of random — callers relying on random uniqueness across documents must switch to tag-based lookup.

### Migration

- ooxml-swift: minor bump 0.14.0 → 0.15.1 (new `BodyChild.contentControl` enum case — exhaustive switches must add the new case)
- word-to-md-swift: bumped to 0.6.0 with handler for the new case

## [3.8.0] - 2026-04-24

### Added — Header/footer raw-element preservation + counter-isolation flag (closes [#52](https://github.com/PsychQuant/che-word-mcp/issues/52))

Bundles two coordinated features from the `che-word-mcp-header-footer-raw-element-preservation` SDD:

#### 1. VML watermarks / OLE objects survive `update_all_fields` round-trip

ooxml-swift [v0.14.0](https://github.com/PsychQuant/ooxml-swift/releases/tag/v0.14.0) ships `Run.rawElements` carrier (new `RawElement` struct: `name` + `xml`). `DocxReader.parseRun` now collects unknown direct children of `<w:r>` (e.g., `<w:pict>` VML watermarks, `<w:object>` OLE embeds, `<w:ruby>`) into rawElements; `Run.toXML` emits them verbatim after typed children.

Result: document VML watermarks at `w:hdr` → `w:p` → `w:r` → `w:pict` → `v:shape` survive any header round-trip including the v3.7.1 case (`update_all_fields` on doc with header SEQ field).

This **removes the v3.7.1 known-limitation paragraph**: header WITH legitimately-placed SEQ + co-located VML/drawings now byte-preserves correctly. Updated `Header.toXML()` / `Footer.toXML()` declare `xmlns:v` / `xmlns:o` / `xmlns:w10` at root so descendant VML elements resolve when re-read.

#### 2. `update_all_fields` gains `isolate_per_container` opt-in parameter

```json
{
  "tool": "update_all_fields",
  "arguments": {
    "doc_id": "document",
    "isolate_per_container": true
  }
}
```

Default `false` preserves prior global-counter-sharing behavior (body 3 Figure + header 1 Figure → header sees count 4). When `true`, each container family (body / each header / each footer / footnotes / endnotes) maintains independent SEQ counter dicts (header sees count 1).

Surfaces the Word F9 per-container semantic for chapter-caption running headers and similar use cases. Returned summary reflects body's final counter state; per-container values inspectable via SEQ runs' rawXML.

### Tests

- 100/100 che-word-mcp tests pass + 11 in-progress adjacent (no regression from dep bump or MCP tool surface change)
- ooxml-swift v0.14.0 ships **451/451 tests** (was 408 → +43 across this + prior sessions' work)

### Compatibility

- **No removed APIs** — all changes additive
- **MCP tool surface**: `update_all_fields` gains optional `isolate_per_container` parameter; default `false` preserves v3.7.x behavior
- **Behavior changes** (from ooxml-swift v0.14.0):
  - `update_all_fields` (and any code path that re-emits headers/footers) now byte-preserves VML watermarks, OLE objects, and other unknown OOXML constructs in headers/footers — was previously silently stripped at the Run layer
  - Saved `word/header*.xml` / `word/footer*.xml` declare additional namespaces — observable in byte content
- Universal binary (x86_64 + arm64) preserved

### Migration from v3.7.x

Existing callers see no behavioral change unless:
1. They call `update_all_fields` on a doc with VML watermarks in headers — those now survive (was silent data loss)
2. They explicitly opt into `isolate_per_container: true` for per-container counter semantics

### Refs

- PsychQuant/che-word-mcp#52 — Header.toXML raw-XML preservation
- Bundles deferred work from PsychQuant/che-word-mcp#54 sub-finding #8 (counter-isolation flag)
- ooxml-swift v0.14.0 release notes for typed-model details

## [3.7.2] - 2026-04-24

### Fixed — 3-issue bundle from #42 verification (closes [#53](https://github.com/PsychQuant/che-word-mcp/issues/53), [#54](https://github.com/PsychQuant/che-word-mcp/issues/54), [#55](https://github.com/PsychQuant/che-word-mcp/issues/55))

Pure dep bump (`ooxml-swift` 0.13.4 → [0.13.5](https://github.com/PsychQuant/ooxml-swift/releases/tag/v0.13.5)) consuming three follow-ups that were opened during #42 verification:

#### #55 — Path traversal security baseline (P2 pre-existing)

`isSafeRelativeOOXMLPath()` validator + DocxReader sanitization + Header/Footer setter validation. Defense-in-depth against malicious .docx with `Target="../../../etc/passwd"` style rels (read sink + write sink).

#### #53 — Multi-instance Header/Footer auto-suffix (P3 latent)

`addHeader()` × N with default type now produces `header1.xml`, `header2.xml`, `header3.xml` instead of all colliding to `header1.xml`. Mirror for footers + `*WithPageNumber` variants.

#### #54 — `updateAllFields` coverage extensions (P3 test gaps)

Bundles 4 sub-findings: (a) regex schema-drift stderr warning, (b) cross-container counter-sharing doc-comment, (c) header-SEQ no-op test, (d) footnote/endnote round-trip tests.

### Synergy

- #55's sanitization fallback path benefits from #53's auto-suffix logic (multiple rejected paths can't collapse to `header1.xml`)
- #54's stderr warning extends #42 + #41's observability infrastructure
- All 3 bundled in single ooxml-swift release; che-word-mcp consumes via single PATCH bump

### Tests

- 100/100 che-word-mcp tests pass unchanged + 11 new tests from in-progress adjacent work
- ooxml-swift v0.13.5 ships **444/444 tests** (was 408 → +36)

### Compatibility

- **No che-word-mcp source changes** — fix is entirely in ooxml-swift dep
- **No MCP API changes** — all 173+ tools work identically
- Universal binary (x86_64 + arm64) preserved
- Behavior changes (from ooxml-swift):
  - DocxReader silently drops headers/footers with unsafe rel.target (with stderr warning)
  - `addHeader()` × N produces sequential fileNames
  - `update_all_fields` warns on regex schema drift

### Refs

- PsychQuant/che-word-mcp#53, #54, #55 (all opened during #42 verify on 2026-04-24)

## [3.7.1] - 2026-04-24

### Fixed — `update_all_fields` no longer strips headers/footers (closes [#42](https://github.com/PsychQuant/che-word-mcp/issues/42))

Pre-v3.7.1 `update_all_fields` triggered silent data loss on every academic template workflow with VML watermarks (<org> / 台大 / 政大 document templates). Calling `update_all_fields` once + saving stripped 6 headers × ~3600 bytes of template structure (watermarks, page numbers, chapter title STYLEREF) down to 318-byte `<w:p/>` stubs. Variant table from #42 conclusively pinned the locus to `update_all_fields` — no other tool exhibited the strip.

### Resolution

v3.7.1 consumes [`ooxml-swift v0.13.4`](https://github.com/PsychQuant/ooxml-swift/releases/tag/v0.13.4) which fixes the root cause: `WordDocument.updateAllFields` now propagates dirty bits honestly. Each container (body / headers / footers / footnotes / endnotes) tracks whether ANY SEQ field was actually rewritten; only confirmed-dirty containers get inserted into `modifiedParts`. Containers without SEQ stay out of `modifiedParts` → overlay-mode `DocxWriter` skips re-emission → original bytes preserved byte-for-byte.

### Tests

- 100/100 che-word-mcp tests pass unchanged (no consumer-side regression)
- Underlying ooxml-swift v0.13.4 ships **407/407 tests** including 4 new `WordDocumentUpdateAllFieldsHeaderPreservationTests`

### Compatibility

- **No source code changes** to che-word-mcp itself — fix is entirely in ooxml-swift dep.
- **No API change**: `update_all_fields` MCP tool signature unchanged; behavior strictly stronger (preserves what it should preserve).
- Universal binary (x86_64 + arm64) preserved.
- **Known limitation**: header that legitimately contains a SEQ field (rare — chapter caption in running header) still re-emits via `Header.toXML()` and strips co-located VML. Out of scope for this PATCH; tracked for follow-up.

### Refs

- PsychQuant/che-word-mcp#42 — incident report from 2026-04-23 document rescue workflow

## [3.7.0] - 2026-04-24

### Changed — autosave Design B + default flip; insert crash hardening

Two coordinated v3.6.0 production blocker fixes from the `che-word-mcp-insert-crash-autosave-fix` SDD:

#### #40 — autosave_every redesigned to Design B; default flipped 0 → 1

Pre-v3.7.0 implementation was Design A: counter incremented AFTER mutation succeeded; checkpoint fired when `count % N == 0`. Failure mode: for `autosave_every: N + crash on mutation K where K%N≠0`, mutations between checkpoints were lost. Worst case (#40 incident): `autosave_every: 3 + crash on mutation 3 = 0 mutations preserved` because counter never incremented (mutation crashed before `storeDocument` ran).

v3.7.0 switches to **Design B**: snapshot dispatch fires at the START of every mutating handler (specifically, at the entry of `storeDocument` BEFORE `openDocuments[docId]` is overwritten). The dispatcher reads `openDocuments[docId]` (the OLD pre-mutation state) and writes it to `<sourcePath>.autosave.docx`. On crash mid-mutation K, the autosave file holds the post-mutation-(K-1) state.

**Default flip**: `autosave_every` default value flipped from `0` (disabled) to `1` (snapshot before every mutation). Maximum safety; perf-conscious callers must explicitly pass `autosave_every: 0` to opt out.

```swift
// Server.swift:storeDocument refactor
internal func storeDocument(...) async throws {
    // Phase C (Design B): snapshot BEFORE we overwrite openDocuments[docId].
    if markDirty {
        dispatchAutosaveCheckpointIfDue(docId: docId)
    }
    // ... existing mutation commit ...
    if markDirty, autosaveEvery[docId] != nil {
        autosaveCounter[docId] = (autosaveCounter[docId] ?? 0) + 1
    }
}
```

**BREAKING (effective)** for v3.6.0 callers:
- Code that omitted `autosave_every` now gets `1` (every mutation snapshots prior state). To restore v3.6.0 disabled-by-default behavior, add `autosave_every: 0` to `open_document` calls.
- Code that passed `autosave_every: 0` explicitly is unaffected.
- Code that passed `autosave_every: N > 0` now sees Design B semantics — snapshot fires at mutation N+1 start (capturing post-mutation-N state), not at mutation N completion.

#### #41 — Phase A structured logging for sequential insert crash investigation

Adds `CHE_WORD_MCP_LOG_LEVEL=debug` env-var-gated diagnostic logger. Off by default (zero overhead in production). When enabled, emits one-line stderr events for `insertImageFromPath` entry/exit, `storeDocument` entry/exit, `dispatchAutosaveCheckpoint` exit. New `WordMCPServer(forceDebugLogging:)` test seam constructor for XCTest introspection.

The 3rd-sequential-insert crash root cause requires runtime instrumentation against an document fixture; this release ships the infrastructure so any future session with the fixture can capture the trace via `swift test --filter InsertCrashRegressionTests`. Per SDD non-goals, Phases B/C/D ship regardless of Phase A repro outcome.

#### Defensive hardening from ooxml-swift v0.13.3

- `DocxReader.read` is now fully serial (libxml2 thread-safety + recovery determinism)
- `nextImageRelationshipId` delegates to allocator-based `nextRelationshipId` (fragile naïve counter eliminated)

### Tests

- 93 baseline + 7 new = **100/100 tests pass** (1 InsertCrashRegression skipped — fixture not present):
  - `StructuredLoggingTests` (2 scenarios): default-off, debug-on event capture
  - `InsertCrashRegressionTests` (1 scenario, XCTSkip fallback): 3-sequential-insert smoke
  - `AutosaveDesignBTests` (4 scenarios): mid-batch durability, Nth-mutation timing, N=0 disable, save cleanup + counter reset
- Pre-existing v3.6.0 `AutosaveCheckpointTests` updated to match Design B semantics (3 of 9 scenarios edited; 6 unchanged).

### Compatibility

- **MCP API surface** — no removed tools; `autosave_every` parameter now defaults to `1` (was `0`); `CHE_WORD_MCP_LOG_LEVEL` env var is optional.
- **No `ooxml-swift` API change** — bumped from `0.13.2` to `0.13.3` (PATCH, internal refactor).
- Universal binary (x86_64 + arm64) preserved.

### Refs

- PsychQuant/che-word-mcp#40 — autosave Design B
- PsychQuant/che-word-mcp#41 — sequential insert crash investigation
- Phase A + B + C + D of [`che-word-mcp-insert-crash-autosave-fix`](https://github.com/PsychQuant/macdoc/tree/main/openspec/changes/che-word-mcp-insert-crash-autosave-fix) Spectra change

## [3.6.0] - 2026-04-23

### Added — Autosave + checkpoint + recover_from_autosave (closes [#37](https://github.com/PsychQuant/che-word-mcp/issues/37))

`save_document` is the only durability checkpoint pre-v3.6.0 — accumulated in-memory edits between explicit saves are lost on MCP crash. v3.0.0's `autosave: true` flag wrote to the source path on every mutation (eager-save), which defeats post-crash recovery against externally-edited targets (e.g., Word.app saved newer content between sessions).

v3.6.0 introduces a per-mutation throttled checkpoint to a **separate file** (`<source>.autosave.docx`) plus an explicit `recover_from_autosave` tool. Caller sees the autosave file via `get_session_state.autosave_detected: true` and decides whether to recover; the server never auto-recovers on `open_document`.

### New MCP tools

```
checkpoint(doc_id, path?)
  → Manual snapshot. Writes current in-memory bytes to `path` (or
    `<source>.autosave.docx` by default). Does NOT clear is_dirty.

recover_from_autosave(doc_id, discard_changes?)
  → Replace in-memory state with bytes from `<source>.autosave.docx`.
    Refuses with E_DIRTY_DOC if session has uncommitted mutations
    unless discard_changes: true (mirrors close_document dirty-check).
    Sets is_dirty: true after recovery; autosave file persists until
    next successful save_document cleans it up.
```

### New `open_document` argument

```
autosave_every: Int = 0
  → 0 disables autosave (default, preserves pre-v3.6.0 behavior).
  → N > 0 → every Nth successful mutation triggers a checkpoint write
    to `<source>.autosave.docx`. Counter is per-session (resets on close).
```

### `get_session_state` response additions

```
autosave_detected: Bool      // true when <source>.autosave.docx exists
autosave_path: String?       // file path or "(none)"
```

### Cleanup semantics

- Successful `save_document` deletes `<source>.autosave.docx` if it exists
- Successful `finalize_document` does the same
- `checkpoint` and `recover_from_autosave` do NOT touch the cleanup logic

### Architecture

Per the SDD Decision (Phase 4): per-N-mutations is the simplest throttle that captures the stated incident pattern (12 mutations → 1 save). Time-based throttle (autosave every 30s) and WAL journal-based recovery were rejected as over-engineering for v1. Single overwriteable autosave file (no `<source>.autosave-<ts>.docx` rotation) keeps retention policy out of scope.

```swift
// Server.swift
private var autosaveEvery: [String: Int] = [:]      // 0 = disabled
private var autosaveCounter: [String: Int] = [:]    // increments per mutation

// In storeDocument(markDirty: true) — after the dictionary writes:
if let n = autosaveEvery[docId], n > 0,
   let sourcePath = documentOriginalPaths[docId] {
    let next = (autosaveCounter[docId] ?? 0) + 1
    autosaveCounter[docId] = next
    if next % n == 0 {
        try DocxWriter.write(doc, to: URL(fileURLWithPath: sourcePath + ".autosave.docx"))
    }
}
```

Both new dicts are actor-isolated stored properties — same concurrency safety as v3.5.4's actor refactor.

### Tests

- `AutosaveCheckpointTests.swift` (NEW) — 9 tests covering all 5 new spec requirements:
  - `testAutosaveEveryNthMutation` — N=3, 7 mutations, checkpoints at #3 and #6
  - `testAutosaveEveryZeroDisables` — 100 mutations, no autosave
  - `testSaveDocumentCleansUpAutosave` — autosave deleted on save success
  - `testCheckpointDefaultPath` — manual checkpoint to autosave path; is_dirty preserved
  - `testCheckpointExplicitPath` — manual checkpoint to arbitrary path; autosave path untouched
  - `testOpenDocumentDetectsExistingAutosave` — stale autosave file flagged
  - `testOpenDocumentReportsFalseAutosave` — false when no autosave
  - `testRecoverFromAutosaveReplacesSession` — 12-paragraph autosave replaces 1-paragraph session, is_dirty: true
  - `testRecoverFromAutosaveRefusedOnDirty` — E_DIRTY_DOC without discard_changes
- **93/93 che-word-mcp tests pass** (was 84 → +9).

### Compatibility

- **Additive API** — `autosave_every` defaults to 0 (disabled) so existing callers see no behavior change. `checkpoint` + `recover_from_autosave` are net-new tools (no existing call site to break).
- **Tool count** bumped from 171+ to **173+** (added `checkpoint` + `recover_from_autosave`).
- **No `ooxml-swift` change** — implemented entirely in che-word-mcp server layer.
- Universal binary (`x86_64 + arm64`) preserved.

### Refs

- This is **Phase 4 (final)** of the [`che-word-mcp-save-durability-stack`](https://github.com/PsychQuant/macdoc/tree/main/openspec/changes/che-word-mcp-save-durability-stack) Spectra change. Phases 1-3 closed in v3.5.3 / v3.5.4 / v3.5.5. SDD will be archived after this release.

## [3.5.5] - 2026-04-23

### Added — `keep_bak` opt-in for rollback escape hatch (closes [#38](https://github.com/PsychQuant/che-word-mcp/issues/38))

Pre-v3.5.5 `save_document` overwrote the target unconditionally. If a future save shipped silent OOXML damage (think v3.4.0 header strip, v3.5.0 rels regen), the original was permanently destroyed — no rollback path.

v3.5.3's atomic-rename save guarantees the target is never partial / zero-byte / absent, but it does NOT preserve the *previous-save* contents. `keep_bak` adds an opt-in escape hatch.

### Architecture

```swift
// che-word-mcp/Sources/CheWordMCP/Server.swift
private func persistDocumentToDisk(
    _ document: WordDocument, docId: String, path: String,
    keepBak: Bool = false   // NEW
) throws {
    let url = URL(fileURLWithPath: path)
    if keepBak, FileManager.default.fileExists(atPath: path) {
        let bakURL = url.appendingPathExtension("bak")
        if FileManager.default.fileExists(atPath: bakURL.path) {
            try FileManager.default.removeItem(at: bakURL)   // single-slot, no rotation
        }
        try FileManager.default.moveItem(at: url, to: bakURL)
    }
    try DocxWriter.write(document, to: url)   // atomic-rename (v3.5.3)
    // ... session state refresh (unchanged) ...
}
```

`save_document` MCP tool gains `keep_bak: bool` argument (default `false`):

```jsonc
{
  "name": "save_document",
  "arguments": {
    "doc_id": "document",
    "keep_bak": true     // optional, default false
  }
}
```

Per the SDD Decision (Phase 3): `.bak` lives at the **server layer**, NOT `ooxml-swift` — keeps `DocxWriter` unopinionated about file-system side effects so other consumers (e.g., `macdoc` CLI) don't get surprise `.bak` files.

### Behavior

- `keep_bak: true` + target exists → target moved to `<path>.bak` BEFORE atomic-rename save. Single-slot: any prior `.bak` is overwritten. User can `mv <path>.bak <path>` to roll back.
- `keep_bak: true` + target does not exist (first save) → no-op (nothing to back up).
- `keep_bak: false` (default) → no `.bak` side-effect (preserves pre-v3.5.5 behavior).
- `.bak` cleanup is the caller's responsibility — server never auto-deletes.

### Tests

- 80 baseline tests pass unchanged + 4 new `BakPreservationTests`:
  - `testKeepBakTruePreservesPreSaveBytes` — SHA256 of `.bak` matches original.
  - `testKeepBakDefaultOptOut` — no `.bak` when arg omitted.
  - `testConsecutiveSavesOverwriteBak` — second save's `.bak` matches first save's output, not original-original.
  - `testFirstTimeSaveNoBak` — fresh save with non-existent target produces no `.bak`.
- **84/84 che-word-mcp tests pass**.

### Compatibility

- **No API breaking change** — `keep_bak` is additive; default `false` matches pre-v3.5.5 behavior.
- **No `ooxml-swift` change** — fix is entirely in `che-word-mcp` server layer.
- Universal binary (`x86_64 + arm64`) preserved.

### Refs

- This is **Phase 3** of the [`che-word-mcp-save-durability-stack`](https://github.com/PsychQuant/macdoc/tree/main/openspec/changes/che-word-mcp-save-durability-stack) Spectra change. Phase 1 (#36) shipped in v3.5.3, Phase 2 (#39) in v3.5.4, Phase 4 (#37) follows.

## [3.5.4] - 2026-04-23

### Fixed — class → actor refactor for concurrency safety (closes [#39](https://github.com/PsychQuant/che-word-mcp/issues/39))

Pre-v3.5.4 `WordMCPServer` was declared as `class` with 8 unsynchronized `var` dictionary properties:

```swift
class WordMCPServer {
    internal var openDocuments: [String: WordDocument] = [:]
    private var documentOriginalPaths: [String: String] = [:]
    private var documentDirtyState: [String: Bool] = [:]
    private var documentAutosave: [String: Bool] = [:]
    private var documentTrackChangesEnforced: [String: Bool] = [:]
    private var documentDiskHash: [String: Data] = [:]
    private var documentDiskMtime: [String: Date] = [:]
    // ...
}
```

When parallel async tasks (e.g., 12 concurrent `insert_image_from_path` calls in the 2026-04-23 incident) all called `try await storeDocument(doc, for: docId)`, those tasks landed on different threads and mutated the same `Dictionary` hash table without synchronization → hash table corruption → MCP process crash during subsequent `save_document` (which tried to read the corrupted state).

v3.5.3's atomic-rename save prevented data loss when the crash hit, but the underlying race remained — closed by this actor refactor.

### Architecture

```swift
// v3.5.4+:
actor WordMCPServer { ... }   // compiler-enforced isolation
```

Properties:
- All 8 mutable dictionaries become **actor-isolated stored properties** — every cross-actor access requires `await` (compiler-checked at every call site).
- Same-actor calls (e.g., `await self.storeDocument(...)` from `insertImageFromPath`) do NOT introduce a suspension point — Swift's actor model optimizes them to synchronous calls. Read-mutate-write cycles within mutating handlers run atomically.
- MCP swift-sdk handlers are already `async throws`, so the signature change surface is small. Test helpers gain `await` at call sites.

### Reentrancy audit

Every `await self.<method>()` path in mutating handlers (`insertImageFromPath` → `storeDocument`, `saveDocument` → `persistDocumentToDisk`, `closeDocument` → `removeSession`, `openDocument` → `initializeSession`, `flushDirtyDocumentsOnShutdown` loop) was audited:

- All mutating handlers perform state mutations in a single synchronous block (no `await` between dictionary writes).
- `storeDocument` / `persistDocumentToDisk` are sync internally; `async throws` exists only for caller-side compatibility.
- No reordering needed — invariants trivially preserved.

### Tests

- 79 baseline tests pass unchanged + 1 new `ActorIsolationStressTests.testParallelInsertImageDoesNotCrash` (50 concurrent inserts × 5 iterations = 250 mutations against the same `doc_id`; asserts no crash + final image count == 50).
- ThreadSanitizer note: macOS Xcode/SwiftPM has a known bug loading TSan too late for `swift test -Xswiftc -sanitize=thread`. The actor model itself provides compile-time race-freedom; the stress test verifies behavior + state integrity. Pre-v3.5.4 reproduces the crash at as few as 12 concurrent inserts without any sanitizer.
- **80/80 che-word-mcp tests pass**.

### Compatibility

- **Public API** — all 146 MCP tools work identically; calls were already `async`.
- **Test helpers** — `isDocumentDirtyForTesting`, `isTrackChangesEnabledForTesting`, `imageCountForTesting` (NEW) require `await` from outside the actor. Updated `WordMCPServerTests.swift` + `SessionStateTests.swift` accordingly.
- Universal binary (`x86_64 + arm64`) preserved.

### Refs

- This is **Phase 2** of the [`che-word-mcp-save-durability-stack`](https://github.com/PsychQuant/macdoc/tree/main/openspec/changes/che-word-mcp-save-durability-stack) Spectra change. Phase 1 (#36 atomic save) shipped in v3.5.3. Phase 3 (#38 .bak) and Phase 4 (#37 autosave/checkpoint/recover) follow.

## [3.5.3] - 2026-04-23

### Fixed — Atomic-rename save in DocxWriter (closes [#36](https://github.com/PsychQuant/che-word-mcp/issues/36))

The 2026-04-23 incident (12 parallel `insert_image_from_path` + `save_document` → MCP crash → original 169KB docx replaced with 0-byte file) had the same root cause as a class of historical "save crash = data loss" reports: pre-v0.13.2 `DocxWriter.write` deleted the target file BEFORE computing the new bytes. Any throw or process kill between delete and write left the user with no recovery path.

### Resolution

v3.5.3 consumes [`ooxml-swift v0.13.2`](https://github.com/PsychQuant/ooxml-swift/releases/tag/v0.13.2) which refactors `DocxWriter.write(_:to:)` to the atomic-rename pattern:

1. Compute new bytes (overlay or scratch serialization).
2. Write bytes to `<url>.tmp.<UUID>` temp file.
3. `FileHandle.synchronize()` (fsync) to flush kernel buffers to disk.
4. `FileManager.replaceItemAt(url, withItemAt: tempURL, ...)` — POSIX `rename(2)` on same volume (kernel-atomic), copy+delete on cross-volume.
5. `defer { try? FileManager.removeItem(at: tempURL) }` cleans up on every exit path.

Properties:
- **Atomicity** — external observers see either full original or full new bytes at `url`, never partial / zero-byte / absent.
- **Throw-safe** — failure at any step (serialization, temp write, rename) leaves `url` byte-preserved.
- **fsync'd** — power loss after rename guarantees the new bytes are durable.

### Tests

- 79/79 che-word-mcp tests pass (no consumer-side regression).
- Underlying ooxml-swift v0.13.2 ships 397/397 tests including new `AtomicSaveTests` (6 tests) — headline test spins a concurrent observer thread polling `fileExists(atPath:)` during write; pre-v0.13.2 caught a window where the file was absent, v0.13.2 the observer never sees the gap.

### Compatibility

- **No source code changes** to che-word-mcp itself — fix is entirely in ooxml-swift dep.
- **No API change**: `DocxWriter.write` signature unchanged; semantic guarantee strictly stronger.
- Universal binary (`x86_64 + arm64`) preserved from v3.5.1.

### Refs

- This is Phase 1 of the [`che-word-mcp-save-durability-stack`](https://github.com/PsychQuant/macdoc/tree/main/openspec/changes/che-word-mcp-save-durability-stack) Spectra change. Phase 2 (#39 actor refactor), Phase 3 (#38 .bak preservation), Phase 4 (#37 autosave/checkpoint/recover) ship as subsequent releases.

## [3.5.2] - 2026-04-23

### Fixed — rels overlay merge preserves unknown rels types (closes [#35](https://github.com/PsychQuant/che-word-mcp/issues/35))

v3.5.0 + v3.5.1 closed [#23 round-2](https://github.com/PsychQuant/che-word-mcp/issues/23) at the **parts layer** (41/42 parts byte-equal on no-op round-trip) — but the **rels layer** still had two regressions:

**Root cause A** — `DocxReader.extractImages` was directory-driven: walked `word/media/` and used `targetToId[targetPath] ?? "rId_\(fileName)"` as fallback. The fallback produced ids like `rId_image1.png` violating the OOXML `rId[0-9]+` convention AND made `hasNewTypedRelationships` return true on no-op load → forced rels regeneration.

**Root cause B** — `writeDocumentRelationships` built rels **from the typed-model parts list only**. Original rels for **unknown types** (theme / webSettings / customXml / commentsExtensible / commentsIds / people) were silently dropped. After any legitimate edit (e.g., `addHeader`), <org> theses lost theme inheritance + comment author identity even though parts were byte-preserved.

### Resolution

v3.5.2 consumes [`ooxml-swift v0.13.1`](https://github.com/PsychQuant/ooxml-swift/releases/tag/v0.13.1) which introduces:

1. **`RelationshipsOverlay`** — parallel to `ContentTypesOverlay` from v0.12.0. Parses original `word/_rels/document.xml.rels`; merges typed-model rels with preservation of unknown rel types.
2. **`writeDocumentRelationships` overlay-mode dispatch** — calls `RelationshipsOverlay.merge` in overlay mode; scratch mode preserves pre-v0.13.1 output.
3. **`extractImages` rewritten relationship-driven** — iterates `relationships.imageRelationships` (source of truth); tries multiple path normalizations; skips orphan rels rather than forge ids.

### Tests

- 79/79 che-word-mcp tests pass (no consumer-side regression).
- Underlying ooxml-swift v0.13.1 ships 391/391 tests including 3 new `RelationshipsOverlayTests` cases.

### Compatibility

- **No source code changes** to che-word-mcp itself — fix is entirely in ooxml-swift dep.
- **No API change**: `RelationshipsOverlay` is internal to ooxml-swift.
- **Behaviour change** (intended): no-op round-trip + edit round-trip both preserve unknown rels types. Callers who expected the lossy regenerate behavior — there are no known such callers.
- Universal binary (`x86_64 + arm64`) preserved from v3.5.1.

## [3.5.1] - 2026-04-23

### Fixed — universal binary (x86_64 + arm64)

v3.5.0 was shipped as **arm64-only** because the release-build step ran a single-arch `swift build -c release`. Intel Mac users (Mac Pro 2019, MacBook Pro 16" Intel, etc.) couldn't run the binary at all (`Bad CPU type in executable` from `exec`).

v3.5.1 follows the documented `mcp-deploy` Phase 1 workflow:

```bash
swift build -c release --arch arm64
swift build -c release --arch x86_64
lipo -create .build/arm64-apple-macosx/release/CheWordMCP \
              .build/x86_64-apple-macosx/release/CheWordMCP \
              -output mcpb/server/CheWordMCP
xattr -cr mcpb/server/CheWordMCP
codesign --force --sign - mcpb/server/CheWordMCP
```

Verified via `lipo -info`:

```
mcpb/server/CheWordMCP: Mach-O universal binary with 2 architectures: [x86_64:Mach-O 64-bit executable x86_64] [arm64]
```

### Compatibility

- **No source code changes** — same Server.swift / ooxml-swift v0.13.0 contract as v3.5.0.
- **Drop-in replacement**: existing `~/bin/CheWordMCP` (arm64) can be replaced via wrapper auto-download or manual `cp`. No config / API changes.
- All 79/79 tests still pass (no semantic change since v3.5.0).

## [3.5.0] - 2026-04-23

### Fixed — true byte-preservation via dirty tracking (closes [#23 round-2](https://github.com/PsychQuant/che-word-mcp/issues/23), [#32](https://github.com/PsychQuant/che-word-mcp/issues/32), [#33](https://github.com/PsychQuant/che-word-mcp/issues/33), [#34](https://github.com/PsychQuant/che-word-mcp/issues/34))

v3.3.0 + v3.4.0 closed [#23](https://github.com/PsychQuant/che-word-mcp/issues/23) at the **part-existence** level (preserve unknown parts byte-for-byte through `archiveTempDir` + `ContentTypesOverlay`), but the round-2 incident report showed the writer **still unconditionally re-emitted** every typed-managed part on every save. So a Reader-loaded document lost:

- 13 custom font declarations (`fontTable.xml` collapsed to a hardcoded 3-entry default)
- 6 distinct headers (all `.default` headers collapsed to `header1.xml` lookup)
- 4 distinct footers (same `.default` collapse)
- The verbose three-segment `<w:fldChar>` + `<w:instrText>PAGE</w:instrText>` PAGE field detection (only `<w:fldSimple>` matched)
- The full `<w15:presenceInfo>` person identity (only the `author` attribute survived; the GUID inside `userId="S::EMAIL::GUID"` was dropped)

after a single no-op `save_document` round-trip even though no typed mutation had occurred.

v3.5.0 fixes the architectural gap by consuming [`ooxml-swift v0.13.0`](https://github.com/PsychQuant/ooxml-swift/releases/tag/v0.13.0) which introduces:

1. `WordDocument.modifiedParts: Set<String>` — every mutating method instruments the corresponding part path; reader clears it as the final step
2. `Header.originalFileName` / `Footer.originalFileName` — preserves source archive paths so multi-instance same-type files don't collapse
3. `DocxWriter` overlay-mode skip-when-not-dirty — typed-part writers gated by `modifiedParts.contains(<part path>)`

### Server-side wiring (Task 2.2)

Every Server.swift archive-write helper now joins the dirty-tracking contract:

| Helper | New behavior |
|---|---|
| `writeThemeXML` | calls `doc.markPartDirty("word/theme/theme1.xml")` |
| `writeArchivePart` | calls `doc.markPartDirty(partPath)` |
| `deleteHeader` / `deleteFooter` | calls `doc.markPartDirty("[Content_Types].xml")` + `"word/_rels/document.xml.rels"` |
| `setDocumentProperties` | calls `doc.markPartDirty("docProps/core.xml")` (since `properties` is direct field assignment) |
| `updateNoteImpl` | calls `doc.markPartDirty("word/footnotes.xml" or "word/endnotes.xml")` (typed in-place mutation bypasses public methods) |

Without these, `save_document` overlay mode would skip re-emitting the touched parts.

### `<w15:presenceInfo>` parsing rewrite (closes [#34](https://github.com/PsychQuant/che-word-mcp/issues/34))

`extractPeople` was rewritten from single-attribute regex to a multi-line parser that captures the full `<w15:person>...</w15:person>` block including the nested `<w15:presenceInfo>` child. Extracted fields:

- `userId` triple-segment `S::EMAIL::GUID` decomposition (split on `::` with maxSplits=2)
- `providerId` (e.g., `AD`, `None`)
- optional `color`

`list_people` now returns dual-identity JSON entries:

```json
{
  "person_id": "<GUID, fallback to author>",
  "display_name_id": "<author, v3.4.0 legacy id>",
  "display_name": "<author>",
  "email": "<from userId middle>",
  "color": "...",
  "provider_id": "..."
}
```

`update_person` and `delete_person` accept **either** form — try GUID match first, fall back to author. Existing v3.4.0 callers continue to work unchanged.

### Detection helper strengthening (closes [#32](https://github.com/PsychQuant/che-word-mcp/issues/32) + [#33](https://github.com/PsychQuant/che-word-mcp/issues/33))

- `headerHasWatermark` adds `<v:shape ... o:spt="136">` regex co-detection alongside the existing `PowerPlusWaterMarkObject` substring match. Combined with the v0.13.0 `originalFileName` fix this means `list_watermarks` actually reads each header's distinct fileName instead of all looking up `header1.xml`.
- `footerHasPageNumber` now detects the verbose three-segment `<w:fldChar w:fldCharType="begin"/>` + `<w:instrText>PAGE</w:instrText>` + `<w:fldChar w:fldCharType="end"/>` pattern. Word emits this verbose form when the field caches results, so real-world footers were missed by the pre-v3.5.0 `<w:fldSimple>`-only regex.

### Tests

- 5 `PeoplePresenceInfoTests` — full presenceInfo + GUID/author dual-id update + delete via either identifier
- +4 multi-instance cases in `HeadersFootersToolsTests` — 3-header fixture proves `list_headers` returns 3 distinct entries, `list_watermarks` correctly identifies only header2, three-segment PAGE field detection works, editing header2 leaves headers 1+3 byte-equal
- +2 dirty-tracking proofs in `Phase2BCSmokeTests` — `update_web_settings` preserves fontTable byte-equal; `add_person` preserves all other typed parts byte-equal

**Total: 79 tests pass** (was 68; +11 v3.5.0 contract coverage).

### Migration: person_id semantic change

In v3.4.0 `list_people` returned `{"person_id": "<author>"}`. In v3.5.0 `person_id` is the GUID extracted from `<w15:presenceInfo w15:userId="S::email::GUID"/>`, **falling back to author** when the presenceInfo lacks the GUID form.

| Caller intent | v3.4.0 | v3.5.0 |
|---|---|---|
| Identify person stably across rename | use `person_id` (= author, broke on rename) | use `person_id` (= GUID, stable) |
| Identify person by display name | use `person_id` (= author) | use `display_name_id` (= author) — new field |
| Address person in update/delete | pass `person_id` (= author) | pass either `person_id` (GUID) or `display_name_id` (author) |

`update_person` / `delete_person` accept either form, so existing v3.4.0 callers passing the author string continue to work unchanged. Callers that want GUID-stable addressing should migrate to the new `person_id` field.

The v3.4.0 `person_id` semantic (= author) will be **removed in v4.0.0**. Until then, v3.5.0+ callers should prefer `display_name_id` for the legacy author identifier.

### Underlying architecture

[`ooxml-swift v0.13.0`](https://github.com/PsychQuant/ooxml-swift/releases/tag/v0.13.0) — full architectural details. 388/388 ooxml-swift tests pass.

## [3.4.0] - 2026-04-23

### Added — Phase 2B + 2C combined: comment threads + people + notes update + web settings (13 new MCP tools)

Combined release of Phase 2B + Phase 2C of [`che-word-mcp-ooxml-roundtrip-fidelity`](https://github.com/PsychQuant/macdoc/tree/main/openspec/changes/che-word-mcp-ooxml-roundtrip-fidelity). Closes [#24](https://github.com/PsychQuant/che-word-mcp/issues/24), [#25](https://github.com/PsychQuant/che-word-mcp/issues/25), [#29](https://github.com/PsychQuant/che-word-mcp/issues/29), [#30](https://github.com/PsychQuant/che-word-mcp/issues/30), [#31](https://github.com/PsychQuant/che-word-mcp/issues/31).

**Scope adjustment from spec**: Phase 2B and Phase 2C were originally scheduled as separate v3.4.0 + v3.5.0 releases for incremental user value. Implementations landed in one continuous SDD-apply session, so combining into a single v3.4.0 release saves users one upgrade cycle without losing functionality.

### Comment thread tools (closes #29)

| Tool | Purpose |
|---|---|
| `list_comment_threads` | Enumerate threads using typed `Comment.parentId` (populated from `commentsExtended.xml` at parse time); each entry has root_comment_id + replies[] + resolved + durable_id |
| `get_comment_thread` | Read root + walk children to build reply tree |
| `sync_extended_comments` | Report typed comment count for triplet sync planning (full triplet writeback is a Phase 2B+ refinement) |

### People tools (closes #30)

| Tool | Purpose |
|---|---|
| `list_people` | Parse `<w15:person>` entries from `word/people.xml` |
| `add_person` | Add new entry; auto-create `people.xml` part when absent; duplicate-name handling with `_2` suffix |
| `update_person` | Update display_name (author attribute swap) |
| `delete_person` | Remove entry; report `comments_orphaned` count |

### Notes update tools (closes #24 #25)

| Tool | Purpose |
|---|---|
| `get_endnote` / `get_footnote` | Read text + runs by integer ID |
| `update_endnote` / `update_footnote` | In-place replace, preserves note ID so `<w:endnoteReference>`/`<w:footnoteReference>` cross-references in `document.xml` stay valid |

### Web settings tools (closes #31)

| Tool | Purpose |
|---|---|
| `get_web_settings` | Parse `word/webSettings.xml` flag elements (`relyOnVML`, `optimizeForBrowser`, `allowPNG`, `doNotSaveAsSingleFile`); return `{ error: "no webSettings part" }` when absent |
| `update_web_settings` | Partial update by key; auto-create part if absent |

### Behavior notes

- **Comment thread metadata triplet sync** (`commentsExtended.xml` + `commentsExtensible.xml` + `commentsIds.xml`) is **partial** in this release. Existing `insert_comment`/`reply_to_comment`/`resolve_comment`/`delete_comment` writers still update only `comments.xml` + (for some paths) `commentsExtended.xml`. Full four-part triplet auto-sync is documented as a Phase 2B+ enhancement; users who need consistent extended metadata can call `sync_extended_comments` to verify state.
- **Person record auto-creation on `insert_comment`** is also a future refinement; for now, callers explicitly add person records via `add_person`.

### Tests

61 → 68 (+7 in `Phase2BCSmokeTests`):
- `list_comment_threads` on empty doc
- `sync_extended_comments` returns counts
- Full add → list → delete person round-trip
- Duplicate person name handling with suffix
- Unknown endnote ID error
- `get_web_settings` no-part error
- `update_web_settings` creates the part

### Out of scope (for a future v3.5.x or v4.0)

- Full four-part comment metadata triplet auto-sync inside existing comment write tools
- People record auto-creation when `insert_comment(author:)` references unknown author
- `commentsExtended.xml` parent/child writer refinement
- `commentsIds.xml` UUID-based durable ID generation on each write

## [3.3.0] - 2026-04-23

### Added — Phase 2A: theme + headers/footers/watermarks tools (12 new MCP tools)

Phase 2A of the [`che-word-mcp-ooxml-roundtrip-fidelity`](https://github.com/PsychQuant/macdoc/tree/main/openspec/changes/che-word-mcp-ooxml-roundtrip-fidelity) Spectra change. Closes [#26](https://github.com/PsychQuant/che-word-mcp/issues/26), [#27](https://github.com/PsychQuant/che-word-mcp/issues/27), [#28](https://github.com/PsychQuant/che-word-mcp/issues/28). Builds on v0.12.0 round-trip foundation.

**Theme tools** (`get_theme`, `update_theme_fonts`, `update_theme_color`, `set_theme`):
- Read/write `word/theme/theme1.xml` from preserved archive
- Partial-update major/minor font slots (latin/ea/cs)
- Slot-named color updates (accent1-6, hyperlink, followedHyperlink, dk1/lt1/dk2/lt2)
- Full-XML escape hatch for theme rewrites
- Solves document Chinese font fix: `update_theme_fonts(minor: { ea: "DFKai-SB" })` repairs the East-Asian font without touching other slots.

**Headers/Watermarks tools** (`list_headers`, `get_header`, `delete_header`, `list_watermarks`, `get_watermark`):
- Enumerate headers with type (default/first/even) + watermark detection
- Read header text + full XML + watermark structure
- Delete header part + tempDir file removal
- Watermark detection via `PowerPlusWaterMarkObject` shape ID + `o:spt="136"` sentinel
- Watermark text extraction via `<v:textpath string="...">` parsing

**Footers tools** (`list_footers`, `get_footer`, `delete_footer`):
- Enumerate footers with PAGE/NUMPAGES field detection
- Read footer text + full XML + parsed field structure (`<w:fldSimple>` + `<w:instrText>`)
- Delete footer part + tempDir file removal

### Changed — `add_header` / `update_header` / `add_footer` / `update_footer` use overlay-aware allocator

Via dependency bump to `ooxml-swift v0.12.2`, `WordDocument.nextRelationshipId` now reads `archiveTempDir`'s original `_rels/document.xml.rels` and uses `RelationshipIdAllocator` to compute collision-free `rId`s in overlay mode. Prior: naive `headers.count + footers.count` counter would collide with preserved unknown rels. Scratch mode behavior unchanged.

### Tests

49 → 61 tests (+12):
- `ThemeToolsTests` (6 tests): get_theme, partial font update, color slot update, invalid-slot rejection, set_theme malformed-XML rejection, no-theme-part error
- `HeadersFootersToolsTests` (6 tests): list_headers watermark detection, get_header XML+watermark, delete_header removal, list_watermarks text-watermark, list_footers page-number detection, get_footer PAGE field identification

### Dependencies

- `ooxml-swift` bumped from `^0.11.0` to `^0.12.0` (preserve-by-default round-trip), then patched via v0.12.1 (public archiveTempDir accessor) and v0.12.2 (overlay-aware nextRelationshipId)

### Out of scope (Phase 2B / 2C follow-up)

- Comment thread tools (`list_comment_threads`, `sync_extended_comments`, ...) — Phase 2B v3.4.0
- People tools (`list_people`, `add_person`, ...) — Phase 2B v3.4.0
- Notes update tools (`get_endnote`, `update_endnote`, `get_footnote`, `update_footnote`) — Phase 2C v3.5.0
- Web settings tools (`get_web_settings`, `update_web_settings`) — Phase 2C v3.5.0

## [3.2.0] - 2026-04-23

### Changed — `insert_equation` LaTeX parser delegates to new `latex-math-swift` package

Closes [#22](https://github.com/PsychQuant/che-word-mcp/issues/22) via the `che-word-mcp-latex-parser-expansion` Spectra change in `PsychQuant/macdoc/openspec/changes/`.

The previous in-source `parseLatexSubset` parser (`Server.swift:7253-7371`, 30-entry whitelist of Greek + symbols + the macros `\frac` and `\sqrt`) is replaced by delegation to `LaTeXMathSwift.LaTeXMathParser.parse(_ latex: String) throws -> [MathComponent]`. This dramatically expands the macro coverage and resolves the long-standing schema-vs-implementation drift.

**New macro coverage** (full list in `latex-math-swift` README):

- `\frac{a}{b}`, `\sqrt{a}`, `\sqrt[n]{a}`
- Structural sub/superscript `a_{b}`, `a^{b}`, `a_{b}^{c}`, `a^{c}_{b}` — both orderings normalize to the same `<m:sSubSup>` element editable in MS Word
- Accents `\hat{x}`, `\bar{x}`, `\tilde{x}`, `\dot{x}`, `\overline{x}` → emit `<m:acc>` (depends on new ooxml-swift 0.11.0 `MathAccent` type)
- Delimiter pairs `\left(...\right)`, `\left[...\right]`, `\left\{...\right\}`, `\left|...\right|`, `\left\|...\right\|`
- N-ary operators with bounds `\sum_{a}^{b}`, `\int_{a}^{b}`, `\prod_{a}^{b}` (and bare versions without bounds)
- Function names `\ln`, `\sin`, `\cos`, `\tan`, `\log`, `\exp`, `\max`, `\min`, `\det` followed by `(...)` argument
- Limit forms `\sup_{x}`, `\inf_{x}`, `\lim_{x \to 0}`
- Plain-text-in-math via `\text{...}`
- All ECMA-376 §22.1.2.93 lowercase + uppercase Greek letters plus variants (`\varepsilon`, `\vartheta`, `\varphi`, `\varpi`, `\varrho`, `\varsigma`)
- Common operators `\cdot`, `\times`, `\pm`, `\mp`, `\sim`, `\approx`, `\neq`, `\le`, `\ge`, `\to`, `\infty`, `\partial`, `\nabla`, `\cdots`, `\ldots`, `\mid`, `\quad`, `\,`

### Behavior expansion (review before upgrading)

Equations that previously returned `unrecognized token` errors now succeed. This is the explicit purpose of the change, but callers SHOULD audit any test fixtures that asserted on the *failure* of specific tokens (e.g., `\Delta`, `\hat`, `\varepsilon`, `\sup`, `\left`, `\ln` as standalone token) and update them to expect the new successful path.

### Schema description rewrite

The MCP `tools/list` schema for `insert_equation`'s `latex` parameter is rewritten to enumerate the accurate supported macro families (see `Server.swift:2153`). The previous misleading "narrow subset" summary is removed. LLM tool-use prompts that cached the old description will see updated guidance on next `tools/list` call.

### Tests

49/49 XCTest cases pass (was 45). The 4 new tests in `Tests/CheWordMCPTests/InsertEquationGoldenTests.swift` cover all 18 document fixture equations from issue #22 with three layers of verification (parse, OMML element coverage, OMMLParser round-trip).

### Out of scope (Phase 2 / Phase 3 follow-up)

- Pandoc-equivalent token coverage (`\overset`, `\underset`, `\begin{matrix}`, `\stackrel`, `\xrightarrow`, etc.) — deferred to a follow-up issue.
- Per-token `components:` JSON snippet hint embedded in error messages (issue #22 Option C) — useful UX but orthogonal; deferred.
- `che-pptx-mcp` adoption of `latex-math-swift` — separate change opened when PPTX equation tooling is prioritized.

### Dependencies

- `ooxml-swift` bumped to `^0.11.0` (adds `MathAccent`)
- New: `latex-math-swift ^0.1.0` (https://github.com/PsychQuant/latex-math-swift)

## [3.1.0] - 2026-04-22

### Added — 9 readback MCP tools (Caption CRUD + update_all_fields + Equation CRUD)

Closes [#17](https://github.com/PsychQuant/che-word-mcp/issues/17), [#19](https://github.com/PsychQuant/che-word-mcp/issues/19), [#21](https://github.com/PsychQuant/che-word-mcp/issues/21) via the `word-mcp-readback-primitives` Spectra change.

Built on new ooxml-swift 0.10.0 primitives (`FieldParser`, `OMMLParser`, `WordDocument.updateAllFields()`) that close the "write-side only" gap from v2.0.0. All 9 tools are thin MCP serialization layers over those parsers.

**Caption CRUD** (#17):
- `list_captions` — enumerate caption paragraphs with label / sequence_number / caption_text / paragraph_index.
- `get_caption` — detailed single caption info including optional `chapter_number` from STYLEREF.
- `update_caption` — modify caption text or label without breaking the SEQ field structure.
- `delete_caption` — remove caption paragraph (hint user to `update_all_fields` for renumbering).

**F9-equivalent** (#19):
- `update_all_fields` — recompute SEQ counters across body + headers + footers + footnotes + endnotes. Supports chapter-reset when `pStyle=="Heading N"` matches SEQ `resetLevel`. Non-SEQ fields (IF/DATE/PAGE/REF/etc.) preserved verbatim. Returns per-identifier final counts.

**Equation CRUD** (#21):
- `list_equations` — enumerate `<m:oMath>` runs with display_mode flag.
- `get_equation` — detailed single equation info with component summary.
- `update_equation` — replace target equation's components tree.
- `delete_equation` — remove equation run or empty paragraph.

### Internal changes

- `Server.swift`: changed `openDocuments` / `isDirty` / `storeDocument` from `private` to `internal` to allow the new `ReadbackTools.swift` extension to reach them. No external API impact.
- New file `ReadbackTools.swift` (~350 lines) houses the 9 handlers.

### Depends on

- ooxml-swift 0.10.0+

### Not in scope

- Full JSON→MathComponent parser for `update_equation` (minimal round-trip; equivalent to insert_equation's `components:` path). Advanced cases round-trip via `UnknownMath`.
- IF / DATE / PAGE field evaluation in `update_all_fields` — only SEQ counters recomputed.
- Integration tests for the 9 handlers — foundation tests (40 XCTest cases covering FieldParser/OMMLParser/updateAllFields) provide the guarantee. MCP-level integration tests deferred.

## [3.0.0] - 2026-04-22

### Added — session state API

Closes [#12](https://github.com/PsychQuant/che-word-mcp/issues/12), [#13](https://github.com/PsychQuant/che-word-mcp/issues/13), [#15](https://github.com/PsychQuant/che-word-mcp/issues/15) via the `word-mcp-session-lifecycle` Spectra change.

Four new MCP tools + a new `SessionState` module give explicit visibility and control over the in-memory / disk state:

- **`get_session_state`** — snapshot of `{ source_path, disk_hash_hex, disk_mtime_iso8601, is_dirty, track_changes_enabled }`. Superset of `get_document_session_state` (which is preserved for backward compat).
- **`revert_to_disk`** — re-read source path, discard in-memory edits, reset dirty flag. Destructive-by-design, no force flag needed.
- **`reload_from_disk`** — cooperative reload that requires `force: true` on a dirty doc. Picks up external editor changes while protecting unsaved work.
- **`check_disk_drift`** — informational check returning `{ drifted, disk_mtime, stored_mtime, disk_hash_matches }`. Never errors unless `doc_id` missing.

Internals: 2 new parallel maps `documentDiskHash` / `documentDiskMtime` track SHA256 hash + mtime of source file; refreshed on `open_document` and `persistDocumentToDisk`. `SessionState` module (`Sources/CheWordMCP/SessionState.swift`) exposes `computeSHA256`, `readMtime`, `checkDriftStatus` helpers + `SessionStateView` struct. 15 new XCTest cases.

### Changed (BREAKING)

- **`open_document`**: `track_changes` default flipped from implicit-true to explicit-`false`. Callers who want tracked edits must now pass `track_changes: true`. Rationale: majority of scripted workflows (R→Word, batch replace, document caption renumber) want clean edits; track-changes-on-default was a review-workflow artifact. Closes [#13](https://github.com/PsychQuant/che-word-mcp/issues/13).
- **`close_document`**: new `discard_changes: Bool = false`. When the doc is dirty and `discard_changes` is false/absent, returns an error message containing `E_DIRTY_DOC` listing three recovery paths (`save_document` / `discard_changes: true` / `finalize_document`). Previously the dirty check raised a generic "unsaved changes" error; now the response is machine-parseable and action-oriented. Closes [#12](https://github.com/PsychQuant/che-word-mcp/issues/12).

### Migration

```
# 2.x — implicit track-changes-on
open_document(path, doc_id)

# 3.x — pass track_changes: true to preserve 2.x behavior
open_document(path, doc_id, track_changes: true)
```

```
# 2.x — dirty close raised invalidParameter error
close_document(doc_id)  # → error "unsaved changes"

# 3.x — dirty close returns text response with E_DIRTY_DOC
close_document(doc_id)  # → "Error: E_DIRTY_DOC ..."
close_document(doc_id, discard_changes: true)  # → closes without save
```

### Not in scope (follow-up candidates)

- Multi-session concurrent editing / locking
- Undo/redo beyond `revert_to_disk`
- FSEvents-based file watching (drift detection is lazy by design)
- Diff-display in `check_disk_drift` response (just reports booleans + timestamps)
- Partial reload (`reload_from_disk` is all-or-nothing)

## [2.3.0] - 2026-04-22

### Added — text-anchor compound tool

Closes [#14](https://github.com/PsychQuant/che-word-mcp/issues/14). Eliminates the `search_text + insert_*` 2-call pattern by adding text-anchor parameters to insertion tools. A workflow that previously required 84 RPCs (Gao document: 12 images + 11 tables + 19 equations, each 2 calls for search + insert) can now be done in 42.

- **`insert_caption`** now accepts 5 anchor types (up from 3): `paragraph_index` | `after_image_id` | `after_table_index` | `after_text` | `before_text`. `text_instance: integer` (1-based, default 1) disambiguates when same phrase appears multiple times.

- **`insert_image_from_path`** now accepts `after_text` / `before_text` / `text_instance` in addition to `index` and `into_table_cell`.

- **Under the hood**: both handlers use new `InsertLocation.afterText(String, instance: Int)` and `.beforeText(...)` cases from ooxml-swift 0.9.0. Match is `substring contains` on flattened run text (cross-run safe, same algorithm as v2.0.0 `TextReplacementEngine`).

### Error handling

- **Text not found** → `Error: text 'X' not found (instance N)` with explicit search text + instance number. Fail fast, no fallback.
- **Multiple anchors provided** → `Error: exactly one of paragraph_index / after_image_id / after_table_index / after_text / before_text must be provided`.

### Depends on

- ooxml-swift 0.9.0+ (adds `.afterText` / `.beforeText` cases and `InsertLocationError.textNotFound`).

### Not in scope (follow-up)

- Regex / case-insensitive `after_text` matching (v1 is exact substring)
- Multi-paragraph-span matching
- `insert_paragraph` text-anchor support (schema exists but that tool isn't part of this bump)

## [2.2.0] - 2026-04-22

### Added — batch API tools

Two new MCP tools to reduce per-call round-trip for bulk operations (e.g., document caption renumber, which previously required 26+ separate `replace_text` calls). Closes [#18](https://github.com/PsychQuant/che-word-mcp/issues/18).

- **`replace_text_batch`** — args `{ doc_id, replacements: [{find, replace, scope?, regex?, match_case?}], stop_on_first_failure?: bool, dry_run?: bool }`. Sequential application (each item sees previous items' results). Single `storeDocument` at end (vs N saves for N `replace_text` calls). `dry_run: true` skips disk write (in-memory doc still mutated; caveat in schema).
- **`search_text_batch`** — args `{ doc_id | source_path, queries: [string | { query, case_sensitive? }] }`. Loops existing `search_text` handler per query, aggregates results into single response. Works in both Direct Mode and Session Mode.

### Semantics notes

- **Sequential ordering**: documented in `replace_text_batch` schema. Batch `[A→B, B→C]` applied in order results in `C` (not `B`).
- **Non-atomic**: per-item failures (invalid regex) reported in aggregate response; already-applied items stay applied. Use `stop_on_first_failure: true` to halt.
- **Per-item options** override: each replacement entry can set its own `scope` / `regex` / `match_case`.

### Not in scope (follow-up issues may address)

- True single-pass `TextReplacementEngine` batch API (current implementation loops `Document.replaceText`, still O(N · docSize))
- `dry_run` undo of in-memory mutation (current: only skips disk write; caller must `open_document` again to reset)

## [2.1.0] - 2026-04-22

### Fixed — MCP tool schemas expose v2.0.0 params

v2.0.0 rewrote the 4 tool handlers to accept new params (Chinese labels, `after_image_id`, `components`, `into_table_cell`, `scope`, `regex`, etc.) but **did not update the `inputSchema` JSON advertised via `tools/list`**. Result: Claude Code / Claude Desktop clients saw the OLD schema, never sent the new params, and the new handler branches never fired. This release corrects the schemas so v2.0.0 features are actually reachable.

Schema updates:

- **`insert_caption`**: `label` description lists all six valid values (`Figure` / `Table` / `Equation` / `圖` / `表` / `公式`). `paragraph_index` now optional; added `after_image_id: string` + `after_table_index: integer` (three-way anchor choice enforced in handler). Required reduced to `doc_id` + `label`.

- **`insert_equation`**: New `components: object` primary path (described with `type` discriminator + shape of `run` / `fraction` / `radical` / `subSuperScript` / `nary`). `latex` narrowed to subset-only fallback in description. Required reduced to `doc_id` only (must supply one of `components` / `latex`, enforced in handler).

- **`insert_image_from_path`**: `width` + `height` removed from `required` (auto-aspect supported). Added `into_table_cell: object` (shape `{ table_index, row, col }`). Required reduced to `doc_id` + `path`.

- **`replace_text`**: `all` removed from schema. Added `scope: string` (`body` | `all`), `regex: boolean`, `match_case: boolean`. Cross-run matching now described in the tool description.

### Infrastructure

No changes to internal engines — v2.0.0's `TextReplacementEngine`, `MathComponent` AST, `ImageDimensions`, `FieldCode` extensions, `InsertLocation` enum remain identical. This is strictly an MCP schema expose fix.

### Migration from 2.0.0

No code changes required. Clients that pulled v2.0.0 will start receiving the new `inputSchema` after the MCP server is restarted (or the plugin wrapper auto-downloads the v2.1.0 binary via version-aware check, shipped in plugin marketplace 2.0.1+).

## [2.0.0] - 2026-04-22

### Changed (BREAKING) — word-mcp-insertion-primitives Spectra change

Four MCP tools rewritten on new ooxml-swift 0.8.0 primitives. Closes [#6](https://github.com/PsychQuant/che-word-mcp/issues/6) (Phase 1-2), [#7](https://github.com/PsychQuant/che-word-mcp/issues/7) (fully), [#8](https://github.com/PsychQuant/che-word-mcp/issues/8) (Gaps A+D), [#9](https://github.com/PsychQuant/che-word-mcp/issues/9) (Phase 1-3).

- **`insert_caption` — now emits a real OOXML SEQ field**. The previous version wrote literal `{ SEQ Figure \* ARABIC }` characters into the docx; Word rendered those 23 characters verbatim. This release uses `SequenceField` (conforming to `FieldCode`) to emit proper `<w:fldChar>` begin/separate/end XML. Captions auto-number when Word opens the file and the user presses F9.
  - **New**: accepts Chinese labels `圖`, `表`, `公式` (plus English `Figure`, `Table`, `Equation`).
  - **New**: accepts exactly one of `paragraph_index` / `after_image_id` / `after_table_index` as the anchor (previously only `paragraph_index`).
  - **New**: `include_chapter_number: true` now emits a real `STYLEREF` field via `StyleRefField`, followed by `-`, then the `SEQ` field.

- **`insert_equation` — now emits structurally correct OMML**. The previous version passed LaTeX to `MathEquation` which did string substitution. This release introduces a `MathComponent` AST with nine types.
  - **New primary path**: `components:` argument — a JSON tree with `type` discriminators (`run`, `fraction`, `radical`, `subSuperScript`, `nary`).
  - **Narrowed `latex:` path**: limited to a documented subset (`\frac{a}{b}`, `\sqrt{a}`, `x^{y}`, `x_{y}`, Greek letters, ∑/∫/∏/·/×/±). Unrecognized tokens return an error naming the first bad token and referring callers to `components:`.

- **`insert_image_from_path` — width/height now optional, table-cell support added**.
  - **New**: one or both of `width` / `height` may be omitted; missing dimension auto-computed from the image's native pixel aspect ratio via `ImageDimensions.detect` (supports PNG, JPEG).
  - **New**: `into_table_cell: { table_index, row, col }` argument inserts the image as a paragraph inside the specified cell.

- **`replace_text` — now cross-run safe, with scope and regex options**. Previous per-run `contains(find)` matching failed silently across run boundaries (the document-workflow pain point in #7). New flatten-then-map algorithm.
  - **New**: cross-run matches succeed. Replacement text inherits the start run's formatting.
  - **New**: `scope: "body" | "all"` (default `"body"`). `"all"` scans headers, footers, footnotes, endnotes.
  - **New**: `regex: Bool` (default `false`) with `$1..$N` backreferences.
  - **Removed**: `all: Bool` argument. Behavior now always "replace all occurrences".

### Depends on

- ooxml-swift 0.8.0+ (was 0.5.6+).

## [1.19.0] - 2026-04-15

### Added (manuscript-review-markdown-export change in PsychQuant/macdoc)

- **New tools** — `export_revision_summary_markdown`, `compare_documents_markdown`, `export_comment_threads_markdown` (per-doc summary, multi-doc cumulative timeline, comment threading with author alias normalization). Closes [PsychQuant/che-word-mcp#2](https://github.com/PsychQuant/che-word-mcp/issues/2) [#3](https://github.com/PsychQuant/che-word-mcp/issues/3) [#4](https://github.com/PsychQuant/che-word-mcp/issues/4).
- **`AuthorAliasMap` helper** — shared canonicalization map used by the new comment-threading and timeline tools (e.g., `reviewer-pc` → `Reviewer`).
- **ooxml-swift `WordDocument.getCommentsFull()`** — additive API returning the complete `Comment` struct including `parentId` for reply threading. Existing `getComments()` tuple API unchanged.

### Changed (BREAKING)

- **`get_revisions` and `compare_documents`** — `full_text: Bool = false` parameter REMOVED, replaced by `summarize: Bool = false` with INVERTED default. Default behavior now returns complete text with no upper bound. Pass `summarize: true` to elide individual entries longer than 5000 chars (head 30 + ` [...] ` + tail 30). Closes [PsychQuant/che-word-mcp#5](https://github.com/PsychQuant/che-word-mcp/issues/5).
  - **Migration**: callers passing `full_text: true` should remove the argument (default is now complete). Callers passing `full_text: false` should replace with `summarize: true`. The MCP server rejects `full_text` with an `invalidParameter` error pointing to the new parameter name.
  - **Rationale**: silent data loss via default truncation is harder to debug than context-window overflow. LLM callers can re-invoke with `summarize: true` if they hit context limits.
  - **Policy applies to**: all current and future che-word-mcp tools that return potentially long text. The `truncateText` internal helper now centrally enforces the 5000-char threshold.

### Notes

- This entry tracks Spectra change [`manuscript-review-markdown-export`](https://github.com/PsychQuant/macdoc/tree/main/openspec/changes/manuscript-review-markdown-export) in PsychQuant/macdoc, which advances umbrella tracking issue [PsychQuant/macdoc#75](https://github.com/PsychQuant/macdoc/issues/75).

## [1.18.0] - 2026-04-14

### Fixed
- **`get_revisions` — hardcoded `prefix(30)` truncation** — Original and new revision text was truncated to the first 30 characters with `...` appended, regardless of actual length. Long insertions (e.g., entire rewritten paragraphs in Word track changes) were unreadable from the tool output; short revisions (e.g., adding an `s` suffix) had misleading `...` appended. The underlying OOXML parser always captured the full run text — the truncation was purely a display-layer bug present since v1.2.0. Fixed by routing through the existing `truncateText()` helper with a 500-character default. ([#1](https://github.com/PsychQuant/che-word-mcp/issues/1))

### Added
- **`get_revisions` — `full_text` parameter** — Opt-in flag to disable truncation entirely. When `full_text: true`, revision text is returned verbatim regardless of length. Default remains `false` (500-character head/tail summary) to protect LLM context from runaway insertions. ([#1](https://github.com/PsychQuant/che-word-mcp/issues/1))

### Changed
- **`get_revisions` — output format** — Short revisions (≤ 500 chars) now return the full text with no `...` appended. Long revisions return `<first 30 chars> [...] <last 30 chars>` via `truncateText()`, matching the format used elsewhere in the codebase (heading/compare diff output). This is a breaking change for callers that depended on the literal `prefix(30)...` output.

## [1.17.0] - 2026-03-11

### Added
- **Session State Management** — Track dirty state, autosave, and track changes enforcement per document (contributed by [@ildunari](https://github.com/ildunari))
- **`finalize_document`** — Save and close in one guarded step, reusing original path when available
- **`get_document_session_state`** — Inspect session state (dirty, autosave, track changes, save/close readiness)
- **`autosave` parameter** — `open_document` and `create_document` now accept `autosave: true` for auto-persist after each edit
- **Shutdown flush** — Server auto-saves dirty documents with known paths on shutdown
- **Duplicate docId guard** — `create_document` and `open_document` reject reusing an already-open docId
- **Track changes by default** — Documents opened/created automatically enable track changes
- **Unit tests** — 12 tests covering session state, dirty tracking, autosave, finalize, and shutdown flush

### Changed
- `save_document` — `path` is now optional; reuses original opened path when omitted
- `close_document` — Blocks closing documents with unsaved changes (use `save_document` first or `finalize_document`)
- Total tool count: 146 → 148

## [1.16.0] - 2026-03-10

### Added
- **Dual-Mode Access** — 15 read-only tools now support both `source_path` (Direct Mode) and `doc_id` (Session Mode): `get_document_info`, `get_paragraphs`, `list_images`, `list_styles`, `get_tables`, `list_comments`, `list_hyperlinks`, `list_bookmarks`, `list_footnotes`, `list_endnotes`, `get_revisions`, `get_document_properties`, `search_text`, `get_word_count_by_section`, `get_section_properties`
- **MCP Server Instructions** — Server now returns structured instructions during `initialize` handshake, helping AI agents understand Direct Mode vs Session Mode usage patterns
- **`resolveDocument` helper** — Internal helper for dual-mode document resolution with lock file detection

### Improved
- Session-only tools (`insert_paragraph`, `save_document`, etc.) now include `（需先 open_document）` in description
- Dual-mode tools include `（支援 Direct Mode）` in description

## [1.15.2] - 2026-03-07

### Improved
- **list_all_formatted_text** — clarify tool description to explicitly list required `format_type` parameter values, reducing LLM misuse

## [1.15.1] - 2026-03-01

### Fixed
- **Heading Heuristic style fallback** — resolve fontSize and bold from paragraph style inheritance chain when runs don't have explicit formatting (fixes heuristic not triggering on real-world Word documents)

### Changed
- Upgrade `word-to-md-swift` 0.3.0 → 0.3.1

## [1.15.0] - 2026-03-01

### Added
- **Practical Mode: EMF→PNG auto-conversion** — non web-friendly image formats (EMF/WMF/TIFF/BMP) are automatically converted to PNG via AppKit during `export_markdown`
- **Practical Mode: Heading Heuristic** — statistically infers heading levels from font size distribution when documents lack Word Heading Styles (bold + short + larger-than-body → H1~H6)

### Changed
- Upgrade `word-to-md-swift` 0.2.0 → 0.3.0 (Practical Mode features)
- Upgrade `doc-converter-swift` 0.2.0 → 0.3.0 (`preserveOriginalFormat`, `headingHeuristic` options)
- Upgrade `ooxml-swift` 0.5.0 → 0.5.1 (EMF/WMF MIME type support)

## [1.14.0] - 2026-03-01

### Changed
- `export_markdown` switched from macdoc CLI delegation to embedded `word-to-md-swift` library
  - No external binary dependency (`~/bin/macdoc` no longer required)
  - Restored `doc_id` parameter: convert in-memory documents without saving to disk first
  - `source_path` still supported: direct .docx → Markdown conversion
  - Removed `marker` parameter (use macdoc CLI directly for Marker format)
  - Binary size impact: +1MB (32MB → 33MB)

### Added
- `word-to-md-swift` v0.2.0 as direct dependency (with `doc-converter-swift`, `markdown-swift`)

### Removed
- `MACDOC_PATH` environment variable support (no longer needed)
- macdoc CLI Process() delegation code

## [1.13.0] - 2026-03-01

### Changed
- Upgrade `ooxml-swift` 0.4.0 → 0.5.0 (parallel `parseBody` with multi-core)
  - Large documents parsed in parallel using `DispatchQueue.concurrentPerform`
  - 976K docx: ~1.8s → **~0.64s** (2.8x speedup, 47x vs original XPath)
  - Small documents (<200 elements) unaffected (serial path)

## [1.12.1] - 2026-03-01

### Changed
- Upgrade `ooxml-swift` 0.3.0 → 0.4.0 (XPath → children traversal performance fix)
  - Large documents (11K+ runs, e.g. 976K .docx) go from >30s hang to ~2.3s
  - Eliminates O(n²) XPath evaluation in `parseRun`, `parseDrawing`, `parseInlineDrawing`, `parseAnchorDrawing`

## [1.12.0] - 2026-02-28

### Changed
- `export_markdown` now uses `source_path` for direct .docx → Markdown conversion
  - No need to call `open_document` first — pass the file path directly
  - Removed `doc_id` parameter (was used for in-memory documents)
  - Added Word lock file (`~$`) detection — refuses conversion if file is open in Microsoft Word

## [1.11.1] - 2026-02-28

### Fixed
- Fix `export_markdown` stdout mode failing due to `fsync()` on pipe
  - Use temp file with `-o` flag instead of reading stdout pipe directly

## [1.11.0] - 2026-02-28

### Changed
- `export_markdown` now delegates to `macdoc` CLI instead of embedding `word-to-md-swift` library
  - Removes API mirroring burden (ConversionOptions changes no longer require MCP updates)
  - CLI uses streaming O(1) memory for large documents
  - Simplified parameters: `doc_id`, `path`, `marker`, `include_frontmatter`, `hard_line_breaks`
  - Removed `fidelity`, `figures_directory`, `metadata_output`, `use_html_extensions` (handled by macdoc)
  - Supports `MACDOC_PATH` environment variable for custom binary location

### Removed
- `word-to-md-swift` dependency (replaced by macdoc CLI delegation)
- `doc-converter-swift` transitive dependency

## [1.10.0] - 2026-02-28

### Changed
- Upgrade `export_markdown` with Tier 1-3 fidelity support:
  - `fidelity` parameter: `markdown` (default), `markdown_with_figures`, `marker`
  - `figures_directory`: image extraction for Tier 2+
  - `metadata_output`: lossless YAML sidecar for Tier 3
  - `include_frontmatter`, `use_html_extensions`, `hard_line_breaks` options
- Update MCP Swift SDK 0.10.2 → 0.11.0 (tool annotations, HTTP transport)
- Update `ooxml-swift` 0.2.0 → 0.3.0 (Equatable conformance, 179 tests)
- Update `word-to-md-swift` 0.1.0 → 0.2.0 (FigureExtractor, MetadataCollector, Tier 2/3)
- Update `doc-converter-swift` 0.1.0 → 0.2.0 (FidelityTier, extended ConversionOptions)

## [1.9.0] - 2026-02-28

### Changed
- `export_markdown` now uses `word-to-md-swift` library for significantly better Markdown output
  - Streaming architecture (O(1) memory)
  - Proper heading detection via semantic annotations
  - List detection (bullet + numbered) with nesting support
  - Table formatting with alignment
  - Inline styling (bold, italic, strikethrough, code)
  - Special character escaping
  - Optional YAML frontmatter
- Switched all dependencies from `path:` to `url:` remote dependencies
- Updated `ooxml-swift` to v0.2.0 (removed built-in `toMarkdown()`, now a clean OOXML parser)
- Updated description to reflect 145 tools

### Added
- `word-to-md-swift` v0.1.0 as new dependency for high-quality Word→Markdown conversion

## [1.8.0] - 2026-02-03

### Changed
- Remove `maxDiffs = 50` hard limit in `compare_documents` — full results returned by default (no irreversible truncation)
- Add `max_results` optional parameter (default 0 = unlimited) for caller-controlled diff limiting
- Add `heading_styles` optional parameter for custom heading style recognition in structure mode
- Improve structure mode heading detection with heuristic fallback (`keepNext` + short text, marked with `(?)`)
- Increase `truncateText` default from 200 to 500 characters

### Removed
- Hard-coded `maxDiffs = 50` truncation logic
- Old `.mcpb` and `.mcpb.zip` release artifacts from repository

## [1.7.0] - 2026-02-03

### Added
- `compare_documents` - Server-side document comparison with paragraph-level diff (total 105 tools)
  - Hash-based LCS algorithm for paragraph alignment
  - Four modes: `text` (default), `formatting`, `structure`, `full`
  - Smart MODIFIED detection via word-level Jaccard similarity (>50% threshold)
  - Context lines support (0-3 unchanged paragraphs around diffs)
  - ~90% token savings vs client-side diff with two `get_text_with_formatting` calls

### Changed
- Updated tool count from 104 to 105

## [1.6.0] - 2026-01-27

### Added
- New academic document analysis tools (total 104 tools):
  - `search_text_with_formatting` - Search text and display formatting at match positions (bold, italic, color markers)
  - `list_all_formatted_text` - List all text with specific formatting (e.g., all italic text, all bold text, specific color)
  - `get_word_count_by_section` - Word count by section with customizable markers (e.g., Abstract, Methods, References) and exclusion support

### Changed
- Updated tool count from 101 to 104

### Use Cases
- Academic paper review: quickly verify italic formatting for statistical terms
- Anonymization check: search for specific text and verify no highlighting remains
- Journal submission: count main text words excluding References section

## [1.5.0] - 2026-01-19

### Added
- `insert_image_from_path` - Insert image from file path (recommended for large images, avoids base64 transfer overhead)

### Changed
- Updated tool count from 100 to 101

### Fixed
- Fixed crash when inserting large images via base64 - now users can use file path instead

## [1.4.0] - 2026-01-18

### Added
- New image export tools (total 100 tools):
  - `export_image` - Export a single image to file by image ID
  - `export_all_images` - Export all images to a directory

### Changed
- Updated tool count from 98 to 100

## [1.3.0] - 2026-01-18

### Added
- New formatting inspection tools (total 98 tools):
  - `get_paragraph_runs` - Get all runs (text fragments) in a paragraph with formatting info (color, bold, italic, font size, etc.)
  - `get_text_with_formatting` - Get document text with Markdown-style format markers (**bold**, *italic*, {{color:red}}, etc.)
  - `search_by_formatting` - Search for text with specific formatting (e.g., find all red text, all bold text)
- Added `mcpb/PRIVACY.md` - Privacy policy documentation

### Changed
- Updated tool count from 95 to 98

## [1.2.1] - 2026-01-16

### Fixed
- Added missing `capabilities: .init(tools: .init())` to Server initialization
- This fixes the "Failed to connect" issue in Claude Code

## [1.2.0] - 2026-01-16

### Added
- New tools for enhanced document manipulation (total 95 tools):
  - `insert_text` - Insert text at specific position in paragraph
  - `get_document_text` - Alias for `get_text` with more intuitive naming
  - `search_text` - Search text and return all matching positions
  - `list_hyperlinks` - List all hyperlinks in document
  - `list_bookmarks` - List all bookmarks in document
  - `list_footnotes` - List all footnotes in document
  - `list_endnotes` - List all endnotes in document
  - `get_revisions` - Get all revision tracking records
  - `accept_all_revisions` - Accept all tracked changes at once
  - `reject_all_revisions` - Reject all tracked changes at once
  - `set_document_properties` - Set document metadata (title, author, etc.)
  - `get_document_properties` - Get document metadata

## [1.1.0] - 2026-01-16

### Fixed
- Fixed MCPB manifest.json format to comply with 0.3 specification
- Changed `author` from string to object format
- Changed `repository` from string to object format
- Removed unsupported fields: `id`, `platforms`, `capabilities`

## [1.0.0] - 2026-01-16

### Added
- Initial release with 83 MCP tools for Word document manipulation
- Complete OOXML support without Microsoft Word dependency
- Pure Swift implementation as single binary
- MCPB package for easy distribution

### Changed
- Refactored to use [ooxml-swift](https://github.com/PsychQuant/ooxml-swift) as external dependency
- Updated MCP SDK to 0.10.2

### Document Management
- `create_document`, `open_document`, `save_document`, `close_document`
- `list_open_documents`, `get_document_info`

### Content Operations
- `get_text`, `get_paragraphs`, `insert_paragraph`, `update_paragraph`
- `delete_paragraph`, `replace_text`

### Formatting
- `format_text`, `set_paragraph_format`, `apply_style`

### Tables
- `insert_table`, `get_tables`, `update_cell`, `delete_table`
- `merge_cells`, `set_table_style`

### Style Management
- `list_styles`, `create_style`, `update_style`, `delete_style`

### Lists
- `insert_bullet_list`, `insert_numbered_list`, `set_list_level`

### Page Setup
- `set_page_size`, `set_page_margins`, `set_page_orientation`
- `insert_page_break`, `insert_section_break`

### Headers & Footers
- `add_header`, `update_header`, `add_footer`, `update_footer`
- `insert_page_number`

### Images
- `insert_image`, `insert_floating_image`, `update_image`
- `delete_image`, `list_images`, `set_image_style`

### Export
- `export_text`, `export_markdown`

### Hyperlinks & Bookmarks
- `insert_hyperlink`, `insert_internal_link`, `update_hyperlink`
- `delete_hyperlink`, `insert_bookmark`, `delete_bookmark`

### Comments & Revisions
- `insert_comment`, `update_comment`, `delete_comment`, `list_comments`
- `reply_to_comment`, `resolve_comment`
- `enable_track_changes`, `disable_track_changes`
- `accept_revision`, `reject_revision`

### Footnotes & Endnotes
- `insert_footnote`, `delete_footnote`
- `insert_endnote`, `delete_endnote`

### Field Codes
- `insert_if_field`, `insert_calculation_field`, `insert_date_field`
- `insert_page_field`, `insert_merge_field`, `insert_sequence_field`
- `insert_content_control`

### Advanced Features
- `insert_repeating_section`, `insert_toc`
- `insert_text_field`, `insert_checkbox`, `insert_dropdown`
- `insert_equation`, `set_paragraph_border`, `set_paragraph_shading`
- `set_character_spacing`, `set_text_effect`
