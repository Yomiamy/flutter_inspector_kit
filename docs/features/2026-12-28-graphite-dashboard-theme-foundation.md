# 石墨深色儀表板主題基礎與 customTab 隔離 (Graphite Dashboard Theme Foundation — §P49a)

> 來源：[`docs/brainstorm/2026-12-26-features-brainstorm.md`](../brainstorm/2026-12-26-features-brainstorm.md) §P49（拆分為 49a 主題基礎與 49b 各頁樣式；本規格涵蓋 **49a**）。

## What & Why

目前儀表板（`DashboardModal`）與其推入的詳情頁（經由 `pushInspectorRoute`）未注入套件獨立主題，直接繼承宿主 App 的 `ThemeData`，造成三個實際問題：

1. **外觀隨宿主漂移且工具邊界模糊**：淺色宿主 App 開啟儀表板時為淺色，深色宿主 App 開啟時為深色，甚至套用到宿主自訂的品牌色與元件樣式，在除錯與截圖時難以分辨是除錯工具還是 App 本身。
2. **既有固定狀態色在淺色底上對比不足**：套件內固定使用的 Material 舊色票在白色底上未達 WCAG AA 4.5:1 標準（實算 `#FF9800` 對白底僅 `2.16:1`，`#9E9E9E` 對白底僅 `2.68:1`），降低日誌與錯誤狀態的可讀性。
3. **直接全域覆寫深色主題會破壞宿主 `customTab`**：宿主透過 `FlutterInspector(customTab: ...)` 傳入的元件預期遵循宿主自身主題；若未隔離，淺色宿主提供的 `customTab` 會被強套深色樣式而跑版或文字失色。

本階段（**§P49a**）建立獨立且不可變的**石墨深色主題基礎（Graphite + Single Teal）**：
- 在 `ThemeColor` 新增經 WCAG AA（≥ 4.5:1）驗證的石墨深色票與語意狀態色 token（保留既有舊色票與 `statusColor` 不動，留待 §P49b 遷移）。
- 新增內部 `InspectorTheme` 建構固定 `ThemeData`（涵蓋 `ColorScheme` 與共用元件主題），統一搜尋框、篩選 chip、卡片、分頁、對話框與底部表單的外觀。
- 僅在兩處入口（`DashboardModal` 與 `pushInspectorRoute`）注入深色主題，藉由 Flutter SDK 的 `InheritedTheme.capture` 讓內部所有 `showDialog` 與 `showModalBottomSheet` 自動繼承。
- 明確擷取並還原宿主主題給 `customTab`，確保宿主自訂分頁的外觀與文字對比不受套件深色主題影響。

## 使用者故事 (User Stories)

- 身為在淺色或深色宿主 App 中除錯的開發者，當我開啟儀表板、點選任一列進入詳情頁（Log／Navigator／Network／Database Table Rows），或在儀表板內開啟對話框／底部表單（匯出報告、儲存編輯、確認對話框、儲存格詳情）時，我希望看到的工具介面皆為一致的石墨深色主題，不受宿主 App 主題影響。
- 身為有註冊 `customTab` 的套件使用者，我希望切到自訂分頁時，分頁內容透過 `Theme.of(context)` 取得的 `ThemeData`、底色與預設文字樣式仍與我的宿主 App 一致，不會因套件改為深色主題而跑版或出現黑字配深底。
- 身為套件維護者，我希望每個新色票在對應底色上的 WCAG AA 對比度都由自動化單元測試鎖定（≥ 4.5:1），避免日後調整色碼時發生可讀性退化。

## 色票與對比度規格

### `ThemeColor` 新增 Token 命名與分組

沿用 `lib/src/ui/theme/theme_color.dart` 既有的 `color<RRGGBB>`（大寫十六進位）命名與行內角色註解慣例，並參考 `theme_size.dart` 的分區註解組織；**既有的 5 個舊 token（`color9E9E9E`、`colorF44336`、`colorFF9800`、`color2196F3`、`color4CAF50`）與 `statusColor` 完整保留不更動**。

