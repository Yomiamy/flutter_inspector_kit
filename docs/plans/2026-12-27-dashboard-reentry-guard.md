# 實作計畫：儀表板重複開啟防護（§Z1-14）

- **日期**：2026-12-27（依獨立 `plan-verifier` 初審修訂） ｜ **Effort**：low ｜ **總任務數：2**（TDD 序列：Task 1 → Task 2）
- **規格**：[`docs/features/2026-12-26-dashboard-reentry-guard.md`](../features/2026-12-26-dashboard-reentry-guard.md)
- **來源**：`docs/brainstorm/2026-12-26-features-brainstorm.md` §Z1 第 14 項（同時為 §P47 先決條件）

---

## 1. 實測前提（Flutter SDK 行為驗證）

為避免以猜測設計生命週期重設機制，於本機 Flutter SDK 透過 `/tmp` 獨立暫存專案（不動 repo，測完由 `trap 'rm -rf ...' EXIT` 自動清除）完成兩輪實測，並對照 SDK 原始碼核實。

- **實測環境**：`Flutter 3.47.8 • channel stable • Framework revision 737ba8f885`

### 1.1 第一輪實測：`showGeneralDialog` `Future` 與 `State.dispose()` 行為

- **實測目錄與指令**：`/tmp/fi_sdk_probe_97454`，`flutter test test/sdk_probe_test.dart --reporter expanded`
- **觀測輸出**：

```text
00:00 +0: Probe A+B: normal pop vs direct unmount vs removeRoute
CASE_NORMAL_POP: futureCompleted=true finallyRan=true disposed=true afterFirstPump=[init, afterAwait, finally] fullLog=[init, afterAwait, finally, dispose]
CASE_DIRECT_UNMOUNT: futureCompleted=false finallyRan=false disposed=true log=[init, dispose]
CASE_REMOVE_ROUTE: futureCompleted=true finallyRan=true disposed=true log=[init, afterAwait, finally, dispose]
00:00 +1: Probe C: showGeneralDialog with context having no Navigator
CASE_NO_NAV: syncThrew=true syncError=FlutterError asyncFinallyRan=true asyncCaught=true asyncError=FlutterError
00:00 +2: Probe D: same-frame initState timing
CASE_TIMING: initCountBeforePump=0 initCountAfterPump=1
00:00 +3: All tests passed!
```

### 1.2 第二輪實測：`WeakReference<Route<void>>` + `Route.isActive` 全生命週期行為

- **實測目錄與指令**：`/tmp/fi_route_probe_76957`，`flutter test test/route_probe_test.dart --reporter expanded`
- **觀測輸出**：

```text
00:00 +0: Probe route.isActive across all lifecycle transitions
CASE_1_POP_REOPEN: beforePush=false syncAfterPush=true settledAfterPush=true withChildAbove=true afterChildPop=true syncAfterPop=false syncReopenActive=true r1AfterSettle=false r2AfterSettle=true
CASE_2_UNMOUNT: syncAfterUnmount=false afterPump=false
CASE_3_SAME_FRAME_UNMOUNT: r3SyncActive=true afterUnmount=false
CASE_4_NAV_OPS: r4AfterRemoveUntil=false r5AfterReplace=false r6AfterRemoveRoute=false
CASE_6_NO_NAV: threw=true r8Active=false
00:00 +1: All tests passed!
```

### 1.3 SDK 原始碼核對結論（Flutter 3.47.8）

