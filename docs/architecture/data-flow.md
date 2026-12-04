# Flutter Inspector Kit - 數據流與功能流程 (Data Flow)

> 「好的程式碼沒有特殊情況。」 —— Linus Torvalds

本文件詳細剖析本套件內四大核心功能的運作流程、狀態移轉與數據傳遞軌跡，並涵蓋「App 生命週期標記」、「診斷報告導出與分享」、「懸浮按鈕與 Overlay 生命週期管理」、「WebView 事件橋接」與「HttpClient 流量擷取」等核心流程。

---

## 1. 網路請求攔截與更新流程 (HTTP Interception & Completion)

在網路請求的生命週期中，數據被低干涉地捕獲兩次：發出請求時（用於即時顯示 pending 狀態）與響應/失敗時（更新狀態碼、時長與 Body）。同時，請求（含尚未完成的 pending 請求）會與設定的慢請求閾值（`slowRequestThreshold`）比對，以提供 UI 層視覺標示與統計。

### 數據流時序圖

網絡請求純淨寫入 `NetworkInspector` 的環形快取中，不產生任何日誌鏡射。

```text
  Dio Client (App)            DioInterceptor               FlutterInspector & Registry                 UI (NetworkTab / ConsoleTab)
       │                           │                                    │                                           │
       │─── 1. 發起 Request ──────>│                                    │                                           │
       │                           │─── 2. 建立 Incomplete Entry ──────>│                                           │
       │                           │    (記錄 startTime)                │                                           │
       │                           │<── 3. 返回 pendingEntry ───────────│                                           │
       │                           │                                    │                                           │
       │                           │─── 4. 存入 options.extra ──────────│                                           │
       │<── 5. 放行 Request ───────│                                    │                                           │
       │                           │                                    │                                           │
       ~   ( 網絡傳輸中... )        ~                                    ~                                           ~
       │                           │                                    │                                           │
       │─── 6. 響應/失敗 ─────────>│                                    │                                           │
       │                           │─── 7. 從 options.extra 取得 pending│                                           │
       │                           │       與 startTime，計算 duration  │                                           │
       │                           │       (DateTime.now - startTime)   │                                           │
       │                           │─── 8. 原地更替為 Completed Entry ─>│                                           │
       │                           │    (含 duration, 經 RingBuffer)    │                                           │
       │                           │                                    │                                           │
       │                           │─── 9. [選用] 發送平台自適應通知 ──>│                                           │
       │                           │    (經 AlertThrottler 靜默限制)    │                                           │
       │<── 10. 返回 Response ─────│                                    │                                           │
       │                           │                                    │                                           │
       │                           │                                    │─── 11. 傳遞 entries & slowRequestThreshold ─>│
       │                           │                                    │                                           │
       │                           │                                    │                                           ├── 12. 動態評估 duration >= threshold
       │                           │                                    │                                           │    ├─ 繪製 🐢 SLOW 標籤 (Row Entry)
       │                           │                                    │                                           │    └─ 彙整 🐢 slowCount (Summary Banner)
```

### 關鍵細節：慢請求閾值配置與耗時判定 (Slow Request Threshold & Duration Evaluation)
1. **閾值配置與驗證**：`FlutterInspector` 提供了 `slowRequestThreshold` 參數（型態 `Duration`，預設值為 `Duration(seconds: 2)`），用於判定網路請求是否過慢。在建構時會檢查 `slowRequestThreshold.isNegative`，若傳入負數則拋出 `ArgumentError.value(slowRequestThreshold, 'slowRequestThreshold', 'must not be negative')` 阻斷不合法配置。
2. **耗時精確計算**：`FlutterInspectorDioInterceptor` 於 `onRequest` 階段記錄發起時間（在 `options.extra` 注入 `_inspector_start_time = DateTime.now()`），並於 `onResponse` 及 `onError` 觸發時計算 `duration = DateTime.now().difference(startTime)`，寫入 Completed `NetworkEntry`。
3. **純淨模型解耦 (Model Decoupling)**：`NetworkEntry` 本身僅儲存完成時計算的原始 round-trip 時長 `duration`（`Duration?`），不將 `isSlow` 布林值寫死於資料模型中。此解耦設計確保數據模型之純潔性，即使閾值動態變更亦無須異動已儲存的條目。