同時於 `ThemeColor` 定義具名常數 `static const double tintAlpha = 0.16;`（避免魔術數字），供元件淡底樣式、§P49b 標籤淡底與對比度測試共用。

| 分區 | 識別字 | 色值 | 角色 |
|:---|:---|:---|:---|
| 表面與邊框 | `color13161B` | `#13161B` | 面板底（`Scaffold` / `AppBar`）；亦作為 teal 實底與 error badge 上的深色字 |
| 表面與邊框 | `color1B1F25` | `#1B1F25` | 卡片底（`Card`、`Dialog`、`BottomSheet`、搜尋框填充） |
| 表面與邊框 | `color2C323B` | `#2C323B` | 1px 邊框與分隔線（`outline`、`Divider`） |
| 文字層級 | `colorE6E9EE` | `#E6E9EE` | 主文字（`onSurface`） |
| 文字層級 | `colorA0A8B4` | `#A0A8B4` | 次要文字（`onSurfaceVariant`、未選中分頁、副標） |
| 文字層級 | `color8A93A0` | `#8A93A0` | 提示文字（`hintColor`；**禁止置於淡底上**） |
| 強調與語意色 | `color2BB5A3` | `#2BB5A3` | 唯一強調色 teal（`primary`、選中分頁實底、焦點邊框） |
| 強調與語意色 | `color62CF8C` | `#62CF8C` | 成功（2xx） |
| 強調與語意色 | `colorEDB13A` | `#EDB13A` | 警告（warning / slow） |
| 強調與語意色 | `colorEE8C48` | `#EE8C48` | 用戶端錯誤（4xx） |
| 強調與語意色 | `colorF07676` | `#F07676` | 錯誤（`error` / 5xx / 錯誤數 badge 底色） |
| 強調與語意色 | `color62A8EC` | `#62A8EC` | 資訊（info / 3xx） |

### WCAG 2.1 AA 對比度驗證規則與基準表

- **對比度公式**：以 `Color.computeLuminance()` 取得相對亮度 $L$，計算
  $$\text{contrast}(c_1, c_2) = \frac{\max(L_1, L_2) + 0.05}{\min(L_1, L_2) + 0.05}$$
  （註：對於所有 8-bit 整數 sRGB 通道值，Flutter `computeLuminance()` 的線性分段閾值 `0.03928` 與 WCAG 2.1 修訂閾值 `0.04045` 之間無任何整數通道落入，兩者結果完全一致。）
- **16% 淡底疊加規則（sRGB Alpha Compositing）**：
  - 以 Flutter 實際渲染的 Porter-Duff `src-over` 合成規則 `Color.alphaBlend(fg.withValues(alpha: ThemeColor.tintAlpha), bg)` 計算合成後的實色底，再計算 `contrast(fg, blendedBg)`。
  - **最嚴格底色基準**：因卡片底 `#1B1F25` 較面板底 `#13161B` 亮，同一前景色在「自身 16% 淡底疊於卡片底 `#1B1F25`」的對比度必低於「疊於面板底 `#13161B`」；單元測試須同時驗證卡片底與面板底兩種 16% 淡底疊加情境皆 **$\ge 4.5:1$**。
- **實測對比度矩陣**（全部受檢項目均 $\ge 4.5:1$）：

