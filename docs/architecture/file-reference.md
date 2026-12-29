# Flutter Inspector Kit - 檔案用途與類型參考表 (File Reference)

本文件列出專案中所有核心源檔的單一職責、包含的關鍵類別與模組歸屬，以作為新加入的貢獻者快速熟悉專案結構的指南。

---

## 📂 核心模組與檔案結構

### 1. 入口與核心層 (`lib/` 根目錄與 `lib/src/core/`)

| 檔案路徑 | 關鍵類別/列舉 | 單一職責 (Single Responsibility) |
| :--- | :--- | :--- |
| [`lib/flutter_inspector_kit.dart`](../../lib/flutter_inspector_kit.dart) | - | Barrel 檔案，導出本套件對外公開的 API。 |
| [`lib/src/core/flutter_inspector.dart`](../../lib/src/core/flutter_inspector.dart) | `FlutterInspector` | 套件的主入口。管理初始化、接收各項日誌與資料輸入，並與各個領域 Inspector 進行協調。支援配置 `slowRequestThreshold` 慢速請求時間門檻（預設 2 秒），影響 Dashboard 視覺標籤與慢速請求指標。支援 `capturePerformance` 與 `frozenFrameThreshold`（預設 700ms，須大於零）凍結幀捕捉。含 `_currentTopPageLabel()`——為 `LifecycleHandler` 與 `PerformanceHandler` 提供當前 top-most page 標籤（走 `NavigatorStackResolver` best-effort 重播，推不出來回傳 `null`）。 |
| [`lib/src/core/inspector_registry.dart`](../../lib/src/core/inspector_registry.dart) | `InspectorRegistry` | 中央緩衝註冊表，集中持有並管理四個領域的 RingBuffer，同時實裝多源歸併排序。 |
| [`lib/src/core/ring_buffer.dart`](../../lib/src/core/ring_buffer.dart) | `RingBuffer<T>` | 基礎 FIFO 環形快取。提供固定容量的資料寫入、刪除最舊數據及原地取代（`replace`）功能。 |
| [`lib/src/core/uncaught_error_handler.dart`](../../lib/src/core/uncaught_error_handler.dart) | `UncaughtErrorHandler` | 獨立的錯誤監聽類別，無 Inspector 逆向依賴。透過建構子接收回呼並安全鏈接至三大系統錯誤鉤子。同一 build 崩潰以 object-identity 去重，避免重複記錄（PR #96）。頂層函式 `parseRenderFlexOverflow` / `parseErrorCausingWidget` 從 FlutterError 文字擷取溢出像素、方向與 error-causing widget 位置，併入 `LogEntry.data`（PR #197）。 |
| [`lib/src/core/lifecycle_handler.dart`](../../lib/src/core/lifecycle_handler.dart) | `LifecycleHandler` | **[新增]** 獨立的 app 生命週期監聽類別（`with WidgetsBindingObserver`），無 Inspector 逆向依賴。opt-in `captureLifecycleEvents`（default off）下把 `resumed`/`inactive`/`paused`/`detached`/`hidden` 各轉一筆 `LogLevel.info` log，message 尾巴附當前 top-most page（由建構子傳入的 `topPageLabel` callback 提供）。`detach()` 乾淨移除 observer（PR #100）。同一旗標下另覆寫 `didHaveMemoryPressure()`，把 OS 記憶體壓力記成一筆 `LogLevel.warning`（PR #155）；`hidden`/`paused`/`detached` 時丟棄不記（PR #205）。 |
| [`lib/src/core/performance_handler.dart`](../../lib/src/core/performance_handler.dart) | `PerformanceHandler` | **[新增]** 凍結幀捕捉類別，無 Inspector 逆向依賴。opt-in `capturePerformance`（default off）下經 `SchedulerBinding.addTimingsCallback` 逐幀以 `totalSpan >= frozenFrameThreshold`（預設 700ms）判定，寫成 `LogLevel.warning` log 並附三段耗時於 `data`；連續凍結幀合併為一筆，`markSelfInducedReassemble()` 略過 kit 自造停頓，`detach()` 移除 callback 並 flush（PR #207）。 |
| [`lib/src/core/inspector_overlay_manager.dart`](../../lib/src/core/inspector_overlay_manager.dart) | `InspectorOverlayManager` | 負責安全地管理懸浮 FAB Overlay 生命週期，支援冪等加載與無洩漏卸載。 |