### 關鍵細節：UI 慢請求視覺標記與摘要橫幅 (UI Slow Request Presentation & Summary Banner)
1. **動態判定標準**：UI 層統一以 `entry.elapsedAt(now) >= slowRequestThreshold` 作為慢請求判定條件。`NetworkEntry.elapsedAt(now)` 回傳 `duration ?? (isComplete ? Duration.zero : now.difference(timestamp))`——已完成取實際耗時、pending 取「至今經過時間」（一直沒回應的請求也會被標慢）、已完成卻無 `duration` 回傳 `Duration.zero` 不誤標。pending 列副標顯示 `no response · Ns`。判定只在 widget 重建時重算，無計時器驅動。
2. **列表列慢標籤 (`🐢 SLOW` Badge)**：在 `NetworkTab`（`_EntryTile`）與 `ConsoleTab`（`_NetworkEntryRow`）的請求列表項中，若請求符合慢請求條件，會在右側 trailing 區域（chevron 箭頭前）渲染橘色（`ThemeColor.colorFF9800`，15% 透明背景與 1px 邊框）`🐢 SLOW` 徽章。
3. **效能與錯誤摘要橫幅 (`_ErrorSummaryBanner`)**：
   - 橫幅會在包含錯誤群組或慢請求（`groups.isNotEmpty || slowCount > 0`）時顯示。
   - 動態計算滿足 `entry.elapsedAt(now) >= slowRequestThreshold` 的慢請求數量 `slowCount` 與秒數閾值 `thresholdSec = (slowRequestThreshold.inMilliseconds / 1000).toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '')`。
   - 當同時存在網路錯誤與慢請求時，橫幅標題與折疊狀態附加 `| 🐢 {slowCount} slow (>{thresholdSec}s)`；當無網路錯誤但存在慢請求時，橫幅標題顯示 `🐢 {slowCount} slow requests (>{thresholdSec}s)`。

### 關鍵細節：請求重發 (Replay Request)
在 `NetworkDetailView` 中點擊「重發」按鈕時：
1. **安全性檢查**：必須滿足「請求已完成（`entry.isComplete == true`）」、「來源 `Dio` 未被回收（`sourceDio.target != null`）」且「Body 未被截斷（`isRequestTruncated == false`）」。
2. **防死循環標記**：重發的請求會自動注入 `_inspector_is_replay: true` 到 `options.extra` 中。這可以使新請求在被攔截器捕獲時，標記為 `isReplay = true`，防止開發者混淆。

---

## 2. 🧵 跨層混合時序軸的設計與歸併排序 (Merged Timeline)

在事件發生時，擷取器純淨寫入各自的 Buffer。在 UI 渲染時，依據需求動態排序呈現。

```text
  【 1. 事件發生 】
  ┌──────────────────────────────────────────────────┐
  │  事件源 (Dio/Navigator/DB)                        │
  └────────┬─────────────────────────────────────────┘
           │ (純淨寫入結構化數據，無複製鏡射，零贅餘)
           ▼
  ┌──────────────────────────────────────────────────┐
  │  各自 RingBuffer (Network / Navigator / DB / Log) │
  └────────┬─────────────────────────────────────────┘
           │
           │ 【 2. UI 渲染期 】
           │ (呼叫 mergedTimeline(sources))
           ▼
  ┌──────────────────────────────────────────────────┐
  │  InspectorRegistry 核心                           │
  │  → 讀取所有啟用源 (Log + Network + Nav + DB)      │
  │  → 拍扁 (Flatten) 所有數據                        │
  │  → 依 timestamp 進行記憶體中降序 Merge-Sort       │
  └────────┬─────────────────────────────────────────┘
           │ (回傳 List<TimestampedEntry>)
           ▼
  ┌──────────────────────────────────────────────────┐
  │  UI ConsoleTab                                   │
  │  → 依 Entry 實際類型分派渲染                       │
  │  → Network 類型 Row 點擊可跳轉 DetailView 交互   │
  └──────────────────────────────────────────────────┘
```

- **統一排序契約**：所有日誌、網絡、導航與資料庫 Entry 皆實作了 `TimestampedEntry` 介面，藉由單一 `timestamp` 進行記憶體中降序 `sort` 歸併。
- **類型分派渲染**：時序軸行依 `entry is NetworkEntry` 等類型動態分派 UI 樣式。

