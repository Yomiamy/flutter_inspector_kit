# 功能規格：儀表板重複開啟防護（§Z1-14）

- **日期**：2026-12-26
- **來源**：`docs/brainstorm/2026-12-26-features-brainstorm.md` §Z1 第 14 項（既有缺陷 · `openDashboard` 缺少重入防護）
- **下游關聯**：§P47 FPS 監控（`docs/brainstorm/2026-12-26-features-brainstorm.md` §10.3 決策 3、line 2781、line 2974：須以套件內部儀表板開啟狀態排除開啟期間的自測幀）
- **Effort**：low

---

## 1. 使用者故事

> 作為一位在宿主 App 中使用 Flutter Inspector Kit 進行排查的開發者／QA，
> 當儀表板已經開啟時，無論我不小心再點到畫面上的浮動按鈕（FAB）、透過 `FlutterInspectorMagicalTap` 連擊、點擊系統通知（Crash／Network），或宿主程式再次呼叫 `openDashboard()`，
> 我希望**重複的開啟請求直接成為靜默 no-op，畫面上始終維持單一層 `DashboardModal` 且保留目前的分頁與瀏覽狀態**，
> 這樣我不需要連續關閉好幾層重疊的儀表板才能回到宿主畫面。

### 為什麼需要這項修正

目前 `FlutterInspector.openDashboard({int initialIndex = 0})`（`lib/src/core/flutter_inspector.dart:635-641`）只檢查 `navigatorKey.currentContext == null`，隨即無條件呼叫 `DashboardModal.show(...)`（`lib/src/ui/dashboard/dashboard_modal.dart:31-43`），透過 `showGeneralDialog` 推入新的 `DashboardModal` route，完全沒有「儀表板已開啟」的重入防護。

套件的四條觸發入口全數匯流至 `openDashboard()`，且在儀表板開啟期間仍會被觸發：

1. **浮動按鈕（FAB）**：`InspectorOverlayManager.attach`（`lib/src/core/inspector_overlay_manager.dart:13-22`）將 FAB 作為外部 `OverlayEntry` 插入 `Overlay`，點擊時呼叫 `openDashboard()`（`lib/src/core/flutter_inspector.dart:380`）。`showGeneralDialog` 推入的 dialog route 不會覆蓋既有的外部 `OverlayEntry`，因此 FAB 在儀表板開啟後依然停留在最上層且可點擊。
2. **系統通知**：Crash 通知點擊觸發 `openDashboard(initialIndex: 0)`（`lib/src/core/flutter_inspector.dart:463`），Network 通知點擊觸發 `openDashboard(initialIndex: 1)`（`lib/src/core/flutter_inspector.dart:479`）。
3. **隱藏手勢（`FlutterInspectorMagicalTap`）**：宿主通常將其包在 `MaterialApp.builder` 上層並採 `HitTestBehavior.translucent`（`lib/src/ui/widgets/magical_tap.dart:51-57`），儀表板開啟後快速點擊仍可能累積連擊並再次觸發 `openDashboard()`。
4. **宿主程式碼直接呼叫**：宿主 App 程式呼叫 `inspector.openDashboard(initialIndex: ...)`。

**實測證據**：以丟棄式 widget test 實測，儀表板開啟後再點一次 FAB 會堆疊至 2 層 `DashboardModal`（`modalCountAfterSecondFabTap = 2`），接著再由 API 呼叫 `openDashboard()` 會堆疊至 3 層（`modalCountAfterApiCall = 3`），必須逐層關閉多次才能返回宿主頁面。（註：時間軸本身未受污染，因 `FlutterInspectorNavigatorObserver` 已依 `kInspectorDashboardRoute` 過濾儀表板路由，見 `test/observers/navigator_observer_test.dart:127-143`。）

此外，§P47（FPS 監控）在 `docs/brainstorm/2026-12-26-features-brainstorm.md`（§10.3 決策 3、line 2781）將「儀表板開啟狀態」列為先決條件，用來在取樣時排除儀表板開啟期間的自測幀。將開啟狀態收斂於 `FlutterInspector` 內部作為單一事實來源，可一次解決本次重入缺陷並為日後 §P47 鋪路。

---

## 2. 範圍邊界

### ✅ 做