| 前景色（角色） | 對面板底 `#13161B` | 對卡片底 `#1B1F25` | 對自身 16% 淡底（疊面板底） | 對自身 16% 淡底（疊卡片底） | 備註 |
|:---|:---:|:---:|:---:|:---:|:---|
| `#E6E9EE`（主文字） | 14.90:1 | 13.59:1 | 9.67:1 | 8.67:1 | 全通過 |
| `#A0A8B4`（次要文字） | 7.56:1 | 6.90:1 | 5.75:1 | 5.15:1 | 全通過 |
| `#8A93A0`（提示文字） | 5.84:1 | 5.33:1 | — | — | **禁止置於淡底**（卡片 16% 淡底為 4.16:1） |
| `#2BB5A3`（強調 teal） | 7.11:1 | 6.49:1 | 5.54:1 | 4.96:1 | 全通過 |
| `#62CF8C`（成功） | 9.34:1 | 8.53:1 | 6.80:1 | 6.15:1 | 全通過 |
| `#EDB13A`（警告） | 9.45:1 | 8.63:1 | 6.91:1 | 6.23:1 | 全通過 |
| `#EE8C48`（4xx） | 7.32:1 | 6.68:1 | 5.66:1 | 5.07:1 | 全通過 |
| `#F07676`（錯誤） | 6.53:1 | 5.95:1 | 5.19:1 | 4.67:1 | 全通過 |
| `#62A8EC`（資訊） | 7.19:1 | 6.56:1 | 5.55:1 | 4.97:1 | 全通過 |

- **反色實底與特殊配對驗證**（皆須 $\ge 4.5:1$）：
  - 選中分頁 / `onPrimary`：`#13161B` 於 teal 實底 `#2BB5A3` 上 = **7.11:1**（禁用白字，白字僅 2.55:1）。
  - 錯誤徽章 / `onError`：`#13161B` 於錯誤實底 `#F07676` 上 = **6.53:1**（禁用白字，白字僅 2.78:1）。
  - 搜尋高亮（`JsonTreeViewer` `HighlightedText`）：主文字 `#E6E9EE` 於 `primaryContainer`（teal 16% 淡底疊卡片底）上 = **10.39:1**。

## 關鍵設計決策與行為約束

### 1. `DashboardModal` 宿主主題擷取、深色注入與 `customTab` 隔離

同時支援兩條掛載路徑，且**不新增 `DashboardModal` 公開或額外建構參數**：

- **路徑 A：直接掛載 `DashboardModal(inspector: ...)`**（如 widget test 或內嵌使用）
  - `DashboardModal.build(BuildContext context)` 先讀取 `final hostTheme = Theme.of(context);`，再回傳：
    ```dart
    return Theme(
      data: InspectorTheme.dark,
      child: _DashboardScaffold(
        inspector: inspector,
        initialIndex: initialIndex,
        hostTheme: hostTheme,
      ),
    );
    ```
  - 抽出獨立私有 `StatelessWidget`（`_DashboardScaffold`）承載 `DefaultTabController` 與 `Scaffold`，使其 `build(BuildContext context)` 取得的 `context` **必然位於深色 `Theme` 子樹之下**（作用域內完全不存在外層 `context`，從結構上杜絕誤傳外層 `context` 的風險）。
  - `AppBar` 內的 `ExportReportSheet.show(context, inspector)` 與各 tab 內的 `showInspectorConfirm`、`showKeyValueEditDialog` 皆使用深色子樹內的 `context`，由 Flutter `showModalBottomSheet` / `showDialog` 內建的 `InheritedTheme.capture` 自動帶入 `InspectorTheme.dark`。
- **路徑 B：透過 `DashboardModal.show(context, inspector, initialIndex: ...)` 開啟**
  - `showGeneralDialog` 預設推入 root `Navigator` 且不自動轉帶局部 `Theme`。
  - 實作上在 `show()` 內取得 `final rootContext = Navigator.of(context, rootNavigator: true).context;`：若 `!identical(context, rootContext)`，以 `context.visitAncestorElements` 往上掃描至 `rootContext` 前是否存在 `ancestor.widget is Theme`（涵蓋 `Theme` 與 `AnimatedTheme` 內部產生的 `Theme`）：
    - 若無局部 `Theme`（宿主僅於 `MaterialApp` 設定主題，含 `inspector.openDashboard()` 路徑）：`pageBuilder` 直接回傳 `DashboardModal(...)`，不呼叫 `Theme.of(rootContext)`，避免依賴洩漏、`ThemeData` 60+ 欄位深比較與 `Localizations.override` 誤判，同時讓 `customTab` 保持對 `MaterialApp` 主題切換的即時響應。
    - 若存在局部 `Theme`（宿主於 `Navigator` 下層包覆了局部 `Theme`）：於 `show()` 擷取 `Theme.of(context)` 並僅在 `pageBuilder` 外層包覆 `Theme(data: localTheme, child: DashboardModal(...))`（刻意不使用 `InheritedTheme.capture`，避免將宿主的 `IconTheme`、`ListTileTheme`、`DefaultTextStyle` 等非 `ThemeData` 屬性滲漏進儀表板）。