---

## 3. 路由導航監聽流程 (Navigation Observing)

透過將 `FlutterInspectorNavigatorObserver` 註冊至 `MaterialApp.navigatorObservers`，套件能實時記錄路由事件。

```text
  ┌────────────────────────────────────────┐
  │          App 發生路由導航變化          │
  └───────────────────┬────────────────────┘
                      │ (didPush / didPop / didReplace / didRemove)
                      ▼
  ┌────────────────────────────────────────┐
  │     NavigatorObserver 監聽攔截         │
  └───────────────────┬────────────────────┘
                      │
                      ▼
            是否為控制台頁面？
            (flutter_inspector_dashboard)
           ╱        ╲
        (Yes)       (No)
         ╱            ╲
  ┌───────────┐   ┌────────────────────────┐
  │ 忽略，不記 │   │   安全解析 Widget 類型  │
  │ 防止自循環│   └───────────┬────────────┘
  └───────────┘               │
                              ▼
                       路由設定類型？
                      ╱              ╲
                (settings is Page)  (其他)
                  ╱                      ╲
  ┌───────────────────────┐      Route 是否有 builder？
  │ 獲取 page.child 的    │     ╱                      ╲
  │ runtimeType           │   (Yes)                   (No)
  └────────┬────────────┘   ╱                          ╲
             │       ┌───────────────┐          ┌──────────────────┐
             │       │ 安全呼叫      │          │ 降級使用路由名稱  │
             │       │ builder 獲取  │          │ settings.name    │
             │       │ runtimeType   │          │ (或 'Unknown')   │
             │       └───────┬───────┘          └────────┬─────────┘
             ▼               ▼                           ▼
  ┌────────────────────────────────────────────────────────────────┐
  │                       建立 NavigatorEntry                      │
  └───────────────────────────────┬────────────────────────────────┘
                                  │
                                  └─► 寫入 NavigatorInspector RingBuffer
```

- **避免循環記錄**：會主動偵測路由名稱，若為控制台頁面（`flutter_inspector_dashboard`），則跳過記錄，防止時序軸產生無限自我堆疊。
- **類型安全解析**：若 `settings` 是 `Page`，則獲取 `page.child` 的 `runtimeType`；否則若是能解析 builder 的特定 Route 則安全呼叫 builder 獲取元件類型；最終降級至 `settings.name`。
- **路由參數擷取**：同一次記錄內以 `extractQueryParams`（`settings.name` 的 URL query → `queryParams`）與 `extractArgParams`（`settings.arguments` → `argParams`）擷取純量參數，截斷 100 字元、各自上限 20 筆。`redactSensitiveData` 開啟時遮蔽敏感 key、剝除 `routeName` 的 query，並遞迴遮蔽存入的 `arguments`。

---

## 4. 未捕獲錯誤鏈接與轉發流程 (Error Handling & Chaining)

當配置 `captureUncaughtErrors: true` 時，套件會主動掛載錯誤處理鉤子。為保證向後兼容性（Never break userspace），我們決不能吞掉錯誤。

```text
                  主應用發生 Uncaught Error
                              │
                              ▼
                      錯誤發生在何處？
               ┌──────────────┼──────────────┐
               │              │              │
               ▼ (渲染/UI)    ▼ (非同步/Dart) ▼ (Widget 構建崩潰)
         FlutterError   PlatformDispatcher  ErrorWidget
           .onError        .instance.onError   .builder
               │              │              │
               └──────────────┼──────────────┘
                              ▼
                     建立 LogEntry (Error)
                              │
                              ▼
                 安全處理 (try-catch 隔離包裹)
                              │
                              ▼
                寫入 LogInspector RingBuffer
                              │
                              ▼
              [選用] showCrashNotification 是否開啟？
                              │ (Yes)
                              ▼
              推送 crash 系統通知（NetworkNotifier.crash()）
              · 獨立 id/channel，不覆蓋網路摘要通知
              · 自有 AlertThrottler，不消耗網路通知節流額度
              · 走在 log 之後，自動繼承既有雙擊去重
                              │
                              ▼
                   是否存在 Host 原始 Handler？
                    ╱                      ╲
                  (Yes)                    (No)
                  ╱                          ╲
  ┌────────────────────────┐      ┌────────────────────────┐
  │ 調用舊 Handler 轉發錯誤 │      │ 調用系統預設錯誤處理    │
  │ (如發送至 Crashlytics) │      │ (或崩潰紅畫面渲染)     │
  └────────────────────────┘      └────────────────────────┘
```

