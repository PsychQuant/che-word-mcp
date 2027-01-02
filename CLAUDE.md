<!-- SPECTRA:START v1.3.0 -->

# Spectra Instructions

This project uses Spectra for Spec-Driven Development(SDD). Specs live in `docs/spectra/specs/`, change proposals in `docs/spectra/changes/`.

## Skills

Each `/spectra-*` skill carries its own trigger description; these are the groups:

- Shape and plan → `/spectra-discuss`, `/spectra-propose`
- Continue tasks for an identified change → `/spectra-apply`
- Update requirements or plans for an identified change → `/spectra-ingest`
- Quality gate → `/spectra-verify`, `/spectra-review`, `/spectra-analyze`, `/spectra-audit`, `/spectra-drift`, `/spectra-debug`
- Finish → `/spectra-archive`, `/spectra-commit`

Explicit skill invocation takes precedence. Apply existing authorization within its unchanged scope.

## Workflow

discuss? → propose → apply ⇄ ingest → verify / review → archive

- `discuss` is optional — skip if requirements are clear
- Requirements change mid-work? Plan mode → `ingest` → resume `apply`

## Parked Changes

Changes can be parked（暫存）— temporarily moved out of `docs/spectra/changes/`. Parked changes won't appear in `spectra list` but can be found with `spectra list --parked`. To restore: `spectra unpark <name>`. The `/spectra-apply` and `/spectra-ingest` skills disclose parking and restore when the named operation is already explicitly requested; respect a known refusal, otherwise ask for missing authorization.

<!-- SPECTRA:END -->

# che-word-mcp 開發指引

## 專案結構

```
che-word-mcp/
├── Sources/
│   └── CheWordMCP/
│       └── Server.swift          # MCP Server 主程式（工具清單在 allTools）
├── mcpb/                         # MCPB 打包目錄
│   ├── manifest.json             # MCPB 設定檔
│   ├── server/
│   │   └── CheWordMCP            # 編譯後的 binary（需手動複製；建置產物，不進版控）
│   ├── che-word-mcp.mcpb         # 打包好的 mcpb 檔案（建置產物，不進版控）
│   ├── PRIVACY.md
│   └── README.md
├── Package.swift                 # Swift 專案設定
├── Package.resolved              # 依賴鎖定
├── CHANGELOG.md                  # 版本歷史
├── README.md                     # 英文文檔
├── README_zh-TW.md               # 繁體中文文檔
└── LICENSE
```

## 重要路徑規則

### Binary 安裝位置
- **本地開發**: `~/bin/CheWordMCP`
- **mcpb 打包**: `mcpb/server/CheWordMCP`

### mcpb 打包檔位置
- **正確**: `mcpb/che-word-mcp.mcpb`
- **錯誤**: 專案根目錄（不要放在這裡！）

### 編譯與部署流程
```bash
# 1. 編譯
swift build -c release

# 2. 複製 binary 到安裝位置
cp .build/release/CheWordMCP ~/bin/
cp .build/release/CheWordMCP mcpb/server/

# 3. 打包 mcpb（在 mcpb/ 目錄內執行）
cd mcpb && zip -r che-word-mcp.mcpb . && mv che-word-mcp.mcpb ../mcpb/
# 或
cd mcpb && zip -r che-word-mcp.mcpb .
```

## 版本更新 Checklist