- **`customTab` 完整隔離**
  - 於 `TabBarView` 中以宿主 `Theme` + 宿主底色 `Material` 包覆 `inspector.customTab!`：
    ```dart
    if (hasCustomTab)
      Theme(
        data: hostTheme,
        child: Material(
          color: hostTheme.scaffoldBackgroundColor,
          child: inspector.customTab!,
        ),
      ),
    ```
  - 加包 `Material(color: hostTheme.scaffoldBackgroundColor, ...)` 是必要約束：僅包 `Theme` 時，`Scaffold` 的深色 `Material` 仍會讓未自帶 `Scaffold` 的 `customTab`（例如直接傳入 `ListView` 或 `Text`）呈現 `#13161B` 深底並繼承深色 `DefaultTextStyle`，導致淺色宿主元件（黑字）與深底衝突。加包後，`Theme.of(context)`、背景色、`DefaultTextStyle` 與 `customTab` 內部開啟的 dialog／sheet 全數維持宿主主題。

### 2. `pushInspectorRoute` 的深色主題注入

`Navigator.push(MaterialPageRoute(...))` 不會透過 `InheritedTheme.capture` 繼承呼叫端的 `Theme`。修改 `lib/src/observers/inspector_route_names.dart` 的 `pushInspectorRoute`：

- 保留原有的 `assert(name.startsWith(kInspectorRoutePrefix), ...)` 與 `RouteSettings(name: name)`，確保 `NavigatorObserver` 過濾行為零退化。
- 將 `MaterialPageRoute.builder` 改為：
  ```dart
  builder: (_) => Theme(
    data: InspectorTheme.dark,
    child: Builder(builder: builder),
  ),
  ```
- **必須包覆 `Builder`**：若直接寫 `builder: (ctx) => Theme(data: InspectorTheme.dark, child: builder(ctx))`，傳給呼叫端 `builder` 的 `ctx` 仍位於深色 `Theme` 之上，讀取 `Theme.of(ctx)` 會拿到宿主主題。多包一層 `Builder` 可保證所有詳情頁（`LogDetailView`、`NavigatorDetailView`、`NetworkDetailView`、`TableRowsView`）及其開啟的底部表單／對話框（如 `TableRowsView._showCellDetails`）的 `context` 均落在 `InspectorTheme.dark` 之下。

### 3. `InspectorTheme` 元件主題配置（Flutter 3.35+ / 實測 3.47.8）

新增內部類別 `abstract final class InspectorTheme` 於 `lib/src/ui/theme/inspector_theme.dart`（並由內部 barrel `lib/src/ui/theme/theme.dart` 匯出，**不**於 `lib/flutter_inspector_kit.dart` 公開），提供快取單例 `static final ThemeData dark` 避免重建時重複建構 `ThemeData`。

依據專案 `pubspec.yaml`（`sdk: ^3.10.1`，本機實測 Flutter 3.47.8 / Dart 3.13.7）的 `ThemeData` 型別契約，一律使用 `*ThemeData` 型別，且明確關閉 Material 3 的 `surfaceTintColor`（設為 `Colors.transparent`），避免高程疊色污染石墨表面：

