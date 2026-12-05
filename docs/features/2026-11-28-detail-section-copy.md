# 功能規格：`NetworkDetailView` 與 `LogDetailView` 區塊獨立一鍵複製（§P35）

- **日期**：2026-11-28
- **來源**：`docs/brainstorm/2026-11-18-features-brainstorm.md` §P35（源自 §Z4 單區塊複製）；需求經 gen-grill 盤問確認
- **Effort**：trivial~low ｜ **排查價值**：⭐⭐⭐⭐

---

## 1. 使用者故事

> 作為一位在實機上排查問題的 QA／開發者，打開 `NetworkDetailView` 或 `LogDetailView` 時，
> 我希望**每個長內容區塊（Headers、Body、Stack Trace、Log Data）的標題列右側都有一顆複製按鈕，點一下就只複製該區塊**，
> 這樣我能直接把 Response Body 貼到 Postman、把 Request Headers 貼進 cURL、把 Stack Trace 貼到 issue，不用在小螢幕上長按拖選上千字。

### 為什麼需要這項改進

- 行動裝置上長按選取上千字的 JSON body 或數十行 headers 很痛苦，而且容易誤觸全選。
- 兩個 detail view 目前只有 AppBar 選單能「整筆」複製（`network_detail_view.dart:57-79` 的 cURL／純文字／Agent Prompt；`log_detail_view.dart:47-73` 的 concise／raw／Agent Prompt）。只想要其中一段時，得先整筆貼出來再手動刪掉其他部分。
- 實查結果：全 repo 沒有 `safeCopyToClipboard`，也沒有任何區塊層級的複製入口，所以這項功能尚未實作。
- 既有 `Clipboard.setData` 呼叫都沒有防護。剪貼簿不可用時（headless、受限平台）會直接拋出例外，所以新的複製入口要有統一的安全封裝。

---

## 2. 行為契約（使用者可見行為）

### 2.1 各區塊的複製內容

| 畫面 | 區塊 | 按鈕位置 | 複製內容 | 無內容時 |
|:---|:---|:---|:---|:---|
| `NetworkDetailView` | Request Headers | 區塊標題列最右側 | 每行 `key: value`，行與行以 `\n` 分隔，**結尾沒有換行**；保留原始 key 大小寫與順序；依 `redactSensitiveData` 遮蔽敏感鍵（見 2.2） | headers 為 null 或空：**不顯示按鈕**（畫面仍顯示 `(none)`） |
| | Request Body | 區塊標題列最右側 | `isRequestJson` 為 true 時複製 `prettyJson(requestBody)`，否則複製原文 | 區塊本來就不顯示（既有行為） |
| | Response Headers | 區塊標題列最右側 | 同 Request Headers | 同 Request Headers |
| | Response Body | 區塊標題列最右側 | `isResponseJson` 為 true 時複製 `prettyJson(responseBody)`，否則複製原文 | 區塊本來就不顯示（既有行為） |
| | Exception Details › Stack Trace | 「Stack Trace」子標題列最右側 | `errorStackTrace` 原文，**不含** Kind／Error Type／Error | 子標題本來就不顯示（既有行為） |
| `LogDetailView` | Stack Trace | 標題列最右側，與既有 `Show raw`／`Show concise` 切換鈕並排 | **按下當下畫面顯示的版本**：concise 模式為 `normalizeStackTrace(stackTrace)`，raw 模式為原始 `stackTrace` | 區塊本來就不顯示（既有行為） |
| | Data | 區塊標題列最右側 | 整包 `entry.data` 轉成 2 格縮排的 JSON；非 JSON 原生值（如 `DateTime`）以 `toString()` 呈現，與 `JsonTreeViewer` 的「Show raw」畫面一致；有循環參照時不崩潰 | data 為 null 或空：**不顯示按鈕**（畫面仍顯示 `(no data)`） |

說明：

