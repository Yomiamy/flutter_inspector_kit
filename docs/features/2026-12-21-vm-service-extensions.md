# §P46. Dart VM Service 唯讀擴充介面（`ext.flutter_inspector.*`）— 功能規格

> **狀態**：📝 **STAGE 0a 規格草案（待確認）**（2026-12-21）
>
> **來源**：[2026-12-07-features-brainstorm.md](../brainstorm/2026-12-07-features-brainstorm.md) §P46，重用 [2026-09-15-agent-analysis-bridge.md](2026-09-15-agent-analysis-bridge.md)（§P27）之 §4–§5 查詢語義與 Entry ID 設計。
>
> **前身與分工**：
> - `§P26`（Agent 交接提示）覆蓋「單筆事件 → 人工貼給 AI agent」。
> - `§P27`（Agent 分析橋接）覆蓋「Host App 自串 AI API + 回注手機分析 tab」。
> - **`§P46`（本規格）** 覆蓋「**Host App 完全不想串 AI API**，由開發機上的 AI agent 透過既有的 Dart VM Service 唯讀查詢結構化時間軸」。

---

## 1. 痛點與目標（Why）

現有外部 Dart VM Service MCP 工具（官方 Dart & Flutter MCP、`flutter_agent_lens`、`marionette_mcp` 等）雖不需在 App 內塞入 API key，但只看得到 widget tree、runtime errors 與 stdout，**看不到 `flutter_inspector_kit` 獨有的結構化 `RingBuffer` 資料**（Dio request/response/duration、DB operations、`activeRoute` 同路由回溯、WebView JS console/fetch、route params）。

同時，本專案與多數團隊的目標是：**Host App 不串接任何 AI API，也不為了開發期除錯在 App 內開 HTTP port 或塞 MCP server**。

本功能的目標是在 **Debug 與 Profile build（`!kReleaseMode`）** 下，透過 Dart SDK 內建的 `dart:developer` `registerExtension` 掛載 3 個唯讀、脫敏、JSON-safe 的查詢介面（`ext.flutter_inspector.{query,getDetail,traceFrom}`），讓開發機端的工具（未來獨立的薄 MCP Bridge CLI 或 Flutter DevTools Extension）能直接讀取與追查 `flutter_inspector_kit` 的執行期證據，同時保有開發機端完整的 codebase 上下文。

---

## 2. 使用者故事（User Stories）

1. **開發者 / 開發機 AI Agent（主場景）**：在 Debug 或 Profile build 執行期間，不修改 Host App、不申請或部署任何 AI API key，即可經由 Dart VM Service 查詢近期事件、篩選錯誤／特定來源／特定路由、展開單筆完整脫敏內容，並對任一錨點執行同路由回溯（`traceFrom`），結合本地 codebase 排查根因。
2. **套件消費端 Host App 開發者**：接入 `flutter_inspector_kit` 後無須多寫設定或新增依賴，在 Debug 與 Profile 建置下即預設可用；Release 建置（含 `dart2js` / `dart2wasm`）零額外攻擊面、零新相依、不影響既有公開 API（`RingBuffer.replace` 查找順序的例外見 §5）。
3. **工具開發者（Phase 2 MCP Bridge / DevTools Extension）**：只需透過標準 VM Service 協定呼叫 `ext.flutter_inspector.*` 三個具語義的唯讀方法，取得結構一致且誠實揭露截斷狀態的 JSON-safe 回應，無須自行重寫過濾、脫敏或回溯演算法。

---

## 3. 建置模式與安全邊界

### 3.1 建置模式（已於 `gen-grill` Q2 / Q6 裁決）