| 屬性 | 目標設定 | 設計考量與既有介面相容性 |
|:---|:---|:---|
| `useMaterial3` / `brightness` | `true` / `Brightness.dark` | 與專案 Material 3 規範一致 |
| `scaffoldBackgroundColor` / `canvasColor` | `ThemeColor.color13161B` | 面板底一致為 `#13161B` |
| `cardColor` / `dividerColor` / `hintColor` / `disabledColor` | `#1B1F25` / `#2C323B` / `#8A93A0` / `#8A93A0` | 相容既有讀取 `cardColor`（`table_rows_view.dart`）、`dividerColor`（`network_tab.dart`）與 `disabledColor`（`key_value_table.dart`、`json_tree_viewer.dart`）之處 |
| `colorScheme` | `ColorScheme.dark(...)`：`surface: #13161B`、`onSurface: #E6E9EE`、`onSurfaceVariant: #A0A8B4`、`surfaceContainerLowest: #13161B`、`surfaceContainerLow/surfaceContainer/surfaceContainerHigh/surfaceContainerHighest: #1B1F25`、`primary: #2BB5A3`、`onPrimary: #13161B`、`primaryContainer: alphaBlend(teal@16%, #1B1F25)`、`onPrimaryContainer: #2BB5A3`、`secondary: #2BB5A3`、`onSecondary: #13161B`、`secondaryContainer: alphaBlend(teal@16%, #1B1F25)`、`onSecondaryContainer: #2BB5A3`、`error: #F07676`、`onError: #13161B`、`outline: #2C323B`、`outlineVariant: #2C323B` | `surfaceContainerHighest` 維持 `#1B1F25` 而非 `#2C323B`，避免 `JsonTreeViewer` 內的 `TextField` 邊框（`#2C323B`）消失，同時保證 `disabledColor`（`#8A93A0`）維持 `5.33:1`；`primaryContainer` 用 16% teal 淡底使 `HighlightedText` 主文字對比達 `10.39:1` |
| `appBarTheme` (`AppBarThemeData`) | `backgroundColor: #13161B`、`foregroundColor: #E6E9EE`、`surfaceTintColor: Colors.transparent`、`elevation: 0`、`scrolledUnderElevation: 0` | 捲動時標頭不變色 |
| `tabBarTheme` (`TabBarThemeData`) | `indicatorSize: TabBarIndicatorSize.tab`、`indicator: BoxDecoration(color: #2BB5A3, borderRadius: BorderRadius.circular(ThemeSize.radius8))`、`labelColor: #13161B`、`unselectedLabelColor: #A0A8B4`、`dividerColor: #2C323B`（註：`TabBarThemeData` 無 `indicatorPadding` 參數，垂直內距 `EdgeInsets.symmetric(vertical: ThemeSize.space4)` 直接設於 `_DashboardTabBar` 的 `TabBar` widget） | 選中分頁呈現 teal 實底配深色字 `#13161B`（`7.11:1`），直接相容既有 `_DashboardTabBar`（`isScrollable: true`、`kTextTabBarHeight`）與 `_BadgeTabLabel`，並無縫銜接 §P49b 圖示分頁 |
| `badgeTheme` (`BadgeThemeData`) | `backgroundColor: #F07676`、`textColor: #13161B` | 確保分頁錯誤數 badge 在選中 teal 實底與未選中石墨底上皆具 `6.53:1` 可讀性 |
| `inputDecorationTheme` (`InputDecorationThemeData`) | `filled: true`、`fillColor: #1B1F25`、`hintStyle: color #8A93A0`、`labelStyle: color #A0A8B4`、`prefixIconColor/suffixIconColor: #A0A8B4`、1px `OutlineInputBorder`（預設／啟用／停用 `#2C323B`、聚焦 `#2BB5A3`、錯誤 `#F07676`、`radius8`） | 統一所有 `TextField`（Console／Network／Storage 搜尋框、`JsonTreeViewer`、`KeyValueEditDialog`）為深底 1px 邊框 |
| `chipTheme` (`ChipThemeData`) | `backgroundColor: #1B1F25`、`selectedColor: teal.withValues(alpha: 0.16)`、`checkmarkColor: #2BB5A3`、`surfaceTintColor: Colors.transparent`、`shape: RoundedRectangleBorder(radius8)`、`side: WidgetStateBorderSide`（選中 `#2BB5A3`、未選中 `#2C323B`）、`labelStyle` 設 `fontWeight: FontWeight.w500` 並採 `WidgetStateColor`（選中 `#2BB5A3`、未選中 `#E6E9EE`） | 同時相容 `FilterChip`（Console／Network）與 `ChoiceChip`（Navigator），因為 M3 `FilterChip` 不讀 `secondaryLabelStyle`；保留 `w500` 維持 M3 `labelLarge` 字重 |
| `cardTheme` (`CardThemeData`) | `color: #1B1F25`、`surfaceTintColor: Colors.transparent`、`elevation: 0`、1px `#2C323B` 圓角邊框（`radius8`） | 統一 `DetailSection`、`ErrorCard`、`NavigatorTab` 卡片 |
| `dialogTheme` (`DialogThemeData`) | `backgroundColor: #1B1F25`、`surfaceTintColor: Colors.transparent`、1px `#2C323B` 圓角邊框（`radius8`） | 統一 `showInspectorConfirm` 與 `showKeyValueEditDialog` |
| `bottomSheetTheme` (`BottomSheetThemeData`) | `backgroundColor: #1B1F25`、`modalBackgroundColor: #1B1F25`、`surfaceTintColor: Colors.transparent` | 統一 `ExportReportSheet` 與 `TableRowsView` 儲存格詳情表單 |
| `dividerTheme` (`DividerThemeData`) | `color: #2C323B`、`thickness: 1` | 統一所有 `Divider` |
| `textTheme` | 直接於 `ThemeData` 傳入 `const TextTheme(bodySmall: TextStyle(color: #A0A8B4), labelSmall: TextStyle(color: #A0A8B4))`，其餘字級由 `ThemeData` 依 `colorScheme.onSurface`（`#E6E9EE`）自動合併產生 | 讓既有讀取 `textTheme.bodySmall`／`labelSmall` 的副標自動呈現次要文字層級（`6.90:1` ~ `7.56:1`），且無需建立暫時性 `ThemeData` |