- 在每個 `FlutterInspector` 實例內部維護「儀表板是否開啟」的狀態，從 `openDashboard()` 統一攔截來自 FAB、Crash 通知、Network 通知、`FlutterInspectorMagicalTap` 與直接 API 呼叫的重入請求。
- 儀表板已開啟時，所有重複呼叫 `openDashboard()`（無論是否傳入不同 `initialIndex`）一律靜默 no-op：維持畫面僅 1 層 `DashboardModal`，不疊加新 dialog，也不改動目前分頁與瀏覽狀態。
- 儀表板經任一正常路徑關閉（AppBar 關閉鈕 `lib/src/ui/dashboard/dashboard_modal.dart:58-61`、系統返回鍵／`Navigator.pop`、Layout Inspect 按鈕 `_LayoutInspectAction` `lib/src/ui/dashboard/dashboard_modal.dart:245-262` 等）後，開啟狀態正確重設，後續呼叫 `openDashboard()` 可正常重新開啟。
- 確保非正常卸載不卡死：儀表板開啟期間若宿主整個 `Navigator`／`MaterialApp` 被直接 unmount（未經正常 pop）後保留同一個 `FlutterInspector` 實例重新掛載，開啟狀態不得永久卡死（比照 `test/ui/layout_inspect/layout_inspect_overlay_test.dart:206-222` 語意）。
- `navigatorKey.currentContext == null` 時維持靜默 no-op，且不得將開啟狀態誤鎖為已開啟。
- 多個 `FlutterInspector` 實例之間完全隔離，互不干擾（不可使用全域 `static` 狀態）。
- 補齊自動化測試（含重現原本多層堆疊的驗證與所有邊界情境）。

### ❌ 不做（明確排除）

| 排除項 | 理由 |
|:---|:---|
| 已開啟時依新的 `initialIndex` 切換分頁 | 外部通知或誤觸不應打斷使用者正在檢視的分頁；統一 no-op 語意最單純，也不必跨 route 追蹤 `TabController` |
| 再點 FAB 改為 toggle 關閉儀表板 | FAB、通知與 API 共用 `openDashboard()` 入口，toggle 會造成入口語意不一致；儀表板左上角已有明確關閉鈕 |
| 新增 `FlutterInspector` 對外公開 API（如公開 `isDashboardOpen` getter） | 嚴守最小公開介面原則；開啟狀態維持套件內部使用即可同時滿足本次防護與日後 §P47 |
| 改動 FAB `OverlayEntry` 疊放順序或在儀表板開啟時隱藏 FAB | 隱藏 FAB 只擋得住單一入口，擋不住通知、`MagicalTap` 與程式呼叫；於 `openDashboard()` 防護才能一次覆蓋全部入口且零 UI 變動風險 |
| 實作 `currentContext == null` 的 `debugPrint` 診斷輸出 | 屬獨立項目 §Z4（靜默 no-op 的 debug 診斷），與本次重入防護分屬不同變更範圍 |
| 實作 §P47 效能取樣器本體 | §P47 另案規劃實作；本次僅建立套件內部的儀表板開啟狀態 |
| 讓 `detach()` 關閉已開啟的儀表板或盲目重設開啟狀態 | `detach()`（`lib/src/core/flutter_inspector.dart:515-519`）僅卸載 FAB overlay、lifecycle observer 與 performance callback；盲目重設會導致「儀表板仍在畫面上卻可再開第二層」的狀態漂移 |

---

## 3. 邊界條件與不可破壞的不變式

### 關鍵邊界條件

1. **宿主 `Navigator`／`MaterialApp` 直接 unmount（非正常 pop）**：
   - 當儀表板開啟中、宿主直接重建或卸載整個 `MaterialApp`（例如切換根樹或測試中 `pumpWidget(const SizedBox.shrink())`），並保留同一 `FlutterInspector` 實例重新掛載時，後續呼叫 `openDashboard()` 必須能正常重新開啟，不得永久卡死。
   - **待實測確認前提（STAGE 0b / STAGE 2）**：須以 widget test 實證確認當前 Flutter SDK 在 `Navigator` 直接 dispose 時，`showGeneralDialog` 回傳 `Future`／`Route.popped` 與 `DashboardModal` 元件生命週期（如 `State.dispose`）各自的觸發行為，再據此確保狀態重設機制涵蓋此路徑。
2. **同步連續呼叫（同幀重入）**：
   - 在同一事件迴圈內連續兩次呼叫 `openDashboard()`（尚未進入下一幀 build 前），第二次也必須被擋下，不可因狀態延遲寫入而留下重入空窗。