1. **`Route.isActive`（`navigator.dart:640-643`）**：實作為 `_navigator?._firstRouteEntryWhereOrNull(_RouteEntry.isRoutePredicate(this))?.isPresent ?? false`，直接查詢 `Navigator` 內部唯一真相。
2. **同步 pop 與微任務延遲差距**：`NavigatorState.pop()`（`navigator.dart:5640-5675`）同步將 entry 狀態切離 `isPresent`，故 `route.isActive` 立即變為 `false`（`syncAfterPop=false`）；反之 `await dialogFuture` 至少延後一個 microtask，若同步 `pop()` 後不經 `pump()` 立刻 `openDashboard()` 會被誤擋成 no-op。
3. **強制卸載與狀態還原**：`NavigatorState.dispose()` 與 `NavigatorState.restoreState()`（`navigator.dart:3859-3864`）呼叫 `_forcedDisposeAllRouteEntries()` 直接 `forcedDispose()`，兩者皆不完成 `dialogFuture`，且 `restoreState()` 期間 `navigator.mounted` 仍為 `true`；但兩者皆呼叫 `route.dispose()` 將 `_navigator = null`，故 `route.isActive` 立即為 `false`。
4. **所有路由操作皆即時同步**：`pushAndRemoveUntil`、`replace`（`navigator.dart:5390` `_replaceEntry` 亦會完成舊路由）、`removeRoute` 均同步使 `route.isActive == false`（`CASE_4_NAV_OPS`）。
5. **`RawDialogRoute` vs `showGeneralDialog` 預設參數差異（`routes.dart:2595-2615, 2765-2790`）**：兩者唯一預設差異為 `barrierDismissible`——`RawDialogRoute` 預設為 `true`，而原 `showGeneralDialog` 預設為 `false`；其餘預設（`barrierColor: Color(0x80000000)`、`transitionDuration: Duration(milliseconds: 200)`、`fullscreenDialog: false`）完全一致。因此改用 `RawDialogRoute` 時**必須明確傳入 `barrierDismissible: false` 與 `settings: const RouteSettings(name: kInspectorDashboardRoute)`**。

---

## 2. 資料結構與實作方向 Trade-off

### 候選方案比較

| 方案 | 資料結構與機制 | 結論 | 理由 |
|:---|:---|:---:|:---|
| **方案 A**：純 `bool _dashboardOpen` + `async`/`await showGeneralDialog` `try/finally` | 1 個 `bool`；`openDashboard` 上鎖、`finally` 解鎖 | 否決 | `CASE_DIRECT_UNMOUNT` 實測 `finallyRan=false` 直接 unmount 永久卡死（違反 AC #3）；且同步 `pop()` 後同事件迴圈立即重開因 microtask 延遲會被誤擋 |
| **方案 B**：`Object? _token` + `Future` `try/finally` + `DashboardModal` 改 `StatefulWidget` 掛 `onDispose` | 1 個 token + 跨層回呼 | 否決 | 需改動 `DashboardModal` 為 `StatefulWidget` 並跨層傳 `onDispose`；且同幀 `openDashboard()` 後尚未建幀即 unmount（`CASE_TIMING: initCountBeforePump=0`）時 `State.dispose()` 不執行仍殘留鎖，亦有微任務延遲 |
| **方案 C（初版）**：`WeakReference<NavigatorState>? _activeDashboard` + 同步 `show` + `unawaited` `async`/`await` `try/finally` | 影子狀態 + 非同步回收 | 否決 | 仍存在兩個實證漏洞：(1) 同步 `pop()` 後零 `pump` 立即 `openDashboard()` 因 `await dialogFuture` 延後 1 microtask 而誤擋；(2) `NavigatorState.restoreState()` 不完成 `dialogFuture` 且 `navigator.mounted` 仍為 `true`，會永久卡死；此外平白引入 `dart:async`、`unawaited`、`_awaitDashboardClose`、`_releaseDashboard` 與 `try/on Object` 等補丁 |
| **方案 D（採用）**：`WeakReference<Route<void>>? _activeDashboardRoute` + 直接查詢 `route.isActive`（零影子狀態、純同步） | **僅 1 個私有欄位**指向 `Navigator` 正在管理的 `RawDialogRoute<void>`，直接讀 `route.isActive` | **採用** | 徹底消滅影子狀態與所有非同步同步化補丁：純同步、零 `dart:async`、零 `unawaited`、零 `try/finally`、零 `.then()`；覆蓋正常 pop（含零 pump 同步重開）、子頁面疊加、`pushAndRemoveUntil`／`replace`／`removeRoute`、直接 unmount（含同幀建幀前）、`NavigatorState.restoreState()` 與無 `Navigator` 同步拋錯 |