### 2. 數據模型層 (`lib/src/models/`)

| 檔案路徑 | 關鍵類別/列舉 | 單一職責 (Single Responsibility) |
| :--- | :--- | :--- |
| [`lib/src/models/timestamped_entry.dart`](../../lib/src/models/timestamped_entry.dart) | `TimestampedEntry`<br>`TimelineSource` (enum) | 混合時序軸的統一契約介面與其格式化擴充方法。定義了 `timestamp`、`displayTime` 屬性。 |
| [`lib/src/models/log_level.dart`](../../lib/src/models/log_level.dart) | `LogLevel` (enum) | 控制台日誌的嚴重性等級（`verbose` 至 `error`）。 |
| [`lib/src/models/log_entry.dart`](../../lib/src/models/log_entry.dart) | `LogEntry` | 單條日誌資料模型。實作了 `TimestampedEntry` 介面。 |
| [`lib/src/models/network_entry.dart`](../../lib/src/models/network_entry.dart) | `NetworkEntry` | HTTP 請求與響應資料模型。使用 `WeakReference<Dio>` 避免記憶體洩漏。實作 `TimestampedEntry`。含 `origin` / `pageUrl` provenance 欄位（帶預設值，向後相容）與供圖片預覽用的 `responseImageBytes`（排除於 `==`、`hashCode` 與匯出外）；`requestBodyLength` / `responseBodyLength` 記錄實際 payload byte 數（未量測為 `null`，size getter 回退量儲存文字）。`activeRoute` 於送出時捕捉、完成時不覆寫。 |
| [`lib/src/models/network_origin.dart`](../../lib/src/models/network_origin.dart) | `NetworkOrigin` (enum) | 網路請求來源（`dio` / `httpClient` / `webview`）。顯式 provenance，取代不可靠的 `sourceDio == null` 推斷（WeakReference 被 GC 後無法區分來源）。 |
| [`lib/src/models/navigator_action.dart`](../../lib/src/models/navigator_action.dart) | `NavigatorAction` (enum) | 導航動作類型（`push`、`pop`、`replace`、`remove`）。 |
| [`lib/src/models/navigator_entry.dart`](../../lib/src/models/navigator_entry.dart) | `NavigatorEntry` | 導航事件資料模型。實作 `TimestampedEntry`。`routeLabel` 為路由標籤格式的單一真相來源，供各維度 `activeRoute` 蓋章共用，亦為 Console 與 Event History 的列標題。`queryParams`（URL query）與 `argParams`（arguments）分欄保存擷取後的路由參數。 |
| [`lib/src/models/database_operation.dart`](../../lib/src/models/database_operation.dart) | `DatabaseOperation` (enum) | 資料庫操作類型（`insert`、`update`、`delete`、`query`）。 |
| [`lib/src/models/database_entry.dart`](../../lib/src/models/database_entry.dart) | `DatabaseEntry` | SQL 日誌資料模型。實作 `TimestampedEntry`。含寫入時記錄的 `activeRoute` 錨點。 |
| [`lib/src/models/database_browser_source.dart`](../../lib/src/models/database_browser_source.dart) | `DatabaseBrowserSource`<br>`DatabaseTableInfo`<br>`DatabaseTablePage` | 定義自訂資料庫結構與資料的分頁讀取契約，用於資料庫瀏覽器 Tab。 |
| [`lib/src/models/diagnostic_info.dart`](../../lib/src/models/diagnostic_info.dart) | `DiagnosticInfo`<br>`DiagnosticInfoSource` | **[新增]** 元數據模型與其 Host 收集介面。欄位皆為 nullable，在 Web 載入或 Host 獲取失敗時會安全降級為 `N/A`。未注入 source 時改由內建 `DefaultDiagnosticInfoSource` 提供。 |