- **安全防護機制**：寫入日誌的邏輯完全置於 `try-catch` 中。在 `finally` 中將控制權回傳至下游原始 Handler，即使除錯套件日誌寫入失敗，主 App 亦絕不崩潰。
- **Crash 系統通知（`showCrashNotification`，預設關閉）**：掛在 `UncaughtErrorHandler` 的 `onLog` callback，**不是**公開的 `FlutterInspector.log()`——掛在後者會讓宿主自己的 `log(level: error)` 也跳通知。需與 `captureUncaughtErrors` 搭配使用（hook 未掛載則無事件可通知），套件刻意不代為開啟。**已知限制**：`init()` 為非同步平台呼叫，其完成前的空窗期 crash 只寫 log、不發通知（判定為 edge case，不排程修正）。

---

## 5. App 生命週期標記流程 (Lifecycle Marker Flow)

> 本節同時涵蓋**記憶體壓力事件**——它由同一個 observer、同一個 `captureLifecycleEvents` 旗標驅動，走下圖完全相同的路徑，差異見〈關鍵細節〉第 5 點。

當配置 `captureLifecycleEvents: true` 時，套件把 app 前景/背景切換記成一條 `LogLevel.info` log——**多一個事件來源，不是多一個系統**。每筆 log 尾巴附加當下的 top-most page，讓 home/back 頻繁切換時仍能在 Console 一眼分辨發生在哪一頁，免去跳 Navigator tab 對時間戳。

```text
              App 生命週期狀態變化 (framework 廣播)
                            │
                            ▼
          WidgetsBinding 廣播至 observer list
          （LifecycleHandler 是其中一個，宿主自己的 observer 照常收到）
                            │
                            ▼
          LifecycleHandler.didChangeAppLifecycleState
                            │ (try-catch 隔離，任何拋錯不逃逸給宿主)
                            ▼
          向 FlutterInspector 索取當前 top-most page
          (_currentTopPageLabel)
                            │
                            ▼
          NavigatorStackResolver.resolve(navigatorEntries)
          純函式重播 push/pop/replace/remove → 取 .first
                   ╱                      ╲
             (推得出來)                (空 history / 推不出來)
                 ╱                          ╲
   "displayName (routeName)"          回傳 null
   （無 routeName 時只給型態）             │
                 │                          │
                 ▼                          ▼
   message = "App lifecycle: {state} · {page}"   message = "App lifecycle: {state}"
                            │              （省略尾巴，不硬掰）
                            └──────┬───────┘
                                   ▼
                        寫入 LogInspector RingBuffer
                                   │
                                   ▼
                既有 mergedTimeline / Console tab / 診斷報告
                （零改動即受益，崩潰前最近一筆即前景/背景 + 頁面答案）
```

### 關鍵細節