- **Body 規則與既有純文字匯出相同**：`prettyJson` 解析失敗（例如 body 被截斷）時退回原文，所以截斷標記 `kTruncatedMarker` 會照原樣留在複製內容裡。這和 `buildPlainText` 的 body 輸出一致。
- **「無內容 → 無按鈕」是同一條規則**：Body 與 Stack Trace 區塊在沒有內容時本來就整塊不顯示；Headers 與 Log Data 的區塊仍會顯示（裡面是佔位文字），但不提供複製鈕。這樣佔位字串就不會覆蓋掉使用者原本的剪貼簿內容。
- **不加按鈕的區塊**：`General`、`Query Parameters`、`Response Preview`（見第 3 節）。
- **按鈕外觀與無障礙**：所有按鈕使用 `Icons.copy`（repo 內 `table_rows_view.dart`、`layout_inspect_overlay.dart` 已用此圖示），tooltip 固定為 `Copy <區塊標題>`，也就是 `Copy Request Headers`、`Copy Request Body`、`Copy Response Headers`、`Copy Response Body`、`Copy Stack Trace`、`Copy Data`。tooltip 同時作為螢幕閱讀器標籤與測試定位依據。

### 2.2 Headers 遮蔽

- 依 `NetworkDetailView.redactSensitiveData` getter 決定是否遮蔽。有傳 `inspector` 時以 `inspector.redactSensitiveData` 為準，沒傳時用建構式參數（預設 `true`）。**不可直接讀 `_redactParam`**，否則有傳 `inspector` 的入口，遮蔽結果會和 AppBar 選單的 cURL／純文字匯出不一致。
- 遮蔽規則沿用 `lib/src/utils/redaction.dart` 的 `redactHeaders`：`authorization`、`cookie`、`set-cookie`、`x-api-key`（不分大小寫）的值換成 `kRedactedValue`（`••••`），key 保留原樣。
- **畫面顯示不變**：`KeyValueTable` 照常顯示原值。只有離開 App 的路徑（剪貼簿）才遮蔽。
- header 值不是字串時（例如 `List`），以 `toString()` 輸出，與 `buildPlainText` 現行行為相同。

### 2.3 `safeCopyToClipboard` 契約

- **位置與簽章**：`lib/src/utils/clipboard_utils.dart`（新檔），`Future<void> safeCopyToClipboard(BuildContext context, String text)`。
- **成功**：寫入剪貼簿後顯示 SnackBar `Copied to clipboard`。
- **失敗**：`Clipboard.setData` 拋出 `Exception`（例如 `PlatformException`、`MissingPluginException`）時，不往外拋，改顯示 SnackBar `Copy failed — clipboard unavailable`。`Error` 代表程式 bug，不捕捉。
- **async 安全**：在 `await` 之前先取得 `ScaffoldMessenger.maybeOf(context)`，跨過 async gap 後不再使用 `context`。找不到 messenger 時直接靜默結束，不拋錯。
- **不是 public API**：不從 `lib/flutter_inspector_kit.dart` 匯出。
- **不涉及條件匯出**：`Clipboard` 來自 `flutter/services.dart`，IO 與 Web 共用同一份實作，不需要 `_io.dart`／`_web.dart` 分流，所以不觸及 CLAUDE.md 不變式 #4。

### 2.4 不變式核對

- 只讀取 `entry` 既有欄位，不新增 buffer、不進時間軸、不動 `revision`／`mergedTimeline()`（不變式 #1、#2、#3 不受影響）。
- 不引入任何狀態管理套件（不變式 #5）。`LogDetailView` 的 `_isConcise` 仍是唯一的本地狀態。

---

## 3. 範圍邊界

### ✅ 做

- `lib/src/utils/clipboard_utils.dart`（新）：`safeCopyToClipboard`。
- `lib/src/utils/network_formatters.dart`：公開 headers 的 `key: value` 格式化函式供 UI 重用。`buildPlainText`／`buildCurl` 的輸出必須**逐字不變**。
- `lib/src/ui/widgets/detail_section.dart`：放置複製按鈕的共用位置（設計方向見第 5 節）。
- `lib/src/ui/dashboard/tabs/network/network_detail_view.dart`：Request／Response Headers、Request／Response Body、Exception Details 的 Stack Trace 加入複製鈕。
- `lib/src/ui/dashboard/tabs/console/log_detail_view.dart`：Stack Trace、Data 加入複製鈕（Data 不在 brainstorm 原清單內，是盤問時確定納入的）。
- 若要讓 Log Data 的複製內容和「Show raw」逐字一致，可以公開 `lib/src/ui/widgets/json_tree_viewer.dart` 的 raw JSON 編碼邏輯（僅限套件內部使用）。
- 測試：`test/ui/tabs/network_detail_view_test.dart`、`test/ui/tabs/log_detail_view_test.dart`、`test/utils/clipboard_utils_test.dart`（新）。

### ❌ 不做（明確排除）

