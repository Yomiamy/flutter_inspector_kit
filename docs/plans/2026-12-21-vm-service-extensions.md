# §P46. Dart VM Service 唯讀擴充介面（`ext.flutter_inspector.*`）— 實作計畫

> **狀態**：📝 **STAGE 0b 實作計畫（Revision 1 — 已依 `plan-verifier` 初審修正，待複審）**（2026-12-21）
>
> **對應規格**：[2026-12-21-vm-service-extensions.md](../features/2026-12-21-vm-service-extensions.md)
>
> **目標**：以最小資料結構與零新相依，在 `!kReleaseMode`（Debug + Profile）下透過 `dart:developer` `registerExtension` 暴露 `ext.flutter_inspector.{query,getDetail,traceFrom}` 三個唯讀 JSON-safe 查詢介面。

---

## 1. 關鍵設計決策與 Trade-off 分析

### 1.1 Entry ID 生成與 `DioInterceptor` 的 pending → completed 繼承

**問題實查**：盤點全 repo 所有 `replaces:` 呼叫點後，發現 [dio_interceptor.dart](../../lib/src/interceptors/dio_interceptor.dart#L139)（`onResponse`）與 [:199](../../lib/src/interceptors/dio_interceptor.dart#L199)（`onError`）並未使用 `pending.copyWith(...)`，而是直接 `new NetworkEntry(...)`；若不修正，每筆 Dio 請求完成時都會悄悄產生新的 `network_<seq>` id，導致 agent 先撈到 pending `id` 後查無 completed 條目。

| 方案 | 做法 | 優缺點 | 結論 |
|:---|:---|:---|:---:|
| **A. 公開建構式加 `String? id`** | 讓外部可直接傳入 `id`，並在 `logNetwork` 重建副本繼承 `replaces.id` | 破壞「`id` 不可偽造／內部生成」的邊界，且 `logNetwork` 需重複複製 `NetworkEntry` 20 個欄位 | ❌ |
| **B. 私有 `._` 建構式 + `DioInterceptor` 改用 `pending != null ? pending.copyWith(...) : NetworkEntry(...)`** | 公開建構式簽章零變更；`copyWith` 經私有建構式繼承 `id`；`dio_interceptor.dart` `onResponse` / `onError` 在 `pending != null` 時由 `pending` 衍生，否則直接建立新 `NetworkEntry` | 零公開 API 變動、零偽造面、避免 `pending == null` 雙重配置與多餘 `DateTime.now()`、順手保留 `pending.activeRoute`。唯一微末取捨：若某中介攔截器在途中刻意把 `requestOptions.data` 由非 null 改成 `null`（或由 `Uint8List` / >10 KB 截斷字串改成較小非 `Uint8List` 資料），`copyWith` 會保留 `pending.requestBody` 與 `pending.requestBodyLength`（實務上極罕見，且 `dio_interceptor.dart:163,226` 錯誤復原路徑原本就用 `pending.copyWith`） | ✅ |
| **C. 獨立 `Map<TimestampedEntry, String>` 側表** | 不動 model | 違背 `§P27` §5 已定案設計；且 `NetworkEntry` 內容替換後會與側表不同步 | ❌ |

**重複替換與同 `id` 雙寫防護**：
- 在 `onResponse` 與 `onError` 取出 `pending = ...extra.remove('_inspector_pending_entry') as NetworkEntry?;`，讀取即消費，防止下游 interceptor reject 轉進 `onError` 時再次拿同一個 `pending` 去替換。
- 宣告區域旗標 `var logNetworkCalled = false;`，在呼叫 `_inspector.logNetwork(entry, replaces: pending);` **之前**設為 `true`；`catch` 復原路徑改為 `if (pending != null && !logNetworkCalled)`，避免 `_buffer.replace` 已完成卻在 `onAdd` 拋錯時，復原路徑因 `pending` 不在 buffer 內而退化成 `add` 寫出兩筆相同 `id` 的 entry。
- 於 `FlutterInspector.logNetwork` 的 dartdoc 補充：直接呼叫 `logNetwork(..., replaces: pending)` 的宿主若需沿用同一個 `id`，請由 `pending.copyWith(...)` 產生完成態 entry。

### 1.2 Active Target 綁定與解除時機

| 方案 | 做法 | 優缺點 | 結論 |
|:---|:---|:---|:---:|
| **A. 僅在 `attach(context:)` 綁定** | UI overlay 掛載時才註冊 | 純 Dio／無 UI overlay 接線或 headless 測試永遠無法查詢 | ❌ |
| **B. 建構式末尾綁定 + `attach()` 重新綁定 + `detach()` 比對身份清空** | 與 `installHttpClientCapture(this)`（`flutter_inspector.dart:438`）同處，所有欄位已初始化完畢；`detach()` 僅在 `identical(_activeExtensionTarget, this)` 時清為 `null` | 支援 headless 與 UI 兩種用法；舊實例 `detach()` 不會誤清掉新實例；若單一實例 `detach()` 後再 `attach()` 可自動恢復 | ✅ |

**採用方案 B**。

### 1.3 `registerExtension` 在 Web / Profile / `--wasm` 的防禦深度

**SDK 實查證據**（Dart `3.13.7` / Flutter `3.47.8`）：
- `js_dev_runtime/patch/developer_patch.dart:92-100`（DDC / Web Debug）：`!_debuggerAttached` 時只印一次 `console.warn` 並 `return`，**不拋錯**。
- `js_runtime/lib/developer_patch.dart:120-122`（`dart2js` / Web Profile & Release）：寫入 `_extensions[method] = handler`，**不拋錯**。
- `wasm/standalone/developer_patch.dart:92-94`（`dart2wasm`，對應 `libraries.json:316`）：寫入 `_extensions[method] = handler`，**不拋錯**。
- `vm/lib/developer.dart:97`（Native Debug & Profile）：`!bool.fromEnvironment("dart.vm.product")`。
- `developer/extension.dart:109-118`：重複註冊同名 extension 會拋 `ArgumentError`。

**結論**：僅需 `if (kReleaseMode) return;` + `if (!_extensionsRegistered) { ... _extensionsRegistered = true; }`，**不加臆測性的 `kIsWeb` 或吞錯 `try/catch`**。Task 5 會實際建構 `FlutterInspector` 並編譯 Web release/profile（含 `--wasm`）驗證。

### 1.4 JSON-safe 序列化與循環參照／拋錯保護

**問題**：若 `LogEntry.data`、`DatabaseEntry.data`、`NavigatorEntry.arguments`、`NetworkEntry.requestHeaders` 或 `NetworkEntry.responseHeaders`（`dio_interceptor.dart:94,144,204` 直接存入 live `options.headers`，而 `redactHeaders()` 在 `redaction.dart:20-27` 對非敏感鍵原樣保留動態值）含非 JSON 原生型別、`double.nan`/`infinity`、循環參照、拋錯的 `toJson()` 或拋錯的 `toString()`，直接對整個回應呼叫 `jsonEncode` 會導致整筆 `getDetail` 失敗為 `-32002`。

**最小解法**：
- 在 `diagnostic_report.dart` 將 `_toEncodable` 改名為 `jsonToEncodable`（行為不變，保留既有 `diagnostic_report_test.dart` 契約）。
- 在 `vm_service_extensions.dart` 以一個純函式 `_safeJsonValue(Object? value)` 處理**所有 5 個動態欄位**（`LogEntry.data`、`DatabaseEntry.data`、`NavigatorEntry.arguments`、`NetworkEntry.requestHeaders`、`NetworkEntry.responseHeaders`）：
  ```dart
  Object? _safeJsonValue(Object? value) {
    if (value == null) return null;
    try {
      return jsonDecode(jsonEncode(value, toEncodable: jsonToEncodable));
    } on Object {
      return '(unserializable data)';
    }
  }
  ```
  捕捉 `Object` 同時涵蓋 `JsonUnsupportedObjectError`、`JsonCyclicError`、throwing `toJson()` 與 throwing `toString()`，保留 `getDetail` 其餘所有欄位。

### 1.5 `ServiceExtensionResponse` 回應與錯誤碼契約

嚴格遵守 Dart SDK `ServiceExtensionResponse` 規範（`invalidParams = -32602` 或 `[-32016, -32000]`；`errorDetail` 為 JSON object 字串）：

| 情境 | `errorCode` | `errorDetail` JSON |
|:---|:---|:---|
| 缺必填參數／參數型別或範圍不合法／未知 `method` | `-32602` (`invalidParams`) | `{"code":"invalid_params","message":"..."}` |
| 無 active `FlutterInspector` target | `-32000` (`extensionError`) | `{"code":"no_active_target","message":"No active FlutterInspector target"}` |
| 找不到指定 `id`（無效前綴或已 evict） | `-32001` | `{"code":"not_found","message":"Entry not found: <id>"}` |
| 非預期內部錯誤 | `-32002` | `{"code":"internal_error","message":"..."}` |

**檢查順序（`dispatchVmServiceExtension`）**：
1. 先檢查 `_activeExtensionTarget`：若為 `null`，一律回傳 `-32000`（`no_active_target`）。
2. 再比對 `method`（`kExtQuery` / `kExtGetDetail` / `kExtTraceFrom`）：未知 `method` 回傳 `-32602`（`invalid_params`）。
3. 再解析與驗證參數。
4. 執行對應純函式並回傳 `ServiceExtensionResponse.result(jsonEncode(payload))`；任何未預期 `Object` 轉為 `-32002`（`internal_error`）。

### 1.6 參數解析與純函式邊界規則

- **選填參數空白處理**：`timeRangeMs`、`sources`、`errorsOnly`、`route`、`limit`、`maxEntries` 經 `.trim()` 後為 `''`（或未提供）一律視為未指定（`null` / 預設值）。
- **必填參數 `id`**：未提供或 `.trim()` 後為 `''` → `-32602`；否則使用原始 `.trim()` 後字串查找。
- **`timeRangeMs`**：非整數、`< 0`、或超過 `kMaxTimeRangeMs = 3153600000000`（100 年，同時遠低於 VM `Duration` int64 微秒上限 `9.22e18` 與 JS `MAX_SAFE_INTEGER`）→ `-32602`；`0` 合法（代表 `cutoff = now`，僅保留 `!timestamp.isBefore(now)`）。
- **`sources`（對齊規格 §4.2(1)）**：trimmed 非空時：
  - 若以 `'['` 開頭：呼叫 `jsonDecode`，須為 `List` 且每個元素皆為非空 `String`（解析失敗、非 `List`、含非 `String` 或空列表 → `-32602`）。
  - 否則：以 `','` 分割並逐項 `.trim()`，忽略空片段（如 `'log, '` → `{log}`）；若過濾後為空（如 `',,,'`）→ `-32602`。
  - 每個來源名稱須存在於 `TimelineSource.values.asNameMap()`，否則 → `-32602`。
- **`errorsOnly`**：僅接受 `'true'` 或 `'false'`（其餘 → `-32602`）。
- **`limit`**：
  - `dispatchVmServiceExtension` 層：非整數或 `<= 0` → `-32602`；`> kMaxQueryLimit`（200）夾回 `200`。
  - 純函式 `queryInspectorEntries` 層：亦套用 `limit.clamp(1, kMaxQueryLimit)`，避免直接呼叫端繞過 `[1, 200]` 上限。
- **`maxEntries`（`traceFrom`）**：未提供則使用 `inspector.maxTraceBackEntries`；提供時非整數或 `<= 0` → `-32602`。

### 1.7 `_detailMap` 精確欄位契約

共用基礎欄位：`id` (`String`)、`source` (`TimelineSource.name`)、`timestamp` (ISO-8601 `String`)、`displayTime` (`String`)、`route` (`routeOfEntry(e)`，`String?`)、`isError` (`isErrorEntry(e)`，`bool`)、`redacted` (`bool`)。

| 型別 | 額外欄位與型別轉換 |
|:---|:---|
| **`LogEntry`** | `level`: `e.level.name`、`message`: `e.message`、`stackTrace`: `e.stackTrace` (`String?`)、`data`: `_safeJsonValue(redact && e.data != null ? redactHeaders(e.data!) : e.data)` |
| **`NetworkEntry`** | `method`: `e.method`、`url`: `e.url`、`statusCode`: `e.statusCode` (`int?`)、`durationMs`: `e.duration?.inMilliseconds` (`int?`)、`requestHeaders`: `_safeJsonValue(redact && e.requestHeaders != null ? redactHeaders(e.requestHeaders!) : e.requestHeaders)`、`requestBody`: `e.requestBody` (`String?`)、`requestBodyLength`: `e.requestBodyLength` (`int?`)、`responseHeaders`: `_safeJsonValue(redact && e.responseHeaders != null ? redactHeaders(e.responseHeaders!) : e.responseHeaders)`、`responseBody`: `e.responseBody` (`String?`)、`responseBodyLength`: `e.responseBodyLength` (`int?`)、`error`: `e.error` (`String?`)、`errorType`: `e.errorType?.name` (`String?`)、`errorStackTrace`: `e.errorStackTrace` (`String?`)、`isComplete`: `e.isComplete` (`bool`)、`isReplay`: `e.isReplay` (`bool`)、`origin`: `e.origin.name`、`pageUrl`: `e.pageUrl` (`String?`)、`hasResponseImage`: `e.responseImageBytes != null` (`bool`，常駐)、`responseImageBytesLength`: `e.responseImageBytes?.length` (`int?`)；**排除** `sourceDio` 與 raw `responseImageBytes` |
| **`NavigatorEntry`** | `action`: `e.action.name`、`routeName`: `e.routeName` (`String?`)、`widgetType`: `e.widgetType?.toString()` (`String?`)、`queryParams`: `e.queryParams` 經 `redact ? maskRouting(e.queryParams) : e.queryParams`、`argParams`: `e.argParams` 經 `redact ? maskRouting(e.argParams) : e.argParams`、`arguments`: 僅於 `!redact` 時輸出 key（值經 `_safeJsonValue(e.arguments)`）；`redact == true` 時**省略該 key** |
| **`DatabaseEntry`** | `operation`: `e.operation.name`、`tableName`: `e.tableName`、`affectedRows`: `e.affectedRows` (`int?`)、`data`: `_safeJsonValue(redact && e.data != null ? redactHeaders(e.data!) : e.data)` |

> 註：`maskRouting(Map<String, String>?)` 僅 4 行：若為 `null` 回 `null`，否則以 `isSensitiveRoutingKey(k) ? kRedactedValue : v` 映射（對齊 `agent_prompt.dart:292-296`）。

---

## 2. 檔案異動總覽

| 檔案 | 異動類型 | 責任 | 對應任務 |
|:---|:---:|:---|:---:|
| `lib/src/models/entry_id.dart` | 新增 | 全域單調遞增 `nextEntryId(TimelineSource)` | Task 1 |
| `lib/src/models/log_entry.dart` | 修改 | 新增 `final String id`、私有 `._`、`copyWith` 繼承、排除 `==`/`hashCode` | Task 1 |
| `lib/src/models/network_entry.dart` | 修改 | 同上（保留 `WeakReference<Dio>? sourceDio` 與 `clearResponseImageBytes` 語義） | Task 1 |
| `lib/src/models/navigator_entry.dart` | 修改 | 同上（保留 `queryParams` / `argParams` `Map.unmodifiable`） | Task 1 |
| `lib/src/models/database_entry.dart` | 修改 | 同上 | Task 1 |
| `test/models/{log,network,navigator,database}_entry_test.dart` | 修改 | 測試 `id` 格式、遞增、`copyWith` 繼承、`==`/`hashCode` 排除、`RingBuffer.replace` 與 `NavigatorEntry.copyWith` unmodifiable | Task 1 |
| `lib/src/interceptors/dio_interceptor.dart` | 修改 | `onResponse`/`onError` 消費 `pending`、改用 ternary `pending != null ? pending.copyWith(...) : NetworkEntry(...)`、`logNetworkCalled` 守衛 `catch` 復原 | Task 2 |
| `test/interceptors/dio_interceptor_test.dart` | 修改 | 驗證 `onResponse`/`onError` 保留 `pending.id`、`pending == null` 正常、雙重回呼／下游 reject 不產生重複 `id` | Task 2 |
| `lib/src/utils/agent_prompt.dart` | 修改 | 公開內部 helper：`TraceBackResult`、`traceBack`、`routeOfEntry`、`entryOneLiner`（零輸出變更） | Task 3 |
| `lib/src/utils/diagnostic_report.dart` | 修改 | 公開內部 helper：`isErrorEntry`、`jsonToEncodable`（零輸出變更） | Task 3 |
| `lib/src/core/vm_service_extensions.dart` | 新增 | 3 個純查詢函式、`bindVmServiceExtensions` / `unbindVmServiceExtensions`、`registerExtension` 薄轉接、防重入 guard 與測試入口 | Task 4 |
| `lib/src/core/flutter_inspector.dart` | 修改 | 建構式末尾與 `attach()` 呼叫 bind、`detach()` 呼叫 unbind；更新 `logNetwork` dartdoc | Task 4 |
| `test/core/vm_service_extensions_test.dart` | 新增 | 完整覆蓋查詢、過濾、截斷、脫敏、序列化降級、回溯一致性、錯誤碼與生命週期 guard | Task 4 |

> **零變更保證**：`pubspec.yaml`、`lib/flutter_inspector_kit.dart`、`lib/src/models/timestamped_entry.dart`、`lib/src/core/ring_buffer.dart`、`lib/src/utils/redaction.dart`、`lib/src/utils/routing_param_extractor.dart` **完全不修改**。

---

## 3. 任務拆分（TDD-first）

### Task 1：Entry ID 生成器與四個 Model（複雜度：`快/便宜`｜可與 Task 3 並行）

**寫入路徑**：`lib/src/models/entry_id.dart`、`lib/src/models/{log,network,navigator,database}_entry.dart`、`test/models/{log,network,navigator,database}_entry_test.dart`

**步驟**：
1. 先在 4 個 `test/models/*_entry_test.dart` 補上失敗測試（TDD red）：
   - `id` 格式符合 `^<source>_\d+$`（`log_`、`network_`、`nav_`、`db_`），且跨 4 個 model 嚴格單調遞增（解析整數序號比對）。
   - `copyWith(...)` 產生的新物件 `id == original.id`。
   - 兩個內容相同、各自建構的 entry（`id` 不同）：`a == b` 為 `true`、`a.hashCode == b.hashCode`。
   - `NetworkEntry` 於 `RingBuffer.replace(pending, pending.copyWith(statusCode: 200, isComplete: true))` 後回傳 `true` 且 `buffer.items.single.id == pending.id`。
   - `NavigatorEntry.copyWith(queryParams: mutableMap, argParams: mutableArgMap)` 後修改原 `mutableMap` / `mutableArgMap` 不影響 entry，且對 entry 的 map 寫入會拋 `UnsupportedError`（保留 `Map.unmodifiable`）。
2. 新增 `lib/src/models/entry_id.dart`：
   ```dart
   import 'timestamped_entry.dart';

   int _entrySequence = 0;

   /// Generates a process-local, monotonically increasing entry id formatted
   /// as `<source>_<seq>`.
   ///
   /// Internal implementation detail: callers must not parse the prefix, and
   /// ids are valid only for the current app lifecycle.
   String nextEntryId(TimelineSource source) =>
       '${source.name}_${++_entrySequence}';
   ```
3. 修改四個 model：
   - **共通**：公開建構式初始化列表加入 `id = nextEntryId(TimelineSource.<x>)`；新增具名私有建構式 `<Model>._({required this.id, ...})` 供 `copyWith` 呼叫；`final String id;` 加 dartdoc（鎖住「前綴不得 parse」「僅單次 App 生命週期有效」「排除於 `==`/`hashCode`」）；`operator ==` 與 `hashCode` **不**納入 `id`。
   - **`NavigatorEntry._` 特例**：初始化列表保留 `queryParams = queryParams == null ? null : Map<String, String>.unmodifiable(queryParams)` 與 `argParams` 同款 unmodifiable 包裝。
   - **`NetworkEntry._` 特例**：直接接收 `this.sourceDio`（型別 `WeakReference<Dio>?`，**不**二次包裝）；`copyWith` 傳入 `sourceDio: sourceDio != null ? WeakReference(sourceDio) : this.sourceDio` 並保留 `clearResponseImageBytes ? null : responseImageBytes ?? this.responseImageBytes`。
4. 執行 `flutter test test/models/` 確認全綠。

---

### Task 2：修正 `DioInterceptor` 完成態沿用 `pending.id`（複雜度：`快/便宜`｜依賴 Task 1）

**寫入路徑**：`lib/src/interceptors/dio_interceptor.dart`、`test/interceptors/dio_interceptor_test.dart`

**步驟**：
1. 先在 `test/interceptors/dio_interceptor_test.dart` 補測試（TDD red）：
   - `onRequest` → `onResponse` 正常路徑：completed `NetworkEntry.id == pending.id` 且保留 `activeRoute`。
   - `onRequest` → `onError` 正常路徑：completed `NetworkEntry.id == pending.id`。
   - `pending == null`（未經 `onRequest` 直接觸發 `onResponse` / `onError`）：仍正常產生新 `network_<seq>` 且不拋錯。
   - 下游模擬 `onResponse` 完成後再進 `onError`（同一個 `RequestOptions`）：`_inspector_pending_entry` 已被消費，不重複覆寫舊 `id`。
   - `logNetwork` 的 `onAdd` 在替換完成後拋錯進入 `catch`：因 `logNetworkCalled == true`，復原路徑不執行，buffer 內僅 1 筆且無重複 `id`。
2. 修改 `lib/src/interceptors/dio_interceptor.dart`（抽一小私有 helper `_buildCompletedEntry` 或於 `onResponse`/`onError` 各自使用 ternary 避免重複欄位邏輯）：
   - 兩處皆於 try 區塊內執行 `pending = requestOptions.extra.remove('_inspector_pending_entry') as NetworkEntry?;`。
   - 宣告 `var logNetworkCalled = false;`，建立 `entry` 時使用 `pending != null ? pending.copyWith(...) : NetworkEntry(...)`（不雙重配置）。
   - 呼叫 `_inspector.logNetwork(entry, replaces: pending);` 前設 `logNetworkCalled = true;`。
   - `catch` 復原條件改為 `if (pending != null && !logNetworkCalled)`。
3. 執行 `flutter test test/interceptors/dio_interceptor_test.dart` 確認全綠。

---

### Task 3：公開既有共用內部 Helper（複雜度：`快/便宜`｜可與 Task 1 並行）

**寫入路徑**：`lib/src/utils/agent_prompt.dart`、`lib/src/utils/diagnostic_report.dart`

> 註：這兩檔皆未在 `lib/flutter_inspector_kit.dart` export，屬於套件內部共用層，零公開 API 變動。

**步驟**：
1. 修改 `lib/src/utils/agent_prompt.dart`：
   - `_TraceBack` → `TraceBackResult`
   - `_traceBack` → `traceBack`
   - `_routeOf` → `routeOfEntry`
   - `_oneLiner` → `entryOneLiner`
   - 同步更新檔內呼叫點，邏輯與輸出**一字不改**。
2. 修改 `lib/src/utils/diagnostic_report.dart`：
   - `_isError` → `isErrorEntry`
   - `_toEncodable` → `jsonToEncodable`
   - 同步更新檔內呼叫點，邏輯與輸出**一字不改**。
3. 執行 `flutter test test/utils/agent_prompt_test.dart test/utils/diagnostic_report_test.dart` 確認全綠（零回歸）。

---

### Task 4：`vm_service_extensions.dart` 與 `FlutterInspector` 接線（複雜度：`標準`｜依賴 Task 1、2、3）

**寫入路徑**：`lib/src/core/vm_service_extensions.dart`（新增）、`lib/src/core/flutter_inspector.dart`、`test/core/vm_service_extensions_test.dart`（新增）

**步驟**：
1. 先撰寫 `test/core/vm_service_extensions_test.dart`（TDD red），涵蓋下列所有案例：
   - **查詢 `query`**：
     - 預設 `limit == 50`（60 筆 → 回傳 50 筆、`total: 60`、`truncated: true`）。
     - `total == limit` 邊界（50 筆、`limit: 50` → `total: 50`、`truncated: false`）。
     - `limit: '500'` 夾回 `200`（210 筆 → 回傳 200 筆、`total: 210`、`truncated: true`）；純函式直接傳 `limit: 0` / `500` 亦被夾回 `[1, 200]`。
     - `limit: '0'`、`'-1'`、`'abc'` 回傳 `-32602`；`limit: ''` 視為未指定（預設 50）。
     - `timeRangeMs`（用固定 `now` 測試純函式）：`null` 全撈、`'0'` 合法且保留 `!timestamp.isBefore(now)`、負數／非數字／超過 `kMaxTimeRangeMs`（如 `'9223372036854775807'`）回傳 `-32602`、`''` 視為 `null`。
     - `sources`：單一、逗號分隔多來源、`'log, '` 忽略空片段、JSON 陣列字串 `'["log","network"]'`、`''` 預設全部；`',,,'`、`'["log",123]'`、`'[]'`、未知來源回傳 `-32602`。
     - `errorsOnly`：`'true'` 保留 `LogLevel.error`/`warning` 與 `NetworkEntry.isFailed`，排除 `info`/`debug`/`200`/`nav`/`db`；`''` 視為 `false`；非法值回傳 `-32602`。
     - `route`：精準比對 `routeOfEntry(e)`（含 `NavigatorEntry.routeLabel`）；`''` 視為未指定。
     - 唯讀驗證：呼叫前後 `inspector.registry.revision.value` 不變。
   - **詳情 `getDetail`**：
     - 四種 entry 精確符合 §1.7 `_detailMap` 欄位契約。
     - `redactSensitiveData == true` 時：`requestHeaders`/`responseHeaders` 經 `redactHeaders`、`queryParams`/`argParams` 敏感鍵遮蔽為 `kRedactedValue`、`arguments` key **不存在**、`LogEntry.data`/`DatabaseEntry.data` 經 `redactHeaders`；`false` 時保留原始值（且 `arguments` 經 `_safeJsonValue` 輸出）。
     - `NetworkEntry.responseImageBytes`：有圖與無圖皆輸出 `hasResponseImage` (`true`/`false`) 與 `responseImageBytesLength` (`int?`)，任何模式都不輸出 raw bytes。
     - 動態欄位防崩：`LogEntry.data`、`DatabaseEntry.data`、`NavigatorEntry.arguments` 以及 `NetworkEntry.requestHeaders` / `responseHeaders` 含循環 `Map`、`double.nan`、throwing `toJson()`、throwing `toString()` 時不拋錯，該欄位降級為 `'(unserializable data)'` 且其他欄位仍完整保留。
     - 缺少／空白 `id` 回傳 `-32602`；查無 `id`（無效前綴或已 evict）回傳 `-32001`。
   - **回溯 `traceFrom`**：
     - 完整回溯至 `push` / `replace` 停止，`disclosure` 為 `null`，內容順序與 `traceBack()` 完全一致。
     - 未傳 `maxEntries` 時沿用自訂 `FlutterInspector(maxTraceBackEntries: 3)`。
     - 觸頂 `maxEntries` 或 buffer 無進入點時，`disclosure` 非 `null` 且與 `traceBack()` 字串一致。
     - 錨點 `route == null` 時，`entries` 為空、`disclosure` 為 `null`。
     - 缺 `id` 或 `maxEntries` 非正整數回傳 `-32602`；`maxEntries: ''` 視為未指定；查無 `id` 回傳 `-32001`。
   - **防重入與生命週期 Guard**：
     - 連續建立兩個 `FlutterInspector` 不會因重複 `registerExtension` 拋錯，且 active target 切換至新實例。
     - 舊實例呼叫 `detach()` 不會清空新實例。
     - 當前 active 實例呼叫 `detach()` 後，透過 `dispatchVmServiceExtension` 呼叫（即便帶無效參數）一律優先回傳 `-32000` (`no_active_target`)。
     - 未知 `method`（有 active target 時）回傳 `-32602` (`invalid_params`)。
     - 同一實例 `attach` → `detach` → 再次 `attach` 可恢復查詢。
     - 所有 `ServiceExtensionResponse` 的 `result` / `errorDetail` 皆可成功 `jsonDecode` 為 `Map<String, dynamic>`。
2. 新增 `lib/src/core/vm_service_extensions.dart`：
   - 依 §1.4–§1.7 實作常數（`kExtQuery`、`kExtGetDetail`、`kExtTraceFrom`、`kDefaultQueryLimit = 50`、`kMaxQueryLimit = 200`、`kMaxTimeRangeMs = 3153600000000`）、process-wide guard（`_extensionsRegistered`、`_activeExtensionTarget`）、`bindVmServiceExtensions`、`unbindVmServiceExtensions`、`resetVmServiceExtensionTargetForTesting`、3 個純查詢函式與 `dispatchVmServiceExtension`。
   - `_findById` 依 `log_` / `network_` / `nav_` / `db_` 前綴路由到對應 buffer。
   - 全部重用 `traceBack`、`routeOfEntry`、`entryOneLiner`、`isErrorEntry`、`jsonToEncodable`、`redactHeaders`、`isSensitiveRoutingKey`、`kRedactedValue`。
3. 修改 `lib/src/core/flutter_inspector.dart`：
   - 建構式末尾（`if (captureHttpClient) installHttpClientCapture(this);` 之後）：呼叫 `bindVmServiceExtensions(this);`。
   - `attach(...)`：呼叫 `bindVmServiceExtensions(this);`。
   - `detach()`：呼叫 `unbindVmServiceExtensions(this);`。
   - 更新 `logNetwork` dartdoc：註明若要保留同一個 entry `id`，請由 `pending.copyWith(...)` 建立完成態 entry。
4. 執行 `flutter test test/core/vm_service_extensions_test.dart test/core/flutter_inspector_test.dart` 確認全綠。

---

### Task 5：格式、靜態分析、全量測試與 Web / WASM 編譯驗證（複雜度：`快/便宜`｜依賴 Task 1–4）

**寫入路徑**：無（純驗證；若 `dart format` 有格式差異僅修本次觸及檔案）

**步驟**：
1. 僅對本次觸及檔案執行 `dart format --output=none --set-exit-if-changed <touched files>`。
2. 執行 `flutter analyze lib/ test/`（確認無新增警告／錯誤，對齊實測 **6-info** 基線）。
3. 執行 `flutter test`（確認全綠，記錄精確測試數量）。
4. 驗證 `git diff pubspec.yaml` 為空（零新相依）。
5. 驗證 Web 編譯路徑（因 `example/` 含 ObjectBox / sqflite 原生套件，改於暫存目錄 `/tmp/fi_web_check` 建立最小 Flutter Web app 指向當前 worktree）：
   - `/tmp/fi_web_check/lib/main.dart` **必須**實際建構 `FlutterInspector(navigatorKey: GlobalKey<NavigatorState>())` 並引用 `attach` 與 `detach`，避免 `dart2js` / `dart2wasm` 將 `vm_service_extensions.dart` tree-shake 掉造成假綠燈。
   - 依序執行：
     - `flutter build web --release`
     - `flutter build web --release --wasm`
     - `flutter build web --profile`
     - `flutter build web --profile --wasm`
   - 記錄每道指令結果並清除 `/tmp/fi_web_check`（若環境不支援某 `--wasm` flag，如實回報交由使用者判定）。

---

## 4. 執行方式選項

- **序列執行（預設）**：Task 1 → Task 2 → Task 3 → Task 4 → Task 5，風險最低、方便每個任務完成後暫停檢視（符合當前 `pause_level: strict`）。
- **混合並行（可選）**：Task 1 與 Task 3 寫入路徑完全不重疊且互不相依，可並行完成後再依序跑 Task 2 → Task 4 → Task 5。

---

## 5. 回滾與風險邊界

- 所有變更皆為純 Dart 內部新增與 model `id` 欄位（排除於 `==`/`hashCode` 之外、不改 `TimestampedEntry` 契約，`RingBuffer` 只調整 `replace` 的查找順序、不改 `pubspec.yaml`），任何任務失敗直接 `git revert` 該 commit 即可乾淨回滾。
- **已知邊界**：
  - `NetworkEntry.requestBody` / `responseBody` 維持既有捕獲時脫敏（`FormData`/multipart），不新增額外 body 啟發式規則。
  - 若第三方宿主手動呼叫 `logNetwork(NetworkEntry(...), replaces: pending)` 而非 `pending.copyWith(...)`，完成態將生成新 `id`（已於 `logNetwork` dartdoc 註明；套件內 `DioInterceptor` 與 `HttpClientCapture` 皆已正確繼承）。
  - 若中介 Dio interceptor 在請求途中將 `requestOptions.data` 由非 null 改為 null（或將 `Uint8List` / >10 KB 截斷字串換成較小非 `Uint8List` 值），`pending.copyWith(...)` 會保留 `pending.requestBody` 與 `pending.requestBodyLength`。
  - `dart:developer` `registerExtension` 一旦在 isolate 註冊無法反註冊；測試中透過 `resetVmServiceExtensionTargetForTesting()` 清空 active target 維持隔離。