## 驗收條件 (Acceptance Criteria)

1. **儀表板本體主題一致性（Widget Test）**
   - 分別在淺色宿主 `MaterialApp(theme: ThemeData.light())` 與深色宿主 `MaterialApp(theme: ThemeData.dark())` 下開啟儀表板（同時驗證直接掛載 `DashboardModal` 與透過 `DashboardModal.show` 兩條路徑）。
   - 儀表板內 `Scaffold` 與內建 tab 透過 `Theme.of(context)` 取得的 `ThemeData` 皆為 `InspectorTheme.dark`（`brightness == Brightness.dark`、`scaffoldBackgroundColor == ThemeColor.color13161B`、`colorScheme.primary == ThemeColor.color2BB5A3`）。
2. **內部 Dialog 與 Bottom Sheet 主題繼承（Widget Test）**
   - 在淺色宿主 App 中開啟儀表板，點擊匯出按鈕開啟 `ExportReportSheet`（`showModalBottomSheet`），驗證 sheet 內透過 `Theme.of(context)` 取得的背景與 `ThemeData` 符合 `InspectorTheme.dark`（非宿主淺色主題）。
   - 驗證自儀表板 tab 觸發的 `showDialog`（例如 `showInspectorConfirm` 或 `showKeyValueEditDialog`）同樣繼承 `InspectorTheme.dark`。
3. **詳情頁與詳情頁衍生表單主題一致性（Widget Test）**
   - 在淺色與深色宿主 App 中，透過 `pushInspectorRoute` 推入詳情頁（含在 `builder(ctx)` 內直接呼叫 `Theme.of(ctx)` 與子樹 widget 呼叫 `Theme.of(context)`），兩者皆取得 `InspectorTheme.dark`。
   - 驗證由詳情頁內開啟的 `showModalBottomSheet`（如 `TableRowsView` 儲存格詳情）同樣繼承 `InspectorTheme.dark`。
   - 驗證既有 `inspector_route_filter_test.dart` 全數通過，`NavigatorObserver` 過濾行為不變。