1. **chain 不覆蓋、可乾淨 teardown**：`WidgetsBindingObserver` 用 `addObserver`/`removeObserver` 註冊，是 binding 上的一個 list，不霸占宿主唯一名額。`detach()` 呼叫 `removeObserver(this)` 只移除自己——與 `FlutterError.onError`（單一 slot、不 teardown）刻意相反，兩者各有正確理由。
2. **top-page 是 best-effort，推不出來就省略**：來源 `NavigatorStackResolver` 是純函式重播，會因 observer 掛載前導航 / buffer 淘汰 / nested Navigator 而失準。**推不出來時省略尾巴而非猜測**——不讓讀者把推導值當事實（避開 §P2「錯誤上下文快照」被否決的同一個坑）。
3. **只取型態 + path，`data` 維持 `null`**：`displayName`（優先 `widgetType`）+ `routeName`，不帶 `arguments`（PII / 大量資料風險）。資訊放 message 供肉眼辨識，不為未來可能的程式化篩選預先開 `data` 欄位。
4. **耦合邊界**：`LifecycleHandler` 只收 `String? Function()? topPageLabel` callback，不持有 registry/resolver；resolve 邏輯留在 `FlutterInspector`。handler 仍是「症狀記錄器」，不知道那個字串怎麼來的。
5. **記憶體壓力走同一條路（PR #155）**：同一旗標下 `didHaveMemoryPressure()` 走上圖**完全相同**的流程——同一個 observer、同樣的 top-page 索取與 best-effort 省略、同樣寫進 `LogInspector` RingBuffer，只有兩處不同：訊息為 `Memory pressure{· page}`，且 level 是 **`LogLevel.warning` 而非 info**（OOM/LMK 前導信號要能被既有 warning/error 過濾撈起來，不能沉在資訊流裡）。它是 Dart 層唯一拿得到的 OOM 前導信號，因此進時間軸的價值在於與其前面的 network/route/db 事件並排讀出因果。平台覆蓋：Android 走 `onTrimMemory`、iOS 走 `didReceiveMemoryWarning`，Web 實質不觸發。Android 切背景時 `TRIM_MEMORY_UI_HIDDEN` 也會觸發，因此 `lifecycleState` 為 `hidden`/`paused`/`detached` 時在 `onLog` 之前直接丟棄、不進 RingBuffer；`inactive`（App 仍可見）照常記錄（PR #205）。

---

## 6. 診斷報告導出與分享流程 (Diagnostic Report Export & Share Flow)

當用戶在儀表板觸發導出功能時，系統會開啟 `ExportReportSheet`，並執行以下流程以進行結構化 Markdown 報告的同步建構與平台自適應分享：

```text
  [Dashboard Trigger]
         │
         ▼
  [ExportReportSheet] ── (選取 Include/Time/Errors-only)
         │  └─► initState：未注入 source 時預讀內建 DefaultDiagnosticInfoSource → _builtIn（不阻塞匯出）
         │
         ▼ (點擊 Share Report 觸發)
  [Async Metadata Collection] (try-catch 隔離)
         │  ├─► 有宿主 source：await collect()，出錯 → null (不退回內建，不影響導出)
         │  └─► 無宿主 source：取開啟時預讀的 _builtIn (尚未讀完 → null)
         ▼
  [Sync Environment Snapshot] (PlatformEnvironment.capture，內部 try-catch)
         │  ├─► 經 binding 讀 platform / locales / views.firstOrNull / imageCache
         │  └─► 任一讀取拋出 → null (四列環境列降級為 N/A，不影響導出)
         ▼
  [Sync Report Building] (UI-free, pure Dart)
         │  ├─► 合併所有選取 entries 並按 timestamp 降序 merge-sort
         │  ├─► 將每條 entry 格式化為 Markdown 行
         │  └─► 對 logs/bodies 執行 _fenced (動態計算 backticks 以防 fenced block 提早結束)
         ▼
  [Conditional Text Sharing] (Conditional Export)
         │
         ├─► (Web) Web Share API (navigator.share) -> 降級寫入剪貼簿
         │
         └─► (Native) share_plus 呼叫系統 Share Sheet
                 │
                 ▼ (若 share_plus 丟出異常)
           [Share Fallback Sequence]
                 │
                 ├─► 1. 異步寫入系統剪貼簿 (Clipboard.setData)
                 ├─► 2. 顯示 SnackBar 通知: "Share unavailable — copied to clipboard"
                 │
                 └─► (若剪貼簿也失敗)
                       └─► SnackBar: "Export failed — please try again"
                       └─► 保持 Sheet 開啟，防止報告遺失，讓用戶重試
```