> 另排除以 `FlutterInspectorNavigatorObserver` 追蹤路由：宿主將 `inspector.navigatorObserver` 傳入 `MaterialApp` 屬選配（`navigatorKey` 才是必填），且 `NavigatorState.dispose()`／`restoreState()` 不觸發 observer 回呼。

### 方案 D 的好品味分析（Linus 五層檢核）

1. **消滅影子狀態（單一事實來源）**：
   - 方案 A/B/C 的共同病根都是在 `FlutterInspector` 維護一份「儀表板開著嗎」的影子狀態，再寫一堆 `await`／`dispose`／`mounted` 補丁試圖讓它跟 `Navigator` 同步。
   - 方案 D 直接持有 `WeakReference<Route<void>>? _activeDashboardRoute;` 並讀取 Flutter 自身的 `route.isActive`：
     - `bool get _isDashboardOpen => _activeDashboardRoute?.target?.isActive == true;`
     - `Navigator` 自己就是狀態機的唯一真相，從根源消除一切狀態漂移與競態。
   - **不新增公開 API，亦不新增 `@visibleForTesting` getter**（嚴守 YAGNI 與最小公開介面）。日後 §P47 在 `FlutterInspector` 建構子內初始化 `PerformanceSampler` 時，可比照既有 `topPageLabel: _currentTopPageLabel`，直接傳入私有回呼 `() => _isDashboardOpen`。
2. **極致簡潔與零邊界補丁**：
   - `openDashboard()` 全長 11 行、最大縮排 1 層，純同步執行：
     - `Navigator.of(context, rootNavigator: true)` 在指派 `_activeDashboardRoute` 之前執行，若 `context` 無 `Navigator` 直接同步拋出 `FlutterError`，完全不寫入 `_activeDashboardRoute`；且即使未 push 成功，新路由的 `isActive` 原生為 `false`（`CASE_6_NO_NAV: threw=true r8Active=false`）。
     - `navigator.push<void>(route)` 同步讓 `route.isActive == true`（`CASE_1_POP_REOPEN: syncAfterPush=true`），同幀第二次呼叫立即命中 `_isDashboardOpen` 返回。
     - `WeakReference` 不拉住已卸載／已關閉的 `Route`，零記憶體洩漏，且專案既有多處使用（`lib/src/models/network_entry.dart`、`lib/src/interceptors/http_client_capture_common.dart`），維持 Web／WASM 相容（`CLAUDE.md` 不變式 #4）。
   - 完全不涉及任何非同步程式碼，天然遵守 `.agents/rules/flutter-styles.md` 禁止 `.then()` 規範；零新增 import（`WeakReference` 屬 `dart:core`，`Route`／`Navigator` 已由 `package:flutter/widgets.dart` 匯入）。
3. **向後相容與既有測試影響檢查**：
   - 公開 API：`void openDashboard({int initialIndex = 0})` 簽章完全不變；`lib/flutter_inspector_kit.dart` 匯出面不變。
   - 既有內部呼叫端：`git grep -n "DashboardModal"` 確認全庫僅 2 處呼叫 `DashboardModal.show`——`lib/src/core/flutter_inspector.dart:640` 與 `test/ui/layout_inspect/layout_inspect_overlay_test.dart:65`。`DashboardModal.show` 維持原 `static void show(...)` 簽章與預設行為（內部改轉呼叫 `Navigator.of(context, rootNavigator: true).push<void>(createRoute(...))`），`DashboardModal` 維持純 `StatelessWidget`，對既有測試（包含 `layout_inspect_overlay_test.dart:65`）連回傳型別都**零變動、零影響**。
   - `createRoute` 明確傳入 `barrierDismissible: false` 與 `settings: const RouteSettings(name: kInspectorDashboardRoute)`，與原 `showGeneralDialog` 行為 100% 等價。