3. **`navigatorKey.currentContext == null` 前置條件**：
   - 首幀前或未綁定至 `MaterialApp` 時呼叫 `openDashboard()` 必須維持靜默 no-op 且不變更開啟狀態；待後續掛載完成後，首次呼叫應可正常開啟。
4. **儀表板上方開啟子頁面與切換至 Layout Inspect**：
   - 從儀表板內再開啟 Detail View 或 `ExportReportSheet` 時，儀表板本身仍在路由堆疊上，重入防護須持續生效。
   - 點擊 `_LayoutInspectAction` 會先 `Navigator.of(context).pop()` 關閉儀表板再開啟 `LayoutInspectOverlay`，此時儀表板開啟狀態須隨關閉重設，事後可再次開啟儀表板。
5. **`detach()` 正交性**：
   - 儀表板開啟期間呼叫 `detach()` 不應關閉儀表板，亦不應解除防重入狀態；待儀表板實際關閉後才恢復可重開。

### 不可破壞的不變式與專案約束

- **公開 API 向後相容**：`void openDashboard({int initialIndex = 0})` 簽章維持原樣，不新增公開成員，不更動 `lib/flutter_inspector_kit.dart` 匯出契約。
- **核心資料流不變式（`CLAUDE.md` #1、#2、#3）**：不觸動 `RingBuffer.onMutate` → `revision` 通道、不污染 `mergedTimeline`、不影響 `kInspectorDashboardRoute` 路由過濾。
- **跨平台與純淨性不變式（`CLAUDE.md` #4、#5）**：純原生 Flutter 實作，不引入外部狀態管理套件或 `dart:io`，維持 Web / WASM 相容（`is:wasm-ready`）。
- **多實例隔離**：禁止使用全域 `static` 旗標，確保多個 `FlutterInspector` 實例狀態互不影響。
- **專案風格規範（`.agents/rules/flutter-styles.md`）**：嚴格遵守禁止 `.then()` 的非同步風格規範，同時維持 `openDashboard` 的同步 `void` 公開簽章。

---

## 4. 驗收條件

| # | 條件 | 驗證方式 |
|:---:|:---|:---|
| 1 | **全入口重入 no-op**：儀表板已開啟時，透過 FAB 點擊、Crash／Network 通知回呼、`FlutterInspectorMagicalTap` 連擊，或直接呼叫 `openDashboard()`（含傳入不同 `initialIndex` 與同幀連續呼叫），畫面維持僅 1 層 `DashboardModal` 且當前分頁索引不變 | Widget 測試斷言（`find.byType(DashboardModal)` 維持 `findsOneWidget`，分頁索引未變） |
| 2 | **正常關閉後可重開**：儀表板經 AppBar 關閉鈕、系統返回鍵／`Navigator.pop`、或 `_LayoutInspectAction` 關閉後，僅需關閉一次即回到宿主畫面，且後續呼叫 `openDashboard()` 可正常重新開啟 | Widget 測試覆蓋各關閉路徑與重開驗證 |
| 3 | **宿主直接 unmount 不卡死**：儀表板開啟期間將宿主 `MaterialApp` 直接 unmount（未正常 pop），保留同一 `FlutterInspector` 重新掛載後，再次呼叫 `openDashboard()` 可正常開啟（比照 `layout_inspect_overlay_test.dart:206-222`） | Widget 測試模擬 unmount + remount 後重開 |
| 4 | **`currentContext == null` 安全 no-op**：`navigatorKey.currentContext == null` 時呼叫 `openDashboard()` 靜默無反應且不誤鎖狀態；後續掛載完成後可正常開啟 | Widget／單元測試斷言 |
| 5 | **多 `FlutterInspector` 實例隔離**：實例 A 開啟儀表板時，實例 B 呼叫 `openDashboard()` 仍可正常開啟；兩實例開關互不影響 | Widget 測試雙實例驗證 |
| 6 | **`detach()` 正交性**：儀表板開啟期間呼叫 `detach()` 不關閉儀表板且不解除防重入鎖定；待儀表板關閉後才可重新開啟 | Widget 測試斷言 |
| 7 | **相容性與品質基準**：公開簽章 `void openDashboard({int initialIndex = 0})` 未變、無新增公開 API、未違反 `.agents/rules/flutter-styles.md`（無 `.then()`）；`flutter test` 全套通過且 `flutter analyze lib/ test/` 不超過既有 7 個 info 基線 | 程式碼審查與指令執行驗證（`flutter test`、`flutter analyze lib/ test/`） |