1. **觸發與選項配置**：在 `ExportReportSheet` 中，用戶可以篩選包含的資料源（Logs, Network, Navigation, Database）、時間區間（5 分鐘、1 小時、所有時間）以及是否僅保留錯誤與警告。
2. **元數據收集**：宿主有注入 `DiagnosticInfoSource` 時，`await` 其 `collect()`，以 `try-catch` 保護；異常時設為 `null`，降級為 `N/A`，絕不中斷報告導出，也不退回內建。未注入（省略或 `null`）時，使用 sheet 在 `initState` 預讀的內建 `DefaultDiagnosticInfoSource` 結果（`package_info_plus` 讀 App version；`device_info_plus` 讀 Device／OS：Android／iOS／macOS 兩列都填，Windows／Linux 只填 OS；兩組讀取並行、各自失敗、各自降級。web 端為條件匯出的空實作，不 import 任何 plugin，三列皆 `N/A`）。匯出不等待預讀；若尚未完成，三列為 `N/A`。
3. **同步環境快照**：`await` 宿主 source 之後，於產生報告的當下同步呼叫 `PlatformEnvironment.capture()`，經 binding 讀取 `defaultTargetPlatform`（web 加 ` (web)`）、系統語系、第一個 view 的尺寸與 DPR（`views.firstOrNull`，無 view 時 `screen` 為 `null`）、`imageCache` 水位。任一讀取拋出即回傳 `null`，與「未傳快照」走同一條 `N/A` 路徑，絕不中斷報告導出。
4. **純淨的同步報告建構**：調用 `buildDiagnosticReport` 函數。該函數是純 Dart 的同步無狀態函數（UI-free, no `BuildContext`），執行以下操作：
   - header 在既有 7 列（Generated … OS）之後追加 `Platform`／`System locales`／`Screen`／`Flutter image cache` 四列；`environment` 為 `null` 時四列皆為 `N/A`。
   - 合併選取之領域的 `TimestampedEntry` 資料，依 `timestamp` 降序進行歸併排序。
   - 重建路由 stack（忽略時間窗口限制以求完整正確性）。
   - 對於程式碼與 Response body 內容，執行 `_fenced` 函數：動態計算內容中最大連續 backticks 數量，以此動態決定 fenced block 的外層邊界（`longest < 3 ? 3 : longest + 1`），避免內部程式碼中的 Markdown 標記導致整個報告格式毀損。
5. **條件匯出與分享**：調用平台自適應的 `shareText(report)`。
6. **分享容錯序列 (Fallback Sequence)**：若 `shareText` 丟出錯誤（如在某些無原生分享面板的 Native 裝置上）：
   - 首先嘗試調用 `Clipboard.setData` 將報告複製到剪貼簿。
   - 成功複製後，彈出 SnackBar 提示：「Share unavailable — copied to clipboard」。
   - 若寫入剪貼簿也失敗，則彈出 SnackBar 提示：「Export failed — please try again」，且**保持底層 Modal 開啟**不調用 `navigator.pop()`，讓用戶有機會重試或自行複製。

---

## 7. 懸浮按鈕與 Overlay 生命週期管理流程 (Overlay Entry FAB Lifecycle Flow)

懸浮 FAB 按鈕的顯示與隱藏，由 `InspectorOverlayManager` 以完全解耦的方式集中管理：

```text
       FlutterInspector.attach() (或 hot-reload 初始化)
                      │
                      ▼
        InspectorOverlayManager.attach()
                      │
             _overlayEntry != null ?
               ╱              ╲
            (Yes)            (No)
             ╱                  ╲
        [安全防護: 返回]   1. 尋找 Overlay.maybeOf(context) (若無則安全返回)
                           2. 建立 OverlayEntry 實例 (封裝 InspectorFab)
                           3. 註冊建構子回呼 onFabTap 指向外層 showDashboard()
                           4. overlay.insert(_overlayEntry!) 載入畫面
```

```text
       FlutterInspector.detach() (或主應用手動卸載)
                      │
                      ▼
        InspectorOverlayManager.detach()
                      │
             _overlayEntry == null ?
               ╱              ╲
            (Yes)            (No)
             ╱                  ╲
        [安全防護: 返回]   1. 呼叫 _overlayEntry.remove() 自 Overlay 移除
                           2. 將 _overlayEntry 設為 null (防記憶體洩漏與重複操作)
```

1. **冪等性載入 (`attach`)**：在 `attach()` 時，首先確認內部 `_overlayEntry` 欄位是否為空。若非空則立即返回以避免重複掛載（Idempotence）。尋找當前 context 下的 `Overlay` 元件。成功取得後，建構並將封裝了 `InspectorFab` 的 `OverlayEntry` 插入，其 onTap 事件會觸發注入的 `onFabTap` 回呼。
2. **安全卸載 (`detach`)**：在 `detach()` 時，調用 `_overlayEntry?.remove()`，並將欄位重設為 `null`，防止記憶體洩漏並為下次載入做好準備。