---

## 3. 檔案異動清單

| 檔案 | 動作 | 預估 | 說明 |
|:---|:---:|:---:|:---|
| `test/core/flutter_inspector_dashboard_reentry_test.dart` | 新增 | +約 330 行 | 依 `test/core/flutter_inspector_*_test.dart` 慣例新增完整重入防護與邊界條件 Widget 測試（12 個獨立 `testWidgets`，對應 AC #1–#6 與防回歸斷言） |
| `lib/src/ui/dashboard/dashboard_modal.dart` | 修改 | +約 15 行 | 新增內部 `static RawDialogRoute<void> createRoute(...)`（明示 `barrierDismissible: false` 與 `kInspectorDashboardRoute`）；`show()` 維持 `static void show(...)` 並改用 `Navigator.of(context, rootNavigator: true).push<void>(createRoute(...))`；無新 import |
| `lib/src/core/flutter_inspector.dart` | 修改 | +約 14 行 | 新增私有欄位 `WeakReference<Route<void>>? _activeDashboardRoute`、私有 getter `_isDashboardOpen`、改寫 `openDashboard()` 為純同步推入 `DashboardModal.createRoute(...)`；無新 import |

---

## 4. 任務拆分（TDD-first）

### Task 1 `[快/便宜]`：撰寫儀表板重入防護與全邊界 Widget 測試（TDD Red）

- **寫入路徑（scope）**：`test/core/flutter_inspector_dashboard_reentry_test.dart`（新增；不修改 `lib/`）
- **複雜度分級**：`[快/便宜]`（新增單一測試檔約 330 行，無公共 API 變更）
- **零雜訊與測試純淨原則**：
  - **通知入口（Crash 實線驗證 & Network 誠實覆蓋）**：
    - **Crash 通知**：案例 1 以 `showCrashNotification: true` 建構 `FlutterInspector`，測試開頭先保存並暫時靜音 `debugPrint`（並以 `addTearDown(() => debugPrint = originalDebugPrint)` 還原，消除 `network_notifier_io.dart:163` 的 `LateInitializationError` 輸出雜訊且不影響其他測試），直接呼叫 `inspector.crashNotifierForTesting!.onTap!()` 真實驗證 `flutter_inspector.dart:463` 實線接法。
    - **Network 通知**：不造假孤兒 `NetworkNotifier.network(...)` 測試殼；於案例 1 直接以 `inspector.openDashboard(initialIndex: 1)`（及 `initialIndex: 2`）覆蓋不同分頁索引重入，並於測試註解誠實說明 `_initNetworkNotifier`（`flutter_inspector.dart:479`）為單行委派 `() => openDashboard(initialIndex: 1)` 且未暴露為欄位，依 `test/notifications/network_notifier_test.dart:33-39` 既定零 Mock 規範不污染不可重置之全域 `FlutterLocalNotificationsPlatform._instance`，亦不新增 `@visibleForTesting` 成員，採靜態核對接線 + `openDashboard(initialIndex: 1)` 覆蓋。
  - **子頁面 `ExportReportSheet`**：`ExportReportSheetState.initState()`（`lib/src/ui/dashboard/export_report_sheet.dart:66-69`）在 `diagnosticInfoSource == null` 時會呼叫 `DefaultDiagnosticInfoSource().collect()` 觸發未 mock 的 `PackageInfo`／`DeviceInfoPlugin`。測試中建立 3 行極簡 stub `class _EmptyDiagnosticInfoSource implements DiagnosticInfoSource { const _EmptyDiagnosticInfoSource(); @override Future<DiagnosticInfo> collect() async => const DiagnosticInfo(); }` 注入 `FlutterInspector`，徹底消除插件雜訊。
  - **可編譯 TDD Red**：全部 12 個案例僅使用既有公開 API、既有 `@visibleForTesting`（`crashNotifierForTesting`）與 widget 樹觀測（不提前引用尚未新增的 `DashboardModal.createRoute`），確保 Task 1 在修改 `lib/` 前即可完整編譯執行並精準產出 Red 失敗結果。