### 3. 控制與收集器層 (`lib/src/inspectors/`、`lib/src/interceptors/`、`lib/src/observers/` 等)

| 檔案路徑 | 關鍵類別/列舉 | 單一職責 (Single Responsibility) |
| :--- | :--- | :--- |
| [`lib/src/inspectors/log_inspector.dart`](../../lib/src/inspectors/log_inspector.dart) | `LogInspector` | 提供對日誌 RingBuffer 的包裝，主要實現級別過濾。 |
| [`lib/src/inspectors/network_inspector.dart`](../../lib/src/inspectors/network_inspector.dart) | `NetworkInspector` | 提供對網路請求 RingBuffer 的包裝，負責 Response 大小判別與 Completion 就地替換。 |
| [`lib/src/inspectors/navigator_inspector.dart`](../../lib/src/inspectors/navigator_inspector.dart) | `NavigatorInspector` | 提供對導航 RingBuffer 的包裝。 |
| [`lib/src/inspectors/navigator_stack_resolver.dart`](../../lib/src/inspectors/navigator_stack_resolver.dart) | `NavigatorStackResolver` | 負責根據導航事件流重新解析與還原當前應用的作用中路由 stack。同一層的判定比對 `routeName`、`widgetType` 與 `queryParams`。 |
| [`lib/src/inspectors/database_inspector.dart`](../../lib/src/inspectors/database_inspector.dart) | `DatabaseInspector` | 提供對資料庫 RingBuffer 的包裝。 |
| [`lib/src/interceptors/dio_interceptor.dart`](../../lib/src/interceptors/dio_interceptor.dart) | `FlutterInspectorDioInterceptor` | Dio 攔截器，實作 Adapter 模式，將網絡生命週期轉化為 `NetworkEntry` 發送給 Core。開啟 `captureHttpClient` 時依 `sourceDio` 加上逐請求標記並在回應／錯誤時清理與偵測疑似外洩。 |
| [`lib/src/interceptors/http_client_capture.dart`](../../lib/src/interceptors/http_client_capture.dart) | - | `HttpClient` 流量擷取的平台導出分流器（Conditional Exports）：匯出共用定義，Native 載入 `_io.dart`、Web 載入 `_web.dart`。 |
| [`lib/src/interceptors/http_client_capture_common.dart`](../../lib/src/interceptors/http_client_capture_common.dart) | `kDioMarkerHeader`<br>`liveDioMarkers`<br>`registerDioMarker()` | `HttpClient` 擷取層與 `DioInterceptor` 共用的常數、逐請求 `WeakReference` 標記註冊表，以及保證雙向介面一致的 typedef。 |
| [`lib/src/interceptors/http_client_capture_io.dart`](../../lib/src/interceptors/http_client_capture_io.dart) | `installHttpClientCapture()`<br>`shouldTagDioRequest()`<br>`resetHttpClientCaptureForTesting()` | Native 端 `dart:io` `HttpOverrides`／`HttpClient` 代理鏈：write-through 請求、tee 回應串流、剝除同 token 的 live Dio 標記並截存圖片位元組。 |
| [`lib/src/interceptors/http_client_capture_web.dart`](../../lib/src/interceptors/http_client_capture_web.dart) | `installHttpClientCapture()`<br>`shouldTagDioRequest()`<br>`resetHttpClientCaptureForTesting()` | Web 端 no-op 實作（`captureHttpClient` 在 Web 上忽略、永遠回傳 `false`），阻斷 `dart:io` 並與 `_io.dart` 維持雙向簽章一致。 |
| [`lib/src/observers/navigator_observer.dart`](../../lib/src/observers/navigator_observer.dart) | `FlutterInspectorNavigatorObserver` | 導航觀察者，實作 Adapter 模式，將路由變更進行 Widget 類型解析後發送給 Core。 |
| [`lib/src/sources/operation_log_source.dart`](../../lib/src/sources/operation_log_source.dart) | `OperationLogSource` | 將資料庫 SQL 日誌包裝成虛擬 `DatabaseBrowserSource`，以便在資料庫 Tab 顯示。 |
| [`lib/src/sources/default_diagnostic_info_source.dart`](../../lib/src/sources/default_diagnostic_info_source.dart) | - | **[新增]** 內建診斷資訊來源的平台導出分流器（Conditional Exports）：Native 載入 `_io.dart`、Web 載入 `_web.dart`。內部型別，不從 barrel 匯出。 |
| [`lib/src/sources/default_diagnostic_info_source_io.dart`](../../lib/src/sources/default_diagnostic_info_source_io.dart) | `DefaultDiagnosticInfoSource` (Native) | **[新增]** 宿主未注入 `DiagnosticInfoSource` 時的內建來源：`package_info_plus` 讀 App version、`device_info_plus` 讀 Device／OS（Android／iOS／macOS 填 Device 與 OS，Windows／Linux 只填 OS）。兩組讀取各自失敗、各自降級為 `N/A`；由 `ExportReportSheet` 在開啟時預讀。 |
| [`lib/src/sources/default_diagnostic_info_source_web.dart`](../../lib/src/sources/default_diagnostic_info_source_web.dart) | `DefaultDiagnosticInfoSource` (Web) | **[新增]** Web 端空實作：`collect()` 回傳 `const DiagnosticInfo()`（三列皆 `N/A`，瀏覽器所在 OS 不是 App 的 OS），不 import 任何 plugin，阻斷 `dart:io` 防止破壞 WASM 編譯。須與 io 側維持雙向簽章一致，否則 Web build 崩潰且單元測試無法捕捉。 |
| [`lib/src/webview/webview_bridge_js.dart`](../../lib/src/webview/webview_bridge_js.dart) | `kWebViewBridgeChannelName`<br>`inspectorWebViewBridgeJs` | **[新增]** 可注入 WebView 的 JS bridge payload（常數字串）。Hook `console.*`、`window.onerror`、`unhandledrejection`、`fetch`、`XHR`，JS 端截斷大 payload 後以統一 JSON envelope postMessage 給 native；單一 payload 同時支援 webview_flutter 與 flutter_inappwebview 的傳輸層。 |
| [`lib/src/webview/webview_bridge_adapter.dart`](../../lib/src/webview/webview_bridge_adapter.dart) | `WebViewBridgeAdapter` | **[新增]** WebView 訊息翻譯器，形狀鏡像 Dio interceptor。decode bridge JSON → 建 `LogEntry` / `NetworkEntry`（含 webview provenance）→ 經公開 API 推入 Core。`handleMessage` 永不拋出，並以 256KB 上限擋下繞過注入腳本的敵意超大訊息。 |