---

## 8. WebView 事件橋接流程 (WebView Bridge Flow)

宿主 app 的 WebView 內事件（console / JS error / fetch / XHR）經注入的 JS bridge 翻譯為既有 `LogEntry` / `NetworkEntry`，與 native 事件共用同一條 timeline——**多一個事件來源，不是多一個系統**。套件對 webview 套件零相依：宿主自備 `webview_flutter` 或 `flutter_inappwebview` 並照 README 接線。

```text
  WebView 頁面 (不可信來源)      JavaScriptChannel /        WebViewBridgeAdapter        FlutterInspector & Registry
  inspectorWebViewBridgeJs       addJavaScriptHandler
       │                              │                           │                            │
       │ console.* / onerror /        │                           │                            │
       │ unhandledrejection /         │                           │                            │
       │ fetch / XHR 被 hook          │                           │                            │
       │                              │                           │                            │
       │─ 1. JS 端截斷 (MAX_CHARS) ──│                           │                            │
       │   統一 JSON envelope         │                           │                            │
       │   {t:"log"|"net", ...}       │                           │                            │
       │─── 2. postMessage(String) ──>│                           │                            │
       │                              │─── 3. handleMessage ─────>│                            │
       │                              │                           │─ 4. 大小上限檢查 (256KB)   │
       │                              │                           │─ 5. jsonDecode + 型別守衛  │
       │                              │                           │   (整條路由包 try-catch，  │
       │                              │                           │    敵意輸入靜默丟棄)       │
       │                              │                           │                            │
       │                              │              t == "log" ─>│─── inspector.log(...) ────>│ → Log RingBuffer
       │                              │              t == "net" ─>│─── inspector.logNetwork ──>│ → Network RingBuffer
       │                              │                           │    (origin: webview,       │
       │                              │                           │     pageUrl: location.href)│
       │                              │                           │                            ▼
       │                              │                           │          既有 mergedTimeline / Console tab /
       │                              │                           │          Network tab / Error Aggregation /
       │                              │                           │          診斷報告 Timeline（零改動即受益）
```

### 關鍵細節

1. **翻譯器不是系統**：adapter 形狀鏡像 `FlutterInspectorDioInterceptor`——持 inspector 參照、用公開 API 推事件，`FlutterInspector` 建構子零改動；不持有 buffer、不做 UI、不做 redaction。
2. **Provenance 為第一級欄位**：network 事件帶 `origin: NetworkOrigin.webview` 與 `pageUrl`；log 事件以既有 `data` map 攜帶 `{'origin':'webview','pageUrl':...}`。`NetworkDetailView` General 區顯示 Origin / Page URL。
3. **Replay 自然降級**：WebView 請求非經 Dio 送出，`sourceDio == null` 使既有 Replay 檢查自動停用，無新增特殊分支。
4. **redaction 共用邊界**：WebView `NetworkEntry` 存原始 headers/body（與 native 一致），遮罩由既有顯示/匯出 formatter 依 `redactSensitiveData` 施加——同一組 code path，無旁門。
5. **注入時機差異**：`flutter_inappwebview` 的 `UserScript` 可於 documentStart 注入、吃得到頁面最早期事件；`webview_flutter` 的 `runJavaScript` 於 `onPageStarted` 後執行會漏最早期 log。README 明文標註，套件不假裝抹平。

---

## 9. HttpClient 流量擷取流程 (HttpClient Traffic Capture Flow)

opt-in `captureHttpClient: true`（預設關閉，Web 為 no-op）時，套件在 `dart:io` 的 `HttpOverrides` 槽位**串接**一層代理，擷取不經 Dio interceptor 的流量（`Image.network`、`package:http` 的 `IOClient`、第三方 SDK、未掛 interceptor 的 Dio），產出 `origin: NetworkOrigin.httpClient` 的 `NetworkEntry`，與其他來源共用同一條 timeline。