| 排除項 | 理由 |
|:---|:---|
| 把兩個 detail view 既有的 7 處 `Clipboard.setData`（AppBar 選單的整筆複製／分享 fallback）改走 `safeCopyToClipboard` | Q4 明確排除；整筆複製路徑行為維持原樣 |
| 遷移其他模組的 `Clipboard.setData`（`json_tree_viewer.dart`、`table_rows_view.dart`、`export_report_sheet.dart`、`layout_inspect_overlay.dart`） | 不在需求內，另案處理 |
| `General`、`Query Parameters` 區塊加複製鈕 | Q4 明確排除；General 欄位短，長按即可；Query 參數已包含在 URL 與 cURL 中 |
| `Response Preview` 加複製鈕 | 內容是圖片，沒有可複製的文字 |
| 畫面上的 headers 遮蔽 | Q4 明確排除；排查時需要看原值，遮蔽只套用在剪貼簿 |
| 遮蔽 Body 內的 JSON 敏感欄位（如 `token`） | 與既有 `buildPlainText`／`buildCurl` 一致，不在本範圍 |
| 遮蔽 Log Data | 與既有 `Copy concise`／`Copy raw`（`buildLogPlainText`）一致 |
| 複製整個 Exception Details 區塊（Kind／Error Type／Error） | 只要 Stack Trace；Error 只有一行，長按即可 |
| `NavigatorDetailView` 加複製鈕 | 不在需求內 |
| 複製格式選擇（如 headers 輸出成 JSON 或 cURL `-H`） | YAGNI |
| 合併 `agent_prompt.dart` 的 `_writeHeaders` | 格式不同（有縮排與標籤），合併會改變 Agent Prompt 輸出 |
| README、CHANGELOG 更新 | 依專案慣例，於 release commit 統一處理 |

---

## 4. 驗收條件

| # | 條件 | 驗證方式 |
|:---:|:---|:---|
| 1 | `NetworkDetailView` 顯示含 request／response headers 與 body 的 entry 時，`Copy Request Headers`、`Copy Request Body`、`Copy Response Headers`、`Copy Response Body` 各有一顆按鈕；`General`、`Query Parameters` 區塊沒有複製鈕 | Widget 測試 |
| 2 | Request Headers 為 `{'Content-Type': 'application/json', 'Authorization': 'Bearer secret'}`、redact 為預設值時，按 `Copy Request Headers` 後剪貼簿**等於** `Content-Type: application/json\nAuthorization: ••••`，並出現 SnackBar `Copied to clipboard`；畫面上仍看得到 `Bearer secret` | Widget 測試 |
| 3 | `redactSensitiveData: false` 時，複製出的 headers 含 `Authorization: Bearer secret` | Widget 測試 |
| 4 | 傳入 `inspector`（`redactSensitiveData: true`）且建構式參數為 `false` 時，複製出的 headers 仍是遮蔽版本（以 `inspector` 為準） | Widget 測試 |
| 5 | Response Headers 的 `Set-Cookie` 在預設 redact 下複製為 `Set-Cookie: ••••` | Widget 測試 |
| 6 | JSON body（`isResponseJson == true`）複製結果等於 `prettyJson(body)`（2 格縮排）；非 JSON body 複製結果等於原文；Request Body 規則相同 | Widget 測試 |
| 7 | headers 為空時，該區塊沒有複製鈕，畫面仍顯示 `(none)` | Widget 測試 |
| 8 | entry 有 `errorStackTrace` 時出現 `Copy Stack Trace`，複製結果等於 `errorStackTrace` 原文，不含 Error 訊息；沒有 stack trace 時沒有此按鈕 | Widget 測試 |
| 9 | `LogDetailView` 有 stackTrace 時，`Copy Stack Trace` 與 `Show raw` 同時存在；預設（concise）複製結果等於 `normalizeStackTrace(stackTrace)`；按 `Show raw` 後再複製，結果等於原始 `stackTrace` | Widget 測試 |
| 10 | Log data 為 `{'user': {'id': 1}, 'at': DateTime(...)}` 時，按 `Copy Data` 得到 2 格縮排 JSON，`DateTime` 以 `toString()` 呈現，過程不拋例外；data 為 null 或空時沒有 `Copy Data` 按鈕 | Widget 測試 |
| 11 | 畫面寬度 320 dp 時，`LogDetailView` 的 Stack Trace 標題列（標題＋切換鈕＋複製鈕）不發生 RenderFlex overflow | Widget 測試（設定 `tester.view.physicalSize`） |
| 12 | mock 的 `Clipboard.setData` 拋出 `PlatformException` 時，`safeCopyToClipboard` 不拋例外，並顯示 SnackBar `Copy failed — clipboard unavailable` | Widget 測試（`clipboard_utils_test.dart`） |
| 13 | AppBar 選單既有路徑（Copy as cURL／Copy as text／Share…／Copy prompt for AI agent／Copy concise／Copy raw／Share concise…／Share raw…）行為不變 | 既有測試全數通過 |
| 14 | `buildPlainText` 的 headers 輸出逐字不變（含空 headers 的 `(none)`） | 既有 `network_formatters_test.dart` 全數通過 |
| 15 | `flutter test` 全數通過；`flutter analyze lib/ test/` 不超過既有 7 個 info | 指令執行驗證 |