### 4. 平台適應通知層 (`lib/src/notifications/`)

| 檔案路徑 | 關鍵類別/列舉 | 單一職責 (Single Responsibility) |
| :--- | :--- | :--- |
| [`lib/src/notifications/alert_throttler.dart`](../../lib/src/notifications/alert_throttler.dart) | `AlertThrottler` | 限制通知頻率，為 Heads-up Notification 提供 2 秒的冷卻限制以減少視覺噪音。 |
| [`lib/src/notifications/network_notifier.dart`](../../lib/src/notifications/network_notifier.dart) | - | 平台導出分流器。採用 Conditional Exports 設計，在 Web 載入 no-op，Native 載入 io 實作。 |
| [`lib/src/notifications/network_notifier_io.dart`](../../lib/src/notifications/network_notifier_io.dart) | `NetworkNotifier` (Native) | 使用 `flutter_local_notifications` 推送通知，點擊可喚起控制台。通知身分（id / channel）已參數化為實例欄位，由 `NetworkNotifier.network()` 與 `NetworkNotifier.crash()` 兩個對稱工廠決定——前者為持續更新的網路摘要（`ongoing`），後者為離散的崩潰告警，兩者各持有自己的 `AlertThrottler`，互不覆蓋亦互不消耗節流額度。 |
| [`lib/src/notifications/network_notifier_web.dart`](../../lib/src/notifications/network_notifier_web.dart) | `NetworkNotifier` (Web) | Web 端 no-op 實現，阻斷 `dart:io` 防止破壞 WASM 編譯。須與 io 側維持雙向簽章一致（含 `network()` / `crash()` 兩工廠與 `showCrash`），否則 Web build 崩潰且單元測試無法捕捉。 |