```text
  呼叫端 (Image.network /          _InspectorHttpOverrides /        _CapturingRequest /           FlutterInspector & Registry
  IOClient / 無 interceptor Dio)    _CapturingHttpClient             _CapturingResponse
       │                                 │                                │                               │
       │ (建構 inspector 時一次性安裝：    │                                │                               │
       │  previous = 根 Zone 的            │                                │                               │
       │  HttpOverrides.current，          │                                │                               │
       │  HttpOverrides.global = 本層)     │                                │                               │
       │                                 │                                │                               │
       │─── 1. HttpClient() ────────────>│─ previous?.createHttpClient    │                               │
       │                                 │  ?? 預設 client，外包一層        │                               │
       │─── 2. openUrl / get / post … ──>│── 轉發至 inner ───────────────>│                               │
       │                                 │   (開啟失敗 → 直接記一筆         │                               │
       │                                 │    error entry 後 rethrow)     │                               │
       │─── 3. write / add / close ─────────────────────────────────────>│─ 4. _finalize（首次送出標頭）  │
       │                                 │                                │   帶 Dio 標記？               │
       │                                 │                                │   ├ 是：移除標記，交由 Dio     │
       │                                 │                                │   │  interceptor 記錄（去重）  │
       │                                 │                                │   └ 否：logNetwork(pending) ─>│ → Network RingBuffer
       │                                 │                                │─ 5. 請求 body write-through   │
       │                                 │                                │   送出，_Tee 只複製有界前綴    │
       │<── 6. HttpClientResponse ──────────────────────────────────────│─ 回應 stream 包成 tee：        │
       │    (逐 chunk 先複製再轉發)       │                                │   chunk 原樣交給呼叫端         │
       │                                 │                                │                               │
       │─── 7. stream 結束 / 取消 / 錯誤 ───────────────────────────────>│─ 8. _complete：               │
       │                                 │                                │   _describe 判斷文字或圖片、  │
       │                                 │                                │   記實際 byte 數，             │
       │                                 │                                │   logNetwork(replaces:        │
       │                                 │                                │   pending) ──────────────────>│ → 同一筆 entry 原地替換
       │                                 │                                │                               ▼
       │                                 │                                │       NetworkInspector.add：圖片 5 MB 單張上限、
       │                                 │                                │       50 MB 總預算由舊到新淘汰預覽 bytes
```

### 關鍵細節

1. **串接而非取代**：安裝時讀根 Zone 的 `HttpOverrides.current` 當 `previous`，`createHttpClient` 與 `findProxyFromEnvironment` 都先委派給它，宿主先註冊的 proxy 與 SSL pinning 照常生效。本層永不還原、也不把槽位設為 `null`；宿主之後若再設定 `HttpOverrides.global`，只是蓋掉本層，宿主行為不受影響。每個 isolate 只安裝一次，第二個開啟的 inspector 只印 debug 警告。
2. **與 Dio 去重**：`FlutterInspectorDioInterceptor` 在 `shouldTagDioRequest(sourceDio)` 成立時（本層為作用中 overrides 且 `sourceDio` 用 `IOHttpClientAdapter`）於請求標頭加上一次性標記並登記於 `liveDioMarkers`。本層在送出標頭前看到標記就移除並放手，該請求只由 Dio 記錄一次，標記不會送到伺服器。
3. **不改變傳輸行為**：請求 body 直接轉發（write-through），回應 chunk 原樣交給呼叫端；擷取只複製有界前綴（文字 `4 × kNetworkBodyMaxLength`，嗅出圖片簽章後放寬到 `kImageMaxBytes`）。擷取邏輯一律包在 `_guard` 內，出錯只影響紀錄，不影響請求。
4. **pending → completed 原地替換**：送出時先記 pending entry，完成時以 `replaces: pending` 取代同一筆，沿用不變式 #2「不存在第二份真相」。呼叫端中途取消訂閱也會完成紀錄，已轉發的 chunk 一定已被複製。
5. **大小與脫敏**：`requestBodyLength` / `responseBodyLength` 記實際收到的 byte 數（`autoUncompress` 關閉的 client 如 `Image.network` 記壓縮後大小）。開啟 `redactSensitiveData` 時，`multipart/*` 請求 body 只記 `[multipart/form-data, N B]...[truncated]` 摘要，與 Dio `FormData` 一致。
6. **條件匯出**：`http_client_capture.dart` 在 Native 載入 `_io.dart`、Web 載入 no-op 的 `_web.dart`，兩側簽章須一致（CLAUDE.md 不變式 #4）。