4. **`customTab` 宿主主題隔離（Widget Test）**
   - 分別在自訂淺色宿主主題（含可辨識的 `scaffoldBackgroundColor` 與 `colorScheme.primary`）與自訂深色宿主主題下，掛載含 `customTab` 的儀表板（同時覆蓋直接掛載與 `DashboardModal.show`，含局部 `Theme` 情境）。
   - 切換至 `customTab` 後，驗證其內部透過 `Theme.of(context)` 取得的 `ThemeData` 與宿主主題一致，且其上層 `Material` 背景色等於 `hostTheme.scaffoldBackgroundColor`。
5. **新色票 WCAG AA 對比度驗證（Unit Test）**
   - 單元測試逐一計算：
     - 全部 9 個前景色 token 於面板底 `#13161B` 與卡片底 `#1B1F25` 上皆 $\ge 4.5:1$。
     - 除 `color8A93A0` 外的 8 個前景色 token，於自身 16% 淡底（`Color.alphaBlend(fg.withValues(alpha: ThemeColor.tintAlpha), bg)`）分別疊於 `#13161B` 與 `#1B1F25` 上皆 $\ge 4.5:1$。
     - 反色實底配對：`#13161B` on `#2BB5A3`、`#13161B` on `#F07676`、以及 `#E6E9EE` on `primaryContainer` 皆 $\ge 4.5:1$。
6. **既有行為與 API 零破壞**
   - `lib/flutter_inspector_kit.dart` 不新增任何 export。
   - 既有測試（含 `network_detail_view_test.dart`、`table_rows_view_test.dart`、`dashboard_modal_test.dart`、`dashboard_error_badge_test.dart`、`export_report_sheet_test.dart`、`inspector_route_filter_test.dart`、`layout_inspect/` 測試）全數通過無須修改舊色斷言。
   - `dart analyze` 與 `flutter test` 零警告、全通過。

## 範圍邊界 (Scope & Boundaries)

- **Included（包含 — §P49a）**
  - `lib/src/ui/theme/theme_color.dart`：新增 12 個石墨深色票 token 與 `tintAlpha = 0.16`。
  - `lib/src/ui/theme/inspector_theme.dart`（新檔）與 `lib/src/ui/theme/theme.dart`（內部 barrel 匯出）：建立快取之 `InspectorTheme.dark`（`ThemeData`、`ColorScheme` 與共用元件主題）。
  - `lib/src/ui/dashboard/dashboard_modal.dart`：雙路徑宿主主題擷取（`visitAncestorElements` 局部主題偵測）、深色主題注入、抽出 `_DashboardScaffold` 確保 `ExportReportSheet.show` 位於深色子樹、`_DashboardTabBar` 設定 `TabBar.indicatorPadding`、`customTab` 宿主主題與 `Material` 底色隔離。
  - `lib/src/observers/inspector_route_names.dart`：`pushInspectorRoute` 以 `Theme` + `Builder` 包裝 `builder`。
  - 對應單元測試（色票對比度）與 widget 測試（淺／深宿主主題一致性、dialog／bottom sheet、`pushInspectorRoute`、`customTab` 隔離）。
- **Excluded（排除 — 留待 §P49b 或明確不做）**
  - 不改動既有 `ThemeColor` 舊 5 色 token、`ThemeColor.statusColor`、`ThemeTextStyle`、`lib/src/extensions/log_level_color_extension.dart`。
  - 不改動各 tab 與共用 widget 的列樣式、標頭（圖示塊／Capturing 狀態列）、圖示分頁、空狀態、`StatTile`、2.0x 字體縮放標頭／分頁驗證與 `doc/screenshots/`、`website/public/screenshots/` 截圖重拍（以上均屬 §P49b）。
  - 不修改 `lib/src/ui/layout_inspect/` 疊層色彩與 `InspectorFab`。
  - 不新增任何公開 API：不於 `lib/flutter_inspector_kit.dart` 匯出主題或色票類別，不提供淺色切換或外部主題覆寫參數。
  - 不新增獨立 `ScaffoldMessenger` 包覆儀表板（`SnackBar` 維持既有宿主 `ScaffoldMessenger` 路由行為）。
