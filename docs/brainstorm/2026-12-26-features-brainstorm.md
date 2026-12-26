# 🩺 Flutter Inspector 錯誤問題排查與分析：功能腦力激盪報告

> **建立日期**：2026-06-25（原始檔名）
>
> **📝 更新紀錄 (Changelog)**：
> * **2026-12-26**：**AF#1 再次部分撤銷，新增第十部分「效能監控與儀表板改版開發計劃」**——依使用者裁決，FPS 與記憶體監控納入開發，並參照 zero_inspector_kit 的顯示風格調整儀表板。(1) 六度比對 zero_inspector_kit（v2.3.0 → v2.4.0，僅 `be53083` 一個 commit，皆為遮蔽與停用開關修補），反查我方不受前兩項影響；(2) 新增 **§P47** FPS、**§P48** 記憶體（取代 §P25）、**§P49** 深色儀表板主題、**§P50** 效能數據接回因果鏈，**§P51** Dart heap，並列出實測閘門與 PR 順序；(3) 同步修訂 AF#1、§P25、2026-09-08 評估表、不排程表、Tier 4 表、第八部分標題／結論／矩陣第 5、6 列與 §Z6。洩漏追蹤、類別分配直方圖、常駐 Timer 與原生 plugin 維持否決；(4) 使用者以「對方有做就做」裁決兩個待確認項：Dart heap 納入 §P51，常駐 FPS 浮層因對方沒有而不做（10.6）；(5) §P46 已由 Issue #274／PR #275 的 VM Service 唯讀擴充介面使用，本次新項目由 §P47 起編。檔名日期前綴由 `2026-12-07` 更新至 `2026-12-26`。
> * **2026-12-07**：同步 PR #266（Issue #265）——§P35 細節區塊獨立一鍵複製已合併落地：新增 `safeCopyToClipboard(context, text)`（`lib/src/utils/clipboard_utils.dart`，回傳 `Future<void>`，失敗時顯示 SnackBar 不拋例外）、`formatHeaders`（`network_formatters.dart`，以 `key: value` 行輸出並遵循 `redactSensitiveData`）、公開 `rawJson`（`json_tree_viewer.dart`）、`DetailSection.copyText` 與 `DetailCopyButton`（標題列改滿寬 `Wrap` 防溢位並靠右對齊）；覆蓋 Network 的 Request/Response Headers、Request/Response Body（JSON 走 `prettyJson` 並補 `JsonUnsupportedObjectError` 防護）、Exception Stack Trace，以及 Log 的 Stack Trace（依當下 Concise/Raw 顯示複製）與 Data（空則隱藏鈕）。全套件既有 10 處裸 `Clipboard.setData` 尚未遷移，§Z1-6 仍為待辦。Tier 4 表、§P35 標題、§Z4 列與優先序清單標為完成。檔名日期前綴由 `2026-12-05` 更新至 `2026-12-07`。
> * **2026-12-05**：**§P45 正式否決**——原規劃於 `isSensitiveRoutingKey` 內建元數據後綴／布林前綴白名單與 `strict` 回退規則（對應未合併分支 `fix/202611/263-routing-sensitive-key-whitelist`／PR #264），裁決不予採納：額外啟發式放行規則反增使用與除錯心智混淆，且各場景遮蔽需求高度 case-by-case；維持單一布林開關 `redactSensitiveData`（全遮／全不遮）最單純，個案微調交由使用者於 export 後自行處理。同步更新 Tier 4 表、§P45 標題與否決理由、`ispect` 對照表與優先序清單。
> * **2026-12-05**：同步 PR #268（Issue #267）——§P38 純 Dart 環境快照已合併落地：報告 Header 新增 Platform／System locales／Screen／Flutter image cache 四列，並擴大範圍加入內建 `DefaultDiagnosticInfoSource`（`device_info_plus`／`package_info_plus`，條件匯出、Web 回傳空值）自動填 App version／Device／OS。Tier 4 表、§P38 標題與優先序清單標為完成。檔名日期前綴由 `2026-11-18` 更新至 `2026-12-05`。
> * **2026-11-28**：**修訂 §Z1-16 與 §Z5「會彈出的 UI 一律走 route」**——裁決 `LayoutInspectOverlay` 開啟時返回鍵照常交給宿主（除錯工具不改寫宿主系統事件，並保留日後「邊監控邊操作」的空間），撤回原「route 化、返回鍵 pop 探測層」提案；§Z1-16 改為修正「宿主換頁後 `LayoutLevel` 快照過期、框線殘留」。§Z5 該條補上 FAB／`LayoutInspectOverlay` 屬「不搶返回鍵的常駐浮層」例外，消除與批評對方裸 `OverlayEntry` 的矛盾。
> * **2026-11-18**：同步 PR #252（Issue #251）——Inspect layout 結算點（點擊／拖曳放開）實際顯示像素取色已合併落地。新增 `sampleColorAt`（讓所有 `LayoutProbeShield` 停繪一幀後對 root `TransformLayer` 以 `toImageSync` 擷取 1×1 實體像素，偵測 `PlatformViewLayer`／`TextureLayer` 與非完全不透明像素時靜默回傳 `null`）與 `formatColor`（大寫 `#RRGGBB`），資訊卡新增色塊與 `color: #RRGGBB` 列，複製／分享匯出追加單行色碼；色碼存於 overlay state、不改 `LayoutLevel`（延續 `§P31` 與 `2026-10-31-layout-inspect-touch-loupe.md` 延後清單，未另編 §P 號）。檔名日期前綴由 `2026-11-15` 更新至 `2026-11-18`。
> * **2026-11-15**：同步 PR #249（Issue #248，v3.0.0）——opt-in `dart:io` `HttpClient` 流量擷取與圖片預覽已合併落地。`captureHttpClient`（預設關閉，Web 為 no-op）安裝時串接既有 `HttpOverrides.current` 而非取代，涵蓋 `Image.network`、`package:http` 與未掛 interceptor 的 Dio；圖片回應受 5 MB 單張 / 50 MB 總量預算限制並限制解碼尺寸；`NetworkEntry` 新增 `requestBodyLength` / `responseBodyLength` 顯示實際 payload 大小。第八部分「不碰 `HttpOverrides`」的事實描述改為「預設不碰」，既有否決論證保留為決策紀錄。檔名日期前綴由 `2026-11-11` 更新至 `2026-11-15`。
> * **2026-11-12**：同步 PR #245（Issue #244）——§P34 Dio `ResponseBody` 與原始 `Stream` 安全友善佔位已合併落地。於 `_stringifyData` 增設 `data is ResponseBody || data is Stream` 分支，統一輸出 `[stream]$kTruncatedMarker` 佔位符，守護 single-subscription stream 零讀取不排空，並透過截斷標記自動停用串流重送。
> * **2026-11-11**：同步 PR #243（Issue #242）——§P33 Dio `FormData` 多部分上傳摘要化與脫敏已合併落地。完成欄位與檔名脫敏遮蔽、空表單防禦、附加 `$kTruncatedMarker` 自動停用重送與 `NetworkDetailView` 橫幅/Tooltip 文案同步。檔名日期前綴由 `2026-11-04` 更新至 `2026-11-11`。
> * **2026-11-07**：**四度比對 zero_inspector_kit（v2.0.0..v2.1.0）勘誤與補登**——依 tag 重跑 v2.0.1 + v2.1.0 共 9 個 commit（`545386c`..`c1cc24b`，v2.1.0 於 2026-11-03 發布），逐項做兩輪對抗驗證。(1) **勘誤**：`a82bbc8`、`91213c8`、`545386c` 屬 v2.0.1，不是 v2.1.0；`a82bbc8` 的跳過判準是「與上一筆 27 欄位逐一相等」，不是「使用者無操作」，原記「背景任務攀升被靜默忽略」不成立；`1234e18` 解析器讀的鍵（`classes`／`new`／`old`）不在 vm_service 協定內（協定用的是 `members`／`bytesCurrent`／`instancesCurrent`），直方圖實際恆空；缺陷表三處位置欄也一併改正。(2) **補登上游缺陷 4 筆**：Zone `onError` 吞掉未捕捉錯誤、Zone 不受 `enable`／release 控制、`init` 的冪等守衛吞掉 opt-out 旗標、README 宣稱 release 會 tree-shake 但程式碼不符。(3) **反向自查新增 §Z1-14～17**：`openDashboard` 沒有重入防護、`attach` 防重入只看非 null、`LayoutInspectOverlay` 按返回鍵後殘留、`README.zh-TW.md` 是第 5 處版號卻不在 `version_test` 內；§Z3 補 §P42／§P44 規格；§Z4 新增 4 項（靜默 no-op 診斷、`debugPrint` 食譜、Non-intrusive 清單、`.gitattributes`）；§Z5 補 4 條知識；§Z6 新增 2 列（EOL normalizer、ohos 分支）。既有裁決與優先序不變。
> * **2026-11-07**：**第三方工具最新版本全面調研（39 套件）與五度比對 zero_inspector_kit（追蹤至 v2.3.0 / PR #123–#127）**——全面盤點本文件第六、八、九部分及全文所涉全部 39 個第三方開源套件之 pub.dev / GitHub 最新版本，並對本專案程式碼進行反向深層稽核。核心發現：(1) **主流生態演進印證本專案架構路線**：① **`alice` v2.0.0** 進行重大模組化拆分，將 `flutter_local_notifications` 自核心剝離為獨立 `alice_notification` 套件以解除強綁定，並新增 `showOverlayBubble` 內建浮球、攝入期脫敏 `AliceRedactionConfig` 與 `ext.alice.*` DevTools 擴充——其「剝離通知原生依賴」之演進直接印證本專案 §9.4 外圍原生依賴解耦路線圖；② **`ispect` v7.2.0** 演進為模組化 monorepo（`ispectify_dio`、`ispectify_ws`、`ispectify_db`），並在 v7.1.0 修正敏感鍵子字串比對誤殺 `is_authenticated` / `token_expired` 等布林與效期欄位的問題；③ **`talker` v5.2.0**（補齊 `DioException.badCertificate` / `connectionError` 與 Riverpod 3）、**`alice_lightweight` v3.11.0**（修復 iOS 26 / iPad 分享座標崩潰）、**`requests_inspector` v5.5.1**、**`chucker_flutter` v1.9.2**、**`logarte` v1.5.0**、**`logger` v2.8.0**、**`inappwebview_inspector` v0.2.0**、**`marionette_mcp` v0.7.0**、**`mcp_flutter` v3.2.0**、**`flutter_agent_lens` v1.8.2**、**`leak_tracker` v11.0.2** 均已更新對齊；④ **`flutter_local_notifications` v23.0.0 相依評估**：最新 v23.0.0 將環境下限大幅拉高至 Dart `>=3.12.0` / Flutter `>=3.44.0`，直衝本套件 `sdk: '>=3.10.0 <4.0.0'` 的向後相容承諾（Never break userspace），裁決 v2.x 維持 `^21.0.0`，並於 v3.0.0 依 §9.4 徹底移除原生依賴。(2) **五度比對 `zero_inspector_kit`（v2.1.0 → v2.3.0，PR #123–#127）**：對方在 v2.2.0（PR #124 / #125）暴露三大架構反模式——① 此前在 Release build 下竟無條件執行全局攔截器、SQLite 落盤與定時器，修補時卻引入 `bin/build_inspector.dart` CLI 以正則表達式硬改宿主 `pubspec.yaml`（寫入 `dependency_overrides` 並留 `.inspector.bak`，中斷建置即污染宿主專案）；② 全域 `HttpOverrides.global` 與宿主 SSL Pinning 發生三方搶奪，被迫加 `reinstallHttpOverrides()` 補丁且 `stop()` 會將宿主 `HttpOverrides.global` 抹除為 `null`；③ 多重匯出路徑（Session Archive / Bug Report）漏呼叫脫敏函式造成明文外洩。(3) **反向自查提煉 3 項新待辦（§P43 ~ §P45）**：① **§P43（源自 §Z1-12）診斷報告與 Agent Prompt 匯出管道單一真相對齊**（修復 `agent_prompt.dart:266-271` 漏對 `DatabaseEntry.data` 執行 `redactHeaders`、`diagnostic_report.dart:134-140` 漏輸出 `NavigatorEntry` 之 `queryParams`/`argParams`、以及 `_routeLabel` 手寫邏輯丟失 `widgetType` 三處漂移）；② **§P44（源自 §Z1-13）`.pubignore` 發版 Tarball 瘦身與本機產物洩漏防護**（修復 `.pubignore` 完全覆蓋 `.gitignore` 導致 `test/`、`example/test/`、`CLAUDE.md`、`best_practices.md`、`Makefile`、`Podfile.lock`、`GeneratedPluginRegistrant.*` / `generated_plugin_registrant.*` 被打入發版包且 `**/Pods/`、`local.properties`、`.serena/`、`.worktrees/` 失去防護之漏洞）；③ **§P45 路由參數敏感鍵遮蔽（`isSensitiveRoutingKey`）排除布林與效期元數據誤殺**（借鏡 `ispect` v7.1.0 並對齊 §D5，排除 `is_authenticated`、`has_password`、`token_expired`、`token_type`、`auth_mode` 等非機密狀態/效期欄位誤遮）。同時修正 §P33、§P34、§P35、§P40 四處過期檔案路徑。檔名日期前綴維持 `2026-11-04`（避免既有引用斷鏈）。
> * **2026-11-04**：**四度比對 zero_inspector_kit（追蹤至 v2.1.0 / PR #119–#122）**——深入審查 v2.0.1 ~ v2.1.0 共 8 個核心 commit（PR #119 ~ #122）。核心發現：(1) **架構定力四度獲得驗證**：① 對方在 v2.1.0 新增 `enablePrintZoneCapture`（預設 `true`）試圖讓宿主逃離全局 `runZonedGuarded` 的 `Zone mismatch` 泥淖，其單元測試（`print_zone_opt_out_test.dart:5-17`）甚至自承無法在 `flutter_test` 中測試 Zone 分支（會撞斷 binding 與框架 debug 不變式）——直接印證本專案自始採用 `FlutterError.onError` + `PlatformDispatcher.instance.onError`、**絕不包裹全局 `Zone` 亦不劫持 `debugPrint`** 的零侵入設計；② 對方在 v2.1.0 新增按需「類別分配直方圖（Class Allocation Histogram）」，透過手寫 JSON-RPC 呼叫 VM Service `getAllocationProfile`，不僅撞上 AF#1 與 AF-9（僅 debug/profile 有效，與官方 DevTools 重疊），更將 VM Service `ClassHeapStats` 的 **shallow bytes 誤標為 retained bytes（假精度）**，且未觸發 GC 即把分代 GC 的 New Space 餘量當成「記憶體增長警告」，甚至被自身的巨量 JSON 解碼分配嚴重污染；③ 對方在 v2.0.1 修復「宿主自帶 `navigatorKey` 時懸浮球永久消失並引發每幀無限 `addPostFrameCallback` 重試迴圈」以及「裸 `OverlayEntry` 面板遮擋 `showModalBottomSheet` 迫使重寫第 2 套裸浮層 `_ReplayEditorOverlay`」，再次印證本專案拒絕代構 `MaterialApp`（AF-10）並以標準 `PopupRoute`（`showGeneralDialog`）呈現面板的品味優勢；④ 對方為支援 OpenHarmony 被迫開立獨立 `ohos/v2.0.1` 分支與手動同步 Runbook，再度突顯本專案純 Dart 微核心與 §9.4 外圍插件解耦路線的價值。(2) **反向自查提煉借鏡優化（§Z1-11 / §P42）**：受對方 v2.0.1 `navigatorKey` 與 `Overlay` 掛載失敗案例啟發，反向實查本專案 `InspectorOverlayManager.attach`（`inspector_overlay_manager.dart:13-22`）與 `FlutterInspector.attach`（`flutter_inspector.dart:437-439`），揪出兩處邊界缺陷——未傳 `rootOverlay: true`（在巢狀 Navigator 下掛錯內層 Overlay），以及當宿主依 `README.md:121-128` 在建立 `MaterialApp` 的根 `State.initState` 呼叫 `attach(context: context)` 時，因 `context` 位於 `MaterialApp` 之上導致 `Overlay.maybeOf(context)` 回傳 `null` 而靜默掛載失敗！正式提煉為 **§P42（源自 §Z1-11）FAB Overlay 根層解析與 `navigatorKey.currentState?.overlay` 自動退回**（`context` 改為可選，零破壞向後相容）。同時勘誤 §Z6 原先誤記「對方已於 v2.0.0 移除 `runAppWithInspector`」之事實（實際移除的是死代碼 `runInspectorApp`）。完成度總覽版本標記同步對齊 `pubspec.yaml` 之 `v2.9.0`。檔名日期前綴維持 `2026-11-04`（已是今日）。
> * **2026-11-04**：**§P41 完成**——PR #239 合入 main（issue #238），ConsoleTab 所有 FilterChip 顯示事件計數徽章，於 `build` 以全量時間軸單次走訪投影計算，隨既有重建時機更新。檔名日期前綴維持 `2026-11-04`（已是今日）。
> * **2026-11-04**：**§P39 完成**——PR #237 合入 main（issue #236），Dio 攔截器三個回呼的觀測邏輯改為 `on Object catch` 防護、`handler.next` 為單一出口；序列化失敗時補完成 pending entry，不再滯留 Pending。檔名日期前綴由 `2026-10-31` 更新至 `2026-11-04`。
> * **2026-10-31**：**Flutter In-App 除錯工具開源生態全景調研完成（12 大工具族群）**——廣泛檢索 pub.dev 與 GitHub 上所有與 `zero_inspector_kit` 類似的 In-App 開發除錯套件（涵蓋 `talker_flutter`、`alice` 系列、`chucker_flutter`、`requests_inspector`、`flutter_ume`、`pluto_inspector` / `ispect`、`flutter_flipperkit`、`f_logs`、`cr_logger`、`logger`、`leak_tracker` 等 12 大工具族群），產出獨立全景報告（**未入庫**，重點收錄於第九部分）。確立 AF-1 ~ AF-10 十大反模式拒絕清單；正視外圍 `share_plus` 與通知套件現狀並訂立純 Dart 解耦路線圖；正式將 10 項高排查價值借鏡打磨提案（§P32 ~ §P41）納入待辦清單（含雙元件間距標尺、觸控放大鏡、純 Dart 環境快照、Dio 攔截器 Fail-Safe 防衛、呼叫堆疊智慧折疊、動態篩選計數徽章等）。檔名日期前綴維持 `2026-10-31`（已是今日）。
> * **2026-10-31**：**zero_inspector_kit 2.0.0 全模組（10 大子系統）深度對齊與新借鏡提煉**——全面盤點 Log、Network、Routes、Storage/Database、FPS/Performance、Memory/Leak、Alerts & Rules、Widgets、Floating Button、Persistence & Export 等全部現行模組。確立本專案在 Active Stack 路由推演、Tap-to-Inspect Layout（支援 Release）、100% 純 Dart 零原生依賴、統一時間軸、AI Agent Prompt 等方面的全面領先；同時提煉 3 項務實借鏡與優化：(1) **§Z1-9 Dio `FormData` (Multipart) 上傳摘要化**（消除 `Instance of 'FormData'`，提取欄位與檔案檔名大小）；(2) **§Z1-10 日誌 ANSI Escape 顏色碼濾除**（消除終端彩色日誌在 UI 與報告中的亂碼跳脫字元）；(3) **§Z4 `NetworkDetailView` 單區塊一鍵複製**（Response Body / Headers 獨立複製按鈕，消滅觸控長按選取長文字的痛點）。檔名日期前綴維持 `2026-10-31`（已是今日）。
> * **2026-10-31**：**三度比對 zero_inspector_kit（追蹤至 v2.0.0 / PR #117）**——深入審查 v2.0.0（46 檔案，+1128/-504 行）。對方發布 2.0.0 的主因是兩項破壞性變更（補齊 `RouteAction.remove` 與移除死代碼），並修復 20+ 項審查缺陷。核心發現：(1) **架構定力再度獲得強烈驗證**：對方在 v2.0.0 徹底刪除 iOS `dup2` 重定向與 Android logcat 原生代碼（官方承認未導出且帶不可逆全局副作用），徹底確立本專案堅持「100% 純 Dart」不可動搖的定力；對方落盤持久化爆發 `flush()` 在 `commit()` 前清空導致整批日誌靜默遺失、`dispose()` 與在途 `init()` 競態留下孤兒 Timer，陷入堆疊 5 次重試降級記憶體模式的泥淖，再度驗證 Anti-Feature #2（拒絕本機落盤）；(2) **本專案領先特性**：本專案自始即支援 `NavigatorAction.remove`、報告匯出依時間窗而非錯誤切片最舊、FAB 採直覺位移（54 行）杜絕了對方的 AnimationController 監聽器洩漏與小球抖動爭搶；(3) **借鏡改善提案**：自查查出 2 項可借鏡優化——**§Z1-7 熱路徑 RegExp 靜態編譯與常數化**（`log_formatters` 與 `network_formatters` 消除每行/每次即時編譯正則的開銷）與 **§Z1-8 Dio `ResponseBody` (Stream) 友善佔位**（明確標示 `[stream response (ResponseBody)]`，消除 `Instance of 'ResponseBody'` 且絕不排空業務 stream）。檔名日期前綴維持 `2026-10-31`（已是今日）。
> * **2026-10-31**：**§Z1-2 完成**——PR #225 合入 main（issue #224），匯出報告的 Database 區段不再因 host data 含非 JSON 型別而整份失敗：保留 `toJson()`、其餘退回 `toString()`，循環引用降級為 `(unserializable data)`。檔名日期前綴維持 `2026-10-31`（已是今日）。
> * **2026-10-31**：**§Z4 README「非 Dio 傳輸」食譜完成**——PR #229 合入 main（issue #228），README 新增 gRPC（`ClientInterceptor`）與 WebSocket 排查食譜及協定狀態碼／`NetworkOrigin` 陷阱說明，`lib/` 零改動。檔名日期前綴維持 `2026-10-31`（已是今日）。
> * **2026-10-31**：**§Z1-4 完成**——PR #227 合入 main（issue #226），`truncateBody` 截斷邊界落在 high surrogate 時退一個 code unit，不再產生孤立 surrogate。檔名日期前綴由 `2026-10-22` 更新至 `2026-10-31`。
> * **2026-10-22**：**二度比對 zero_inspector_kit（追蹤至 v1.17.0）**——深入審查 v1.16.0 ~ v1.17.0 之 10 個核心 commit（PR #115 / #116）。對方修復的 9 項嚴重缺陷強烈驗證了本專案的架構定力：全域 hook 只 chain 不 teardown（對方因還原順序錯誤永久癱瘓宿主 Sentry/Crashlytics）、100% 純 Dart（對方 iOS `dup2` 重定向未還原導致 64KB 管道緩衝區寫滿、全 App 阻塞卡死）、純 NavigatorObserver 注入（對方重構 MaterialApp 漏拷貝 6 個 SDK 屬性且撞斷 Navigator 2.0）、拒絕落盤（對方落盤回放陷入重複行泥淖）。比對中查出本專案 1 項既有缺陷：**§Z1-6 剪貼簿操作缺乏例外防守與降級回饋（5 檔案、10 處裸呼叫與 fallback 連鎖崩潰，含 table_rows 卡死 bottom sheet）**。檔名日期前綴由 `2026-10-20` 更新至 `2026-10-22`。
> * **2026-10-20**：**v2.8.0 發布**——PR #217 合入 main（issue #216），將 §P20、§P31、§Z1-1、§Z1-3、§Z1-5 與 §Z4 Replay 結果狀態碼打包為 v2.8.0，完成度總覽版本標記同步更新。檔名日期前綴維持 `2026-10-20`（已是今日）。
> * **2026-10-20**：**§P20 掉幀/凍結幀維度完成**——PR #207 合入 main（issue #206）。`capturePerformance` 開啟後，`totalSpan` ≥ `frozenFrameThreshold`（預設 700ms）的幀寫成 warning log 進既有 log 維度，連續凍結幀合併為一筆，排版邊界切換的自造停頓會被排除。與 §Z2 的差異：合併以「前幀 raster 結束到下一幀 vsync 間隔 ≤ 300ms」判定、公開 API 多出 `markSelfInducedReassemble()` 與 `log()` 的 `timestamp` 參數、example 只做 `onPressed` 忙等。詳見 §P20 實作現況。檔名日期前綴維持 `2026-10-20`（已是今日）。
> * **2026-10-20**：**§P31 點選元件查看尺寸與 constraints 完成**——PR #211 合入 main（issue #210）。Dashboard 新增所有 build mode 可用的 `Inspect layout` 按鈕，點選元件即顯示 size／constraints／位置並可切換父鏈、複製／分享。與原提案的差異：overlay 另立 `LayoutInspectOverlay` 而非擴充 `InspectorOverlayManager`、以 `LayoutProbeShield` 讓 kit 自身對探測透明、點擊當下即快照、命中不到 `RenderBox` 時不顯示卡片。詳見 §P31 實作現況。檔名日期前綴維持 `2026-10-20`（已是今日）。
> * **2026-10-16**：**新增 §P31 點選元件查看尺寸與 constraints**——由第八部分比對 zero_inspector_kit 的 Widget 檢查器衍生，只取「實際尺寸 + constraints」改成點選查詢形狀，不重做整棵樹（故不撞 AF#8）。使用者同日裁決：支援 release build、需要父鏈切換、需要複製／分享。已親查 SDK：`debugCreator` 僅在 `assert` 內設定，release 下 widget 名稱改由 element 反查取得。狀態為提案、未排程。
> * **2026-10-16**：**三項裁決落地**——(1) **§P20／AF#1**：採凍結級門檻 700ms（對齊 Android vitals frozen frame），debug 下也啟用，以 `totalSpan` 判定、寫成 warning log；AF#1 部分撤銷（僅解禁凍結幀離散事件，profiler／即時儀表照舊否決），理由是 2026-08-14 覆核的「debug-only」前提與 README 建議 release 內嵌矛盾。**排程前須通過實機 debug 實測閘門**（冷啟動、每條路由第一次進入、hot reload 下是否常態出現 ≥ 700ms 幀），未過則重新裁決——同日 Android 實機實測 0／307 幀 ≥ 700ms、最慢 424ms，**閘門通過，§P20 可排程**。(2) **§D5**：重新檢視後維持不排程。(3) **AF#3**：刪除「HAR 匯出可選保留」保留句（HAR 1.2 timings 必填）。第八部分 §Z2 判定式隨之由「任一相超標」改為 `totalSpan`。
> * **2026-10-16**：**新增第八部分：zero_inspector_kit 比對**——逐檔深讀 [zero_inspector_kit](https://github.com/zero-labsco/zero_inspector_kit) v1.15.0（重點為記憶體監控與 FPS 監控），87 個候選逐項對抗驗證後，本部分只記錄**不需裁決**的待修正與調整：5 項既有缺陷（含 §P21 在 Android 切背景即誤報）、§P20 量測定義勘誤、§P1/§P18/§P9 規格補充、3 項新提案與記憶體知識補記。結論：對方的記憶體與 FPS 監控皆為「常駐輪詢 + 即時儀表 + 原生 plugin」，無可直接搬移者；它也未解決 debug 誤報（自身註解承認）。比對途中發現 AF#1 的「debug-only」前提與 README 建議 release 內嵌矛盾，以及 §D5、AF#3 的前提問題——這三項需使用者裁決，**本次未改動 AF#1 / §P20 / §D5 / AF#3 的任何結論**。檔名日期前綴維持 `2026-10-14`（改名會使 workflow brainstorm 與 `docs/features/` 下既有引用再度斷鏈）。
> * **2026-10-14**：**v2.7.0 發布**——PR #201 合入 main（issue #200），將 §P28、§P29、§P30 打包為 v2.7.0，完成度總覽版本標記同步更新。檔名日期前綴維持 `2026-10-14`（已是今日）。
> * **2026-10-14**：**§P30 路由參數擷取與深層連結追蹤完成**——PR #199 合入 main（issue #198）。`NavigatorEntry` 新增 `queryParams` / `argParams` 兩欄分開記錄 URL query 與 arguments 參數，Navigator tab 以 `Params:` / `Args:` 分行顯示，Console 導航列改顯示 `routeLabel` 並可點開 `NavigatorDetailView`。與原提案的差異：單一 `routingParams` 拆成兩欄、標記改為 `<complex>`、保留 `arguments` 欄位（提案稱其已移除，實查不成立），並連帶修正 redact 下 Active Stack 的層級比對。詳見 §P30 實作現況。檔名日期前綴維持 `2026-10-14`（已是今日）。
> * **2026-10-14**：**§P29 RenderFlex 錯誤視覺化解析完成**——PR #197 合入 main（issue #196）。溢出像素與方向寫入 `LogEntry.data`，ConsoleTab 顯示 badge、LogDetailView 顯示 Overflow Context。與原提案的差異：data key 改為 camelCase、像素值支援科學記號，並額外解析 error-causing widget 與原始碼位置（對所有 FlutterError 生效）。詳見 §P29 實作現況。檔名日期前綴由 `2026-10-13` 更新至 `2026-10-14`。
> * **2026-10-13**：**§P28 視覺化排版邊界切換完成**——PR #195 合入 main（issue #194）。Dashboard AppBar 新增僅 `kDebugMode` 顯示的排版邊界切換按鈕。與原提案有三處差異：只切 `debugPaintSizeEnabled`（不含 baselines）、用圖示按鈕而非 Switch、Profile 模式不顯示。詳見 §P28 實作現況。檔名日期前綴由 `2026-10-09` 更新至 `2026-10-13`。
> * **2026-10-09**：**新增三項輕量級排查新提案（§P28、§P29、§P30）**——基於 Linus Torvalds 哲學提出「視覺化排版邊界切換」、「RenderFlex 錯誤視覺化解析」及「路由參數擷取」三項高價值功能。著重於零新模型、復用既有基建，為 Timeline 帶來全新上下文維度。檔名日期前綴由 `2026-10-05` 更新至 `2026-10-09`。
> * **2026-10-05**：**§P16 生態日誌適配器完成**——PR #191 合入 main（issue #190）。交付形態為 example 端 bridge 加 README 食譜，`lib/` 與根 `pubspec.yaml` 零改動。與原提案三處差異：**(1) logger 改用 `Logger.addOutputListener`**，不用 `LogOutput` 子類別；**(2) 草稿有三處無法編譯或會掉資料**（`StackTrace` 傳給 `String?`、null `message` 傳給 `String`、talker `LogLevel` 撞名），已修正；**(3) talker 的 log level 擋不住 observer**，README 改建議 `TalkerFilter`。Tier 4 活躍待辦剩 §P18 / §D4 / §P9。檔名日期前綴由 `2026-09-19` 更新至 `2026-10-05`。
> * **2026-09-19**：**§P17 原生折疊式 JSON 樹狀檢視器完成**——PR #169 合入 main（issue #168）。落地與原提案有五處差異：**(1) 語法色彩高亮不做**（提案的 Key 紫／String 綠／Number 橘等），文字一律主題預設前景色，結構感由縮排與展開/折疊 affordance 承載，搜尋命中高亮為唯一例外——這是刻意裁決，非遺漏。**(2) 原文稱兩個 detail view 痛點相同，實查不成立**：Network 側是 JSON 字串需 decode，Log 側 `LogEntry.data` 已是 `Map` 不需 decode（`KeyValueTable` 的 `toString()` 才是它不可讀的根因）；故元件只收已解析資料，decode 與失敗 fallback 留在呼叫端。**(3) `ListView.builder` 未採用**——兩個 detail view 都把本元件放進自己的 `ListView`，子項拿到無界高度，`shrinkWrap` 會量完每一列使 lazy build 失效；改為攤進 `Column` 由外層滾動，另以 `_kMaxRows = 300` 硬上限收尾。**預設折疊只擋得住深樹，擋不住寬樹**（2000 元素陣列全在 depth 1），這點是 PR review 才發現的。**(4) 節點 `id` 與顯示 `path` 分離**：`id` 為走訪序號鏈、與 key 內容無關，否則 map key 含 `.` 時 `{'a.b':{'c':1}}` 與 `{'a':{'b':{'c':1}}}` 會撞展開狀態的 key。**(5) 另加 raw JSON 切換**（提案未含）——改成樹之後失去 `SelectableText` 拖選任意片段的能力，故補 `Show raw` / `Show tree`；raw 以 `toEncodable` 回退 `toString()` 處理非 JSON 型別，並 catch `JsonCyclicError`（該例外在 encoder 偵測到環時直接拋出，不走 `toEncodable`）。防禦：深度上限 32、循環引用以 `identical()` 偵測且離開節點即 pop（避免 DAG 誤報）。零新增相依，642 tests 綠、analyze 零新增。Tier 4 活躍待辦剩 5 項（§P4 / §P16 / §P18 / §D4 / §P9）。檔名日期前綴由 `2026-09-12` 更新至 `2026-09-19`。
> * **2026-09-16**：**新增 §P27 Agent 分析橋接（Agent Analysis Bridge）— 設計中、未排程**——延伸 §P26，補上它沒覆蓋的兩個場景：**A. QA 在裝置上當下看到判斷**、**B. 開發者事後讓 agent 去問那台機器**。調研確認 GitHub 生態的 Flutter AI 除錯工具（marionette_mcp / mcp_flutter / flutter_agent_lens / 官方 Dart MCP）**全數依賴 Dart VM Service**，要求「開發機 + debug build + 連線」，而本套件的場景恰好相反（QA 的手機、release-ish build、開發者不在現場）——**MCP 對本套件是形狀不對，不是還沒做**。定案形狀為**雙向橋接**：kit 開三個具名查詢供 host 包成 tool schema 給 LLM，host 再把分析結論注入回 kit 顯示；方向由內而外，kit 不監聽任何連線，同時解掉開 port 資安、協定綁定、套件純淨性三個問題。三條釘死的邊界：**API key 一律 host 持有**（kit 內建網路呼叫等於替所有下游 App 決定資料能否外流）、**分析結果走獨立 tab 不進 timeline**（推測不得混入事實流）、**引用關係須來自實際 tool call 回傳值**而非 LLM 自述。三個實質問題已裁決：**懸空引用是假問題**（kit 無永久儲存 → 存活綁引用、讀取時過濾，**`RingBuffer` 零修改**，加 `onEvict` 會撞不變式 #1）、**注入介面純 append**（不可更新撤回 → 不需自身 id，但時間戳成必要；只開批次因 worst case 是一次回應多條結論）、**id 為全域遞增計數器 + 來源前綴**（**嚴禁位置相關方案**——索引重用會造成靜默的錯誤引用，比懸空更糟）。裁決後的意外收穫：**零核心修改**，唯一動到既有程式碼處是四個 model 各加 `final String id`（排除於 `==`/`hashCode`，沿用 `sourceDio` 先例）。**❌ 明確否決** MCP server、Android AppFunctions（Kotlin KSP + Android 16+ + private preview allowlist）、嵌入 on-device model（FunctionGemma 270M 即 284 MB，且模型在裝置上但 codebase 不在 → 產出有自信的錯誤原因，違反 kit 自訂的誠實邊界）。三項機械決定同日一併裁決完畢：**查詢回傳 JSON-safe Map 且不做分頁**（游標會撞上 evict，正確處理需快照而快照撞不變式 #2——與 §6.1 同源的約束在不同題目給出同樣答案；`limit` 截斷須揭露，這也正是回傳 Map 而非 List 的必然結果）、**分析 tab 全部重用既有元件**（`_oneLiner()` 需改公開、`pushInspectorRoute` 沿用 §D6 成果；🔴 tab 隱藏判準是「從未注入過」而非「目前無可顯示」，否則 tab 會在引用陸續 evict 後憑空消失）、**通知由 kit 於 `addAnalyses()` 自動發**（opt-in、自有 `AlertThrottler`、一批一則、點擊跳分析 tab——實查確認既有機制已完全支援，`onTap` closure 在建構時就綁好目標 tab，丟棄 payload 非缺陷）。**⚠️ 動工前先決條件**：新增 `NetworkNotifier.analysis()` 確實觸及條件匯出雙面（不變式 #4）而 `flutter test` 抓不到簽章漂移，須備妥最小 Web build harness。完整設計見 `docs/features/2026-09-15-agent-analysis-bridge.md`（**六題全清、無未決項，但尚未排程動工**）。檔名日期前綴維持 `2026-09-12`（§P27 尚未動工，非實質功能變更）。
> * **2026-09-08**：**§P21 附加 ImageCache 水位案（Issue #158）實作完成後整案撤回**——原想在 memory pressure 那筆 warning 尾巴附上 `imageCache 98.2 MB/100.0 MB (212 imgs)`，賣點是「水位只有 3 MB 就能排除圖片方向」的否證能力。實作完成、584 測試全綠、analyze 零新增，但 code review 階段以 spy observer 實測發現 **`PaintingBinding.handleMemoryPressure()`（`painting/binding.dart:160`）在通知 observer 之前就 `imageCache.clear()`**，`didHaveMemoryPressure()` 內讀到的分子與張數**恆為 0**（`BEFORE: size=256 count=1` → `INSIDE observer: size=0 count=0`）。功能因此永遠輸出 `imageCache 0 B/...`，賣點反轉為**假否證**（會讓排查者排除正確方向），踩到 Anti-Feature #3「假精度比沒有資訊更糟」的判準，故 branch 重置、零程式碼留下。已查證 3.41.9 與 3.44.1 該兩段程式碼逐字相同（涵蓋整個支援範圍）、真實 OS 事件同路徑、`liveImageCount` 亦為 0。該需求改由**新增的 §P25 ImageCache 水位計**承接（主動查看時讀取，不綁 OS 事件）。同時新增「2026-09-08 記憶體觀測選項全面評估」表（RSS+Swap / LMK / bitmap 對齊 / 兩種水位讀法共五項逐一判定）與 §P21 的 `onTrimMemory` deprecation 風險註記。**本案的方法論教訓已寫入 §P21 撤回紀錄：查證「API 存在且可讀」不等於查證「在我要讀的那個時點，讀到的值有意義」。** 檔名日期前綴由 `2026-09-01` 更新至 `2026-09-08`。
> * **2026-09-04**：**官方 `dart-lang/leak_tracker` 深度評估與架構裁決**——針對官方記憶體洩漏分析套件深入研究其運作機制（Flutter `MemoryAllocations`、`Finalizer`、`WeakReference`、`reachabilityBarrier`、`vm_service`）、執行時期代價（`forceGC` 之激進記憶體分配造成的嚴重 Jank、定時輪詢與堆疊捕獲開銷）及跨平台限制（Web/WASM 下 Retaining Path 為 null、無法建立 VM Service WebSocket、`reachabilityBarrier` 不可用）。從 Linus 模式五層分解進行裁決，確立「堅決拒絕 Direct In-App 內建整合」的鐵律，更新第 2 節矩陣評分，增補第 3 節「核心決策三：拒絕 In-App 記憶體洩漏追蹤」，並提供純記錄導向之可選適配（Adapter/Recipe）規範。
> * **2026-09-04**：**§P21 記憶體壓力事件完成**——PR #155 合入 main（issue #154）。落地形式與原提案的差異只有一處：原本「二擇一待定」的旗標選擇**已裁決併入既有 `captureLifecycleEvents`**，不新增 `captureMemoryPressure`——兩者是同一個 observer 上的 callback、共用同一組 attach/detach，拆兩個旗標只是多一個特殊情況。其餘照提案落地：`LifecycleHandler` 多覆寫一個 `didHaveMemoryPressure()`，記為 `LogLevel.warning`（非 info——這是 OOM/LMK 前導信號，必須能被既有 warning/error 過濾撈起來，不能沉在資訊流裡），沿用既有 `topPageLabel` 後綴，零新增 Entry/Inspector/RingBuffer、零新相依。callback 內以 try-catch 包住：本套件 SDK 下限（Flutter >=3.10.0）的 `handleMemoryPressure()` 逐一走訪 observer 且**無** per-observer try-catch（per-observer 保護是 3.44.0 才加入），逸出的例外會中斷廣播、波及排在後面的每個 observer。`example/` 另補一顆 `Simulate Memory Pressure` 按鈕（走 `WidgetsBinding.instance.handleMemoryPressure()`，與 OS 真實回報同一條 observer 廣播路徑）。檔名日期前綴由 `2026-09-01` 更新至 `2026-09-04`。
> * **2026-08-28**：**新增第六部分：開源除錯與日誌生態套件全面評估與整合策略**——針對社群主流除錯與日誌套件（涵蓋 talker_flutter, logger, alice/chucker_flutter, flutter_mxlogger, logging, logarte, stack_trace, flutter_ume, catcher 等 20+ 套件）進行 4 大維度深度評估（架構相容性、輕量與效能、UI/UX 視覺呈現、社群活力與穩定度）。以 Linus 模式核心判斷「拒絕重型黑盒全家桶替換核心、嚴守 Anti-Features（拒絕本機落盤與強依賴注入）」，並提出 4 項高 ROI、零新相依的務實整合提案（§P16 生態適配器 LogOutput/TalkerObserver、§P17 原生折疊 JSON 樹狀檢視器、§P18 輕量網路效能統計條、§P19 StackTrace 非同步鏈正規化）。
> * **2026-08-22**：**§P15 鍵值儲存檢視器完成**——PR #137 合入 main（issue #136）。落地形式與原提案有一處關鍵差異：**實作為獨立 Storage tab，非併入 Database Tab**（理由：區分儲存引擎本身是 RD 需要的排查訊號）。該改動連帶消滅了「兩類 source 共存於同一 dropdown」的型別難題——`database_tab.dart` 最終一行未改。稽核 log 的值預設遮蔽（會經 `buildLogPlainText` 進剪貼簿與分享，而 KV source 可能是 secure storage）。Tier 4 剩 3 項（§P4 / §D4 / §P9）。檔名日期前綴由 `2026-08-14` 更新至 `2026-08-22`。
> * **2026-08-14**：**新增 §P15 鍵值儲存檢視器（Key-Value / SharedPreferences Browser）**——針對 QA 與開發者排查 Token 過期、快取污染與 Feature Flag 異常痛點，提出基於 `KeyValueBrowserSource` 的 host-injection 介面與 Database Tab 整合方案（支援搜尋、即時編輯、刪除與清空操作，零新相依且寫入操作自動記 log 追蹤）。排入 Tier 4（最高排查價值項）。
> * **2026-07-27**：**§D6 實查已完成**——經 codebase 比對，`pushInspectorRoute` 與 `kInspectorRoutePrefix` 皆已落實，此既有缺陷已修復。
> * **2026-07-26**：**新增 §D6 Inspector 自身頁面污染 NavigatorTab（既有缺陷）**——實測確認（probe test）dashboard 內 push 的 detail view 會被記進使用者的 Navigator 軌跡。根因是三段鏈：`dashboard_modal.dart` 的 `showGeneralDialog` 未指定 `useRootNavigator`（預設 `true`）→ dashboard 掛在**宿主 app 的 root Navigator**（正是掛載 observer 的那一個）→ 而 4 處 detail view 的 `MaterialPageRoute` **完全沒帶 `RouteSettings.name`**，`_isInspectorRoute()` 的字串等值比對一律放行。污染量與排查強度**成正比**（越反覆開關 detail view 越髒），故排入 **Tier 2** 而非打磨層——它侵蝕的是 NavigatorTab 既有功能的資料可信度。**已定案採方案 B**（dashboard 內部統一走 `pushInspectorRoute` helper，`_isInspectorRoute` 只認單一來源），不採方案 A（逐一補 route name）——A 把正確性押在「新增頁面時記得補」的人為自律上，B 才消滅特殊情況。**已實作**。
> * **2026-07-25**：**§P7 Error 高亮強化完成**——PR #101 合入 main（merge `3ecdf51`），ConsoleTab 的 error log 與失敗網路請求加淡紅底（`ListTile.tileColor`，alpha 0.08）。**只染 error 不染 warning**（warning 密集時整片泛黃反而稀釋「跳出來」的效果），warning 維持橘字並有測試鎖住。真正的 diff 主體是**收斂「網路請求是否失敗」的三份重複判定**——動工才發現該判定在 `network_tab` / `diagnostic_report` / `network_utils` 各手寫一份且已漂移（各漏一種失敗類型），統一為 `NetworkEntry.isFailed`，並一併修掉「只帶 `errorType` 的傳輸失敗不產生 Error Summary 群組卡片」這個靜默的既有 bug。Tier 2 下一步為 §P11→§P1（綁定排程）。
> * **2026-07-25**：**§P13 App 生命週期標記完成**——PR #100 合入 main（merge `c616482`），新增 `LifecycleHandler` + `captureLifecycleEvents`（default off）把前景/背景切換轉成 `LogLevel.info` log，並在 message 尾巴附加當前 top-most page（型態 + path，解 home/back 洗頻）。`detach()` 一併 teardown observer（不沿用 error hooks 的不 teardown 慣例）。Tier 1 清空，下一步進 Tier 2（§P7 或 §P11→§P1）。
> * **2026-07-24**：**實作路徑重排為「鏈推斷優先」**——原 Phase Plan 以「先滅紅燈」把 §D1 ConsoleTab 搜尋/過濾排最高優先，重新檢視後判定該紅燈紅在「功能對稱性」而非「排查能力」：過濾是**點查詢**（已知道要找什麼），排查要的是**鏈推斷**（不知道要找什麼），且過濾會**切斷因果鏈**。新排序原則為「往時間軸加資訊 → 標記已有資訊 → 檢索 → 打磨」，§P13 升為第一順位，§D1 降至 Tier 3 並與 §P5 合併，§P14 降級不單獨排程，**§P2 錯誤上下文快照整項否決**（快照的事件本就在 timeline 上、推導堆疊會失準卻被當事實、預先挑維度違背「錯誤常是綜合因素」——與 §D3 同病）。同時修正三處與 codebase 不符的估計（`InspectorSearchBar` 實為私有 `_SearchBar`、`entriesAtLevel()` 接不上混合流、`NavigatorStackResolver.currentStack` 不存在）。詳見文末「下一步實作路徑」。
> * **2026-07-24**：**新增第五部分：第二輪腦力激盪——開源除錯生態手法 + 效能訊號 + 既有缺陷**——基於 v1.7.0 codebase 二次查核（含 `RingBuffer`/`AlertThrottler`/redaction pipeline/生命週期 hook 的實際可重用性驗證），提出 P10–P15 共 6 項，並記錄一項殘留 redaction 缺陷 §D5（**§D5 已於同日決定不排程**——debug 工具應以資訊完整為先，遮罩反成排查絆腳石，既有 redaction 實作保留原樣不動）。核心結論：多數「開源工具常見手法」在本專案已有地基（breadcrumb＝`mergedTimeline`、alert throttle＝`AlertThrottler`），真正的新地基需求集中在「生命週期/連線狀態」這類本專案從缺的 hook 類別。
> * **2026-07-24**：**#1 去重機制修復完成**——PR #96 合入 main（merge `5d2b37d`），`UncaughtErrorHandler` 改以 object-identity（`identical` 比對上一筆 `FlutterErrorDetails`）去重，消滅同一 build 崩潰在 Console 的重複記錄，§D2 由待辦轉為已完成。
> * **2026-07-24**：**補記網路系統通知**——文件此前漏列的既有「網路系統通知」基建（`showNetworkNotification` opt-in，自 v0.1.0，`flutter_local_notifications` 已在相依）已補進完成度總覽與 §P1，修正「通知類未實作」的誤判。
> * **2026-07-23**：**新增第四部分：功能缺口深度分析與新功能提案**——對照 v1.7.0 codebase 盤點全部 10 項原始功能的實際缺口，並提出 9 項新功能提案 P1–P9，聚焦「快速排查 / 輔助定位錯誤」；更新完成度總覽與實作路徑為四階段 Phase Plan。
> * **2026-07-18**：新增 #10 WebView Inline Debugging 提案並完成。

> 「好代碼沒有特殊情況。」 —— Linus Torvalds
>
> 這份報告**只聚焦一件事**：當 app 出錯時，`flutter_inspector_kit` 能不能讓開發者/QA 用最少的步驟「看見錯誤、關聯原因、帶走證據」。
> 我們不重彈上一份 [`brainstorm/2026-06-18-feature_brainstorming.md`](../../brainstorm/2026-06-18-feature_brainstorming.md) 的泛用優化清單，而是用排查（troubleshooting）這把尺，重新審視每個缺口。凡是偏離「排查」核心、或為了理論完美而增加複雜度的，一律砍掉。

---

## 📊 完成度總覽（截至 2026-11-04 · v2.9.0）

> 以下狀態依實際 codebase 與 git history 核對標注。✅ 完成 ｜ 🟡 部分完成 ｜ ⬜ 未實作。
>
> **📝 更新（2026-12-26）**：本節表格停在 v2.9.0，目前版本為 v3.1.0，後續狀態以 Tier 表與更新紀錄為準。
> 進行中的主線為第十部分：§P47 FPS、§P48 記憶體、§P49 深色主題、§P50 接回因果鏈、§P51 Dart heap。
>
> **📝 更新（2026-09-12）**：新增 **§P26 Agent 交接提示（Agent Handoff Prompt）**（Issue #160 / PR #161，已完成）。
> 兩個 detail view 的分享選單各多一個「Copy prompt for AI agent」，把單筆事件連同
> 「同一路由上稍早發生的事」組成可直接貼給 coding agent 的 Markdown。連帶把
> `activeRoute` 錨點從原本只有 `log()` 一處，補齊到 network 與 database 兩維度
> （`NetworkEntry.activeRoute` 於送出時捕捉、完成時不覆寫；`DatabaseEntry.activeRoute`
> 於寫入時記錄），並把路由標籤格式收斂為 `NavigatorEntry.routeLabel` 單一來源。
> **這連帶影響 §P22 的裁決依據**——該節「`activeRoute` 錨點既有 `log()` 已自動帶」
> 的敘述仍然成立，但行號已由 `:380` 位移至 `:397`，且錨點覆蓋面已擴大（見該節備註）。
>
> **📝 更新（2026-09-06）**：新增 **§P24 Crash 系統通知**（Issue #156，已完成），
> 並連帶讓 **§P11 NetworkNotifier 重構**落地——§P11 原記「應與 §P1 綁定排程」，
> 但 §P24 成為它先一步的消費者，該綁定關係已解除且前提已就緒。
>
> **📝 實查校正 (2026-08-06 · 2026-09-12 追蹤更新)**：對照 codebase 逐項核對 Tier 4，修正兩處與實況不符的記載——
> * **§P8 慢請求標記**：文件原標 🆕 待辦，**實為已完成**（PR #111 / Issue #110）。
>   `slowRequestThreshold` 已參數化（預設 2s、拒絕負值），NetworkTab 與 ConsoleTab
>   混合時間軸兩處皆有 `🐢 SLOW` 標記。Tier 4 因此由 5 項降為 4 項。
> * **§P4 快速複製 Diagnostic Snippet**：**已完成**（commit `eef782b` / Issue #160 · 2026-09-12）。
>   實作形式由原構想的「一鍵 cURL + error payload」升級為 `_ShareAction.agentPrompt`（Agent Handoff Prompt），
>   除了 error payload 外，更納入了同路由歷史與環境狀態，精準對位原需求且已完全整合於 detail view 選單。
>
> **📝 版本更新與確認 (v1.8.0 - 2026-07-27)**：
> * **新功能與缺陷修復 (Tier 1 & 2)**：
>   * **§D6 (Inspector 自身頁面污染 NavigatorTab)**：查核確認已實作 (`pushInspectorRoute` 方案)。
>   * **§P7 (Error 高亮強化)**：於 PR #101 完成。
>   * **§P13 (App 生命週期標記)**：於 PR #100 完成。
>   * **§D2 / #1 (去重機制修復)**：於 PR #96 完成（object-identity 去重）。
> * 以上項目皆為 v1.8.0 週期內完成的核心排查功能。
> 
> **📝 歷史盤點 (v1.7.0 - 2026-07-23 缺口分析)**：
> * **#1 去重機制**：確認實質未實作（`FlutterError.onError` 與 `ErrorWidget.builder` 各自觸發，同一崩潰記錄兩次，後於 PR #96 修復）。
> * **#5 ConsoleTab 排查化**：搜尋欄未接入 UI、`entriesAtLevel()` 零呼叫、errors-only 邏輯未暴露。（原記「`InspectorSearchBar` 元件存在但未接入」，2026-07-24 實查更正：**查無此符號**，`network_tab.dart` 內是私有的 `_SearchBar`，不可直接重用。）
> * **#2 做法 A（±5s 側欄）**：完全無程式碼。
> * **新增提案**：新增第四部分，提出 9 項新功能提案。
> 
> **📝 早期里程碑**：
> * **v1.5.0**：發現 **#3 一鍵診斷報告** 已完成（`buildDiagnosticReport` 及 `ExportReportSheet`）。**#9 診斷報告 Timeline 重設計** 於 PR #87 完成。**#10 WebView Inline Debugging** 於 PR #91 完成。
> * **v1.3.0**：完成 **#4 Dio 結構化錯誤捕捉**，並確認 **#7 錯誤聚合摘要** 已實作。
> * **v1.1.0**：Console 重構為混合時間軸（PR #40/#42），**#2 升級為 🟡**。PR #51 完成 **#8 當前路由堆疊可視化**。

| # | 功能 | 狀態 | 備註 |
|---|------|:---:|------|
| **#9** | **診斷報告 Timeline 重設計** | **✅** | PR #87：`## Logs` → 按 `timestamp` 降序交錯四層的 `## Timeline` 混合串流；新增 `buildLogOneLiner`/`buildNetworkOneLiner` 單行 formatter，`errorsOnly` 升級為過濾整條 stream，`## Network`/`## Navigation`/`## Database` detail section 不動 |
| #1 | 全局未捕捉例外捕捉 | ✅ | PR #30：`captureUncaughtErrors`(default off) + 三掛點 chain。**去重已補（PR #96）**：`FlutterError.onError` 與 `ErrorWidget.builder` 對同一 build 崩潰收到同一 `FlutterErrorDetails`，`_logFlutterError` 以 object-identity（`identical`）去重，Console 只記錄一次（見第四部分 §D2） |
| #6 | 網路請求重放 | ✅ | PR #36 / v1.0.0 已完成：支援 per-Dio 原樣重送、`isReplay` 標記、狀態回饋與防連點保護 |
| #8 | 當前路由堆疊可視化 | ✅ | PR #51（Issue #50）：新增 `NavigatorStackResolver` 純 Dart 重播器，`NavigatorTab` 以 `ChoiceChip` 切換「當前堆疊」（垂直卡片）與「事件歷史」 |
| #2 | 跨 Inspector 時序關聯 | 🟡 | **v1.1.0 大幅推進**：ConsoleTab 已改用 `mergedTimeline`（四 buffer 按 `timestamp` 歸併排序），即文件「做法 B：Timeline 視圖」的本體已成；**缺** 做法 A（detail view 的 ±5s 同時段側欄，完全無程式碼） |
| #4 | Dio 結構化錯誤捕捉 | ✅ | v1.3.0：`NetworkEntry.errorType`(`DioExceptionType`)/`errorStackTrace` 欄位、`response==null` 傳輸層失敗 vs `!=null` server 錯誤的分類判斷、`NetworkDetailView` 的 Exception Details section、純文字匯出皆已落地 |
| #5 | ConsoleTab 排查化 | ✅ | `LogDetailView`(stackTrace/data/分享) 完成；搜尋欄 / LogLevel FilterChip / `⚡ Errors only` 快捷已於 **PR #128（2026-08-14）** 補齊，並附「點擊過濾結果 → 清過濾 + 捲回該筆」（§D1 與 §P5 合併落地）。過濾邏輯為新寫的 `console_utils.dart`（`ConsoleFilter` + `applyConsoleFilter()`），吃四源混合流；`entriesAtLevel()` 因回傳型別接不上而**未採用**，UI 過濾仍零呼叫（見第四部分 §D1） |
| #3 | 一鍵診斷報告 | ✅ | 已實作：提供 `buildDiagnosticReport` 產生 Markdown 報告，並在 Dashboard 實作 `ExportReportSheet` 匯出 |
| #7 | 錯誤聚合摘要 | ✅ | v1.3.0 已實作：新增 NetworkErrorGroup 聚合模型與 _ErrorSummaryBanner / _ErrorGroupCard UI 元件 |
| #10 | WebView Inline Debugging（觀測層） | ✅ | PR #91：JS payload + host-injection bridge，把 WebView 的 console/error/fetch 映射為既有 `LogEntry`/`NetworkEntry` 入列 Timeline——零新相依、零 schema 變更（見第三部分） |

**Anti-features**（Profiler〔FPS 與記憶體用量已於 2026-12-26 解禁，見第十部分〕/ 落盤 crash history / HAR timing / API mocking / WebView B 級除錯器 / 第五 source enum）— ✅ 正確地皆未實作，守住「不走向微核心」。

> **⚠️ 文件此前漏列的既有基建（2026-07-24 補記）**
> 對照實際 codebase 發現，系統通知的相關基建**早已存在**：
> 
> * **既有相依**：`flutter_local_notifications: ^22.0.0` 已存在於 `pubspec.yaml`。
> * **核心功能（自 v0.1.0 首發）**：已具備 opt-in 的系統通知功能。
>   * **入口**：`FlutterInspector(showNetworkNotification: false)`（預設為關閉）。
>   * **實作**：`NetworkNotifier`（分為 `_io` / `_web` 平台分支）搭配 `AlertThrottler`（2 秒節流窗）。
> * **實際行為**：
>   * 發送一則**持續更新的單一系統通知**，摘要顯示「最新一筆網路呼叫 + 總數」。
>   * 點擊通知可直接打開 Network tab。
>   * 具備安全降級機制：初始化或權限失敗時轉為 no-op；Web build 實作 no-op stub 以保證 WASM 相容。
> 
> **更正結論**：
> 此前的缺口分析（含 anti-feature 判斷與 §P1）未盤點到此區塊，導致「通知類＝未實作／需引入新相依」的誤判。實際上，**相依與節流器都已就位**，任何後續的「錯誤告警」提案皆屬於既有基建的**擴充**，而非從零新建。

**進度結論（v1.8.0，含 2026-07-27 更新）**：原始 10 項裡 9 項完全完成（#1、#3、#4、#6、#7、#8、#9、#10，以及 v1.1.0 實質完成的 #2 時序軸主體；#1 去重缺陷已由 PR #96 修復），**1 項半成品**（#5 console 搜尋/過濾）。第四部分提出的 9 項新提案中，§P7、§P13 與既有缺陷 §D6 皆已於 v1.8.0 完成。

---

## 🐧 三個鐵律問題

> 本節為初始設計階段的核心分析，保留作為決策紀錄。

1. **這是真實問題，還是腦補？**
   - 真實。掃描現有 codebase 後確認：**inspector 目前完全看不到「它沒被手動餵進來」的錯誤**——沒有任何全局例外捕捉，沒有 widget build error 攔截，Dio error 只存 `err.toString()` 丟掉了 stackTrace。錯誤排查工具卻是「錯誤的盲人」。
2. **有沒有更簡單的方法？**
   - 有，而且核心抽象都已存在。`RingBuffer`、`InspectorRegistry`、各 `*Inspector` 的 `add()`、`@immutable` 的 entry models、`LogEntry.stackTrace`（已定義卻沒人用）、共用 `timestamp`——排查能力幾乎都能靠**組合既有零件**長出來，不需要新框架。
3. **這會破壞什麼嗎？**
   - 不會。全部以擴充式設計：新增可選建構參數（default off）、新增 getter、新增 UI section。**絕不改動既有 `FlutterInspector` 公開 API 的行為**。

---

## 🔍 排查能力現況盤點

> **當前現況快照（v2.3.0 · 2026-08-23 實查更新）**：相較於初期有四個紅燈的盲區，經過多次迭代後，排查基礎建設已補齊。v1.8.0 補上 App 生命週期標記與 Error 視覺高亮強化、修復 Inspector 污染 NavigatorTab；**v1.9.0 週期的 PR #128 補齊 Console 搜尋/過濾，最後一盞紅燈已滅**。
>
> ⚠️ **本表原以 v1.8.0 為準且未隨後續版本更新**（原記「紅燈僅剩 Console 搜尋/過濾；黃燈僅剩 ±5s 側欄」），兩處皆已過期：紅燈已於 PR #128 滅；**±5s 側欄（§D3）已於 2026-07-24 否決，不該再計為黃燈缺口**——該需求的覆蓋者是既有的 `mergedTimeline()`，完整時間軸不預先挑什麼相關，把所有維度攤平讓排查者自己判斷。

| 排查環節 | 現況 (v1.8.0) | 評級 |
|---|---|---|
| 看見「我主動 log 的」錯誤 | `inspector.log()` 正常記錄；`LogDetailView` 支援展開與分享，ConsoleTab 已新增 error 淡紅底高亮（PR #101） | ✅ 完善 |
| 看見「未捕捉」的例外 | 已實作 `captureUncaughtErrors`；同一 build 崩潰重複記錄已去重消除（PR #96） | ✅ 完善 |
| 看見網路失敗的根因 | 擷取 `err.type` 與 `stackTrace`；網路失敗判定收斂於 `NetworkEntry.isFailed`，且傳輸失敗也會產生群組摘要，並套用 error 高亮（PR #101） | ✅ 已修復 |
| 關聯「錯誤前後發生了什麼」 | `mergedTimeline` 將四層事件歸併；v1.8.0 補上 `LifecycleHandler` 標記前景/背景與 top-most page（PR #100）；PR #128 補上「點擊過濾結果 → 清過濾 + 捲回該筆」的聚焦動線。~~±5s 側欄~~ 已否決（§D3），需求由 `mergedTimeline()` 覆蓋 | ✅ 完善 |
| 帶走排查證據 | `buildDiagnosticReport`／`ExportReportSheet` 落地，`## Timeline` 四層交錯直接看出跨層因果 | ✅ 完善 |
| 過濾定位 error log | 搜尋欄 / LogLevel FilterChip / `⚡ Errors only` 已於 **PR #128**（2026-08-14）補齊，過濾邏輯為新寫的 `console_utils.dart`（`ConsoleFilter` + `applyConsoleFilter()`）吃四源混合流；`entriesAtLevel()` 因回傳型別接不上而未採用（見 §D1） | ✅ 完善 |
| 排除 Inspector 自身干擾 | `pushInspectorRoute` 實裝，Inspector detail view 不再污染使用者 NavigatorTab 軌跡 (§D6) | ✅ 完善 |
| 看見 WebView 內的事件 | 實作 `WebViewBridgeAdapter` 及 JS injection 腳本，無縫轉接日誌與請求；新增 `NetworkOrigin` 標記 | ✅ 完善 |

> 結論（2026-08-23 更新）：排查鏈條上的八個環節，如今**八個全綠**。v1.8.0 解決 NavigatorTab 污染、強化 Error 視覺並補上生命週期時間軸；v1.9.0 的 PR #128 補齊 Console 搜尋/過濾並滅掉最後一盞紅燈；原記的黃燈（±5s 側欄）為已否決項，不計為缺口。**盤點表全綠不等於沒有待辦**——剩餘待辦是加分項而非鏈條缺口，見「下一步實作路徑」的 Tier 2 與 Tier 4。

---

## ✅ 第零部分：診斷報告 Timeline 重設計（已完成 · PR #87）

### 9. 診斷報告 Timeline 重設計（Diagnostic Report Timeline Redesign）— ✅ 已完成（PR #87）
* **痛點**：`v1.5.0` 的 `buildDiagnosticReport` 將 LogEntry、NetworkEntry、NavigatorEntry、DatabaseEntry 輸出為四個獨立 section。排查時最關鍵的跨層因果關係（例：按鈕點擊 → API 呼叫 → 5xx → error log）在報告中完全斷裂，QA 拿到報告後仍需人工對齊時間戳才能還原事件脈絡。此外 `## Logs` section 格式冗長（每筆都含 General / StackTrace / Data 區塊），90% 無 stackTrace 的 entry 佔據大量垂直空間。
* **好品味設計（核心洞察）**：
  > 四個 buffer 的 entry 都已實作 `TimestampedEntry` 介面，共用 `timestamp` 欄位——這個共通基礎就是答案。不需要新資料模型。
  - 將 `## Logs` section 替換為 `## Timeline` section，以 `mergedTimeline()` 相同的歸併排序邏輯，將四層事件按 `timestamp` 降序交錯排列。
  - 每筆事件以**高密度單行格式**呈現，加上來源 tag：
    - `[HH:mm:ss] [LOG/{level}] {message}` — 有 stackTrace 時附加最多 3 行縮排
    - `[HH:mm:ss] [NET] {method} {path} → {status} ({duration}ms)` — 無 statusCode 時 `✗ {errorType}`
    - `[HH:mm:ss] [NAV] {action} {routeName}`
    - `[HH:mm:ss] [DB] {operation} {tableName} ({rows} rows)`
  - `errorsOnly` 旗標從「僅過濾 log」升級為「過濾整條 Timeline 串流」：只保留 error/warning log + 錯誤網路請求（`statusCode >= 400` 或 `errorType != null`）。
  - 獨立的 `## Network`、`## Navigation`、`## Database` detail section **保留不動**，提供完整 request/response payload。
* **重用**：`TimestampedEntry` 介面、各 entry model 的 `displayTime`、既有 `_writeSection` 工具函式、`buildCurl`/`buildPlainText` 序列化。
* **品味守則**：Timeline 只是既有 entry 的**格式化投影**，不複製資料、不引入新模型。section rename 是語義升級而非結構重構。
* **Effort**：low–medium ｜ **排查價值**：⭐⭐⭐⭐⭐
* **實作計畫**：見 [`docs/plans/2026-07-16-diagnostic-report-timeline-design.md`](../plans/2026-07-16-diagnostic-report-timeline-design.md)（design spec）與 [`docs/plans/2026-07-16-diagnostic-report-timeline-plan.md`](../plans/2026-07-16-diagnostic-report-timeline-plan.md)（implementation plan），兩個 Chunk：
  - **Chunk 1**：建立 `buildLogOneLiner()` / `buildNetworkOneLiner()` single-line formatters（修改 `log_formatters.dart` + `network_formatters.dart`）
  - **Chunk 2**：重構 `buildDiagnosticReport()`——移除獨立 Logs block、新增混合 Timeline builder、升級 `errorsOnly` 過濾邏輯
* **影響範圍**：`lib/src/utils/log_formatters.dart`、`lib/src/utils/network_formatters.dart`、`lib/src/utils/diagnostic_report.dart`、`test/utils/diagnostic_report_test.dart`
* **破壞性分析**：`buildDiagnosticReport()` 的輸出格式會改變（`## Logs` → `## Timeline`），但此函式目前僅供 `ExportReportSheet` 內部消費，**無外部 API 合約**，零破壞風險。
* **✅ 實作現況（PR #87 · 2026-07-17 合入 main）**：兩個 TDD commit 落地——`buildLogOneLiner`/`buildNetworkOneLiner` 單行 formatter（`log_formatters.dart`/`network_formatters.dart`），`buildDiagnosticReport` 的 `## Logs` 換為 `## Timeline` 混合串流（依 `sections` 合流四源 → `inWindow` 時窗 → `timestamp` 降序 → 逐筆單行）。與原設計的差異：時間戳復用既有 `displayTime` extension 故為毫秒級 `[HH:mm:ss.mmm]`；Timeline 以 `- {oneLiner}` inline list item 呈現（非 fenced block）並把 log 訊息換行壓平，結構上杜絕訊息內含 ``` 撐破 markdown。code review 另補強：CRLF／孤立 `\r` 一併壓平、`Uri.tryParse` 失敗時 fallback 於首個 `?`/`#` 截斷避免 query secret 外洩。`## Network`/`## Navigation`/`## Database` detail section 未動；log 的 `data` 與完整 stacktrace 不再進報告（僅 message + 前 3 frame）為刻意取捨。

---

## 🛠️ 第一部分：補上排查盲區（高優先 · 真正的缺口）

### 1. 全局未捕捉例外捕捉（Uncaught Error Capture）— ✅ 已完成（原 🔴 最大盲區）
* **痛點**：async error、widget build error、`onPressed` 裡漏接的 exception——這些**最常導致線上問題**的錯誤，inspector 一個都看不到，全靠開發者記得手動 try-catch + log。覆蓋率取決於人的自律，等於沒有。
* **好品味設計（關鍵洞察）**：
  > 不要為「捕捉錯誤」發明新的儲存與 UI。捕捉到的例外**就是一條 `LogLevel.error` 的 log**。
  - 新增**可選**入口 `FlutterInspector(captureUncaughtErrors: true)`（default **off**，絕不強制接管宿主 app 的錯誤流）。
  - 內部設置三個標準掛點，把例外轉成 `inspector.log(msg, level: error, stackTrace: ...)`：
    - `FlutterError.onError`（**chain 既有 handler**，不取代）→ framework 層 build/layout/paint error
    - `PlatformDispatcher.instance.onError` → 未捕捉的 async error
    - `ErrorWidget.builder` → 包裝既有 builder，記錄是哪個 widget build 失敗後再轉交原 builder
  - 對需要 `runZonedGuarded` 的情境，提供 `FlutterInspector.runGuarded(() => runApp(...))` 薄包裝，**不污染** `main()`。
* **重用**：`inspector.log()` + `LogEntry.stackTrace`（終於有人用它了）+ `RingBuffer`。零新模型。
* **品味守則**：chain 而非覆蓋既有 handler。捕捉後**必須**把錯誤往下游傳（`FlutterError.presentError` / 重拋），否則就違反「Never break userspace」——debug 工具不該吞掉宿主的崩潰。
* **Effort**：medium ｜ **排查價值**：⭐⭐⭐⭐⭐
* **✅ 實作現況**：PR #30 已完成。`FlutterInspector(captureUncaughtErrors: false)` 入口 + `UncaughtErrorHandler` 三掛點（`FlutterError.onError` chain、`PlatformDispatcher.onError`、`ErrorWidget.builder`）皆落地。`runGuarded` 已移除改用 `PlatformDispatcher.onError`。
* **✅ 去重已補（PR #96 · 2026-07-24 合入 main）**：原缺陷為 `_logFlutterError(details)` 同時被 `FlutterError.onError` 與 `ErrorWidget.builder` 呼叫、`_attached` 旗標只防重複 `attach()` 不防重複 log，同一 build 崩潰產生 2 筆重複 error log。修復採 **object-identity 去重**：新增 `_lastLoggedDetails` 欄位，`_logFlutterError` 入口 `if (identical(details, _lastLoggedDetails)) return;`。同一 build 崩潰兩個 hook 收到的是同一物件（identity 恆真 → 吞第二筆）；兩次獨立崩潰即使訊息相同也是不同物件（identity 恆假 → 各自記錄），不誤吞短時間內的獨立錯誤。詳見 §D2。

### 2. 跨 Inspector 時序關聯（Correlated Timeline）— 🟡 部分完成（原 🔴 排查的靈魂）
* **痛點**：錯誤幾乎都是跨層的——「點了某按鈕（nav）→ 發了某 API（network）→ 5xx → 印了某 error log」。但現在這四件事躺在四個孤立 buffer 裡，開發者得在四個 tab 之間用肉眼對時間戳，這是排查最大的摩擦。
* **好品味設計**：
  > 四個 buffer 共用 `timestamp`——這個共通欄位就是答案，不需要新資料管線。
  - **做法 A（先做，低成本）**：在 `NetworkDetailView` 與（規劃中的）`LogDetailView` 裡，加一個「同時段事件（±5s）」側欄。一個 `_eventsAround(timestamp, window)` 工具函式掃 registry 的各 buffer，按時序列出，點擊跳轉。
  - **做法 B（後做，高價值）**：新增 **Timeline 視圖**——一個 `TimelineEvent`（type: log/network/nav/db 的薄 union）按 `timestamp` merge-sort 後的混合時間軸，`error` 級事件標紅旗。這是把「故障全景」一眼攤開。
* **重用**：各 entry 的 `timestamp`、`InspectorRegistry` 已持有四個 buffer、`LogLevel` 配色、`KeyValueTable`。
* **品味守則**：`TimelineEvent` 只是**指標包裝**（指向既有 entry），不複製資料、不引入第二份真相。
* **Effort**：A=low / B=medium ｜ **排查價值**：⭐⭐⭐⭐⭐
* **🟡 實作現況（v1.1.0 / PR #40 #42）**：**做法 B 已落地，且實作得比原構想更乾淨**——沒有引入 `TimelineEvent` union，而是讓四個 entry model 共同實作 `TimestampedEntry` 介面，由 `InspectorRegistry.mergedTimeline()` 把四個 `RingBuffer` 拍扁後依 `timestamp` 降序歸併排序，`ConsoleTab` 直接渲染（`ConsoleTab` 的 `build()` 內呼叫 `inspector.mergedTimeline(sources: _selected)`），按 entry runtime type 動態分派渲染、點 Network 列跳 `NetworkDetailView`。這同時消滅了 v1.1.0 前「鏡射到 console log 的廉價替代」（見本文件頂部與 overview 的歷史演進）。**做法 A 已否決（2026-07-24）**：原提案的「±5s 同時段側欄」經重新檢視三個鐵律問題後判定固定時間窗與「找因果」目標不匹配（事件密集時是噪音、稀疏時視窗太窄），不再排入 Phase Plan，詳見第四部分 §D3 的否決紀錄；該需求改由 §P2 錯誤上下文快照覆蓋。

### 3. 一鍵診斷報告（Diagnostic Report）— ✅ 已完成（原 🔴 QA 提 bug 的剛需）
* **痛點**：QA 重現 bug 後，要手動切四個 tab、逐筆截圖/複製、再手打 device/OS/版本資訊。耗時且容易漏，回報品質參差。
* **好品味設計**：
  - 新增 `buildDiagnosticReport(inspector, {timeRange, sections})`，輸出一份 **Markdown / JSON** 報告：device & app info 表頭 + 選定時間窗內的 log / network / nav / db 各區段。
  - Dashboard AppBar 新增「Export Diagnostic Report」action → 勾選區段 + 時間範圍（last 5m / 1h / all）+ 格式 → 走系統分享。
  - device/app info 用官方維護的 `package_info_plus` + `device_info_plus`（**可選相依**，未安裝時該區段降級為「N/A」，絕不崩）。
* **重用**：`network_formatters.dart` 的 `buildPlainText`/`buildCurl` 序列化模式、`share_text.dart` 平台自適應分享、各 buffer 的 newest-first snapshot getter。
* **Effort**：medium ｜ **排查價值**：⭐⭐⭐⭐⭐
* **✅ 實作現況**：已於 `utils/diagnostic_report.dart` 實作 `buildDiagnosticReport`，並在 Dashboard AppBar 提供 `ExportReportSheet` 以匯出（包含時間範圍與錯誤篩選選項）。
* **✅ 缺口已補（v1.5.0 → PR #87）**：原匯出報告的 `## Logs` section 只含 `LogEntry`、四層各自獨立、無法看出跨層因果——此缺口已由 **#9 診斷報告 Timeline 重設計**（PR #87，2026-07-17 合入 main）解決：`## Logs` 換為按時序交錯四層的 `## Timeline` 混合串流。

### 4. Dio 錯誤的結構化捕捉（Structured Network Error）— ✅ 已完成
* **痛點**：`onError()` 只存 `err.toString()`，把 `DioException` 的結構資訊大部分丟了：**根因類型**（connectionTimeout / DNS / SSL / parse / cancel）與 `err.stackTrace`。注意：`statusCode` 已顯示在 `NetworkDetailView` 的 General section，4xx/5xx 錯誤是可辨識的；**真正的盲區是 `statusCode == null` 的傳輸層失敗**（斷網、DNS 失敗、SSL 握手錯誤、request cancel 等），目前這些一律只顯示一坨 toString() 字串，無法從 UI 分辨根因。
* **好品味設計**：
  - `dio_interceptor.onError` 改為擷取結構化欄位：`err.type`（分類）、`err.stackTrace`、`err.response?.statusCode`、保住 `err.response?.data`（伺服器的錯誤說明）。
  - 核心區分一條：**`response == null` → 傳輸層失敗（沒到 server）**；**`response != null` → server 回了錯誤碼**。這條判斷消滅了「Failed 到底是斷網還是後端壞了」的猜謎。
  - `NetworkDetailView` 新增「Exception Details」section 分層展示。
* **重用**：擴充 `NetworkEntry.error`（或加 `errorType` / `errorStackTrace` 欄位，保持 `@immutable`）、`DioExceptionType` enum、既有 detail view 的 card 分層。
* **Effort**：low–medium ｜ **排查價值**：⭐⭐⭐⭐
* **✅ 實作現況（v1.3.0）**：`dio_interceptor.onError` 已擷取 `err.type` 存入 `NetworkEntry.errorType`(`DioExceptionType`) 與 `err.stackTrace` 存入 `errorStackTrace`，連同既有的 `statusCode`/`responseHeaders`/`responseBody`。`NetworkDetailView` 新增「Exception Details」section，依 `entry.statusCode == null` 明確分流顯示「傳輸層失敗 (transport failure — request did not reach server)」或「Server 錯誤回應 (server responded with error)」，消滅了原先「Failed 到底是斷網還是後端壞了」的猜謎；純文字匯出（`network_formatters.dart`）亦包含 `Error Type` 與 stack trace。設計完全依照原規劃落地，無偏離。

### 5. ConsoleTab 排查化：stackTrace 詳情 + error 過濾 — ✅ 已完成
* **痛點**：error log 的 `stackTrace` 與 `data` 在 UI 完全看不到，列表項點了沒反應，500 條 log 無搜尋無過濾，error 跟 info 混成一片。
* **好品味設計**：
  - `LogDetailView`（仿 `NetworkDetailView`）：點 log 展開 message / level / **可複製 stackTrace** / `data`（用 `KeyValueTable`）。
  - 搜尋欄 + LogLevel FilterChip + 「errors only」快捷——直接套 `NetworkTab` 的搜尋/chip 模式與 `applyNetworkFilter` 邏輯框架，error log 終於能秒定位。
* **重用**：`NetworkTab` 搜尋 bar + FilterChip、`LogInspector.entriesAtLevel()`（已存在）、`KeyValueTable`、`NetworkDetailView` 佈局。
* **注意**：搜尋/過濾/詳情面板在上一份 brainstorm（已歸檔）中已列入。**此處只強調其排查價值並與 #2 的時序側欄、#3 的報告打包對齊**，避免重複規劃；實作時應一併考量。
* **Effort**：medium ｜ **排查價值**：⭐⭐⭐⭐
* **✅ 實作現況（2026-08-14 · PR #128 補齊）**：`LogDetailView` 已完成（點擊展開、可複製 stackTrace 區段、Data 區段、分享），Console 列已加 chevron 標記可展開。搜尋欄、LogLevel FilterChip、errors-only 過濾亦已於 PR #128 落地，並附帶「點擊過濾結果跳回完整時間軸」。`entriesAtLevel()` 最終**未被採用**——它回傳 `List<LogEntry>`，接不上 ConsoleTab 的四源混合流，改以吃 `List<TimestampedEntry>` 的 `applyConsoleFilter()` 取代。**實作細節與落差見第四部分 §D1**。

---

## 🚀 第二部分：加分但非核心（中優先）

### 6. 網路請求重放（Replay / Resend）— ✅ 已完成（PR #36 / v1.0.0）
* **價值**：API 出錯時，原地重送（可改 header/body）即時確認「是否仍重現 / server 是否恢復」，免去複製 cURL 跳終端的 context switch。
* **設計**：`NetworkDetailView` 加「Resend」按鈕，從 entry 重建請求（沿用 `buildCurl()` 已證明的請求重組邏輯）經注入的 Dio 重送，結果作為新 `NetworkEntry` 記回 buffer。
* **重用**：`buildCurl()` 的請求重組、init 時傳入的 Dio client。
* **Effort**：medium ｜ **排查價值**：⭐⭐⭐⭐
* **邊界**：只「重送原請求」。**不**做 mocking、不做腳本化改寫——那是 Proxyman/Charles 的地盤（見 anti-features）。
* **✅ 實作現況**：PR #36 / v1.0.0 已完成。`NetworkDetailView` 的「Resend」按鈕經原始 `sourceDio`（`WeakReference<Dio>`）原樣重送，重送結果以 `isReplay` 標記記回 buffer，並含狀態回饋與防連點保護。

### 7. 錯誤聚合摘要（Error Aggregation）— ✅ 已完成
* **價值**：同一個 502 每 30 秒打一次 → 現在是 500 條各自獨立的列表項。聚合成「502 Bad Gateway × N 次，最近 5 分鐘」一張卡，一眼看出是「持續故障」還是「偶發」。
* **設計**：`NetworkTab` 頂部「Error Summary」卡，按 `(statusCode, errorType)` 分組計數 + 首末時間。
* **重用**：`NetworkStatusGroup.matches()` 分組邏輯、`RingBuffer` 作資料源.
* **Effort**：medium ｜ **排查價值**：⭐⭐⭐
* **✅ 實作現況**：v1.3.0 已實作。新增 `NetworkErrorGroup` 聚合模型與 `aggregateNetworkErrors(entries)` 聚合邏輯（定義於 `lib/src/utils/network_utils.dart`），並在 `lib/src/ui/dashboard/tabs/network_tab.dart` 中以 `_ErrorSummaryBanner`（包含 `_ErrorGroupCard` 元件）實作，支援折疊/展開顯示，以及點擊進行過濾篩選。

### 8. 當前路由堆疊可視化（Active Navigation Stack）— ✅ 已完成（PR #51）
* **價值**：排查「頁面有沒有被重複 push / 該 pop 沒 pop（記憶體洩漏前兆）」。錯誤發生時的路由堆疊也是 #3 診斷報告的關鍵 context。
* **設計**：`NavigatorObserver` 即時維護 `currentStack`，`NavigatorTab` 頂部以麵包屑顯示 Root→Top，偵測重複 push 時標 warning。
* **重用**：既有 push/pop/replace 回調、`KeyValueTable`。
* **Effort**：low ｜ **排查價值**：⭐⭐⭐
* **註**：與上一份 brainstorm 的「Navigator Stack Visualizer」同一構想，此處定位為「為診斷報告提供 crash 當下路由快照」。
* **✅ 實作現況**：PR #51（Issue #50）已完成。新增 `NavigatorStackResolver`（`lib/src/inspectors/navigator_stack_resolver.dart`）純 Dart 重播器，將 `navigatorEntries`（newest-first）反轉回時序後重播 push/pop/replace/remove，推導出 top-first 當前堆疊；`NavigatorTab` 以 `ChoiceChip`（`_Tab` 私有元件）在「當前堆疊」（垂直卡片，顯示 `displayName` + `routeName`，頂部路由標 `Current` 標籤 + `visibility` 圖示）與既有「事件歷史」之間切換，模式切換器與 refresh / delete 工具列並排於同一 Row。採**垂直卡片**而非麵包屑（經 STAGE 0a 規格確認調整，理由見 `docs/features/2026-07-01-navigator-active-stack.md`）；replace/remove 的歧義情況採明確可預測的 best-effort 規則，不做 nested Navigator 多樹精確還原。

---

## 🕸️ 第三部分：新戰場——WebView 觀測層（新提案 · 2026-07-18）

### 10. WebView Inline Debugging（WebView 觀測層）— ✅ 已完成 (PR #91)
* **痛點**：宿主 app 一旦嵌了 WebView（H5 活動頁、支付頁、混合頁），inspector 就瞎了：頁內 `console.log`、JS error、`fetch` 全部隱形。開發者被迫外接 chrome://inspect（Android）或 Safari Web Inspector（iOS 16.4+ 還得逐 WebView opt-in），QA 裝置上完全無解。[flutter/flutter#32908](https://github.com/flutter/flutter/issues/32908) 在許願此能力；本 repo `lib/` 零 webview 程式碼——真盲區，非重複造輪。
* **先拆穿一件事**：「WebView debug」是兩個等級——**A 觀測層**（console / JS error / fetch，JS 注入即可，vConsole / Eruda / iOS WebDebug 類 app 全是這套）與 **B 除錯器層**（breakpoint / step / DOM inspector / profiler，需要 CDP，inline 做不到也不該模擬）。本提案**只做 A**；B 進 anti-features（#5）。
* **好品味設計（核心洞察）**：
  > WebView 的 `console.log` **就是**一筆 `LogEntry`；WebView 的 `fetch` **就是**一筆 `NetworkEntry`。這是「多一個事件來源」，不是「多一個系統」——#2/#9 的 `TimestampedEntry` + `mergedTimeline()` 地基讓 Console tab、Network tab、#7 error aggregation、#3 匯出報告**全部免費得到 WebView 支援**。
  - 映射**零 schema 變更**：`console.*` → `LogEntry`（`level` ← console method；provenance 塞既有 `data` Map：`{'origin': 'webview', 'pageUrl': ...}`，UI 要不要加小圖示是 presentation 層的事，資料層無感）；`window.onerror` / `unhandledrejection` → error 級 `LogEntry`（JS stack 入 `stackTrace`）；`fetch` / XHR → `NetworkEntry`（`errorType` / `sourceDio` 本為 nullable，填 null 即入列；副作用：**Replay 對 WebView 請求自然不可用**——正確的降級而非缺陷，UI 既有 null 檢查已處理）。
  - 三個件、**零新相依**（host-injection 模式第三次複用，前兩次：`DiagnosticInfoSource`、`DatabaseBrowserSource`）：
    1. `inspectorWebViewBridgeJs`（Dart 常數字串）——hook `console.*` / `window.onerror` / `unhandledrejection` / `fetch` / XHR，統一 JSON 訊息協定 postMessage 給 native，**JS 端截斷大 payload**（與 `RingBuffer` 同哲學：上限在源頭）
    2. `WebViewBridgeAdapter`——decode → 轉 `LogEntry` / `NetworkEntry` → 進 registry，headers/body 過既有 redaction 管線，不開後門
    3. README 雙套件接線範例（webview_flutter / flutter_inappwebview 各一段，宿主端約五行：建 JavaScriptChannel → onMessage 轉 adapter → 載入時注入）
  - **Phase 0 零成本先行**：README 加「Eruda 快速接線」食譜（`runJavaScript` 一行載 CDN，立刻獲得頁內 debug 面板）——先服務需求並驗證熱度；頁內面板與 native timeline 無關聯，**不取代 bridge，只是墊檔**。
* **競品缺口（2026-07 調查 · 2026-11-07 追蹤更新）**：[inappwebview_inspector](https://pub.dev/packages/inappwebview_inspector)（最新 v0.2.0）僅 console +網路/腳本面板且強綁定 `flutter_inappwebview`；[vConsole](https://github.com/Tencent/vConsole) / [Eruda](https://github.com/liriliri/eruda) 面板畫在網頁裡、換頁即重置、與 native 世界隔絕。**「native 事件與 WebView fetch 同一條時間軸」沒有人做**——恰是頁內工具結構上做不到、又恰是本套件 Timeline 地基的自然延伸。
* **重用**：`InspectorRegistry` 的 log/network buffer、`redaction.dart`、`LogLevel` 對應、`mergedTimeline()` / 報告全鏈路。
* **品味守則**：adapter 是**翻譯器不是系統**——不持有 buffer、不做 UI、不引入第二份真相。不加第五個 source enum、不開 WebView 專屬 tab（見 anti-features #6）。
* **風險（plan 階段逐一處理）**：① **注入時機**——`runJavaScript` 於頁面載入後執行會漏早期 log，吃到全部需 documentStart 注入（flutter_inappwebview 的 `UserScript` 完整支援；webview_flutter 抽象層較弱）——host 接線文檔明示各自能與不能，套件不吞；② **敏感資料**——WebView fetch 的 headers/body 必過 `redactSensitiveData` 管線，任何入口不得繞過 opt-out 行為；③ **bridge 流量**——大 response body 序列化過 channel 會卡 UI thread，JS 端截斷（如 body 上限 32KB + `truncated` 旗標），非 Dart 端事後補救；④ **不可信輸入**——WebView 內容視同惡意來源，走 #9 已加固的 CRLF / malformed-URL 清洗路徑並補驗證；⑤ **iframe 不支援**——注入只作用於 main frame，v1 明文不支援（README 註明），不偷做跨 frame 橋接；⑥ **`setOnConsoleMessage` 誘惑**——webview_flutter 4.x 原生可收 console 看似免注入，但 [iOS 有遞迴物件 logging bug](https://github.com/flutter/flutter/issues/144535) 且只覆蓋 console（無 fetch/error），只能當降級備援，不能當主路徑。
* **Effort**：Phase 0=trivial / bridge 主體=medium ｜ **排查價值**：⭐⭐⭐⭐⭐（混合開發場景的最後盲區）
* **✅ 實作現況（PR #91 · v1.7.0）**：已完成實作。包含提供 JS injection payload、`WebViewBridgeAdapter` 轉換層，能將 console 訊息與 XHR/fetch 網路請求平滑轉入 `LogEntry` 與 `NetworkEntry` 中，並順暢整合進現有 Timeline。新增 `NetworkOrigin` enum 區分 `dio` / `webview` / `http` 來源。

---

## 🔬 第四部分：功能缺口深度分析與新功能提案（2026-07-23 新增）

> 本節基於 v1.8.0 codebase 的全面比對分析，包含三類內容：
> - **§D1–D4**：原始 10 項功能中的殘留缺口，附實作方案
> - **§P1–P9**：新功能提案，全部聚焦「快速排查 / 輔助定位錯誤」
> - **完整優先順序總表**：13 項合併排序
>
> 核心原則不變：**不是新系統，是既有零件的重新組合**。零新模型、零新相依。

### §D1. ConsoleTab 搜尋 + LogLevel 過濾（#5 剩餘缺口）— ✅ 已完成（PR #128 · 2026-08-14，與 §P5 合併落地）

> **這是排查鏈上唯一的紅燈。** 500+ 條混合 timeline，error log 跟 info/debug 混成一片，開發者只能肉眼掃描。

**缺口明細（v1.8.0 實查）**：

| 缺口 | 現況 | 參考實作 |
|------|------|----------|
| 搜尋欄 | ❌ `_SearchBar` 元件已存在於 `network_tab.dart` 但 ConsoleTab 未接入 | `NetworkTab._SearchBar` 的 `TextField` + `onChanged` 模式 |
| LogLevel FilterChip | ❌ 完全不存在 | NetworkTab 的 `_FilterChips`（HTTP Method + Status Group） |
| errors-only 快捷切換 | ❌ `errorsOnly` 邏輯僅存在於 `diagnostic_report.dart`，UI 未暴露 | `ExportReportSheet` 的 Checkbox |
| `entriesAtLevel()` | ❌ 定義於 `LogInspector`（L20）且有測試，但**零 UI 呼叫** | — |

**設計方向**（Linus 式「偷懶」策略——直接鏡射 NetworkTab 的搜尋/過濾架構）：
- ConsoleTab 頂部加 `_SearchBar`（搜尋 `message` / `stackTrace` / `url` 內容）
- LogLevel 作為 `FilterChip` 一排（verbose / debug / info / warning / error），支援多選
- 新增 `errors-only` 快捷 Chip（等價於只選 `warning` + `error` level + 失敗網路請求）
- 搜尋 + 來源過濾 + LogLevel 過濾三者正交疊加
- 建立 `ConsoleFilter` + `applyConsoleFilter()` 純函式（鏡射 `NetworkFilter` / `applyNetworkFilter()`）
- **影響範圍**：`lib/src/ui/dashboard/tabs/console_tab.dart`（主改）、可選新增 `lib/src/utils/console_utils.dart`（過濾邏輯）
- **Effort**：low–medium ｜ **排查價值**：~~⭐⭐⭐⭐⭐~~ → **⭐⭐⭐（降級，見下）**

> **⚠️ 重新定性（2026-07-24 · 查核 `network_tab.dart` 實作後）**
>
> **① 搜尋語意＝過濾，不是捲動**。既有 `NetworkTab` 的 `build()` 把 `applyNetworkFilter()` 結果直接餵 `ListView.builder`，不匹配的 entry 根本不建立，空了顯示 `'No matches'`，全程無 `ScrollController`。ConsoleTab 應沿用過濾語意——捲動語意在此會壞掉：Console 是**持續有新事件湧入**的混合流，捲到第 300 筆後新事件進來會把目標推走，要修就得引入「錨定 entry identity + 重算 index」的捲動狀態管理，為一個搜尋框長出一套機制。
>
> **② 但過濾對「因果推斷」有本質缺陷**。搜「timeout」剩 3 筆 error，而前後的 API 呼叫與路由跳轉**全被濾掉**——排查要的不是「這筆 error 長什麼樣」，是「為什麼走到這裡」。過濾是**點查詢**（你已知道要找什麼），排查是**鏈推斷**（你不知道要找什麼）。更根本的問題是搜尋要求你**先知道關鍵字**，而難查的 bug 恰恰是不知道該搜什麼的那種。本節原標為 🔴 紅燈，實際上紅在「ConsoleTab 缺 NetworkTab 有的東西」的**功能對稱性**，不是**排查能力**——兩者被混為一談。
>
> **③ 修正方向：與 §P5 合併**。過濾完要能跳回完整脈絡——搜到 3 筆後點其中一筆 → **清掉過濾 + Timeline 捲到該位置**，站回完整時間軸看前後。這是 §D1 的過濾 + §P5 的 `ScrollController.animateTo` 兩個零件的組合，不需第三個機制；也正好是 §D3 ±5s 側欄想解決卻解錯的問題（側欄的錯在「固定窗 + 另開列表」，跳回主軸讓使用者自己決定往前看多遠）。**§D1 與 §P5 應合併為一項排程**，不該分居 Phase 1 與 Phase 4。
>
> **④ 上表兩處「已存在」的估計不準確**：
> - `InspectorSearchBar` **查無此符號**；`network_tab.dart` 內是**私有的 `_SearchBar`**，需先提取為共用元件或複製一份
> - `entriesAtLevel()` 回傳 `List<LogEntry>`，而 ConsoleTab 渲染的是 `mergedTimeline` 的**四源混合流**（log/network/nav/db）——**接不上**，需另寫吃 `List<TimestampedEntry>` 的過濾函式
>
> 故此項非「接線」等級，是「照 `applyNetworkFilter` 模式新寫 `applyConsoleFilter` + 提取搜尋元件」。仍在 low–med，但沒有原文暗示的那麼便宜。

**✅ 實作現況（2026-08-14 · PR #128）**：依上述 ③ 的修正方向，與 §P5 **合併為一項**落地。

* **新增** `lib/src/utils/console_utils.dart`：`ConsoleFilter`（keyword + `Set<LogLevel>` + `errorsOnly`）與 `applyConsoleFilter()` 純函式，鏡射 `NetworkFilter` / `applyNetworkFilter()`。關鍵字比對依 entry 型別分派，吃的是 `List<TimestampedEntry>` 混合流——正是 ④ 指出 `entriesAtLevel()` 接不上的那個缺口。
* **`console_tab.dart`**：接入搜尋欄、LogLevel FilterChip 一排、`⚡ Errors only` 快捷 chip；搜尋 / 來源 / LogLevel 三者正交疊加。`errorsOnly` 與 LogLevel 為**互斥語意**（開快捷即清空 level 選擇），避免留下不生效的選擇。
* **跳回完整脈絡（§P5 零件）**：過濾生效時點擊某列 → 清空全部過濾條件 + `ScrollController.animateTo` 捲到該筆位置。捲動前 `await SchedulerBinding.instance.endOfFrame`，否則會被過濾後較短的 scroll extent 夾住；偏移量以固定列高近似（`_kApproxRowHeight`），落在目標附近即可。
* **與原提案的落差**：§P5 原設計的「⬆ Jump to Latest Error」FAB 未採用——合併後的入口是「點擊過濾結果」，由 `_JumpRow` 承接。這是 ③ 合併決策的預期結果（取捲動零件、不取 FAB 入口），非殘留缺口。
* **Review 補正**：`TextEditingController` 原由 `_SearchBar` 私有持有，導致跳轉清掉 `_filter` 後輸入框仍殘留舊關鍵字；已將所有權提升至 `_ConsoleTabState` 並於跳轉時同步清空（附回歸測試）。
* **測試**：`test/utils/console_utils_test.dart`（過濾語意）＋ `test/ui/tabs/console_tab_test.dart`（跳轉、正交疊加、long-press 書籤不被跳轉接管）。

> **⚠️ 後續修正（2026-08-23 · PR #140）：本項落地時留下 chip 語意重疊，已移除 `Error` level chip。**
>
> 上述「`errorsOnly` 與 LogLevel 為互斥語意」解決的是**狀態**衝突（兩者不會同時生效），但沒解決**命名**衝突——`⚡ Errors only` 與 `Error` 兩個 chip 並排，名字讀起來是同一個 filter，實際行為卻不同：
>
> | | `⚡ Errors only` | `Error` chip |
> |:---|:---|:---|
> | warning log | ✅ 留 | ❌ 濾掉 |
> | error log | ✅ 留 | ✅ 留 |
> | **成功**的網路請求 | ❌ 濾掉 | ✅ **留** |
> | 導航 / DB 事件 | ❌ 濾掉 | ✅ **留** |
>
> 差異源自 `_matchesLevel` 的正確設計：level 約束**只作用於 `LogEntry`**，非 log 一律放行——否則選一個 level chip 就會把網路/導航/DB 全部濾掉，讓 level filter 悄悄變成 source filter。這個設計沒錯，錯在讓它與 `Errors only` 並排且名字幾乎一樣，使用者無從分辨。
>
> **修正**：移除 `Error` level chip，`⚡ Errors only` 成為看失敗的唯一入口。`Warning` chip 保留——`Errors only` 的 warning 覆蓋與 error、失敗請求綁在一起，跟「只看 warning」不是同一件事。實作上把 chip 列的迴圈由 `LogLevel.values` 改走 `logLevelLabels.entries`，讓 label map 成為「有哪些 chip」的唯一真相來源（刪 entry 即刪 chip，迴圈內不需 `if`）。`ConsoleFilter.levels` 刻意保留 `Set<LogLevel>` 不收窄——model 層仍接受 `LogLevel.error`，只拿掉 UI 入口，收窄會在 `_matchesLevel` 多一個特殊情況。
>
> **這是一種新的「文件與實況不符」，不計入既有的漂移計數**：累計 7 次那個計數追蹤的是「標為待辦、實際已完成」（狀態欄漂移），本項不屬於該型態——§D1 的狀態欄是對的，它確實已完成。這裡漏記的是**已完成項目留下的缺陷**：實作現況寫得詳盡，卻沒人注意到新增的 chip 列本身引入了語意重疊。**教訓：實作現況該記的不只「做了什麼」，還有「做完後這塊 UI 長什麼樣、有沒有新的並排衝突」。**

### §D2. 未捕捉例外去重修復（#1 殘留缺陷）— ✅ 已完成（PR #96 · 2026-07-24）

> 同一個 widget build 崩潰，`FlutterError.onError` 和 `ErrorWidget.builder` 各觸發一次 `_logFlutterError`，Console 出現兩筆完全相同的 error log，干擾判斷「是一次還是兩次」。

**原缺陷確認**：`UncaughtErrorHandler`（`lib/src/core/uncaught_error_handler.dart`）的 `attach()` 中，`FlutterError.onError` 與 `ErrorWidget.builder` 各自呼叫 `_logFlutterError(details, ...)`，`_attached` 旗標只防重複 `attach()`，**不防同一 exception 被兩個 hook 重複 log**。

**實際實作（PR #96，刻意偏離原構想）**：原設計提議 hashCode + 2 秒時間窗的 dedup ring，實作時判定那是為不存在的情境過度設計——framework 對同一 build 崩潰傳給兩個 hook 的是**同一個 `FlutterErrorDetails` 物件**，用 object identity 一步到位；且時間窗反而會誤吞「2 秒內兩次訊息相同的獨立崩潰」（各自是新物件，本該分別記錄）。最終方案（消滅特殊情況而非新增判斷）：
- 新增單一欄位 `FlutterErrorDetails? _lastLoggedDetails`
- `_logFlutterError` 入口：`if (identical(details, _lastLoggedDetails)) return;`，通過後更新 `_lastLoggedDetails`
- 無 Queue、無 hashCode、無時鐘、無魔術數字
- **影響範圍**：`lib/src/core/uncaught_error_handler.dart`（+ `test/core/uncaught_error_handler_test.dart` 新增 `dedup` / `no dedup` 兩測試）
- **Effort**：low（實際 low）｜ **排查價值**：⭐⭐⭐⭐
- **文件**：規格 [`docs/features/2026-07-23-uncaught-error-dedup.md`](../features/2026-07-23-uncaught-error-dedup.md)、計畫 [`docs/plans/2026-07-23-uncaught-error-dedup.md`](../plans/2026-07-23-uncaught-error-dedup.md)

### §D3. Detail View ±5s 同時段側欄（#2 做法 A）— ❌ 已否決（2026-07-24）

> 看到一筆 error log 後，想知道「這前後 5 秒內發生了什麼 API 呼叫、什麼路由跳轉」——目前只能回到 Console Timeline 肉眼搜。

**原設計方向**（保留作決策紀錄）：
- 在 `LogDetailView` / `NetworkDetailView` 底部加 `_NearbyEventsSection`
- 工具函式 `eventsAround(InspectorRegistry registry, DateTime center, Duration window)` 掃四個 buffer
- 展示 ±5s 內的其他事件（排除自身），點擊可跳轉對應 detail view
- 作為 `ExpansionTile` 預設收合，不影響既有頁面的載入效能

**❌ 否決理由（三個鐵律問題重新檢視）**：
1. **這是真實問題還是腦補？** 原始痛點是「detail view 孤立、看不到前後脈絡」，但「前後脈絡」的真正需求是**因果關係**，不是**時間鄰近**。固定 ±5s 時間窗跟這個目標本身不匹配：
   - **事件密集時**（連續操作、狂點、背景 polling）：±5s 塞進來的多半是無關噪音，跟現在「500 筆裡肉眼找」的摩擦沒有本質差異，只是換個地方繼續肉眼掃
   - **事件稀疏時**：真正相關的事件可能發生在 20 秒前（例如「進結帳頁」到「填完表單送出失敗」中間隔了填表單的時間），5 秒視窗反而抓不到
   - 調整視窗長度或改成固定筆數，都只是在兩個爛選項間換一個沒那麼爛的，無法真正解決「密集時太吵、稀疏時太窄」的兩難——這是設計假設（事件密度均勻）本身站不住腳，不是實作精度問題
2. **有沒有更簡單的方法？** 有，且已規劃：**§P2 錯誤上下文快照**——只在 error 發生當下快照真正相關的東西（路由堆疊、最後一次成功的 API），是精準的因果線索，而非時間鄰近的噪音列表。`mergedTimeline()`（§2 做法 B）也已經提供「按時序看全局」的能力，覆蓋了「回頭肉眼搜」的需求。
3. **結論**：§D3 從優先序列表移除，不再排入 Phase Plan。「detail view 缺乏上下文」的真實需求由 §P2 更準確地覆蓋。

### §D4. DatabaseTab 搜尋 / 過濾

> `DatabaseTab`（190 行 · 2026-08-13 實查，原記 131 行已過期）目前是四個 tab 中最原始的——純列表，無搜尋、無過濾、無聚合。

**設計方向**：
- 加入 `_SearchBar`（搜尋 table name / SQL operation）
- `DatabaseOperation` 作為 `FilterChip`（query / insert / update / delete）
- 模式完全對齊 NetworkTab
- **影響範圍**：`lib/src/ui/dashboard/tabs/database_tab.dart`
- **Effort**：low ｜ **排查價值**：⭐⭐⭐

#### 🔴 動工前必讀：本節設計方向有兩處錯誤（2026-09-11 實查，Issue #159 已放棄之嘗試）

Issue #159 曾依本節字面實作，過程中發現**上列設計方向本身寫錯了**。該次實作最終未發 PR，
**且該分支已遺失**（2026-09-14 實查：`feature/202609/159-database-search-filter` 不在 86 個本地分支中、
reflog 無痕跡、remote 無對應 head、亦無任何實作 commit）。原文記「分支保留，未推 remote」已不成立——
**動工時等同從零重做**，勿預期能撿回那份實作。但兩項發現已隨文件 commit（`6aa6cdb`）存活，對後續動工有效：

**錯誤一：operation FilterChip 的落點錯了一層。**

| 本節假設 | 實際資料模型 |
|:---|:---|
| DatabaseTab 一列有 operation 可篩 | 一列 = **一張表**（`DatabaseTableInfo{name, rowCount}`，`database_browser_source.dart:21`），**無 operation 欄位** |
| 「模式完全對齊 NetworkTab」 | NetworkTab 一列 = 一個 `NetworkEntry`（有 method/status）。**兩者列的語意不在同一層級** |

`DatabaseOperation` 是 **entry 層級**欄位，經 `OperationLogSource.fetchRows()`（`:66-69`）
攤成 `#op` 欄，只在下一層 `TableRowsView` 看得到。在表清單上放 operation chip 語意不成立
（唯一可能是「篩出含該 operation 的表」，需掃全表 entries 且結果仍是表），
且對非 `OperationLogSource`（真實 DB）**完全無意義**——真實 DB 的表沒有 operation 概念。

**動工時應改為**：表名搜尋放 `DatabaseTab`（對所有 source 有意義）；
operation FilterChip 放 `TableRowsView`，且顯示判準用「這份資料有沒有 `#op` 欄」
而非「source 是不是 `OperationLogSource`」——後者會讓 UI 層綁死特定 source 實作，
前者讓真實 DB 天然走 no-op 路徑，特殊情況消失。

**錯誤二：本節的「搜尋」漏了真正的需求，但那個需求已裁決不做。**

本節把「搜尋」寫成 **table name / SQL operation**，而排查時真正的動作是
**搜尋表裡的資料**（「哪筆 order 的 status 是 failed」）。該缺口已於 2026-09-11
裁決**不排程**，理由見下方「不排程」總表——動工時**不要**因為覺得「搜尋只做表名很半殘」
而自行補上資料搜尋，那條路已經評估過且被否決。

**本節剩餘的有效範圍**：表名搜尋 + operation FilterChip（依上述修正後的落點）。

---

### §D6. Inspector 自身頁面污染 NavigatorTab（既有缺陷）— ✅ 已完成（2026-07-27 實查確認）

> **這是既有 bug，不是新功能**。`_isInspectorRoute()` 只過濾 dashboard 本身，漏掉所有從 dashboard 內部 push 出去的 detail view——使用者在 inspector 裡的每一次點擊，都被當成他 app 的導航事件記進 NavigatorTab。

**實測證據（2026-07-26 以 probe test 驗證，非推論）**：

```
ENTRIES: [NavigatorAction.push/NetworkDetailView, NavigatorAction.push/SizedBox]
```

`NetworkDetailView` 確實出現在 `inspector.navigatorInspector.entries` 中。

**根因鏈**：
1. `dashboard_modal.dart:30` 的 `showGeneralDialog` **未指定 `useRootNavigator`**，Flutter 預設為 `true` → dashboard 掛在**宿主 app 的 root Navigator** 上，而該 Navigator 正是掛載 `FlutterInspectorNavigatorObserver` 的那一個。
2. dashboard 內的 detail view 以 `Navigator.of(context).push(...)` 推送，context 來自 dashboard 子樹 → 同樣落在被觀察的 root Navigator。
3. `navigator_observer.dart:17-18` 的 `_isInspectorRoute()` 只比對 `name == 'flutter_inspector_dashboard'`，而這些 detail view 的 `MaterialPageRoute` **完全沒帶 `RouteSettings.name`**（`name == null`）→ 過濾器一律放行。

**污染來源共 4 處**（全部無 route name）：

| 檔案 | 行 | 推送的頁面 |
|------|---|-----------|
| `tabs/network_tab.dart` | 187 | `NetworkDetailView` |
| `tabs/console_tab.dart` | 164 | `LogDetailView` |
| `tabs/console_tab.dart` | 178 | `NetworkDetailView` |
| `tabs/database_tab.dart` | 185 | （table rows 頁） |

> `tabs/database/table_rows_view.dart:116` 的 `showModalBottomSheet` 同樣未帶 name，但 bottom sheet 亦為 route，會觸發 `didPush`——一併納入。

**為何值得修**：污染量與使用者的排查強度**成正比**——越是深入追查（反覆開關 detail view），NavigatorTab 就被灌越多雜訊，正好在最需要乾淨導航軌跡時最髒。這違背了工具「不干擾被觀測對象」的基本原則（觀測者效應）。

**設計方向：✅ 已定案採方案 B**（2026-07-26 決定）

- ~~**方案 A**~~：逐一為 4 處 `MaterialPageRoute` 補上 `RouteSettings(name: 'flutter_inspector_*')`，`_isInspectorRoute` 改為 `startsWith` 比對。
  - **不採用**。**治標**——新增任何 detail view 都必須記得補 name，漏一個就再破一次，等於把正確性寄託在人的記憶上。這是在既有的 1 個判斷點旁再加第 5、第 6 個。
- **方案 B（定案）**：dashboard 內部推送統一走一個 helper（如 `pushInspectorRoute`），由它統一掛上帶前綴的 route name；`_isInspectorRoute` 只認這一個來源。
  - **消滅特殊情況**——新增頁面自動被涵蓋，不依賴呼叫端自律。符合「好品味」判準：把 4 個散落的判斷點收斂成 1 個。

**實作備忘（2026-07-26 探勘所得，動工時可直接用）**：
- 4 處呼叫端**全部是 `MaterialPageRoute` + `builder`**，形狀一致，單一 helper 即可覆蓋，無需為個別頁面開特例。
- `table_rows_view.dart:116` 的 `showModalBottomSheet` 形狀不同（非 `MaterialPageRoute`），需要 `routeSettings:` 參數另外處理——**別假設它能套同一個 helper**。
- helper 內建議加 `assert(name.startsWith(prefix))`，讓誤用在 debug build 當場炸出來，而非靜默漏過。
- `dashboard_modal.dart:32` 現有的 `'flutter_inspector_dashboard'` 字串常值應一併收進共用常數，否則前綴定義會有兩份。

- **影響範圍**：`lib/src/observers/navigator_observer.dart` + 上表 4 處呼叫端（+ `table_rows_view.dart`）
- **Effort**：low ｜ **排查價值**：⭐⭐⭐⭐（直接影響 NavigatorTab 可信度）
- **⚠️ 動工前必查**：依 §P7 的教訓，先 grep 一次「dashboard 內還有幾處 push / showDialog / showModalBottomSheet」，上表是 2026-07-26 的快照，可能已增生。

---

### §P1. 錯誤爆發偵測 + 視覺警報（Error Spike Detection）— 🆕

> **痛點**：短時間內湧入大量 error（如 API 全面 5xx、WebView JS 狂報錯），Console 被淹沒但沒有任何**錯誤**告警機制（**釐清**：既有 `NetworkNotifier` 系統通知只摘要網路活動、不辨識 error）。開發者可能在看別的 tab、甚至把 app 切到背景，錯過爆發窗口。

* **設計**：
  - 在 `FlutterInspector` 層追蹤「最近 N 秒內的 error-level entry 計數」
  - 超過閾值（如 10 筆/30s）時，Dashboard 頂部彈出 `MaterialBanner`——「⚠️ 過去 30 秒偵測到 {N} 筆錯誤」，點擊跳轉 Console 並自動套用 errors-only 過濾
  - 零新模型，只是一個 `ValueNotifier<int>` + 閾值比較
* **重用**：既有 `RingBuffer` 的 timestamp 掃描、`LogLevel.error` 判別、`NetworkEntry` 的 error 判別（`statusCode >= 400 || error != null`）；**以及既有 `NetworkNotifier` + `AlertThrottler` 系統通知基建**（自 v0.1.0，`flutter_local_notifications` 已在相依）——`MaterialBanner` 只在前景可見時有效，據此基建可低成本延伸「app 在背景時的**系統通知**告警」，補上前景盲區。
* **品味守則**：告警是**讀取既有 buffer 的衍生狀態**，不引入第二份計數器。用 `AlertThrottler` 防止 banner 本身的爆發（該節流器已存在於通知模組，直接複用）。
* **Effort**：low ｜ **排查價值**：⭐⭐⭐⭐⭐

### ~~§P2. 錯誤上下文快照（Error Context Snapshot）~~ — ❌ 已否決（2026-07-24）

> **否決理由（2026-07-24 · 三個鐵律問題重新檢視）**：
>
> **1. 這是真實問題還是腦補？** 原痛點寫「瞬態上下文事後無法還原」——**這個前提不成立**。導航事件、網路事件本來就都在各自的 `RingBuffer` 裡，`mergedTimeline()` 已按時序把四源交錯排好。要看 error 前發生了什麼，Console tab 往上滑就是了。快照做的事是「把已經在 timeline 上的東西複製一份釘到 error 旁邊」，**省去對時間戳的便利，不是新資訊**。
>
> **2. 推導出來的東西不該當證據。** 原設計要快照 `NavigatorStackResolver` 推導的路由堆疊，但該 resolver 是**從觀察到的事件重放推導**的 best-effort 結果（原始碼註解自承），會因 `RingBuffer` 容量淘汰最早的 push、observer 掛載前的導航、nested Navigator 多樹混流、`_matches()` 只比對 routeName+widgetType 而失準。而報告裡一個標著「當時的路由堆疊」的欄位，讀者**會當成事實**。錯誤的證據比沒有證據更糟——會照著它推錯方向。
>
> **3. 最致命：它預設因果是單線的。** 快照挑「路由堆疊 + 最後成功的 API」兩個維度，等於預先假定「錯誤的原因就在這兩條線裡」。但真實錯誤往往是**綜合因素**——某個 API 回了非預期空值 ＋ 剛好切到背景 ＋ 前一次 db 寫入未完成。事先挑兩個維度釘上去，反而把注意力鎖死在那兩條線上，漏掉真正的交互作用。**這一點推翻的不是「挑錯維度」，是「挑維度」這件事本身**：完整時間軸不挑，它把所有維度攤平讓排查者自己判斷什麼相關——而那個東西已經存在。
>
> **與 §D3 同病**：兩者都想在 error 旁邊另闢一塊「相關資訊」，但「相關」只有排查的人邊看邊定義得出來，工具定義不了。§D3 用固定時間窗猜、§P2 用固定維度猜，都是猜。
>
> **結論**：移出所有 Phase / Tier，不排程。「error 缺乏上下文」的需求由既有 `mergedTimeline()` 覆蓋。下方原設計保留作決策紀錄。

> **痛點（原文，保留作紀錄）**：error log 或 network failure 發生時，有些**瞬態上下文**事後無法還原——「當時的路由堆疊是什麼」、「最後成功的 API 是哪個」。

* **設計**：
  - 每當捕捉到 error-level entry 時，自動快照 `NavigatorStackResolver.currentStack` 和最後一筆成功 `NetworkEntry`
  - 把快照塞入 `LogEntry.data`（`{'routeStack': [...], 'lastSuccessfulApi': '...'}`）
  - `LogDetailView` 的 Data section 已能渲染 Map——**零 UI 改動**
  - `buildDiagnosticReport` 的 Timeline 條目自然會包含這些 data
* **重用**：`NavigatorStackResolver`（已存在）、`LogEntry.data` Map（已定義）、`KeyValueTable`（已能渲染 Map）
* **品味守則**：快照**讀取既有資料結構**（NavigatorEntry buffer + NetworkEntry buffer），不維護自己的狀態。限制快照頻率（如 debounce 500ms 或只在首次 error 時快照）防高頻 error 場景效能問題。
* ~~**Effort**：low ｜ **排查價值**：⭐⭐⭐⭐⭐~~ → **不排程**，理由見本節開頭否決說明。

> **附帶更正**：原文提到的 `NavigatorStackResolver.currentStack` **這個 API 不存在**——實際只有純函式 `resolve(List<NavigatorEntry> entries)`，不持有狀態、無快取、無 getter。此更正對其他章節仍有效（勿再引用該 API 名稱）。

### §P3. Timeline 書籤 / 標記（Bookmark / Pin）— ✅ 已完成（PR #115）

> **痛點**：QA 重現 bug 時，想在 timeline 上標記「就是這裡出問題」，但匯出報告後，那個關鍵時刻淹沒在幾百筆事件裡。

* **設計**：
  - Timeline 列表項長按 → 標記為 📌 bookmark
  - 匯出報告時 bookmark 條目加 `📌` 前綴，方便 grep
  - Bookmark 作為一個獨立的 `Set<DateTime>` 存在 `_ConsoleTabState` 中（不修改 entry model——好品味：UI 狀態不汙染資料模型）
  - ConsoleTab 加一個 FilterChip「Bookmarks Only」
* **Effort**：low ｜ **排查價值**：⭐⭐⭐⭐

### §P4. 快速複製 Diagnostic Snippet（一鍵複製 cURL + Error Payload）— ✅ 已完成（2026-09-12 · Issue #160 / commit `eef782b`）

> **痛點**：開發者看到 API 失敗後，需要手動從 `NetworkDetailView` 複製 cURL、再從 error response 複製 body、再手動拼成一段完整的 bug report——步驟太多。

* **設計**：
  - `NetworkDetailView` 新增「Copy Diagnostic Snippet」按鈕
  - 一鍵組合：cURL + response status + error body + error type + timestamp → clipboard
  - 格式：Markdown fenced block（直接貼到 GitHub Issue / Slack）
* **重用**：`buildCurl()`、`buildPlainText()`、`share_text.dart`
* **Effort**：low ｜ **排查價值**：⭐⭐⭐
* **🔍 實查現況（2026-08-06）**：**仍未實作**，但既有零件比原估計更完整，effort 應下修為 trivial~low。
  - **已存在且可直接重用**：`network_formatters.dart:101` 的 `buildCurl(entry, redact:)`、
    同檔的 `buildPlainText(entry, redact:)`、`share_text.dart` 的 `shareText()`——三者皆已
    接上 `redactSensitiveData` 旗標，新按鈕沿用即可，不需自行處理遮罩。
  - **已存在的相鄰 UI**：`lib/src/ui/dashboard/tabs/network/network_detail_view.dart:38-50`
    已有 `PopupMenuButton<_ShareAction>` 含三個選項（`curl` / `text` / `share`，enum 定義於 `:13`），
    本項是**在既有選單多加一個 `_ShareAction` 值**，不是新建按鈕；
    `line 170` 的 'Exception Details' section 已備妥 error payload 的呈現面。
    ⚠️ **路徑校正 (2026-08-06)**：此檔曾位於 `ui/dashboard/views/`，現已搬至
    `ui/dashboard/tabs/network/`（`log_detail_view.dart` 同步搬至 `tabs/console/`）。
    本文件其餘處若出現 `views/` 路徑均已過期，動工時以 `tabs/<domain>/` 為準。
  - ⚠️ **第二次路徑校正 (2026-08-23)**：上一則只校正了 **detail view**，但本項要改的另一半 **formatter 不在該目錄**——
    `buildCurl` / `buildPlainText` 實際位於 **`lib/src/utils/network_formatters.dart`**（`:105` / `:136`），
    `tabs/network/` 下只有 `network_detail_view.dart` 一支。本項的寫入路徑因此橫跨兩處：
    `utils/network_formatters.dart`（新增 formatter）+ `tabs/network/network_detail_view.dart`（`:13` enum 加一個值）。
  - **真正缺的只有**：把 cURL + status + error body + errorType + timestamp 組成單一
    Markdown fenced block 的 formatter（`network_formatters.dart` 新增一個函式）。
  - ⚠️ 注意 `diagnostic_report.dart:186` 已記載「固定 3-backtick fence 會被內容中的 fence 打斷」
    的既有教訓，新 formatter 產 fenced block 時沿用該處的處理方式，勿重寫一份。
  - 🔴 **已隨 §P26 完成並升級（2026-09-12 · commit `eef782b` / Issue #160）**：
    實作形式由原構想的「一鍵 cURL + error payload」升級為 `_ShareAction.agentPrompt`（Agent Handoff Prompt）。
    除了 error payload 與 timestamp 外，更納入了同路由歷史與環境狀態，精準對位原需求且已完全整合於
    detail view 選單（`agent_prompt.dart` + `network_detail_view.dart` + `log_detail_view.dart`）。

### §P5. Console Timeline 自動跳轉最新 Error（Jump to Latest Error）— ✅ 已完成（PR #128 · 2026-08-14，隨 §D1 合併落地）

> **痛點**：Timeline 按時序排列（newest first），但最新 error 可能不在最頂（之後有新的 info/debug log 進來）。需要手動滾動找紅點。

* **設計**：
  - ConsoleTab 浮動按鈕（FAB）「⬆ Jump to Latest Error」
  - 掃描 `_filteredTimeline()` 找第一筆 error-level entry 的 index，`ScrollController.animateTo`
  - 無 error 時 FAB 隱藏
* **Effort**：low ｜ **排查價值**：⭐⭐⭐
* **✅ 實作現況（2026-08-14 · PR #128）**：依 2026-07-24 的重排，本節已**併入 §D1 一併落地**——取的是 `ScrollController.animateTo` 捲動零件，入口則改為「過濾生效時點擊某列 → 清過濾 + 捲到該筆」。上方 FAB 設計是合併前的原始構想，**已被合併後的形狀取代，非殘留缺口**（合併理由見 §D1 重新定性 ③）。

### §P6. Dashboard 錯誤計數 Badge（Error Count Badge on Tabs）— ✅ 已完成（`b4846ea` · 2026-08-07）

> **痛點**：Dashboard 底部 tab 沒有任何數字提示。使用者不知道 Network 裡有多少筆失敗、Console 裡有多少筆 error——得逐 tab 點進去看。

* **設計**：
  - Tab label 旁加 `Badge`（Material 3 `Badge` widget）
  - Network tab：顯示 error count（`statusCode >= 400 || error != null`）
  - Console/Timeline tab：顯示 error/warning log count
  - Count 為 0 時隱藏 badge
  - 用 `ValueListenableBuilder` 監聽 buffer 變化，局部重建
* **Effort**：low ｜ **排查價值**：⭐⭐⭐

> **實作現況（`b4846ea` · 2026-08-07 · Issue #122）**：`_BadgeTabLabel` 建於
> `dashboard_modal.dart`，Console 與 Network 兩個 Tab 皆已接上，count 為 0 時隱藏。
> 與原設計的兩處差異：(1) 未用 `ValueListenableBuilder`，改在 `build()` 內即時計算；
> (2) Network count 直接複用 `NetworkEntry.isFailed` 而非原設計的
> `statusCode >= 400 || error != null`——`isFailed` 是「請求是否失敗」的單一真相來源，
> 與 error-summary banner、console 混合時間軸、diagnostic report 共用（該收斂源自 §P7）。
> Console count 刻意只算 log-level error/warning、不含混合時間軸裡的失敗網路請求，
> 避免與 Network badge 重複計數讓兩個數字互相矛盾。

### §P7. Error 高亮強化（Error Visual Enhancement）— ✅ 已完成（PR #101）

> **痛點**：目前 error log 只靠 `StatusColorIndicator` 的小色點區分（實際上 ConsoleTab 用 `TextStyle(color: entry.level.color)` 染文字色），在 500 條 timeline 裡不夠醒目。

* **設計**：
  - error/warning level 的 `_LogEntryRow` 加微妙的背景色（`ListTile` 外包 `Container` + `color: ThemeColor.colorF44336.withValues(alpha: 0.08)`）
  - 網路失敗的 `_NetworkEntryRow` 同理
  - 效果：error 條目帶淡紅底色，一眼從滾動列表中跳出
* **Effort**：trivial ｜ **排查價值**：⭐⭐⭐
* **✅ 實作現況（PR #101 · merge `3ecdf51`）**：與原構想有三處差異，前兩處是**刻意收窄/簡化**，第三處是動工後才浮現的既有缺陷：
  1. **只染 error，warning 不染**——原構想寫「error/warning 都加背景色」，實作決定只染 error。理由：warning 密集的 app 會整片泛黃，反而稀釋掉「跳出來」的效果，違背這項功能的唯一目的。warning 維持橘字不變，已有測試鎖住（`console_tab_test.dart` 斷言 warning 的 `tileColor` 為 null 且文字色為 `LogLevel.warning.color`）。
  2. **用 `ListTile.tileColor`，不外包 `Container`**——原構想的 `Container` 是多餘的：`ListTile` 自帶 `tileColor` 參數，而外包 `Container` 會多一層 widget，且背景色會蓋在 Material 之上、破壞 InkWell 水波紋。alpha 0.08 為半透明，疊在 ambient surface 上合成，深色底自然透上來。
  3. **順帶收斂「網路請求是否失敗」的三份重複判定**（本項才是這次 diff 的主體）：動工時發現該判定在 `network_tab.dart:52`、`diagnostic_report.dart:208`、`network_utils.dart:186` 各手寫一份，且**三份已經漂移**——各漏一種失敗類型（前兩者分別漏 `errorType` / `error`，第三者漏 `errorType`）。新增 `NetworkEntry.isFailed`（`>=400` ∪ `error` ∪ `errorType`）作為單一判定來源，四個消費端統一走它。
  - **一併修掉的既有 bug**：只帶 `errorType` 的傳輸失敗原本**不會產生 Error Summary 群組卡片**，在網路 tab 的錯誤摘要裡靜默消失（`aggregateNetworkErrors` 的判定漏了 `errorType`）。收斂後修正，已加測試鎖住。目前內建的 dio interceptor 一律同時寫 `error` 與 `errorType`，故走不到該分歧；但 `NetworkEntry` 建構式與 `logNetwork()` 都是公開 API，接非 dio 網路層的使用者即可觸發。
  - **未採納的 review 意見兩則**（皆經實測查證後 pushback）：① 建議把 `isFailed` 的 `errorType` 收窄以排除 `cancel`——在本 codebase 是 no-op，因 interceptor 一律同時寫 `error`，`error != null` 那項會先短路；真要處理應在 interceptor 決定記不記，而非在最下游的 getter 加 enum 白名單。② 建議 tint 改走 theme 衍生以支援 dark mode——本 package 全 `lib/` 對 `Brightness`/`ThemeMode` 的引用為 **0**，整套 design system 就是固定 hex token，且半透明 tint 本就會適應底色。

### §P8. 網路請求耗時慢查詢標記（Slow Request Indicator）— ✅ 已完成（PR #111 · Issue #110）

> **痛點**：API 回了 200 但花了 8 秒——不是 error 但確實是問題。目前無法快速識別慢請求。

* **設計**：
  - `NetworkEntry` 的 `duration` 超過可設定閾值（如 3000ms）時，列表項加 🐢 或黃色 `Chip("Slow")`
  - `_ErrorSummaryBanner` 可選顯示慢請求計數
  - 不修改 entry model，純 presentation 層判斷
* **Effort**：trivial ｜ **排查價值**：⭐⭐
* **✅ 實作現況（PR #111）**：與原構想有兩處差異——
  1. **閾值可設定且預設 2s**（非構想舉例的 3000ms）：`kSlowRequestThreshold` 常數被替換為
     `FlutterInspector` 建構式的 `slowRequestThreshold` 參數（commit `5d9cd21`），並在
     `e167954` 補上負值拒絕。NetworkTab 直接把當前閾值顯示在 UI（`>2.0s`），讓使用者
     知道判定條件而不需翻文件。
  2. **標記同時上了兩個 tab**：不只 `network_tab.dart:279-292`，`console_tab.dart:280-293`
     的混合時間軸也套用同一判定（`entry.duration! >= slowRequestThreshold` → `🐢 SLOW`）——
     時間軸是排查主場，只標在 NetworkTab 會讓慢請求在混合流裡消失。
  - **未做**：`_ErrorSummaryBanner` 的慢請求計數。慢請求不是 error，塞進錯誤摘要會混淆兩種語意；
    列表標記已足夠達成「快速識別」的目的。

### §P9. Diagnostic Report JSON 結構化輸出 — 🆕

> **痛點**：目前 `buildDiagnosticReport` 只輸出 Markdown。某些團隊需要結構化 JSON 以便自動化分析（如 CI 報告、Slack bot 解析）。

* **設計**：
  - 新增 `buildDiagnosticReportJson()` 回傳 `Map<String, dynamic>`
  - `ExportReportSheet` 加格式切換（Markdown / JSON）
  - JSON 結構直接映射既有 section，不引入新 schema
* **Effort**：medium ｜ **排查價值**：⭐⭐

---

### 完整優先順序總表

| 優先序 | 項目 | 來源 | Effort | 排查價值 |
|:---:|------|------|:---:|:---:|
| ~~1~~ | ConsoleTab 搜尋 + LogLevel 過濾 — ✅ 已完成（PR #128，與 §P5 合併） | §D1（#5 缺口） | low–med | ⭐⭐⭐⭐⭐ |
| **2** | 錯誤爆發偵測 + 視覺警報 | §P1 新提案 | low | ⭐⭐⭐⭐⭐ |
| ~~3~~ | ~~錯誤上下文快照~~ — ❌ 已否決（2026-07-24，理由見 §P2） | §P2 新提案 | — | — |
| ~~4~~ | 未捕捉例外去重修復 — ✅ 已完成（PR #96） | §D2（#1 缺陷） | low | ⭐⭐⭐⭐ |
| ~~5~~ | ~~Detail View ±5s 同時段側欄~~ — ❌ 已否決（2026-07-24，理由見 §D3） | §D3（#2 做法 A） | med | — |
| ~~6~~ | Timeline 書籤 / 標記 — ✅ 已完成（PR #115） | §P3 新提案 | low | ⭐⭐⭐⭐ |
| **7** | Dashboard 錯誤計數 Badge ✅ 已完成（`b4846ea`） | §P6 新提案 | low | ⭐⭐⭐ |
| ~~8~~ | Error 高亮強化 — ✅ 已完成（PR #101） | §P7 新提案 | trivial | ⭐⭐⭐ |
| ~~9~~ | 快速複製 Diagnostic Snippet — ✅ 已完成（`eef782b` / Issue #160，以 agentPrompt 落地） | §P4 新提案 | trivial–low | ⭐⭐⭐ |
| ~~10~~ | Jump to Latest Error FAB — ✅ 已完成（PR #128，併入 §D1；入口改為點擊過濾結果，FAB 為被取代的原始構想） | §P5 新提案 | low | ⭐⭐⭐ |
| **11** | DatabaseTab 搜尋 / 過濾 | §D4 缺口 | low | ⭐⭐⭐ |
| ~~12~~ | 慢請求標記 — ✅ 已完成（PR #111 / Issue #110） | §P8 新提案 | trivial | ⭐⭐ |
| **13** | Diagnostic Report JSON 輸出 | §P9 新提案 | med | ⭐⭐ |

> **注意：本表為 2026-07-23 的舊排序，已被「下一步實作路徑」的 Tier 分層取代**（重排理由見該節）。
> 此處保留作為決策紀錄，實際動工順序請以 Tier 表為準。狀態欄則兩處同步維護。

---

## 🔭 第五部分：第二輪腦力激盪——開源除錯生態手法 + 效能訊號 + 既有缺陷（2026-07-24 新增）

> 本節出發點：對照 Sentry/Bugsnag（breadcrumbs）、Flipper（多層 plugin 檢視）、Reactotron（tag 過濾 + custom command）等開源除錯生態的具體手法，看哪些能以「零/低新增基建」的方式移植。**先做了二次 codebase 查核**（見下方「查核結論」），結果是：本專案已經把 breadcrumb（`mergedTimeline`）和 alert throttle（`AlertThrottler`）這兩塊地基做完了，開源生態的手法大多是這兩塊的變形；真正缺的是「生命週期 / 連線狀態」這類**本專案從未實作過的 hook 類別**——這些提案的 effort 因此如實標高，不偽裝成「零成本重用」。

### 查核結論（用於判斷下列各項的真實 effort）

| 查核項 | 結論 | 影響 |
|---|---|---|
| `InspectorRegistry` buffer | 固定 log/network/navigator/database 四個，皆 `implements TimestampedEntry`（僅 `timestamp` 欄位） | 新事件來源可直接掛上既有 `mergedTimeline()`，不需新資料管線 |
| `RingBuffer` | 純 FIFO，`capacity` 固定上限，**無** high-water-mark 統計 | 若新提案需要「近期計數」，得自己在 buffer 之外維護滑動視窗，非現成 |
| Rebuild/build 耗時 hook | 全 repo `debugPrintRebuildDirtyWidgets`/`Timeline.startSync`/`SchedulerBinding` **零命中** | rebuild 類提案完全是新建，非移植既有 hook |
| `NetworkNotifier`/`AlertThrottler` | 目前綁死「單一持續更新通知」；`AlertThrottler` 本身通用但只被 `NetworkNotifier` 私有持有，非共用單例 | §P1 錯誤告警要用系統通知，得先做 §P13 的重構才能複用節流邏輯 |
| `LogEntry.data`/`NetworkEntry` 欄位 | `data: Map<String,dynamic>?` 已存在；`NetworkEntry` **無**連線狀態欄位 | 上下文快照類提案（如 §P2）可直接塞 `data`，零 schema 變更；連線狀態則要新欄位 |
| redaction pipeline | 只作用於 `NetworkTab`/`NetworkDetailView`/匯出格式化；`LogEntry.data`、`DatabaseEntry`、`NavigatorEntry`、`dio_interceptor` 存入 buffer 的原始資料**完全未遮罩**；`log_detail_view.dart` 拿到 `redactSensitiveData` flag 但內部從未使用 | 見 §D5——查核屬實，但**已決定不排程修復**（debug 工具以資訊完整為先），既有實作保留不動 |
| App 生命週期 hook | `AppLifecycleState`/`WidgetsBindingObserver` **零命中** | §P14 是全新地基，非移植 |
| pubspec 相依 | 無 `connectivity_plus`/`battery_plus`/`device_info_plus` | §P12 需要新相依，非「已在相依」的低成本項 |

### ~~§D5. Redaction 涵蓋缺口（既有缺陷，非新功能）~~ — ❌ 不排程（2026-07-24）

> **決策（2026-07-24）**：查核所述的涵蓋缺口屬實，但**不排入開發**。既有 redaction 實作**保留原樣、不動**，本節保留作為查核紀錄。
>
> **🔁 重新檢視（2026-10-16）：維持不排程。** 第八部分比對時發現本節理由的前提「使用者在自己的 debug build 看自己的資料」已有三處動搖：README 建議把 kit 嵌入 release build 當 QA 入口、§P27 自述場景為「QA 的手機、release-ish build」、§P26 agent prompt 新增把內容貼給外部 LLM 的出口。經使用者裁決**維持原判、不重開**。重開時的候選清單（URL query 遮蔽、補常見憑證 header、Bearer／JWT 文字遮蔽、body 遮蔽不建議）保留於第八部分 §Z6 備查；其中 URL query 一項另有既存的標準不一致：`buildNetworkOneLiner` 會藏 query，同份報告的 `buildPlainText` 卻明碼輸出。
>
> **理由**：`flutter_inspector_kit` 是 debug 工具，使用者是在自己的 debug build 裡看自己的資料——**除錯時資訊越詳細越好**。遮罩 header、遮罩 `LogEntry.data`，只會變成排查的絆腳石：想複製一段 curl 重現問題，結果 `Authorization` 是 `***`，還得回頭翻程式碼撈真值。這是為了「理論上的安全」增加真實的排查摩擦，與本文件「解決真實問題，不解決臆想威脅」的一貫判準相違。
>
> 因此「補齊涵蓋範圍」的方向被否決；既有的 `redactSensitiveData` 與 `redactHeaders()` 維持現狀（不擴大、也不移除），下方現況盤點與修復方向僅供未來若有需求時參考。

**現況（保留作查核紀錄）**：`redactSensitiveData`（`FlutterInspector` 建構參數，預設 `true`）目前的涵蓋範圍：

- ✅ `NetworkTab`、`NetworkDetailView`、`network_formatters.dart`（curl / 純文字匯出）：header 經 `redactHeaders()` 遮罩 `authorization`/`cookie`/`set-cookie`/`x-api-key`
- ❌ `LogEntry.data`：任何人透過 `inspector.log(data: {...})` 塞進去的 Map，原封不動存進 `RingBuffer`，UI 直接用 `KeyValueTable` 渲染，**無遮罩**
- ❌ `DatabaseEntry`、`NavigatorEntry`：完全未接 redaction
- ❌ `dio_interceptor.dart`：存進 buffer 的 `NetworkEntry` 本體是**明碼**，`redactHeaders()` 只在**顯示/匯出當下**現算，buffer 裡的原始資料從頭到尾未過濾
- ❌ `log_detail_view.dart`：`ConsoleTab` 有把 `redactSensitiveData` flag 一路傳進 `LogDetailView`，但該 view **內部從未讀取這個參數**——傳了等於沒傳，是一個「看起來接了線、實際上斷路」的死接線

**風險**：body 從未被 redaction 覆蓋（只有 header），且 `LogEntry.data` 若被用來記錄使用者輸入（表單欄位、token、PII）會完整落在 Console 明碼顯示，`redactSensitiveData: true` 給人的保護假象比實際涵蓋範圍大。

**~~建議~~（已否決，保留作紀錄）**：原提議獨立開 bug issue，修復方向兩選一：
1. ~~補齊 `LogDetailView` 對 `redactSensitiveData` 的實際使用（最小修復，對齊「傳了就要用」）~~
2. ~~若要根治，redaction 應移到 **entry 存入 buffer 前**而非顯示時現算——即在 `LogInspector.add()` / `DatabaseInspector.add()` 等入口統一過濾，讓「buffer 裡的資料本來就是安全的」，而非依賴每個 view 各自記得呼叫~~

* ~~**Effort**：low（方案 1）/ medium（方案 2，牽動四個 inspector 的 add 入口）｜**風險等級**：🔴~~ → **不排程**，理由見本節開頭決策說明。

> **殘留待議（不阻塞、非本次範圍）**：`log_detail_view.dart` 收下 `redactSensitiveData` flag 卻從未讀取，屬「接了線但斷路」的死參數。與遮不遮罩的取捨無關，純粹是程式碼整潔問題——未來若順手可移除該參數傳遞，但**不因此排程任何工作**。

### §P10. Rebuild 異常偵測（Excessive Rebuild Guard）— ❌ 已取消（2026-08-14）

> **痛點**：`setState` 迴圈、`ChangeNotifier` 誤觸發、`AnimatedBuilder` 忘記傳 `child` 這類 bug，症狀是「某個 widget 瘋狂重建」，但現有排查鏈完全看不到——這類 bug 現在只能靠 DevTools 的 Performance View 肉眼抓，跟本文件「排查」主軸脫節（DevTools 那是效能剖析，不是錯誤排查）。

* **先拆穿一件事**：這不是 anti-feature #1（完整 Profiler）的翻版。Profiler 回答「哪裡慢」，這裡回答「這個 widget 是不是在不正常地狂建」——是一個**離散的 bug 信號**（超過閾值 → 一筆 log），不是連續的效能剖析面板。
* **好品味設計（關鍵洞察）**：
  > Flutter 沒有「任意 widget rebuild 完成」的全域回呼（`debugPrintRebuildDirtyWidgets` 是 debug-only 全域旗標且直接 print，不分 widget、不進 buffer）。所以這**做不到自動偵測**，只能是 opt-in per-widget 的輕量 mixin——這和本文件其他功能「app 層級一個 flag 全開」的接線模式不同，必須誠實標注。
  - 提供 `RebuildGuardMixin`（`State` mixin），內部維護一個 `List<DateTime>` 滑動視窗（`RingBuffer` 沒有「近 1 秒內筆數」語意，這裡是新邏輯，非重用）
  - `build()` 開頭呼叫 `guardRebuild()`：清掉視窗外的舊時間戳、加入當前時間戳，超過閾值（預設 20 次/秒，可設定）→ `inspector.log('Excessive rebuild: $runtimeType (${count}x/1s)', level: LogLevel.warning)`
  - 同一個 widget 連續超標只記一次，冷卻期（如 5 秒）後才能再觸發——避免真的在狂建的 widget 洗版 Console
* **重用**：`inspector.log()`、`LogLevel.warning`。**不重用**：`RingBuffer`（語意不合，滑動視窗需要「移除視窗外的舊項」而非「滿了才淘汰最舊」）。
* **品味守則**：mixin 是**症狀偵測器**，不是效能分析——不記錄耗時、不記錄呼叫堆疊、不分帳每幀花費。開發者主動選擇要監控哪些 widget（通常是懷疑有問題的那幾個），不是全 app 插樁。
* **Effort**：low（邏輯本身簡單）但**接線成本非零**——需要開發者手動幫可疑 widget 加 mixin，不是一個 `flag: true` 就全解決；這點要在 README 講清楚，避免被誤期待成自動偵測。
* **排查價值**：⭐⭐⭐（見效但受眾窄：只有「懷疑某 widget 有 rebuild bug」時才會主動用）

### §P11. 多告警類型重構 NetworkNotifier（§P1 的後端支撐）— ✅ 已完成（隨 §P24 落地 · Issue #156 · 2026-09-06）

> **✅ 落地更新（2026-09-06）**：本重構已隨 **§P24 Crash 系統通知**一併完成。
> 下方「應與 §P1 綁定排程」的結論**已過時**——§P1 並非本重構的唯一消費者，
> §P24 同樣依賴它，且先一步動工。實際落地範圍與本節設計一致：
> `_notificationId` / `_channelId` / `_channelName` 已參數化為 `final` 實例欄位，
> 新增 `NetworkNotifier.crash()` 具名建構式，`showOrUpdate()` 公開簽章不變、
> 既有測試零修改（34 tests 未改動即全綠）。
> **§P1 若日後動工，本前提已就緒，無需重做。**

> **痛點**：§P1「錯誤爆發偵測」設想用既有系統通知基建做背景告警，但查核發現 `NetworkNotifier` 目前寫死「單一持續更新通知」（固定 notification id + channel）。**⚠️ 實查校正（2026-08-23）**：原句後半「`AlertThrottler` 是它的私有欄位，不是共用元件」**已過時**——`network_notifier_io.dart:19,22` 已支援建構式注入（`AlertThrottler? throttler`，預設 `?? AlertThrottler()`），`_web` 分支簽章一致，持有關係無需再動。**本項真正剩餘的缺口只有 `:31` `_notificationId` 與 `:33` `_channelId` 兩個私有常數的參數化**，effort 應由 low 下修為 trivial~low。§P1 若直接動工會被迫在 `NetworkNotifier` 內部長出 if/else 分支去區分「網路摘要」與「錯誤爆發」兩種通知語意——這正是「特殊情況」的壞味道。

* **好品味設計**：
  > 把「一則通知」抽象成 `id` + `channel` 兩個參數，`NetworkNotifier` 變成這個通用能力的其中一個**呼叫者**，而非通知邏輯本身的擁有者。
  - ~~`AlertThrottler` 改由呼叫端各自持有一份實例，而非塞在 `NetworkNotifier` 內部~~ — ✅ **已具備**（2026-08-23 實查）：建構式已可注入，§P1 的錯誤告警直接傳入自己那份即可，無需改動
  - 新增輕量的 `InspectorNotificationChannel`（或直接是幾個具名常數：`networkChannelId`/`errorAlertChannelId`），讓 `flutter_local_notifications` 的初始化一次註冊多個 channel
  - `NetworkNotifier.showOrUpdate()` 簽章不變（既有呼叫者零修改），只是內部改用參數化的 channel id
* **重用**：`AlertThrottler`（邏輯零修改，只改持有關係）、`flutter_local_notifications` 初始化流程、`_io`/`_web` 平台分支模式
* **品味守則**：這是**重構**不是新功能——目的是讓 §P1 能落地時不必重新發明節流器，也不必在通知模組裡塞 if/else 分special-case。若 §P1 最終不做，這項重構本身沒有獨立存在的理由，**應與 §P1 綁定排程**，不要單獨動工。
* **Effort**：~~low~~ → **trivial~low**（2026-08-23 實查下修，理由見痛點段的校正註記）｜**排查價值**：⭐⭐⭐（本身無直接排查價值，純粹是 §P1 的解鎖前提）

### §P12. 離線/斷網事件標記（Connectivity Marker）— 🆕 需新相依，謹慎評估

> **痛點**：網路請求失敗時，`NetworkDetailView` 已能分辨「傳輸層失敗 vs server 錯誤回應」（§4/#4 已完成），但**看不出「當下裝置本身是否離線」**——開發者仍得自己推敲「是我家 wifi 斷線，還是 server 真的掛了」。

* **先問三個鐵律問題**：
  1. **真實問題？** 部分真實——`DioExceptionType.connectionError` 已經間接透露「連不上」，多數情況這已經夠用；「裝置離線」是連線失敗一堆根因裡的**一種**，不是排查鏈上獨缺的一塊拼圖。
  2. **更簡單的方法？** 有：§4 的 `errorType` 分類已經覆蓋大部分情境，若要更精確，讓開發者自己在 error log 的 `data` 塞一筆 connectivity 資訊（用既有 `LogEntry.data`）比引入新相依更便宜。
  3. **會破壞什麼？** 新增 `connectivity_plus` 相依會擴大套件的 transitive dependency surface，且與本文件「零新相依」的一貫品味守則衝突。
* **判斷**：**效益不足以蓋過新相依的成本**，傾向不做。若真要做，正確的落地方式是**文件化的整合模式**（README 教學：使用者自行監聽 `connectivity_plus` 的 stream，在斷網時 `inspector.log('Device offline', level: warning)`），而非套件內建功能——這與 anti-feature #7「不直接相依 webview 套件」的判斷邏輯一致：讓消費端自己選要不要引入。
* **Effort**：若做 low（單純轉發事件）；若走「文件化模式」則 trivial（只寫 README）｜**排查價值**：⭐⭐（多數場景已被 §4 覆蓋）
* **建議**：不列入 Phase Plan，改為 README 補充一段「離線排查食譜」，成本最低且不违反零新相依守則。

### §P13. App 前景/背景切換標記（Lifecycle Marker）— ✅ 已完成（PR #100 · 2026-07-24 合入 main，merge `c616482`）

> **痛點**：崩潰或異常網路行為，若發生在 app 被切到背景的瞬間（iOS/Android 對背景 app 的資源限制、被系統 kill 前的緊急回收），這個「當下處於什麼生命週期狀態」的 context 現在完全沒被記錄——Sentry 等工具的 breadcrumb 預設就包含這個維度。

* **好品味設計**：
  > 生命週期切換本身**就是一條 log**，比照 §1 未捕捉例外的做法——不新增資料模型，轉成一筆 `LogEntry`。
  - `FlutterInspector` 新增可選建構參數 `captureLifecycleEvents`（default **off**，比照 `captureUncaughtErrors` 的保守慣例）
  - 內部用 `WidgetsBindingObserver.didChangeAppLifecycleState` 掛勾，`resumed`/`paused`/`inactive`/`detached` 各轉一筆 `LogLevel.info` 的 `LogEntry`（訊息如 `App lifecycle: resumed`）
  - 崩潰發生時，Timeline 上崩潰事件前最近一筆 lifecycle log 就是「當下 app 是否在前景」的答案——**免費疊加**在既有 `mergedTimeline()` 上，不需要額外的側欄或 UI
* **重用**：`inspector.log()`、`mergedTimeline()`、`LogLevel.info`
* **品味守則**：跟 §1 一樣「chain 不覆蓋」——`WidgetsBindingObserver` 用 `add`/`remove` 註冊，不霸占宿主 app 唯一的 observer 名額（Flutter 允許多個 observer 並存，天生不衝突，不像 `FlutterError.onError` 需要手動 chain）。
* **Effort**：low ｜**排查價值**：⭐⭐⭐⭐（崩潰報告新增一個免費維度，成本低價值不錯）
* **✅ 實作現況（PR #100 · v1.7.1 之後）**：新增 `LifecycleHandler`（`lib/src/core/lifecycle_handler.dart`，`with WidgetsBindingObserver`）+ `captureLifecycleEvents` 建構參數（default off）。與原構想的兩處**刻意深化**：
  1. **`detach()` 一併移除 observer，不沿用 error hooks 的「不 teardown」**——這是實質差異：`FlutterError.onError` 是單一 slot（還原會幹掉宿主後裝的 handler），而 `WidgetsBindingObserver` 是一個 list，`removeObserver(this)` 只移除自己。能乾淨移除就該乾淨移除。
  2. **message 尾巴附加當前 top-most page**（使用者實測回饋後追加）：`App lifecycle: resumed · HomePage (/home)`。home/back 頻繁切換時純狀態名會被洗頻，附上頁面才不用跳 Navigator tab 對時間戳。來源走既有 `NavigatorStackResolver.resolve(navigatorEntries).first`（純函式重播、零新資料管線），**推不出來時省略尾巴而非硬掰**——避免把 best-effort 推導值當事實（這正是 §P2 被否決的核心教訓，用「省略而非猜測」避開同一個坑）。只取型態 + path，不帶 `arguments`（PII/大量資料風險）。`data` 仍維持 `null`。
  - **耦合邊界**：`LifecycleHandler` 只收 `String? Function()? topPageLabel` callback，不持有 registry/resolver；resolve 邏輯留在 `FlutterInspector._currentTopPageLabel()`。handler 仍是「症狀記錄器」。
  - 完整設計判斷（`hidden` 納入、observer teardown、`data` map、top-page 追加）見 [`docs/features/2026-07-24-app-lifecycle-marker.md`](../features/2026-07-24-app-lifecycle-marker.md) 與 [`docs/plans/2026-07-24-app-lifecycle-marker.md`](../plans/2026-07-24-app-lifecycle-marker.md)。

### §P14. Breadcrumb 式自訂標記事件（`inspector.mark()`）— ⚠️ 降級（2026-07-24）

> **降級判斷（2026-07-24）**：`mark()` 與 `log()` **功能上沒有差別**——同一個 `LogEntry`、同一個 buffer、同一條 timeline、連 level 都是 info，差別只在 `data` 裡多一個固定 flag。它**沒有往時間軸加任何新資訊**：§P13 加的是「當時在前景還背景」這種原本拿不到的維度，`mark()` 加的只是「這筆 log 長得不一樣」——**是渲染差異，不是資訊差異**。
>
> 因此它不屬於「服務因果推斷」的那一批，應與 §P7 Error 高亮同列（標記已有資訊）。而且比 §P7 更弱：§P7 標的 error 是工具自己判斷得出來的，`mark()` 標的「這很重要」得靠人記得呼叫。
>
> **更關鍵**：為此新增一個公開 API 不划算。公開 API 有維護、文件、breaking change 成本，而想要的效果（timeline 上顯眼）有兩個更便宜的達成方式：① 約定 `log('📍 CHECKOUT_START')`，**零程式碼、現在就能用**；② §P7 高亮機制做完後，讓它一併認 `data` 裡的任意 flag。這與 anti-feature #6「為不存在的區別打補丁」是同一個毛病的輕量版。
>
> **結論**：移出優先序列，**與 §P7 綁定或直接被 emoji 約定取代**。若 §P7 完成後覺得約定夠用，本項永不需實作。下方原設計保留作紀錄。
>
> **§P7 完成後的現況（2026-07-25）**：高亮機制已存在於 `console_tab.dart`（`_kErrorRowTint` + 各 Row 的 `tileColor` 判斷），本項若要做，只需讓該判斷多認一種 `data` flag，**不需要新的公開 API**。在有人實際反映 `log('📍 …')` 的 emoji 約定不夠用之前，維持不排程。

> **痛點**：開發者常常想在「關鍵業務流程節點」主動留一個標記（如「進入結帳流程」「使用者按下送出」），現在只能用 `inspector.log()` 硬湊，跟一般 info log 混在一起，排查時不容易在 Timeline 裡一眼認出「這是我特意標的節點」還是「隨手印的訊息」。

* **先問**：這是不是只要教「約定成俗」就好，不用加新 API？—— **多數情況是**，`inspector.log('CHECKOUT_START')` 已經能用。但缺一個**視覺上可辨識**的標記慣例，容易被 100 筆 info log 淹沒。
* **好品味設計（最小化）**：
  > 不新增 entry model、不新增 buffer。`mark()` 就是 `log()` 的一層薄語法糖，只是**固定一個可辨識的 level 或 data 標記**，讓 Console/Timeline 的 UI 能選擇性高亮。
  - `inspector.mark(String label)` → 內部呼叫 `log(label, level: LogLevel.info, data: {'_marker': true})`
  - ConsoleTab 對 `data['_marker'] == true` 的條目加一個視覺區分（如 📍 前綴或不同底色，做法比照 §P7 Error 高亮強化的機制）
  - 完全不影響 `buildDiagnosticReport`——marker log 一樣進 `## Timeline`，`_marker` data 自然可見
* **重用**：`inspector.log()`、`LogEntry.data`（零新欄位）、§P7 **已實作**的高亮機制（PR #101，同一套 presentation 層判斷邏輯，這裡多一種 badge）
* **品味守則**：`mark()` 就是 `log()` 的殼，**不要**為了「聽起來像獨立功能」而新增 `MarkEntry` 模型或新 buffer——那是為不存在的區別打補丁（同 anti-feature #6 的判斷邏輯）。
* **Effort**：trivial ｜**排查價值**：⭐⭐⭐（小成本、體驗改善，錦上添花類）

### §P15. 鍵值儲存檢視器（Key-Value / SharedPreferences Browser）— ✅ 已完成（PR #137 · 2026-08-22）

> **📌 2026-08-22 結案（issue #136 / PR #137 已合併）**：落地形式與本提案有一處關鍵差異——
> **實作為獨立的 Storage tab，而非併入 Database Tab**。改動理由：區分「資料存在哪個引擎」
> 本身就是排查資訊，RD 需要這個訊號，混在同一個 tab 會模糊它。
>
> 這個歸屬改變同時**消滅了提案沒預見的一個設計難題**：若併入 Database Tab，
> `DropdownButton<DatabaseBrowserSource>` 的泛型型別容不下第二種介面，而既有測試
> （`database_tab_test.dart:114/121/151`）把該泛型寫死在斷言裡，任何上層抽象都會讓它們全紅。
> 獨立 tab 後 `database_tab.dart` 一行未改，難題不是被解決而是被取消。
>
> 其餘設計均如提案落地：`KeyValueBrowserSource` host-injection 介面（第四次複用該 pattern）、
> 零新相依（`pubspec.yaml` diff 為空）、寫入須二次確認並自動記 `info` log。
> 稽核 log 的值在 `redactSensitiveData` 為 true（預設）時遮蔽——log 會經
> `buildLogPlainText` 進入剪貼簿與分享，而 KV source 可能是 secure storage。

> **痛點**：Database Tab 已提供 SQLite / ObjectBox 的表格瀏覽，但實務上 QA 遇到「卡在某個畫面」「登入異常」「功能開關失靈」時，90% 的根因是 `SharedPreferences` 或 `FlutterSecureStorage` 裡的 Token、Feature Flag、快取 Key 爛掉了——而這些鍵值儲存**完全沒有任何 in-app 檢視手段**。目前 QA 唯一的選項是請開發者拉 adb shell / 解壓 sandbox，然後手動翻 XML 或 SQLite，完全不具即時排查能力。

* **先問三個鐵律問題**：
  1. **真實問題？** 100% 真實。「Token 過期但本地快取沒清掉導致 401 循環」「Feature flag 卡在錯誤狀態導致 UI 空白」是日常回報的常態。Database Tab 做了 SQLite 但漏了 SharedPreferences，是一個真實的盲區——兩者都是「本地持久化狀態」，只是儲存引擎不同。
  2. **更簡單的方法？** 沒有。`SharedPreferences` 不像 SQLite 可以用現有的 `DatabaseBrowserSource` 接入——它不是表格式的結構化資料，是扁平的 key-value 對，需要不同的介面抽象。但**設計模式完全可以複用**：`DatabaseBrowserSource` 的 host-injection pattern（套件提供介面、消費端注入實作）已驗證三次（`DiagnosticInfoSource`、`DatabaseBrowserSource`、`WebViewBridgeAdapter`），第四次不需要新發明。
  3. **會破壞什麼？** 不會。新增可選建構參數（`keyValueSources`）+ 新介面 + 新 UI section。**既有 Database Tab 的行為零改動**。

* **好品味設計（核心洞察）**：
  > SharedPreferences 就是一個「只有一張表、column 是 key/value/type」的 database。不需要另起爐灶——它的 UI 歸到 Database Tab 或獨立為 Storage Tab 皆可（傾向前者，避免 tab 膨脹），差別只在資料來源不同。
  - **新增介面 `KeyValueBrowserSource`**（鏡射 `DatabaseBrowserSource` 的 host-injection 慣例）：
    ```dart
    abstract class KeyValueBrowserSource {
      String get name; // e.g. 'SharedPreferences', 'SecureStorage'
      Future<List<KeyValueEntry>> listAll();
      Future<void> setValue(String key, Object value);
      Future<void> remove(String key);
      Future<void> clear();
    }
    ```
  - `KeyValueEntry`：`@immutable` 資料類（`key: String`, `value: Object?`, `type: String`——`String`/`int`/`double`/`bool`/`List<String>`）
  - **消費端實作（README 範例，非套件內建）**：
    ```dart
    class SharedPrefsBrowserSource implements KeyValueBrowserSource {
      SharedPrefsBrowserSource(this._prefs);
      final SharedPreferences _prefs;
      @override String get name => 'SharedPreferences';
      @override Future<List<KeyValueEntry>> listAll() async { /* _prefs.getKeys() → map */ }
      @override Future<void> setValue(String key, Object value) async { /* _prefs.setXxx */ }
      @override Future<void> remove(String key) async { _prefs.remove(key); }
      @override Future<void> clear() async { _prefs.clear(); }
    }
    ```
  - **註冊方式**對齊 `DatabaseBrowserSource`：
    ```dart
    final inspector = FlutterInspector(
      navigatorKey: navigatorKey,
      keyValueSources: [SharedPrefsBrowserSource(prefs)],
    );
    // 或動態
    inspector.registerKeyValueSource(SharedPrefsBrowserSource(prefs));
    ```
  - **UI**：Database Tab 的 source dropdown 擴充為同時列出 `databaseSources` 與 `keyValueSources`（以 group header 區分），選中 KV source 時切換為 key-value 列表視圖（搜尋 + 篩選 type + **inline 編輯 / 刪除 / 清空**）
  - **寫入操作**：KV 與 DB 的核心差異在於 KV **需要寫入能力**（修改 value、刪除 key、清空全部）。這是刻意的——QA 的真實需求是「把 Token 清掉重現全新狀態」「手動把 Feature Flag 改成 true 觸發隱藏功能」，唯讀的檢視器只解決一半問題。寫入操作須加二次確認（`AlertDialog`），且每次寫入自動生成一筆 `LogLevel.info` 的 Console log（`KV write: [source] key=xxx → value`），讓改動有跡可循。

* **重用**：`DatabaseBrowserSource` 的 host-injection 架構模式、`DatabaseTab` 的 source dropdown + `DropdownButton` UI、`_SearchBar` 元件、`KeyValueTable`（已能渲染 Map）、`inspector.log()` 記錄操作。
* **品味守則**：
  - **零新相依**：套件不引入 `shared_preferences` 或 `flutter_secure_storage`，消費端自行注入——與 `DatabaseBrowserSource`（不引入 `sqflite`）、`DiagnosticInfoSource`（不引入 `device_info_plus`）、`WebViewBridgeAdapter`（不引入 webview 套件）完全一致。
  > **2026-12-03 例外**：`DiagnosticInfoSource` 已不再是零相依的例子：套件改為直接依賴 `device_info_plus`／`package_info_plus`，在宿主未注入時提供內建預設 source。理由與取捨見 `docs/features/2026-11-29-platform-environment-snapshot.md` §10.6；`DatabaseBrowserSource`、`KeyValueBrowserSource`、`WebViewBridgeAdapter` 等其他注入介面仍維持零相依。
  - **不加第五個 Tab**：KV 檢視器歸入 Database Tab（或重新命名為 Storage Tab），不膨脹底部導航——tab 數量已經在臨界值，再加就得做 scrollable tab bar，偏離「簡潔」原則。
  - **寫入操作加 log 追蹤**——debug 工具自己改了本地狀態卻不留痕跡，那就是 observer effect 的反面教材。
* **Effort**：medium（新介面 + 新 UI section + README 範例）｜ **排查價值**：⭐⭐⭐⭐⭐（QA 排查「狀態卡住」問題的最高 ROI 工具，是目前排查鏈唯一缺少的「本地狀態可視化 + 可操作」能力）
* **影響範圍**：
  - 新增：`lib/src/models/key_value_browser_source.dart`（介面 + `KeyValueEntry`）
  - 修改：`lib/src/core/flutter_inspector.dart`（新建構參數 + `registerKeyValueSource`）
  - ~~修改：`lib/src/ui/dashboard/tabs/database_tab.dart`（source dropdown 擴充 + KV 列表視圖）~~
    → **實際為零改動**：改採獨立 Storage tab 後不需擴充既有 dropdown
  - ~~新增：`lib/src/ui/dashboard/tabs/database/key_value_view.dart`~~
    → 實際為 `lib/src/ui/dashboard/tabs/storage_tab.dart`（升為 tab 根 widget，與 `database_tab.dart` 平級）
  - 實際另需：`lib/src/ui/dashboard/dashboard_modal.dart`（條件性掛載 Storage tab，追加於尾端以維持 index 契約）
    與 `lib/src/ui/widgets/confirm_dialog.dart`（本專案首個 dialog，供三種寫入操作共用）
  - README：SharedPreferences / FlutterSecureStorage 兩套接線範例

---

### 第二輪優先順序建議

| 優先序 | 項目 | Effort | 排查價值 | 備註 |
|:---:|------|:---:|:---:|------|
| ~~1~~ | §P13 App 前景/背景切換標記 — ✅ **已完成（PR #100）** | low | ⭐⭐⭐⭐ | 免費疊加在既有 Timeline，性價比最高；額外附加 top-most page（型態 + path）解洗頻問題 |
| ~~2~~ | ~~§P10 Rebuild 異常偵測~~ | ~~low（但需使用者接線）~~ | ~~⭐⭐⭐~~ | ❌ 已取消——價值太窄，opt-in per-widget 接線成本與收益不成比例 |
| ~~**3**~~ | ~~§P11 NetworkNotifier 重構~~ | ~~low~~ | ⭐⭐⭐（解鎖 §P1） | ✅ **已完成**（隨 §P24 落地，Issue #156）——原「與 §P1 綁定」的結論已過時，§P24 才是先動工的消費者 |
| **4** | **§P15 鍵值儲存檢視器（KV Browser）** | medium | ⭐⭐⭐⭐⭐ | **2026-08-14 新增**。QA 排查「狀態卡住」問題的最高 ROI 工具；host-injection pattern 第四次複用，零新相依 |
| — | ~~§P14 Breadcrumb 標記 `inspector.mark()`~~ | trivial | — | **降級不單獨排程**：與 `log()` 無功能差異，是渲染差異非資訊差異；與 §P7 綁定或直接用 emoji 約定取代（見 §P14） |
| — | ~~§D5 Redaction 涵蓋缺口修復~~ | — | — | **不排程**：debug 工具應資訊越詳細越好，遮罩是排查絆腳石；既有實作保留不動（見 §D5） |
| — | §P12 離線/斷網事件標記 | — | ⭐⭐ | **不建議做**：改寫入 README 作為整合食譜，避免新相依 |

---

## 🌐 第六部分：開源除錯與日誌生態套件全面評估與整合策略（2026-08-28 新增）

> **評估背景**：
> 針對 Flutter 社群主流的除錯與日誌開源生態套件（涵蓋 ducafecat 推薦清單與 pub.dev 頂級庫共 20+ 套件）進行全面盤點與架構評估。
> 評估遵循 Linus Torvalds 的實用主義哲學與「好品味」準則，以四項嚴格維度衡量：
> 1. **架構相容性 (Architecture Compatibility)**：能否原生適配 `RingBuffer` O(1) 記憶體寫入、`TimestampedEntry` 統一契約、`mergedTimeline()` 跨層歸併時序軸與 Host-Injection 模式。
> 2. **輕量與效能零負擔 (Lightweight & Performance Zero-Cost)**：零/極少外部相依、零磁碟污染（無 blocking I/O / SQLite 寫入）、無 PII 隱私外洩風險、零 GC 抖動與 WASM 相容。
> 3. **UI/UX 視覺呈現品質 (Visual Presentation & Ergonomics)**：Material 3 風格、彩色日誌等級標籤、堆疊折疊、可折疊 JSON 樹狀檢視器、因果跳轉定位、暗黑/明亮主題相容。
> 4. **社群活力與穩定度 (Community Activity & Long-term Stability)**：pub.dev 評分、維護活躍度、Flutter 3.35+ / Dart 3 / WASM 支援度。

### 1. 套件生態原型分類與綜合評估

我們將所有評估的 20+ 套件按「核心架構原型 (Archetype)」歸納為六大類別：

#### 原型一：全功能應用內除錯套件 (All-in-One In-App Debug Suites)
* **包含套件**：`talker_flutter` (`talker` v5.2.0), `alice` (v2.0.0) / `alice_lightweight` (v3.11.0) / `chucker_flutter` (v1.9.2) / `requests_inspector` (v5.5.1), `cr_logger`, `flutter_ume`, `logarte` (v1.5.0), `ispect` (v7.2.0), `let_log`, `flutter_debug_overlay`, `fconsole`。
* **深度特性剖析**：
  - **`talker_flutter`**（最新 v5.2.0，Likes: 755+，Popularity: 98%）：目前社群最成熟的綜合日誌與監控套件（v5.2.0 補齊 `DioException.badCertificate` / `connectionError` 細部處理、Riverpod 3 支援與 Web 自訂輸出）。優點是擁有強大的日誌格式化、UI 介面、豐富的擴充外掛（`talker_bloc_logger`, `talker_dio_logger`, `talker_riverpod_logger` 等）與自訂 Observer。缺點是其 UI 與日誌體系強綁定，預設日誌歷程儲存模型較重，若全面引入會與本 kit 的 `RingBuffer` 和 `Timeline` 地基造成概念重複與架構重疊。
  - **`alice` (v2.0.0) / `alice_lightweight` (v3.11.0) / `chucker_flutter` (v1.9.2) / `requests_inspector` (v5.5.1)**（Likes: 316 / 500+ / 200+）：專注於 HTTP/Dio/GraphQL 網路請求攔截與視覺化檢視（含 cURL 匯出、通知快捷、回應格式化）。其中 `alice` 在 v2.0.0 完成重大模組化重構（拆出 `alice_dio`、`alice_http`，並將系統通知拆為獨立套件 `alice_notification` 以解除核心對 `flutter_local_notifications` 的強綁定，另新增 `showOverlayBubble` 內建浮球、攝入期脫敏 `AliceRedactionConfig` 與 `ext.alice.*` DevTools VM 擴充）；`alice_lightweight` v3.11.0 則為零原生依賴的純 Dart 分支（近期修復 iOS 26 / iPad 分享錨點崩潰）；`requests_inspector` v5.5.1 雖支援 GraphQL 與 Multipart 檢視，但綁定 `shake` (`sensors_plus`) 原生插件且內建侵入式 Request Stopper / Mocking（撞 AF#4）。整體而言，此類套件僅涵蓋網路層，缺乏跨層時序整合，且 `chucker_flutter` 全量寫入 `SharedPreferences` 有嚴重 I/O 卡頓。
  - **`cr_logger`**（Likes: 48）：提供搖一搖呼出、網路/日誌/堆疊整合，但 UI 偏客製化、非標準 Material 3，且程式碼擴充性有限。
  - **`flutter_ume`**（字節跳動，Likes: 121）：外掛式除錯平台（Kit 概念），但套件拆分過碎（10+ kits，如 `flutter_ume_kit_ui`, `flutter_ume_kit_device`, `flutter_ume_kit_console`）、重度依賴反射與 Widget Tree 遍歷，近年維護放緩（已歸檔），且與現代 Flutter 3.35+ / WASM 相容性欠佳。
  - **`logarte`**（最新 v1.5.0，Likes: 213）：輕量級 App 內懸浮日誌與網路監控，UI 簡潔但功能較陽春，缺乏資料庫與生命週期觀測與因果時間軸。
  - **`ispect`**（最新 v7.2.0）：已從早期 Talker 封裝演進為獨立的模組化 monorepo（`ispect`、`ispectify`、`ispectify_dio`、`ispectify_http`、`ispectify_ws`、`ispectify_db`、`ispect_jira`），內建的雙元件間距標尺與觸控放大鏡已由本專案借鏡並重構幾何演算法落地（§P36、§P37），其 v7.1.0 對敏感鍵誤遮布林/效期欄位的修正亦啟發本專案 §P45。至於 **`let_log` / `fconsole` / `flutter_debug_overlay`** 則仍為簡單 Console Overlay，缺乏獨立架構優勢。

#### 原型二：純日誌框架與終端格式化工具 (Logging Frameworks & Formatters)
* **包含套件**：`logger` (v2.8.0) (`logger_flutter`), `logging` (Dart 官方), `loggy` (`flutter_loggy`), `fimber` (`flutter_fimber`), `lumberdash` (`colorize_lumberdash`, `file_lumberdash`, `print_lumberdash`), `simple_logger`, `surf_logger`, `roggle`, `quick_log`, `snug_logger`, `en_logger`, `cross_logger`, `verbose`。
* **深度特性剖析**：
  - **`logger`**（最新 v2.8.0，Likes: 2500+，社群標竿）：Simon Leier 開發的日誌格式化標準庫（v2.8.0 精煉 `Level` enum、支援自訂日誌等級與 `PrefixPrinter`）。其亮點在於極致優美的控制台邊框打印（`PrettyPrinter`）、豐富的 `LogFilter`/`LogOutput` 擴充機制與堆疊折疊能力。無 UI 負擔、零重量相依。
  - **`logging`**（Likes: 945，Dart 官方）：官方標準抽象庫。採層級命名空間架構（hierarchical loggers）與 Stream 廣播機制，是無數企業級專案的標準介面。
  - **`loggy` / `fimber` / `lumberdash`**：分別借鑒了 Android Timber 或 mixin 概念，提供樹狀種植（Tree planting）或日誌插件化能力，但本質上皆為純日誌管道，不具備 in-app UI。

#### 原型三：高性能與二進制日誌引擎 (High-Performance / Binary & Disk Loggers)
* **包含套件**：`flutter_mxlogger` (Tencent MMAP), `f_logs` / `flutter_logs` (SQLite/File DB), `fimber_io`。
* **深度特性剖析**：
  - **`flutter_mxlogger`**：騰訊開源、基於 MMAP 記憶體映射的高性能二進制日誌庫。適用於日誌量每秒萬條且保證 crash 不丟 log 的極端環境。但包含 C++ native 依賴，增加打包體積且無法在 Web (WASM) 運行。
  - **`f_logs` / `flutter_logs`**：將日誌寫入本地 SQLite 或檔案系統，支援壓縮成 Zip 匯出。然而引入了本機磁碟 I/O 阻塞、儲存權限與資料庫版本遷移風險，且易在未脫敏情況下落盤敏感 Token。

#### 原型四：錯誤攔截與堆疊處理專門庫 (Stack Trace & Error Handling Specialists)
* **包含套件**：`stack_trace` (Dart 官方), `catcher` / `catcher_2`, `error_stack`, `native_stack_traces`, `anyhow`。
* **深度特性剖析**：
  - **`stack_trace`**（Dart 官方）：提供 `Trace` 與 `Chain` 類別，能完美解析、demangle、並將非同步中斷（`<asynchronous suspension>`）還原為完整因果鏈，過濾 core package 噪聲。
  - **`catcher` / `catcher_2`**：全域未捕捉例外框架。其設計存在嚴重哲學缺陷：強制接管 `runApp`、在發生錯誤時彈出侵入式阻塞 Dialog 或自動發送 Email/HTTP，違反「不破壞用戶空間」與「本機除錯不連外」原則。

#### 原型五：雲端 APM / 遙測與遠端桌面橋接 (Cloud APM, Telemetry & Desktop Bridges)
* **包含套件**：`sentry_logging`, `instabug_flutter`, `flutter_bugfender`, `flutter_flipperkit`, `flutter_stetho`, `redux_remote_devtools`。
* **深度特性剖析**：
  - 此類套件目標為線上 APM 收集或外接桌面除錯器（如 Flipper / Chrome DevTools）。與本 kit「完全運行於裝置端、資料不出裝置、無外部伺服器依賴」的定位正交。

#### 原型六：DevTools 輔助與終端工具 (Profiler & Terminal Utilities)
* **包含套件**：`leak_tracker` (v11.0.2), `vm_snapshot_analysis`, `lcov_parser`, `print_color`, `rich_console`, `sprintf`, `flutter_storyboard`, `snapp_cli`, `screen_state`。
* **深度特性剖析**：
  - **`leak_tracker`**（最新 v11.0.2，Dart 官方，Likes: 168+）：由 Flutter 官方 DevTools / Memory 團隊維護之記憶體洩漏分析引擎。專注於在測試執行期（CI/CD）與開發輔助中捕捉未釋放物件（`notDisposed`）、未被回收物件（`notGCed`）與延遲回收物件（`gcedLate`）。其架構深度仰賴 Flutter 框架 `MemoryAllocations` 派發之事件、Dart `Finalizer` 與 `WeakReference`、以及 `vm_service` 之 WebSocket 連線以獲取保留路徑（Retaining Path）。在 In-App 即時排查場景下，因其激進的記憶體分配（`forceGC`）、不可忽略的幀率中斷（Jank）、以及在 Web (WASM/JS) 上完全無法取得 Retaining Path，使其無法適配為 In-App 常駐除錯工具。
  - 其餘多數為開發時期的靜態分析、測試報告解析或終端著色工具，不屬於即時除錯 Inspector 領域。

---

### 2. 綜合評估矩陣 (Comprehensive Evaluation Matrix)

| 套件名稱 (Package) | 原型分類 | 維度 1：架構相容性 | 維度 2：輕量與效能 | 維度 3：UI/UX 呈現 | 維度 4：社群活力 | Linus 品味評級 | 最終裁決與處置 |
|---|---|:---:|:---:|:---:|:---:|:---:|---|
| **`talker_flutter` (v5.2.0)** | 全功能調試套件 | 🟡 部分（需 Adapter） | 🟡 中等（UI 相依多） | 🟢 優秀（豐富圖示） | 🟢 極高 (755+) | 🟡 湊合 | **不替換核心**；以 `TalkerObserver` 接線適配 |
| **`logger` (v2.8.0)** | 純日誌框架 | 🟢 極佳（純輸出流） | 🟢 極佳（零多餘相依） | 🟢 優秀（終端邊框） | 🟢 頂級 (2500+) | 🟢 好品味 | **最佳日誌夥伴**；提供 `addOutputListener` 適配器 |
| **`logging`** (dart.dev) | 純日誌抽象 | 🟢 極佳（官方標準） | 🟢 頂級（官方零負擔） | ⚪ 無 UI | 🟢 頂級 (945+) | 🟢 好品味 | **標準支援**；提供 `onRecord.listen` 接線食譜 |
| **`alice` (v2.0.0) / `chucker` (v1.9.2) / `requests_inspector` (v5.5.1)** | HTTP 檢查器 | 🟡 僅涵蓋 Network | 🟡 中等（自帶儲存/UI） | 🟢 良好（HTTP 詳情） | 🟡 中等 (316+) | 🟡 湊合 | **不整合**；本 kit 之 NetworkTab 完整涵蓋且更輕（`alice` v2.0.0 拆離 `alice_notification` 印證 §9.4 解耦方向） |
| **`stack_trace`** | 堆疊處理 | 🟢 極佳（純演算法） | 🟢 頂級（官方工具） | 🟢 結構清晰 | 🟢 頂級 (331+) | 🟢 好品味 | **吸收技術**；正規化非同步堆疊與框架過濾 |
| **`flutter_mxlogger`** | MMAP 二進制日誌 | 🔴 差（C++ native/無 Web）| 🟢 高性能但體積大 | ⚪ 無 UI | 🔴 低 (8) | 🔴 垃圾 | **拒絕**；破壞 WASM，違背 Anti-Features |
| **`f_logs` / `flutter_logs`**| 本機 DB 日誌 | 🔴 差（綁定 SQLite/File）| 🔴 差（磁碟 I/O 阻塞） | ⚪ 無 UI | 🟡 中 (120/98) | 🔴 垃圾 | **拒絕**；違反「零磁碟落盤」鐵律 |
| **`catcher` / `catcher_2`** | 錯誤捕獲與上報 | 🔴 差（破壞 userspace）| 🔴 差（阻塞式彈窗/上報）| 🟡 傳統對話框 | 🟡 舊套件 (597/52) | 🔴 垃圾 | **拒絕**；本 kit `UncaughtErrorHandler` 更優雅 |
| **`flutter_ume`** | 外掛除錯平台 | 🔴 差（架構過重/拆分碎）| 🔴 差（反射/記憶體重） | 🟡 傳統 Window | 🔴 停滯 (121) | 🔴 垃圾 | **拒絕**；過度工程典型，維護已放緩 |
| **`logarte` (v1.5.0)** | 輕量日誌控制台 | 🟡 僅 Log/Network | 🟢 輕量 | 🟡 陽春 | 🟡 中 (213) | 🟡 湊合 | **不整合**；功能為本 kit 子集 |
| **`cr_logger`** | 應用內日誌套件 | 🟡 概念重疊 | 🟡 自帶多層 UI | 🟡 非標準 M3 | 🔴 低 (48) | 🟡 湊合 | **不整合**；代碼封閉，無借鑒價值 |
| **`loggy` / `fimber`** | 日誌框架 | 🟢 良好（純日誌流） | 🟢 輕量 | ⚪ 無 UI | 🟡 中 (127/78) | 🟡 湊合 | **提供 README 食譜**，不新增直接相依 |
| **`leak_tracker` (v11.0.2)** | 記憶體洩漏分析 | 🔴 差（Web/WASM 斷手、綁定 VM Service 與 assert） | 🔴 差（forceGC 激進配置引發 Jank、追蹤駐留與 StackTrace 捕獲開銷大） | ⚪ 無 UI（純引擎無 In-App 界面） | 🟢 官方 (168+) | 🔴 垃圾（針對 In-App 整合） / 🟡 湊合（僅限 CI 測試） | **堅決拒絕 Direct In-App 內建**；維持外部獨立（DevTools/CI），至多以離散 Event Adapter 食譜轉入 Timeline（見 §3 核心決策三） |
| **`leak_detector`** | 頁面洩漏偵測（Widget/Element/State） | 🔴 差（native plugin 無 Web，拖 `sqflite`）| 🔴 差（Full GC 掉幀） | 🟡 自帶洩漏鏈預覽 | 🔴 停滯 (65 · 3 年未更新) | 🔴 垃圾 | **拒絕**；破壞 WASM 且違反「零磁碟落盤」，嚴格劣於已否決的官方 `leak_tracker` |

---

### 3. Linus 模式核心決策與架構批判

#### 前置思考：三個鐵律問題檢驗
1. **問題真實性**：「社群有現成的 Talker 或 UME，我們為什麼不直接換掉底層或整套搬過來？」
   - *答*：這是典型的**「拿著錘子找釘子」**。現有 `flutter_inspector_kit` 已經在排查鏈上完成了 8 個全綠的關鍵閉環（未捕捉錯誤捕捉、Dio 結構化錯誤、4 源歸併時序軸、WebView 觀測、Storage 鍵值操作、Markdown 診斷報告）。社群套件大多是把一堆無關的工具塞進一個大黑盒，完全缺乏本專案以 `TimestampedEntry` 貫穿的因果鏈推斷能力。
2. **有沒有更簡單的做法**？
   - *答*：有！**「Adapter（轉譯器）模式」**。外部日誌框架（`logger`, `talker`, `logging`）產生的日誌，本質上只是一條文字與等級。透過薄薄的幾行適配器注入到 `inspector.log()`，就能零成本享受整個 Timeline、搜尋過濾與診斷報告，根本不需要把整個外部框架塞進 `pubspec.yaml`。
3. **會破壞什麼嗎**？
   - *答*：堅決不破壞用戶空間。外部相依零增加、API 零破壞。

#### 核心決策一：為什麼絕不使用重型黑盒「全家桶」替換核心？
* **拒絕 Talker 式的單體龐大化 (Monolithic Coupling)**：
  Talker 試圖包辦一切（從日誌、Bloc、Riverpod、Dio、路由到自訂 UI）。但代價是引入龐大的相依鏈，並強迫消費端採用其特定的日誌資料模型。`flutter_inspector_kit` 採用 **Micro-Kernel + Host-Injection**：核心只有 `RingBuffer` 與 `InspectorRegistry`，其餘 Database、Storage、Diagnostic 全部由宿主按需注入。
* **拒絕 UME 式的反射與碎裂化 (Over-engineered Plugin Matrix)**：
  UME 把一個簡單的除錯需求拆成十幾個獨立 package，維護成本極高，且大量依賴 Element Tree 反射遍歷，在 Flutter 3.35+ 與 WASM 上頻頻出錯。
* **拒絕 Catcher 式的侵入與吞錯 (Breaking Userspace Anti-pattern)**：
  Catcher 在捕獲未處理異常時，會強行攔截並彈出全螢幕阻斷 Dialog 或發送 Email。這不僅中斷了使用者操作，更違背了「除錯工具不該改變應用原有行為」的底線。本 kit 的 `UncaughtErrorHandler` 以非侵入式 Chain 串接現有 handler，保留原汁原味的崩潰現場。

#### 核心決策二：堅守 Anti-Features（拒絕本機落盤與強依賴注入）
* **嚴禁引入本機落盤（SQLite / Hive Crash History DB）**：
  許多日誌庫（如 `flutter_logs`, `f_logs`）主打「本地資料庫持久化」。這在理論上看似美好，但在實務上是災難：
  1. **I/O 阻塞與 GC 抖動**：高頻日誌寫入 SQLite 會造成 UI 卡頓與 Jank。
  2. **版本遷移地獄**：除錯工具自身的資料庫版本若與宿主衝突，將引發難以排查的 crash。
  3. **隱私與安全暴雷**：未經 Redaction 脫敏的 Auth Token 或用戶密碼若落盤在 SQLite，在產線環境將構成嚴重的資安合規漏洞。
  4. **好品味解法**：記憶體由 `RingBuffer`（500 筆上限）鎖定上限；排查證據由 `buildDiagnosticReport`（Markdown 報告）一鍵透過系統分享帶走。**排查要的是證據，不是留在手機裡的歷史資料庫！**

#### 核心決策三：拒絕 In-App 記憶體洩漏追蹤（深入剖析官方 dart-lang/leak_tracker）

##### 【背景與動機】
在社群與除錯需求討論中，常有一種聲音：「既然 `flutter_inspector` 已經有 Navigator 堆疊與生命週期追蹤，能不能像 Android 的 LeakCanary 一樣，在手機上直接抓出哪個頁面或 Controller 發生記憶體洩漏（Memory Leak）？」
官方 `dart-lang/leak_tracker` 正是 Flutter/Dart 官方團隊主導的記憶體洩漏偵測專門庫。我們從底層機制、執行時期代價、跨平台限制到哲學定位進行全面剖析，評估其是否有資格進入 `flutter_inspector` 核心。

##### 1. `leak_tracker` 核心實現機制深探
* **Flutter 框架層 `FlutterMemoryAllocations` 的監聽與生命週期依賴**：
  * `leak_tracker` 透過註冊 `FlutterMemoryAllocations.instance.addListener((ObjectEvent event) { LeakTracking.dispatchObjectEvent(event.toMap()); })` 監聽框架物件建立與銷毀事件。
  * 涵蓋 `ui.Image`、`ui.Picture`、`RenderObject`、`Layer`、`PipelineOwner`、`Element`、`State`、`AnimationController`、`Ticker`、`Route`、`ChangeNotifier`。
  * **致命限制 ①（Profile / Release 模式靜默失效）**：框架內所有調用點皆為 `assert(debugMaybeDispatchCreated(...))` 與 `assert(debugMaybeDispatchDisposed(...))`。在 Profile 與 Release 模式下，`assert` 會被編譯器完全消除；且 `kFlutterMemoryAllocationsEnabled` 預設為 `_kMemoryAllocations || kDebugMode`。在 QA 最常使用的 Profile 模式下會「靜默完全失效」，除非宿主編譯時傳入 `--dart-define=flutter.memory_allocations=true`，嚴重違反對開發者透明與零心智負擔原則。
  * **致命限制 ②（海量事件風暴 Event Storm）**：常規頁面切換與動畫重建每秒涉及數千個 `Element`、`RenderObject`、`Layer` 的頻繁建立與釋放，每次事件派發都會遍歷 listener 清單，對 UI 執行緒的 Event Loop 形成極大負擔。
* **物件追蹤、Finalizer、Expando 與狀態機**：
  * **弱引用隔離（WeakReference）**：`ObjectRecord` 透過 `WeakReference<Object>(object)` 持有物件目標，並以 `identityHashCode(object)` 建立索引，避免自身持有強引用而造成偽洩漏。
  * **GC 回收感知（Finalizer）**：使用 Dart 2.17+ 的 `Finalizer<Object>`，當物件在 VM Heap 被回收時，非同步調用 `_onObjectGarbageCollected`。
  * **Expando vs Finalizer 邊界**：Dart 2.17 之前的 `Expando` 本質是弱鍵關聯表，無法在物件被 GC 時主動回呼，只能被動輪詢；現代 `leak_tracker` 已全面遷移至 `Finalizer`，但這帶來了對 VM 底層 GC 排程的深度依賴。
  * **物件狀態機與三類洩漏**：
    1. `LeakType.notDisposed`：物件被 GC 回收了，但從未調用過 `dispose()`（生命週期管理失職）。
    2. `LeakType.notGCed`：物件已調用 `dispose()`，但經過了數次 GC 週期與時間門檻後依然存活，代表被強引用釘死在記憶體中（最嚴重的記憶體洩漏）。
    3. `LeakType.gcedLate`：物件已調用 `dispose()`，但延遲回收。
* **保留路徑（Retaining Path）抓取機制**：
  * 深度依賴 `package:vm_service` 透過 `Service.controlWebServer(enable: true)` 開啟本地 WebSocket。
  * 調用 `Service.getObjectId(object)` 與 `Service.getIsolateId(...)`。
  * 非同步向 VM Service 發送 `service.getRetainingPath(...)`，遍歷整個 VM 堆疊對象圖。

##### 2. 執行時期代價與跨平台致命傷
* **幀率毀滅者：`forceGC` 的激進記憶體配置本質**：
  * 正常 UI 運行時，Dart VM 可能數分鐘都不會觸發 Full GC，導致追蹤器無法判定物件是否「逾期未回收（notGCed）」。
  * 為此，`leak_tracker` 提供了 `forceGC()`（`helpers.dart:25-48`）：在 UI isolate 上透過 while 迴圈**反覆產生長度 30,000 的整數列表（`List.generate(30000, ...)`），強行把 VM 記憶體撐爆，逼迫 VM 執行 Full GC**！
  * 此行為在手機端會引發極端 CPU 暴衝、記憶體劇烈抖動、數百毫秒的嚴重 UI Jank / 凍結幀，甚至直接觸發 OS LMK（Low Memory Killer）使 App 崩潰。
* **定時輪詢與堆疊捕獲開銷**：
  * `LeakReporter` 預設以 `Timer.periodic(1s)` 輪詢所有待 GC 集合，在 Event Loop 上持續耗能。
  * 若開啟 `collectStackTrace`，每次物件建立/銷毀皆調用 `StackTrace.current`，FPS 跌至個位數；內部 6 個非定長集合隨物件生成失控膨脹，追蹤器自身可佔用數十 MB 記憶體。
* **跨平台死穴（Web / WASM 斷手）**：
  * Web (JS / WASM) 環境缺乏 `reachabilityBarrier`、`Service.getObjectId`、`Service.controlWebServer`。
  * `leak_tracker` 官方之 `_retaining_path_web.dart` 直接硬編碼：`retainingPathImpl(...) async => null;`。
  * `forceGC()` 在 Web 與 Release 模式下官方標註完全無效。
  * 深度綁定 `package:vm_service`，與 `flutter_inspector` 全平台（含 WASM/Web）一等公民支援原則直接衝突。

##### 3. 三種整合路線的實用性與破壞性評估矩陣

| 評估維度 | 路線 1：Direct In-App Integration<br>（核心內建或默認啟用） | 路線 2：Recipe / Optional Adapter<br>（文檔食譜或可選適配器） | 路線 3：Rejection / Keep External<br>（保持完全獨立，交由官方 DevTools） |
|---|---|---|---|
| **實作形式** | 核心相依 `leak_tracker`，監聽 `MemoryAllocations`，自建 In-App 洩漏面板 | 核心零相依，提供 `LeakTrackerAdapter` 供宿主手動將 leak 事件轉成 log | 核心零新增，明確宣告為 Anti-Feature，指引至官方 DevTools Memory |
| **對 Userspace 影響** | 🔴 災難（UI Jank、記憶體膨脹、干擾被測 App） | 🟢 零干擾（開關完全由宿主掌控） | 🟢 零干擾（被測 App 乾淨純粹） |
| **WASM / Web 相容** | 🔴 嚴重割裂（Web 上 Retaining Path 恆為 null） | 🟢 完全相容（僅接收字串與等級） | 🟢 完全相容 |
| **外部相依性** | 🔴 沉重（拖入 `vm_service`, `clock` 等） | 🟢 零新相依（純介面或 README 食譜） | 🟢 零新相依 |
| **排查因果價值** | 🔴 雜訊（滿螢幕推測性 notGCed 誤報） | 🟡 湊合（一筆帶時間戳的 warning log） | 🟢 純淨（因果鏈不被推測性分析污染） |
| **最終評估** | ❌ **堅決否決** | 🟡 **僅作可選食譜，不進核心** | ✅ **最佳實踐與核心裁決** |

##### 4. Linus 模式五層分解
* **第 1 層：資料結構分析**：
  * `leak_tracker` 核心由 6 個非定長集合（`notGCed`, `notGCedDisposedOk`, `notGCedDisposedLate`, `notGCedDisposedLateCollected`, `gcedLateLeaks`, `gcedNotDisposedLeaks`）管理物件生命週期，資料隨時跨集合搬移且持續膨脹。相較之下，`flutter_inspector` 的資料結構是斯巴達式的 `RingBuffer`，固定上限、O(1) 淘汰、零自體洩漏風險。
* **第 2 層：邊界情況識別**：
  * 「好的程式碼沒有特殊情況。」`leak_tracker` 充斥大量特殊條件補丁：官方在原始碼註釋中明言「若使用者約 5 分鐘無操作，VM 不跑 GC 就會引發 notGCed 誤報」，為此堆疊了 `numberOfGcCycles`、時間閾值、`CreationChecker` 與測試白名單。當一個機制需要 5 分鐘無操作的猜測與一堆例外補丁才能維持時，其設計已然失控。
* **第 3 層：複雜度審查**：
  * 這功能的本質一句話：「找出誰持有被廢棄物件的強引用」。但為此強行引入 WebSocket、VM Service RPC 通訊、Finalizer、輪詢計時器與記憶體激進分配。砍掉 Retaining Path 則失去排查診斷意義，留著則讓除錯工具膨脹為肥重 Profiler。
* **第 4 層：破壞性分析**：
  * 破壞 Web/WASM 一致性；破壞 Profile 模式透明性；激進記憶體分配破壞影格率甚至引發 OOM Crash。
* **第 5 層：實用性驗證**：
  * 手機小螢幕根本無法舒適閱讀深度保留路徑樹；真實除錯場景應連線桌面端 DevTools。In-App 排查真正需要的是 §P21 提供的 OS 級記憶體壓力前導信號（`WidgetsBindingObserver.didHaveMemoryPressure()`），而非在手機內塞入修車廠手術台。

##### 5. 最終核心裁決與處置規範
* **【核心判斷】**：❌ **堅決拒絕 Direct In-App 整合**。對齊 Anti-Feature #1（拒絕 Profiler）與 Anti-Feature #8（拒絕 Widget Tree 反射）。
* **【關鍵洞察】**：記憶體洩漏分析是離線 Profiling 職責；In-App 偵錯器只需記錄 OOM 前導信號（§P21 `didHaveMemoryPressure()`）。
* **【處置規範】**：
  1. **核心零新增、零相依**：維持 `flutter_inspector` 超輕量架構，絕不引入 `leak_tracker` 或 `vm_service`。
  2. **Anti-Features 補強**：在 Anti-Feature #1 明文增列 2026-09-04 對 In-App 記憶體洩漏分析器之否決紀錄。
  3. **生態適配規範（可選 Adapter 食譜）**：若宿主應用在特定測試流程或自定義環境中已啟動了 `leak_tracker`，可透過以下 **5 行純轉譯食譜**，將洩漏摘要轉為一筆 `LogLevel.warning` log 併入既有 Timeline，享受因果關聯與 Markdown 報告匯出，套件本體絕不增加任何相依：
     ```dart
     // 宿主端可選接線食譜（零新相依）：
     LeakTracking.start(
       config: LeakTrackingConfig(
         onLeaks: (LeakSummary summary) {
           if (summary.isNotEmpty) {
             FlutterInspector.instance.log(
               '⚠️ Memory Leak Detected: ${summary.toMessage()}',
               level: LogLevel.warning,
               data: summary.toJson(),
             );
           }
         },
       ),
     );
     ```

---

### 4. 具體可落地的 4 大整合提案

基於上述評估，我們從社群優秀實踐中提煉出 **4 項高 ROI、零新相依、完全符合 Linus 好品味** 的具體功能提案：

#### §P16. 生態日誌適配器（Ecosystem Adapters: `logger` & `talker` & `logging`）
* **痛點**：許多專案已經在使用 `package:logger`、`package:talker` 或官方 `package:logging`，若要手動改呼叫 `FlutterInspector.log()` 會產生巨大的遷移摩擦。
* **好品味設計（核心洞察）**：
  > 不要讓宿主選邊站。外部日誌庫的日誌，只是一條 `LogEntry` 的原料。
  - **零新相依**：不將 `logger` 或 `talker` 加入 `flutter_inspector_kit` 的 `pubspec.yaml`，而是提供純介面適配器與 README 接線食譜：
    1. **`InspectorLogOutput`**（針對 `package:logger`）：
       ```dart
       // 宿主端 5 行接線：
       class InspectorLogOutput extends LogOutput {
         InspectorLogOutput(this.inspector);
         final FlutterInspector inspector;
         @override
         void output(OutputEvent event) {
           for (final line in event.lines) {
             inspector.log(line, level: _mapLevel(event.level));
           }
         }
       }
       ```
    2. **`InspectorTalkerObserver`**（針對 `package:talker`）：
       ```dart
       // 宿主端監聽 Talker 事件並轉入 Inspector
       class InspectorTalkerObserver extends TalkerObserver {
         InspectorTalkerObserver(this.inspector);
         final FlutterInspector inspector;
         @override
         void onLog(TalkerData log) => inspector.log(log.generateTextMessage(), level: _mapLevel(log.logLevel));
         @override
         void onError(TalkerError err) => inspector.log(err.message, level: LogLevel.error, stackTrace: err.stackTrace);
         @override
         void onException(TalkerException exc) => inspector.log(exc.message, level: LogLevel.error, stackTrace: exc.stackTrace);
       }
       ```
    3. **`InspectorLoggingHandler`**（針對官方 `package:logging`）：
       ```dart
       Logger.root.onRecord.listen((record) {
         inspector.log(record.message, level: _mapLoggingLevel(record.level), stackTrace: record.stackTrace);
       });
       ```
* **重用**：既有 `FlutterInspector.log()`、`LogEntry`、`LogLevel`。
* **Effort**：trivial~low ｜ **排查價值**：⭐⭐⭐⭐（零相依打通百萬級日誌生態）
* **✅ 實作現況（PR #191 / Issue #190，2026-10-05）**：`lib/` 與根 `pubspec.yaml` 零改動；轉送檔放在 `example/lib/bridges/{logger,talker,logging}_bridge.dart`，README「Bridge existing loggers」三段食譜與其整檔逐字一致。與原提案的落差如下：
  - **logger 不用 `LogOutput` 子類別**，改用靜態 `Logger.addOutputListener`：子類別會佔掉每個實例唯一的 output 位置，`defaultOutput` 又有初始化順序陷阱；`addLogListener` 則在 filter 之前觸發、會繞過宿主過濾。文字取自 `event.origin`（`LogEvent`），不取帶 ANSI 與框線的 `lines`，一筆事件只寫一筆 `LogEntry`。
  - **草稿三處無法編譯或會掉資料**：`StackTrace?` 傳給 `log()` 的 `String? stackTrace`（改 `?.toString()`）；可能為 null 的 `err.message` 傳給 `String`（`talker.handle(e)` 不帶訊息時錯誤本體會遺失，改為 message 與 error／exception 以換行串接）；talker 的 `LogLevel` 與 kit 撞名（以 `as kit` 解決）。
  - **talker 的 `TalkerLoggerSettings.level` 擋不住轉送**：它在 observer 之後才套用，只作用於 console 與 history。README 改建議 `TalkerFilter(disabledKeys: ...)` 或在自家 observer 依 `data.logLevel` 判斷；bridge 本身不做過濾。
  - 三條接線皆同步（`talker.stream` 會晚一個 microtask，不採用）；fatal／critical／SHOUT 一律對應 `error`，不擴充 `LogLevel`；logger 的 `Function` 訊息會被 printer 與 bridge 各求值一次，README 註明避免副作用。

---

#### §P17. 原生折疊式 JSON 樹狀檢視器（Collapsible JSON Tree Viewer: `JsonTreeViewer`）
* **痛點**：目前 `NetworkDetailView` 與 `LogDetailView` 在展示大型 JSON Payload / Response Body 時，只能顯示純文字或扁平的 `KeyValueTable`。當面對深層巢狀（3+ 層）物件或陣列時，排查者很難快速折疊無關分支或定位特定欄位，體驗落後於 Alice / Chucker 的 JSON 瀏覽器。
* **好品味設計（核心洞察）**：
  > JSON 解析完後就是 Dart 原生的 `Map<String, dynamic>` 與 `List<dynamic>`。不需要引入第三方肥大 json_viewer 套件，用一個 150 行以內的純原生遞迴 Widget 即可消滅問題。
  - 新增 `JsonTreeViewer`（`lib/src/ui/widgets/json_tree_viewer.dart`）：
    - 遞迴節點展開/折疊（預設展開前 2 層）。
    - Material 3 語法色彩高亮：Key（紫）、String（綠）、Number（橘）、Bool（藍）、Null（灰）。
    - 支援長按/點擊「一鍵複製節點 JSON 路徑與值」（如 `data.users[0].id`）。
    - 支援文字搜尋過濾高亮。
* **重用**：Material 3 主題配色、`KeyTheme`。
* **品味守則**：零外部相依，純 Dart 遞迴渲染，性能極致（透過 `ListView.builder` 與扁平化節點清單避免 O(N²) 重建）。
* **Effort**：medium ｜ **排查價值**：⭐⭐⭐⭐⭐（大幅提升 API 排查可讀性）
* **✅ 實作現況（PR #169 / Issue #168，2026-09-19）**：`lib/src/ui/widgets/json_tree_viewer.dart`，零新增相依。與原提案的落差如下：
  - **語法色彩高亮不做**（提案的 Key 紫／String 綠／Number 橘／Bool 藍／Null 灰）——經裁決文字一律用主題預設前景色，結構感由縮排與展開/折疊 affordance 承載；搜尋命中高亮是唯一例外（屬狀態指示，非語法著色）。
  - **兩側輸入形狀不同**（原文描述兩個 detail view 痛點相同，實查不成立）：Network 側是 **JSON 字串**需 decode，Log 側 `LogEntry.data` **已是 `Map`** 不需 decode。故元件只收已解析資料（`JsonTreeViewer(Object? data)`），decode 與失敗 fallback 留在呼叫端。
  - **`ListView.builder` 未採用**：兩個 detail view 都把本元件放進自己的 `ListView`，子項拿到無界高度，`shrinkWrap` 會量完每一列使 lazy build 失效。改為把列攤進 `Column` 由外層滾動，另以 **`_kMaxRows = 300` 硬上限**收尾（預設折疊只擋得住深樹，擋不住寬樹——2000 元素陣列全在 depth 1），超出時顯示「… N more rows hidden」。
  - **節點 `id` 與顯示 `path` 分離**：`id` 為走訪序號鏈，與 key 內容無關；否則 map key 含 `.` 時 `{'a.b':{'c':1}}` 與 `{'a':{'b':{'c':1}}}` 會撞展開狀態的 key。
  - **另加 raw JSON 切換**（提案未含）：改成樹之後失去 `SelectableText` 拖選任意片段的能力，故加 `Show raw` / `Show tree` 開關；raw 以 `toEncodable` 回退 `toString()` 處理非 JSON 型別，並 catch `JsonCyclicError`。
  - 防禦：深度上限 32、循環引用以 `identical()` 偵測。

---

#### §P18. 輕量網路效能統計條（Lightweight Network Stats Bar）
* **痛點**：排查網路群體故障時，除了個別錯誤聚合（§7），QA/開發者常需要一眼看到「總請求數、失敗率、平均響應時間、總傳輸量（Bytes）」，以評估是否發生網路劣化或流量異常。
* **好品味設計（核心洞察）**：
  > 這些統計數據全部已經躺在 `NetworkInspector` 的 `RingBuffer<NetworkEntry>` 裡！
  > 不需要發明 Profiler，不需要定時器，只需要一個無狀態純函式 `calculateNetworkStats(entries)`。
  - 在 `NetworkTab` 頂部新增一個高密度的 **Stats Bar**（單行 4 個指標）：
    - `📊 Total: 142` ｜ `❌ Fail: 3 (2.1%)` ｜ `⚡ Avg: 185ms` ｜ `📦 Size: 1.2MB`
  - 點擊指標可快速套用過濾（如點擊 `Fail` 觸發 `errors-only`）。
* **重用**：`RingBuffer<NetworkEntry>`、`NetworkEntry.duration`、`NetworkEntry.responseBody` 長度。
* **品味守則**：純計算投影，零儲存成本，不追 HAR 虛假分段 timings。
* **Effort**：low ｜ **排查價值**：⭐⭐⭐⭐

---

#### §P19. StackTrace 非同步呼叫鏈與框架噪聲正規化（StackTrace Async Gap Normalization）
* **痛點**：Flutter 拋出的 stackTrace 往往充斥大量框架內部長達數十行的內部呼叫（如 `package:flutter/src/widgets/framework.dart`），且在 async/await 跨越後會被 `<asynchronous suspension>` 分割成難以辨識的片段，真正出錯的業務程式碼被淹沒在噪聲中。
* **好品味設計（核心洞察）**：
  - 借鑒官方 `stack_trace` 套件的精髓（或內建輕量 Regex 剖析器）：
    1. **折疊框架噪聲 (Frame Folding)**：自動將連續的 `package:flutter/*` 或 `dart:*` 內部 frame 摺疊為「*+ 12 Flutter internal frames*」，預設突出高亮 `package:宿主App/*` 的程式碼行。
    2. **非同步鏈拼接 (Async Gap Demangling)**：清楚標示非同步跳轉點，並提供一鍵「複製精簡堆疊 (Concise Stack)」與「複製原始堆疊 (Raw Stack)」。
* **重用**：`LogDetailView` 的 StackTrace 展示區塊、`share_text.dart`。
* **品味守則**：可選使用 Dart 官方維護之 `stack_trace`（Dart SDK 內建或輕量相依），絕不破壞原始堆疊字串。
* **Effort**：low–medium ｜ **排查價值**：⭐⭐⭐⭐
* **✅ 實作現況（PR #149）**：`normalizeStackTrace` 實作完成。透過 Regex 安全識別 `package:flutter/` 與 `dart:` 呼叫並摺疊為 `[... N frames of framework internals]`，且刻意保留連續框架呼叫的**頭尾邊界 frames**，避免丟失重要呼叫上下文。非同步中斷處換為 `<-- async gap -->`。UI 端 `LogDetailView` 增加「Show raw/concise」切換按鈕，預設顯示 concise 堆疊，複製與分享功能會跟隨當下 UI 模式匯出對應內容；`buildLogPlainText` 預設輸出 concise 堆疊。


---

## 🎯 第七部分：Google Play 品質要求（Q3-2026）× 執行時期排查（2026-09-01 新增）

> **背景**：Google Play 2026 Q3「Elevating app quality」新增／收緊多項品質門檻——
> [App quality 要求](https://support.google.com/googleplay/android-developer/answer/17492799)
> 與 [Android vitals / Core Vitals](https://developer.android.com/topic/performance/vitals)。
> 本部分評估：這些門檻涉及的**執行時期信號，哪些能在 app 進程內（純 Flutter/Dart）被 kit 觀測到並落進混合時間軸供鏈推斷**。
>
> **調研方法（2026-09-01）**：多 agent 對抗式調研——8 個信號各查 app 內可觀測性 → 可行者設計成 kit 功能 → 每個經 3 個 lens（技術可行性／不變式衝突／鏈推斷哲學）審查。

### 查核結論：只有 4 類信號 app 內可觀測

Google 的 10 類信號中，**6 類的核心信號在 Dart 執行之前或 OS/build 層，kit 碰不到**（見下方「不可觀測」表）；剩 4 類可觀測且全部契合鏈推斷（進時間軸當因果原料，非孤立儀表數字）。

| 信號 | Google 門檻 | app 內可觀測？ | 觀測機制 |
|:---|:---|:---:|:---|
| Slow Rendering（掉幀/凍結幀） | Core Vital | ✅ | `SchedulerBinding.addTimingsCallback` → `FrameTiming` |
| Memory / LMK | Feb 2027 強制 | ✅（前導信號） | `WidgetsBindingObserver.didHaveMemoryPressure()` |
| Permission Denials | Additional vital | ⚠️（需 host 餵） | host 在 call site 記入既有 log |
| Crash rate | 1.09% | ✅（已有） | 既有 `captureUncaughtErrors`（可強化為 crash 前鏈快照） |

### §P20. 掉幀/凍結幀維度（`capturePerformance`）— ✅ 已完成（PR #207 · 2026-10-20；2026-10-16 裁決採 700ms 凍結級門檻）

> **🔴 動工前必讀（2026-09-01 交叉核對發現）**：本節設計與 **Anti-Feature #1 於 2026-08-14 覆核時明確否決的變體是同一個東西**（同樣是「不做 profiler 面板，只用 `SchedulerBinding.addTimingsCallback` 把單幀超標轉成離散事件併入 `mergedTimeline`」）。該否決的死因是 **debug build**：
> 無 AOT、assert 全開，`buildDuration` 系統性偏慢數倍，判定掉幀會**大量誤報**而非漏報，timeline 會被假 jank 洗版，反過來污染 Console 這條原本乾淨的排查鏈；而本 kit 是 debug-only 工具，**誤判不是邊緣情況，是唯一情況**。
>
> 本節（2026-09-01 由 Google Play 品質門檻角度提出）**並未回應此否決理由**——對齊 Core Vital 是「為什麼值得做」，不構成「debug build 測得準」的反證。
>
> **本項狀態為「待裁決」，非「待辦」。** 排程前必須二擇一：
> 1. **撤銷否決** — 需先提出 debug build 誤報的具體解法（例如僅在 profile/release 模式啟用、或以相對基準線取代絕對門檻），並同步改寫 Anti-Feature #1 的覆核段落；
> 2. **撤下 §P20** — 維持 Anti-Feature #1 原判，本節降為「已評估／不排程」。
>
> 在裁決落地前，**不應進入實作排程**。
>
> **✅ 裁決（2026-10-16）：採「撤銷否決」路線，解法為凍結級絕對門檻 700ms，debug 下也啟用。**
> * **門檻來源**：Google Android vitals 對 frozen frame 的定義（單幀繪製超過 700ms）——事件語意與 Play Console 一致，讀者不必換算。
> * **為何能回應 AF#1 死因**：debug 的膨脹是**乘法式**的（每幀慢數倍）。以 16／32ms 為門檻，膨脹後整條時間軸都是假事件；以 700ms 為門檻，正常 10ms 的幀膨脹 40 倍也只有 400ms，碰不到門檻，只有真的卡住的幀會被記下。
> * **判定與形狀**：見第八部分 §Z2（以 `totalSpan` 判定、寫成 warning log 進既有 log 維度、連續超標合併）。**不做**即時 FPS 數字、掉幀率、趨勢圖——AF#1 對 profiler／即時儀表的否決照舊有效，本裁決只解禁「凍結幀離散事件」這一個形狀。
> * **未採用的選項**：僅 profile/release 採集（選項 A）、心跳 watchdog 補不產幀卡頓（選項 C，會成為 `lib/` 第一個常駐 Timer）。
> * **⏳ 排程前的實測閘門（必過）**：debug 下有幾種**一次性長停頓**不是乘法膨脹，可能直接超過 700ms——某段程式第一次執行的 JIT 編譯（如每條路由第一次 push）、冷啟動頭幾幀、hot reload 後的重建、shader 首次編譯。須以**實機 debug build** 照固定腳本操作一輪（冷啟動 → 每條路由第一次進入 → 一次 hot reload → 一般捲動），用臨時 `addTimingsCallback` probe（量完還原、不 commit）記錄每幀 `totalSpan` 分佈，結果寫回本節：
>   * 正常操作下**幾乎沒有** ≥ 700ms 的幀 → 閘門通過，可排程。
>   * 正常操作下**常態出現** ≥ 700ms 的幀 → 本裁決在 debug 下不成立，**須重新裁決**（選項 A 為現成候選）。
>
> **📏 實測結果（2026-10-16 · Android 實機 debug build · `example/` · 單輪）：閘門通過。**
> * **總覽**：共 307 幀；≥ 100ms 共 22 幀（約 7%）；**≥ 700ms 為 0 幀**；最慢一幀 `total=424ms`（`wait=295`、`build=17`、`raster=111`），距門檻約 1.65 倍餘裕。
> * **慢幀分佈**：多數慢幀卡在 `raster`（40～110ms），符合 debug 無 AOT、shader 首次編譯的特性。frames 276～296 出現一串 `wait` 偏高（最高 295ms），形狀符合 hot reload 或首次進頁面時的 JIT 停頓——正是原本擔心會衝破 700ms 的那類一次性停頓，實測最高 424ms。
> * **反向佐證 AF#1 原判**：若門檻設為 32ms，這 307 幀中至少 22 幀會被判為掉幀，時間軸必被洗版；700ms 正好避開。
> * **時間分段**：`total` 不等於 wait＋build＋raster 相加，差額是 build 結束到 raster 開始之間的 raster 執行緒排隊時間——以 `totalSpan` 判定會一併涵蓋，符合 §Z2 的判定式。
> * **限制**：單一台 Android 實機、單輪、裝置型號未記錄；307 幀偏短。量測用的臨時 probe（`addTimingsCallback` 逐幀印出 `totalSpan` 與三段耗時）已移除，未 commit。若日後在較低階裝置或 iOS 實機補測出現常態 ≥ 700ms 的幀，須回頭重新裁決。
> * **結論**：§P20 解除「實測閘門」限制，可依第八部分 §Z2 的形狀排程開發。

* **痛點**：Slow Rendering 是 Core Vital，直接影響商店能見度。Play Console 只給**聚合百分比**（知道多爛、不知爛在哪一步）。app 內時間軸能提供 Console 拿不到的「烂在哪個事件之後」維度。
* **好品味設計（核心洞察）**：
  > 掉幀不是一個要顯示的「當前 FPS 數字」（那是被否決的即時儀表、切斷前後文的點查詢）。它是一個**帶時間戳的離散事件**，該落進混合時間軸。
  >
  > **2026-12-26 補記**：FPS 數字已由 §P47 解禁，但只顯示在獨立的 Performance 分頁。本節的凍結幀事件不變，仍是時間軸上唯一的幀效能事件。
  - 新增 `JankEntry implements TimestampedEntry` + `JankInspector`（內含 `RingBuffer(500)` + 掛 `onMutate`），走「新增緩衝型維度」標準三件套。
  - `SchedulerBinding.instance.addTimingsCallback((List<FrameTiming>){...})`：`buildDuration + rasterDuration` 超門檻（預設 32ms）即記一筆。
* **公開 API**：建構式旗標 `bool capturePerformance = false`（對齊 `captureUncaughtErrors`/`captureLifecycleEvents`）+ `Duration jankThreshold`（對齊 `slowRequestThreshold` 門檻慣例）。**非** `registerXxx` 註冊式——緩衝型套件內建，不是 Host 註冊的即時查詢型。
* **重用**：kit 已 import `SchedulerBinding`（`console_tab.dart` 用 `endOfFrame`）。零新相依。
* **鏈推斷價值**：一次 700ms 凍結夾在時間軸的 network 回來、route push、db 查詢之間，讓「凍結發生在哪個大 JSON 之後／哪次跳轉當下」變成看得見的因果脈絡；且能分辨 build 期 jank（同步 decode／巨大 rebuild）與 raster 期 jank——這本來就需要前後文，非單一數字能給。
* **🔴 動工必讀（3 個 lens 都獨立點出的實作地雷）**：
  > `JankEntry.timestamp` **絕不能**用 `FrameTiming.timestampInMicroseconds`——那是 dart:ui 的 **monotonic 時鐘**（自 engine 啟動計時），不是 wall-clock epoch。既有 4 維 timestamp 全是 `DateTime.now()`。直接換算會讓 jank 事件在 `mergedTimeline` 降序排序時全甩到最舊端，**「掉幀在哪個 network 之後」這個唯一賣點當場歸零**，且單測不易抓（本機時間看似合理）。
  >
  > **正解（最笨最對）**：callback 觸發當下用 `DateTime.now()` 當 timestamp（延遲數十 ms，對因果排序精度綽綽有餘）；frame 的 build/raster **duration** 照實記進 payload（monotonic diff 的正當用途，不受 epoch 影響）。
* **次要**：Web 平台 `FrameTiming` 上報不完整，需明講降級（不 crash 但「四平台一致」在 Web 打折）；`TimelineSource` enum 加 jank 要同步 `mergedTimeline` / console_tab filter chip 三處。
* **Effort**：low~medium ｜ **排查價值**：⭐⭐⭐⭐⭐（對齊 Core Vital，鏈推斷價值最高）
* **📌 2026-10-16 量測定義勘誤**：本節判定式、時間戳與事件形狀有數處錯誤，實作時以第八部分 §Z2 為準（本節上方原設計保留作紀錄）。
* **✅ 實作現況（PR #207 · 2026-10-20 合入 main，issue #206）**：依 §Z2 形狀落地——新增 `lib/src/core/performance_handler.dart`（`PerformanceHandler`），`FlutterInspector` 新增 `capturePerformance`（預設 false）與 `frozenFrameThreshold`（預設 700ms，須大於零），逐幀以 `totalSpan >= threshold` 判定，寫成 `LogLevel.warning` 進既有 log 維度（`Frozen frame (Nms[, K frames]) · <page>`，`data` 帶 `totalSpanMs`／`vsyncOverheadMs`／`buildDurationMs`／`rasterDurationMs`／合併時 `frameCount`），native 以 `rasterFinishWallTime` 為時間戳、Web 或值異常時退回 `DateTime.now()`，`detach()` 移除 callback 並 flush 未發布的合併事件；排版邊界按鈕在 `reassembleApplication()` 前呼叫 `markSelfInducedReassemble()` 排除自造停頓；example 開啟 `capturePerformance` 並加「Simulate Frozen Frame (900ms)」按鈕。與提案／§Z2 的差異：**(1) 合併判定**為前一凍結幀 `rasterFinish` 到下一幀 `vsyncStart` 間隔 ≤ 300ms（固定常數），遇正常幀即收尾；**(2) 公開 API 多出兩處**——`FlutterInspector.markSelfInducedReassemble()` 與 `log()` 的可選 `timestamp` 參數；**(3) 自造停頓排除**是一次性旗標，只略過標記後下一批 timings 裡第一個超標幀，該批結束即清除，標記前先 flush 既有合併事件；**(4) `clearLogs()` 會丟棄**尚未發布的合併事件；**(5) 時間戳與頁面標籤**取合併序列的第一幀；**(6) example 只做 `onPressed` 忙等**一種（驗 vsyncOverhead 段），未做 §Z2 建議的 `build` 內忙等版本；**(7) 建構時即註冊 callback**，須在 binding 初始化後建立 inspector。callback 內例外以 `debugPrintStack` 隔離。零新相依。

### §P21. 記憶體壓力事件（併入 `captureLifecycleEvents`）— ✅ 已完成（PR #155）

> **⚠️ 2026-10-16 發現既有缺陷**：Android 上 app 每次切到背景都會記一筆 `Memory pressure` warning（engine 把 `TRIM_MEMORY_UI_HIDDEN` 也轉成 memory pressure），「OOM/LMK 唯一前導信號」的定性在 Android 上被稀釋。詳見第八部分 §Z1-5。**✅ 已修正（PR #205 · 2026-10-19）**：`lifecycleState` 為 `hidden`／`paused`／`detached` 時直接丟棄不記，`inactive` 仍記錄。

* **痛點**：Memory usage（RSS+Swap / Bitmap）Feb 2027 強制。真正的 RSS 數值需 platform channel（粗糙且跨平台不一），但 **OOM/LMK 前的「記憶體壓力」是 Dart 層唯一拿得到的前導信號**。
* **好品味設計**：
  > `WidgetsBindingObserver.didHaveMemoryPressure()` 是 Flutter SDK 內建回呼，而 kit 的 `LifecycleHandler` 已經是 observer——**多接一個 callback 即可**，寫進既有 log／lifecycle 時間軸，不新增 Entry/Inspector/RingBuffer。
* **公開 API**：**已裁決併入既有 `captureLifecycleEvents`**，不新增 `captureMemoryPressure` 旗標——兩者是同一個 `WidgetsBindingObserver` 上的 callback、共用同一組 attach/detach 生命週期，拆兩個旗標只是多一個特殊情況。
* **重用**：`LifecycleHandler` 既有 observer + 既有 log 維度。零新相依。
* **鏈推斷價值**：把 OOM 前唯一的 Dart 層前導信號插進時間軸，讓 crash 前的 memory pressure 與其之前的 network/route/db 並排，讀出「壓力密集出現在載入大圖之後」這種因果推斷。
* **Effort**：trivial ｜ **排查價值**：⭐⭐⭐⭐（強化既有維度，零風險，建議當暖身第一項）

#### ❌ 曾嘗試強化並整案撤回：附加 ImageCache 水位（Issue #158 · 2026-09-08）

> **結論先講**：**這條路不通，別再提**。不是實作沒做好——實作做完了、584 測試全綠、
> analyze 零新增，是**功能的前提被 SDK 行為打穿**。Issue #158 的分支已重置，零程式碼留下。

**原提案**：在既有那筆 warning 的訊息尾巴附上事件當下的 ImageCache 水位——

```
現況：Memory pressure · HomePage (/home)
提案：Memory pressure · HomePage (/home) · imageCache 98.2 MB/100.0 MB (212 imgs)
```

賣點是**否證能力**：水位只有 3 MB 就能當場排除圖片方向，省下翻圖片程式碼的時間。
「排除一個方向與指出一個方向同等有用」——這個論點本身沒錯，錯的是它建立在
「pressure 當下讀得到有意義的水位」這個**未經查證的假設**上。

**死因：`PaintingBinding` 在通知 observer 之前就把快取清空了。**

```dart
// packages/flutter/lib/src/painting/binding.dart:160
@override
void handleMemoryPressure() {
  super.handleMemoryPressure();
  imageCache.clear();                      // ← 先清空
}

// packages/flutter/lib/src/widgets/binding.dart:1372
@override
void handleMemoryPressure() {
  super.handleMemoryPressure();            // ← 這一步走到上面那個 clear()
  for (final observer in List.of(_observers)) {
    observer.didHaveMemoryPressure();      // ← 才輪到我們讀
  }
}
```

關鍵在 mixin 順序：`WidgetsFlutterBinding` 的清單是
`... PaintingBinding, SemanticsBinding, RendererBinding, WidgetsBinding`，
**`WidgetsBinding` 在最後、其覆寫最先執行**，而它第一件事就是 `super`——
往前走到 `PaintingBinding` 執行 `imageCache.clear()`。清空完成後，才輪到通知 observer。

**實測證據**（spy observer 讀同一個 cache 實例，非推論）：

```
BEFORE pressure:  size=256  count=1
INSIDE observer:  size=0    count=0      ← didHaveMemoryPressure() 讀到的
AFTER  pressure:  size=0    count=0
```

**後果是功能價值歸零，且反轉為危害**：該功能永遠只會輸出
`imageCache 0 B/100.0 MB (0 imgs)`——分子與張數恆為 0，唯一有值的是分母
（`maximumSizeBytes`，`clear()` 不動它）。於是原本的兩列判別塌成一列：

| 原設計預期顯示 | 實際永遠顯示 | 排查者會得到的結論 |
|:---|:---|:---|
| `98.2 MB/100.0 MB` → 圖片層有事 | — | 永遠看不到 |
| `3.1 MB/100.0 MB` → 不是圖片 | `0 B/100.0 MB` | **「不是圖片問題」——即使圖片正是問題** |

這是**假否證**：它會讓排查者主動排除正確的方向。踩到的正是本文件在
**Anti-Feature #3（拒絕 HAR timing 的假精度）** 與第七部分**拒絕「總記憶體估算值」**
時用的同一條判準——**假精度比沒有資訊更糟**，因為讀者會照著錯的數字推錯方向。

**已排除的變通方案**（皆實查，非推測）：

| 方案 | 判定 |
|:---|:---|
| 改讀 `liveImageCount`（`clear()` 不清 live images） | ❌ 實測在 observer 內同為 **0**，無可用的替代存活指標 |
| 只在測試環境有問題、真實 OS 事件不同路 | ❌ 不成立。`services/binding.dart:177` 收到系統 `memoryPressure` 訊息後走**同一個** `handleMemoryPressure()`，沒有第二條路徑 |
| 只是某個 SDK 版本的行為 | ❌ 不成立。3.41.9 與 3.44.1 上述兩段程式碼**逐字相同**，涵蓋 `pubspec.yaml` 宣告的整個支援範圍（`flutter: ">=3.10.0"`） |
| 覆寫 binding，在 clear 之前取值 | ❌ 要求 host 改用套件提供的 custom binding，破壞「接線零改動」前提，成本遠超價值 |

> ~~**該需求的正確形狀是 §P25（ImageCache 水位計）**~~——不綁任何 OS 事件，
> 在使用者主動查看的那一刻讀取，那個時點的值是真的。
>
> **⚠️ 2026-09-10 更新**：§P25 本身已裁決不排程（讀一次的形狀撐不起其宣稱價值，
> 詳見該節）。**故 Issue #158 這條需求目前無可行形狀**——「不綁 OS 事件」的方向依然正確，
> 但唯一能讓它有用的常駐形式需輪詢，而輪詢踩 Anti-Feature #1，與 §P20 綁定待裁決。

**🔴 本案最該記住的教訓（方法論，不是技術細節）**：

規格階段確實做了實查，查證的是「`currentSizeBytes` / `maximumSizeBytes` / `currentSize`
三個 getter 存在、公開、純 Dart、零相依、O(1)」——**這些全部正確**。
但**沒有查證「在 `didHaveMemoryPressure()` 這個時點，讀到的值是否有意義」**。

**前者是 API 存在性，後者才是功能可行性。把前者當成後者的證明，就是這次的失誤。**
review 階段的 mutation testing 之所以能揭穿它，是因為它問的不是「API 在不在」，
而是「改壞了測試會不會叫」——四個接線 mutation 有三個逃逸，才順藤摸瓜挖出恆零的根因。

> **可執行的防範規則**：日後規格涉及「在特定時點讀取外部狀態」時，
> **必須實測該時點的值**（寫個 spy/probe 跑一次），不能只確認 API 存在。
> 這條成本是十幾行拋棄式測試碼，換掉的是一整輪實作 + review + 撤回。

### ~~§P22. 權限被拒便利方法（`permissionDenied(...)`）~~ — ❌ 不排程（2026-09-11）

* **痛點**：Permission Denials 是 Additional vital。但 Flutter framework **無任何 permission binding**——沒有可被動訂閱的全域信號源（實查 `network_notifier_io.dart`：kit 只在自己的 call site 拿得到權限回傳值）。
* **好品味設計**：
  > 不設新緩衝型維度（沒有可掛的觀測源）。提供薄便利方法讓 **host 在拒絕的 call site 主動記入既有 log**，帶 `activeRoute` 錨點。
* **公開 API**：`permissionDenied(permission, {activeRoute})`——對齊既有 `log`/`logNetwork`/`database` 每維度一具名 forward 的慣例（**非** `capture` bool flag，因為 kit 無法自動觀測、只能被動接收 host 餵的資料）。
* **哲學審查提醒**：philosophy lens 判為 **weak**——它**不提供新的因果原料**（permission 資訊 host 在 call site 已握有），kit 只多貢獻 `activeRoute` 錨點與時序。價值真實但有限，API surface 是否值得暴露待定（可能只需文件示範用既有 `log` 記即可，不必新增方法）。
* **Effort**：trivial ｜ **排查價值**：⭐⭐

#### ❌ 裁決：不排程（2026-09-11）

上方「弱但有用」的定性經兩點實查後不成立，本項降為不排程。

**一、`activeRoute` 錨點不是本項的貢獻——既有 `log()` 已經自動帶了。**

實查 `lib/src/core/flutter_inspector.dart:380`：`log()` 內部固定填入
`activeRoute: _currentTopPageLabel()`，host 不必自己查、不必手動塞。於是：

```dart
// host 現在就能寫，activeRoute 自動帶上
FlutterInspector.I.log('[permission] camera denied', level: LogLevel.warning);

// §P22 原提案
FlutterInspector.I.permissionDenied('camera');
```

**兩者產出完全相同**，差別只有省下幾個字元與統一字串格式。原提案簽章
`permissionDenied(permission, {activeRoute})` 更是錯的——開放 caller 傳
`activeRoute` 會與 `log()` 的自動填值製造第二份真相。本項包裝的東西本來就零成本，
價值不是「有限」，是**趨近於零**。

**二、致命問題：全清單唯一需逐 call site 手動埋的維度，且部分覆蓋比零覆蓋更危險。**

kit 其餘維度皆為被動觀測，host 接線一次之後自動全捕獲：

| 維度 | 接線方式 | 漏記可能 |
|:---|:---|:---|
| network | Dio interceptor 接一次 | 零——所有請求自動進 |
| nav | `NavigatorObserver` 掛一次 | 零——所有跳轉自動進 |
| db | source 註冊一次 | 零 |
| uncaught error | 三路 hook 接一次 | 零 |
| **§P22 權限** | **逐個權限 call site 各埋一次** | **完全取決於開發者記性** |

這與**已取消的 §P10 Rebuild 異常偵測同一條死因**——「全清單唯一需逐 widget 接線，
非 app 層級 flag」。§P22 是同一句話的 call site 版本。

而漏埋的後果比沒做更糟：host 埋了 5 個權限點、漏掉第 6 個，排查者看到時間軸上
有其他權限事件，會**合理推論「kit 會記權限，沒出現代表沒發生」**，然後往錯方向查。
**沒有這功能時排查者知道這塊看不到，會去別處找；有了但不完整，反而給出看似完整的答案。**
這正是本文件否決 §D4「表內資料搜尋」用的同一條判準（半殘檢索比沒有更危險）。

**需求的實際覆蓋者**：既有 `log()`。README 若要寫食譜，**必須同時寫明其不具完整性**——
不可暗示「照這樣埋就有權限觀測能力」，因為那個完整性取決於記性，而記性不是能力。
本項的正確歸屬更接近第七部分的「❌ app 內不可觀測（誠實劃界，勿浪費工）」，
而非待辦清單。

### ~~§P23. Crash 前因果鏈快照（強化既有 `captureUncaughtErrors`）~~ — ❌ 不排程（2026-09-10）

* **痛點**：Crash rate 門檻 1.09%（Core Vital）。kit 已有 `captureUncaughtErrors`，但目前只記「錯誤本身」。
* **方向（尚未細設計）**：crash 發生時，既有 `mergedTimeline` 已天然保留了 crash 前的完整 log/network/nav/db 事件鏈——診斷報告已能匯出。待評估的是「是否需要在 crash 當下自動觸發一次診斷報告匯出/標記」，讓 QA 拿到的 crash 報告自帶前因果鏈。
* **注意**：這必須小心不要變成被否決的「錯誤上下文快照」（§P2，固定挑幾個維度釘在 error 旁 → 預設因果單線）。正解仍是完整 `mergedTimeline`，此項頂多是「crash 時自動觸發既有匯出」，不新增快照機制。
* **Effort**：low ｜ **排查價值**：⭐⭐⭐（待確認是否與既有診斷報告重疊）

> **❌ 2026-09-10 裁決：不排程。** 上方「待確認是否與既有診斷報告重疊」的疑問已有答案——**重疊**。
> 三條死因：
>
> 1. **因果鏈零新增**。本節自己已寫明「既有 `mergedTimeline` **已天然保留**crash 前的完整事件鏈
>    ——診斷報告**已能匯出**」。扣掉這句，本項剩下的全部內容只有「**自動**觸發」四個字。
>    這與 §P2 被否決的死因同構：把已經在 timeline 上的東西換一個位置，不是新增維度。
> 2. **崩潰路徑上執行匯出，是拿宿主的穩定性換便利**。`captureUncaughtErrors` 觸發的時刻是 app 正在死的時刻，
>    在該 handler 內做字串組裝 + 檔案 IO／share sheet 有三個具體風險：
>    ① **error storm**——一次 crash 常連帶噴數十筆（`FlutterError.onError` 逐 widget 報），
>    每筆都觸發匯出會產出數十份報告或直接卡死；`UncaughtErrorHandler._lastLoggedDetails`
>    只去重「同一錯誤的雙擊」，擋不住這個。
>    ② **匯出自身拋例外** → 在 error handler 裡再拋錯 → 遞迴。
>    ③ **share sheet 需 `BuildContext`**，而 crash 當下 widget tree 可能正在垮（踩 flutter-styles §7.5）。
>    debug 工具在宿主崩潰時唯一該做的是**不要讓崩潰更糟**（Never break userspace）。
> 3. **縮到安全形狀後與 §P24 重疊**。若把「自動匯出」降級為「只在既有 log entry 的 `data` 打一個
>    `isCrash` flag、由 §P7 的 `_kErrorRowTint` 機制上色、匯出仍由使用者按既有按鈕」——
>    崩潰路徑上零 IO、零 context、零字串組裝，三個風險全繞開，但**剩下的價值（讓你知道剛剛 crash 了）
>    已由 §P24 crash 系統通知（Issue #156，已完成）接走**，差別僅在系統通知 vs timeline 內標記。
>
> **重啟條件**：出現「QA 拿到的 crash 報告漏了前因後果」的**真實**回報（非推測）。屆時先確認
> §P24 通知 + 既有手動匯出為何不足，再談自動化。

### §P24. Crash 系統通知（Crash Notification）— ✅ 已完成（Issue #156 · 2026-09-06）

* **痛點**：套件僅在 API 呼叫時推送系統通知（`showNetworkNotification`），**崩潰發生時沒有任何系統層級的即時提示**。App 在背景時，QA／開發者完全不知道剛剛發生 crash；即使在前景，也得主動打開 dashboard 才會發現 error 進了 timeline。**網路異常有通知、崩潰卻沒有——這個不對稱沒有正當理由。**
* **好品味設計（核心洞察）**：
  > 不要新增 `CrashNotifier` 類別。那會複製一份 init／permission／平台守衛邏輯，且 `_io`/`_web` 雙分支各再多一份——四份檔案的維護成本，換一個「語意不同」的假需求。
  >
  > 正解是把「一則通知」的身分（id + channel）參數化，`NetworkNotifier` 就成為這個通用能力的**其中一個呼叫者**，crash 只是**換參數再建一個實例**。
  - `_notificationId` / `_channelId` / `_channelName` 由 `static const` 改為 `final` 實例欄位，新增 `NetworkNotifier.crash()` 具名建構式（此即 §P11 重構本體）。
  - crash 與 network 的四點差異，全部從「crash 是**離散事件**而非持續更新的摘要」這一點推導而出：獨立 id（不互相覆蓋）、獨立 channel（可分別靜音）、`ongoing: false`（可滑掉）、不執行 legacy channel 刪除（那只屬於 network）。
* **公開 API**：建構式旗標 `bool showCrashNotification = false`（對齊既有 `showNetworkNotification` 慣例）。
  > **刻意不自動開啟 `captureUncaughtErrors`**：安裝全域 error hook 是 host 的決定，套件不代為決定。兩者需搭配使用，已在 dartdoc 明講。
* **重用**：三個 crash hook（`FlutterError.onError` / `PlatformDispatcher.instance.onError` / `ErrorWidget.builder`）**皆已存在**於 `uncaught_error_handler.dart`，本功能**不新增任何 hook**；`AlertThrottler` 邏輯零修改（crash 持有自己的實例，與 network 節流互不干擾）。
* **接線點的判斷**：通知掛在 `UncaughtErrorHandler` 的 `onLog` callback，**不是** `FlutterInspector.log()`——後者是公開 API，掛在那裡會讓 host 自己的 `log(level: error)` 也跳通知，那不是「crash 通知」。
* **自動繼承既有去重**：`UncaughtErrorHandler._lastLoggedDetails` 已處理「`FlutterError.onError` + `ErrorWidget.builder` 對同一錯誤雙擊」，通知走在 log 之後，不需另寫一套。
* **🔴 實作教訓（條件匯出的驗證方式）**：`_io`/`_web` 簽章漂移是本次最大破壞風險（CLAUDE.md 不變式 #4），而 **`flutter test` 完全抓不到**——測試跑在 VM 上全程走 `_io`，`_web.dart` 根本不會被載入，少一個建構式也能測全綠。
  > **且 `example/` 不能當關卡**（2026-09-06 實測）：它依賴 ObjectBox（native-only、`dart:ffi`），在該目錄跑 `flutter build web` **永遠失敗且與本功能無關**。正解是建一個只依賴本套件的最小 harness，讓兩個建構式都進編譯圖後 `flutter build web`——**編譯器擋得住，人眼擋不住**。
* **Effort**：low（實際落地 5 任務）｜ **排查價值**：⭐⭐⭐⭐（補上網路／崩潰的通知不對稱，QA 背景測試場景剛需）

### §P26. Agent 交接提示（Agent Handoff Prompt）— ✅ 已完成（Issue #160 / PR #161 · 2026-09-12）

> **痛點**：排查者在 detail view 看到一筆失敗後，要把它交給 coding agent 處理時，
> 得手動複製訊息、翻時間軸找前後文、再自己組成一段說明。既有的「Copy / Share」
> 只給得出**單筆事件**，而 agent 真正需要的是「這件事發生前，同一頁還發生了什麼」。

* **好品味設計（核心洞察）**：
  > 不新增維度、不新增 buffer。所需資訊全部已在 `mergedTimeline()` 上——
  > 缺的只是一個把「錨點事件 + 同路由的稍早事件」組成文字的純函式。
  - 新增 `lib/src/utils/agent_prompt.dart` 的 `buildAgentPrompt(entry, {timeline, redact, maxTraceBackEntries})`，
    輸出四段式 Markdown：誠實邊界宣告 → Observed event → Where（stack trace）→ Earlier on this route → Task。
  - 兩個 detail view 的既有 `PopupMenuButton<_ShareAction>` 各加一個 `agentPrompt` 值
    （文案「Copy prompt for AI agent」），**不新建按鈕**。
* **實際落地與原構想的差異**：
  - **回溯範圍不是固定時間窗，而是「同一 `activeRoute` 且早於錨點」**，走到路由進入點即停。
    這與 §D3／§P2 兩度否決的「±5s 固定窗」不同——邊界由使用者實際的導航行為決定，不是猜的。
  - 走訪上限 `maxTraceBackEntries`（預設 50）是**保險絲不是常規限制**，且**觸頂時會在輸出中揭露**，
    避免 agent 把被截斷的歷史讀成完整歷史。
  - Prompt **刻意不給推測原因**：kit 有執行期事實但沒有 codebase，講錯的原因比不講更貴。
* **連帶落地：`activeRoute` 錨點補齊三維度**（本項的前置，原本只有 `log()` 有）：
  - `NetworkEntry.activeRoute`：於 `logNetwork()` 統一蓋章而非各 interceptor hook 自行處理，
    避免三個 hook 漂移；**送出時捕捉、完成時不覆寫**（回答的是「誰發起這個呼叫」，
    請求在途中使用者可能已離開該頁，蓋完成時的路由會指向無辜頁面）。
  - `DatabaseEntry.activeRoute`：於寫入時記錄。
  - `NavigatorEntry.routeLabel`：路由標籤格式的**單一真相來源**，`FlutterInspector`
    改為呼叫它而非各自複述公式；相同字串時退化為裸 `displayName`，避免 `/checkout (/checkout)`。
* **公開 API**：建構式參數 `int maxTraceBackEntries = 50`（對齊 `slowRequestThreshold` 的門檻慣例，拒絕 ≤ 0）；
  `LogDetailView` / `NetworkDetailView` 新增選填 `inspector` 參數——**為 null 時隱藏該選單項**，
  因為 dashboard 外建構的 detail view 沒有時間軸可回溯，給一個空歷史比不給更危險。
* **重用**：`mergedTimeline()`、`normalizeStackTrace()`（§P19）、既有分享選單與 redaction 旗標。
* **Effort**：實際落地 6 任務 ｜ **排查價值**：⭐⭐⭐⭐（把「排查完還要重講一遍給 agent」這段摩擦砍掉）

### §P27. Agent 分析橋接（Agent Analysis Bridge）— 🟢 設計完成、未排程（2026-09-16）

> **📄 完整設計**：[`docs/features/2026-09-15-agent-analysis-bridge.md`](../features/2026-09-15-agent-analysis-bridge.md)
> （本節為摘要；**六題全數裁決完畢、無未決項**，但**尚未排程、尚未動工**）

> **痛點**：§P26 只覆蓋了「開發者手動複製單筆事件貼給 agent」。兩個真實場景仍空著：
> **A. QA 在手機上、當下**——點一下就看到「這看起來像 token 過期」；
> **B. 開發者在電腦前、事後**——agent 能去問「那台機器剛剛發生什麼」。

* **調研結論（2026-09-15 · 2026-11-07 追蹤更新）**：GitHub / pub.dev 生態的 Flutter AI 除錯工具
  （[marionette_mcp](https://github.com/leancodepl/marionette_mcp) 最新 v0.7.0、
  [mcp_flutter](https://github.com/Arenukvern/mcp_flutter) 最新 v3.2.0、
  [flutter_agent_lens](https://github.com/dhruvanbhalara/flutter_agent_lens) 最新 v1.8.2、官方 Dart MCP）
  **全數依賴 Dart VM Service**，要求「開發者的機器 + debug build + 連線」。
  而本套件的價值場景恰好相反：**QA 的手機上、release-ish build、開發者不在現場**。
  **MCP 那條路對本套件是死路**——不是還沒做，是形狀不對。

* **好品味設計（核心洞察）**：
  > **A 與 B 不是兩個系統**。兩者要的是同一份資料，差別只在「誰來讀」與「結果顯示在哪」。
  > 當成兩條路各自設計，會產生兩份真相——正是不變式 #2 禁止的事。
  - **雙向橋接**：(1) kit 開三個具名查詢（`query` / `getDetail(id)` / `traceFrom(id)`）
    供 host 包成 tool schema 給 LLM；(2) host 把分析結論注入回 kit 顯示。
  - **方向是由內而外**（host 主動打出去），kit 不監聽任何連線——
    這同時解掉開 port 的資安風險、MCP 協定綁定、以及套件純淨性三個問題。
  - `traceFrom(id)` 直接暴露 §P26 已驗證的 `_traceBack()`，**演算法零修改**。
    若只給 LLM 扁平查詢，它會退化成在一堆 log 裡撈關鍵字，kit 的鏈推斷價值就進不到分析裡。

* **🔴 三條釘死的邊界**：
  - **API key 一律由 Host App 持有，kit 永不內建網路呼叫**。理由非偏好而是 package 的責任：
    kit 內建網路呼叫，意味著每個使用它的 App 都多一條把 log 與 response body
    送往第三方的路徑，而那些 App 的開發者不一定知情。
  - **分析結果走獨立 tab，不進 timeline**。推測不得混入事實流——
    `agent_prompt.dart` 的 `_kBoundaryNotice` 整段設計核心就是不讓這兩者混淆。
    連帶天然落在不變式 #3 的「即時查詢型」那一側。
  - **分析結果必須可追溯**，且引用關係來自 host **實際執行過的 tool call 回傳值**，
    而非 LLM 的自述——模型未必誠實報告它引用了什麼，但 tool call 的結果是事實。

* **實質裁決（2026-09-15～16，三題）**：
  - **懸空引用是假問題**。前提：kit 沒有永久儲存，故「指向已消失事件的分析沒有價值」。
    分析結果的存活**綁引用的事件**（非自己的數量上限，否則懸空只是換地方發生），
    且**不動 `RingBuffer`**——改為**讀取時過濾**（引用全失效才隱藏）。
    加 `onEvict` callback 會正面撞不變式 #1；而「在需要知道答案的那一刻去問」
    語義更正確，同 §P25 ImageCache 的裁決道理。
  - **注入介面純 append**：不可更新、不可撤回（LLM 改口就再注入一條）。
    連帶結果：**分析結果不需要自己的 id**；但**時間戳成為必要**——
    累積的矛盾結論唯一能分辨先後的依據。只開批次 `addAnalyses(List)`，
    因 worst case 是一次 LLM 回應產出多條結論，只開單筆會強迫 host 寫迴圈。
  - **Entry id 為全域遞增計數器 + 來源前綴**（`log_47`）。
    **嚴禁任何與 buffer 位置相關的方案**——索引會被重用，造成
    **靜默的錯誤引用**（分析指著無關事件而無跡象可循），比懸空更糟。
    不用 UUID：它解決的是分散式多節點碰撞，這裡是單進程單來源，等於為不存在的威脅付代價。

* **零核心修改（裁決後的意外收穫）**：`RingBuffer`、`TimestampedEntry` 契約、
  四個 inspector **全部零修改**。唯一動到既有程式碼之處是四個 model 各加一個 `final String id`
  （且該 id 排除於 `==`/`hashCode` 之外，沿用 `NetworkEntry.sourceDio` 的先例——
  否則 `copyWith` 漏傳會讓 `RingBuffer.replace()` 靜默失敗，pending 永不變 completed）。

* **❌ 刻意不做**（附死因，避免日後重提）：
  - **MCP server**：傳輸層需 stdio（App 無）或在裝置開 port（違反純淨性），
    且同場景被 VM Service 方案全面壓制。
  - **Android AppFunctions**：需 Kotlin annotation + KSP codegen（Flutter 無路徑）、
    Android 16+ 專屬、iOS 無對應物、Gemini 整合僅 private preview 且需 allowlist。
  - **嵌入 on-device model**：最小 FunctionGemma 270M `.task` 檔 **284 MB**；
    且**模型在裝置上但 codebase 不在**——小模型會產出有自信的錯誤原因，
    親手違反 kit 自訂的誠實邊界。
  > 上述三項若平台條件改變可重新裁決，但**不得在條件未變時重提**。

* **機械決定（2026-09-16 一併裁決完畢，六題全清）**：
  - **查詢回傳 JSON-safe `Map`，不做分頁**——靠 `limit`（預設 50／上限 200）+ `timeRange` 收斂。
    否決分頁的關鍵理由與 §6.1 同源：**游標會撞上 evict**（翻到第 3 頁時第 1 頁可能已消失），
    要正確處理就得引入快照，而快照撞不變式 #2。
    **`limit` 截斷必須揭露**（`total` / `truncated`），否則 LLM 會把 50 筆當全部——
    這也正是回傳 Map 而非 List 的必然結果，`List` 沒地方放那兩個欄位。
  - **分析 tab 全部重用既有元件**：引用顯示事件摘要（重用 `_oneLiner()`，
    需由私有改公開）而非 id chip、點擊原地開 detail view（走 §D6 成果 `pushInspectorRoute`）、
    失效引用灰掉並標註。**🔴 tab 隱藏判準是「從未注入過」而非「目前無可顯示」**——
    後者會讓 tab 在引用陸續 evict 後憑空消失，使用者剛剛還在看它。
  - **通知由 kit 於 `addAnalyses()` 自動發**，opt-in、持有自己的 `AlertThrottler`、
    **一批注入一則**（不可依賴節流窗擋，那是副作用非設計）、點擊跳分析 tab。
    實查確認既有機制**已完全支援**：`onTap` closure 在建構時就綁好目標 tab
    （crash → index 0、network → index 1），丟棄 payload 不是缺陷。

* **⚠️ 動工前先決條件**：新增 `NetworkNotifier.analysis()` **確實觸及條件匯出雙面**
  （不變式 #4），而 `flutter test` 抓不到 `_io`/`_web` 簽章漂移——
  須備妥最小 Web build harness（`example/` 不能當關卡，它依賴 ObjectBox 必然失敗）。
  另需四個 `copyWith` 的 id 繼承測試。

* **Effort**：未估 ｜ **排查價值**：⭐⭐⭐⭐⭐（把 A/B 兩個場景一次補上，核心類別零修改）

### ~~§P25. ImageCache 水位計（Image Cache Gauge）~~ — 🔁 由 §P48 取代（2026-12-26）

> **📌 2026-12-26 更新**：AF#1 的即時儀表條款已由使用者裁決撤銷，本項併入 §P48。節尾三個重啟條件中，第 1 項已滿足；第 3 項（分辨「本來就低」與「剛被清空」）由每秒樣本的曲線解決。第 2 項（出現真實回報）**沒有滿足**，是使用者直接決定納入，不是條件達成。下文「不開新的 Performance tab」等設計守則由第十部分取代。

> **📌 2026-10-16 綁定關係更新**：§P20 已裁決，但裁決內容只解禁「凍結幀離散事件」，**未撤銷 AF#1 對即時儀表／常駐 overlay 的否決**。本項的常駐 overlay 變體依賴的正是後者，因此**不隨 §P20 解禁，維持不排程**；若要重啟，須另就 AF#1 的即時儀表條款單獨裁決。下文「綁定待裁決」等字樣為 2026-10-16 前的記述。

> **⚠️ 本節以下設計內容維持原樣保留，但狀態已於 2026-09-10 改為不排程**——
> 死因是「形狀與價值對不上」，詳見節尾裁決紀錄。原始評估過程有價值，故不刪。

> **本項是 Issue #158 那個需求唯一可行的形狀**。該案想在 memory pressure 事件當下讀水位，
> 但 `PaintingBinding` 在通知 observer 前就清空快取，讀到的恆為 0（完整死因見 §P21 的
> 撤回紀錄）。**本項不綁任何 OS 事件**——在使用者主動查看的那一刻讀取，那個時點的值是真的。

* **設計方向**：
  - Dashboard 內常駐顯示 `currentSizeBytes` / `maximumSizeBytes` 與 `currentSize`（張數）
  - **打開時才讀，不輪詢**（三個 getter 都是 O(1)，沒有輪詢的理由；加輪詢就踩 Anti-Feature #1）
* **建議位置：Storage tab 內加一區**（`lib/src/ui/dashboard/tabs/storage_tab.dart`）
  - imageCache 本質是**即時查詢型**，與 CLAUDE.md 不變式 #3 的 Browser Source 分流**同構**
    ——呼叫時即時拉取、**不進 `RingBuffer`、不進 timeline、不加第五個 `TimelineSource`**
  - Storage tab 在 host 未註冊 source 時是空的（`flutter_inspector.dart:218` 明載套件不內建
    任何 `KeyValueBrowserSource`），剛好給它一個永遠有內容的區塊
  - **🔴 明確不開新的 Performance tab**：為單一 widget 開一個 tab 是過度工程，且會誘導未來
    往裡塞 FPS／jank 指標，**直接滑向 Anti-Feature #1**。這條先寫死，別日後重議
* **價值（四項，第 2 項是 §P21 那條路根本給不了的）**：
  1. **主動量測**，不必等 OS 出手——這才是 Google bitmap memory 頁面實際要求開發者做的事
  2. **能驗證修改有沒有效**：改 `cacheWidth` / `RGB_565` / 快取上限後，同一頁面改前 98 MB、
     改後 31 MB，一眼可證。**綁 pressure 事件的做法給不了這個**——就算它讀得到值，
     修對之後 pressure 就不來了，反而失去量測手段
  3. **有分母才看得出 LRU thrashing**：`98.2/100.0`（頂到上限、圖片反覆被踢掉又重載，
     此時 NetworkTab 會看到同一張圖被抓多次，兩條線索互相印證）vs `98.2/500.0`（只是用得多）
  4. **回收行為可觀察**：切背景再回來、pop 掉圖片牆頁面，看水位有沒有降
* **🔴 必守的誠實劃界（本項最大風險是誤導，不是技術）**：
  - 標題**必須寫 "Image Cache"**，不可寫 "Memory" 或 "RAM"
  - **絕不可湊一個「總記憶體用量」估算值**——WebView 內的圖、native plugin、`dart:ffi`
    配置的記憶體**全都不在此帳上**（cache 顯示 3 MB 而 app 實吃 800 MB 完全可能）
  - 判準同 Anti-Feature #3：**假精度比沒有資訊更糟**。§P21 撤回案就是活生生的反例
* **重用**：`PaintingBinding.instance.imageCache` 三個現成 getter、既有 `formatBytes`
  （`lib/src/utils/network_formatters.dart:48`，支援 B/KB/MB/GB/TB）。零新相依。
* **不做**：定時輪詢、歷史曲線、「快取未回收 = 洩漏」的自動判定
  （LRU 正常行為就會讓水位不降，要判定異常就得堆閾值與例外補丁——那正是 2026-09-04
  否決 `leak_tracker` 的第 2 層理由，換個包裝而已）
* **Effort**：low ｜ **排查價值**：⭐⭐⭐

> **❌ 2026-09-10 裁決：不排程。與 §P20 綁定，待「即時儀表能不能有」一次裁決。**
>
> **死因：四項宣稱價值中三項依賴連續觀察，而「不輪詢」的守則使其失效——形狀與價值對不上。**
> 逐項核對上方價值清單在「打開時才讀一次」下是否成立：
>
> | 價值 | 在「讀一次」形狀下 | 為何 |
> |:---|:---|:---|
> | 1. 主動量測 | ✅ 成立 | 讀一次就是量測 |
> | 2. 驗證修改有沒有效（改前 98 MB／改後 31 MB） | ✅ 成立 | 兩次刻意量測，中間隔一次 hot restart |
> | 3. 有分母才看得出 LRU thrashing | ❌ 失效 | thrashing 的特徵是「**反覆**踢進踢出」，單一瞬間值看不出反覆 |
> | 4. 回收行為可觀察（切背景再回來看降沒降） | ❌ 失效 | 人在 Storage tab 上時該區不會自己更新，切走再回來才重讀 |
>
> **另有一項原文未載的假陰性風險（2026-09-10 討論發現）**：OS 真的發出 memory pressure 時
> 快取已被 `PaintingBinding` 清空，此時點進 tab 看到 3 MB，使用者極可能誤判為
> 「我的圖片快取沒問題」，而事實是「剛剛才被清空過」——**清空本身不留痕跡**。
> 這是本節「誠實劃界」段落只防了「別湊總記憶體數字」、卻沒防到的另一個誤導面向。
> （交叉印證解：§P21 已完成，pressure 事件會進 lifecycle 時間軸，Console 上查得到——
> 但需使用者自己想到要對照，該區自己不會講。）
>
> **已評估並否決的變體：常駐 overlay**（2026-09-10 提出）。把水位掛在既有
> `InspectorOverlayManager`（`lib/src/core/inspector_overlay_manager.dart`，28 行，
> `OverlayEntry` + FAB）上常駐顯示於宿主 app，**確實能救回上表失效的第 3、4 項與假陰性**
> ——三者需要的都是同一件事：**連續的數值變化**。接線成本也低（基建已存在）。
>
> **但它的代價不是實作，是規則**：`imageCache` 無變更通知，三個 getter 是被動欄位，
> 「伴隨操作看變化」只能定時重讀 → **輪詢**。而螢幕上常駐一個持續跳動的記憶體數字，
> **比本節已預先釘死的「不開新 Performance tab」更接近 Anti-Feature #1 否決的即時儀表本身**，
> 且滑坡更順（既然 overlay 能顯示記憶體，為什麼不顯示 FPS？）。
> 採用此變體必須**正面撤銷或修改 Anti-Feature #1 的即時儀表條款**並定義輪詢頻率守則，
> 那是改規則的決策，不是加功能。
>
> **🔗 與 §P20 綁定的理由**：Anti-Feature #1 同時擋著 §P20 掉幀維度（旗艦、目前待裁決）。
> 兩者同源——都要求撤銷同一條規則的同一個面向。**分開裁決會自相矛盾**（准了 overlay 顯示
> 記憶體卻不准顯示 jank，無正當理由），故一併留待該條規則被正式檢討時處理。
>
> **重啟條件**（須同時滿足）：
> 1. Anti-Feature #1 的即時儀表條款被正式檢討（連同 §P20 裁決）
> 2. 出現**真實**的圖片記憶體問題回報，而非推測
> 3. 重啟時必須先解決假陰性——水位區要能分辨「本來就低」與「剛被 pressure 清空」

### 📌 2026-09-08 記憶體觀測選項全面評估（Issue #158 期間，避免日後重提）

使用者引用 Google Play 三個 Vitals 頁面（[memory-usage](https://developer.android.com/topic/performance/vitals/memory-usage)
／[lmk](https://developer.android.com/topic/performance/vitals/lmk)
／[bitmap-memory-usage](https://developer.android.com/topic/performance/vitals/bitmap-memory-usage)）
詢問本套件能否做記憶體洩漏警示或顯示記憶體資訊。逐項實查後結論如下，**前四項已否決，勿再提案**：

| 選項 | 判定 | 依據（皆實查，非推測） |
|:---|:---:|:---|
| **Anonymous RSS + Swap 數值** | ❌ **拿不到** | Google 官方頁面明載「**No in-app API exists** for reading this metric」，資料由 OS telemetry 收集後經 Play Console 呈現。`ProcessInfo.currentRss`（`dart:io`）存在，但①它是 Dart VM 進程 RSS、非 Google 定義的 anonymous RSS+swap；②本套件**刻意從不引入 `dart:io`**（`lib/src/models/diagnostic_info.dart:41` 明載此為 WASM 相容前提）|
| **LMK 事件偵測** | ❌ **需 platform channel** | Google 推薦的是 `ApplicationExitInfo` + `REASON_LOW_MEMORY`，為 Kotlin/Java API，語意是「**下次啟動時回讀**上次為何被殺」而非即時信號。Dart 層無對應 binding |
| **Bitmap memory 宣稱對齊 Play Console** | ❌ **假精度** | `imageCache` 是 Flutter 自己的圖片快取帳面，**不等於** OS 統計的 bitmap memory（後者含 malloc heap、shared memory、graphics buffer）|
| **ImageCache 水位 — 掛在 memory pressure 事件上** | ❌ **讀到的恆為 0** | `PaintingBinding.handleMemoryPressure()` 在通知 observer 前先 `imageCache.clear()`。Issue #158 實作完成後整案撤回，實測證據見 §P21 撤回紀錄 |
| **ImageCache 水位 — 使用者主動查看時讀取** | ✅ **技術上可做**，但 ❌ **不排程** | 讀取時點由使用者決定，不受 `clear()` 影響——**技術可行性成立**。但 §P25 已於 2026-09-10 裁決不排程，死因不在能力邊界而在**形狀與價值對不上**（讀一次救不回需要連續觀察的三項價值），詳見 §P25 裁決紀錄 |

> **📌 2026-12-26 更新（本表第 1、5 列的結論已變）**：
> - **第 1 列**：「本套件刻意從不引入 `dart:io`」已過期，`http_client_capture_io.dart` 已在條件匯出的 `_io` 側使用。「沒有官方 in-app API」仍然成立，但 Android 的 `/proc/self/status` 有 `RssAnon` 與 `VmSwap`，app 沙箱內能否讀取待 10.4 的 G1 驗證。§P48 會以實際名稱顯示這些數字，不宣稱等同 Play Console 的數據。
> - **第 5 列**：改由 §P48 以每秒樣本實作。
> - 第 2、3、4 列維持原判。

> **🔴 判準沿革（引用時務必分辨，否則會推導出錯誤的相鄰結論）**：
> 本表的否決與 2026-09-04 否決 `leak_tracker` 的**理由完全不同**——
> - 本表前三項是「**Dart 層拿不到**，或拿到的不是那個東西」（**能力邊界**）
> - 第四項是「**拿得到，但在那個時點讀到的值無意義**」（**時序問題**）
> - `leak_tracker` 是「**拿得到，但代價不可接受**」（`forceGC()` 反覆生成長度 30,000 的
>   List 逼 Full GC、Web 上 Retaining Path 恆為 null、Profile 模式因 `assert` 被消除而靜默失效）
>
> 三種否決不可混用。例如「記憶體資訊拿不到」這句話對第四項是**錯的**——它拿得到，
> 只是讀的時機不對。
>
> **2026-09-10 補記**：§P25 已裁決不排程，但**死因是第四種、與本表三種都不同**——
> 「拿得到、時機也對，但**讀一次的形狀撐不起它宣稱的價值**」（形狀與價值不匹配）。
> 引用時勿把它併入上述任一種，否則會推導出「ImageCache 讀不到」這個錯誤結論。

### ❌ app 內不可觀測（誠實劃界，勿浪費工）

以下 Google 信號的核心部分在 Dart 執行之前、或 OS/build 層，kit **無法觀測**，不應為湊數硬做代理：

| 信號 | 為何 app 內拿不到 |
|:---|:---|
| **DEX 優化**（Feb 2027 強制） | build-time R8 指標，runtime 零 Dart API。完全不可行 |
| **Zero-tap sign-in restoration**（Apr 2027） | 靜默重登發生在 Flutter engine attach 之前的 native `BackupAgent.onRestore`（Kotlin/Java），framework 無 binding |
| **App Startup Time** | Dart 只拿得到「首幀」這個殘缺代理；真起點（VM warmup、`Application.onCreate` 前）在 Dart 執行之前 |
| **Wake locks / Wakeups / 背景耗電** | Android kernel 電源會計，`PowerManager.WakeLock` acquire/release 在 OS 層，Dart 觀測不到 |
| **真 ANR（>5s 卡死）** | 卡死的 main isolate 連 `addTimingsCallback` 都排不進；要監看需第二個 isolate 當 watchdog，超出「單 isolate 純觀測 + 極輕相依」範疇（§P20 只能觀測「慢幀」不能觀測「完全卡死」） |

### 第七部分優先順序建議

1. ~~**§P21 記憶體壓力**（trivial、強化既有、零風險）→ 暖身首選~~ → **✅ 已完成（PR #155）**。
   Issue #158 曾嘗試為它附加 ImageCache 水位以補強收斂能力，**實作完成後因 SDK 行為整案撤回**
   （`PaintingBinding` 先清快取才通知 observer，讀到的恆為 0；死因與實測見上方 §P21 撤回紀錄）。
   該需求改由 **§P25 水位計**承接（low priority，主動查看時讀取，不綁 OS 事件）
2. **§P20 掉幀維度**（旗艦、對齊 Core Vital、鏈推斷價值最高）→ **✅ 2026-10-16 已裁決採 700ms 凍結級門檻，實機 debug 實測閘門已通過（0／307 幀 ≥ 700ms，最慢 424ms），可排程**（見 §P20 裁決段）。**✅ 已完成（PR #207 · 2026-10-20）**。以下為裁決前的原記述：與 Anti-Feature #1（2026-08-14 覆核）否決的變體同源，需先解決 debug build 誤報爭議；若裁決通過，另需把 timestamp 地雷釘死在計畫
3. ~~**§P22 權限**~~ → **已於 2026-09-11 裁決不排程**——`activeRoute` 錨點既有 `log()`
   已自動帶（`flutter_inspector.dart:397`），本項包裝成本趨近於零；且它是全清單唯一
   需逐 call site 手動埋的維度（與已取消的 §P10 同一死因），漏埋會讓排查者誤判
   「時間軸無權限事件 = 未發生權限拒絕」，部分覆蓋比零覆蓋更危險（詳見該節裁決紀錄）
   （~~§P23 crash 鏈快照~~ 已於 2026-09-10 裁決不排程——因果鏈由既有 `mergedTimeline` 覆蓋、
   崩潰路徑上做 IO 高風險、縮到安全形狀後與已完成的 §P24 重疊；詳見該節裁決紀錄）
4. ~~**§P25 ImageCache 水位計**~~ → **已於 2026-09-10 裁決不排程**，與 §P20 綁定。
   四項價值中三項依賴連續觀察，而連續觀察需輪詢、輪詢踩 Anti-Feature #1；
   常駐 overlay 變體能救回價值但要求正面撤銷該條規則，與 §P20 同源，一併待裁決。
   **Issue #158 那條需求因此目前無可行形狀**（詳見該節裁決紀錄）

> **🔴 §P21 的一條結構性風險（2026-09-08 查 Google 官方文件發現，此前未載）**：
> `didHaveMemoryPressure()` 在 Android 端是由 **`onTrimMemory`** 餵的
> （`packages/flutter/lib/src/widgets/binding.dart:400` → `SystemChannels.system` 的 `memoryPressure`），
> 而 Google 已將 `onTrimMemory` **多數 callback 標為 deprecated**，只剩
> `TRIM_MEMORY_UI_HIDDEN` 與 `TRIM_MEMORY_BACKGROUND`，理由是「**它們無法有效預防 LMK 事件**」
> （來源：<https://developer.android.com/topic/performance/vitals/lmk>）。
>
> **意義**：§P21 這個「Dart 層唯一的 OOM 前導信號」，未來**觸發密度可能比原提案假設的更稀疏**。
> 這不影響 PR #155 已落地實作的正確性，但它是 §P25 的另一個存在理由——
> **押注單一 OS 事件的排查路徑有結構性上限，主動量測不受此限**。

> 各項寫入路徑：§P20 新增 `lib/src/models/jank_entry.dart` + `lib/src/inspectors/jank_inspector.dart` + 動 `inspector_registry.dart`/`flutter_inspector.dart`/`console_tab.dart`；§P21 強化既有維度、不新增檔案（~~§P22~~ / ~~§P23~~ 均已裁決不排程）。

---

## ❌ 拒絕實現的「垃圾」功能（Anti-Features）

堅守「不走向微核心 / 過度工程」：

1. **ㄟ能 / Jank / 記憶體 Profiler** — 🟡 2026-12-26 再次部分撤銷
   - **2026-12-26 裁決（使用者決定）**：**解禁 FPS、掉幀率、行程記憶體用量、ImageCache 水位與 Dart heap 用量**，規格見第十部分 §P47 ~ §P51。原本的兩個死因這樣處理：①debug build 假掉幀洗版時間軸 → 數字只進 Performance 分頁，不進時間軸，debug build 顯示判讀提示；②單獨的儀表切斷前後文 → 圖上任一時刻可跳回 Console（§P50）。**仍然否決**：洩漏追蹤（核心決策三）、類別分配直方圖與 retaining path 分析、常駐 Timer（AF-3）、為取得 PSS／`phys_footprint` 而引入原生 plugin。以下為歷史紀錄。
   - *拒絕*：FPS 追蹤、frame drop、記憶體 profiling 是**另一個產品維度**，不是「錯誤排查」。Flutter 官方 DevTools 已有強大的 Performance/Memory view，in-app 重造只會是低配輪子。偏離主線，effort=high，**砍**。
   - **2026-08-14 覆核，維持原判**：曾評估一個看似繞得過本條的變體——不做 profiler 面板，只用 stdlib `SchedulerBinding.addTimingsCallback` 把「單幀超標」轉成一筆離散事件併入 `mergedTimeline`（零新相依，且是 app 層級 hook，無 §P10 那種逐 widget 接線問題）。**仍然否決，死因是 debug build**：debug 無 AOT、assert 全開，`buildDuration` 系統性偏慢數倍，判定掉幀會**大量誤報**而非漏報——timeline 會被假 jank 洗版，反過來污染 Console 這條原本乾淨的排查鏈。而本 kit 是 debug-only 工具，**誤判不是邊緣情況，是唯一情況**。連官方 DevTools 都須警告「debug 效能數據不具參考性、請用 profile mode」，in-app overlay 更無立場宣稱測得準。此變體與 Anti-Feature #6（第五個 `TimelineSource` 的全鏈路成本）亦有衝突，但**不必走到那一步就已出局**。
   - **2026-09-01 交叉核對補記**：第七部分的 **§P20 掉幀/凍結幀維度**由 Google Play Core Vital 角度重新提出了**同一個設計**，且未回應本條的 debug build 誤報死因。**兩節目前互相衝突，尚未裁決**——在裁決前本條維持原判，§P20 不得逕自進入排程。詳見 §P20 節首的待裁決警示。
   - **2026-10-16 裁決（部分撤銷）**：2026-08-14 覆核的前提「本 kit 是 debug-only，誤判是唯一情況」與 README 不符——README「Magical Tap & Floating Button」列明文建議把 kit 嵌進 release build 當 QA 入口，`lib/` 唯一的 build-mode 閘門只擋排版邊界按鈕（`dashboard_modal.dart:62`）。據此重新裁決：**「凍結幀離散事件」這一個形狀解禁**，以 700ms 絕對門檻回應乘法式膨脹（詳見 §P20 裁決段），但須先通過實機 debug 實測閘門。**本條其餘部分維持否決**：FPS 追蹤、掉幀率、即時儀表、記憶體 profiler 照舊不做。對本條第一句「DevTools 已有」的回應：凍結事件的價值不在量測本身，而在它夾在時間軸的 network／route／db 之間形成因果鏈；這是 DevTools 給不了的，且 DevTools 需要開發機連線，QA 裝置上的現場拿不到。
   - **2026-09-04 記憶體洩漏分析（`leak_tracker`）深入評估維持原判**：深入剖析官方 `dart-lang/leak_tracker` 後，確認其核心機制（`MemoryAllocations` 依賴 assert、`forceGC` 激進記憶體配置引發嚴重 Jank、Web/WASM 下 Retaining Path 恆為 null、以及 5 分鐘無操作導致 notGCed 誤判的特殊情況打補丁）完全不符合 In-App 偵錯器定位。堅決拒絕 Direct In-App 內建整合，維持外部獨立；記憶體排查僅保留已落地的 §P21 記憶體壓力前導信號（PR #155），詳細機制與五層分解詳見第六部分 §3 核心決策三。
   - > 附帶結論（供日後看到同類套件清單時參考）：社群「Flutter 效能／崩潰分析」套件清單對本 kit **無一適用**——後端 telemetry SDK（sentry / crashlytics / newrelic / bugly …）與本 kit「資料不出裝置」的定位方向相反；FPS 小工具（statsfl / fps_monitor …）做的事十幾行 stdlib 即可取代且 `FrameTiming` 資料更完整（分得出 build 慢還是 raster 慢），但受制於上述 debug build 問題，取代了也沒用。**崩潰捕捉本 kit 已自有**（`uncaught_error_handler.dart` 三路 chain 且保留舊 handler），不需要 armor 這類「優雅恢復」——debug 階段要的是崩潰立刻現形，不是被吞掉。

2. **跨 session 持久化 / 本機落盤的 crash history**
   - *拒絕*：把 buffer 定期寫 SQLite/Hive、重啟後還原——聽起來很美，但引入磁碟 IO、序列化版本相容、隱私（log 含敏感資料落盤）三重複雜度與風險。**排查的證據用 #3 的「一鍵匯出」帶走即可**，不需要工具自己當資料庫。違反「砍掉一半再砍一半」。**砍**。

3. **完整 HAR timing waterfall（DNS/TLS/TTFB 分段）**
   - *拒絕*：Dio 在多數版本拿不到可靠的分段 timing，硬湊出來的瀑布圖是**假精度**，反而誤導排查。保留 #4 的 total duration + timeout 判斷已足夠。匯出走標準 JSON 即可，不追 HAR 的完整 timings 物件。**砍**。
   - **2026-10-16 修訂**：刪除原保留句「HAR 匯出本身可選保留，但不偽造 timing」——HAR 1.2 規格的 `timings` 物件中 `send`／`wait`／`receive` 為必填且非負，「不偽造 timing 的 HAR」本身不存在，保留句自相矛盾。結構化匯出一律走 §P9 JSON。

4. **API Mocking / 動態回應改寫**
   - *拒絕*：同上一份 brainstorm 的判斷——在 debug overlay 裡注入 mock 規則會讓工具代碼翻倍，且極易因 debug 庫 bug 中斷宿主的正式網路流。**嚴重違反「Never break userspace」**。交給外部 proxy。**砍**。

5. **B 級 WebView 除錯器（breakpoint / step / DOM inspector / profiler / JS REPL）**
   - *拒絕*：breakpoint/profiler 需要 CDP，inline 模擬是假貨；DOM inspector 工程量爆炸且 Eruda 頁內已有（#10 Phase 0 食譜即覆蓋此需求）；JS REPL（從 dashboard 對 WebView 執行任意 JS）技術上可行但那是「操控」不是「觀測」，跨越產品邊界且有安全面問題。README 直接指路 chrome://inspect 與 Safari Inspector。**砍**（REPL 若未來需求真實再議）。

6. **WebView 專屬 tab / 第五個 TimelineSource**
   - *拒絕*：WebView log 就是 log、fetch 就是 network。加 enum、開新 tab 是為不存在的區別打補丁，會讓 filter / 報告 / UI 全鏈路長出特殊情況。provenance 用 `NetworkOrigin` + `LogEntry.data` 標記足矣。**砍**。

7. **直接相依 webview 套件（提供包裝好的 InspectorWebView widget）**
   - *拒絕*：綁死 `webview_flutter` 或 `flutter_inappwebview` 其一，就把另一半使用者關在門外（inappwebview_inspector 正是此坑）；兩個都支援則相依翻倍、版本矩陣地獄。host-injection 模式已驗證兩次（`DiagnosticInfoSource`、`DatabaseBrowserSource`），沒有理由背棄。**砍**。同理**跨 iframe / Service Worker 橋接**——複雜度與受眾完全不成比例，**砍**。

*（以下隨第四部分新增 · 2026-07-23）*

8. **State 檢查器 / Widget Tree 瀏覽器**
   - *拒絕*：DevTools 已有且做得更好。in-app 重造需要反射或大量 Element tree walk，代價高且永遠是 DevTools 的子集。**砍**。

9. **自動化測試整合**
   - *拒絕*：超出 debug inspector 邊界。inspector 的使用者是人（開發者/QA），不是 CI。如果測試需要讀 inspector 資料，那是消費端的事，不該改變 inspector 的設計重心。**砍**。

---

## 📅 下一步實作路徑（2026-07-24 重排 · 鏈推斷優先）

> **重排理由（2026-07-24）**：原四階段 Phase Plan 以「先滅紅燈」為排序原則，把 §D1 ConsoleTab 搜尋/過濾放在最高優先。重新檢視後判定這個定性有問題——
>
> **排查的核心動作是「鏈推斷」（不知道要找什麼，要看事情怎麼演變成這樣），不是「點查詢」（已知道要找什麼，把它撈出來）。** 過濾服務的是後者，而且它**主動切斷因果鏈**：搜到 3 筆 timeout，前後的 API 呼叫與路由跳轉全被濾掉。§D1 標的 🔴 紅燈紅在「ConsoleTab 缺 NetworkTab 有的東西」的**功能對稱性**，不是**排查能力**。
>
> 新排序原則：**往時間軸加資訊 → 標記已有資訊 → 檢索既有資訊 → 打磨**。判準是「這一項有沒有讓時間軸上出現原本拿不到的資訊」——有的優先，因為那才是推斷因果的原料。

### Tier 1 · 往時間軸加資訊（真正服務因果推斷）

| 項目 | 內容 | 寫入路徑 | Effort | 狀態 |
|------|------|----------|:---:|:---:|
| **§P13** App 生命週期標記 | `WidgetsBindingObserver` → 各狀態轉一筆 info log（尾巴附 top-most page） | `lifecycle_handler.dart`（新）+ `flutter_inspector.dart` | low | ✅ PR #100 |

> **本層唯一項目已完成**（PR #100，2026-07-24 合入 main）。判準是「有沒有讓時間軸出現原本拿不到的資訊」——§P13 補上「當時 app 在前景還背景」+「切換發生在哪一頁」兩個原本無從得知的維度，是真正的新資訊。實作另深化了 `detach()` 的 observer teardown 與 top-page 尾巴（見 §P13 實作現況）。**Tier 1 清空，下一步進 Tier 2。**
>
> ~~§P2 錯誤上下文快照~~ 原列於本層，已於 2026-07-24 否決（見 §P2）：它快照的導航/網路事件**本來就在 timeline 上**，是把已有資訊換位置而非新增維度；且「挑兩個維度釘在 error 旁」預設了因果單線，與「錯誤常是綜合因素」的實情衝突。

### Tier 2 · 標記已有資訊（低成本、有感）

| 項目 | 內容 | 寫入路徑 | Effort | 狀態 |
|------|------|----------|:---:|:---:|
| **§P7** Error 高亮強化 | error 行淡紅底色 | `console_tab.dart` 的 `_LogEntryRow` / `_NetworkEntryRow` | trivial | ✅ PR #101 |
| ~~**§P11**~~ → **§P1** 錯誤爆發偵測 | ~~先重構通知 channel~~（✅ 已隨 §P24 完成），再接 error 計數 + 告警 | `flutter_inspector.dart` + `dashboard_modal.dart` | ~~low +~~ low | ⬜ 下一順位（前提已就緒） |
| **§P6** Dashboard Badge | tab 的 error count badge | `dashboard_modal.dart` | low | ✅ `b4846ea` |
| **§D6** Inspector 自身頁面污染 NavigatorTab | 收斂 inspector 內部 push 的識別（**方案 B**），讓 detail view 不進使用者導航軌跡 | 新增 helper + `navigator_observer.dart` + 4 處 dashboard 呼叫端 | low | ✅ 已完成 |

> **§D6 是既有 bug 而非新功能**，排在 Tier 2 的理由是它侵蝕的是**既有功能的可信度**（NavigatorTab 的資料正確性），不是錦上添花；且污染量與排查強度成正比——越認真追查越髒。已於 2026-07-26 用 probe test 實測確認 `NetworkDetailView` 會進入 `navigatorInspector.entries`（見 §D6）。
>
> **§P7 已完成**（PR #101，2026-07-25 合入 main）。實際成本確如預估的 trivial，但 diff 主體不在高亮本身——動工才發現「網路請求是否失敗」的判定在三處各手寫一份且已漂移，收斂成 `NetworkEntry.isFailed` 並一併修掉 errorType-only 失敗不產生錯誤群組的既有 bug（見 §P7 實作現況）。**這是本輪的一條經驗**：trivial 項目的成本估在「要寫的程式碼」上通常準，但會低估「動到的既有判定有多少份」。
>
> **📝 更新（2026-09-06）**：**§P11 已隨 §P24 Crash 系統通知完成**（Issue #156），下句的「§P11 必須排在 §P1 之前」已成既成事實——通知 id/channel 已參數化，**§P1 動工時前提已就緒**，Tier 2 剩餘工作僅 §P1 本身。
>
> ~~**下一步：§P11 → §P1。§P11 必須排在 §P1 之前**，否則會被迫在 `NetworkNotifier` 內長 if/else 區分「網路摘要」與「錯誤爆發」兩種通知語意。~~ §P14 若要做，併入 §P7 的高亮機制，不單獨排程——§P7 已完成，該機制（`_kErrorRowTint` + 逐 Row 的 `tileColor` 判斷）現已存在，屆時只需多認一種 `data` flag。

### Tier 3 · 檢索既有資訊（原 Phase 1，已降級）

| 項目 | 內容 | 寫入路徑 | Effort |
|------|------|----------|:---:|
| ~~**§D1 + §P5**（**合併**）~~ | 過濾 + 點擊清過濾並捲回主時間軸 — ✅ 已完成（PR #128 · 2026-08-14）。`console_utils.dart` 由「可選」變為實際新增；入口依合併決策改以點擊過濾結果觸發，未採用 §P5 原構想的 FAB | `console_tab.dart` + `console_utils.dart` | med |
| ~~**§P3** Timeline 書籤~~ | 長按標記 + bookmark-only 過濾 + 報告前綴 — ✅ 已完成（PR #115） | `console_tab.dart` + `diagnostic_report.dart` | low |

> **§D1 與 §P5 應合併為一項**，不該分居原 Phase 1 與 Phase 4：單獨的過濾切斷前後文，單獨的 §P5 只能跳最新 error；合起來才完整——搜到 → 點擊 → 清過濾並捲到該位置 → 站回完整時間軸看前後。這也是 §D3 ±5s 側欄想解決卻解錯的問題（見 §D1 重新定性 ③）。
>
> ~~§D3 ±5s 同時段側欄~~ 已於 2026-07-24 否決（見 §D3）。**注意**：§D3 原記「由 §P2 錯誤上下文快照取代」，但 §P2 隨後亦被否決——兩者同病（都想在 error 旁另闢一塊「相關資訊」，一個用固定時間窗猜、一個用固定維度猜）。該需求的實際覆蓋者是**既有的 `mergedTimeline()`**：完整時間軸不預先挑什麼相關，把所有維度攤平讓排查者自己判斷。

### Tier 4 · 打磨（依回饋排程，寫入路徑互不重疊）

| 項目 | 內容 | Effort | 狀態 |
|------|------|:---:|:---:|
| ~~**§P8** 慢請求標記~~ | NetworkTab 的 duration 閾值 + 🐢 標記 — ✅ 已完成（PR #111） | trivial | ✅ |
| ~~**§P4** 快速複製 Diagnostic Snippet~~ | NetworkDetailView 一鍵 Agent Prompt (原構想 cURL + error payload) — ✅ 已完成（`eef782b` / Issue #160） | trivial~low | ✅ |
| ~~**§P16** 生態日誌適配器~~ | `logger` / `talker` (Observer) / `logging` 純介面轉譯適配器與 README 接線食譜 — ✅ 已完成（PR #191 / Issue #190）；logger 改用 `addOutputListener` 而非 `LogOutput` | trivial~low | ✅ |
| **§P18** 輕量網路效能統計條 | NetworkTab 頂部純計算 Stats Bar (Total / Fail / Avg Latency / Bytes) | low | ⬜ |
| ~~**§P25** ImageCache 水位計~~ | ~~Storage tab 內常駐顯示 `currentSizeBytes`/`maximumSizeBytes`/張數，**打開時才讀不輪詢**~~ — ❌ 不排程（2026-09-10）：三項價值依賴連續觀察，與「不輪詢」守則衝突；overlay 變體與 §P20 綁定待裁決 | ~~low~~ | ❌ |
| **§P19** StackTrace 非同步鏈正規化 | 框架噪聲折疊 (`[... N frames of framework internals]`) 與非同步中斷因果鏈還原 | low~med | ✅ |
| **§D4** DatabaseTab 搜尋/過濾 | 搜尋 + operation FilterChip | low~med | ⬜ |
| ~~**§P17** 原生折疊式 JSON 樹狀檢視器~~ | `JsonTreeViewer` 節點展開/折疊、路徑複製與搜尋，接上 NetworkDetailView 與 LogDetailView — ✅ 已完成（PR #169 / Issue #168）；**語法高亮經裁決不做**（文字一律主題預設色） | med | ✅ |
| **§P9** Diagnostic Report JSON | 結構化 JSON 匯出格式 | med | ⬜ |
| ~~**§P15** 鍵值儲存檢視器（KV Browser）~~ | `KeyValueBrowserSource` 介面 + **獨立 Storage tab**（非併入 Database Tab）+ 讀寫操作 + README 範例 — ✅ 已完成（PR #137） | medium | ✅ |
| ~~**§P10** Rebuild 異常偵測~~ | ~~全清單唯一需逐 widget 接線，非 app層級 flag~~ | ~~med~~ | ❌ |
| **§P32** 日誌 ANSI Escape 顏色碼濾除 | `stripAnsi()` 濾除終端彩色跳脫序列，消滅 Console 與報告中的亂碼符號（源自 §Z1-10） | trivial | ⬜ |
| ~~**§P33** Dio `FormData` (Multipart) 上傳摘要化~~ | 消除 `Instance of 'FormData'`，提取欄位與檔案檔名大小，附 `$kTruncatedMarker` 禁用重送（源自 §Z1-9） — ✅ 已完成（PR #243 / Issue #242；支援敏感檔名/欄位脫敏遮蔽與空表單防禦） | trivial | ✅ |
| ~~**§P34** Dio `ResponseBody` 與原始 `Stream` 安全友善佔位~~ | 消除 `Instance of 'ResponseBody'`，統一輸出 `[stream]$kTruncatedMarker` 佔位符，絕不排空業務 stream 且自動停用串流重送（源自 §Z1-8） — ✅ 已完成（PR #245 / Issue #244） | trivial | ✅ |
| ~~**§P35** 細節區塊獨立一鍵複製~~ | Headers / Body / StackTrace / Data 標題列獨立複製按鈕，引入 `safeCopyToClipboard` 安全防護（源自 §Z4 單區塊複製） — ✅ 已完成（PR #266 / Issue #265；`DetailSection.copyText` + `DetailCopyButton` + `formatHeaders` + `rawJson`，空區塊隱藏按鈕；既有 10 處裸 `Clipboard.setData` 留待 §Z1-6） | trivial~low | ✅ |
| ~~**§P36** 雙元件間距標尺與像素測距~~ | 【UI 探測】1D 區間投影距離算法計算兩元件相對間距與四周 padding，雙單位 (dp + px) 標尺與文字導出 — ✅ 已完成（PR #233 / Issue #232） | low~med | ✅ |
| ~~**§P37** 高精準度觸控取樣放大鏡~~ | 【UI 探測】Flutter 原生 `RawMagnifier` + `IgnorePointer` 局部放大，Web 條件降級 — ✅ 已完成（PR #231 / Issue #230） | low | ✅ |
| ~~**§P38** 純 Dart 系統環境自動快照~~ | 【系統環境】`PlatformDispatcher.instance.views.firstOrNull` 空安全防禦，榨乾純 Dart 元數據補齊報告 — ✅ 已完成（PR #268 / Issue #267；報告 Header 新增 Platform／System locales／Screen／Flutter image cache 四列，另以內建預設 source 自動填 App version／Device／OS） | low | ✅ |
| ~~**§P39** Dio 攔截器 Fail-Safe 雙重防禦~~ | 【網路防禦】`on Object catch` 防止 Error 逃逸 + boolean guard 確保 `handler.next()` 單次保證執行 — ✅ 已完成（PR #237 / Issue #236；實作為 `handler.next` 移至 try-catch 後的單一出口，未用 boolean guard） | trivial | ✅ |
| **§P40** 呼叫堆疊框架智慧折疊 | 【日誌排查】主體（Concise/Raw 切換 + 框架折疊）已由 §P19 完成（PR #149，`log_formatters.dart:95` `normalizeStackTrace`）；剩餘缺口僅「折疊後 0 行時退回 raw」，縮為對既有函式的小修補 | trivial | 🟡 |
| ~~**§P41** 篩選標籤動態數量徽章~~ | 【控制台互動】ConsoleTab FilterChip 動態統計事件計數徽章（純無狀態投影） — ✅ 已完成（PR #239 / Issue #238；計數隨 ConsoleTab 重建更新，不另監聽 `revision`） | trivial | ✅ |
| **§P42** Overlay 掛載根層解析與安全退回 | 【掛載防禦】`attach([context])` 支援 `rootOverlay: true` 並在 context 位於根組件之上時退回 `navigatorKey.currentState?.overlay`，防禦掛載靜默失敗（源自 §Z1-11） | trivial~low | ⬜ |
| **§P43** 診斷報告與 Agent Prompt 匯出管道單一真相對齊 | 【匯出與脫敏】補齊 `agent_prompt.dart` 對 `DatabaseEntry.data` 的 `redactHeaders` 遮罩、`diagnostic_report.dart` 導航事件 `queryParams`/`argParams` 輸出與 `_routeLabel` 委派 `NavigatorEntry.routeLabel`（源自 §Z1-12） | trivial | ⬜ |
| **§P44** `.pubignore` 發版 Tarball 瘦身與本機產物洩漏防護 | 【發版衛生】補齊 `.pubignore` 排除 `test/`、`CLAUDE.md`、`best_practices.md`、`Makefile`、`Podfile.lock`、`**/Pods/`、`local.properties` 等開發與本機產物（源自 §Z1-13） | trivial | ⬜ |
| ~~**§P45** 路由參數敏感鍵遮蔽排除布林與效期元數據誤殺~~ | ~~【路由脫敏】`isSensitiveRoutingKey` 排除 `is_*`/`has_*` 布林旗標與 `*_expired`/`*_type`/`*_mode` 等非機密元數據誤遮~~ — ❌ 已否決（2026-12-05；額外啟發式白名單徒增使用混淆，維持單一 `redactSensitiveData` 布林開關，個案交由 export 後自調；分支 `fix/202611/263-routing-sensitive-key-whitelist`／PR #264 不合併） | ~~trivial~~ | ❌ |
| **§P46** Dart VM Service 唯讀擴充介面 | 【外部工具】`ext.flutter_inspector.*`，供開發機上的 agent 查詢時間軸。規格在該分支的 `docs/features/2026-12-21-vm-service-extensions.md`，本文件只登記編號 | — | 🔵 PR #275 開啟中（Issue #274） |
| **§P47** FPS 監控 | 【效能】`addTimingsCallback` 取樣、獨立 Performance 分頁，不進時間軸（第十部分） | medium | ⬜ |
| **§P48** 記憶體監控 | 【效能】Process RSS、Android RSS anon + swap、Image cache，取代 §P25（第十部分） | medium | ⬜ |
| **§P49** 深色儀表板主題 | 【介面】石墨底加單一 teal，分 49a 主題基礎與 49b 各頁樣式；`customTab` 維持宿主主題（第十部分） | low + medium | ⬜ |
| **§P50** 效能數據接回因果鏈 | 【效能】圖表跳回 Console 該時刻、診斷報告表頭（第十部分） | low~medium | ⬜ |
| **§P51** Dart heap 用量 | 【效能】debug／profile 經 VM Service 讀 heap used／capacity／external，含手動 GC（第十部分） | medium | ⬜ |

> **2026-12-26 新增（§P47 ~ §P51）**：五項有先後依賴，不適用本層「寫入路徑互不重疊、依回饋排程」的規則，順序以第十部分 10.5 為準。

> **2026-11-07 第三方工具最新版本調研與自查新增（§P43 ~ §P45 / §Z1-12 ~ §Z1-13）**：完成本文件所涉 39 個第三方套件之最新版本盤點（含 `zero_inspector_kit` v2.3.0、`ispect` v7.2.0、`alice` v2.0.0、`talker` v5.2.0、`logger` v2.8.0 等），提煉 3 項零破壞、高 ROI 打磨待辦：**§P43（源自 §Z1-12）診斷報告與 Agent Prompt 匯出管道單一真相對齊**（trivial）、**§P44（源自 §Z1-13）`.pubignore` 發版 Tarball 瘦身與本機產物洩漏防護**（trivial）、**§P45 路由參數敏感鍵遮蔽（`isSensitiveRoutingKey`）排除布林與效期元數據誤殺**（trivial）。同時修正 §P33、§P34、§P35、§P40 四處過期寫入路徑。
>
> **2026-11-04 zero_inspector_kit v2.1.0 調研與反向自查新增（§P42 / §Z1-11）**：針對 `InspectorOverlayManager.attach` 與 `FlutterInspector.attach` 自查，規劃掛載安全防禦規格：解決宿主在根組件 `initState` 呼叫 `attach(context)` 時因 `context` 位於 `MaterialApp` 之上導致 `Overlay.maybeOf(context)` 為 null 靜默失敗之問題，將 `context` 改為可選並優先以 `(context != null && context.mounted ? Overlay.maybeOf(context, rootOverlay: true) : null) ?? navigatorKey.currentState?.overlay` 解析 Overlay，未就緒時由 `addPostFrameCallback` 延遲掛載，確保向後相容。
>
> **2026-10-31 開源生態全景調研新增（§P32 ~ §P41）**：檢索 12 大 In-App 工具族群（`talker_flutter`、`alice`、`chucker_flutter`、`pluto_inspector` / `ispect` 等），確立 10 項符合純 Dart 微核心硬約束的借鏡打磨待辦（重點見第九部分；獨立報告未入庫）。其中 §P32 ~ §P35 與前次 zero_inspector_kit 提煉之 §Z1-10、§Z1-9、§Z1-8、§Z4 為**同一批項目，以 §P 為正式編號**（§Z 列僅保留來源與指向，勿重複排程），§P36 ~ §P41 為生態全新借鏡。
>
> **2026-10-31 zero_inspector_kit 2.0.0 全模組對齊新增**：自查查出 3 項高價值零破壞打磨待辦——**§Z1-9 Dio `FormData` 上傳摘要化**（trivial）、**§Z1-10 日誌 ANSI Escape 顏色碼濾除**（trivial）與 **§Z4 NetworkDetailView 區塊獨立複製**（trivial），均列入打磨排程。
>
> **§P8 已完成**（PR #111 / Issue #110，v1.9.0 週期）——閾值改為 `FlutterInspector.slowRequestThreshold`
> 可設定（預設 2s）並顯示於 UI，且 NetworkTab 與 ConsoleTab 混合時間軸**兩處都標**。
>
> **2026-08-28 生態評估新增**：納入 **§P16 生態適配器**（trivial~low）、**§P18 輕量網路統計條**（low）、**§P19 堆疊正規化**（low~med）與 **§P17 原生折疊 JSON 檢視器**（med）。四者皆為零新相依、高排查 ROI 之打磨項目。本層活躍待辦現為 5 項（§P4 / §P16 / §P18 / §D4 / §P9）——**§P19 已於 PR #149 完成**（2026-09-01 實查確認 `log_formatters.dart:95` `normalizeStackTrace()` 與 `log_detail_view.dart:94` 的 concise/raw 切換皆已就位）、**§P17 已於 PR #169 完成**（2026-09-19）、**§P16 已於 PR #191 完成**（2026-10-05），故不計入。
>
> **📌 2026-09-11 補記（Issue #159 放棄之嘗試，教訓保留）**：§D4 曾依文件字面開發，
> 實作完成（表名搜尋 + operation chips，610 tests 綠）後**放棄發 PR**，
> 因為過程中發現**設計方向本身有兩處錯誤**：operation chip 落點錯了一層、
> 「搜尋」漏了「搜表內資料」這個真正需求（後者已裁決不排程）。
> 詳見 §D4 節新增的「動工前必讀」。**§D4 本體仍為待辦**，動工前務必先讀該段，
> 不要重蹈同一條路。
>
> **這是本文件第四次狀態漂移，且型態是新的**——前三次（§D6 / §P8 / §P19）都是
> 「標為待辦、實際已完成」，屬**狀態欄過期**；這次是**提案內容本身寫錯**
> （落點與資料模型對不上、且遺漏核心需求），照字面實作會產出一半的功能。
> 因此實查紀律擴充一條：**不只核對「做了沒」，還要核對「提案描述的落點與資料模型是否對得上」**。
> **§P4 已完成**（`eef782b` / Issue #160，2026-09-12）：實作形式由原構想的「一鍵 cURL + error payload」升級為 `_ShareAction.agentPrompt`，除了 cURL 與 error payload 外，更納入了同路由歷史與環境狀態，精準對位原需求且已完全整合於 detail view 選單。
>
> **本層排序已依 effort 升序編排**。各項寫入路徑互不重疊，可任意挑選或並行。

### 不排程

| 項目 | 理由 |
|------|------|
| ~~§D5 Redaction 涵蓋缺口~~ | debug 工具應以資訊完整為先，遮罩是排查絆腳石；既有實作保留原樣 |
| ~~§P2 錯誤上下文快照~~ | 快照的事件本來就在 timeline 上（換位置非新增維度）；推導堆疊會失準卻被當事實；**預先挑兩個維度違背「錯誤常是綜合因素」**——需求由 `mergedTimeline()` 覆蓋 |
| ~~§P14 `inspector.mark()`~~ | 與 `log()` 無功能差異，是渲染差異非資訊差異；併入 §P7 或用 emoji 約定取代 |
| ~~§P12 離線/斷網標記~~ | 需 `connectivity_plus` 新相依，`DioExceptionType.connectionError` 已覆蓋多數情境；改寫 README 食譜 |
| ~~§D3 ±5s 側欄~~ | 固定時間窗與「找因果」目標不匹配，由 §P2 取代 |
| ~~§P23 Crash 前因果鏈快照~~ | 因果鏈已由既有 `mergedTimeline` 覆蓋（零新增維度）；崩潰路徑上做匯出 IO 有 error storm／遞迴／`BuildContext` 三風險；縮到安全形狀後與已完成的 §P24 重疊（2026-09-10） |
| ~~§P25 ImageCache 水位計~~ | **🔁 2026-12-26 移出本表，由 §P48 取代。** 原理由：四項價值中三項依賴連續觀察，而「不輪詢」守則使其失效——形狀與價值對不上；常駐 overlay 變體可救回但需正面撤銷 Anti-Feature #1 即時儀表條款，**與 §P20 同源、綁定待裁決**（2026-09-10） |
| ~~§P22 權限被拒便利方法~~ | `activeRoute` 錨點既有 `log()` 已自動帶（`flutter_inspector.dart:397`），包裝價值趨近於零；**全清單唯一需逐 call site 手動埋的維度**，與已取消的 §P10「唯一需逐 widget 接線」同一死因。漏埋的後果比沒做更糟——排查者會誤判「時間軸無權限事件 = 未發生權限拒絕」，**部分覆蓋比零覆蓋更危險**（同 §D4 表內資料搜尋的判準）。需求由既有 `log()` 覆蓋，README 若寫食譜須明說不具完整性（2026-09-11） |
| ~~§D4 的「表內資料搜尋」~~（§D4 本體仍待辦） | `DatabaseBrowserSource.fetchRows(tableName, {limit, offset})` 是**分頁契約、無 `keyword` 參數**，故資料搜尋只有三種形狀且全不可接受：① **只搜已載入的那一頁**（預設 200 筆）= 半殘檢索，搜到 2 筆卻不知另有 800 筆未載入未搜，**正是本文件否決過的「切斷前後文的點查詢」**，比沒有搜尋更危險（給出看似完整的答案）；② **加 `keyword` 下推到 source** = 破壞 Host 既有實作（違反 Never break userspace），且舊實作會無聲忽略該參數、退化成形狀 ①；③ **一次載入全部再搜** = 與分頁設計正面衝突，大表全量載入是記憶體與 UI 卡頓風險，debug 工具不該為檢索便利承擔此代價。**旁證：多數同類工具（Alice / Chucker）同樣不提供 DB 表內全文搜尋，受同一結構性限制**——這不是本 kit 的疏漏，是問題本身的形狀。需求由 operation FilterChip + 欄位排序（既有 `sortRows`）+ `mergedTimeline` 的 db 事件（含 tableName 與 operation）覆蓋；要定位特定資料，正解是從時間軸的 db 事件切入而非在表格裡撈（2026-09-11 · Issue #159 開發途中裁決） |

---

> **收尾補記（2026-08-06 實查校正）**：Tier 4 的 **§P8 慢請求標記實際已於 PR #111 完成**，
> 文件此前仍列為待辦——本層由 5 項降為 4 項（§P4 / §D4 / §P9 / ~~§P10~~）。同時查明 §P4 的既有
> 可重用零件比原估計完整（`buildCurl` / `buildPlainText` / `shareText` 皆已接 redaction、
> `_ShareAction` 選單已存在），effort 下修為 trivial~low，成為本層最低成本入口。
> **這是同一份文件第三次出現「標為待辦、實際已完成」**（§D6 於 2026-07-27、§P8 於 2026-08-06、§P19 於 2026-09-01 查核發現）——
> 「每次 release 後回頭跑一次 Tier 表實查核對」的建議前兩次都沒被執行，**因此不再只是建議**：狀態欄以實查為準，文件與 codebase 衝突時一律信 codebase。第三次漂移同時暴露另一個癥狀——本節標題的版本號曾停在 v1.9.0，而 pubspec 實為 v2.4.0，說明漂移不限於 Tier 表。
>
> **📝 更新（2026-09-14 · 版本號漂移第二次復發）**：上句記取的教訓**沒有生效**——本節標題此次停在
> `2026-09-12 · v2.4.0`，而 pubspec 實為 **v2.5.0**，正好又是一個 release 週期。連續兩次同型復發說明「發版時順手改文件」
> 這個靠人記得的做法不可靠；**真正的修法是把它綁進發版流程**（`gen-update-publish-info` 的
> 版本號同步清單現為 4 處，見 `CLAUDE.md` §4——本節標題是第 5 處未被納管的版本號）。
> 在納管之前，本節標題的版本號**一律以 `pubspec.yaml` 為準，不信文件**。
>
> **📝 同日新增（狀態漂移的第三種型態）**：§D4 出現前三次都沒有的型態——**文件宣稱保留的分支實際已遺失**
> （見 §D4 節）。前三次是「狀態欄過期」，第四次（Issue #159）是「提案內容寫錯」，這次是
> **「文件記載的產物根本不存在」**。實查紀律因此擴為三層：核對「做了沒」、核對「提案落點與資料模型對不對」、
> 核對「文件聲稱存在的東西（分支／檔案／commit）是否真的還在」。
>
> **收尾建議（2026-07-25 二次更新）**：排查鏈的基礎建設已近完備（10 項原始功能中 9 項完成）。**Tier 1（§P13）已於 PR #100 完成**——真正往 timeline 加上原本拿不到的維度（前景/背景 + 切換頁面），且動工前逐項實查、無隱藏成本坑到。**Tier 2 的 §P7 已於 PR #101 完成**（error 行淡紅底，只染 error 不染 warning）。**下一步：§P11 → §P1 錯誤爆發偵測**（綁定排程，§P11 先行）——§P6 Dashboard Badge 已於 `b4846ea`（2026-08-07）完成，**Tier 2 僅剩此一項**。原被列為最高優先的 §D1 仍在 Tier 3 並與 §P5 合併，§P2 整項否決，理由見各節。
>
> **📝 更新（2026-08-14）**：上句的「§D1 仍在 Tier 3」已過時——**§D1 + §P5 合併項已於 PR #128 完成**，Tier 3 因此清空。Tier 2 的 §P11 → §P1 仍為下一步，未受本次影響。
>
> **§P7 帶出的一條估計偏差**：trivial 項目的 effort 估在「要寫的程式碼」上是準的（高亮本體只有兩行 `tileColor`），但**低估了「會動到幾份既有判定」**——實作時發現「網路請求是否失敗」在三個檔案各手寫一份且已漂移各漏一種失敗類型，收斂它才是 diff 的主體，並順帶修掉一個靜默的既有 bug（errorType-only 的傳輸失敗不產生錯誤群組卡片）。文件其餘標為 trivial/low 的項目，建議動工前先 grep 一次「這個判斷在幾個地方被重寫過」，那才是真實成本所在。
>
> ⚠️ **本段是 PR #101 動工當下的歷史狀況，非現存問題**（2026-08-06 實查確認）。該次收斂已完成：單一判定來源為 `network_entry.dart:109` 的 `NetworkEntry.isFailed`，四個消費端（`network_tab.dart:51`、`console_tab.dart:259`、`diagnostic_report.dart:209`、`network_utils.dart:184`）全數走它，`lib/` 內無殘留的手寫失敗判定。（`theme_color.dart:17` 的 `>= 400` 是 status code 配色分級、`network_utils.dart:56` 的 `>= 400 && < 500` 是 4xx/5xx 錯誤分組，皆非失敗判定，勿誤認為漏網。）**引用本段教訓時請連同本註記一起讀**，別把已修好的案例當待辦。
>
> **本輪的一條共通判準**（§D3 / §P2 均據此否決）：**不要替排查者預先決定「什麼跟這個錯誤相關」**。固定時間窗（§D3）、固定維度（§P2）都是工具在猜，而真實錯誤常是綜合因素——完整時間軸把所有維度攤平、由人邊看邊判斷，才是對的形狀。凡是提案想在 error 旁另闢一塊「相關資訊」的，先用這條判準檢驗。
>
> **本次重排同時修正了三處與實際 codebase 不符的估計**：§D1 的 `InspectorSearchBar`（實為私有 `_SearchBar`）與 `entriesAtLevel()`（回傳型別接不上混合流）、§P2 的 `NavigatorStackResolver.currentStack`（不存在）。文件其餘「重用既有零件」的宣稱建議在動工前逐項實查，勿直接採信。
>
> **§P10 已取消（2026-08-14 規格審查）**：功能規格撰寫完成後判定價值太窄——只在「開發者已懷疑
> 特定 widget 有 rebuild bug」時才有用，無法主動偵測問題（Flutter 無全域 rebuild 回呼）。
> opt-in per-widget 的接線成本（每個可疑 widget 手動加 mixin + 呼叫 `guardRebuild()`）與收益
> 不成比例。**Tier 4 由 4 項降為 3 項後，因 §P15（KV Browser）新增又回到 4 項（§P4 / §P15 / §D4 / §P9）**。
> **2026-08-22 更新**：§P15 已於 PR #137 完成（實作為獨立 Storage tab），本層剩 3 項（§P4 / §D4 / §P9）。

### §P28 視覺化排版邊界切換 (UI Layout Boundary Overlay Toggle) — ✅ 已完成（PR #195）
> **痛點**：QA 在實機測試時發現 UI 跑版、重疊或切邊，但無法具體指出是哪個 Widget 尺寸不對。目前只能截圖報 bug，開發者再接線連 DevTools 才能打開排版邊界 (Debug Paint) 來排查，溝通與重現成本高。

* **好品味設計（核心洞察）**：
  > Flutter 原生就內建了 `debugPaintSizeEnabled` 等全域開關。我們不需要重頭畫邊界，只需要在 Dashboard 給一個觸發它的切換按鈕。
  - 在 Dashboard 加上一個開關（Toggle），直接操作 `rendering` 函式庫的 `debugPaintSizeEnabled` 與 `debugPaintBaselinesEnabled`。
  - **零新模型、零狀態負擔**，這只是底層原生除錯旗標的 UI 暴露。
* **Linus 模式五層評估**：
  - **資料結構**：無。純粹操作全域布林值。
  - **特殊情況 (Edge cases)**：這些旗標在 Release 模式下不存在或無作用。必須以 `kDebugMode` 或 `kProfileMode` 作為防禦，在 Release 模式下隱藏此按鈕，消滅無效操作。
  - **複雜度**：極低。一個 Switch widget 綁定全域變數，並呼叫 `RendererBinding.instance.reassembleApplication()` 強制重繪。
  - **破壞性**：零。不干擾現有 timeline，不寫入日誌，不影響生產環境。
  - **實用性**：極高。實機直接看排版邊界，QA 截圖的價值瞬間翻倍。
* **Effort**：Trivial ｜ **排查價值**：⭐⭐⭐⭐
* **✅ 實作現況（PR #195 · 2026-10-12 合入 main，issue #194）**：`DashboardModal` AppBar actions 新增私有 `_LayoutBoundaryToggleAction`（`IconButton`，`grid_on`/`grid_off_outlined` 圖示切換），僅 `kDebugMode` 下渲染。與提案的差異：**(1) 只切 `debugPaintSizeEnabled`**，未動 `debugPaintBaselinesEnabled`；**(2) 用 AppBar 圖示按鈕而非 Switch**；**(3) 防禦只認 `kDebugMode`**，Profile 模式同樣隱藏；**(4) 重繪用的 `reassembleApplication()` 放在 post-frame callback 內呼叫**。零新模型、零新相依，`lib/` 只改 `dashboard_modal.dart`。

### §P29 RenderFlex 錯誤視覺化解析 (RenderFlex Error Context Visualizer) — ✅ 已完成（PR #197）
> **痛點**：Flutter 最常見的 UI 錯誤就是 "A RenderFlex overflowed by X pixels"。但在 Console 裡，這會產生一大坨文字 log，排查者很難一眼看出是哪個 Widget 在哪個方向超出了多少像素。

* **好品味設計（核心洞察）**：
  > 不要為了 RenderFlex 發明新的錯誤類別，它本質上就是 `FlutterError`。我們只需要在攔截時，針對這類特定錯誤進行輕量的字串解析，把關鍵資訊（超出像素、方向）塞進既有的 `LogEntry.data`。
  - 擴充既有的 `UncaughtErrorHandler`，當攔截到的錯誤訊息包含 "RenderFlex overflowed" 時，用正則表達式擷取溢出像素與方向。
  - 將解析結果（如 `{'overflow_pixels': 24, 'axis': 'bottom'}`）附加到 `LogEntry.data` 中。
  - ConsoleTab / LogDetailView 讀取到這些特定的 data keys 時，給予特別的 UI 高亮小標籤（Badge）。
* **Linus 模式五層評估**：
  - **資料結構**：重用現有的 `LogEntry.data`（Map），完全不改動 schema。
  - **特殊情況 (Edge cases)**：Flutter 的錯誤訊息格式可能會隨版本變更。解法：解析失敗時靜默回退（fallback）到原本的純文字錯誤日誌，絕對不拋出解析例外。
  - **複雜度**：低。幾行正則表達式，加在現有的 error logger 流程中。
  - **破壞性**：零。不影響既有日誌的完整性，只是多加了一些幫助視覺化的 metadata。
  - **實用性**：高。把最常見的噪音日誌轉化為一目了然的排查證據。
* **Effort**：Low ｜ **排查價值**：⭐⭐⭐⭐
* **✅ 實作現況（PR #197 · 2026-10-13 合入 main，issue #196）**：`UncaughtErrorHandler._logFlutterError` 以頂層函式 `parseRenderFlexOverflow` 解析溢出訊息，結果併入既有 `LogEntry.data`；ConsoleTab 列表顯示 `Overflow: 24px bottom` 紅底 badge，LogDetailView 的 General 區塊多一列 `Overflow Context`。與提案的差異：**(1) data key 改為 `isRenderFlexOverflow` / `overflowPixels` / `overflowDirection`**，不是提案的 `overflow_pixels` / `axis`；**(2) 像素值支援小數與科學記號**（如 `1.00e-7`），badge 依量級格式化，不會把極小溢出顯示成 `0`；**(3) 範圍超出提案**：另加 `parseErrorCausingWidget`，從 `The relevant error-causing widget was:` 段落擷取 `errorCausingWidget` / `errorLocation`，並在 LogDetailView 顯示——這對**所有** FlutterError 生效，不限 RenderFlex；**(4) 位置解析支援 Windows 磁碟代號**（`file:///C:/…`，路徑來自開發機而非執行平台），且 regex 刻意不用 lookbehind——Safari 16.4 以前不支援，dart2js 初始化失敗會讓所有 FlutterError 都記不進 Inspector；**(5) LogDetailView 對 data 型別不做假設**，非 `String` 的 `errorCausingWidget` / `errorLocation` 直接略過，因 `LogEntry.data` 也接受使用者經 `FlutterInspector.log` 傳入的任意 Map。example 新增 RenderFlex 溢出示範頁。零新模型、零新相依，668 tests 綠、analyze 零新增。

### §P30 路由參數擷取與深層連結追蹤 (Routing Parameter Capture) — ✅ 已完成（PR #199）
> **痛點**：深層連結 (Deep Link) 導航失敗或帶錯參數導致 crash，是常見且難查的問題。目前的 `NavigatorObserver` 為了避免 PII 與記憶體外洩，刻意移除了 `arguments` 的記錄（見 §P13），導致我們只知道「去了哪裡」，不知道「帶了什麼參數」。

* **好品味設計（核心洞察）**：
  > 不要記錄完整的 `arguments` 物件（這會引發環狀參照和龐大記憶體佔用），只記錄「字串化後安全的純量值 (Primitives)」或 Uri 的 Query Parameters。
  - 在 `NavigatorEntry` 新增一個限制長度的 `Map<String, String>? routingParams` 欄位。
  - 當 push 發生時，檢查 `arguments`。如果是 `Map`，只提取值為 `String`、`int`、`bool` 等基本型別的鍵值對。如果是深層連結跳轉，提取 URL query 參數。
  - 對結果字串長度做嚴格截斷（例如超過 100 字元即截斷），防止濫用。
* **Linus 模式五層評估**：
  - **資料結構**：新增一個嚴格限制型別與大小的 Map 欄位，維持不可變性 (`@immutable`)。
  - **特殊情況 (Edge cases)**：開發者傳遞了巨大的自訂 Model 作為參數。解法：只接受基本型別，其他一律丟棄（記錄為 `<Complex Object>`），不嘗試遞迴序列化，消滅潛在的效能與記憶體災難。
  - **複雜度**：中。需要一個白名單過濾器來處理參數。
  - **破壞性**：低。但需注意 PII 問題，需串接既有的 `redactSensitiveData` 管線來遮蔽可能的敏感參數。
  - **實用性**：極高。對於排查從外部（如推播、網頁跳轉）進入 App 時的狀態異常至關重要。
* **Effort**：Medium ｜ **排查價值**：⭐⭐⭐⭐
* **✅ 實作現況（PR #199 · 2026-10-14 合入 main，issue #198）**：新增 `routing_param_extractor.dart`，observer 於每次導航擷取參數；Navigator tab 的 Event History 與 Active Stack 分行顯示 `Params:` / `Args:`，AgentPrompt 輸出 `Query Params:` / `Argument Params:`。與提案的差異：**(1) 單一 `routingParams` 拆成兩欄**——`queryParams`（route name 的 URL query）與 `argParams`（arguments 的 Map 純量值、`Uri` 或含 `?` 字串的 query），合併成一張 Map 會在同名 key 時讓 arguments 靜默蓋掉 URL 值，也看不出來源；兩欄共用截斷 100 字元、各自上限 20 筆與遮蔽；**(2) 非純量標記為 `<complex>`**，不是提案的 `<Complex Object>`；**(3) 痛點描述與實況不符**——main 上 `NavigatorEntry.arguments` 其實一直保存原始 arguments，並未移除；本案保留該欄位，redact 時改由 observer 遞迴遮蔽（Map / List / Set / Uri / String，深度上限 8、循環參照防護）並剝除 `routeName` 的 query。自訂物件的 `toString()` 在 redact 下仍原樣可見，屬既有行為、另案處理；**(4) 敏感 key 判定**：子字串比對 `password` / `token` / `secret` 等，`pin` / `key` 改採字詞邊界與 camelCase 比對，避免 `shipping`、`keyboard`、`donkey` 誤遮；**(5) 範圍超出提案**：Console 與 Event History 列標題改用 `routeLabel`（如 `Scaffold (/second)`），Console 關鍵字過濾同步比對 `routeLabel`；帶參數的 Console 導航列可點開新的 `NavigatorDetailView`，以 JSON 樹狀檢視 Params / Args / Raw Arguments；**(6) 連帶修正**：redact 剝除 query 後 `/p?id=1` 與 `/p?id=2` 會被 `NavigatorStackResolver` 當成同一層，`_matches` 改為一併比對 `queryParams`。example「Push New Route」改為帶 query 與 Map arguments 的示範。零新相依，707 tests 綠、analyze 零新增。

### §P31 點選元件查看尺寸與 constraints (Tap-to-Inspect Layout Info) — ✅ 已完成（PR #211）
> **痛點**：QA 在實機發現 UI 被壓扁、溢出或尺寸不對，§P28 排版邊界能畫出框線，但回報時仍說不出精確數字——這個元件實際多大？父層給了什麼上下限？是哪一層的 constraints 把它卡住？目前只能截圖，再由開發者接 DevTools 重現，而 QA 的裝置通常沒有開發機連線。

* **來源**：第八部分比對 zero_inspector_kit 的 Widget 檢查器時衍生。對方做的是整棵 Element tree 瀏覽器（撞 AF#8），本提案只取其中「實際尺寸 + constraints」這一點，改成點選查詢的形狀。
* **好品味設計（核心洞察）**：
  > 不要重做一棵樹。排版排查要回答的只是「我點的這個東西多大、受什麼限制、限制從哪一層來」——一次 hit test 走一條路徑就答得出來，不需要遍歷整棵樹。
  - **進入選取模式**：dashboard AppBar 加一顆按鈕，按下後關閉 dashboard，在 app 上蓋一層透明的攔截層。
  - **點畫面**：以 Flutter 原生 hit test 取得點擊位置的命中路徑，取最底層的 `RenderBox`。
  - **資訊卡**：顯示 `size`、`constraints`、螢幕上的位置與 widget 型別名，並在畫面上框出被點中的元件。
  - **往上看父層**：資訊卡可沿 render 父鏈逐層往上切換，每層都顯示 size 與 constraints——溢出、被壓扁的真正原因常在父層。
  - **複製／分享**：一鍵把當前資訊卡（含父鏈）輸出成純文字，供 QA 貼進 bug 單；複製走既有 `Clipboard.setData` 慣例，分享走既有 `shareText`（`share_text.dart` 條件匯出，不新增介面）。
* **使用者裁決（2026-10-16）**：
  1. **支援 release build**——README 建議 release 內嵌當 QA 入口，release 正是 QA 實機的主要場景。
  2. **需要父鏈切換**——只看單一元件的排查價值少一半。
  3. **需要複製／分享**——讓回報附上精確數字，取代「截圖 + 口頭描述」。
* **Linus 模式五層評估**：
  - **資料結構**：無新 model、無 buffer、不進時間軸。資訊卡只在顯示當下從 render object 讀取，關掉即丟，零狀態負擔。
  - **特殊情況 (Edge cases)**：
    - **widget 名稱在 release 拿不到捷徑**（✅ 已親查 SDK）：`RenderObject.debugCreator` 只在 `assert` 內設定（Flutter 3.47.1 `widgets/framework.dart:6830-6831`），release／profile 下為 null。統一走「從根 element 往下找 `renderObject` 為該目標的 element」取名稱，**不分 build mode 走兩條路**——單次點擊的遍歷成本可接受，且消滅 debug／release 分支。若 app 以 `--obfuscate` 編譯，型別名會被混淆，卡片上標註「名稱可能經混淆」，不嘗試還原。
    - **命中路徑上不是 `RenderBox`**（如 sliver）：沿父鏈往上找第一個 `RenderBox`；找不到時卡片只顯示型別名，不硬湊尺寸。
    - **攔截層自己會被命中**：hit test 須排除 kit 自己的攔截層與 FAB，否則永遠點到自己。
    - **dashboard 開著時**：dashboard 是掛在 root Navigator 上的 dialog，進入選取模式前必須先關閉，否則點到的是 dashboard 而非 app。
  - **複雜度**：中。一個攔截層 + 一張資訊卡 + 父鏈切換 + 一個文字 formatter。
  - **破壞性**：低。opt-in 操作（不按按鈕就不存在），不寫入任何 buffer、不動 `revision`、不碰 `mergedTimeline`。
  - **實用性**：高。把 §P28 的「看得到框線」補成「拿得到數字」，且數字可隨 bug 單帶走。
* **與既有裁決的關係**：
  - **AF#8（State 檢查器／Widget Tree 瀏覽器）**：不衝突。AF#8 否決的是在 app 內重做整棵樹；本提案不遍歷整棵樹做瀏覽，只做單點查詢。名稱反查雖需遍歷，但只為取一個名字、不呈現樹。
  - **§P28 排版邊界切換**：互補，同屬「實機排版排查」工具，§P28 是可接受先例。本項與 §P28 一樣不進時間軸——它是排版工具，不是鏈推斷工具。
  - **§P28 的 `kDebugMode` 限制不適用**：§P28 隱藏於非 debug 是因為 `debugPaintSizeEnabled` 在 release 無效；本項讀的 `size`／`constraints` 在任何 build mode 都有效。
* **刻意不做**：整棵樹瀏覽、即時更新（畫面變動後須重新點選）、修改屬性、屬性白名單清單（顏色、padding 等——那是 DevTools 的範圍，且 release 下 diagnostics 不完整）、寫入時間軸。
* **⚠️ 動工前必查**：
  - hit test 的入口 API 須對照套件 SDK 下限（Flutter >= 3.10.0）以 Context7 查證——multi-view 相關的 `renderViews`／`hitTestInView` 在不同版本的可用性與 deprecation 狀態不同，不要憑記憶選。
  - 依 §P7 教訓，先 grep dashboard 內既有的 overlay／`OverlayEntry` 用法（`InspectorOverlayManager` 目前註明「僅支援單一 FAB 實體」），決定攔截層要擴充它還是另立，避免 overlay 管理出現第二份。
* **寫入路徑**：`lib/src/ui/dashboard/dashboard_modal.dart`（AppBar 按鈕）、新增選取模式的攔截層與資訊卡（如 `lib/src/ui/layout_inspect/`）、`lib/src/core/inspector_overlay_manager.dart`（視上方必查結論）、`example/` 無需新增示範頁（既有 RenderFlex 溢出示範頁即可驗收）。
* **Effort**：Medium ｜ **排查價值**：⭐⭐⭐⭐
* **✅ 實作現況（PR #211 · 2026-10-20 合入 main，issue #210）**：Dashboard AppBar 新增所有 build mode 皆顯示的 `Inspect layout` 按鈕，按下關閉 dashboard 並插入選取模式；資訊卡顯示 widget／render 型別名、size、constraints、global offset 與層級 `i / N`，框線標出目前層級，可上下切換父鏈，複製／分享輸出整條父鏈純文字（target 在前）。新增 `layout_probe.dart`（探測）、`layout_inspect_overlay.dart`（攔截層與資訊卡）、`utils/layout_formatters.dart`（純文字 formatter）。與提案的差異：**(1) overlay 另立而非擴充 `InspectorOverlayManager`**——`LayoutInspectOverlay` 是靜態單一 `OverlayEntry`，插入 root `Overlay`，重複呼叫忽略；**(2) hit test 入口**不用 `renderViews`／`hitTestInView`，而是從錨點 render object 往上找所屬 `RenderView` 後呼叫 `view.hitTest`；**(3) kit 自身對探測透明**以 `LayoutProbeShield`（`RenderProxyBox`，探測期間 `hitTest` 回傳 false）包住 FAB 與攔截層，一般觸控不受影響；**(4) 點擊當下快照**成不可變的 `LayoutLevel`（不持有 render object、不進 buffer），而非提案的「顯示當下讀取」，畫面變動須重新點選；**(5) 命中路徑無已 layout 的 `RenderBox` 時不顯示卡片**、維持選取模式，而非提案的「只顯示型別名」；**(6) 混淆標註預設 `!kDebugMode`**，profile 亦標註。零新相依。後續擴充（PR #252／Issue #251）：結算點新增螢幕實際像素取色（`sampleColorAt`、`formatColor`、`_ColorRow` 與匯出行），讀取合成後像素而非元件宣告屬性，與「不做屬性白名單」並無衝突。

### §P32 日誌終端 ANSI Escape 顏色碼濾除 (`stripAnsi` 洗滌) — 待辦（源自 §Z1-10）
> **痛點**：宿主使用 `package:logger`（`PrettyPrinter`）或終端彩色日誌時，字串嵌入 `\x1B[38;5;196m` 等色彩跳脫序列，在 ConsoleTab、LogDetailView、報告與搜尋中顯示為大量刺眼跳脫亂碼，干擾關鍵字比對。

* **來源**：開源生態調研（第九部分 · §P32），對齊 §Z1-10。
* **好品味設計（核心洞察）**：
  > 洗滌時機鎖定在「資料攝入邊界（Ingestion Boundary）」——在 `FlutterInspector.log` 入口處一次洗淨，下游 RingBuffer、關鍵字搜尋、Console 列表、LogDetailView、Agent Prompt 與報告匯出全部乾淨，杜絕在各 UI 展示端重複正則清洗。
* **Linus 模式五層評估**：
  - **資料結構**：零新模型、零額外緩衝。直接在 `LogEntry` 建立前以純函式清洗 `message`。
  - **特殊情況**：使用標準 CSI 全集正則 `RegExp(r'\x1B(?:[@-Z\\-_]|\[[0-?]*[ -/]*[@-~])')`，涵蓋帶參數字元 `?` 的終端私有模式（如 `\x1B[?25h`）與 2-byte 序列；以 `!text.contains('\x1B')` 快速短路（無跳脫碼字串耗時 < 1µs）。
  - **複雜度**：Trivial。單一頂層靜態常數正則 + 一個純函式。
  - **破壞性**：零破壞。彩色跳脫碼在非 ANSI 終端本為亂碼，濾除完全還原純文字語意。
  - **實用性**：高。消滅第三方 logger 在 UI 與匯出中的亂碼噪音。
* **寫入路徑**：`lib/src/utils/log_formatters.dart`（`stripAnsi`）、`lib/src/core/flutter_inspector.dart`（`log` 入口洗滌）。
* **Effort**：Trivial ｜ **排查價值**：⭐⭐⭐

### ~~§P33 Dio `FormData` 多部分上傳摘要化與脫敏~~ — ✅ 已完成（PR #243 / Issue #242）
> **痛點**：發送 Multipart 表單請求時，Dio 的 `requestOptions.data` 為 `FormData`，既有邏輯直接 `toString()` 輸出為無意義的 `'Instance of \'FormData\''`，在 Network 列表與詳情中完全無法得知包含哪些文字欄位與上傳檔案；且密碼等敏感資料可能外洩。

* **來源**：開源生態調研（第九部分 · §P33），對齊 §Z1-9。
* **好品味設計（核心洞察）**：
  > 於 `_stringifyData` 判定 `data is FormData`，走訪 `fields`（key/val）與 `files`（key, filename, byte length），並自動接入現有的 `redactSensitiveData` 脫敏遮罩規則；堅持純讀取 metadata，絕不呼叫 `finalize()` 消耗 stream。
* **Linus 模式五層評估**：
  - **資料結構**：純字串摘要輸出，格式為 `[FormData: key1=val1, file1=avatar.png (1024 B)]$kTruncatedMarker`。
  - **特殊情況（向後相容鐵律）**：
    1. **強制附帶 `$kTruncatedMarker`**：`NetworkEntry.isRequestTruncated` 的判定為 `requestBody?.endsWith(kTruncatedMarker)`，附帶標記可確保自動停用 Replay 重送按鈕（比照 §Z1-1），防止使用者點擊重送時將摘要字串作為 payload 打向後端產生髒資料。
    2. 空表單情境輸出 `[FormData: empty]$kTruncatedMarker`。
    3. `MultipartFile.filename` 防守 nullable（`${e.value.filename ?? '<unnamed>'}`）。
  - **複雜度**：Trivial。
  - **破壞性**：零破壞。
  - **實用性**：極高。消滅檔案上傳排查盲區，保障資安脫敏。
* **寫入路徑**：`lib/src/interceptors/dio_interceptor.dart`（`_stringifyData`）、`lib/src/utils/network_formatters.dart`。
* **Effort**：Trivial ｜ **排查價值**：⭐⭐⭐⭐

### §P34 Dio `ResponseBody` 與原始 `Stream` 安全友善佔位 — ✅ 已完成（PR #245 / Issue #244，源自 §Z1-8）
> **痛點**：大檔下載或 SSE 串流時，Dio 的 `response.data` 為 `ResponseBody` 或 `Stream<List<int>>`。呼叫 `toString()` 輸出 `Instance of 'ResponseBody'`，若嘗試讀取串流更會排空（Drain）業務下載流導致下載中斷崩潰。

* **來源**：開源生態調研（第九部分 · §P34），對齊 §Z1-8。
* **落地成果**：
  - **型別判定與格式**：於 `_stringifyData` 增設 `data is ResponseBody || data is Stream` 分支，統一輸出 `[stream]$kTruncatedMarker`，消除 `Instance of 'ResponseBody'` 與 stream 物件字串。
  - **零讀取守護**：全程僅以 `is` 判斷型別，嚴禁呼叫 `listen`、`toList` 等任何讀取串流 API，守護 single-subscription stream 不被破壞。
  - **重送停用**：透過 `$kTruncatedMarker` 標記使 `isRequestTruncated == true`，自動停用已消耗串流之 Resend 功能。
* **好品味設計（核心洞察）**：
  > 判定 `data is ResponseBody || data is Stream` 時，直接返回友好佔位符 `[stream]$kTruncatedMarker`，嚴禁調用任何 Stream 讀取方法，守護 Never break userspace。
* **Linus 模式五層評估**：
  - **資料結構**：純靜態字串佔位，零新模型。
  - **特殊情況**：全面防守 `ResponseBody` 與任意未特化的 `Stream` 型別。
  - **複雜度**：Trivial。單行型別判斷。
  - **破壞性**：零破壞。
  - **實用性**：高。避免業務下載流被意外中斷。
* **寫入路徑**：`lib/src/interceptors/dio_interceptor.dart`。
* **Effort**：Trivial ｜ **排查價值**：⭐⭐⭐

### §P35 `NetworkDetailView` 與 `LogDetailView` 獨立區塊一鍵複製 — ✅ 已完成（PR #266 / Issue #265，源自 §Z4 單區塊複製）
> **痛點**：在行動裝置觸控螢幕上，長按選取幾千字的 JSON Response Body 或數十行 Headers 極為痛苦且易誤觸全選；目前只能整筆複製（Agent Prompt / cURL）。

* **來源**：開源生態調研（第九部分 · §P35），對齊 §Z4。
* **好品味設計（核心洞察）**：
  > 於各區塊（Request Headers、Request Body、Response Headers、Response Body、StackTrace）標題右側提供獨立複製按鈕；在 `lib/src/utils/` 建立統一的安全工具 `safeCopyToClipboard(BuildContext context, String text)`，以 try-catch 包覆杜絕 Web/Headless 剪貼簿異常崩潰。
* **Linus 模式五層評估**：
  - **資料結構**：無新狀態。
  - **特殊情況**：
    1. **Headers 複製格式**：格式化為標準 HTTP 標頭語法（`key: value\n`），方便直接貼入 cURL 或 Postman，避免輸出 Dart Map 字串 `{host: ...}`。
    2. 剪貼簿受限環境展示 SnackBar「Copy failed — clipboard unavailable」友善降級。
  - **複雜度**：Trivial~Low。
  - **破壞性**：零破壞。
  - **實用性**：極高。大幅提升行動端現場排查操作手感。
* **寫入路徑**：`lib/src/utils/clipboard_utils.dart`（新）、`lib/src/ui/dashboard/tabs/network/network_detail_view.dart`、`lib/src/ui/dashboard/tabs/console/log_detail_view.dart`。
* **Effort**：Trivial~Low ｜ **排查價值**：⭐⭐⭐⭐

**✅ 實作現況（2026-12-07 · PR #266）**：新增 `safeCopyToClipboard(BuildContext context, String text)`（`lib/src/utils/clipboard_utils.dart`，回傳 `Future<void>`，await 前先取得 `ScaffoldMessenger.maybeOf(context)`、catch `Exception` 顯示 `Copy failed — clipboard unavailable`，送出前檢查 `messenger.mounted`）；`DetailSection` 擴充可選 `ValueGetter<String>? copyText`（點擊才取值、null 隱藏）與 `DetailCopyButton`，標題列改滿寬 `Wrap(alignment: WrapAlignment.spaceBetween)` 防窄螢幕溢位並靠右對齊。`NetworkDetailView` 接上 Request/Response Headers（抽 `formatHeaders` 輸出無尾隨換行之 `key: value` 行並依 `redactSensitiveData` 遮蔽，空則隱藏）、Request/Response Body（JSON 走 `prettyJson` 並補 `on JsonUnsupportedObjectError` 回退原文）與 Exception Details 內 Stack Trace 子區塊；`LogDetailView` 接上 Stack Trace（複製當下顯示之 concise 或 raw）與 Data（將 `json_tree_viewer.dart` 之 `_rawJson` 公開為 `rawJson` 複用，空則隱藏）。與提案的落差：(1) 額外補上 Network Exception Stack Trace 與 Log Data 兩處複製鈕；(2) 僅新區塊複製鈕走 `safeCopyToClipboard`，既有 10 處裸 `Clipboard.setData` 未遷移（§Z1-6 仍為待辦，且簽章為 `Future<void>` 而非 §Z1-6 提案之 `Future<bool>`）。

### §P36 【UI 探測】雙元件間距標尺與像素測距 (Widget Gap / Distance Ruler) — ✅ 已完成（PR #233 / Issue #232）
> **痛點**：QA 實機核對設計稿時，最常見的問題是「按鈕與文字之間差了多少 padding」或「兩個相鄰元件距離多少 px」。目前 §P31 點選元件僅能查看自身 rect，無法直接得知兩個組件的相對間距。

* **來源**：開源生態調研（第九部分 · §P36，借鏡 `pluto_inspector` / `ispect` 並重構幾何算法）。
* **落地成果**：
  - **幾何模型與算法**：`gap_ruler_geometry.dart` 實作具交換律對稱的 1D 區間投影演算法 `compute1DGap`，以及 `containsRect`、`buildRulerDisplayModel`，自動判定 Separated / Contained / Overlapping / Adjacent 四種幾何關係。
  - **Canvas 標尺繪製器**：`GapRulerPainter` 支援實線/虛線投影導引線、端點箭頭與距離標籤繪製，支援自適應標籤翻轉防出界。
  - **互動與資訊卡**：`LayoutInspectOverlay` 新增直尺按鈕（`Icons.straighten`）鎖定 Target A，隨後點選或拖曳選取 Target B 即時量測間距；資訊卡與匯出字串同步展示 `xdp (opx)` 雙單位與量測摘要。
* **好品味設計（核心洞察）**：
  > 捨棄生態中錯誤的單向絕對值減法（先點右後點左時會將總跨距誤算為間距，實測誤差高達 500%），改採具備交換律對稱的 **1D 區間投影距離算法**：
  > `compute1DGap(aStart, aEnd, bStart, bEnd) => math.max(0.0, math.max(aStart, bStart) - math.min(aEnd, bEnd))`
  > 點選順序無關、自動處理重疊；當兩元件存在包含關係時，自動切換至 Inset 邊距分析模式（四周 padding）。以 CustomPainter 繪製虛線箭頭標尺與像素數值。
* **Linus 模式五層評估**：
  - **資料結構**：零新 buffer、不進時間軸。探測退出即丟棄，零狀態負擔。
  - **特殊情況**：
    1. **任意點選順序**：先點 A 後點 B 與先點 B 後點 A 算出之距離恆等。
    2. **包含與重疊**：任一維度重疊（gap == 0.0）時切換為 Inset 模式（計算四周 padding 差值）。
    3. **跨層級/不同 View**：透過 global offset 統一換算至根畫布座標系。
  - **複雜度**：Low~Medium。純 Dart 幾何計算與 Canvas 繪製。
  - **破壞性**：零破壞。opt-in 工具，不影響宿主排版與手勢。
  - **實用性**：極高。實機測距神器，消滅開發與設計間的口頭推測。
* **寫入路徑**：`lib/src/ui/layout_inspect/layout_probe.dart`、`lib/src/ui/layout_inspect/gap_ruler_painter.dart`（新）。
* **Effort**：Low~Medium ｜ **排查價值**：⭐⭐⭐⭐⭐

### §P37 【UI 探測】高精準度觸控取樣放大鏡 (Touch Loupe / Magnifier) — ✅ 已完成（PR #231 / Issue #230）
> **痛點**：在高解析度螢幕上，手指往往會遮擋住小圖示（如 16x16 padding）的精確邊界，導致命中測試點選不精確。

* **來源**：開源生態調研（第九部分 · §P37）。
* **落地成果**：
  - 於 `LayoutInspectOverlay` 支援拖曳瞄準手勢（移動超過 `kTouchSlop` 啟動）。
  - 手指上方動態顯示 `_Loupe`（內建 `RawMagnifier` 1.5x 放大、48dp 半徑、20dp 間隙與十字準星 `_CrosshairPainter`）；上方空間不足時自動翻轉至手指下方。
  - 邊界嚴密防護：全螢幕安全區域邊界 clamp、狹小螢幕上下空間不足時 clamp 於視窗內、Web 平台條件降級為純十字準星瞄準。
* **好品味設計（核心洞察）**：
  > 採用 Flutter 3.7+ 原生內建的 `RawMagnifier` / `Magnifier`，在長按拖曳探測時展示直徑 96dp 的局部放大視窗；外層**強制包裹 `IgnorePointer`** 杜絕放大鏡自身的 RenderObject 攔截手勢事件，確保底層 LayoutProbe 獲得平滑連續的拖曳命中測試。
* **Linus 模式五層評估**：
  - **資料結構**：暫態 overlay 元件，隨手勢結束銷毀。
  - **特殊情況**：Web 平台 HTML 渲染器或不支援 BackdropFilter 的環境條件降級（不呼叫 RawMagnifier，維持高亮外框）。
  - **複雜度**：Low。100% 官方內建元件，零第三方依賴。
  - **破壞性**：零破壞。
  - **實用性**：高。提升小元件點選探測精度。
* **寫入路徑**：`lib/src/ui/layout_inspect/layout_inspect_overlay.dart`。
* **Effort**：Low ｜ **排查價值**：⭐⭐⭐⭐

### §P38 【系統環境】純 Dart 環境與設備元數據自動快照 (PlatformDispatcher Snapshot) — ✅ 已完成（PR #268 / Issue #267）
> **痛點**：匯出報告依賴宿主手動提供 `DiagnosticInfoSource`。若宿主未配置，報告 Header 只能顯示 `N/A`。

* **來源**：開源生態調研（第九部分 · §P38）。
* **好品味設計（核心洞察）**：
  > 不引入原生 `device_info_plus`，而是直接榨乾 Flutter 核心與 `dart:ui` 內建的純 Dart 元數據：`defaultTargetPlatform`、`locales`、`PlatformDispatcher.instance.views.firstOrNull`（**嚴禁使用 `.views.first`**，防守 Headless/無 View 環境下拋 `StateError: Bad state: No element`）、`physicalSize`、`devicePixelRatio`、`imageCache` 水位。宿主未配置時自動填充，消滅空值。
  > **2026-12-03 增補**：上述「不引入原生 `device_info_plus`」只適用於 §P38 的四列環境列；`App version`／`Device`／`OS` 三列後來改由內建預設 source 經 `device_info_plus`／`package_info_plus` 讀取，見規格 §10。
* **Linus 模式五層評估**：
  - **資料結構**：純字串 Map 填充。
  - **特殊情況**：空安全防守 `.views.firstOrNull`，多 View 環境安全取主 View。
  - **複雜度**：Low。
  - **破壞性**：零破壞。
  - **實用性**：中高。診斷報告環境資訊開箱即用。
* **寫入路徑**：`lib/src/utils/diagnostic_report.dart`。
* **Effort**：Low ｜ **排查價值**：⭐⭐⭐

**✅ 實作現況（2026-12-05 · PR #268）**：四列環境列由 `PlatformEnvironment.capture()`（`lib/src/utils/platform_environment.dart`）於匯出當下讀取，經 binding 而非 `PlatformDispatcher.instance`，無 View 時 Screen 列為 `N/A`、任何讀取拋錯整組退回 `N/A`；資料保留平台型別，格式化集中在 `diagnostic_report.dart`。與提案的落差：(1) 不是「宿主未配置時才填」，四列一律輸出、與宿主 `DiagnosticInfoSource` 無關；(2) 範圍擴大——新增內建 `DefaultDiagnosticInfoSource`（條件匯出 `_io`／`_web`），宿主未傳 source 時經 `device_info_plus`／`package_info_plus` 填 App version／Device／OS，匯出 sheet 開啟時預讀、分享不等待 plugin；Web 三列一律 `N/A` 以保住 `is:wasm-ready`。宿主傳入 source 時整組以宿主為準，不回退內建值。

### §P39 【網路防禦】Dio 攔截器全生命週期 Fail-Safe 雙重防禦 — ✅ 已完成（PR #237 / Issue #236）
> **痛點**：攔截器內部的任何非預期例外（如自訂資料模型之 `toString()` 拋出 `StateError`、或二進位解碼格式錯誤）會中斷宿主的網路連線管線；若僅寫 `on Exception catch`，Dart `Error` 逃逸會導致 `handler.next()` 未執行，業務請求**永久掛死（Hang）**。

* **來源**：開源生態調研（第九部分 · §P39）。
* **好品味設計（核心洞察）**：
  > 擴大異常捕獲為 `on Object catch (e, s)`，搭配 boolean guard 旗標與 `finally` 區塊，保證 `handler.next()` 必定單次執行，徹底落實 Never break userspace。
* **Linus 模式五層評估**：
  - **資料結構**：`bool handled = false` 局部守衛變數。
  - **特殊情況**：捕獲 `Error` 與 `Exception` 兩種非同步中斷分支；避免正常與異常路徑重複調用觸發 `DioException: handler.next() called more than once`。
  - **複雜度**：Trivial。
  - **破壞性**：零破壞。
  - **實用性**：極高（守護底線穩定性）。
* **寫入路徑**：`lib/src/interceptors/dio_interceptor.dart`。
* **落地成果**：
  - `onRequest` / `onResponse` / `onError` 的觀測邏輯包進 `on Object catch`；`handler.next(...)` 放在 try-catch 之後作為方法末尾的單一出口，結構上保證單次執行，因此不需要 boolean guard 與 `finally`。
  - 序列化失敗時的 recovery 路徑會以 `pending.copyWith(isComplete: true)` 補完成 pending entry，避免面板滯留 Pending；`onError` recovery 只讀不會拋錯的欄位（`err.message ?? err.type.name`、`err.type`、`err.stackTrace`），不再呼叫可能因被包裹 error 的 `toString()` 拋錯的 `err.toString()`。
* **Effort**：Trivial ｜ **排查價值**：⭐⭐⭐⭐⭐

### §P40 【日誌排查】呼叫堆疊框架智慧折疊 (Concise Stack Trace Demangling) — 🟡 部分完成（主體即 §P19 · PR #149）
> **痛點**：原始堆疊 30~50 行中 80% 是 `package:flutter/` 或 `dart:async` 框架內部代碼，遮蔽了真正發生問題的業務代碼。

* **來源**：開源生態調研（第九部分 · §P40）。
* **🟡 實查（2026-10-31）**：本節所述主體早已存在——§P19（PR #149）的 `normalizeStackTrace()`（`log_formatters.dart:95`）負責框架折疊，`LogDetailView` 已有 Concise／Raw 切換。剩餘缺口只有「折疊後 0 行時退回 raw」與黑名單涵蓋範圍（`dart:ui`、`package:flutter_test/`、本套件自身），應作為對 `normalizeStackTrace` 的小修補處理，不要另立新函式。Effort 下修為 trivial。
* **好品味設計（核心洞察）**：
  > 在 `LogDetailView` 提供 `Concise` / `Raw` 切換。採用框架黑名單排除法（過濾包含 `package:flutter/`、`package:flutter_test/`、`dart:async`、`dart:ui`、`package:flutter_inspector/` 的行）；**若過濾後剩餘 0 行（例如錯誤全發生於 framework layout 內部），無條件 fallback 顯示原始完整堆疊**，絕不呈現空白畫面。
* **Linus 模式五層評估**：
  - **資料結構**：純字串格式化轉換。
  - **特殊情況**：黑名單過濾為空時的 fallback 保底防禦。
  - **複雜度**：Low。
  - **破壞性**：零破壞。
  - **實用性**：高。顯著縮短排查視覺尋找時間。
* **寫入路徑**：`lib/src/utils/log_formatters.dart`、`lib/src/ui/dashboard/tabs/console/log_detail_view.dart`。
* **Effort**：Low ｜ **排查價值**：⭐⭐⭐⭐

### §P41 【控制台互動】篩選標籤動態數量徽章 (Filter Dynamic Counter Badges) — ✅ 已完成（PR #239 / Issue #238）
> **痛點**：在大量混合事件中，排查者希望直觀得知當前緩衝區有多少 Error、多少 Network 請求、多少 Navigation，而無需逐一切換過濾。

* **來源**：開源生態調研（第九部分 · §P41）。
* **好品味設計（核心洞察）**：
  > ConsoleTab 頂部的 FilterChip 顯示動態數量徽章（如 `All (50)`、`Errors (3)`、`Network (12)`）。直接在 Widget `build` 時透過純記憶體無狀態投影計算，零額外 State 欄位、零計時器、零記憶體負擔。
* **Linus 模式五層評估**：
  - **資料結構**：無狀態投影，由既有 RingBuffer 快照直接 `.where().length` 衍生。
  - **特殊情況**：緩衝區為空時顯示 `(0)`。
  - **複雜度**：Trivial。
  - **破壞性**：零破壞。
  - **實用性**：中高。一目了然得知各類別異常數量。
* **寫入路徑**：`lib/src/ui/dashboard/tabs/console_tab.dart`。
* **落地成果**：
  - `build` 內以全來源 `mergedTimeline` 單次走訪算出所有計數（非逐項 `.where().length`），All、四個來源、📌 Bookmarks、⚡ Errors only 與各 LogLevel chip 皆顯示 `(n)`；計數基準為未套用任何過濾的全量時間軸。
  - Errors 計數 = warning/error 等級的 log + `isFailed` 的 network。
  - 計數隨 ConsoleTab 既有的 `setState` / `_refresh` 重建更新，不另外監聽 `registry.revision`，確保徽章數字與下方列表同步。
* **Effort**：Trivial ｜ **排查價值**：⭐⭐⭐

### §P42 【掛載防禦】FAB Overlay 根層解析與 NavigatorKey 自動退回 (Overlay Mount Defense) — 待辦（源自 §Z1-11）
> **痛點**：宿主依照 `README.md:121-128` 範例在 App 根組件（如 `_AppState`）的 `initState` 中呼叫 `attach(context: context)`，此時 `context` 位於 `MaterialApp` 之上，`Overlay.maybeOf(context)` 回傳 `null`，導致懸浮按鈕（FAB）**靜默掛載失敗**且無任何提示；此外，若未傳 `rootOverlay: true`，在含有巢狀 `Navigator`（如 ShellRoute / 局部導航器）的宿主應用中，懸浮按鈕可能被錯誤插入內層 Overlay，當內層導航器 pop 或切換頁面時浮球消失或被局部裁切。

* **來源**：zero_inspector_kit v2.0.1 借鏡與反向自審（第八部分 · §Z1-11）。
* **根因分析**：
  1. `lib/src/core/inspector_overlay_manager.dart:15` 直接調用 `final overlay = Overlay.maybeOf(context);`，預設 `rootOverlay: false`，僅搜尋最近的上層 Overlay；在巢狀路由或由根 Context 尋找時失敗。
  2. `README.md` 食譜引導開發者在建立 `MaterialApp` 的根 State 之 `initState` + `addPostFrameCallback` 中調用 `inspector.attach(context: context)`，但該 `context` 是根 State 的 BuildContext，永遠在 `MaterialApp` 之上，即使用 post-frame callback 依然無法由該 context 向上找到 MaterialApp 內部創建的 Overlay。
  3. `attach` API 簽章過於嚴苛，強制 `required BuildContext context`，未善用建構時即強制要求的 `navigatorKey`。
* **好品味設計（核心洞察）**：
  > 善用現有資料結構，消除邊界特殊情況。`FlutterInspector` 建構時已強制要求傳入 `navigatorKey`，故將 `context` 改為可選（`BuildContext? context`）。掛載時採雙層退回解析策略：
  > ```dart
  > final overlay = (context != null && context.mounted ? Overlay.maybeOf(context, rootOverlay: true) : null)
  >     ?? navigatorKey?.currentState?.overlay;
  > ```
  > 1. 優先嘗試由傳入的 `context` 尋找 `rootOverlay: true`（防禦巢狀 Navigator 誤掛）。
  > 2. 若 `context == null` 或其不在 Overlay 子樹內（根組件情境），自動退回使用 `navigatorKey.currentState?.overlay`。
  > 3. 若調用當下兩者皆尚未就緒（如同步呼叫於首幀之前），透過 `WidgetsBinding.instance.addPostFrameCallback` 進行單次安全延遲重試，並以 `_pendingAttach` 旗標與 `detach()` 取消機制防禦競態。
  > 4. 100% 向後相容：既有調用 `inspector.attach(context: context)` 程式碼無須修改，行為由「靜默掛載失敗」自動修復為「成功掛載」。
* **Linus 模式五層評估**：
  - **資料結構**：`GlobalKey<NavigatorState>` 既有欄位複用，新增 `bool _pendingAttach = false` 內部守衛旗標。
  - **特殊情況**：消滅「呼叫時機在 MaterialApp 之前」、「傳入的 context 位於 MaterialApp 之上」、「巢狀 Navigator」等三個特殊情況，收斂為無條件的根層 Overlay 解析。
  - **複雜度**：Trivial~Low。
  - **破壞性**：零破壞（Never break userspace，舊有 `attach(context: context)` 完全無感升級）。
  - **實用性**：極高（修復 README 官方範例在典型 App 中的掛載失敗暗坑）。
* **寫入路徑**：`lib/src/core/inspector_overlay_manager.dart`、`lib/src/core/flutter_inspector.dart`、`README.md`。
* **Effort**：Trivial~Low ｜ **排查價值**：⭐⭐⭐⭐⭐

### §P43 【匯出與脫敏】診斷報告與 Agent Prompt 匯出管道單一真相對齊 (Export & Redaction Pipeline Single-Source Alignment) — 待辦（源自 §Z1-12）
> **痛點**：`buildDiagnosticReport`（`diagnostic_report.dart`）與 `buildAgentPrompt`（`agent_prompt.dart`）是本套件最重要的兩條外發證據匯出管道，但兩者在迭代過程中發生了三處靜默漂移：(1) `agent_prompt.dart` 匯出 `DatabaseEntry.data` 時漏呼叫 `redactHeaders`（`kSensitiveHeaderKeys`），導致開啟脫敏時仍將資料庫中的 `authorization`/`cookie`/`set-cookie`/`x-api-key` 明文複製給外部 LLM；(2) `diagnostic_report.dart` 在 §P30（PR #199）落地後漏輸出 `NavigatorEntry` 的 `queryParams` 與 `argParams`，導致完整診斷報告遺失深層連結與路由參數證據；(3) `diagnostic_report.dart` 私自手寫 `_routeLabel` 而未委派 `NavigatorEntry.routeLabel`，只要 `routeName` 存在即丟棄 `widgetType`。

* **來源**：zero_inspector_kit v2.2.0（PR #125 會話歸檔脫敏遺漏缺陷）借鏡與反向自審（第八部分 · §Z1-12）。
* **根因分析**：
  1. **`agent_prompt.dart:266-271`（`_describeAnchor` 的 `case final DatabaseEntry e:`）**：直接執行 `e.data!.forEach((k, v) => b.writeln('  $k: $v'))`，完全忽略傳入的 `bool redact` 參數；反觀 `diagnostic_report.dart:150` 則正確執行了 `final payload = redact ? redactHeaders(data) : data;`。
  2. **`diagnostic_report.dart:134-140`（`### Navigation events`）**：僅輸出 `- \`${e.displayTime}\` ${e.action.name} ${_routeLabel(e)}`，未輸出 `e.queryParams` 與 `e.argParams`；反觀 `agent_prompt.dart:274-275` 已透過 `_writeRoutingParams` 完整輸出並支援 `isSensitiveRoutingKey` 遮蔽。
  3. **`diagnostic_report.dart:255-258`（`_routeLabel`）**：手寫 `final name = e.routeName ?? e.widgetType?.toString() ?? '(unnamed)'; return '`$name`';`，違反 `NavigatorEntry.routeLabel`（`navigator_entry.dart:63-77`）明定的「This is the single source of truth for that format」（當 `widgetType` 與 `routeName` 並存時應為 `CheckoutPage (/checkout)`，而非把 `widgetType` 吃掉只剩 `/checkout`）。
* **好品味設計（核心洞察）**：
  > 消除重複定義的特殊情況，讓兩條匯出管道收斂至單一真相來源（Single Source of Truth）：
  > 1. **`agent_prompt.dart` 補齊 DB 脫敏**：於 `DatabaseEntry` 分支先執行 `final data = redact ? redactHeaders(e.data!) : e.data!;` 再走訪鍵值對，與 `diagnostic_report.dart:150` 行為完全對齊。
  > 2. **`diagnostic_report.dart` 補齊導航參數輸出**：於 `### Navigation events` 項目中，若 `e.queryParams` 或 `e.argParams` 非空，附加脫敏後的參數資訊（`redact` 為真時以 `isSensitiveRoutingKey(k) ? kRedactedValue : v` 遮蔽）。
  > 3. **`diagnostic_report.dart` `_routeLabel` 委派單一來源並維持向後相容**：
  >    ```dart
  >    String _routeLabel(NavigatorEntry e) {
  >      final name = (e.routeName == null && e.widgetType == null)
  >          ? '(unnamed)'
  >          : e.routeLabel;
  >      return '`$name`';
  >    }
  >    ```
  >    既收斂至 `NavigatorEntry.routeLabel` 保留 `widgetType (routeName)` 完整資訊，又在雙欄皆空時維持輸出 `` `(unnamed)` `` 及外層反引號，100% 向後相容既有 `test/utils/diagnostic_report_test.dart` 斷言。
  > 4. **嚴守 2026-10-16 `§D5` 裁決**：僅修復本套件既有兩條匯出管道的內部不一致性，**絕不擴大** Network URL query 或 Header 的遮蔽範圍。
* **Linus 模式五層評估**：
  - **資料結構**：零新模型，完全重用既有 `redactHeaders`、`isSensitiveRoutingKey` 與 `NavigatorEntry.routeLabel`。
  - **特殊情況**：消滅 `diagnostic_report.dart` 私自重寫路由名稱格式的分支與兩處匯出管道不一致的漏網之魚。
  - **複雜度**：Trivial。三處各數行修正。
  - **破壞性**：零破壞（保留外層反引號與 `(unnamed)` 退回值，既有測試全綠）。
  - **實用性**：極高。堵住 AI Prompt 複製時的 DB 敏感 Header 鍵（`kSensitiveHeaderKeys`）洩漏，並補齊診斷報告的路由參數證據。
* **寫入路徑**：`lib/src/utils/agent_prompt.dart`、`lib/src/utils/diagnostic_report.dart`、`test/utils/agent_prompt_test.dart`、`test/utils/diagnostic_report_test.dart`。
* **Effort**：Trivial ｜ **排查價值**：⭐⭐⭐⭐

### §P44 【發版衛生】`.pubignore` 發版 Tarball 瘦身與本機產物洩漏防護 (Package Tarball Hygiene) — 待辦（源自 §Z1-13）
> **痛點**：在 Dart `pub` 工具鏈中，一旦專案根目錄存在 `.pubignore`，**`pub` 會完全忽略 `.gitignore` 的所有規則**。目前本專案 `.pubignore` 僅列了 9 個目錄，導致執行 `dart pub publish --dry-run` 時，`CLAUDE.md`、`best_practices.md`、`Makefile`、`test/`（65+ 個測試檔）、`example/test/`、`example/ios/Podfile.lock`、`example/macos/Podfile.lock`、`GeneratedPluginRegistrant.*`、`generated_plugin_registrant.*`、`generated_plugins.cmake` 全數被打進發版 tarball；更危險的是，若開發者本機跑過 `example/` 建置，`.gitignore` 原先攔截的 `**/Pods/`、`**/local.properties`、`.serena/`、`.worktrees/`、`.antigravitycli/`、`*.iml` 因不在 `.pubignore` 中，將在發版時直接洩漏至 pub.dev！

* **來源**：zero_inspector_kit v2.3.0 發版清理反向自審（第八部分 · §Z1-13）。
* **好品味設計（核心洞察）**：
  > 認識到 `.pubignore` 對 `.gitignore` 的「完全覆蓋（Override）而非疊加（Merge）」語意，將 `.gitignore` 的本機建置/IDE 防護規則與「僅供開發期使用的非發版檔案」完整同步至 `.pubignore`，使發版 tarball 僅包含純淨的 `lib/`、`example/lib/`、`example/pubspec.yaml`、`README.md`、`CHANGELOG.md`、`LICENSE` 與 `pubspec.yaml`。
  - 新增排除開發與倉庫管理檔：`CLAUDE.md`、`best_practices.md`、`Makefile`、`test/`、`example/test/`、`pubspec.lock`。
  - 補齊 `.gitignore` 既有防護規則：`**/Pods/`、`**/Podfile.lock`、`**/local.properties`、`**/ephemeral/`、`**/GeneratedPluginRegistrant.*`、`**/generated_plugin_registrant.*`、`**/generated_plugins.cmake`、`.flutter-plugins*`、`example/.flutter-plugins*`、`.serena/`、`.worktrees/`、`.antigravitycli/`、`*.iml`、`*.ipr`、`*.iws`、`.idea/`、`.vscode/`、`.DS_Store`、`*.log`。
* **Linus 模式五層評估**：
  - **資料結構**：純設定檔規則對齊。
  - **特殊情況**：消滅「有 `.pubignore` 時 `.gitignore` 失效」的工具鏈陷阱。
  - **複雜度**：Trivial。
  - **破壞性**：零破壞（不影響任何程式碼與公開 API，且大幅縮小下游 `pub get` 下載體積）。
  - **實用性**：高。根除發版洩漏本機路徑、Pods 與內部開發規範的風險。
* **寫入路徑**：`.pubignore`。
* **Effort**：Trivial ｜ **排查價值**：⭐⭐⭐

### ~~§P45 【路由脫敏】路由參數敏感鍵遮蔽 (`isSensitiveRoutingKey`) 排除布林與效期元數據誤殺~~ — ❌ 已否決（2026-12-05）

> **❌ 否決理由（2026-12-05 裁決；對應未合併分支 `fix/202611/263-routing-sensitive-key-whitelist`／PR #264／Issue #263）**：
> 1. **額外規則增加使用混淆**：內建後綴白名單、布林前綴白名單，加上實作期為防繞過又衍生的 `strict` 回退條件（巢狀容器、`Uri`、含 `?`/`#` 的 URL 字串均退回嚴格遮蔽），形成隱性規則矩陣，讓使用者反而難以預期某個欄位究竟會不會被遮蔽。
> 2. **遮蔽情境高度 case-by-case**：不同業務對哪些欄位算敏感本就各有定義，套件端維持單一布林開關 `redactSensitiveData`（全遮蔽／全不遮蔽）最單純、行為完全可預測。
> 3. **個案微調留給 export 後端**：若特定除錯情境需要保留或過濾個別欄位，直接交由使用者取得 export 資料後自行處理即可，不為此把啟發式特例收進核心。
>
> *以下保留原提案內容作為歷史設計紀錄：*

> **痛點**：`lib/src/utils/routing_param_extractor.dart:11-33` 的 `isSensitiveRoutingKey(String key)` 對 `_kSensitiveSubstrings`（含 `'auth'`、`'token'`、`'password'` 等）直接做無錨點的 `lower.contains(pattern)` 子字串比對。這導致深層連結與路由導航中極為常見的**布林狀態旗標與認證效期元數據**——如 `is_authenticated: true`、`is_authorized: false`、`has_password: true`、`auth_required: true`、`token_expired: true`、`token_type: Bearer`、`token_expires_in: 3600`、`auth_mode: oauth`、`auth_method: biometric`、`auth_provider: google`、`auth_status: unverified`——全數被誤判為敏感欄位並遮蔽成 `••••`！當 QA 與開發者在排查「為何跳轉到登入頁／為何深層連結被攔截」時，最關鍵的狀態與過期原因反而被自己的除錯工具遮掉了。

* **來源**：開源生態調研（借鏡 `ispect` v7.1.0 敏感鍵精細化設計，並對齊本文件 `§D5`「debug 工具應以資訊完整為先，遮罩不應成為排查絆腳石」核心原則）。
* **好品味設計（核心洞察）**：
  > 「狀態旗標（是否已認證、Token 是否過期、認證模式為何）」是排查導航問題的核心證據，不是機密憑證本身。在 `isSensitiveRoutingKey` 進入子字串比對前，先將 `key` 正規化（camelCase 與 `-` 統一轉為小寫 `_` 分隔之 `normalized`），再以無歧義的前後綴語意守衛（Guard Clause）精準區分「真機密憑證」與「非機密狀態元數據」：
  > 1. **非機密元數據後綴白名單**：凡 `normalized` 以 `_type`、`_expires_in`、`_expires_at`、`_expired`、`_expiry`、`_mode`、`_method`、`_provider`、`_step`、`_status`、`_required`、`_enabled` 結尾（含對應 camelCase 如 `tokenType`、`tokenExpired`、`authMode`、`authStatus`）者，直接判定為非敏感元數據（回傳 `false`）。此集合與真機密後綴互斥，故 `auth_token`、`password_reset_token` 不會命中此白名單。
  > 2. **布林狀態前綴白名單（剝離前綴後檢查尾段機密後綴）**：凡 `normalized` 以 `is_`、`has_`、`can_`、`should_` 開頭（含對應 camelCase 如 `isAuthenticated`、`hasPassword`、`canAuth`）者，先剝離該布林前綴取得尾段 `rest = normalized.substring(prefix.length)`：
  >    - 若 `rest` 自身仍帶有複合真機密後綴（即 `rest` 以 `_token`、`_password`、`_passwd`、`_pwd`、`_secret`、`_key`、`_apikey`、`_credential`、`_pin` 結尾，如 `has_secret_token` 的 `rest` 為 `secret_token`、`is_password_key` 的 `rest` 為 `password_key`），則保留為敏感（回傳 `true`），絕不漏網。
  >    - 否則（如雙詞布林狀態 `has_password` 的 `rest` 為單詞 `password`、不含前導 `_`；`is_authenticated` 的 `rest` 為 `authenticated`），判定為非敏感布林狀態（回傳 `false`）。（註：不可在剝離 `has_` 前直接對整串 `normalized` 跑 `endsWith('_password')`，否則 `has_password` 中 `has_` 的底線會被誤判為 `_password` 後綴而使 `hasPassword` 白名單失效。）
  > 3. **真機密後綴與既有規則兜底**：未命中上述白名單者，凡以 `_token`、`_password`、`_passwd`、`_pwd`、`_secret`、`_key`、`_apikey`、`_credential` 結尾或命中既有 `_kSensitiveSubstrings` / `_kSensitiveWords` 規則者，一律判定為敏感（回傳 `true`）。
* **Linus 模式五層評估**：
  - **資料結構**：純常數集合與純函式守衛，零狀態負擔。
  - **特殊情況**：以「元數據後綴白名單 → 布林前綴剝離後檢查 `rest` 複合機密後綴 → 既有子字串/字詞規則兜底」消滅誤殺，既保證 `has_password` / `is_authenticated` / `token_expired` 放行，又確保 `has_secret_token`、`access_token`、`apiKey`、`userPin` 等真憑證絕不漏網。
  - **複雜度**：Trivial。約 20 行純函式邏輯與單元測試。
  - **破壞性**：零破壞。既有 707+ 測試全數相容，僅將誤遮的布林與效期欄位解放出來。
  - **實用性**：高。讓深層連結與認證跳轉排查重見天日，徹底貫徹 §D5 實用主義精神。
* **寫入路徑**：`lib/src/utils/routing_param_extractor.dart`、`test/utils/routing_param_extractor_test.dart`。
* **Effort**：Trivial ｜ **排查價值**：⭐⭐⭐⭐

---

## 🔬 第八部分：zero_inspector_kit 比對——記憶體／FPS 監控與可借鏡項（2026-12-26 追蹤至 v2.4.0）

> **來源**：<https://github.com/zero-labsco/zero_inspector_kit>（v1.15.0 基準，2026-10-22 二度追蹤至 v1.17.0 / PR #116，2026-10-31 三度追蹤至 v2.0.0 / PR #117，2026-11-04 四度追蹤至 v2.1.0 / PR #119–#122 / 8 個核心 commit，2026-11-07 五度追蹤至 v2.3.0 / PR #123–#127，2026-12-26 六度追蹤至 v2.4.0 / `be53083`，MPL-2.0——只借想法，不複製檔案）
>
> **查證方式**：`git clone --depth 1` 後由 10 個 reader 分子系統逐檔深讀，整理出 87 個候選。fps-1～fps-7 由 4 個獨立視角（證據／量測有效性／既有裁決／價值）各自驗證；其餘 77 個因用量上限改由 10 個批次 agent 各以單一合併視角驗證，**獨立確認程度較低**。下文標「✅ 已親查」者為主對話親自讀原始碼核實。
>
> **範圍**：本部分收不需使用者裁決的待修正與調整。比對途中浮現的三項裁決已於同日由使用者拍板，結論寫在各原節：**§P20／AF#1 採 700ms 凍結級門檻**（待實測閘門）、**§D5 維持不排程**、**AF#3 刪除 HAR 保留句**。

### 結論

> **📌 2026-12-26 更新**：FPS 與記憶體監控已決定納入開發（第十部分）。下段關於**對方實作**的結論仍成立，我方因此重做量測方式，不搬移其實作。

**記憶體監控與 FPS 監控皆無可直接搬移者**。兩者的形狀都是「常駐 `Timer.periodic` 輪詢 + 即時儀表 + 原生 plugin（Android/iOS MethodChannel）」，與本專案的純 Dart package、不輪詢、離散事件進 `mergedTimeline` 三項定位正面衝突；Web 亦不可用（無條件 `import 'dart:io'`）。

### 📊 zero_inspector_kit 2.0.0 ~ v2.3.0 全模組（10 大子系統）對齊矩陣

經逐檔盤點 `zero_inspector_kit` v2.0.0 ~ v2.3.0 全部原始碼檔案與功能架構，與 `flutter_inspector` 進行全方位對齊：

| 子系統 / 模組 | zero_inspector_kit 2.0.0 ~ v2.3.0 現行實作與機制 | flutter_inspector 現行架構與對照 | 對齊結論與借鏡決策 (Linus 模式審視) |
|:---|:---|:---|:---|
| **1. 日誌 (Logs)** | `InspectorLogInterceptor` 攔截異常與 print；支援 Level 篩選與搜尋（有緩存 bug）；v2.0.0 刪除 iOS `dup2` / Android logcat 原生代碼；異常與堆疊拆為 2 筆獨立日誌；v2.1.0 `f6d567f` 因全局 Zone 撞斷宿主 binding 與 APM 新增 `enablePrintZoneCapture` opt-out 旗標（預設 true），官方單測自承在 `flutter_test` 無法測試 Zone 分支 | `UncaughtErrorHandler`（`identical` 去重，鏈式傳遞不 teardown，自動解析 RenderFlex 溢出上下文）；`mergedTimeline` 統一混合流；`LogDetailView` 支援 StackTrace concise (框架過濾)/raw 切換、`JsonTreeViewer` 樹狀展開；Agent Prompt 匯出 | **本專案領先**：因果關聯與智慧解析碾壓對方。**架構定力驗證**：對方新增 opt-out 印證全局 Zone 劫持是死胡同，本專案堅持零 Zone 侵入（鏈式 `FlutterError.onError` + `PlatformDispatcher.onError`）。**借鏡 §Z1-10**：濾除終端彩色 ANSI escape 序列 (`stripAnsi`)，避免第三方 logger 引入亂碼字符 |
| **2. 網路 (Network)** | 全域 `HttpOverrides.global` 代理（`dart:io` 專用，Web/WASM 崩潰）；API Mocking (改 response)；Waterfall 瀑布圖；HAR 1.2 匯出；`InspectorReplayEditor` (改 query/body 重送)；WebSocket 監聽；v2.0.0 注入關聯頭 `x-inspector-request-id`；v2.0.1 `91213c8` 因面板遮擋 `showModalBottomSheet` 被迫將 Replay Editor 降級重寫為第 2 套裸浮層 `_ReplayEditorOverlay`；v2.2.0 `d8360e5` 爆發 `HttpOverrides.global` 與宿主 SSL Pinning 三方搶奪，被迫加 `reinstallHttpOverrides()` 且 `stop()` 會把宿主 `HttpOverrides.global` 重置為 `null` | 純 Dart `DioInterceptor`（100% Web/WASM 相容）；README 提供 gRPC 與 WebSocket 零件化食譜；`_ErrorSummaryBanner` 智慧分組；🐢 SLOW 標籤；一鍵 cURL / Markdown / Agent Prompt 複製；原生狀態碼 Replay | **本專案領先**：堅持 Web 相容與零侵入（Mocking 撞 AF#4、瀑布圖撞 AF#1、關聯頭污染 HMAC、全域 `HttpOverrides` 撞斷宿主 SSL Pinning）。對方用裸 `OverlayEntry` 浮層覆蓋 ModalBottomSheet 導致層級混亂，反觀本專案標準 `PopupRoute` (showGeneralDialog) 零層級倒置。**借鏡 §Z1-9**（Dio `FormData` 上傳欄位與檔案摘要化）與 **§Z4**（`NetworkDetailView` 區塊獨立一鍵複製按鈕） |
| **3. 路由導航 (Routes)** | `RouteObserver`（v2.0.0 補齊 `RouteAction.remove`）；扁平式歷史列表記錄進出場耗時。曾試圖透過 `runAppWithInspector` 劫持 `MaterialApp` 導致屬性遺漏與 Navigator 2.0 斷裂 | 純 `FlutterInspectorNavigatorObserver` 零件化掛載；`NavigatorTab` + `NavigatorStackResolver`（**虛擬 Active Stack 即時推演**，呈現當前頁面之底層堆疊）；URL query 與 argument 參數分離；Console 混合流即時標記 `routeLabel` | **本專案完全領先**：Active Stack 推演遠勝扁平流水帳；參數分離清晰；零侵入。對方無可借鏡 |
| **4. 資料庫與鍵值儲存 (Storage/Database)** | 依賴 `sqflite`、`path_provider`、`shared_preferences` 等原生外掛直接掃描本機檔案目錄；定時每 3 秒對所有 `.db` 跑 `PRAGMA` 與 `COUNT(*)` 產生頻繁 I/O 震盪；搜尋未接 `onChanged` 致完全無效；Web 不可用 | 純 Dart 主機注入介面（`DatabaseBrowserSource`、`KeyValueBrowserSource`），分為 `DatabaseTab` 與獨立 `StorageTab`；支援任意儲存引擎（SQLite、Hive、ObjectBox、SharedPreferences、SecureStorage）；支援即時增刪改清空；自動記錄稽核日誌與遮蔽；100% Web/WASM 相容 | **本專案完全領先**：對方為典型過度工程與反模式（高頻磁碟 I/O + 破壞 Web 相容）。本專案注入架構簡潔、通用且零原生負擔。對方無可借鏡 |
| **5. 幀率與效能 (FPS/Performance)** | `FpsService`、`FpsViewer`、`BlockingWatchdogService`。常駐 1s Timer 算 FPS；500ms 重繪自身 UI 造成觀察者效應；100ms 週期 Watchdog 檢查 UI 阻塞，切背景引發假卡頓；公式混用單調時鐘與牆上時鐘 | 純 SDK `addTimingsCallback` 監聽；**離散事件模型**（`totalSpan >= 700ms` 凍結幀標準寫入 warning log 進既有時間軸）；連續凍結幀自動合併；主動排除自身 `reassembleApplication` 停頓；零常駐輪詢 Timer，零觀察者效應 | **本專案哲學獲勝**：消滅即時儀表（AF#1），堅持離散因果排查。對方實作缺陷頻生且造成嚴重觀察者效應，無可借鏡。**2026-12-26 更新**：即時儀表已解禁，納入 §P47，量測方式重做 |
| **6. 記憶體與洩漏 (Memory/Leaks)** | `MemoryInspectorService`、`MemoryViewer`、`LeakTrackerBridge`。常駐 4 個定時器（500ms/3s/3s/2s）背景輪詢；嘗試連線 VM Service；v2.0.0 在離線/release 下超時即推測洩漏，產生海量 notGCed 假陽性；v2.0.1 `a82bbc8` 新增 27 欄位數值相等即跳過快照以降低輪詢開銷；v2.1.0 `1234e18` 新增 Class Allocation Histogram，手寫 JSON-RPC 呼叫 VM Service `getAllocationProfile` | `LifecycleHandler` 捕獲系統級記憶體警報（`didHaveMemoryPressure`）；純 Dart 零輪詢；§Z1-5 過濾 Android `TRIM_MEMORY_UI_HIDDEN` 切背景誤報；堅守核心決策三（拒絕 In-App 偽洩漏追蹤） | **本專案定力獲勝**：嚴守「沒有 GC 證明不猜測洩漏」；對方 Allocation Histogram 解析欄位與 VM 協定不符而實際恆空，另存在 shallow bytes 冒充 retained bytes（假精度）、未經 GC 誤報增長、巨量 JSON 解析自我污染三大硬傷；閒置跳過快照只在下游抵銷輪詢，並使按索引等距的趨勢圖時間比例失真（勘誤：並非遺漏背景任務）。本專案反向驗證拒絕 In-App 記憶體輪詢的正確性，堅決不借鏡。**2026-12-26 更新**：行程記憶體用量與 Image cache 納入 §P48、Dart heap 用量納入 §P51（皆隨產幀取樣，不輪詢）；洩漏追蹤與直方圖維持不借鏡 |
| **7. 元件與排版檢視 (Widgets/Layout)** | `WidgetTreeInspector`，遞迴巡訪整個 Element Tree 生成麵包屑導航；在 Release 下因 `debugCreator` 遺失直接崩潰；巡訪全樹記憶體消耗大（撞 AF#8） | `LayoutInspectOverlay` + `LayoutProbe` (§P31)，支援所有 build mode（含 Release）；**Tap-to-Inspect 點選探測**，即時呈現尺寸、constraints、global offset 與父鏈層級；以 `LayoutProbeShield` 隔離 kit 自身；AppBar 提供 `debugPaintSizeEnabled` 排版邊界切換 (§P28) | **本專案完全領先**：以「點選即查」取代「全樹展開」，好品味且在 Release 模式下完全可用，徹底碾壓對方的重型全樹巡訪。對方無可借鏡 |
| **8. 告警與規則 (Alerts & Rules)** | `AlertService`、`AlertsViewer`、`RequestInterceptorRule`。自定義 URL 正則、狀態碼、耗時規則；命中時跳出頂部浮動 Toast 並寫入 SQLite。Toast 雙重 remove 崩潰，遮擋主畫面 | `AlertThrottler` 防風暴；`_ErrorSummaryBanner` 自動聚合；系統原生通知（`showCrashNotification` / `showNetworkNotification`）；前景提示走 FAB 未讀數 badge | **本專案領先**：排查工具應當開箱即用，讓開發者手動配置規則是嚴重過度工程。頂部 Toast 亦具強烈干擾與觀察者效應。本專案不借鏡（撞 AF#2/AF#6） |
| **9. 懸浮按鈕 (Floating Button)** | `FloatingInspectorButton` 414 行代碼，使用 `AnimationController` 實現邊緣吸附動畫；v2.0.0 因未 `removeListener` 導致監聽器洩漏與小球抖動爭搶回跳；v2.0.1 `545386c` 因宿主自帶 `navigatorKey` 導致查找 Overlay 失敗、懸浮球永久消失並引發每幀無限重試迴圈，改為掛載至宿主 `navigatorKey` | `InspectorFab` 54 行斯巴達式純 Dart 代碼，`GestureDetector.onPanUpdate` 直覺位移，夾在螢幕安全邊界內；支援未讀 Badge 狀態更新；零 Controller、零監聽器洩漏 | **本專案品味勝出**：54 行斯巴達代碼消滅 414 行的所有邊界條件與洩漏風險。**借鏡反查 §P42 / §Z1-11**：受對方 `545386c` 啟發反向自查本專案 `attach(context)` 在根組件 context 下查找 Overlay 為 null 之缺陷，提煉雙重解析與安全退回機制（§P42） |
| **10. 持久化與報告匯出 (Persistence & Export)** | SQLite 磁碟落盤；跨 session 日誌回放；v2.0.0 `flush()` 在 `commit()` 前清空緩衝導致靜默掉資料，`dispose()` 競態留下孤兒 Timer，被逼增加 5 次重試降級記憶體模式；匯出 Bug 報告誤切最舊 N 條；v2.2.0 `d8360e5` 在 Session Archive / Bug Report 路徑漏呼叫 `redactBodyText`/`redactHeadersMap` 導致明文外洩 | 純記憶體 `RingBuffer(500)`，零磁碟 I/O，零啟動阻塞；匯出支援 Markdown 診斷報告、結構化 `toEncodable` JSON (§P9 待辦)、以及專為 LLM 設計的 **AI Agent Prompt**（含完整因果鏈與 cURL） | **本專案定力獲勝**：純記憶體徹底避開落盤泥淖；AI Agent Prompt 引領了當前 AI 輔助排查的最新實踐。**借鏡反查 §P43 / §Z1-12**：受對方 v2.2.0 多重匯出路徑脫敏遺漏啟發，反向自查本專案 `diagnostic_report.dart` 與 `agent_prompt.dart` 並提煉單一真相對齊（§P43） |

**對方的實作缺陷（勿重蹈）**：

| 缺陷 | 位置 |
|:---|:---|
| 掉幀定義為 `rasterFinish − buildStart`，量的是延遲（含執行緒排隊），非 SDK 的「任一相單獨超標」 | `fps_service.dart:250-272` |
| 單調時鐘 `buildStart` 存成時間戳，再當牆上時間顯示 | `fps_service.dart:261` |
| 「1 秒 ≤ 4 幀即閒置」會把單幀 ≥ 250ms 的重度卡頓當成靜止而不告警 | `fps_service.dart:100, 336-338` |
| 自身 UI 每 500ms 重繪，計入 FPS 與掉幀率（觀察者效應） | `fps_viewer.dart:29, 39` |
| 阻塞 watchdog 以牆上時鐘量間隔、無生命週期處理，背景回來即記一筆假阻塞 | `blocking_watchdog_service.dart:92, 115-138` |
| 記憶體 4 個 timer（500ms/3s/3s/2s）在背景照跑，全 lib 無 `WidgetsBindingObserver`（✅ 已親查） | `memory_inspector_service.dart:591, 664, 1356, 1560` |
| 洩漏的「GC 證明」只是「VM Service 已連線」，觸發 GC 不等待；`FlutterMemoryAllocations` 路徑把「已 dispose 仍存活」判成已釋放 | `memory_inspector_service.dart:1576-1672` |
| CHANGELOG 自揭多次根本性 FPS bug（v1.2.0 少算 6～10 倍、v1.2.1 時鐘混用致 FPS 恆為 0）；repo 零 issue，114 個 PR 皆維護者自開 | `CHANGELOG.md` |
| `dispose()` 還原 `FlutterError.onError` 順序錯誤，先 stop 日誌攔截器使舊回調目標變 null，宿主 Sentry/Crashlytics 永久被換成死回調 | `zero_inspector_kit.dart:270-285` |
| 日誌過濾緩存以 `identical && length` 判定，RingBuffer 滿 500 條後長度與引用恆定，過濾結果永久凍結 | `log_viewer.dart:180-210` |
| 網絡過濾緩存因 getter 每次返回新 `UnmodifiableListView` 導致 `identical` 恆為 false，緩存永不命中每幀全量重算 | `network_viewer.dart:923-950` |
| iOS 控制台日誌 `dup2` 重定向未備份還原 fd，宿主 print 寫入無人讀取管道，滿 64KB 緩衝區後全進程阻塞卡死（iOS Watchdog 斬殺） | `ZeroInspectorKitPlugin.swift:180-240` |
| `_decorateMaterialApp` 漏拷貝 `highContrastTheme`、`themeAnimationDuration`、`onNavigationNotification` 等 6 屬性，破壞無障礙與返回通知，且不相容 Navigator 2.0 | `zero_inspector_kit.dart:748-830` |
| Toast 雙重呼叫 `OverlayEntry.remove()`（點擊 + 定時器）在 debug 下斷言崩潰，面板關閉時 remove 拋錯未防守 | `inspector_toast.dart:60-75` |
| 磁碟緩衝區未依 ID 去重，多行日誌合併、網絡請求發送與響應、重複異常皆落多行，回放時記錄膨脹重複 | `persistence_service.dart:140-240` |
| 數據庫查看器搜尋框未傳 `onChanged` 致搜尋完全失效；非同步查詢後未防守 `mounted` 導致切 Tab 拋 `setState after dispose` | `database_viewer.dart:200-240` |
| Timeline 歸併短路條件 `!_dirty && _events.isNotEmpty` 導致空會話或全過濾時每次 build 全量重歸併 | `timeline_viewer.dart:75-85` |
| **(v2.0.0)** Bug 報告切片取最舊 N 條（`sublist(length - N)` 取到會話開頭最舊記錄，因列表由 `addFirst` 倒序維護） | `export_service.dart:400-420` |
| **(v2.0.0)** 持久化刷盤在 `batch.commit()` 之前清空緩衝，寫盤失敗時整批日誌/網絡/異常被靜默丟棄毫無痕跡 | `persistence_service.dart:300-340` |
| **(v2.0.0)** `PersistenceService.dispose()` 與在途 `init()` 競態，留下永不取消的 2s 刷盤 Timer 和無人關閉的 DB handle | `persistence_service.dart:55-170` |
| **(v2.0.0)** 懸浮按鈕吸附動畫未 `removeListener`，每次拖動松手都在共享 AnimationController 疊加 listener，導致小球抖動回跳與記憶體洩漏 | `floating_button.dart:124-300` |
| **(v2.0.0)** 記憶體洩漏分析在無 VM Service（release/真機）時單純等待超時即判 `leaked`，在使用者未操作/VM 未 GC 時引發海量假陽性誤報 | `memory_inspector_service.dart:1676-1690` |
| **(v2.0.0)** 儲存統計每 3 秒調用 `getDatabases()` 全量建連並對所有 `.db` 跑 PRAGMA+COUNT(*)，造成高頻定時磁碟 I/O 震盪 | `sqlite_provider.dart:47-90` / `memory_inspector_service.dart:1419` |
| **(v2.0.0)** Dio 攔截器曾非同步 listen 排空 `ResponseBody.stream`，導致 SSE/大文件下載業務方拿到空流崩潰（v2.0.0 改為佔位說明） | `dio_interceptor.dart:136-165` |
| **(v2.0.0)** 只掛 Dio 攔截器時向出站請求注入關聯頭 `x-inspector-request-id`，污染 HMAC 簽名並觸發 CORS 預檢 | `dio_interceptor.dart:71-85` |
| **(v2.0.0)** WebP 魔數嗅探在 build 期間執行但長度守衛只擋 `< 8`（WebP 需讀到 `[11]`），遇到 8~11 節點拋 RangeError 崩潰網絡詳情頁 | `inspector_image_preview.dart:51-65` |
| **(v2.0.1)** 宿主 `MaterialApp` 自帶 `navigatorKey` 時，`_decorateMaterialApp` 改用 `app.navigatorKey`，`_initEntries` 卻仍讀從未掛載的內部 `_navigatorKey.currentState`，恆為 null；每產生一幀就 `addPostFrameCallback` 白跑一次，浮鈕與面板永遠不出現（commit `545386c` 以 `_effectiveNavigatorKey` 修正）。根因是包住 root 又私藏第二把 key。我方 `navigatorKey` 是建構子必填（`flutter_inspector.dart:76, 275`），`openDashboard` 只讀一次 `currentContext`（:565-569），結構上不會發生 | `zero_inspector_kit.dart` `_initEntries` / `_decorateMaterialApp`（v2.0.0；2.0.1 / `545386c` 已修，diff @@-576/-631/-871/-919） |
| **(v2.0.1)** 裸 `OverlayEntry` 儀表板面板遮擋 `showModalBottomSheet`，對方被迫把 Replay Editor 改成插入 root overlay 的第 2 套裸浮層 `_ReplayEditorOverlay`（commit `91213c8`），並多出 `onClose`／`Navigator.pop` 兩條關閉路徑；沒有 `PopScope`，返回鍵與 observer 都會繞過它（推論） | `lib/src/ui/widgets/inspector_replay_editor.dart:24-26, 156-157, 343-382`（v2.1.0；原記 `replay_editor.dart:45-80` 路徑有誤） |
| **(v2.1.0)** 全域 `runZonedGuarded` 劫持 print 造成嚴重 Zone mismatch 衝突，新增 `enablePrintZoneCapture` opt-out 旗標（commit `f6d567f`），官方單元測試自承在 `flutter_test` 環境無法測試 Zone 分支（撞斷 Binding） | `print_zone_opt_out_test.dart:5-17` |
| **(v2.1.0)** 預設 `runZonedGuarded` 的 `onError` 只寫自家 log 與 `ErrorService`，不轉給 parent zone 或 `PlatformDispatcher`，也不 rethrow：沒先 `ensureInitialized`、又在 `main` 裝了 `PlatformDispatcher.onError` 的宿主，Crashlytics／Sentry 收不到未捕捉的 async error（依 Dart zone 語意推論；binding 已初始化時會走 :521-536 降級、不套 Zone，`FlutterError.onError` 路徑不受影響）。README 卻稱 Zone「only to capture raw print()」。吞錯行為 v2.0.0 起就有，v2.1.0 新增的是這句矛盾的宣稱 | `zero_inspector_kit.dart:546-566`、`README.md:196`（v2.1.0） |
| **(v2.1.0)** Zone 包裹不受 `enable` 與 `kReleaseMode` 控制：`_enablePrintZoneCapture` 在 `if (!enable) return;` 之前就寫入，`runAppWithInspector` 一路到 `runZonedGuarded` 都沒有守衛，全檔 `kReleaseMode` 只用在浮層；`enable: false` 或 release 下照樣裝上會吞錯的 Zone（依控制流程推論，未跑 release build）。教訓：關閉開關要套用到所有全域副作用，不能只管 UI 層 | `zero_inspector_kit.dart:211-213, 481-546, 720`（v2.1.0） |
| **(v2.1.0)** `init()` 已先被呼叫過時，`enablePrintZoneCapture` 逃生艙靜默失效：`init` 第一行是 `if (_initialized) return;`（:205），旗標到 :211 才寫入；宿主先 `init()` 再 `runAppWithInspector(enablePrintZoneCapture: false)`，旗標維持 true，照樣套 Zone。`print_zone_opt_out_test.dart` 只斷言 `returnsNormally`，測不到這條路徑。教訓：冪等的 init 守衛不可吞掉後續呼叫的設定 | `zero_inspector_kit.dart:150, 205-211, 490-504`（v2.1.0） |
| **(v2.1.0)** README「Release-safe. All collection code is tree-shaken out」與程式碼不符：`init({bool enable = true})` 是執行期 bool，init 內沒有 build-mode 守衛，log 攔截器、`HttpOverrides`、`FlutterError.onError` 在 release 照裝（:234-249），只有浮層判斷 `!kReleaseMode`（:720）。同類宣稱 v2.0.0 起就有（README.md:176），`f6d567f` 又加一處 | `README.md:176, 198`、`zero_inspector_kit.dart:184-185, 234-249, 720`（v2.1.0） |
| **(v2.1.0)** Class Allocation Histogram（commit `1234e18`）：① **解析欄位與協定不符，實際恆空**：`fromJson` 讀 `json['classes']` 與 `new`/`old` 底下的 `count`/`size`（退路讀 `count`/`instances`/`size`/`bytes`），但 vm_service 15.4.0 的 `AllocationProfile` 用 `members`，`ClassHeapStats` 用 `bytesCurrent`/`instancesCurrent`/`accumulatedSize`/`instancesAccumulated`（`vm_service.dart:2699-2700, 3225-3228`），推論每一列都在 :73 被跳過；`fetchAllocationProfile` 只驗 `type` 就回 true，於是 toast 顯示 loaded、卡片卻停在「Tap Load」；測試用照 parser 假設手寫的 fixture 自證（推論，未接實機）。② 原記的 shallow 冒充 retained、未 GC 即誤報 New Space、巨量 JSON 解析自我污染，仍是設計缺陷，但在 ① 之下增長角標實際不會出現（推論） | `class_allocation_entry.dart:42-73`、`memory_inspector_service.dart:383, 1362-1405`、`memory_viewer.dart:1446, 1461`、`test/models/class_allocation_entry_test.dart:17-33`（v2.1.0；原記 `allocation_profile_service.dart` 不存在） |
| **(v2.0.1)** 記憶體快照閒置跳過（commit `a82bbc8`）：判準是與上一筆 27 欄位逐一相等（`hasSameValues`），相等就 return，連帶跳過 `AlertService.checkMemory` 與 notify。趨勢圖按索引等距繪製（上游註解自承），閒置平台期被壓成一點，時間比例失真；水位持平在門檻上方時，重複提醒被吞（首次越線仍會觸發，`alert_service.dart:151-162` 為 level-triggered 加 1s 冷卻）；手寫等值比較，日後新增欄位容易漏改（推論）。勘誤：原記「以使用者無操作判定、背景任務攀升被靜默忽略」與程式碼不符，任一欄位有變動就不會跳過 | `memory_inspector_service.dart:734-755`、`memory_snapshot.dart:361-388`、`memory_trend_chart.dart:704`（v2.1.0） |
| **(v2.2.0)** Release 模式無條件執行攔截器與 SQLite 落盤，修補時卻引入正則改寫宿主 `pubspec.yaml` 的脆弱 CLI（commit `9966f0c` / PR #124、`d8360e5` / PR #125）：v2.2.0 之前在 Release build 下仍無條件啟動全局攔截器、SQLite 與定時器；為實現「Release 零體積」，新增 `bin/build_inspector.dart` 以正則表達式硬改宿主 `pubspec.yaml` 注入 `dependency_overrides` 並留存 `.inspector.bak`，若 CI/CD 或開發者中途 Ctrl+C 中斷建置，宿主 `pubspec.yaml` 將永久殘留髒狀態 | `zero_inspector_kit.dart`、`bin/build_inspector.dart` |
| **(v2.2.0)** `HttpOverrides.global` 三方搶奪與 `stop()` 抹除宿主 SSL Pinning（commit `d8360e5` / PR #125）：宿主或第三方 SDK 在 `init()` 後設定自訂 `HttpOverrides.global`（如企業憑證釘選 SSL Pinning）會直接覆蓋 `InspectorHttpOverrides`；對方被迫新增 `reinstallHttpOverrides()` 讓宿主手動重掛，且在 `stop()` 時若鏈路順序改變會把宿主後掛的 `HttpOverrides.global` 重置為 `null`，形成產線資安事故隱患 | `http_overrides.dart`、`zero_inspector_kit.dart` |
| **(v2.2.0)** 多重匯出路徑脫敏漂移（Session Archive / Bug Report Redaction Drift，commit `d8360e5` / PR #125）：在單筆匯出實裝了脫敏，卻在會話歸檔（Session Archive）與 Bug Report 匯出路徑漏呼叫 `redactBodyText` 與 `redactHeadersMap`，導致匯出壓縮包洩漏明文敏感資料 | `export_service.dart`、`persistence_service.dart` |

### §Z1. 既有缺陷（不需裁決，可直接排程）

> 皆為比對途中查到的**本專案**缺陷，與對方功能無關。全部 ✅ 已親查程式碼。

| # | 缺陷 | 位置 | 最小修法 | Effort |
|:---:|:---|:---|:---|:---:|
| 1 | Dio 回傳 bytes（`Uint8List`）時，`_stringifyData` 走 `data is List` 分支被 `jsonEncode` 成 `[137,80,…]` 完整字串，**之後**才截斷——大檔下載造成記憶體尖峰與卡頓（觀察者效應，release 內嵌情境同樣發生）— ✅ 已完成（PR #215 / Issue #214 · 2026-10-19） | `dio_interceptor.dart:19-30`、`network_inspector.dart:37-38` | 開頭判 `data is Uint8List`（非 `List<int>`，否則誤判 host 的 JSON 陣列）回傳 `'[binary N bytes]'` 佔位，並以 `kTruncatedMarker` 結尾，沿用既有 `isRequestTruncated` 停用 Resend | low |
| 2 | 匯出報告時 `DatabaseEntry.data` 以 `JsonEncoder.withIndent('  ')` 編碼且無 `toEncodable`，host 的 data 含 `DateTime` 等型別即丟 `JsonUnsupportedObjectError`，`ExportReportSheet` 外層只有 try/finally — ✅ 已完成（PR #225 / Issue #224 · 2026-10-31） | `diagnostic_report.dart:152` | 改 `JsonEncoder.withIndent('  ', (o) => o.toString())`（同 `json_tree_viewer.dart` 既有寫法），補一個含 `DateTime` 的測試。**實作差異**：`toEncodable` 先嘗試 `toJson()`、失敗才退回 `toString()`（單純 `toString()` 會繞過 SDK 預設的 `toJson()` 行為）；循環引用（含經由 `toJson()` 形成者）等仍無法編碼時，該筆 payload 輸出 `(unserializable data)`，報告其餘部分照常產出 | trivial |
| 3 | 一直沒回應的請求永遠不會被標 🐢 SLOW——判斷式要求 `duration != null`；Dio 預設無 timeout，最糟的情況反而漏標（§P8 盲點）— ✅ 已完成（PR #209 / Issue #208 · 2026-10-20） | `network_tab.dart:275`、`network_tab.dart:359-361`、`console_tab.dart:586` | `NetworkEntry` extension `Duration elapsedAt(DateTime now) => duration ?? now.difference(timestamp)`，三處謂詞改用它；pending 標籤寫「no response · 12s」而非斷言式 STALLED（語意是「尚未記錄到完成」）。**實作差異**：落地為 `NetworkEntry` 實例方法而非 extension；已完成但無 `duration` 時回傳 `Duration.zero`，避免誤標；NetworkTab 副標在無 duration 時省略 ms 欄位 | low |
| 4 | `truncateBody` 以 `substring(0, kNetworkBodyMaxLength)` 截斷，可能切斷 surrogate pair（emoji）— ✅ 已完成（PR #227 / Issue #226 · 2026-10-31） | `network_entry.dart:131` | 末位為 high surrogate（`0xD800–0xDBFF`）時 `end--`，補一個測試 | trivial |
| 5 | **§P21 在 Android 切背景即誤報**：engine `FlutterActivityAndFragmentDelegate.java:1067-1070`（SDK 3.47.1）只要 `level >= TRIM_MEMORY_RUNNING_LOW` 就送 memory pressure，`TRIM_MEMORY_UI_HIDDEN`（切背景）也在其內；加上 Google 已將 `onTrimMemory` 多數 callback deprecated、只留 `UI_HIDDEN` 與 `BACKGROUND`——**現代 Android 上 §P21 記到的多半只是「切到背景」**— ✅ 已完成（PR #205 / Issue #204 · 2026-10-19） | `lifecycle_handler.dart`（`didHaveMemoryPressure`） | ~~純 Dart：記錄時若 `WidgetsBinding.instance.lifecycleState` 非 `resumed`，訊息附上當下狀態（如 `(app hidden)`），讓讀者分辨「切背景觸發」與「前景真壓力」；不轉 plugin、不加等級~~ **2026-10-19 改為**：`lifecycleState` 為 `hidden` / `paused` / `detached` 時**直接丟棄不記**（`inactive` 因 App 仍可見、如 iOS 來電，保留記錄）——加修飾後仍是 warning，誤報照樣進過濾與 badge；背景事件亦無排查價值（App 被殺則時間軸一併消失）。不整個移除 §P21：iOS 前景 `didReceiveMemoryWarning` 是真訊號。不轉 plugin、不加旗標 | trivial |
| 6 | 剪貼簿操作缺乏例外防守與降級回饋：全套件 5 個檔案、10 處裸呼叫 `Clipboard.setData` 或 shareText 降級路徑（未防守 `PlatformException`）。在 Web 無使用者手勢/權限受限、桌面端或 headless 測試環境下拋錯，會導致未捕獲非同步例外；`table_rows_view` 更因此卡死底層 bottom sheet（`Navigator.pop` 在其後）；`shareText` 拋錯後降級裸呼叫剪貼簿更構成二次連鎖崩潰 | `network_detail_view.dart:280,294,301,314`、`log_detail_view.dart:191,197,207`、`layout_inspect_overlay.dart:92,110`、`json_tree_viewer.dart:388`、`table_rows_view.dart:215`（另標準化 `export_report_sheet.dart:95`） | 於 `lib/src/utils/` 提煉 `Future<bool> safeCopyToClipboard(String text)` 工具函式包覆 try-catch；呼叫端依回傳值展示成功或「Copy failed — clipboard unavailable」；消滅 10 處裸呼叫與連鎖崩潰，並標準化既有防禦（註：§P35 / PR #266 已建立 `Future<void> safeCopyToClipboard(BuildContext, String)` 供新區塊複製鈕使用，惟上述 10 處既有裸呼叫尚未遷移，本項仍待辦） | trivial |
| 7 | **(v2.0.0 借鏡)** 熱路徑 RegExp 即時編譯開銷：`log_formatters.dart`（`normalizeStackTrace` 對堆疊每行即時建構 `RegExp(r'[\s\(]package:flutter/')` 與 `RegExp(r'[\s\(]dart:')`；`buildLogOneLiner` 即時建構換行正則）與 `network_formatters.dart`（`buildNetworkOneLiner` 即時建構 `[?#]` 與 `[\r\n]`），高頻呼叫下反覆編譯相同正則並產生短命物件 GC 壓力 | `log_formatters.dart:22,38-39,121-122`、`network_formatters.dart:87`、`agent_prompt.dart:222,242` | 提煉為頂層 `final RegExp` 靜態編譯常量，消滅格式化熱路徑上的重複編譯開銷 | trivial |
| 8 | **→ 已併入 §P34（正式編號，規格以該節為準）** **(v2.0.0 借鏡)** Dio `ResponseBody` (Stream) 佔位友善化：當發起大文件下載或 SSE 時，Dio 的 `response.data` 為 `ResponseBody`。目前走 `toString()` 輸出為 `Instance of 'ResponseBody'`，不夠直觀 — ✅ 已完成（PR #245 / Issue #244 · 2026-11-12） | `dio_interceptor.dart:20-34` | 於 `_stringifyData` 增設 `data is ResponseBody || data is Stream` 判斷，回傳 `'[stream]$kTruncatedMarker'` 佔位符，明確揭示流式回應/請求且自動停用重送，同時堅持絕不 listen 排空業務 stream | trivial |
| 9 | **→ 已併入 §P33（正式編號，規格以該節為準）** **(v2.0.0 借鏡)** Dio `FormData` (Multipart) 上傳摘要化：當發起多部件上傳時，Dio 的 `request.data` 為 `FormData`。目前走 `_stringifyData` 輸出為 `'Instance of \'FormData\''`，在 Network 列表與詳情中完全無法得知包含哪些欄位與檔案 | `dio_interceptor.dart:20-34`、`network_formatters.dart` | 於 `_stringifyData` 增設 `data is FormData` 判斷，走訪 `fields` (key/val) 與 `files` (key, filename, byte length)，格式化為 `[FormData: key1=val1, file1=avatar.png (1024 B)]$kTruncatedMarker`；空表單輸出 `[FormData: empty]$kTruncatedMarker`；`filename` 防守 nullable（`${e.value.filename ?? '<unnamed>'}`）；結尾**強制附帶 `$kTruncatedMarker`** 使 `isRequestTruncated == true`，自動停用 Replay（比照 §Z1-1，防止將摘要字串作為 payload 重送）；堅持純讀取 metadata，絕不呼叫 `finalize()` 消耗 stream | trivial |
| 10 | **→ 已併入 §P32（正式編號，規格以該節為準）** **(v2.0.0 借鏡)** 日誌 ANSI Escape 顏色碼濾除 (`stripAnsi`)：使用第三方 logger（如 `package:logger` 的 `PrettyPrinter`）或終端彩色字串時，字串內含 `\x1B[38;5;196m` 等 ANSI escape codes，在 `ConsoleTab`、`LogDetailView` 與報告中顯示為亂碼跳脫字元 | `flutter_inspector.dart`（攝入入口）、`utils/log_formatters.dart` | 提煉靜態正則 `RegExp(r'\x1B\[[0-9;]*[A-Za-z]')` 與純函式 `stripAnsi(String text)`，以 `indexOf('\x1B') < 0` 快速返回；**洗滌時機鎖定在攝入邊界（`FlutterInspector.log` 入口處）**，一處清洗使記憶體 RingBuffer、關鍵字搜尋、Console 列表、LogDetailView、Agent Prompt 與報告匯出全部乾淨，杜絕展示端重複運算 | trivial |
| 11 | **(v2.0.1 借鏡反查)** 根組件 `initState` 呼叫 `attach(context)` 時 `context` 位於 `MaterialApp` 之上致 `Overlay.maybeOf(context)` 為 null，懸浮按鈕靜默掛載失敗；且未傳 `rootOverlay: true` 在巢狀 Navigator 下掛錯層級 → **已併入 §P42（正式編號，規格以該節為準）** | `inspector_overlay_manager.dart:13-22`、`flutter_inspector.dart:437-439` | `context` 改為可選；改以 `(context != null && context.mounted ? Overlay.maybeOf(context, rootOverlay: true) : null) ?? navigatorKey.currentState?.overlay` 解析；未就緒時由 `addPostFrameCallback` 單次延遲重試 | trivial~low |
| 12 | **(v2.2.0 借鏡反查)** 匯出管道單一真相漂移：`agent_prompt.dart:266-271` 輸出 `DatabaseEntry.data` 時漏呼叫 `redactHeaders`（`diagnostic_report.dart:150` 有呼叫）；`diagnostic_report.dart:134-140` 漏輸出 `NavigatorEntry` 的 `queryParams`/`argParams`（`agent_prompt.dart:274-275` 有輸出）；`diagnostic_report.dart:255-258` `_routeLabel` 私自手寫 `e.routeName ?? e.widgetType?.toString() ?? '(unnamed)'` 未委派 `NavigatorEntry.routeLabel`，在 `routeName` 非空時丟棄 `widgetType` → **已併入 §P43（正式編號，規格以該節為準）** | `agent_prompt.dart:266-271`、`diagnostic_report.dart:134-140,255-258` | `agent_prompt.dart` 對 `DatabaseEntry.data` 補 `redact ? redactHeaders(e.data!) : e.data!`；`diagnostic_report.dart` 補導航事件參數輸出，並將 `_routeLabel` 委派 `NavigatorEntry.routeLabel`（雙空時保留 `` `(unnamed)` `` 與外層反引號） | trivial |
| 13 | **(v2.3.0 發版衛生反查)** `.pubignore` 完全覆蓋 `.gitignore` 致 `dart pub publish` 將 `CLAUDE.md`、`best_practices.md`、`Makefile`、`test/`（65+ 檔）、`example/test/`、`Podfile.lock`、`GeneratedPluginRegistrant.*`、`generated_plugin_registrant.*`、`generated_plugins.cmake` 打入發版 tarball，且缺少 `**/Pods/`、`**/local.properties`、`.serena/`、`.worktrees/`、`.antigravitycli/`、`*.iml` 防護 → **已併入 §P44（正式編號，規格以該節為準）** | `.pubignore` | 將非發版開發檔、`test/`、`example/test/` 與 `.gitignore` 之本機建置/IDE 防護規則完整同步至 `.pubignore` | trivial |
| 14 | **(v2.0.1 借鏡反查 · 推論，待 widget test)** `openDashboard` 沒有「已開啟」防護：FAB 是外來的 `OverlayEntry`，Navigator `rearrange` 時不帶 above/below，依 SDK 語意它會留在所有 route 之上（`navigator.dart:4613`、`overlay.dart:802-809`，SDK 3.47.1），dashboard 開著時仍點得到；再點一次就再推一層 `showGeneralDialog`，要關兩次。crash／network 通知入口（:392、:408）走同一路徑。時間軸不受影響（observer 已濾掉 `kInspectorDashboardRoute`，`navigator_observer_test.dart:127-140`） | `flutter_inspector.dart:311, 564-569`、`inspector_overlay_manager.dart:15-21`、`dashboard_modal.dart:36` | 在 `openDashboard` 加 `_dashboardOpen` 旗標，dialog 關閉時重設；三個入口一起修好，不動 overlay 疊放順序。動工前先寫 widget test 確認真的會疊兩層 | low |
| 15 | **(v2.0.1 借鏡反查 · 補 §P42)** `attach` 防重入只看 `_overlayEntry != null`，不管 entry 是否還掛著：巢狀 Navigator 下 FAB 會掛進 shell 的 Overlay（推論），shell 被換掉、Overlay dispose 之後 `_overlayEntry` 仍非 null，之後的 `attach()` 會被 :14 永久擋掉，除非先 `detach`。`test/core/inspector_overlay_manager_test.dart` 只測單層 `MaterialApp` | `inspector_overlay_manager.dart:14-16` | 併入 §P42：:14 改成 `if (_overlayEntry?.mounted ?? false) return;`（rootOverlay 部分 §P42 已涵蓋）。先補巢狀 Navigator 的 widget test 重現；另查在已 dispose 的 Overlay 上 `detach()` 的 `remove()` 會不會觸發 assert | trivial |
| 16 | **(v2.0.1 借鏡反查 · 2026-11-28 修訂)** `LayoutInspectOverlay` 是沒有 route 的裸 `OverlayEntry`，lib 內沒有任何 `PopScope`／`BackButtonListener`，所以 Android 返回鍵會交給宿主（pop 宿主當前頁，在根頁會退出 App）。**這是預期行為，不是缺陷**：返回鍵不屬於除錯工具的任何功能，工具開著時宿主的系統事件應該照常運作，如實反映宿主狀態；攔下返回鍵來關檢視層，等於工具改寫了宿主行為，也會擋住日後「邊監控邊操作」類功能（與 FAB 同屬不搶返回鍵的常駐浮層，見 §Z5「會彈出的 UI 一律走 route」的例外）。**真正的缺陷是選取結果過期**：`LayoutLevel` 是點擊當下的值快照（`rect` 為當時的 global 座標，`layout_probe.dart:13-36`），宿主換頁後框線與資訊卡仍指向已離場的元件。觸發來源不只返回鍵，宿主自行 push、deep link、被登出導回登入頁都會發生 | `layout_probe.dart:13-36`、`layout_inspect_overlay.dart:29-47, 211-216`、`dashboard_modal.dart:254-258` | 返回鍵維持交給宿主，**不 route 化、不加 `PopScope`**。宿主換頁時清除過期選取（清空 `_chain`／`_lockedA`，或在最後的點擊位置重新探測），讓框線不殘留在錯誤位置。動工前先在 widget test 以 `tester.binding.handlePopRoute()` 重現「換頁後框線殘留」。原提案「root navigator push `PageRouteBuilder(opaque: false)`，返回鍵 pop 探測層」已撤回 | low |
| 17 | **(比對途中自查)** 版本同步規則、skill、測試三者不一致：CLAUDE.md §4 寫 4 處，但 `README.zh-TW.md:65` 也有 `flutter_inspector_kit: ^2.9.0`；`gen-update-publish-info/SKILL.md:76` 已寫「繁中文檔存在時為五處」；`version_test.dart:53-74` 只檢查 README.md（group 名稱是 'all four canonical files'）。v1.6.0 已發生過漏改 `version.dart` 的同類事故 | `CLAUDE.md:61-67`、`test/version_test.dart:7, 53-74`、`README.zh-TW.md:65` | `version_test` 的 README 檢查改成對 `['README.md', 'README.zh-TW.md']` 跑迴圈，順手改 group 名稱；CLAUDE.md §4 改成 5 處（上游 v2.0.0 起就有逐項 checklist 加 grep sanity，AGENTS.md:100-119，只作對照，不算 v2.1.0 借鏡） | trivial |

> **附帶一處註解修正（併入 #5）**：`lifecycle_handler.dart:66-67` 寫「the actual RSS figure needs a platform channel」不精確——`dart:io` 的 `ProcessInfo.currentRss` 不需 channel，但本套件刻意不用（Web 不支援且公開承諾不碰 `dart:io`）；Google 定義的 anonymous RSS+Swap 則確實沒有 in-app API。

### §Z2. §P20 量測定義勘誤（實作時以本節為準）— ✅ 已落地（PR #207 · 2026-10-20，差異見 §P20 實作現況）

§P20 已於 2026-10-16 裁決採 700ms 凍結級門檻（見 §P20 裁決段），其原設計段有以下錯誤，實作時以本節為準：

1. **判定式**（§P20「好品味設計」第二點）：原草案 `buildDuration + rasterDuration` 超門檻是錯的。
   * 對 **16／32ms 的掉幀預算**而言，SDK `addTimingsCallback` 文件明定掉幀是 `buildDuration` **或** `rasterDuration` **單獨**超標；兩相相加超標只代表延遲高（UI 與 raster 執行緒管線並行）。
   * 但裁決採的是**凍結幀語意**（Android vitals：單幀繪製超過 700ms），量的是使用者實際看到畫面停住多久，應以 `t.totalSpan >= 700ms` 判定。`totalSpan` 涵蓋 vsyncOverhead（vsyncStart→buildStart），才抓得到「事件 handler 同步阻塞 UI 執行緒」這類凍結——兩相各自判定或相加都量不到這段。
   * payload 分記 `vsyncOverhead`／`buildDuration`／`rasterDuration` 三段原始耗時，供讀者區分「幀前被同步工作阻塞」「build 期」「raster 期」。
2. **時間戳**（§P20「動工必讀」地雷段）：「callback 當下用 `DateTime.now()`，延遲數十 ms」不成立——timings 為**批次**送達（debug/profile 約 100ms、release 約 1s、首幀立即），同批多幀會撞同一時間戳且整批晚標最多 1s。native 平台改用 `FramePhase.rasterFinishWallTime`（engine 以 `system_clock` 記錄，與 `DateTime.now()` 同時鐘域）；**Web 上它不是 epoch**，須退回 `DateTime.now()`。原地雷警告（`timestampInMicroseconds` 其餘 phase 為單調時鐘）保留。
3. **逐幀處理**：每批必須 `for (final t in timings)` 逐幀判斷，不可一批只判一次（對方 v1.2.0 即因此少算 6～10 倍）。必測案例：一批 `[正常, 超標, 超標]`。
4. **事件形狀**：改為寫一筆 `LogLevel.warning` 進既有 log 維度（`data` 帶 build/raster 耗時），**不新增** `JankEntry` / `JankInspector` / `TimelineSource`——原設計與 AF#6「第五個 TimelineSource」衝突，改形狀即消除。連續超標幀合併為一筆（以幀自身的單調時間間隔收尾，累計狀態跨批次保留），避免單一捲動手勢塞滿 `RingBuffer(500)`。
5. **觀察者效應前提更正**：Console 為手動刷新，`revision` 唯一訂閱者是 `_DashboardTabBar` 的 badge，不存在「jank → revision → Console 重建 → jank」迴圈；但 kit 自己觸發的 `reassembleApplication()`（排版邊界切換）是自造停頓，裁決後的實作需排除。
6. **驗收**：`example/` 加一顆「製造凍結」按鈕，比照 `Simulate Memory Pressure`，以 `Stopwatch` 忙等**約 900ms**（須高於 700ms 門檻）。建議兩種各做一次：在小 widget 的 `build` 內忙等（驗 build 期），以及在 `onPressed` 內忙等（驗 vsyncOverhead 段——這正是 `totalSpan` 判定能抓、分相判定抓不到的情況）。

### §Z3. 既有待辦的規格補充

**§P1 錯誤爆發偵測**：
- 失敗判定一律用 `NetworkEntry.isFailed`（本節「重用」段的手寫公式已過期）。
- **窗口歸屬用完成時間**（`timestamp + duration`）：`NetworkEntry.timestamp` 是請求開始時間，timeout 類失敗成立時早已滑出 30s 窗口。
- 系統通知採**邊緣觸發 + 遲滯**：計數由「< 閾值」變「≥ 閾值」那一刻觸發一次，回落到「閾值減遲滯」以下才重新武裝；評估掛在既有 `revision` listener，**不加 timer**。若要在時間軸留一筆爆發標記，只在觸發那一刻寫一筆 warning，並以 `scheduleMicrotask` 延後寫入，避免在 `onMutate` 中重入（不變式 #1）。
- 前景提示通道用 **FAB 未讀數 badge**（讀取時推導：`_lastSeenAt` 於開啟 dashboard 時更新），不用 toast（遮擋且有觀察者效應）。
- 動工時 grill 須正面處理：§P24 crash 通知已覆蓋 uncaught error，而 `flutter_inspector.dart:273-276` 明定手動 `log(level: error)` 不發通知——§P1 若要對失敗請求或手動 error 發通知，需與此既有立場對齊。

**§P18 輕量網路效能統計條**：
- 傳輸量改用 `content-length` header（`int? get responseContentLength`），缺值才退回 body 長度——**原規格「重用 `responseBody` 長度」會因 10KB 截斷而系統性低估**。
- 失敗率與平均延遲的分母只算**已完成且非 replay** 的請求。
- 多回傳一個 Max 耗時（顯示為 `Avg 185ms / Max 8.2s`，點擊開該筆 detail）；不做 p95。
- 多一個 pending 數，沿用 §Z1-3 的 `elapsedAt(now)`。
- 拿不到的值顯示為空，不用 0。

**§P9 Diagnostic Report JSON**：
- 頂層加 `schemaVersion: 1`；時間戳帶時區；表頭對應既有 Markdown 表頭（`diagnostic_report.dart:60-73`）。
- 拿不到的值一律輸出 `null`（不用 `'N/A'`、`0` 或空字串）。
- Host 提供的 Map 一律經 `toEncodable` 回退（同 §Z1-2）；network body 原樣輸出字串，**不要再 `jsonEncode` 一次**（對方即因此雙重編碼）。
- 大報告改走**檔案分享**而非純文字：`share_text_io.dart` / `share_text_web.dart` 兩側各加 `shareFile(...)`（不變式 #4 雙側簽章同步）。動工前先在 Android 實測大文字分享是否真的觸發 Binder 失敗（目前為推論）。

**§P25 ImageCache 水位計**（仍不排程，僅補設計文件供重啟時用）：
- 張數與位元組**兩軸都附分母**（`currentSize/maximumSize`、`currentSizeBytes/maximumSizeBytes`）：LRU 任一軸超限即淘汰，只看位元組會漏掉張數軸。
- 重啟條件 #3 的可行解：讀水位時並排顯示 `liveImageCount`——`ImageCache.clear()` **不清** `_liveImages`，故「`currentSize ≈ 0` 且 `liveImageCount > 0`」是「剛被清空」的提示（僅提示，不能單獨判定；live 與 cache 有重疊不可相加）。另可從 log buffer 由新到舊找最近一筆 `Memory pressure` 標註時間（三態：capture 未開／buffer 內無／T−Xs）。

**§P42 FAB 掛載防禦**：
- 防重入改看 `_overlayEntry?.mounted ?? false`，不只看非 null（見 §Z1-15）。
- `navigatorKey` 與 Overlay 都還沒就緒、只能 no-op 時，留一行 debug 提示（見 §Z4「靜默 no-op 的 debug 診斷」）。

**§P44 `.pubignore` 瘦身**：
- 排除清單再補 `pr-body.md`、`skills-lock.json`：兩者都受 git 追蹤，`flutter pub publish --dry-run` 實測會進 tarball，§P44 原清單漏列。

### §Z4. 新提案（不需裁決，待排程）

| 項目 | 內容 | 寫入路徑 | Effort |
|:---|:---|:---|:---:|
| **Console 錯誤聚合** | Network 端 #7 錯誤聚合的 log 版：純函式 `aggregateLogErrors(List<LogEntry>)`，key = exception type + 簽章（優先用 PR #197 已解析的 `data['errorLocation']`，其次前 8 個非空 frame，再次「訊息中數字換 `#`」），顯示計數與首末次時間 | `utils/` 新增純函式 + `console_tab.dart` | low |
| **Replay 結果顯示狀態碼** — ✅ 已完成（PR #213 / Issue #212 · 2026-10-20） | SnackBar 改顯示 `Resent → 200`／`Resent → 500`／`Resend failed: <type>`，不顯示 ms；同步改 `network_detail_view_test.dart` 三處字串斷言 | `network_detail_view.dart` | trivial |
| **README「非 Dio 傳輸」食譜** — ✅ 已完成（PR #229 / Issue #228 · 2026-10-31） | gRPC：呼叫開始 `logNetwork(NetworkEntry(method: 'gRPC', url: '/pkg.Svc/Method'))`、結束時 replace；WebSocket：只在 connect／close（含 closeCode）／error 時 `log()`。陷阱：協定狀態碼**不可**放進 `statusCode`（`isFailed` 以 ≥ 400 判斷會誤判）；**不要**新增 `NetworkOrigin` 值（公開 enum，會打破 host 的窮舉 switch）。`lib/` 零改動；實作時以 Context7 查證 grpc `ClientInterceptor` API。**實作差異**：gRPC 落地為 `ClientInterceptor` 子類，先記 pending 再以 `copyWith` + `replaces` 原地結算，同步拋錯與非同步失敗共用同一記錄路徑；WebSocket 改為 `await channel.ready` 後於 stream 的 `onError`／`onDone` 記錄，無 close frame 時明示「no close frame from server」；README 註明 `origin` 無「未指定」值，自訂 entry 會顯示為 `dio`（現行 API 限制） | `README.md` | low |
| **NetworkDetailView 區塊獨立複製（Body / Headers）** → 已併入 §P35（正式編號，規格以該節為準）— ✅ 已完成（PR #266 / Issue #265） | 在行動裝置小螢幕上，長按選取幾千字 JSON Body 或多行 Headers 極度痛苦且容易誤觸全選；目前只能整筆複製（Agent Prompt / cURL）。於各區塊（Request Headers、Request Body、Response Headers、Response Body）標題右側提供獨立複製按鈕，點擊透過 §Z1-6 的 `safeCopyToClipboard` 僅複製該區塊內容並提供 SnackBar 回饋；**Headers 複製時格式化為標準 HTTP 標頭語法（`key: value\n`）**，方便直接貼入 cURL 或 API 測試工具（如 Postman），而非印出 Dart Map 字串 | `network_detail_view.dart` | trivial |
| **靜默 no-op 的 debug 診斷**（從 v2.0.1 `545386c` 推得的教訓；上游自己只修了 key，沒加診斷） | `openDashboard` 在 `navigatorKey.currentContext == null` 時（`flutter_inspector.dart:568`）、`attach` 在 Overlay 為 null 時（`inspector_overlay_manager.dart:16`）完全沒有任何輸出（README.md:115 自承 silently does nothing）。在 return 前加 `if (kDebugMode) debugPrint('[FlutterInspector] ...')`，沿用 `network_notifier_io.dart:163` 的前綴慣例。首幀前呼叫是合法的 no-op，所以措辭寫「尚未掛載」的提示，不用 assert、不重試 | `flutter_inspector.dart`、`inspector_overlay_manager.dart` | trivial |
| **README「Bridge existing loggers」補 `debugPrint` 食譜**（只借 v2.1.0「debugPrint 是低侵入捕獲點」這個觀念：`zero_inspector_kit.dart:499-503`、`test/print_zone_opt_out_test.dart:49-67`） | `debugPrint` 目前進不了時間軸（lib/ 沒有 `debugPrint =`；README.md:564-570 只涵蓋 logger／talker／logging）。食譜做法：宿主在 `main` 存下原函式，換成「先呼叫原函式、再 `inspector.log`」，只 chain、不還原（遵守 §Z5 全域 hook 原則）。要註明三個陷阱：原函式負責 throttling 與 wrapWidth，必須先呼叫；開啟 `captureUncaughtErrors` 時 `presentError` 也會走 debugPrint，同一錯誤記兩筆（同 README.md:726 的提醒）；建議用 debug 等級並略過 `[FlutterInspector]` 前綴，避免通知失敗路徑（`network_notifier_io.dart:302, 326`）連鎖回寫（推論） | `README.md`、`README.zh-TW.md` | low |
| **README 集中「Non-intrusive by design」清單**（借 v2.1.0 `f6d567f` README.md:190-200 的形式，不借內容） | 把散落各處的承諾集中成一節：不包 Zone（README.md:841）、錯誤 hook 為 opt-in 且只 chain 不吞錯（:832、:843）、預設不碰 `HttpOverrides`（僅 opt-in `captureHttpClient` 時串接安裝，不取代宿主既有 overrides）、不代構根元件、logger bridge 零相依（:568）。每條都附可驗證的出處。**必須照實寫「錯誤 hook 屬 app-scoped，`detach()` 不還原」**（`flutter_inspector.dart:97-99`，§Z5），不可照抄上游「dispose 全可還原」與「release tree-shaken」（本專案刻意支援 release，README.md:37, 141）。可借「DevTools 的補充而非競品」這個定位 | `README.md`、`README.zh-TW.md` | trivial |
| **`.gitattributes` 一行 `* text=auto eol=lf`**（防禦性、低優先；上游 v2.0.0 起就有這個檔，v2.1.0 `bb1a35f` 只是補文件） | 本 repo 沒有 `.gitattributes`，`git ls-files --eol` 看不到任何 crlf/mixed，目前沒有實際問題。成本只有一行，有 Windows 貢獻者時可擋掉 format 反覆變動。不借 normalizer 腳本（見 §Z6） | `.gitattributes` | trivial |

### §Z5. 知識補記（純文件，不排程）

- **記憶體選項表（2026-09-08）補一列**：iOS 進程記憶體——jetsam 依據的是 `phys_footprint`（非 RSS），剩餘預算看 `os_proc_available_memory()`（iOS 13+，語意為「本進程距 jetsam 的預算」，非系統空閒記憶體）。兩者都需 native，本套件拿不到；日後若寫 host 端食譜以此為準。
- **時點陷阱延伸**：Android engine 送出 memory pressure 的同一路徑也呼叫 `notifyLowMemoryWarning`（VM GC），加上 `PaintingBinding` 先清 imageCache——callback 當下讀到的任何量級（RSS、剩餘預算、imageCache）都是**釋放之後**的值，與 Issue #158 假否證同類。日後任何「在 pressure 當下附量級」的提案須先實測。
- **核心決策三（leak_tracker）佐證**：zero_inspector_kit 的獨立實作同樣只能靠 VM Service 才敢判 leaked，且其 `FlutterMemoryAllocations` 第二來源把「disposed 但仍存活」（leak_tracker 的 notGCed，即本文件 :1022 所述最嚴重的洩漏）判成已釋放——兩點都強化 2026-09-04 的否決。另 :1014 精度修正：框架的 disposed 與 Layer 派發走 assert，ChangeNotifier created 走 `kFlutterMemoryAllocationsEnabled`，故 profile 加 dart-define 也只收得到部分 created、收不到 disposed。
- **AF#4 佐證**：對方的 mocking 實作約 1.2k 行 `dart:io` 代理，response mock 仍會打到真 server，Web 無效。
- **全域 hook 反例**：對方對 `FlutterError.onError`、`ErrorWidget.builder`、`HttpOverrides.global`、`debugPrint` 皆無條件替換／還原且順序錯誤（dispose 為 FIFO），會覆蓋 host 後裝的 handler——本專案「只 chain、不還原、不吞錯」的既有設計是對的。
- **通知初始化前提**（未親查，待驗證）：`network_notifier_io.dart:138-163` 的通知 init 在 binding 未就緒時可能靜默永久失效；最小修法為在 `showNetworkNotification` / `showCrashNotification` 的 doc comment 與 README 補 binding 前提，不加重試。
- **全域 hook 反例擴充（v1.17.0 實證）**：zero_inspector_kit 在 `dispose()` 先 stop 日誌攔截器後 uninstall 異常服務，因閉包捕獲物件變 null，直接將宿主原有回調置換為死回調，徹底癱瘓線上 Sentry/Crashlytics。這證明在動態多 package 環境中「Teardown 全域 hook 並正確還原」是數學上不可能安全實現的。強化本套件「錯誤 hook 為 app-scoped，只 chain、不 restore、不 teardown」的不可變定律。
- **原生 POSIX 管道攔截的災難（v1.17.0 實證）**：iOS `dup2` 重定向未還原造成 64KB 管道緩衝區填滿，任何寫入 stdout/stderr 的執行緒直接阻塞卡死，引發 iOS Watchdog 斬殺（`0x8badf00d`）。強化本專案堅持「100% 純 Dart package、零 native plugin、不干涉進程底層 fd」的核心定力。
- **UI 快取失效的對稱反模式（v1.17.0 實證）**：zero_inspector_kit 呈現了絕妙的對稱反模式——日誌端以 `identical && length` 作為快取命中條件，在 RingBuffer(500) 滿載時恆真，造成過濾結果永久凍結；網絡端 getter 每次返回新 `UnmodifiableListView` 導致 `identical` 恆假，造成快取永不命中、每幀全量重算。500 筆資料直接純函式及時運算僅需 <0.2ms；若真需快取，唯一合法依據為單調自增的 `InspectorRegistry.revision`，絕不在 UI 側自行宣告 ad-hoc 緩存。
- **MaterialApp 裝飾器屬性遺漏陷阱**：以 `runAppWithInspector` 重新實例化 `MaterialApp` 會隨 SDK 更新持續遺漏新屬性（如無障礙、主題動畫、返回通知），且直接撞斷 Navigator 2.0。強化本專案純 `FlutterInspectorNavigatorObserver` 零件化注入的優越性。
- **原生 POSIX 管道攔截與 Logcat 的徹底退場（v2.0.0 實證）**：zero_inspector_kit 在 v2.0.0 徹底刪除 Swift `dup2` 重定向與 Kotlin logcat 程式碼。官方註解承認其位於 `lib/src/` 未導出、消費方無法調用且包內零呼叫，卻帶來一旦開啟就無法還原的進程級全局副作用（iOS 64KB 緩衝區耗盡卡死）。這直接印證了本專案堅持「100% 純 Dart package、零 native plugin、不干涉底層 fd」的架構定力。
- **本機落盤（Persistence）的無休止維護泥淖（v2.0.0 實證）**：對方在 v2.0.0 暴露了持久化重大缺陷——`flush()` 在 `commit()` 之前清空緩衝導致寫入失敗時整批數據靜默遺失，且 `dispose()` 與在途 `init()` 競態留下無人取消的 2s 刷盤 Timer 與未關閉的 DB handle。為此對方不得不疊加「失敗放回緩衝、連續失敗 5 次降級純內存模式、`_disposed` 狀態保護」等大量複雜邏輯。這再次強烈佐證了本專案 Anti-Feature #2「拒絕本機落盤」的英明決策。
- **無 GC 證明的離線記憶體洩漏分析災難（v2.0.0 實證）**：對方在 v2.0.0 將 `verifying -> leaked` 的 VM Service 依賴解除，在 release 包超時即判洩漏。這恰恰落入「沒有 GC 證明就盲目推測」的陷阱，在使用者暫停操作、Dart VM 尚未觸發 Full GC 時會引發海量假陽性誤報（notGCed 誤報），再度佐證本專案核心決策三（拒絕 In-App 記憶體洩漏分析）。
- **`NavigatorAction.remove` 與 Dart 3 窮盡性（v2.0.0 實證）**：對方直到 2.0.0 才將 `didRemove` 從 `pop` 糾正為 `remove`，並因 Dart 3 窮盡 switch 被迫發布 major 破壞性更新；而本專案從一開始即完整支援 `NavigatorAction.remove`。
- **FAB 拖動狀態管理與過度工程（v2.0.0 實證）**：對方懸浮按鈕因使用 AnimationController 吸附動畫卻未在重新拖動時 `removeListener`，導致監聽器洩漏與小球抖動爭搶；本專案斯巴達式的 `onPanUpdate` 直覺位移（54 行代碼）再次證明「簡潔永遠優於複雜的動畫」。
- **Zone 劫持的終局是死胡同（v2.1.0 實證 · `f6d567f`）**：zero_inspector_kit 預設透過 `runZonedGuarded` 包裹宿主 `runApp` 來攔截裸 `print()`，引發嚴重的 `Zone mismatch` 崩潰並撞斷第三方 APM。在 v2.1.0 對方新增 `enablePrintZoneCapture: false` 逃生艙，但預設值仍為 true；其官方單測（`test/print_zone_opt_out_test.dart:5-17`）自白無法在 `testWidgets` 下測試該分支，因為 `runApp` 會撞斷 Flutter 的 binding 不變式。這證明全局 Zone 劫持在架構與測試維度皆是死胡同。強化本專案堅持「零 Zone 侵入，只 chain `FlutterError.onError` + `PlatformDispatcher.instance.onError`，日誌走顯式 API 攝入」的架構定力。
- **VM Service AllocationProfile 的假精度與嚴重記憶體污染（v2.1.0 實證 · `1234e18`）**：對方在 v2.1.0 新增「類別分配直方圖」，手寫 JSON-RPC 呼叫 VM Service `getAllocationProfile`，暴露出三重致命缺陷：① **無 GC 觸發導致 New Space 海量假陽性**：為防主線程卡頓未傳 `gc: true`，導致短命臨時對象被誤報為「持續洩漏/記憶體暴增」；② **Shallow Bytes 冒充 Retained Bytes 欺騙**：`ClassHeapStats` 僅為淺層大小（Shallow Bytes），宣稱為保留大小（Retained Bytes）是技術失實的「假精度」；③ **巨量 JSON 解析嚴重污染記憶體**：在 UI Isolate 上解析 2MB~10MB+ JSON Payload，瞬間製造數萬個臨時 Map/List 物件與 GC 震盪，自身製造的分配量直接污染下一次記憶體觀測（極端觀察者效應）。印證本專案核心決策三（拒絕 In-App 偽洩漏追蹤，專業 Heap 分析回歸官方 DevTools）的正確性。
- **裸 OverlayEntry 堆疊地獄（v2.0.1 實證 · `91213c8`）**：zero_inspector_kit 將主面板作為裸 `OverlayEntry` 插入，當面板內調用標準 `showModalBottomSheet` 時，路由被渲染在面板下方遭遮擋；對方不反思不良架構，反而打補丁疊加第 2 套手寫裸浮層 `_ReplayEditorOverlay`（自行手寫 GestureDetector 遮罩、手動 `entry.remove()`、手動約束），引發焦點丟失與返回鍵失效。反觀本專案主面板採用標準 `PopupRoute`（`showGeneralDialog`），彈出視窗依標準 Navigator 堆疊自然壓頂與出棧，優雅消滅所有層級倒置問題。
- **輪詢儀表的下游止血補丁（v2.0.1 實證 · `a82bbc8`；2026-11-07 勘誤）**：對方用 `Timer.periodic` 驅動 500ms 採樣（`memory_inspector_service.dart:684`）與 3s native 輪詢（:610），idle 時每 500ms 新增一筆快照並重建浮層。修法不是拿掉輪詢，而是在下游手寫 27 欄位等值比較（`memory_snapshot.dart:361-388`），值沒變就 return（:739-742），另刪掉 3s 輪詢中多餘的 `notifyListeners`。這是 9.2 AF-3 觀察者效應的第一手實證。本專案的 `revision` 只在真實寫入時遞增（`ring_buffer.dart:41, 52, 66` → `inspector_registry.dart:16-19, 44`），idle 沒有事件就不會 bump，不需要任何 dedup 層。補丁本身又帶出新的語意錯誤（等距軸壓縮平台期、跳過告警檢查，見缺陷表）。原記「使用者未觸摸螢幕時背景攀升被完全忽略」不成立，已更正。
- **Release 零成本的正道 vs 正則篡改 `pubspec.yaml` 的邪道（v2.2.0 實證 · PR #124 / #125）**：zero_inspector_kit 直到 v2.2.0 才發現自身在 Release build 下無條件啟動全局攔截器、SQLite 資料庫與定時器；更荒謬的是，為了因為自身綁死 `sqflite` / 原生插件而無法被 Dart 編譯器 Tree-shake，對方竟發明了 `bin/build_inspector.dart` CLI，在建置前用正則表達式直接改寫宿主的 `pubspec.yaml`（插入 `dependency_overrides` 指向 noop 包並產生 `.inspector.bak`），一旦 CI 超時或開發者按下 Ctrl+C，宿主倉庫直接殘留損毀的 `pubspec.yaml`。反觀本專案：因核心純 Dart 且採顯式零件化掛載（`if (kDebugMode) inspector.attach()`），天然支援 Dart AOT Dead-Code Elimination（Tree-shaking），**不改動一行設定檔即可在停用時達成零執行期開銷**。
- **`HttpOverrides.global` 全域單例劫持與 SSL Pinning 災難（v2.2.0 實證 · PR #125）**：對方透過劫持全域唯一的 `HttpOverrides.global` 來攔截網路請求，結果在 v2.2.0 爆發與宿主自訂 `HttpOverrides`（如企業級 SSL Pinning 憑證釘選、自訂代理或安全 SDK）的三方覆蓋衝突——宿主在 `init()` 後設定 `HttpOverrides.global` 會讓 Inspector 失效，對方為此加了 `reinstallHttpOverrides()` 補丁；更致命的是，當呼叫 `stop()` 卸載時，若鏈路順序改變，竟會把宿主的 `HttpOverrides.global` 重置為 `null`，直接卸除產線的 SSL Pinning 防護！這再次證明全域單例劫持是毒藥，本專案堅持標準 `DioInterceptor` 管道注入才是真正正交且零副作用的設計。
- **多重匯出路徑的脫敏漂移與單一真相防線（v2.2.0 實證 · PR #125 → 啟發 §P43）**：對方在單筆匯出有做脫敏，卻在 v2.2.0 才發現 Session Archive 與 Bug Report 兩條匯出路徑漏呼叫 `redactBodyText` / `redactHeadersMap`。這啟發我們反向對齊本專案的 `diagnostic_report.dart` 與 `agent_prompt.dart` 兩條匯出管道，一舉揪出 `agent_prompt.dart` 漏對 `DatabaseEntry.data` 呼叫 `redactHeaders`、`diagnostic_report.dart` 漏輸出導航參數及私自重寫 `_routeLabel` 三處漂移（已立項為 §P43）。
- **會彈出的 UI 一律走 route（v2.0.1 實證 · `91213c8`）**：對方用 root `OverlayEntry` 取代 `showModalBottomSheet` 來解決疊放問題，代價是失去 route 語意：`InspectorReplayEditor` 多出 `onClose`／`Navigator.pop` 二選一的特殊情況（`inspector_replay_editor.dart:24-26, 156-157`），而且沒有 `PopScope`、沒登記到 Navigator（返回鍵會 pop 宿主 route、observer 也看不到，屬推論）。本專案的不變式：dashboard 與所有子視窗都走 route（`dashboard_modal.dart:36-42`、`export_report_sheet.dart:20-25`、`table_rows_view.dart:119-123`、`confirm_dialog.dart:19`），只有不需要返回語意的常駐浮層才用 `OverlayEntry`。**例外**：FAB 與 `LayoutInspectOverlay` 都屬於「不搶返回鍵」的常駐浮層，返回鍵照常交給宿主——除錯工具不改寫宿主的系統事件；這和批評對方並不矛盾，對方的問題是把需要返回語意的面板做成裸浮層，衍生出 `onClose`／`Navigator.pop` 二選一的特殊情況。`LayoutInspectOverlay` 剩下的缺陷是宿主換頁後選取過期，見 §Z1-16。
- **解析外部協定的 fixture 必須取自規格或真實錄製（v2.1.0 實證 · `1234e18`）**：對方 `class_allocation_entry_test.dart:17-33` 的 fixture 是照 parser 的假設手寫的，測試全綠，欄位卻和 vm_service 協定全部對不上（見缺陷表）。另外，「RPC 成功」不等於「資料有效」，成功回饋要以解析結果為準，「空結果」和「未載入」也要分成兩種狀態（對方 `hasAllocationProfile => isNotEmpty` 把兩者混在一起，`memory_inspector_service.dart:383`）。本專案 redaction 這類解析外部格式的測試是否用真實樣本，本次沒有查。
- **文件只能宣稱程式碼保證得了的事（v2.1.0 實證 · `f6d567f`）**：對方 README 宣稱 Zone「只為抓 print」、「dispose 全部可還原」、「release 會 tree-shake」，三者都和程式碼不符（見缺陷表）。本專案寫 Non-intrusive 清單（§Z4）時，凡提到 release 或還原行為都要指得出程式碼行；錯誤 hook 只能寫「只 chain、不取代，`detach()` 後仍保留（設計如此）」（`flutter_inspector.dart:97-99`、`uncaught_error_handler.dart:39-56`）。
- **寫死清單加手動 ref 造成發版漂移（v2.1.0 實證 · `af5a845` / `2282fc0`）**：對方的 ohos 同步 runbook 用寫死的目錄清單 `git checkout --theirs -- lib pubspec.yaml …`（AGENTS.md:166-167），清單外還有 AGENTS.md、tool/、website/ 等十餘項；README.md:128 寫死 `ref: ohos/v2.1.0`，每版都要手改（AGENTS.md:187）。`git diff --stat v2.1.0 origin/ohos/v2.1.0` 實測 `lib/` 有 6 個檔分岔（例如 `device_info.dart` 多出 ohos 分支），違反它自訂的不變式「其餘檔案與 main 相同」（AGENTS.md:150）；「衝突標記被 commit」屬推論，沒有實際發生。本專案用 `version_test` 自動檢查取代人工清單，正是為了避開這種模式（第 5 處缺口見 §Z1-17）。

### §Z6. 不借鏡（附撞到的裁決）

| 項目 | 理由 |
|:---|:---|
| ~~即時 FPS 數字、趨勢圖、閒置判定、記憶體儀表~~ | **2026-12-26 移出**，納入 §P47、§P48 |
| 低 FPS 告警、絕對門檻告警、用量著色 | 門檻因裝置與 build mode 而異，誤報會蓋過真正的錯誤；§P48 明列不做 |
| 只看 raster 相判定、~~依刷新率換算預算~~（2026-12-26 移出，§P47 採用）、shader warm-up 標籤、路由到首幀延遲、阻塞統計摘要 | 不回應 debug 誤報死因，或屬 §P20 子集／衍生值 |
| 洩漏追蹤、~~app 內自連 VM Service（手寫 JSON-RPC）~~（2026-12-26 部分移出：§P51 只讀 heap 用量，不判斷洩漏）、`obj.trackMemoryLeak()`、**離線超時推測洩漏 (v2.0.0)** | 核心決策三（leak_tracker 否決）；對方無 VM Service 超時判 leak 會產生海量 notGCed 誤報 |
| 跨 Session 本機持久化重試降級機制 (5 次失敗退回記憶體模式, v2.0.0) | AF#2；本專案本即 100% 純記憶體 RingBuffer，完全不需要承擔落盤帶來的複雜度與失敗降級負擔 |
| 原生 memory pressure 等級（EventChannel） | 須轉成 plugin，違反純 Dart 定位；切背景誤報改以 §Z1-5 純 Dart 解 |
| 告警持久化、資料驅動規則清單、時間軸 ALERT 軌道、頂部 toast | AF#2、AF#6、觀察者效應 |
| ±N 秒時間窗過濾 | 與已否決的 §D3 同形；agent prompt 的路由邊界回溯已是正確替代 |
| API mocking、重送前改寫參數 | AF#4；既有 replay 邊界。**(v2.0.1 佐證)** 對方為了 `InspectorReplayEditor` 與 `InterceptorRulePanel`，在一個 patch 版內又修了疊放順序和小螢幕／橫屏溢出（`91213c8`），維護成本持續累積（推論） |
| 請求併發瀑布圖、sparkline、CSV 匯出、依 host 篩選 chip | 偏 profiler 方向；單一來源表格違反鏈推斷；keyword 已涵蓋 |
| 依嚴重度分層淘汰、master switch、分頁錯誤邊界、執行期 dispose、provider 層 keyword 過濾、崩潰時寫快照、逐幀合併通知、值未變即不通知的閘門（`a82bbc8` 類比，含 clear 空 buffer 早退、等值 add 去重；前者讓 `onMutate` 契約多一個特殊情況，後者刪掉重複事件這個排查證據）、延後初始化重試 | 撞不變式 #1／#2、§P2、§P23、§D4 不排程表形狀②，或吞錯 |
| Redaction 擴充：URL query 遮蔽、pattern 式憑證 header、log 文字中的 Bearer／JWT、JSON body 依 key 遞迴遮蔽、遮蔽失敗回傳全遮蔽占位 | §D5 經 2026-10-16 重新檢視**維持不排程**。若日後重開，優先序為 URL query > 補固定的常見憑證 header set（`proxy-authorization`、`x-auth-token`、`x-csrf-token` 等）> 只取 Bearer／JWT 兩條 regex；body 遮蔽即使重開也不建議（成本高、最妨礙排查） |
| 把 network buffer 匯出成 HAR 1.2 | AF#3（2026-10-16 修訂後不再保留 HAR 匯出）；結構化匯出走 §P9 JSON |
| 網絡請求跨 session 落盤回放 (`enableNetworkReplay`) | 撞 Anti-Feature #2。歷史與實時請求混排易誤判，落盤需維護複雜的 ID 去重與資料庫遷移，拖慢啟動 |
| 專用第三方異常轉發回調 (`onErrorReport`) | 既有基建已透明 chain `FlutterError.onError`，Sentry/Crashlytics 原生即可收到，中途多開轉發通道會造成重複上報並遺失原始堆疊 |
| 原生 stdout/stderr 管道劫持 (`dup2`) | 違反 100% 純 Dart 原則；有 Darwin 64KB 緩衝區耗盡導致全進程卡死的極高風險（對方已於 v2.0.0 徹底移除） |
| MaterialApp 根組件代構 (`runAppWithInspector`) | 侵入宿主根組件、破壞屬性傳遞、阻斷 Navigator 2.0 / GoRouter（勘誤：對方 v2.0.0 實際移除的是死代碼 `runInspectorApp`，`runAppWithInspector` 仍殘留） |
| Class Allocation Histogram (類別分配直方圖) / VM Service `getAllocationProfile` (v2.1.0) | 撞 Anti-Feature #1 與 #9；shallow bytes 冒充 retained bytes 假精度；未經 GC 產生海量短命對象誤報；解析 2MB~10MB+ JSON-RPC 回傳造成 Dart Heap 嚴重自我污染與 GC 擾動；**(v2.1.0 補)**「按需、不輪詢」只解決了輪詢這一點：release／Web 沒有 VM Service 可連（核心決策三：絕不引入 `vm_service`），單點快照進不了 `mergedTimeline`、對鏈推斷沒有價值（和 §P25 同一死因）；而且解析欄位與協定不符，實際恆空（見缺陷表） |
| Replay Editor 裸 OverlayEntry 浮層 (`_ReplayEditorOverlay`, v2.0.1) | 壞品味補丁。因主面板為裸 OverlayEntry 遮擋 ModalBottomSheet，疊加第 2 套裸浮層導致層級混亂、焦點丟失與返回鍵失效；本專案以標準 PopupRoute (showGeneralDialog) 自然入棧 |
| 全域 Zone print 捕獲及其 opt-out 旗標 (`enablePrintZoneCapture`, v2.1.0) | 侵入全域 Zone 鏈，引發 Zone mismatch 崩潰；官方單測自承無法在 `testWidgets` 下測試該分支；本專案堅持零 Zone 侵入，日誌走顯式 API 攝入；對方 `onError`（`zero_inspector_kit.dart:546-559`）不往下游轉發，和本專案 README.md:843「Errors are never swallowed」衝突。本專案的預設就是對方 opt-out 之後的狀態（README.md:841），不需要這個旗標 |
| 記憶體快照閒置跳過 (`a82bbc8`, v2.0.1) | 治標不治本：500ms 定時器照常喚醒，只在下游用 27 欄位等值比較抵銷重建；在按索引等距的趨勢圖上還會壓縮閒置平台期，並連帶跳過告警檢查。本專案沒有輪詢，不存在 idle 重建（9.2 AF-3） |
| CLI 腳本正則改寫宿主 `pubspec.yaml` 切換 noop 包 (`bin/build_inspector.dart`, v2.2.0) | 極端脆弱的邪道設計。以正則表達式硬改宿主 `pubspec.yaml` 注入 `dependency_overrides` 並留 `.inspector.bak`，中斷建置即污染宿主倉庫；本專案採顯式零件化掛載，天然支援 Dart AOT Tree-shaking |
| 全域 `HttpOverrides.global` 劫持與 `reinstallHttpOverrides()` 補丁 (v2.2.0) | 違反純 Dart 與 Web/WASM 相容性（強綁 `dart:io`），且與宿主 SSL Pinning / 企業代理發生三方搶奪，`stop()` 時更會將宿主 `HttpOverrides.global` 抹除為 `null`；本專案堅持標準 `DioInterceptor` 注入 |
| 雙平台 EOL normalizer 腳本（`tool/normalize-eol.ps1` 26 行，加上依賴 perl 的 `.sh` 42 行，`bb1a35f` / `c1cc24b`, v2.1.0） | 本專案 index 全為 LF（`git ls-files --eol` 沒有 crlf），問題不存在。日後若要防範，一行 `.gitattributes` 加 `git add --renormalize .` 就夠（見 §Z4）。腳本的副檔名白名單要和 `.gitattributes` 分開維護，上游兩份清單已經漂移；上游 `.pubignore` 也沒排除 `tool/`，腳本會隨套件發到 pub.dev |
| OpenHarmony 原生分支 `ohos/v*` 與同步 runbook（`af5a845` / `2282fc0`, v2.1.0） | 本套件自身不是 plugin，`lib/` 沒有原生碼（pubspec 沒有 `plugin:`），平台差異只靠 io/web 條件匯出（`share_text.dart`、`network_notifier.dart`）。剩下的原生依賴（`share_plus`、`flutter_local_notifications`）照 §9.4 解耦，不另開平台分支。平行分支只會讓每次 release 多出 merge、救目錄、改 README ref 的人工步驟（在 CLAUDE.md §4 的 4 處之外再加）。本文件 2026-11-04 更新紀錄第 ④ 點已有相關敘述 |

---

## 🌐 第九部分：Flutter In-App 除錯工具開源生態全景調研重點（2026-10-31 建立 · 2026-11-07 追蹤更新）

> **來源報告**：獨立全景報告 `2026-10-31-inspector-ecosystem-research.md`（785 行）**未入庫**，repo 內查無此檔、git history 亦無紀錄；本部分即為現存唯一的調研摘要（2026-11-07 完成全部 39 個所涉套件之最新版本二次核對與更新）。
>
> **調研對象**：全面盤點 pub.dev 與 GitHub 上 12 大主流 In-App 除錯與診斷工具族群：
> 1. **日誌與異常**：`talker_flutter` (v5.2.0)、`f_logs` / `flutter_logs`、`logger` (v2.8.0)
> 2. **網路檢查**：`alice` 系列 (`alice` v2.0.0, `alice_lightweight` v3.11.0, `nirikshak`)、`chucker_flutter` (v1.9.2)、`requests_inspector` (v5.5.1)
> 3. **UI 與系統工具**：`flutter_ume`、`pluto_inspector` / `ispect` (v7.2.0, `ispect_layout`)、`flutter_flipperkit`、`cr_file_saver` / `cr_logger`、`leak_tracker` (v11.0.2)
> 4. **綜合基準**：`zero_inspector_kit` (v2.3.0 基準) vs `flutter_inspector`
>
> **核心結論**：多數開源除錯工具在長期維護中衰敗或引發災難，並非功能不足，而是**缺乏克制力**——陷入「單體全家桶原生綁定」、「本地資料庫落盤導致 I/O Jank」與「入侵性 Mocking 篡改請求」三大通病。`flutter_inspector` 的微核心約束（100% 純 Dart、純記憶體 RingBuffer、零輪詢、離散事件統一時序軸、Release/WASM 相容）在本次生態對比中獲得了壓倒性的架構驗證。

### 9.1 12 大工具族群橫向技術對比矩陣

| 工具名稱 / 家族 | 主要定位類別 | 100% 純 Dart | 原生 Plugin 依賴 | 儲存機制 / 淘汰演算法 | 定時輪詢開銷 | 因果時序軸 | Web / WASM 相容性 | Linus 品味評級 | 處置策略 |
|---|---|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| **`talker_flutter` (v5.2.0)** | 日誌與狀態全家桶 | 🔴 否 | `share_plus`, `path_provider` | 記憶體 List (`removeAt(0)`) | 🟢 無 | 🟡 僅自身 Log+Net | 🟡 需降級 | 🟡 湊合 | 借鏡 UI 標籤互動；拒絕全家桶原生綁定 |
| **`alice` (原版 v2.0.0)** | HTTP 檢查器 | 🟡 核心拆離通知 | 拆出 `alice_notification` | 記憶體 List / ObjectBox | 🟢 無 | ⚪ 無 (純網路) | 🔴 不相容 | 🟡 湊合 | v2.0.0 拆離通知插件印證 §9.4；借鏡區塊複製 |
| **`alice_lightweight` (v3.11.0)** | 輕量 HTTP 檢查 | 🟢 是 | 零原生依賴 | 記憶體 List / Stream | 🟢 無 | ⚪ 無 (純網路) | 🟢 相容 | 🟡 湊合 | v3.11.0 僅維護性修補（iOS 26 分享），功能為本 kit 子集 |
| **`chucker_flutter` (v1.9.2)** | HTTP 檢查器 | 🔴 否 | `shared_preferences` 等 | **`SharedPreferences` (全量 JSON)** | 🔴 刷盤 I/O | ⚪ 無 (純網路) | 🟡 受限 | 🔴 垃圾 | **堅決拒絕 (儲存反模式，每次寫入 141ms Jank)** |
| **`requests_inspector` (v5.5.1)**| 網路與 Mocking | 🔴 否 | `shake` (`sensors_plus`) | 記憶體 List (上限 100) | 🟢 無 | ⚪ 無 (純網路) | 🔴 不相容 | 🟡 湊合 | 肯定多協定與 Multipart 排查價值；堅決拒絕 Mocking 越界 |
| **`flutter_ume`** | 插件化 DevTools | 🔴 否 | `device_info_plus` 等 | 各插件自行維護 State | 🔴 輪詢 VM Service | ⚪ 無 (插件孤立) | 🔴 依賴斷裂 | 🔴 垃圾 | **堅決拒絕整體架構 (官方已歸檔廢棄)** |
| **`ispect` (v7.2.0)**| UI 測距與診斷 | 🟢 是 | 零 (分模組純 Dart) | 純記憶體暫態集合 | 🟢 點擊事件 | ⚪ 獨立 UI 探測 | 🟢 支援 | 🟢 好品味 | **採納** 雙點標尺測距 (§P36)、觸控放大鏡 (§P37)；~~敏感鍵防誤殺 (§P45)~~（❌ 2026-12-05 已否決） |
| **`flutter_flipperkit`**| 桌面端橋接器 | 🔴 否 | C++ 本地動態庫, JNI | Socket 跨進程推播 | 🔴 序列化開銷 | ⚪ 依賴桌面端 | ❌ 完全不相容 | 🔴 垃圾 | **堅決拒絕 (Meta 官方已廢棄淘汰)** |
| **`f_logs` / `flutter_logs`**| 離線日誌儲存庫 | 🔴 否 | `path_provider`, Java/Swift | **Sembast / SQLite / 檔案** | 🔴 磁碟 I/O | ⚪ 無 (純日誌流) | ❌ 不相容 | 🔴 垃圾 | **堅決拒絕 (磁碟落盤導致 I/O 阻塞與壞庫)** |
| **`cr_file_saver` / `cr_logger`**| 檔案落盤與日誌 | 🔴 否 | MediaStore / 外部儲存權限 | 實體檔案寫入 | 🟢 無 | ⚪ 無 (純日誌流) | ❌ 不相容 | 🔴 差 | **堅決拒絕 (申請外部儲存敏感權限)** |
| **`logger` (v2.8.0)** | 控制台日誌格式化 | 🟢 是 | 零 (僅 `clock`, `meta`) | 無狀態 (純 Output 流) | 🟢 無 | ⚪ 無 (純字串輸出) | 🟢 完美相容 | 🟢 好品味 | 維持 Adapter 輕量轉譯；補齊 ANSI 洗滌 (§P32) |
| **`leak_tracker` (v11.0.2)** | 官方記憶體分析 | 🟡 框架緊密 | 零原生 (但依賴 vm_service) | 6 個無界生命週期集合 | 🔴 forceGC Jank | ⚪ 無 | ❌ Web 恆為 null | 🔴 In-App 垃圾 | **堅決拒絕 In-App 內建整合 (維持核心決策三)** |
| **`zero_inspector_kit` (v2.3.0)**| 全功能除錯套件 | 🟡 混合 | `sqflite`, `shared_pref` | SQLite 落盤 + 記憶體暫存 | 🔴 4 個定時 Timer | 🟡 粗糙 Timeline | ❌ 不相容 | 🔴 垃圾 | 避開其快取凍結、刷盤掉資料、正則改寫 `pubspec.yaml` 與 `HttpOverrides` 衝突等缺陷 |
| **`flutter_inspector`** | **因果排查診斷核心** | 🟢 **核心純 Dart** | 🟡 **現況外圍相依（推進零原生）**：過渡依賴 `share_plus` / 通知（Web 隔離；已訂定解耦路線圖） | **斯巴達式 `RingBuffer(500)`** | 🟢 **零輪詢定時器** | 🟢 **4 源歸併統一因果軸** | 🟢 **完美相容 (含 WASM)** | 🟢 **好品味** | **架構標竿基準線** |

### 9.2 十大反模式拒絕清單 (Anti-Features Catalog, AF-1 ~ AF-10)

調研正式確立 10 項開源社群常見的過度工程與架構反模式，堅決不予採納：

1. **AF-1：除錯日誌本機 SQLite / 磁碟全量落盤**
   * *實證*：Chucker 每次 API 寫入 SharedPreferences 耗時 141ms 導致 8~17 幀卡頓；`zero_inspector_kit` 刷盤競態掉整批資料。
   * *邊界*：**In-App Inspector 是「暫態互動即時排查工具」，不是「事後死因遙測 APM」**。進程遭遇系統斬殺 (LMK / SIGKILL) 時非同步落盤隊列根本來不及寫盤；事後遙測應恪守邊界交由線上 APM（Sentry / Crashlytics）負責。
2. **AF-2：核心執行期強綁定原生 Plugin 外掛**
   * *實證*：引入 `path_provider`、`sensors_plus` 等原生外掛直接深植於核心執行期，導致 Flutter SDK 升級時 Gradle/CocoaPods 頻繁編譯衝突，破壞 Web/WASM 相容性。
3. **AF-3：常駐定時器輪詢系統指標 (`Timer.periodic`)**
   * *實證*：背景輪詢造成觀察者效應（除錯器自身重繪干擾 App 幀率）與背景耗電。堅持全事件被動驅動。
4. **AF-4：全樹遞迴遍歷與狀態修改 (State Inspector)**
   * *實證*：全樹漫遊記憶體代價高，在 Release 模式下因缺少 `debugCreator` 直接崩潰。本專案以 §P31 點選探測 (Tap-to-Inspect) 完勝。
5. **AF-5：入侵性全域硬體手勢監聽 (如搖一搖呼出)**
   * *實證*：強依賴加速度計外掛，背景持續喚醒，且易與宿主業務手勢衝突。
6. **AF-6：In-App API Mocking 與動態請求改寫 (Stopper)**
   * *實證*：在單一 UI Isolate 中暫停非同步 Future 等待 Modal 點擊，一旦使用者切換頁面或發生死鎖，宿主業務網路請求永久掛死。除錯器必須是「純被動觀測者」。
7. **AF-7：出站網路請求強行注入自定義標頭**
   * *實證*：注入 `x-inspector-request-id` 撞斷後端 HMAC 簽名與 Web CORS 預檢。
8. **AF-8：任意覆蓋/未配對還原全域 Hook**
   * *實證*：Teardown 還原順序錯誤會將宿主原有回調置換為死回調，徹底癱瘓 Crashlytics。堅持「錯誤 hook 為 app-scoped，只 chain、不 restore、不 teardown」。
9. **AF-9：手寫 JSON-RPC 連線 Dart VM Service 猜測洩漏**
   * *2026-12-26 範圍澄清*：本條禁止的是「猜測洩漏」。§P51 連 VM Service 只讀 heap 用量，不做洩漏判定，不在此限。
   * *實證*：Release 模式下 VM Service 預設關閉；無 GC 證明等待超時即判洩漏會引發海量 notGCed 假陽性誤報。
10. **AF-10：侵入式代構 `MaterialApp` 根元件**
    * *實證*：以 `runAppWithInspector` 劫持根元件會遺漏 SDK 新增屬性，並直接撞斷 Navigator 2.0 / GoRouter。堅持純 Observer 零件化注入。

### 9.3 資料結構與效能基準實證 (Benchmark Evidence)

針對儲存與淘汰機制的微基準測試（見 `test/benchmark_storage_test.dart`）：
* **純記憶體 `RingBuffer(500)`**：指針循環覆寫，寫入 500 筆僅耗時 **125 µs (0.125 ms)**。
* **`talker_flutter` 式 `List.removeAt(0)`**：前端刪除迫使後續元素指針全部平移，寫入 5,000 筆耗時 3 ms（比 RingBuffer 慢約 8 倍）。
* **`chucker_flutter` 式全量 SharedPreferences 序列化落盤**：寫入 500 筆網路資料耗時高達 **141 ms**，在單一 UI Isolate 中引發 8~17 幀卡頓！

### 9.4 外圍原生依賴解耦演進路線圖 (Peripheral Plugin Decoupling Roadmap)

本專案以 Linus 模式進行自我審查，坦誠面對自身現況：`pubspec.yaml` 現存有外圍輔助插件 `share_plus` 與 `flutter_local_notifications`（雖然 Web 端已透過條件編譯隔離）。為徹底消除雙重標準，達成 100% 純 Dart 的微核心定位，確立兩階段解耦路線：

> **📌 2026-11-07 版本約束與生態實證補記**：
> 1. **`flutter_local_notifications` v23.0.0 升級阻斷分析**：經查 `flutter_local_notifications` 最新 **v23.0.0** 已將環境下限強行拉高至 **Dart `>=3.12.0` / Flutter `>=3.44.0`**（且 v22.0.0 亦拉高 Android compileSdk / Kotlin 下限），與本套件 `pubspec.yaml` 承諾的廣泛相容下限（`sdk: '>=3.10.0 <4.0.0'`、`flutter: '>=3.10.0'`）正面衝突。若貿然升級將直接破壞 Flutter 3.10 ~ 3.41 宿主專案的解析（違反 Never break userspace）。因此 **v2.x 週期內嚴格鎖定維持 `^21.0.0`**。
> 2. **`alice` v2.0.0 的同路印證**：`alice` 在最新 v2.0.0 同樣因 `flutter_local_notifications` 的原生編譯與版本束縛，決定將通知模組自核心剝離為獨立的 `alice_notification` 套件——直接驗證了下方 Phase 2 解耦路線的正確性。

1. **Phase 1（近期 v2.9.0）**：
   - 實裝純 Dart 剪貼簿安全封裝（`safeCopyToClipboard`，§P35）與 Web Data URI 導出；
   - 原生分享降級為可選路徑：若無原生環境，預設一鍵寫入剪貼簿，提供零報錯體驗。
2. **Phase 2（次版 v3.0.0 破壞性架構淨化）**：
   - 自根目錄 `pubspec.yaml` 徹底移除 `share_plus` 與 `flutter_local_notifications` 依賴；
   - 採用 **Host Callback Injection（宿主回調注入）**：
     ```dart
     FlutterInspector.init(
       onShareText: (context, text) => Share.share(text), // 宿主自行決定是否接入原生 share_plus
     );
     ```
   - 或提供獨立外圍適配套件 `flutter_inspector_share_bridge`。核心套件達成名實相符的 **0 原生外掛、0 Gradle、0 CocoaPods、0 原生權限**！

### 9.5 借鏡提案與優先序矩陣索引

本次生態調研與 zero_inspector_kit v2.3.0 / 39 個第三方套件深入對齊所提煉出的 14 項具體借鏡與打磨提案（§P32 ~ §P45），已全數登錄於本文件之「Tier 4 · 打磨清單」與規格章節中：
- **第一優先（即刻落地 · Trivial~Low / High ROI / 穩定性與發版基石）**：§P32 (ANSI 跳脫碼濾除)、~~§P33 (FormData 摘要化)~~（✅ PR #243 已完成）、~~§P34 (串流安全佔位)~~（✅ PR #245 已完成）、**§P42 (Overlay 根層解析與 NavigatorKey 自動退回，修復根組件掛載靜默失敗)**、**§P43 (診斷報告與 Agent Prompt 匯出管道單一真相對齊，修復 DB 脫敏遺漏與導航參數/標籤漂移)**、**§P44 (`.pubignore` 發版 Tarball 瘦身與本機產物洩漏防護)**、~~§P45 (路由參數敏感鍵遮蔽 `isSensitiveRoutingKey` 排除布林與效期元數據誤殺)~~（❌ 2026-12-05 已否決，維持單一布林開關）、~~§P39 (Dio 攔截器 Fail-Safe 防護)~~（✅ PR #237 已完成）
- **第二優先（近期排程 · Low / High UX）**：~~§P35 (細節區塊一鍵複製)~~（✅ PR #266 已完成）、~~§P38 (純 Dart 環境快照)~~（✅ PR #268 已完成）、§P40 (呼叫堆疊智慧折疊；🟡 主體已由 §P19 完成，僅剩 0 行 fallback)、~~§P41 (篩選標籤動態數量徽章)~~（✅ PR #239 已完成）
- **第三優先（次版規劃 · Medium / Advanced UI）**：~~§P36 (雙元件間距標尺與像素測距)~~（✅ PR #233 已完成）、~~§P37 (高精準度觸控放大鏡)~~（✅ PR #231 已完成）
- **2026-12-26 新增**：§P47 ~ §P51（FPS、記憶體、深色儀表板、接回因果鏈、Dart heap）規格見第十部分。

---

## 🚀 第十部分：效能監控與儀表板改版開發計劃（2026-12-26 新增）

> **裁決**：使用者於 2026-12-26 決定把 FPS 與記憶體監控納入開發，並參照 zero_inspector_kit 的顯示風格調整儀表板。這推翻 AF#1 對「FPS 追蹤、掉幀率、記憶體用量」的否決。AF#1 其餘部分（洩漏追蹤、類別分配直方圖）與核心決策三不變。
>
> **比對基準**：zero_inspector_kit v2.4.0（2026-11-08 發布，截至 2026-12-26 上游沒有更新的 commit）對 flutter_inspector_kit v3.1.0（`ee6e5d5`）。
>
> **查證方式**：讀 v2.4.0 原始碼與 4 張官方截圖（FPS、Memory、Network、Logs）、我方 `lib/`、Flutter 3.47.8 SDK 原始碼；對比度以 WCAG 公式計算。**沒有在實機上跑過對方 app，也還沒量過 §P47／§P48 的取樣成本**，未量的項目列在 10.4 實測閘門。
>
> **授權**：對方為 MPL-2.0，本套件為 MIT。只參考設計方向，不複製檔案，色票自訂。

### 10.1 核心判斷

✅ **值得做，但只借「看得到什麼」與「長什麼樣子」，不借量測方式。** 對方的官方截圖就能看出原因：

| 主題 | 對方截圖／程式碼顯示的問題 | 我方做法 |
|:---|:---|:---|
| FPS | `fps.png`：畫面靜止時顯示 **FPS 4、Jank Rate 37.8%（28/74 幀）**。這些幀有一部分來自面板每 500ms 重繪自己，而且面板蓋在宿主上，此時量到的本來就不是宿主 | 儀表板關閉時記錄，開啟時停止記錄並回看剛才的數據 |
| 記憶體 | `memory.png`：同一刻 **Process RSS 719.6 MB，Physical Footprint 442.5 MB**，相差約 63%。只寫「Memory」會讓人拿錯數字 | 標籤寫明量的是什麼（RSS、RSS anon + swap、Image cache），不顯示籠統的「Memory」 |
| 記憶體趨勢圖 | 按索引等距繪製，且填色多邊形畫錯（從左上角斜切到右下角） | X 軸用真實時間，沒有取樣的時段留空 |
| 樣式 | 選中分頁白字配 teal 底，對比 **2.48:1**；提示字 `#5E6773` 配卡片底 **2.85:1**，都低於 WCAG AA 的 4.5:1 | 採用同樣的石墨底加單一 teal，但色票全部通過 4.5:1 |

樣式改版還順帶修一個現有問題：我方 `ThemeColor` 是固定色，卻疊在宿主主題上。以 Material 3 預設淺色底（`#FEF7FF`）計算，警告橘 `#FF9800` 只有 2.05:1，灰字 `#9E9E9E` 只有 2.55:1。改用固定深色底之後，前景與背景都由套件決定，不再受宿主主題影響。

### 10.2 功能差異總表

**對方有、我方沒有**

| 功能 | 判定 | 說明 |
|:---|:---:|:---|
| FPS、掉幀率、FPS 趨勢 | ✅ §P47 | 量測定義重做 |
| 行程記憶體用量與趨勢 | ✅ §P48 | 純 Dart 取得，不需原生 plugin |
| ImageCache 水位 | ✅ §P48 | 取代 §P25。「清除快取」按鈕不做，那會改變宿主狀態 |
| 深色儀表板、圖示分頁、擷取狀態列 | ✅ §P49 | |
| 依錯誤簽章聚合的 Errors 分頁 | 🔁 已有提案 | 沿用 §Z4「Console 錯誤聚合」，不另開分頁 |
| UI 執行緒阻塞 watchdog（100ms 心跳） | ❌ | 維持 §P20 選項 C 的否決：需要常駐 Timer。有產幀的阻塞已由 700ms 凍結幀事件覆蓋 |
| Dart heap 用量、手動 GC | ✅ §P51 | 只能走 VM Service，release 沒有數值 |
| 類別分配直方圖 | ❌ | AF#1 與 §Z6：shallow bytes 冒充 retained bytes，且單次回傳數 MB 的 JSON |
| 洩漏追蹤 | ❌ | 核心決策三 |
| Android PSS、iOS `phys_footprint`、裝置可用記憶體 | ❌ | 需要原生 plugin，違反純 Dart 定位 |
| Log tag 篩選、regex 搜尋 | ❌ 不排程 | `LogEntry` 沒有 tag 欄位；關鍵字加等級過濾已夠用，目前沒有回報需求 |
| Widget tree、告警規則、SQLite 落盤、API mocking、HAR／瀑布圖 | ❌ | AF#8、AF#2、AF#4、AF#3，理由見 §Z6 |

> **勿被文件誤導**：對方 `pubspec.yaml` 的截圖說明寫資料庫頁可「run SQL queries and edit rows」，但 v2.4.0 的 `database_viewer.dart` 與 `database_provider.dart` 只有瀏覽與關鍵字搜尋，沒有 SQL 輸入，也沒有列編輯。這不算我方缺口。

**我方有、對方沒有**（改版時不可退化）：點過濾結果跳回完整時間軸、當前路由堆疊推演、點選元件量測與間距標尺／放大鏡、書籤、WebView 觀測橋接、Agent Prompt 匯出、鍵值儲存編輯、Web／WASM 支援。

**v2.3.0 → v2.4.0 增量**：只有一個 commit（`be53083`），內容是匯出遮蔽與停用開關的修補。逐項反查我方：

| 對方修正 | 我方狀況 |
|:---|:---|
| 非 `const` 的 `String.fromEnvironment` 執行時恆為空字串，停用開關從未生效 | 不受影響，`lib/` 沒有使用 `fromEnvironment` |
| `HttpOverrides` 重複包裝，同一請求記兩次 | 不受影響，`installHttpClientCapture` 有 `_installed` 守衛 |
| 遮蔽 URL fragment 的 token、`user:pass@host`、JSON 值內的 Bearer／JWT | 我方沒有做，屬 §D5「不排程」範圍，維持原判 |

### 10.3 共同設計決策

FPS 與記憶體共用同一套資料結構與接線，先把規則定下來：

| # | 決策 | 為什麼 | 否決的替代方案 |
|:---:|:---|:---|:---|
| 1 | 新增第三類資料「**取樣型**」：每秒一筆 `PerformanceSample`，存進獨立的 `RingBuffer(300)`，不給 `onMutate` | 取樣不是事件。進時間軸會洗版，觸發 `revision` 會讓儀表板每秒重建 | 新增第五個 `TimelineSource`（撞 AF#6）；寫成 log（300 筆就擠掉六成 buffer） |
| 2 | **不加 Timer**：取樣掛在 `SchedulerBinding.addTimingsCallback` 上，有產幀才取樣 | 畫面靜止或 App 在背景時沒有幀，自然停止，不需要生命週期判斷。AF-3 繼續成立 | `Timer.periodic`（對方光記憶體就有 4 個） |
| 3 | 儀表板或排版檢視層開啟期間的幀不計入 | 否則量到的是除錯工具自己。以每幀的 `rasterFinishWallTime` 判斷是否落在開啟區間，不看 callback 送達時間：release 約每 1 秒才送一批 | 開著面板即時更新（對方的做法，截圖已證明數字失真） |
| 4 | 一個旗標 `capturePerformanceMetrics`（預設 `false`）、一個 Performance 分頁，**排在最後一格** | 兩者共用時間軸，才看得出掉幀與記憶體上升是否同時發生。放最後，既有 `openDashboard(initialIndex:)` 的索引完全不動 | 擴充既有 `capturePerformance`（既有使用者升版後會多出分頁）；FPS 與 Memory 各一個分頁 |
| 5 | 分頁只在進入時讀一次，不訂閱取樣器，也不放重新整理鈕 | 依決策 3，開啟期間不會有新樣本，重新整理沒有東西可讀。開啟前最後不到 1 秒的數據可能晚一步送達，切走再切回即可看到 | 讓分頁訂閱取樣器即時重繪 |
| 6 | `dart:io` 只出現在 `_io.dart`，走條件匯出 | 不變式 #4，保住 `is:wasm-ready` | 直接 import `dart:io` |

```dart
/// 約一秒的效能取樣。不是事件，刻意不實作 TimestampedEntry，
/// 讓它在型別上就進不了 mergedTimeline。
class PerformanceSample {
  final DateTime timestamp;      // 視窗內最後一幀的牆上時間
  final int frameCount;
  final int jankCount;
  final Duration activeTime;     // 實際在產幀的時間，FPS 的分母
  final Duration worstFrame;     // 視窗內最大的 totalSpan
  final int? rssBytes;           // null = 此平台讀不到，不是 0
  final int? anonPlusSwapBytes;  // 只有 Android 有值
  final int imageCacheBytes;
  final int? heapUsedBytes;      // §P51；release、Web 與連不上時為 null
}
```

### §P47 FPS 監控 (Frame Rate Monitor) — 待辦

> **痛點**：使用者說「這頁捲起來很卡」時，時間軸上只看得到 700ms 以上的凍結幀，介於 16ms 與 700ms 之間的持續掉幀完全沒有紀錄。

* **量測定義**（逐幀計算，每批 timings 都要走完整個 list）：
  - 預算 `budget = 1 秒 / refreshRate`；`refreshRate <= 0` 時以 60 計。
  - **掉幀**：`buildDuration > budget || rasterDuration > budget`。這是 `addTimingsCallback` 文件給的定義；用兩者相加或 `totalSpan` 會把管線延遲誤算成掉幀。
  - **產幀時間**：`gap = 本幀 vsyncStart − 前一幀 rasterFinish`。`gap <= 100ms` 視為連續，加上兩幀 `rasterFinish` 的間隔；否則視為閒置後的第一幀，只加 `max(totalSpan, budget)`。
  - **FPS = frameCount / activeTime**。閒置時間不進分母，靜止畫面不會變成低 FPS；900ms 的單幀會完整計入，不會被當成閒置（對方「1 秒內 ≤ 4 幀即閒置」的規則正是漏在這裡）。
  - `worstFrame` 取 `totalSpan`。UI 執行緒在兩幀之間被同步工作卡住時，build 與 raster 都可能在預算內，掉幀數不會增加，但 `totalSpan` 會變大、FPS 會下降，所以三個數字要一起看。
  - 100ms 為初始值，在 10.4 的閘門 G4 校正。
* **不寫進時間軸**：AF#1 當年的死因是 debug build 的假掉幀洗版時間軸。本項的數字只留在 Performance 分頁，時間軸仍只收既有的 700ms 凍結幀事件。
* **Debug build 提示**：`kDebugMode` 時分頁頂端固定顯示「Debug build：幀耗時偏慢，掉幀率只適合前後比較，請以 profile／release 判讀」。
* **先決條件**：§Z1-14 的 `_dashboardOpen` 旗標。它原本是「重複開啟儀表板」的 bug 修正，這裡同時是決策 3 的資料來源，先獨立修掉。
* **Web**：`FrameTiming` 可用，但 `rasterFinishWallTime` 不是 epoch（引擎以 `performance.now()` 填值），退回 `DateTime.now()`，決策 3 也改以送達時間判斷；最後一批要等下一幀才會送出。
* **破壞性**：零。旗標預設關閉，不改 `PerformanceHandler`；SDK 允許多個 callback 各自註冊。
* **寫入路徑**：`lib/src/models/performance_sample.dart`（新）、`lib/src/core/performance_sampler.dart`（新）、`lib/src/ui/dashboard/tabs/performance_tab.dart`（新）、`lib/src/core/flutter_inspector.dart`、`lib/src/ui/dashboard/dashboard_modal.dart`。
* **驗收**：
  1. 單測以合成 `FrameTiming` 覆蓋：連續 60fps、閒置 30 秒後單幀、單幀 900ms、一批混合正常與超標幀、`refreshRate` 為 0。
  2. 儀表板開啟期間的幀不產生樣本。
  3. 旗標關閉時不註冊 callback，也沒有 Performance 分頁。
* **Effort**：medium ｜ **排查價值**：⭐⭐⭐⭐

### §P48 記憶體監控 (Process Memory & Image Cache) — 待辦（取代 §P25）

> **痛點**：時間軸只有 OS 發出的 `Memory pressure`，它來的時候已經太晚，也看不出是逐頁累積還是單一大圖造成。

* **推翻的前提**：2026-09-08 的評估以「本套件刻意從不引入 `dart:io`」與「anonymous RSS + swap 沒有 in-app API」否決。前者已過期：`http_client_capture_io.dart` 已在條件匯出的 `_io` 側使用。後者就「沒有官方 API」而言仍正確，但 Android 的 `/proc/self/status` 有 `RssAnon` 與 `VmSwap` 欄位（已在 Android 17 模擬器的 shell 行程確認欄位存在，app 沙箱內待 G1 驗證）。
* **資料來源**：

| 數值 | 來源 | Android | iOS | 桌面 | Web |
|:---|:---|:---:|:---:|:---:|:---:|
| Process RSS | `ProcessInfo.currentRss` | ✅ | ✅ | ✅ | — |
| 行程啟動以來峰值 | `ProcessInfo.maxRss` | ✅ | ✅ | ✅ | — |
| RSS anon + swap | `/proc/self/status` 的 `RssAnon + VmSwap` | ✅ | — | — | — |
| Image cache | `PaintingBinding.instance.imageCache` | ✅ | ✅ | ✅ | ✅ |

```dart
// process_memory.dart 條件匯出 _io / _web，兩側簽章必須一致（不變式 #4）
({int rss, int peakRss, int? anonPlusSwap})? readProcessMemory();
```

* **取樣時機**：每批 timings 到達時讀取，距上次不滿 1 秒就跳過。`maxRss` 由 OS 維護，能補到兩次取樣之間的尖峰。
* **標示規則**：
  - 標題寫實際量的東西，不寫「Memory」或「RAM」。
  - iOS 的 RSS 旁註明「系統以 phys_footprint 判斷是否終止 App，與此數值不同」。
  - 讀不到就顯示「此平台不支援」，不填 0。
  - 張數、`liveImageCount` 與行程峰值不存進樣本，開啟分頁時直接讀。
  - Image cache 的大小與張數都附上限，並列出 live 張數（沿用 §Z3 對 §P25 的補充）。
* **§P25 的死因是否解除**：是。當時的問題是「只在打開時讀一次」撐不起需要連續觀察的價值；現在有每秒樣本，能看到反覆升降與切頁後是否回落。Memory pressure 清空快取也會在曲線上留下斷崖，不再無跡可尋。
* **已知限制**：畫面完全靜止時不取樣，背景下載造成的上升要到下一幀才看得到。曲線在該時段留空，不連線補值。
* **不做**：門檻告警、用量變色、「未回落即洩漏」的自動判定、清除快取按鈕。
* **寫入路徑**：`lib/src/utils/process_memory.dart`、`process_memory_io.dart`、`process_memory_web.dart`（新）、`performance_sampler.dart`、`performance_tab.dart`；一併更正 `lifecycle_handler.dart` 中「套件避免使用 `dart:io`」的過期註解。
* **驗收**：
  1. `/proc/self/status` 解析的 fixture 取自真實裝置輸出，不手寫（§Z5 的教訓）；缺欄位時回傳 `null`。
  2. `pana` 仍為 `is:wasm-ready`，`flutter build web --wasm` 通過。
  3. `example/` 加「載入 50 張大圖」按鈕，曲線可見上升，離開頁面後可見變化。
* **Effort**：medium ｜ **排查價值**：⭐⭐⭐⭐

**Performance 分頁草圖**（顯示開啟儀表板前的最近 300 筆樣本，連續產幀時約 5 分鐘）：

```text
┌──────────────────────────────────────────────┐
│ ⚠ Debug build：掉幀率只適合前後比較          │
├──────────────────────────────────────────────┤
│ Frame rate                              [🗑] │
│ FPS         Jank          Worst frame        │
│ 57.8        3.1%          212 ms             │
│ ▁▇▇▇▇▆▇▇▂▃▇▇▇      ▇▇▇▇▆▇▇▇                  │
│ 14:28            (閒置)            14:33     │
├──────────────────────────────────────────────┤
│ Process RSS                                  │
│ Last        Peak          Anon + swap        │
│ 312 MB      405 MB        268 MB             │
│ ▁▁▂▂▃▃▅▅▆▆▇▇▇      ▇▇▇▅▅▅▅▅                  │
├──────────────────────────────────────────────┤
│ Image cache                                  │
│ 98.2 / 100 MB    212 / 1000 張   live 38     │
├──────────────────────────────────────────────┤
│ Dart heap                               [GC] │
│ Used        Capacity      External           │
│ 86 MB       120 MB        4.1 MB             │
│ ▂▃▄▅▂▃▄▅▂▃▄▅▂      ▃▄▅▂▃▄▅▂                  │
└──────────────────────────────────────────────┘
        點圖上任一時刻 → 跳到 Console 該時刻（§P50）
```

### §P49 深色儀表板主題 (Graphite Dashboard Theme) — 待辦

> **痛點**：儀表板直接繼承宿主主題，外觀隨宿主改變，固定色的狀態字在淺色底上難以閱讀，截圖也分不出是工具還是 App。

* **範圍判斷**：接線點很少，成本在逐頁調整。所有詳情頁都經過 `pushInspectorRoute`，`showDialog` 與 `showModalBottomSheet` 會自動帶走呼叫端主題（SDK `InheritedTheme.capture`），所以主題只需要在兩處注入。需要改色的呼叫點為 `ThemeColor` 38 行、`Theme.of` 28 行。
* **色票**（對比度依序為：面板底 / 卡片底 / 自身 16% 淡底）：

| 角色 | 色值 | 對比度 |
|:---|:---|:---|
| 面板底、卡片底、邊框 | `#13161B`、`#1B1F25`、`#2C323B` | — |
| 主文字 | `#E6E9EE` | 14.9 / 13.6 / 8.7 |
| 次要文字 | `#A0A8B4` | 7.6 / 6.9 / 5.2 |
| 提示文字（不放在淡底上） | `#8A93A0` | 5.8 / 5.3 / — |
| 強調 teal | `#2BB5A3` | 7.1 / 6.5 / 5.0 |
| 成功 | `#62CF8C` | 9.3 / 8.5 / 6.1 |
| 警告 | `#EDB13A` | 9.5 / 8.6 / 6.2 |
| 4xx | `#EE8C48` | 7.3 / 6.7 / 5.1 |
| 錯誤 | `#F07676` | 6.5 / 6.0 / 4.7 |
| 資訊 | `#62A8EC` | 7.2 / 6.6 / 5.0 |

  選中分頁為 teal 實底配深色字 `#13161B`（7.1:1），不用白字。

* **樣式對照**：

| 元素 | 對方 | 我方現況 | 改為 |
|:---|:---|:---|:---|
| 標頭 | 圖示塊、標題、狀態列「Monitoring: FPS · Memory」 | 純標題 | 加圖示塊與「Capturing: Errors · Lifecycle · Performance」。Console 沒有某類事件時，能分辨是「沒發生」還是「沒開啟擷取」 |
| 分頁 | 圖示加文字，選中為實底 | 純文字加底線 | 圖示加文字、實底；保留錯誤數 badge |
| Log 列 | 左側等級色條、等級字母標籤、淡底 | 整段文字染成等級色 | 左側 3px 色條加淡底，內文用主文字色 |
| Network 列 | method 標籤、狀態碼標籤、右側耗時、1px 邊框卡片 | method 標籤加一行副標 | 狀態碼獨立成標籤，耗時靠右，保留 🐢 SLOW |
| 數值 | 小標籤在上、彩色大字在下 | 無 | 新增共用 `StatTile`，§P47、§P48 使用，日後 §P18 可沿用 |
| 搜尋框、篩選 chip | 深底 1px 邊框 | Material 預設 | 由 `ThemeData` 的元件主題統一處理 |

* **不借**：
  - 92% × 88% 的浮動面板：手機上浪費空間，且對方因此踩到浮層疊放問題（§Z5）。維持全螢幕 route。
  - FAB 吸邊動畫：對方為此用了 416 行並出過監聽器洩漏。
  - 淺色版本：固定深色一套就好，有人要求再加。
* **🔴 不可破壞的行為**：
  1. **`customTab` 必須維持宿主主題**。它是宿主提供的 widget，被套上深色主題會變樣。做法：在注入點先取 `Theme.of(context)`，再用它包住 `customTab`。
  2. `pushInspectorRoute` 注入時要多包一層 `Builder`，否則傳給 `builder` 的 context 仍在主題之上。
  3. Console 跳轉以固定列高 `_kApproxRowHeight = 72` 估算位置，改列樣式後要重新量測，否則 §D1／§P50 會跳錯位置。
  4. `layout_inspect/` 的框線與標尺畫在宿主畫面上，沿用原色 token，不跟著換。
* **分兩步**：**49a** 色票、`ThemeData`、兩個注入點、`customTab` 隔離；**49b** 標頭、分頁、各列樣式與空狀態。49a 完成後新分頁才動工，避免同一畫面做兩次樣式。
* **寫入路徑**：
  - 49a：`lib/src/ui/theme/`（新增 `inspector_theme.dart`，`theme_color.dart` 依現有命名慣例加新 token）、`dashboard_modal.dart`、`inspector_route_names.dart`。
  - 49b：`ui/dashboard/tabs/` 各檔、`ui/widgets/`、`log_level_color_extension.dart`。
  - 測試：更新斷言舊色值的 `network_detail_view_test.dart`（`statusColor`）與 `table_rows_view_test.dart`（`color9E9E9E`）。
  - 收尾：重拍 `doc/screenshots/` 12 張與 `website/public/screenshots/` 對應的 12 張。
* **驗收**：
  1. Widget test：宿主分別為淺色與深色時，儀表板與詳情頁背景相同，`customTab` 內的 `Theme.of` 仍等於宿主主題。
  2. 單測逐一計算色票對比度，全部 ≥ 4.5:1，避免日後改色退化。
  3. 系統字體放大到 2.0 倍時，標頭與分頁不溢位。
* **Effort**：49a low、49b medium ｜ **排查價值**：⭐⭐⭐

### §P50 效能數據接回因果鏈 (Metrics ↔ Timeline) — 待辦

> **痛點**：單獨一頁圖表就是本專案一直拒絕的「切斷前後文的點查詢」。看到 14:31 掉到 20 FPS，下一個問題必然是「那時發生了什麼」。

* **圖表跳時間軸**：點圖上任一時刻，切到 Console、清掉過濾，捲到「不晚於該時刻的最近一筆事件」。重用 `console_tab.dart` 既有的 `_jumpToEntry`；時間軸已是由新到舊排序，找第一筆 `!e.timestamp.isAfter(target)` 即可。
* **診斷報告**：表頭加兩列，旗標關閉時整列不輸出。

  ```text
  | Frame rate (last 60s) | 57.8 fps · 3.1% jank · worst 212 ms |
  | Process RSS           | 312 MB (peak 405 MB)                |
  ```

* **不做**：在圖上預先標出「可能相關」的事件。這是 §D3／§P2 的共通判準：不替排查者決定什麼跟問題有關。
* **寫入路徑**：`performance_tab.dart`、`console_tab.dart`、`dashboard_modal.dart`、`lib/src/utils/diagnostic_report.dart`。
* **驗收**：Widget test 驗證點圖後 Console 為未過濾狀態且目標列可見；時間軸為空或目標早於所有事件時不拋錯。
* **Effort**：low~medium ｜ **排查價值**：⭐⭐⭐⭐⭐（少了這項，§P47／§P48 不符合專案核心設計哲學）

### §P51 Dart Heap 用量 (Dart Heap Usage) — 待辦

> **痛點**：RSS 一直上升時，分不出是 Dart 物件累積，還是圖片與原生記憶體。兩者的排查方向完全不同。

* **來源**：使用者 2026-12-26 裁決「對方有做就做」。對方的 Memory 頁有 Dart Heap 卡片、趨勢線與手動 GC。
* **怎麼判讀**：RSS 與 heap 一起上升，查 Dart 物件；只有 RSS 上升，查圖片與原生端。按 GC 後 heap 掉回去的部分是尚未回收的垃圾，留下的才是仍被持有的物件。
* **對方的做法與我方的調整**（以 Dart 3.13.7 在 macOS 上實測）：

| 面向 | 對方 v2.4.0 | 我方 |
|:---|:---|:---|
| 連線 | HTTP 分支直接檢查 `data['type']`，但實際回應包在 `result` 裡，永遠不符，最後都落到常駐 WebSocket | 單次 HTTP GET 並拆開 `result`，不維持 WebSocket。重用同一個 `HttpClient`，p50 0.4ms、p95 0.6ms |
| `flutter run` 時 | README 自述可能顯示 `VM: OFF`：`Service.getInfo()` 回傳的是開發機上 DDS 的位址，裝置連不到 | 建立 `FlutterInspector` 時就取得並保存 URI。實測 DDS 接手後，原位址的 HTTP 仍可用，WebSocket 則會被關閉 |
| 取樣 | 500ms Timer，連線失敗每秒重試，最多 5 次 | 跟著 §P47 的取樣器，每秒最多一次；連續失敗 5 次就停用到下次啟動 |
| 新生代／老生代 | 有卡片，但 `getMemoryUsage` 只回傳 `heapUsage`、`heapCapacity`、`externalUsage`，讀不到的欄位會補 0 | 不做，沒有資料來源 |
| 手動 GC | 有，呼叫 `_collectAllGarbage` | 有，同一個 RPC。它是私有方法，失敗時顯示「無法觸發 GC」 |

* **實作約束**：
  - 用 `HttpOverrides.runWithHttpOverrides(HttpClient.new, …)` 建立連線，否則開啟 `captureHttpClient` 時，每秒的 heap 請求會被錄進 Network 洗版。已實測可繞過全域 override。另設 `findProxy` 為 `DIRECT`。
  - URI 帶有驗證碼，不寫進 log、診斷報告或畫面。
  - 只呼叫 `Service.getInfo()`，不用 `controlWebServer` 主動開啟服務。
  - 樣本等 heap 回應後才存入，時間戳用取樣當下；逾時 500ms 則 `heapUsedBytes` 填 `null`。前一個請求未回來時不發下一個。
  - 不新增 `vm_service` 相依。
* **可用範圍**：debug 與 profile。release 顯示「Release build 沒有 VM Service」，Web 顯示「此平台不支援」，都不填 0。
* **與 §P46（PR #275）的關係**：方向相反，互不依賴。§P46 讓開發機讀 App，本項讓 App 讀自己。
* **寫入路徑**：`lib/src/utils/dart_heap.dart`、`dart_heap_io.dart`、`dart_heap_web.dart`（新）、`performance_sample.dart`、`performance_sampler.dart`、`performance_tab.dart`。
* **驗收**：
  1. 解析測試使用真實回應：`{"jsonrpc":"2.0","result":{"type":"MemoryUsage","heapUsage":10697760,"heapCapacity":12140544,"externalUsage":80},"id":""}`。
  2. 開啟 `captureHttpClient` 時，Network 不出現 heap 讀取的請求。
  3. 旗標開啟時，`flutter run`、`flutter attach` 與 DevTools 仍可正常連線。
  4. `pana` 仍為 `is:wasm-ready`。
* **Effort**：medium ｜ **排查價值**：⭐⭐⭐⭐

### 10.4 實測閘門（§P47／§P48／§P51 動工第一步）

以丟棄式 probe 在實機量測，結果寫回本節；probe 不 commit。

| # | 要確認的事 | 通過條件 | 不通過時 |
|:---:|:---|:---|:---|
| G1 | app 沙箱內能讀 `/proc/self/status`；iOS 實機的 `currentRss` 有合理值 | Android 讀到 `RssAnon` 與 `VmSwap`；iOS 大於 0 | Android 只顯示 RSS；iOS 只留 Image cache |
| G2 | 單次記憶體取樣成本 | debug 實機 < 1ms。macOS 桌面上 `currentRss` 實測平均 0.7µs，手機與 `/proc` 解析未量 | 取樣間隔由 1 秒拉長到 5 秒 |
| G3 | 開啟旗標後，靜止畫面 30 秒 | 不新增樣本，不因取樣器多產生任何一幀 | 設計有誤，回頭檢查是否觸發重建 |
| G4 | FPS 準確度：profile build 連續動畫 60 秒，與 DevTools 對照 | 相差 ≤ 2 FPS | 調整 100ms 閒置門檻後重測 |
| G5 | Android 與 iOS 實機以 `flutter run` 啟動，DDS 接手後，保存的 URI 仍可讀 heap；`flutter attach` 不受影響。目前只在 macOS 以 Dart CLI 加 `dart development-service` 驗證過，`flutter run` 與手機都未測 | 連續 60 秒讀取成功，DevTools 正常 | 顯示「連線除錯時無法讀取，請直接從裝置開啟 App」；若會干擾 attach，整項撤回 |

### 10.5 開發順序

| 順序 | PR | 內容 | 依賴 | Effort |
|:---:|:---|:---|:---|:---:|
| 1 | §Z1-14 | 儀表板重複開啟防護（`_dashboardOpen`），先寫 widget test 重現 | — | low |
| 2 | §P49a | 主題基礎與 `customTab` 隔離 | — | low |
| 3 | §P47 | 取樣器、Performance 分頁、FPS 區塊；動工前先過 G1 ~ G4 | 1、2 | medium |
| 4 | §P48 | 記憶體與 Image cache 區塊 | 3 | medium |
| 5 | §P50 | 圖表跳時間軸、報告表頭 | 3、4 | low~medium |
| 6 | §P51 | Dart heap 區塊與手動 GC；動工前先過 G5 | 4 | medium |
| 7 | §P49b | 既有各頁的列樣式、標頭、重拍截圖 | 2 | medium |

* 1 與 2 互不相依，可並行。7 只依賴 2，可與 3 ~ 6 並行；兩邊都會動 `console_tab.dart`，後合併的一方要重新確認 `_kApproxRowHeight`。
* 3、4、5 應在**同一個版本**發布。只有圖表、不能跳回時間軸的中間狀態不單獨發版。6 可以晚一版，G5 沒過也不擋前面的項目。
* 全部為向後相容的新增，走 minor 版號。§P49 會改變所有使用者看到的外觀，CHANGELOG 要寫明，並說明 `customTab` 不受影響。

**實作 PR 必須同步的規則文件**（本次只改本文件）：

| 文件 | 要改的內容 | 隨哪個 PR |
|:---|:---|:---:|
| `CLAUDE.md` §2 不變式 #1、#3 | 加入「取樣型」：不進時間軸、不觸發 `revision` | §P47 |
| `docs/architecture/` 的 overview、data-flow、file-reference | 新增取樣流程與檔案 | §P47、§P48 |
| `README.md`、`README.zh-TW.md` | 新旗標、平台支援表、RSS 與系統終止依據不同的說明、Dart heap 只在 debug／profile 可用 | §P47、§P48、§P51 |
| `best_practices.md` | 同步不變式，避免 review bot 以舊規則擋下 | §P47 |

### 10.6 已裁決的取捨（2026-12-26）

判準由使用者指定：zero_inspector_kit 有做就做。

| 項目 | 對方 v2.4.0 | 裁決 |
|:---|:---|:---|
| Dart heap | 有：用量卡片、趨勢線、手動 GC | ✅ 納入 §P51，連線方式改寫 |
| 操作 App 時常駐畫面的 FPS 浮層 | 沒有：FPS 只顯示在面板的 FPS 分頁。`floating_button.dart` 註解明寫「悬浮球保持纯粹，不叠加任何监控角标」，面板標頭也只列出哪些監控開著，不顯示數字 | ❌ 不做，以儀表板回看最近 300 筆樣本為準 |