---

## 5. 給 0b 計畫的設計方向（開放問題）

以下是規格層給的方向，細節由 0b 計畫決定。

### 5.1 `_writeHeaders` 如何公開重用

建議抽出 `formatHeaders(Map<String, dynamic>? headers, {bool redact = true})`，回傳以 `\n` 串接的 `key: value` 行。這個函式只負責格式化，**`(none)` 佔位留在 `_writeHeaders`**，因為那是純文字報告才需要的語意。`_writeHeaders` 改成在空的時候寫 `(none)`，否則 `writeln(formatHeaders(...))`。原本每行 `writeln` 一次的輸出與改寫後逐字相同，由既有 `network_formatters_test.dart` 守住（驗收 #14）。`agent_prompt.dart` 的同名私有函式格式不同，不碰。

### 5.2 複製按鈕：共用 widget 或直接 `IconButton`

| 方案 | 作法 | 優點 | 缺點 |
|:---|:---|:---|:---|
| A. 直接 `IconButton` | 7 處各自寫 icon／tooltip／`onPressed` | 不新增任何抽象 | tooltip 字串與圖示重複 7 次，容易漂移；Log Stack Trace 要在呼叫端自己包 `Row` |
| B. 共用按鈕 widget | 新增小型 widget，塞進各區塊的 `trailing` | 外觀與 tooltip 格式只有一份 | Log Stack Trace 一樣要在呼叫端包 `Row(mainAxisSize: MainAxisSize.min)` |
| **C. `DetailSection` 承載（建議）** | `DetailSection` 新增 optional `copyText`（`ValueGetter<String>?`），標題列依序渲染 `[標題, trailing?, 複製鈕?]`，tooltip 自動組成 `Copy $title`；Network Stack Trace 子標題不是 `DetailSection`，直接重用同一顆按鈕 widget | 「無內容 → 傳 `null`」自然消除空內容分支；tooltip 從 `title` 推導，不會打錯；並排由 `DetailSection` 統一處理，呼叫端不必包 `Row`；用 getter 延遲到點擊時才算 `prettyJson`／JSON 編碼，不在 `build` 中做昂貴運算（style guide §7.2） | `DetailSection` 多一個參數。它不是 public API，而且參數是 optional，`navigator_detail_view.dart` 等既有呼叫端不受影響 |

### 5.3 Log Stack Trace 切換鈕與複製鈕並排

採方案 C 時由 `DetailSection` 的標題列負責：既有切換鈕維持在 `trailing`，複製鈕固定放最右側，讓所有區塊的複製鈕位置一致。320 dp 寬度不溢位由驗收 #11 守住。若改採 A 或 B，就在呼叫端用 `Row(mainAxisSize: MainAxisSize.min)` 包住兩顆按鈕。不需要把 `trailing` 改成 `List<Widget>`，那樣會改動既有 API 卻沒有實際收益。

### 5.4 Headers（及 Log Data）為空時

建議**隱藏按鈕**，理由見 2.1 說明：Body 與 Stack Trace 在沒有內容時本來就不顯示，「有內容才有複製鈕」是現有的隱含規則，Headers 與 Log Data 照同一條規則處理。複製 `(none)` 只會覆蓋使用者原本的剪貼簿，沒有排查價值。

### 5.5 Log Data 的 JSON 編碼

建議重用 `JsonTreeViewer` 的 raw 編碼（`_rawJson`：2 格縮排、以 `toString()` 處理非原生型別、循環參照降級成提示文字），讓 `Copy Data` 的結果和「Show raw」畫面逐字相同，不必另外維護一套編碼規則。