#### 測試案例清單（12 個獨立 `testWidgets`）

| # | 測試案例名稱 | 覆蓋內容與關鍵斷言 | 對應 AC / 邊界 |
|:---:|:---|:---|:---|
| 1 | `re-opening while dashboard is open is a no-op across FAB, API, crash notification, and MagicalTap` | 測試開頭保存並靜音 `debugPrint`（`addTearDown` 還原）；建構 `FlutterInspector(navigatorKey: navKey, showCrashNotification: true)`、`MaterialApp.builder` 包 `FlutterInspectorMagicalTap(tapCount: 3, onTap: () { magicalTapFired++; inspector.openDashboard(); })`、掛載 FAB。點 FAB 開啟後切至 Network 分頁（index 1），依序重複觸發：(1) 再點 FAB、(2) 呼叫 `openDashboard(initialIndex: 1)`（對應 `flutter_inspector.dart:479` Network 通知單行委派）與 `openDashboard(initialIndex: 2)`、(3) 呼叫真實接線的 `inspector.crashNotifierForTesting!.onTap!()`（對應 `flutter_inspector.dart:463`）、(4) 連點 3 下 `AppBar` 標題 `'Flutter Inspector'` 觸發 `MagicalTap`（斷言 `magicalTapFired == 1` 證明手勢確實命中）。每次皆斷言 `find.byType(DashboardModal)` 維持 `findsOneWidget` 且 `DefaultTabController.of(...)` 維持 index `1`；最後按一次 `Icons.close` 即回到宿主畫面（`findsNothing`），並 `inspector.detach()` 清理。 | AC #1、AC #2 |
| 2 | `consecutive synchronous openDashboard calls in the same frame open only one modal` | 不經 `pump()` 連續呼叫 `inspector.openDashboard(); inspector.openDashboard(initialIndex: 2);`，`pumpAndSettle()` 後斷言僅 1 層 `DashboardModal` 且維持 index `0`。 | AC #1（同幀空窗） |
| 3 | `reopens cleanly after closing via AppBar close button, Navigator.pop, and Layout Inspect action` | 依序驗證三條正常關閉路徑：(1) AppBar `Icons.close` 關閉後以 `initialIndex: 1` 重開並斷言分頁為 `1`；(2) `navigatorKey.currentState!.pop()` 關閉後重開；(3) 點擊 `find.byTooltip('Inspect layout')` 關閉儀表板並顯示 `LayoutInspectOverlay`，再點 `find.byTooltip('Close layout inspector')` 關閉覆蓋層後重新呼叫 `openDashboard()` 成功開啟。 | AC #2 |
| 4 | `reopens immediately on synchronous pop before any pump without clobbering the new modal` | 開啟儀表板（index 0）→ `pumpAndSettle()` → 呼叫 `navigatorKey.currentState!.pop()` 後**不經 `pump()`（零 pump）**立即呼叫 `inspector.openDashboard(initialIndex: 2)` → `pumpAndSettle()` 後斷言僅 1 層 `DashboardModal` 且分頁索引為 `2` → 再呼一次 `inspector.openDashboard(initialIndex: 0)` 確認新鎖持續生效（仍為 1 層且 index `2`）。 | AC #2（同步 pop 零延遲重開） |
| 5 | `reentry guard stays active while a child route or ExportReportSheet is pushed above dashboard` | 使用注入 `const _EmptyDiagnosticInfoSource()` 之 `FlutterInspector`：開啟儀表板後點擊 `find.byTooltip('Export diagnostic report')` 開啟 `ExportReportSheet` → 呼叫 `inspector.openDashboard()` 斷言 `find.byType(DashboardModal, skipOffstage: false)` 為 `findsOneWidget`；pop 關閉 sheet 後，再以 `navigatorKey.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('Child Page'))))` 推入不透明子路由疊在儀表板上方（不透明子路由會將下方 `DashboardModal` 置為 offstage，而若重入防護失效推入的第二層 `RawDialogRoute` 因 `opaque: false` 並不會把 `'Child Page'` 變成 offstage）→ 呼叫 `inspector.openDashboard()` 後以三項可證偽斷言驗證：(1) `expect(find.byType(DashboardModal, skipOffstage: false), findsOneWidget)`（全路由樹僅 1 層儀表板）、(2) `expect(find.byType(DashboardModal), findsNothing)`（畫面上無疊於 `'Child Page'` 之上的第二層 onstage 儀表板）、(3) `expect(ModalRoute.of(tester.element(find.text('Child Page')))?.isCurrent, isTrue)`（`'Child Page'` 維持最上層路由）。 | §3 邊界 #4（子頁面疊加） |
| 6 | `reopens cleanly after dashboard route is removed via pushAndRemoveUntil` | 開啟儀表板後呼叫 `navigatorKey.currentState!.pushAndRemoveUntil<void>(MaterialPageRoute<void>(...), (_) => false)`（勿 `await` 新根路由）移除所有舊路由，`pumpAndSettle()` 後呼叫 `openDashboard()` 成功顯示 `findsOneWidget`。 | AC #2（`CASE_4_NAV_OPS`） |
| 7 | `recovers cleanly when host MaterialApp is unmounted directly while dashboard is open` | 比照 `test/ui/layout_inspect/layout_inspect_overlay_test.dart:206-222`：開啟儀表板後直接 `await tester.pumpWidget(const SizedBox.shrink()); await tester.pump();`，保留同一個 `navigatorKey` 與 `inspector` 重新掛載新 `MaterialApp`，呼叫 `openDashboard()` 斷言成功顯示 `findsOneWidget`。 | AC #3（`CASE_2_UNMOUNT`） |
| 8 | `recovers cleanly when host MaterialApp is unmounted in the same frame before dashboard builds` | 呼叫 `inspector.openDashboard()`（不先 `pump()`）後立刻 `await tester.pumpWidget(const SizedBox.shrink()); await tester.pump();`，保留同一個 `navigatorKey` 與 `inspector` 重新掛載新 `MaterialApp`，呼叫 `openDashboard()` 斷言成功顯示 `findsOneWidget`。 | AC #3（`CASE_3_SAME_FRAME_UNMOUNT`） |
| 9 | `no-ops silently when navigatorKey has no mounted context and does not lock after synchronous Navigator.of failure` | (a) 未掛載前（`currentContext == null`）呼叫 `inspector.openDashboard()` 不拋錯；(b) 掛載於無 `Navigator` 祖先的 `SizedBox(key: navigatorKey)` 後斷言 `expect(inspector.openDashboard, throwsFlutterError)`；(c) 卸載並改掛載正常 `MaterialApp(navigatorKey: navigatorKey, ...)` 後呼叫 `inspector.openDashboard()` 斷言成功顯示 `findsOneWidget`。 | AC #4（`CASE_6_NO_NAV`） |
| 10 | `preserves non-dismissible modal barrier and kInspectorDashboardRoute settings` | 透過 `inspector.openDashboard()` 開啟儀表板並 `pumpAndSettle()`，取出 `final route = ModalRoute.of(tester.element(find.byType(DashboardModal)))`，斷言 `route != null`、`route.barrierDismissible == false`、`route.settings.name == kInspectorDashboardRoute` 與 `route.barrierColor == const Color(0x80000000)`，防止 `RawDialogRoute` 漏傳參數造成點空白處誤關或路由過濾失效的回歸。 | 相容性防回歸（`RawDialogRoute` 預設差異） |
| 11 | `multiple FlutterInspector instances maintain isolated dashboard state` | 以 `Directionality(textDirection: TextDirection.ltr, child: Row(children: [Expanded(child: MaterialApp(...A)), Expanded(child: MaterialApp(...B))]))` 同時掛載兩實例；A 開啟後 B 仍可開啟（共 2 層）、兩者各自擋重入、關 A 不影響 B 的防護、A 關閉後可重開。 | AC #5 |
| 12 | `detach() does not close an open dashboard or clear the reentry guard` | 掛載 FAB 並開啟儀表板 → 呼叫 `inspector.detach()` + `pump()` → `InspectorFab` 移除但 `DashboardModal` 仍開啟 → 再呼叫 `openDashboard()` 仍為 no-op（僅 1 層）→ 關閉儀表板後再次 `openDashboard()` 可正常重開。 | AC #6 |