### 5. 無狀態工具層 (`lib/src/utils/`)

| 檔案路徑 | 關鍵類別/列舉 | 單一職責 (Single Responsibility) |
| :--- | :--- | :--- |
| [`lib/src/utils/agent_prompt.dart`](../../lib/src/utils/agent_prompt.dart) | `buildAgentPrompt` | **[新增]** 把單筆事件與同路由的稍早事件組成交接給 coding agent 的 Markdown 提示。純函式，回溯以 `activeRoute` 為界並在觸頂時揭露截斷。 |
| [`lib/src/utils/clipboard_utils.dart`](../../lib/src/utils/clipboard_utils.dart) | `safeCopyToClipboard()` | **[新增]** 寫入剪貼簿並以 SnackBar 回報結果；剪貼簿不可用時顯示失敗提示而不拋例外。供 detail view 區塊複製鈕使用。 |
| [`lib/src/utils/image_bytes.dart`](../../lib/src/utils/image_bytes.dart) | `kImageMaxBytes`<br>`kImageBudgetBytes`<br>`kImageSniffBytes`<br>`imageMimeType()`<br>`imageSummary()` | 以檔頭魔術位元組辨識圖片（PNG／JPEG／GIF／WebP／BMP）、產生圖片摘要文字，並定義單張 5 MB／全域 50 MB 預覽預算常數。 |
| [`lib/src/utils/layout_formatters.dart`](../../lib/src/utils/layout_formatters.dart) | `formatLayoutChain`<br>`formatMeasurement`<br>`formatColor` | **[新增]** 將 size／constraints／offset、整條 `LayoutLevel` 父鏈及雙點間距標尺（含 `xdp (opx)` 雙單位）、取色結果（`#RRGGBB`）格式化為純文字，供 layout inspect 複製／分享。 |
| [`lib/src/utils/log_formatters.dart`](../../lib/src/utils/log_formatters.dart) | - | 將日誌資料模型格式化為單行與純文字的工具方法。 |
| [`lib/src/utils/network_formatters.dart`](../../lib/src/utils/network_formatters.dart) | `ReplayRequest` | 提供網絡格式化功能，包含 `buildCurl` 產生 cURL 指令、`prettyJson` 縮排工具與 `formatHeaders`（可遮蔽的 `key: value` 行）。 |
| [`lib/src/utils/network_utils.dart`](../../lib/src/utils/network_utils.dart) | `NetworkStatusGroup`<br>`NetworkFilter` | 提供網絡搜尋、過濾邏輯與狀態碼 Chip 對應常數。 |
| [`lib/src/utils/redaction.dart`](../../lib/src/utils/redaction.dart) | - | 安全遮蔽。辨識敏感 headers（如 `authorization`、`cookie`）並遮蓋為 `••••`。 |
| [`lib/src/utils/routing_param_extractor.dart`](../../lib/src/utils/routing_param_extractor.dart) | - | 路由參數擷取。`extractQueryParams` / `extractArgParams` 產出有界、可遮蔽的純量參數 Map；`isSensitiveRoutingKey` 判定敏感 key。 |
| [`lib/src/utils/share_text.dart`](../../lib/src/utils/share_text.dart) | - | 分享平台適應分流器（條件導出）。 |
| [`lib/src/utils/share_text_io.dart`](../../lib/src/utils/share_text_io.dart) | - | 使用 `share_plus` 開啟手機系統原生分享面板。 |
| [`lib/src/utils/share_text_web.dart`](../../lib/src/utils/share_text_web.dart) | - | 使用 Web Share API `navigator.share`，降級則複製到剪貼簿。 |
| [`lib/src/utils/table_sort.dart`](../../lib/src/utils/table_sort.dart) | - | 提供虛擬資料庫表格的記憶體排序（Null 一律置於最末）與單元格預覽工具。 |
| [`lib/src/utils/diagnostic_report.dart`](../../lib/src/utils/diagnostic_report.dart) | `buildDiagnosticReport` | **[新增]** 純粹且同步的 Markdown 報告產生器。與 UI 完全解耦，包含 fenced 區塊安全 backticks 計算。 |
| [`lib/src/utils/platform_environment.dart`](../../lib/src/utils/platform_environment.dart) | `PlatformEnvironment` | **[新增]** 診斷報告 header 的 Flutter 端環境快照（平台、系統語系、主 view 尺寸／DPR、image cache 水位）。`capture()` 經 binding 讀取，任何讀取失敗回傳 `null`；內部型別，不從 barrel 匯出。 |