更新版本時需要修改：
1. `mcpb/manifest.json` - version 欄位
2. `CHANGELOG.md` - 新增版本條目
3. `README.md` 與 `README_zh-TW.md` - 新增或移除工具時，把它加進（或移出）工具表、更新該分類標題的數字與總數；
   `Issue306ToolCountDocsTests`（`swift test`）檢查下面這些（#306、#311）：
   - 兩份 README 的工具表列出 `allTools` 的每個工具各一次；每一列的第一格只寫一個工具
   - 工具段落裡的寫法只有一種，別的寫法測試會失敗、不會略過：含 `|` 的行要以 `|` 開頭與結尾（儲存格裡要寫 `|` 時寫成 `\|`，它算儲存格的內容）；標題不縮排；不放 HTML 註解；不放程式碼區塊（三個反引號或三個 `~`）；工具列要在表頭列與分隔列底下（表頭與第一列之間不能有空行，分隔列的格數要和表頭一樣），分隔列以下每一列的第一格都要是工具，表格底下要空一行（或接標題）；標題的井號後面用幾個空格或 Tab 都可以；工具段落的標題不能落在上方還沒關上的 HTML 註解或程式碼區塊裡
   - 底下有工具列的分類標題一定要寫數字（沒有工具列的標題，只有照這個寫法寫了數字時才會被檢查，數字要是 0；寫成 `(N Tools)` 這類別的寫法、底下又沒有工具列時，當成沒有寫數字，不檢查），寫法是 `(N tools`（英文，後面不接英文字母）或 `(N 個`（中文），數字等於該分類的工具列數；寫成 `(1 tool)`、`(N Tools)`、`（N 個）`（N 代表數字），或有工具列卻沒寫數字，測試都會失敗
   - 分類裡的子表標籤（例如 `Core (6):`、`基本 (6)：`）的數字，等於它到下一個標籤、下一個三級標題或工具段落結尾之間的工具列數；分類有子表標籤時，工具列都要放在某個標籤底下。在有工具列的分類裡，看起來像標籤的行一定要是這種寫法：半形括號、整數的 `(N)`、`(N, …)` 或 `(N，…)`（測試看的是 `(N` 後面接 `)` 或逗號），行尾是冒號、冒號後面沒有粗體記號。看起來像標籤的行有兩種（標題不算；數字與括號半形、全形都算，行尾的 `*` 與空白先略過）：以冒號結尾、含左括號緊接數字；或少了冒號，以一對括號結尾，括號裡是整數或小數、後面可接逗號與文字。別的寫法測試會失敗；沒有工具列的三級標題底下，這種行只是說明文字
   - 工具段落標題的總數寫成 `(N Total)`（英文）或 `（共 N 個）`（中文）；各分類的數字加起來等於這個總數，總數等於 `allTools` 的工具數
   - 兩份 README 開頭功能列的工具總數（「N MCP Tools」／「N MCP 工具」）與比較表的總數（「Tools Count」／「工具數量」）
   - 兩份 README 各有一個版本歷史段落（`## Version History`／`## 版本歷史`），標題從行首寫起；段落裡要有一行以文字開頭、接著寫 `[CHANGELOG.md](CHANGELOG.md)` 的連結（前面只能有文字、空格、半形逗號與句號，這一行的上一行要是空行或段落的標題，下一行要是空行或已在段落之外），測試只認這一種寫法，段落裡不放 HTML 註解、程式碼區塊與以 `<` 開頭的行，段落的標題不能落在上方還沒關上的 HTML 註解或程式碼區塊裡，不放版本表：第一格以版本號開頭的表格列會失敗，版本號寫成粗體、斜體、刪除線、行內程式碼或連結（含參照式連結），用大寫 `V`，表格列不以 `|` 開頭，或整張表放在 `>` 引用裡也一樣。段落以外的表格不受這一條限制
   - 工具支援 Direct Mode 時（schema 有 `source_path`，`doc_id` 不是必填），兩份 README 裡它那一列的說明要寫 `Direct Mode`，不支援的工具不能寫；`README.md` 的 Direct Mode 表、server instructions 與 `docs/two_mode.md` 的工具表也要列出它（`Issue308DirectModeListTests`，#308、#319）
   - 兩份 README 的工具段落與版本歷史段落，以及 `README.md` 的 Direct Mode 表格，再用 Markdown parser（`swift-markdown`，只有測試用到）讀一次，讀到的標題、工具、標籤、連結與版本號要和逐行規則一致，不一致就失敗（#339）。擋下的寫法有：用底線（下一行一排 `-` 或 `=`）寫的標題；段落的標題或 Direct Mode 計數行落在 HTML 區塊或收合的 `<details>` 裡；子表標籤寫成四到六級標題，或用 `__`、`<b>` 包起來；版本號包在行內 HTML 裡；工具段落裡放 HTML 區塊（一行以 `<img>`、`<h2>`、`<table>` 這類標籤開頭，兩種讀法都不看 HTML 裡面）；單獨的 CR 換行。parser 是另外加的一次核對，不取代逐行規則
   - `server.json` 的 description、server instructions、`skills/che-word-mcp/SKILL.md`（整份）與本檔，沒有過期的工具總數。算作「寫出的工具總數」的寫法只有一種：數字（前面不緊接數字或 `.`）、最多一個空白字元、可有 `MCP` 與 `個`（順序不拘，合計最多兩個，各自後面最多一個空白字元），後面接 `tools`（不分大小寫，後面不緊接英文字母）或 `工具`。以 N 代表數字，`N tools`、`N Tools`、`N MCP tools`、`N 工具`、`N 個工具`、`N 個 MCP 工具` 都算；`1 tool`、`Core (6):`、`3 toolbars` 不算（這一行不寫出實際數字，因為本檔也在受檢範圍內）
   - `mcpb/manifest.json` 的 description 不寫版本號、也不寫工具數，寫對的數字也一樣。測試擋的是符合 `\bv?\d+\.\d+(\.\d+)?\b` 的字串，以及上一條定義的「寫出的工具總數」；其他寫法測試擋不到，仍照這條規則不寫