#### 驗證指令（TDD Red 預期）

```bash
flutter test test/core/flutter_inspector_dashboard_reentry_test.dart
```

- **預期 Red 結果**：測試檔無編譯錯誤、無 `debugPrint` 插件雜訊；案例 1（全入口重入）、案例 2（同幀連呼）、案例 4（零 pump 重開後二次重入）、案例 5（子頁面疊加中重入）、案例 11（雙實例各自重入）、案例 12（`detach()` 後重入）**必敗在 `findsOneWidget`／`findsNWidgets(2)` 斷言（實際堆疊多層 `DashboardModal`）**，明確重現 §Z1-14 缺陷。

---

### Task 2 `[快/便宜]`：以 `RawDialogRoute` + `WeakReference<Route<void>>` 實作重入防護（TDD Green）＋全套驗證

- **寫入路徑（scope）**：
  - `lib/src/ui/dashboard/dashboard_modal.dart`（+約 15 行）
  - `lib/src/core/flutter_inspector.dart`（+約 14 行）
- **複雜度分級**：`[快/便宜]`（跨 2 個內部實作檔，合計約 +29 行、無公共 API 變更、零新 import；因跨越 2 檔，未命中「單檔 ≤ 20 行」之 `[原地修改]` 派發煞車，採 `[快/便宜]` 單一原子 TDD Green 任務）