### 6. UI 表現層 (`lib/src/ui/` 底下元件與頁面)

| 檔案路徑 | 關鍵類別/列舉 | 單一職責 (Single Responsibility) |
| :--- | :--- | :--- |
| [`lib/src/ui/dashboard/dashboard_modal.dart`](../../lib/src/ui/dashboard/dashboard_modal.dart) | `DashboardModal` | 控制台全螢幕 Dialog 元件，包裝 TabBarView 結構，注入 `InspectorTheme.dark` 石墨深色主題並隔離 `customTab` 宿主主題。AppBar 含 `Inspect layout`（所有 build mode）與排版邊界切換（僅 `kDebugMode`）按鈕。 |
| [`lib/src/ui/dashboard/tabs/console_tab.dart`](../../lib/src/ui/dashboard/tabs/console_tab.dart) | `ConsoleTab` | 顯示混合時序軸（Console, Network, Nav, DB 等多源時序歸併）並依類型分頁展示。 |
| [`lib/src/ui/dashboard/tabs/console/log_detail_view.dart`](../../lib/src/ui/dashboard/tabs/console/log_detail_view.dart) | `LogDetailView` | 展示單條日誌詳細資訊與 Stack Trace 的卡片。 |
| [`lib/src/ui/dashboard/tabs/console/navigator_detail_view.dart`](../../lib/src/ui/dashboard/tabs/console/navigator_detail_view.dart) | `NavigatorDetailView` | 展示單條導航事件的 General、Params（URL query）、Args 與 Raw Arguments（JSON 樹狀）。 |
| [`lib/src/ui/dashboard/tabs/network_tab.dart`](../../lib/src/ui/dashboard/tabs/network_tab.dart) | `NetworkTab` | 提供網絡請求列表、搜尋過濾與 Status 晶片篩選；於副標題顯示非 Dio 來源（`httpClient` / `webview`）、支援慢速請求視覺標籤（`🐢 SLOW`）以及在 `_ErrorSummaryBanner` 中展示 slow request 統計指標與時間門檻資訊。 |
| [`lib/src/ui/dashboard/tabs/network/network_detail_view.dart`](../../lib/src/ui/dashboard/tabs/network/network_detail_view.dart) | `NetworkDetailView` | 展現詳細的請求/響應 headers 與 body（含 `Response Preview` 縮圖解碼預覽與 dispose 清除快取），並整合 Replay、cURL 複製與分享。 |
| [`lib/src/ui/dashboard/tabs/navigator_tab.dart`](../../lib/src/ui/dashboard/tabs/navigator_tab.dart) | `NavigatorTab` | 以時間軸列表展示路由事件與傳參。 |
| [`lib/src/ui/dashboard/tabs/database_tab.dart`](../../lib/src/ui/dashboard/tabs/database_tab.dart) | `DatabaseTab` | 數據庫瀏覽器 Tab。支援動態下拉切換不同的 `DatabaseBrowserSource`。 |
| [`lib/src/ui/dashboard/tabs/database/table_rows_view.dart`](../../lib/src/ui/dashboard/tabs/database/table_rows_view.dart) | `TableRowsView` | 表格二維數據瀏覽器。支援動態加載（Load More）、點擊單元格查看，以及點擊表頭排序。 |
| [`lib/src/ui/dashboard/export_report_sheet.dart`](../../lib/src/ui/dashboard/export_report_sheet.dart) | `ExportReportSheet` | **[新增]** 診斷報告導出與分享 Dialog (Bottom Sheet)。包含 Include 篩選、時間區間與 errors-only 選項，並實現了 Clipboard 降級 fallback 分享容錯機制。 |
| [`lib/src/ui/layout_inspect/layout_inspect_overlay.dart`](../../lib/src/ui/layout_inspect/layout_inspect_overlay.dart) | `LayoutInspectOverlay` | **[新增]** 點選元件查看尺寸與 constraints 的選取模式：全螢幕攔截層、框線標示、資訊卡（父鏈上下切換、直尺測距切換、複製／分享）；按住拖曳可瞄準，手指上方（靠近上緣時改到下方）顯示 `RawMagnifier` 放大鏡與十字準星（Web 不顯示）。支援雙點鎖定間距標尺（Gap Ruler）。點擊或放開時取該點實際顯示色，資訊卡顯示色塊與 `color: #RRGGBB` 並寫入複製／分享文字。單一 `OverlayEntry`，不寫 buffer、不進時間軸。 |
| [`lib/src/ui/layout_inspect/layout_probe.dart`](../../lib/src/ui/layout_inspect/layout_probe.dart) | `LayoutLevel`<br>`LayoutProbeShield`<br>`probeLayoutAt()`<br>`sampleColorAt()` | **[新增]** 以 hit test 取點擊位置的 `RenderBox` 父鏈並快照成不可變 `LayoutLevel`；`LayoutProbeShield` 讓包住的子樹在探測期間不被命中；`sampleColorAt` 讓所有 shield 停繪一幀後擷取 root layer 的 1×1 實體像素，遇平台視圖、texture 或非不透明像素回傳 `null`。 |
| [`lib/src/ui/layout_inspect/gap_ruler_geometry.dart`](../../lib/src/ui/layout_inspect/gap_ruler_geometry.dart) | `GapRelation`<br>`RulerDisplayModel`<br>`compute1DGap()`<br>`buildRulerDisplayModel()` | **[新增]** 佈局標尺幾何模型與演算法。以交換律對稱的 1D 區間投影計算 A/B 兩元件幾何關係（Separated, Contained, Overlapping, Adjacent），支援雙單位格式化。 |
| [`lib/src/ui/layout_inspect/gap_ruler_painter.dart`](../../lib/src/ui/layout_inspect/gap_ruler_painter.dart) | `GapRulerPainter` | **[新增]** Canvas 標尺繪製器。繪製雙元件外框、間距標尺箭頭線段、虛線投影導引線與雙單位（dp + px）距離文字標籤。 |
| [`lib/src/ui/widgets/inspector_fab.dart`](../../lib/src/ui/widgets/inspector_fab.dart) | `InspectorFab` | 安全區域內可拖曳的懸浮按鈕（以 `LayoutProbeShield` 包住，對 layout 探測透明）。 |
| [`lib/src/ui/widgets/magical_tap.dart`](../../lib/src/ui/widgets/magical_tap.dart) | `FlutterInspectorMagicalTap` | 靜默手勢防護罩，用於隱藏 FAB 時藉由快速連擊喚醒控制台。 |
| [`lib/src/ui/widgets/key_value_table.dart`](../../lib/src/ui/widgets/key_value_table.dart) | `KeyValueTable` | 通用的緊湊二欄式鍵值表格組件。 |
| [`lib/src/ui/widgets/json_tree_viewer.dart`](../../lib/src/ui/widgets/json_tree_viewer.dart) | `JsonTreeViewer`<br>`JsonNode`<br>`flattenJson()`<br>`rawJson()` | 折疊式 JSON 樹狀檢視器。接受**已解析**的資料，扁平化成一維節點清單後以折疊/搜尋篩選；含深度上限、循環偵測與 raw JSON 切換；`rawJson` 同時供 Log `Copy Data` 重用。 |
| [`lib/src/ui/widgets/detail_section.dart`](../../lib/src/ui/widgets/detail_section.dart) | `DetailSection`<br>`DetailKeyValueRow`<br>`DetailCopyButton` | 共用的詳細資訊卡片與鍵值佈局組件；`copyText` 提供標題列的區塊複製鈕。 |
| [`lib/src/ui/widgets/error_card.dart`](../../lib/src/ui/widgets/error_card.dart) | `ErrorCard` | 通用的錯誤狀態與空狀態 UI 卡片組件。 |