4. **新增／移除某工具的「目前未實作」註記時，同步更新 `README.md` 與
   `README_zh-TW.md` 裡對該工具（或該工具所屬能力分類，如 Watermark CRUD）
   的敘述**——工具數量不變時上面第 3 項不會觸發，但過度宣稱能力（description
   誠實、README 卻仍寫成可用 CRUD）是使用者會直接被誤導的落差（#210）。
5. **`Sources/CheWordMCP/Server.swift` 的 `static let serverVersion`**——
   MCP `initialize` handshake 回報給 client 的版本，單一來源（`Server(...)`
   建構時直接讀這個常數，不要再改回內嵌字面量）。這個常數曾經漏改超過
   兩個大版本（#211）。
6. **`server.json`**——`version`、`packages[0].version`、
   `packages[0].identifier`（下載網址裡的 `vX.Y.Z`）三處都要跟著改；
   `packages[0].fileSha256` 由 `scripts/release.sh` 在發版成功後自動寫回，
   不要事先手填（見下段）。

以上六項中，第 1、5、6 項（manifest.json／serverVersion／server.json 的
version 與 identifier）由 `scripts/release.sh` 的 `[0.3/7]` 步驟在建置前
fail-fast 檢查。`server.json` 的 `fileSha256` 是**簽章後** binary 的 sha256，
而 `codesign --timestamp` 每次簽章都會嵌入新的時間戳，同一份 bytes 簽兩次
sha 就不同，所以發版前不可能知道正確值：`scripts/release.sh` 在 `[post]`
步驟把這次實際的 sha 寫回 `server.json`，發版後要 commit 這個變更（下一次
發版的乾淨工作樹檢查會擋住沒 commit 的情況）。第 5 項另有 `Issue211VersionConsistencyTests`（`swift test`）
鎖住 `serverVersion` 與 `mcpb/manifest.json` 的一致性，每次 `swift test`
都會跑，不必等到真的要發版才發現漏改（#211）。

`scripts/release.sh` 的 `[0.5/7]` 步驟在建置前會跑 `PREFLIGHT_TESTS` 列出的測試 class（#311）：
`ScriptPipelineParityTests`、`Issue211VersionConsistencyTests`、`Issue306ToolCountDocsTests`、
`Issue308DirectModeListTests`、`Issue312DocAccuracyTests`。任何一個失敗就不發版（腳本以 3 結束，不會進到建置；`Issue306ToolCountDocsTests` 裡有測試在暫存的 repo 裡用替身的 `swift`、`xcrun`、`gh` 實際執行腳本來確認這一點）。這張清單是封閉的，
`Issue306ToolCountDocsTests` 會檢查腳本裡列的正好是這五個；要增減時，規格
`che-word-mcp-tool-count-docs`、腳本與測試三處一起改。`Issue306ToolCountDocsTests` 分在幾個檔案（`Issue306ToolCountDocsTests+….swift`），都是同一個 class 的 extension，前置檢查會一起跑，不必改清單。

改這些文件檢查的規則時，跑 `python3 scripts/tests/docs-check-mutations.py`：它在 `.build` 底下的副本裡一次拿掉一條規則，確認有測試失敗。新增或改寫規則時，把那一條加進腳本的 `MUTATIONS`。

## GitHub Release

發布新版本時：
```bash
# 建立 tag 並推送
git tag v1.x.0
git push origin v1.x.0

# 建立 release 並上傳 mcpb
gh release create v1.x.0 --title "v1.x.0 - 功能描述" --notes "..."
gh release upload v1.x.0 mcpb/che-word-mcp.mcpb
```

## 相關專案

- **ooxml-swift**: https://github.com/PsychQuant/ooxml-swift（核心 OOXML 庫）
- **macdoc**: /Users/che/Developer/macdoc（Word→MD 轉換 CLI，export_markdown 委託目標）

## 規格放在哪裡

本 repo 工具的行為規格在 `docs/spectra/specs/`（2026-11-17 從 macdoc 的 `openspec/specs/` 搬來 14 份）。
橫跨幾個 repo 的約定留在 macdoc 的 `openspec/specs/`，例如 `che-word-mcp-script-pipeline-tools`（CLI 與 MCP 共用
同一條腳本管線）；改到這類規格時，在 macdoc 開 change。
- **che-claude-plugins**: 包含此專案的 plugin 定義