#### 步驟 2a：`lib/src/ui/dashboard/dashboard_modal.dart`（lines 30–44）

新增內部 `createRoute`（明確傳入 `barrierDismissible: false` 與 `settings: const RouteSettings(name: kInspectorDashboardRoute)`），並將 `show` 改為透過 `Navigator.of(context, rootNavigator: true).push<void>(createRoute(...))` 推入（維持原 `static void show` 簽章完全不變）：

```dart
  /// Builds the dialog route for the dashboard modal.
  ///
  /// Matches [showGeneralDialog]'s defaults (`barrierDismissible: false`,
  /// `barrierColor: Color(0x80000000)`, `transitionDuration: 200ms`).
  static RawDialogRoute<void> createRoute(
    FlutterInspector inspector, {
    int initialIndex = 0,
  }) {
    return RawDialogRoute<void>(
      barrierDismissible: false,
      settings: const RouteSettings(name: kInspectorDashboardRoute),
      pageBuilder: (context, animation, secondaryAnimation) {
        return DashboardModal(
          inspector: inspector,
          initialIndex: initialIndex,
        );
      },
    );
  }

  /// Displays the dashboard modal.
  static void show(
    BuildContext context,
    FlutterInspector inspector, {
    int initialIndex = 0,
  }) {
    Navigator.of(
      context,
      rootNavigator: true,
    ).push<void>(createRoute(inspector, initialIndex: initialIndex));
  }
```

#### 步驟 2b：`lib/src/core/flutter_inspector.dart`