| 建置模式 | 條件 | 行為 |
|:---|:---|:---|
| **Debug build** | `!kReleaseMode` (`true`) | 預設自動註冊 `ext.flutter_inspector.*`，無額外 opt-in 旗標 |
| **Profile build** | `!kReleaseMode` (`true`) | 預設自動註冊 `ext.flutter_inspector.*`，無額外 opt-in 旗標（供效能與實機排查） |
| **Release build**（native AOT / Web `dart2js` / Web `dart2wasm`） | `!kReleaseMode` (`false`) | 完全略過註冊並由編譯器 tree-shake / strip |
| **`flutter test`** | `!kReleaseMode` (`true`) | 會進入註冊路徑（同 [flutter_inspector.dart](../../lib/src/core/flutter_inspector.dart#L241) 註記），故必須具備單例註冊防重入 guard 與可替換 target |

> **Profile build 安全提醒**：Profile build 的擴充會暴露給任何能連上該執行個體 Dart VM Service 的開發機或工具。本案依 Q6 裁決**預設自動註冊但不繞過脫敏**，所有回傳一律強制遵守 `target.redactSensitiveData`（預設 `true`）。QA 離線 Release 包仍由 `§P26`（複製 Agent Prompt）與 `§P9`（JSON 匯出）覆蓋。

### 3.2 Web 平台與 `--wasm` 邊界

- 本規格不假設所有非 Release 的 Web 編譯環境皆具備 `dwds` / VM Service。
- 在 Web Profile（含 `--wasm`）與 Release（`dart2js` / `dart2wasm`）編譯路徑中，擴充註冊不得造成編譯失敗、未捕捉例外或殘留非 Web 相容匯入；實作階段須以實際 `flutter build web`（含 `--profile` 及環境支援之 `--wasm`）驗證。

### 3.3 脫敏契約（Redaction Policy）

所有查詢與詳情輸出強制遵守當前 active `FlutterInspector.redactSensitiveData`（預設 `true`），且直接重用既有工具，不另造第二套啟發式規則：

| 資料欄位 | `redact == true` 時的處理 | 依據 |
|:---|:---|:---|
| `NetworkEntry.requestHeaders` / `responseHeaders` | 經 `redactHeaders()` 遮蔽（`Authorization` / `Cookie` / `Set-Cookie` / `X-Api-Key`） | [redaction.dart](../../lib/src/utils/redaction.dart#L20) |
| `NavigatorEntry.queryParams` / `argParams` | 鍵名命中 `isSensitiveRoutingKey()` 時以 `kRedactedValue` 遮蔽 | [routing_param_extractor.dart](../../lib/src/utils/routing_param_extractor.dart#L29) |
| `NavigatorEntry.arguments` | 不輸出原始 `arguments` | 對齊 [agent_prompt.dart](../../lib/src/utils/agent_prompt.dart#L276-L278) |
| `LogEntry.data` / `DatabaseEntry.data` | 經 `redactHeaders()` 遮蔽（沿用既有 `diagnostic_report.dart` 契約） | [diagnostic_report.dart](../../lib/src/utils/diagnostic_report.dart#L160) |
| `NetworkEntry.requestBody` / `responseBody` | 維持現狀（`FormData` / multipart 已於捕獲時遮蔽，其餘文字體不新增額外遮蔽） | 對齊 [flutter_inspector.dart](../../lib/src/core/flutter_inspector.dart#L140-L144) |
| `NetworkEntry.responseImageBytes` | 任何模式下皆**不**在 JSON 回應輸出原始位元組，僅輸出是否存在／長度摘要（或省略） | 避免膨脹 JSON payload，對齊 `network_entry.dart:143` |

---

## 4. 功能需求（What — 僅 Phase 1）

### 4.1 Entry ID（重用 §P27 §5 丙案）

- 在四個 entry model 各自新增 `final String id`（不修改 `TimestampedEntry` 介面契約）：
  - [LogEntry](../../lib/src/models/log_entry.dart) → 前綴 `log`
  - [NetworkEntry](../../lib/src/models/network_entry.dart) → 前綴 `network`
  - [NavigatorEntry](../../lib/src/models/navigator_entry.dart) → 前綴 `nav`
  - [DatabaseEntry](../../lib/src/models/database_entry.dart) → 前綴 `db`
- 前綴對齊既有 [TimelineSource](../../lib/src/models/timestamped_entry.dart#L27) enum 的 `name`（不另造命名）。
- 格式為 `<source>_<seq>`，`<seq>` 來自套件內部單一全域單調遞增計數器（無新依賴，不使用 UUID，不使用會重用的 buffer 索引）。
- **不可違背的兩條規則**：
  1. **`copyWith` 必須繼承既有 `id`**：確保 `NetworkEntry` pending → completed 替換後仍為同一 `id`，查詢與引用自動指向最新狀態。
  2. **`id` 必須排除於 `operator ==` 與 `hashCode` 之外**：沿用 `NetworkEntry.sourceDio` 先例，確保 [RingBuffer.replace()](../../lib/src/core/ring_buffer.dart#L47-L54) 正常運作，不發生 pending 永遠無法替換為 completed 的靜默失效。
- **Dartdoc 必須明講的兩條保證邊界**：
  1. 前綴為套件內部實作細節（僅供加速路由查找），呼叫端不得 parse。
  2. `id` 僅在單次 App 生命週期內有效，跨重啟重置。

### 4.2 三個唯讀查詢介面

先實作為可獨立單元測試的純 Dart 查詢函式，再由薄的 `dart:developer` `registerExtension` 轉接層暴露。所有查詢**嚴格唯讀**：不修改 buffer、不觸發 `onMutate` / `revision`、不複製快照保存狀態。

#### (1) `ext.flutter_inspector.query`
- 目的：依條件撈取合併時間軸摘要（最新優先）。
- 支援參數（皆選填）：
  - `timeRangeMs`（整數，`>= 0`）：距今毫秒數；未提供（`null`）代表全部時間（延續 `Duration?` 語義）。
  - `sources`（逗號分隔字串或陣列字串，元素為 `TimelineSource.name`：`log` / `network` / `nav` / `db`）：未提供代表全部來源。
  - `errorsOnly`（布林字串 `'true'` / `'false'`）：對齊 [diagnostic_report.dart](../../lib/src/utils/diagnostic_report.dart#L236-L244) `_isError`（`LogLevel.error` / `LogLevel.warning` 及 `NetworkEntry.isFailed`；`nav` / `db` 視為非錯誤並排除）。
  - `route`（字串）：比對該筆事件的路由標籤（`LogEntry`/`NetworkEntry`/`DatabaseEntry` 的 `activeRoute`，`NavigatorEntry` 的 `routeLabel`）。
  - `limit`（整數）：預設 `50`，上限 `200`（`> 200` 夾回 `200`）。
- 回傳 JSON-safe `Map`（**不分頁，截斷必揭露**）：
  - `entries`：摘要清單，每筆包含 `id`、`source`、`timestamp`（ISO-8601）、`displayTime`、`route`（可能為 `null`）、`isError`、`summary`（重用既有 one-liner 格式邏輯）。
  - `total`：套用過濾條件後、截斷前的總筆數。
  - `truncated`：`bool`，`limit` 是否實際截掉了部分結果。
  - `redacted`：`bool`，反映本次輸出是否啟用脫敏；範圍僅限 §3.3 所列欄位（headers、敏感 routing key、`data`、`arguments`），network URL 與 request／response body 不在範圍內，`true` 不代表回應已不含機密。

#### (2) `ext.flutter_inspector.getDetail`
- 目的：依 `id` 取得單筆事件的完整 JSON-safe 詳細欄位。
- 參數：
  - `id`（必填字串）。
- 回傳：
  - 找到時回傳該筆事件的完整結構化 `Map`（含 `id`、`source`、`timestamp`、`displayTime`、`redacted` 及該型別所有允許揭露並經 §3.3 脫敏的欄位）。
  - 任意非 JSON 原生型別（如 `Object`、自訂物件、循環參照或會拋錯的 `toJson()`）須安全降級序列化（重用 `diagnostic_report.dart` `_toEncodable` 思路），不得導致擴充崩潰。
  - 找不到（已被 evict 或格式無效）時回傳明確結構化錯誤（不拋未捕捉例外）。

#### (3) `ext.flutter_inspector.traceFrom`
- 目的：以 `id` 為錨點，執行同路由向前／更早事件的回溯（chain reasoning）。
- 參數：
  - `id`（必填字串）。
  - `maxEntries`（選填整數，正整數；未提供則沿用 `target.maxTraceBackEntries`，預設 50；上限 200，超過時 clamp，與 `query` 的 `limit` 一致）。
- 行為：
  - **直接重用 [agent_prompt.dart](../../lib/src/utils/agent_prompt.dart#L145) `_traceBack()` 演算法**（不改寫第二份回溯邏輯）：尋找同 `route` 且時間早於錨點的事件，遇到進入動作（`push` / `replace`）即停，觸頂或緩衝區內無進入點時誠實回傳 `disclosure`。
- 回傳：
  - `anchor`：錨點摘要（同 `query` 單筆格式）。
  - `route`：錨點路由標籤（若錨點無路由標籤則為 `null`、`entries` 為空）。
  - `entries`：回溯到的事件摘要清單。
  - `disclosure`：觸頂或找不到進入點時的揭露字串；完整回溯至進入點則為 `null`。
  - `redacted`：`bool`。

### 4.3 Process-wide 單例註冊防重入與錯誤處理

- 實查 [FlutterInspector](../../lib/src/core/flutter_inspector.dart#L30) 目前無 static singleton，而 `dart:developer` `registerExtension` 對同一名稱重複註冊會拋錯（hot restart 與多實例單元測試必觸發）。
- 必須在套件內維持 process-wide 單一註冊守衛：三個 extension 名稱在同一個 isolate 生命週期內**最多只註冊一次**，後續建立或 `attach()` / `detach()` 只切換／清空目前的 active target 參考。
- `detach()` 僅在當前 active target 與自身相符時才清空（避免舊實例 `detach()` 誤清掉後來建立的新實例）。
- 當 active target 為 `null`（尚未綁定或已 detach）、缺少必填參數、參數格式不合法、或查無 `id` 時，一律回傳結構化錯誤回應，絕不拋出未捕捉例外中斷 Host App。

---

## 5. 非目標與明確排除（Non-Goals / Out of Scope）

以下項目**明確不在本輪實作範圍**：

- Phase 2：獨立 stdio MCP Bridge CLI / `tool/` 腳本 / companion package（未來另案開發，不得進入本套件 runtime `dependencies`）。
- `§P27` 的 `addAnalyses()`、分析 tab UI 與 `NetworkNotifier.analysis()`。
- 新增任何 `pubspec.yaml` 相依（僅使用 Dart SDK 內建 `dart:developer` 與既有相依）。
- 修改 `RingBuffer` 或 `TimestampedEntry` 的公開介面／契約。例外（PR #275 review 後追加）：`RingBuffer.replace` 先找同一個實例，找不到才退回第一個 `==` 相符者，簽章與回傳值不變。`id` 不參與 `==`，只靠 `==` 會在兩筆相等的 pending 之間換錯位置，造成 `id` 重複。
- 在 kit 內建 HTTP server、開任何網路 port、內嵌 MCP server 或發出任何 AI API 呼叫。
- 修改既有的 `kSensitiveHeaderKeys` 或 `isSensitiveRoutingKey` 啟發式規則。
- 永久儲存或跨 App 重啟穩定之 Entry ID。
- 修改既有 Dashboard UI、`buildAgentPrompt()` 輸出內容或 `buildDiagnosticReport()` 輸出內容（允許抽出共用內部 helper，但行為須維持零回歸）。

---

## 6. 既有架構不變式對齊

| 不變式（引自 §P27） | 本規格對齊方式 |
|:---|:---|
| `#1` `onMutate` → `revision` 為唯一變更通道 | 查詢嚴格唯讀，不新增 `onEvict` 或其他通知通道 |
| `#2` 指標語義／無重複快照 | 每次查詢即時讀取 `mergedTimeline()` 與四個 buffer，不留快取快照 |
| `#3` 緩衝型與即時查詢型分離 | 不新增時序事件來源，純讀取既有四個 buffer |
| `#4` `_io` / `_web` 雙側簽章一致 | 不動 `NetworkNotifier` 與其他 conditional export；Web 編譯路徑須實測確認 |
| `#5` 套件純淨（零新相依、零網路呼叫） | 僅用 SDK `dart:developer`，零網路、零新套件 |

---

## 7. 驗收條件（Acceptance Criteria）

1. **Entry ID 與相容性**
   - 四個 entry model 各自產生格式為 `<source>_<seq>` 的全域單調遞增 `id`（前綴為 `log` / `network` / `nav` / `db`）。
   - 四個 model 的 `copyWith()` 皆繼承原 `id`（未另產生新 `id`），且 `id` 不參與 `operator ==` 與 `hashCode`。
   - `RingBuffer.replace()` 將 pending `NetworkEntry` 替換為 completed 後，緩衝區內條目更新成功且保留同一 `id`。
   - `TimestampedEntry`、`RingBuffer` 公開契約未變更（`RingBuffer.replace` 查找順序除外，見 §5）。
2. **三個查詢介面與 `registerExtension`**
   - `query` 正確支援 `timeRangeMs`、`sources`、`errorsOnly`、`route`、`limit`（預設 50／上限 200），並必回傳 `entries`、`total`、`truncated`、`redacted`。
   - `getDetail` 正確回傳脫敏後的單筆 JSON-safe `Map`；`responseImageBytes` 不輸出 raw bytes；非 JSON 可序列化物件（含循環參照／throwing `toJson()`）不會拋錯；查無 `id` 回傳結構化錯誤。
   - `traceFrom` 與 `agent_prompt.dart` 既有 `_traceBack()` 結果一致，含完整回溯與觸頂／無進入點 `disclosure`。
   - `ext.flutter_inspector.query`、`ext.flutter_inspector.getDetail`、`ext.flutter_inspector.traceFrom` 於 `!kReleaseMode` 註冊；重複建立實例、重複 `attach`/`detach`、舊實例 `detach` 與無 active target 查詢皆不拋錯且行為正確。
   - `redactSensitiveData == true` 時，敏感 header、敏感 routing param 與 `NavigatorEntry.arguments` 皆已正確遮蔽／略過。
3. **靜態分析、測試與編譯驗證**
   - 新增單元測試覆蓋上述所有規則與邊界案例。
   - `flutter test` 全綠、`flutter analyze lib/ test/` 無新增警告或錯誤（對齊既有 6-info 基線）。
   - 驗證 Web 編譯路徑（`flutter build web` release，以及 profile / `--wasm` 若環境支援）無編譯錯誤或殘留不合法 VM Service 假依賴。
   - `pubspec.yaml` 無新增相依；`buildAgentPrompt()` 與 `buildDiagnosticReport()` 行為零回歸。

---

## 8. 留待 STAGE 0b（實作計畫）定案之技術細節

- `dart:developer` `ServiceExtensionResponse.result(...)` 與 `.error(...)` 的確切 JSON envelope 結構、自訂錯誤碼範圍與參數解析／夾值（clamp）細節。
- Target 綁定時機：`FlutterInspector` 建構式直接綁定 vs `attach()` 時綁定（須考量許多 CLI/headless/純 dio 接線或單元測試未必呼叫 `attach(context: ...)`，以及多個實例先後建立的語義）。
- Web Profile（含 `--wasm`）無 `dwds` 環境下 `registerExtension` 的實測行為與最小防禦（是否需要 `kIsWeb` 或 `try/catch` 守衛，以實測證據決定，避免臆測性防禦）。
- 共用內部 helper 的最小拆分落點：`_traceBack()`、`_oneLiner()`、`_isError()`、`_toEncodable()` 如何在不破壞既有呼叫端的前提下供 `vm_service_extensions.dart` 重用。