### 7. 主題與樣式設計 (`lib/src/ui/theme/`)

| 檔案路徑 | 關鍵類別/列舉 | 單一職責 (Single Responsibility) |
| :--- | :--- | :--- |
| [`lib/src/ui/theme/inspector_theme.dart`](../../lib/src/ui/theme/inspector_theme.dart) | `InspectorTheme` | 建構並快取儀表板與詳情頁共用的石墨深色 `ThemeData`（`InspectorTheme.dark`，含 `ColorScheme` 與共用元件主題；內部型別，不從公開 barrel 匯出）。 |
| [`lib/src/ui/theme/theme.dart`](../../lib/src/ui/theme/theme.dart) | - | 內部 Barrel 檔案，導出所有設計 Token 與 `InspectorTheme`。 |
| [`lib/src/ui/theme/theme_color.dart`](../../lib/src/ui/theme/theme_color.dart) | `ThemeColor` | 定義石墨深色票（12 色與 `tintAlpha`）、舊語意色票與 HTTP status code 語意配色映射方法。 |
| [`lib/src/ui/theme/theme_padding.dart`](../../lib/src/ui/theme/theme_padding.dart) | `ThemePadding` | **[新增]** 定義 EdgeInsets 邊距 Tokens（如 `paddingAll8`, `paddingAll12`, `paddingAll16`, `paddingH8`, `paddingH16V8`）。 |
| [`lib/src/ui/theme/theme_size.dart`](../../lib/src/ui/theme/theme_size.dart) | `ThemeSize` | **[新增]** 統一收納尺寸 Token，包含間距 (`space*`)、邊框圓角 (`radius*`) 與元件固定寬高 (`size*`)，取代原先獨立的 `theme_spacing.dart` 與 `theme_radius.dart`。 |
| [`lib/src/ui/theme/theme_textstyle.dart`](../../lib/src/ui/theme/theme_textstyle.dart) | `ThemeTextStyle`<br>`ThemeFontSize` | **[新增]** 定義文字字型與粗細 Tokens。並包含 `ThemeFontSize`（`fontSize10`, `fontSize11`, `fontSize12`）字體大小常數。 |

### 8. 擴充方法與版本定義 (`lib/src/extensions/` 及其他)

| 檔案路徑 | 關鍵類別/列舉 | 單一職責 (Single Responsibility) |
| :--- | :--- | :--- |
| [`lib/src/extensions/log_level_color_extension.dart`](../../lib/src/extensions/log_level_color_extension.dart) | `LogLevelColor` | 為不同 `LogLevel` 的日誌提供語意化色彩映射。 |
| [`lib/src/version.dart`](../../lib/src/version.dart) | `packageVersion` (String) | 定義當前 package 的版本資訊。**發版時必須與 `pubspec.yaml` 同步**——此處刻意不寫死版號，避免文件與實際版本漂移。 |