1. 於實例欄位區 `late final InspectorOverlayManager _overlayManager;`（line 257）之後新增單一私有欄位（無需新增任何 import）：
   ```dart
   WeakReference<Route<void>>? _activeDashboardRoute;
   ```
2. 改寫 `openDashboard`（lines 629–641），新增純私有 getter `_isDashboardOpen` 並以純同步方式建立與推入路由：
   ```dart
   /// Whether the dashboard modal route is currently active on a navigator.
   ///
   /// Single internal source of truth shared between re-entry guarding and
   /// future performance sampling (§P47).
   bool get _isDashboardOpen => _activeDashboardRoute?.target?.isActive == true;

   /// Opens the full-screen dashboard modal.
   ///
   /// [initialIndex] selects the starting tab: Console (0), Network (1),
   /// Navigator (2), Database (3). Optional tabs are appended after these, so
   /// the indices above never shift: Storage (when [keyValueSources] is not
   /// empty), then a custom tab (when one is provided).
   void openDashboard({int initialIndex = 0}) {
     if (_isDashboardOpen) return;
     // navigatorKey is required, but its context is only mounted once the app
     // has built its Navigator — a call before first frame is still a no-op.
     final context = navigatorKey.currentContext;
     if (context == null) return;
     final navigator = Navigator.of(context, rootNavigator: true);
     final route = DashboardModal.createRoute(
       this,
       initialIndex: initialIndex,
     );
     _activeDashboardRoute = WeakReference(route);
     navigator.push<void>(route);
   }
   ```

#### 步驟 2c：驗證清單（TDD Green & 回歸）

依序執行以下指令，全部通過始為完成：

```bash
# 1. 新測試全綠（12 個案例全過且無 plugin / debugPrint 雜訊）
flutter test test/core/flutter_inspector_dashboard_reentry_test.dart

# 2. 直接呼叫 DashboardModal.show 與 DashboardModal 的既有測試無回歸
flutter test test/ui/layout_inspect/layout_inspect_overlay_test.dart test/ui/dashboard_modal_test.dart

# 3. 全套測試回歸（總數應為實測基線 + 12）
flutter test

# 4. 靜態分析（不超過既有 7 個 info 基線）
flutter analyze lib/ test/

# 5. 格式檢查（零差異）
dart format --output=none --set-exit-if-changed \
  lib/src/core/flutter_inspector.dart \
  lib/src/ui/dashboard/dashboard_modal.dart \
  test/core/flutter_inspector_dashboard_reentry_test.dart
```

---

## 5. 風險與回滾

- **風險評估（極低）**：
  - 公開 API 零變更（`void openDashboard({int initialIndex = 0})` 簽章不變、`lib/flutter_inspector_kit.dart` 匯出不變、`DashboardModal.show` 亦維持 `static void show`）。
  - `RawDialogRoute` 已明確固定 `barrierDismissible: false` 與 `kInspectorDashboardRoute`，並由案例 10 鎖定回歸驗證，與原 `showGeneralDialog` 行為完全一致。
  - `WeakReference<Route<void>>` 屬 Dart 內建核心類別，零強參考洩漏且維持 Web／WASM 相容（`is:wasm-ready`）；純同步實作，零非同步競態與 unhandled async error 風險。
- **回滾方式**：還原上述 2 個 `lib/` 檔並刪除新增的測試檔即可完整回滾，無相依或資料格式變動。

---

## 6. 執行方式

1. **序列執行（唯一推薦：Task 1 → Task 2）**：Task 2 依 TDD 紀律必須在 Task 1 確認失敗測試重現重入缺陷後再進行實作，兩項任務存在嚴格前後依賴，**不可並行**。
2. **派發建議**：可由單一 `[快/便宜]` 實作代理依序完成 Task 1（回報 Red 輸出）→ Task 2（回報 Green 與全套驗證輸出），或拆為兩次序列派發（Task 1 Red → Task 2 Green），完成後交由獨立審查與驗證階段確認。
