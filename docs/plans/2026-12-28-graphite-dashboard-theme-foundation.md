# 實作計畫：石墨深色儀表板主題基礎與 customTab 隔離（Graphite Dashboard Theme Foundation — §P49a）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

- **日期**：2026-12-28
- **規格**：[`docs/features/2026-12-28-graphite-dashboard-theme-foundation.md`](../features/2026-12-28-graphite-dashboard-theme-foundation.md)
- **來源**：[`docs/brainstorm/2026-12-26-features-brainstorm.md`](../brainstorm/2026-12-26-features-brainstorm.md) §P49（拆分為 49a 主題基礎與 49b 各頁樣式；本計畫涵蓋 **49a**）
- **Tech Stack**：Flutter 3.47.8 / Dart 3.13.7（`pubspec.yaml`: `sdk: ^3.10.1`, `flutter: ">=3.10.0"`），純 Flutter Material 3 原生 API，零新增套件依賴
- **驗證基準（2026-12-28 實測）**：`flutter test -r compact` 共 **1060 passed, 1 skipped**（全綠）；`dart analyze lib/ test/` 有 **7** 個既有 `info`（均不在本次異動檔案中），0 errors / 0 warnings
- **修訂**：2026-12-28 依 `plan-verifier` 初審（REVISE，第 1 次修正）修訂：(1) 將 `indicatorPadding` 從 `TabBarThemeData` 移至 `_DashboardTabBar` 的 `TabBar`；(2) 修正 Task 3／Task 4 對 `Theme.of(context)`（localized 實例）的斷言方式；(3) `DashboardModal.show` 改以 `visitAncestorElements` 偵測局部 `Theme`；(4) 精簡 `InspectorTheme`（移除暫時 `ThemeData.dark`、移除錯誤 fallback 註記、補 `fontWeight: FontWeight.w500` 與 `disabledBorder`、`_createDark()` 控制在 50 行內）

## Global Constraints

- **零公開 API 變更**：`lib/flutter_inspector_kit.dart` 不得新增任何 export；`DashboardModal` 不得新增公開或選填建構參數；不提供淺色切換或外部主題覆寫介面。
- **既有色彩契約不動**：`ThemeColor` 原有 5 個舊 token（`color9E9E9E`、`colorF44336`、`colorFF9800`、`color2196F3`、`color4CAF50`）與 `ThemeColor.statusColor` 完整保留不更動；不修改 `ThemeTextStyle`、`log_level_color_extension.dart`、`layout_inspect/`、`InspectorFab`。
- **嚴守 49a / 49b 邊界**：不改動任何 tab 或共用 widget 的列樣式、標頭、圖示分頁、空狀態、截圖，亦不新增獨立 `ScaffoldMessenger`。
- **遵守 `.agents/rules/flutter-styles.md`**：禁止 `_buildX()` Widget 輔助方法（改用獨立私有 `StatelessWidget`）；始終加尾隨逗號；禁止使用 `!`（除非可證明非空，優先以區域變數型別提升或 `??` 取代）；不寫魔術數字（如 `0.16` 抽成 `ThemeColor.tintAlpha`）；測試資料集中置於同檔 `_Data` 類別；單一函式維持簡潔（≤ 50 行）。
- **Flutter 3.35+（實測 3.47.8）型別契約**：`ThemeData` 子主題一律使用 `*ThemeData`（`AppBarThemeData`、`TabBarThemeData`、`BadgeThemeData`、`InputDecorationThemeData`、`ChipThemeData`、`CardThemeData`、`DialogThemeData`、`BottomSheetThemeData`、`DividerThemeData`），且表面元件明確設 `surfaceTintColor: Colors.transparent`。

---

## 1. 實作方向與 Trade-off 分析

### 1.1 資料流與架構設計

本功能**不引入任何新狀態、Notifier 或緩衝區**，資料流是純單向的 InheritedWidget 主題傳遞：

```text
Host MaterialApp / Local Theme (hostTheme)
  │
  ├─► 入口 1：DashboardModal（直接掛載或經 DashboardModal.show）
  │     ├─ 擷取 hostTheme = Theme.of(context)
  │     └─ 注入 Theme(data: InspectorTheme.dark)
  │           └─ _DashboardScaffold（context 必然在深色子樹下）
  │                 ├─ AppBar / ExportReportSheet.show(context, ...) ──► InheritedTheme.capture 繼承深色
  │                 ├─ Built-in Tabs / showDialog / showModalBottomSheet ──► InheritedTheme.capture 繼承深色
  │                 └─ customTab ──► Theme(data: hostTheme) + Material(color: hostTheme.scaffoldBackgroundColor)
  │
  └─► 入口 2：pushInspectorRoute(context, name, builder)
        └─ MaterialPageRoute(settings: RouteSettings(name: name))
              └─ Theme(data: InspectorTheme.dark)
                    └─ Builder(builder: builder) ──► 詳情頁與衍生 bottom sheet / dialog 繼承深色
```

### 1.2 關鍵設計取捨

| 決策點 | 採用方案 | 不採用方案與原因 |
|:---|:---|:---|
| **主題建構與快取** | `abstract final class InspectorTheme` 暴露 `static final ThemeData dark = _createDark();` | 每次 `build()` 重建 `ThemeData`：每次重繪都重新配置大量子主題物件，違反效能原則；改成頂層全域變數則缺乏命名空間與清楚歸屬。 |
| **宿主主題轉帶（`DashboardModal.show`）** | 取得 `final rootContext = Navigator.of(context, rootNavigator: true).context;`；若 `!identical(context, rootContext)`，用 `context.visitAncestorElements` 往上掃描至 `rootContext` 前是否存在 `ancestor.widget is Theme`（含 `AnimatedTheme` 產生的 `Theme`）；僅在命中時呼叫 `Theme.of(context)` 並於 `pageBuilder` 外層包覆 `Theme(data: localTheme, child: modal)` | 1) 呼叫 `Theme.of(rootContext)` 比對 `callerTheme != rootTheme`：會對 root `Navigator` 的 context 產生依賴洩漏、觸發 60+ 欄位深比較，且遇 `Localizations.override` 會誤判。<br>2) 無條件抓 `callerTheme` 包覆：會讓 `MaterialApp` 主題動態切換時 `customTab` 失去響應性。<br>3) 使用 `InheritedTheme.capture`：會把宿主的 `IconTheme`、`ListTileTheme`、`DefaultTextStyle` 滲漏進深色儀表板。 |
| **杜絕外層 `context` 誤用** | `DashboardModal.build` 只負責擷取 `hostTheme` 與包覆 `Theme(data: InspectorTheme.dark)`，將 `DefaultTabController` 與 `Scaffold` 抽出為私有 `StatelessWidget`（`_DashboardScaffold`） | 在同一個 `build` 內用 `Builder` 或留一個外層 `context`：外層 `context` 仍在詞法作用域中，日後維護容易不小心傳進 `ExportReportSheet.show`，導致 sheet 退回宿主淺色主題。 |
| **`customTab` 隔離** | `Theme(data: hostTheme, child: Material(color: hostTheme.scaffoldBackgroundColor, child: customTab))` | 只包 `Theme` 不包 `Material`：未自帶 `Scaffold` 的 `customTab`（如 `ListView`、`Text`）會透出儀表板 `Scaffold` 的 `#13161B` 深底並繼承深色 `DefaultTextStyle`，與淺色宿主元件衝突。 |
| **`pushInspectorRoute` 注入** | `builder: (_) => Theme(data: InspectorTheme.dark, child: Builder(builder: builder))` | 省略 `Builder`（寫成 `(ctx) => Theme(..., child: builder(ctx))`）：`ctx` 位於深色 `Theme` 之上，若詳情頁 `builder(ctx)` 直接讀取 `Theme.of(ctx)` 會拿到宿主主題。 |
| **`surfaceContainerHighest` 選色** | 維持 `#1B1F25`（卡片底）而非 `#2C323B`（邊框色） | 設成 `#2C323B` 會讓 `JsonTreeViewer` 內嵌 `TextField` 的 1px `#2C323B` 邊框隱形，也會讓 `#8A93A0` 的對比度跌破 4.5:1。 |
| **`ChipThemeData` 狀態文字色** | `side` 用 `WidgetStateBorderSide.resolveWith`，`labelStyle` 設 `fontWeight: FontWeight.w500`（維持 M3 `labelLarge` 字重）並用 `WidgetStateColor.resolveWith(...)` | 只設 `secondaryLabelStyle`：M3 `FilterChip` 不讀取 `secondaryLabelStyle`，會導致選中時文字色未切換成 `#2BB5A3`。 |
| **`TabBar.indicatorPadding` 歸屬** | `TabBarThemeData` 僅設 `indicatorSize`、`indicator`、`labelColor`、`unselectedLabelColor`、`dividerColor`；垂直內距 `EdgeInsets.symmetric(vertical: ThemeSize.space4)` 設於 `_DashboardTabBar` 的 `TabBar` widget | 寫在 `TabBarThemeData` 內：Flutter 3.47.8 的 `TabBarThemeData` 建構式無 `indicatorPadding` 參數，會編譯失敗。 |

### 1.3 零破壞性分析與回滾

- **零破壞保證**：
  - `ThemeColor` 舊 5 色與 `statusColor` 不變，既有測試（`network_detail_view_test.dart`、`table_rows_view_test.dart`、`dashboard_modal_test.dart`、`dashboard_error_badge_test.dart`、`export_report_sheet_test.dart`、`inspector_route_filter_test.dart`、`layout_inspect/`）完全相容。
  - `pushInspectorRoute` 保留 `assert(name.startsWith(kInspectorRoutePrefix))` 與 `RouteSettings(name: name)`，不影響 `FlutterInspectorNavigatorObserver` 過濾邏輯。
  - `DashboardModal` 建構式與 `DashboardModal.show` 簽章完全不變。
  - `lib/flutter_inspector_kit.dart` 不新增任何 export。
- **回滾策略**：每個 Task 邊界清晰；若需局部回退，按逆序（Task 5 → 4 → 3 → 2 → 1）revert 即可，無資料庫遷移或外部設定殘留。

---

## 2. 完整檔案異動清單

| 檔案路徑 | 動作 | 預估行數 | 公開 API | 具體變更範圍 |
|:---|:---:|:---:|:---:|:---|
| `lib/src/ui/theme/theme_color.dart` | 修改 | +25 | 否 | 新增 `tintAlpha = 0.16` 與 12 個石墨深色票 token（分三區附角色註解）；完整保留舊 5 色與 `statusColor` |
| `test/ui/theme/theme_color_contrast_test.dart` | 新增 | +135 | — | 鎖定 WCAG 2.1 AA 對比度矩陣（9 前景色 × 雙底色、8 前景色 × 雙底色 16% 淡底、3 組反色／高亮配對）與舊 5 色／`statusColor` 零回歸 |
| `lib/src/ui/theme/inspector_theme.dart` | 新增 | +135 | 否 | 新增 `abstract final class InspectorTheme`，提供快取單例 `static final ThemeData dark` 與完整 `ColorScheme`、`const TextTheme`、9 組 `*ThemeData`（`_createDark()` ≤ 50 行） |
| `lib/src/ui/theme/theme.dart` | 修改 | +4 / −3 | 否 | 內部 barrel 新增 `export 'inspector_theme.dart';` 並更新 library doc comment |
| `test/ui/theme/inspector_theme_test.dart` | 新增 | +160 | — | 驗證 `InspectorTheme.dark` 單例快取、核心 `ColorScheme` / 元件主題欄位（含 `disabledBorder` 與 `fontWeight: FontWeight.w500`）、`primaryContainer` 對比度、`FilterChip` 與 `ChoiceChip` 實渲染選中／未選中色彩 |
| `lib/src/observers/inspector_route_names.dart` | 修改 | +6 / −1 | 否 | `pushInspectorRoute` 以 `Theme(data: InspectorTheme.dark, child: Builder(builder: builder))` 包裹路由內容 |
| `test/observers/inspector_route_theme_test.dart` | 新增 | +165 | — | 驗證 `pushInspectorRoute` 在淺／深宿主下提供深色主題給 `builder(ctx)` 與子樹（驗證 `Theme` widget 實例與 localized `Theme.of` 關鍵欄位）、驗證 `TableRowsView` 儲存格詳情 bottom sheet 繼承深色主題、驗證 prefix debug assert |
| `lib/src/ui/dashboard/dashboard_modal.dart` | 修改 | +50 / −10 | 否 | `DashboardModal.show` 以 `visitAncestorElements` 偵測局部主題轉帶、`DashboardModal.build` 擷取 `hostTheme` 並注入 `InspectorTheme.dark`、抽出 `_DashboardScaffold`、`_DashboardTabBar` 補上 `TabBar.indicatorPadding`、`customTab` 包覆宿主 `Theme` + `Material` |
| `test/ui/dashboard_theme_test.dart` | 新增 | +310 | — | 覆蓋 AC-1（淺／深宿主 × 直接掛載與 `show`、驗證 `Theme` widget 實例、`Theme.of` 關鍵欄位與 `TabBar.indicatorPadding`）、AC-2（`ExportReportSheet`、`showKeyValueEditDialog`、`showInspectorConfirm` 繼承深色）、AC-4（`customTab` 宿主主題與 `Material` 底色隔離，含局部 `Theme` 與 `MaterialApp` 動態切換） |
| `docs/architecture/file-reference.md` | 修改 | +4 / −3 | — | 同步 §6 `dashboard_modal.dart` 與 §7 `inspector_theme.dart`、`theme.dart`、`theme_color.dart` 索引說明 |

---

## 3. TDD-First 任務拆分

**總任務數：5**

| Task | 寫入檔案（Scope） | 依賴 | 執行方式 | 複雜度等級 |
|:---:|:---|:---|:---|:---|
| 1 | `lib/src/ui/theme/theme_color.dart`、`test/ui/theme/theme_color_contrast_test.dart`（新） | 無 | 批次 1（序列起點） | `快/便宜` |
| 2 | `lib/src/ui/theme/inspector_theme.dart`（新）、`lib/src/ui/theme/theme.dart`、`test/ui/theme/inspector_theme_test.dart`（新） | Task 1 | 批次 2（依賴 Task 1 色票） | `標準` |
| 3 | `lib/src/observers/inspector_route_names.dart`、`test/observers/inspector_route_theme_test.dart`（新） | Task 2 | 批次 3（依賴 Task 2 `InspectorTheme.dark`） | `快/便宜` |
| 4 | `lib/src/ui/dashboard/dashboard_modal.dart`、`test/ui/dashboard_theme_test.dart`（新） | Task 2、**Task 3** | 批次 4（**須在 Task 3 後序列執行**：`dashboard_modal.dart` import `inspector_route_names.dart`，編譯範圍重疊） | `標準` |
| 5 | `docs/architecture/file-reference.md` | Task 1–4 | 批次 5（單檔 ≤ 20 行、無公開 API 變更） | `[原地修改]` |

> **並行／序列判準**：任務是否可並行不只看寫入檔案是否重疊，更要看測試的 **compile scope（import 鏈）** 是否重疊。本計畫中 Task 2 依賴 Task 1 的色票、Task 3 依賴 Task 2 的 `InspectorTheme.dark`、Task 4 的 `dashboard_modal.dart` 又直接 import Task 3 正在改的 `inspector_route_names.dart`，因此 **Task 1 → Task 2 → Task 3 → Task 4 → Task 5 全程序列執行**，確保每一步都可獨立編譯與通過測試。

---

### Task 1 `快/便宜`：`ThemeColor` 石墨深色票與 WCAG AA 對比度測試（AC-5）

**Scope（寫入檔案）：**
- Create: `test/ui/theme/theme_color_contrast_test.dart`
- Modify: `lib/src/ui/theme/theme_color.dart`

**Dependencies：** 無

**Interfaces：**
- Consumes：既有的 `ThemeColor`（`lib/src/ui/theme/theme_color.dart`）
- Produces：
  - `ThemeColor.tintAlpha`（`const double = 0.16`）
  - 表面與邊框：`ThemeColor.color13161B`、`ThemeColor.color1B1F25`、`ThemeColor.color2C323B`
  - 文字層級：`ThemeColor.colorE6E9EE`、`ThemeColor.colorA0A8B4`、`ThemeColor.color8A93A0`
  - 強調與語意色：`ThemeColor.color2BB5A3`、`ThemeColor.color62CF8C`、`ThemeColor.colorEDB13A`、`ThemeColor.colorEE8C48`、`ThemeColor.colorF07676`、`ThemeColor.color62A8EC`

- [ ] **Step 1：撰寫失敗測試（Red）**

建立 `test/ui/theme/theme_color_contrast_test.dart`：

```dart
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_inspector_kit/src/ui/theme/theme_color.dart';
import 'package:flutter_test/flutter_test.dart';

class _Data {
  static const double wcagAaThreshold = 4.5;

  static const Map<String, Color> solidBackgrounds = {
    'panel (#13161B)': ThemeColor.color13161B,
    'card (#1B1F25)': ThemeColor.color1B1F25,
  };

  static const Map<String, Color> allForegrounds = {
    'primary text (#E6E9EE)': ThemeColor.colorE6E9EE,
    'secondary text (#A0A8B4)': ThemeColor.colorA0A8B4,
    'hint text (#8A93A0)': ThemeColor.color8A93A0,
    'accent teal (#2BB5A3)': ThemeColor.color2BB5A3,
    'success (#62CF8C)': ThemeColor.color62CF8C,
    'warning (#EDB13A)': ThemeColor.colorEDB13A,
    'client error 4xx (#EE8C48)': ThemeColor.colorEE8C48,
    'error 5xx (#F07676)': ThemeColor.colorF07676,
    'info 3xx (#62A8EC)': ThemeColor.color62A8EC,
  };

  /// All foregrounds permitted on their own 16% tint background
  /// (excludes hint text #8A93A0 per spec).
  static const Map<String, Color> tintableForegrounds = {
    'primary text (#E6E9EE)': ThemeColor.colorE6E9EE,
    'secondary text (#A0A8B4)': ThemeColor.colorA0A8B4,
    'accent teal (#2BB5A3)': ThemeColor.color2BB5A3,
    'success (#62CF8C)': ThemeColor.color62CF8C,
    'warning (#EDB13A)': ThemeColor.colorEDB13A,
    'client error 4xx (#EE8C48)': ThemeColor.colorEE8C48,
    'error 5xx (#F07676)': ThemeColor.colorF07676,
    'info 3xx (#62A8EC)': ThemeColor.color62A8EC,
  };
}

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('ThemeColor graphite WCAG AA contrast', () {
    test('all 9 foreground tokens meet >= 4.5:1 on panel and card surfaces', () {
      for (final bg in _Data.solidBackgrounds.entries) {
        for (final fg in _Data.allForegrounds.entries) {
          final ratio = _contrastRatio(fg.value, bg.value);
          expect(
            ratio,
            greaterThanOrEqualTo(_Data.wcagAaThreshold),
            reason:
                '${fg.key} on ${bg.key} was ${ratio.toStringAsFixed(2)}:1',
          );
        }
      }
    });

    test(
      'all 8 tintable foreground tokens meet >= 4.5:1 on 16% self-tint over '
      'panel and card surfaces',
      () {
        expect(ThemeColor.tintAlpha, 0.16);
        for (final bg in _Data.solidBackgrounds.entries) {
          for (final fg in _Data.tintableForegrounds.entries) {
            final tintedBg = Color.alphaBlend(
              fg.value.withValues(alpha: ThemeColor.tintAlpha),
              bg.value,
            );
            final ratio = _contrastRatio(fg.value, tintedBg);
            expect(
              ratio,
              greaterThanOrEqualTo(_Data.wcagAaThreshold),
              reason:
                  '${fg.key} on 16% tint over ${bg.key} was '
                  '${ratio.toStringAsFixed(2)}:1',
            );
          }
        }
      },
    );

    test('inverted solid and search-highlight pairs meet >= 4.5:1', () {
      final onTeal = _contrastRatio(
        ThemeColor.color13161B,
        ThemeColor.color2BB5A3,
      );
      expect(onTeal, greaterThanOrEqualTo(_Data.wcagAaThreshold));

      final onError = _contrastRatio(
        ThemeColor.color13161B,
        ThemeColor.colorF07676,
      );
      expect(onError, greaterThanOrEqualTo(_Data.wcagAaThreshold));

      final primaryContainer = Color.alphaBlend(
        ThemeColor.color2BB5A3.withValues(alpha: ThemeColor.tintAlpha),
        ThemeColor.color1B1F25,
      );
      final onPrimaryContainer = _contrastRatio(
        ThemeColor.colorE6E9EE,
        primaryContainer,
      );
      expect(onPrimaryContainer, greaterThanOrEqualTo(_Data.wcagAaThreshold));
    });

    test('legacy 5 tokens and statusColor remain unchanged', () {
      expect(ThemeColor.color9E9E9E, const Color(0xFF9E9E9E));
      expect(ThemeColor.colorF44336, const Color(0xFFF44336));
      expect(ThemeColor.colorFF9800, const Color(0xFFFF9800));
      expect(ThemeColor.color2196F3, const Color(0xFF2196F3));
      expect(ThemeColor.color4CAF50, const Color(0xFF4CAF50));

      expect(ThemeColor.statusColor(null), ThemeColor.color9E9E9E);
      expect(
        ThemeColor.statusColor(null, hasError: true),
        ThemeColor.colorF44336,
      );
      expect(ThemeColor.statusColor(200), ThemeColor.color4CAF50);
      expect(ThemeColor.statusColor(301), ThemeColor.color2196F3);
      expect(ThemeColor.statusColor(404), ThemeColor.colorFF9800);
      expect(ThemeColor.statusColor(500), ThemeColor.colorF44336);
    });
  });
}
```

- [ ] **Step 2：執行測試確認失敗（Red）**

```bash
flutter test test/ui/theme/theme_color_contrast_test.dart
```

預期：編譯失敗，提示 `ThemeColor` 尚未定義 `tintAlpha`、`color13161B` 等常數。

- [ ] **Step 3：實作 `lib/src/ui/theme/theme_color.dart`（Green）**

保留原有 5 色與 `statusColor` 不動，新增 `tintAlpha` 與三組石墨深色票：

```dart
import 'package:flutter/material.dart';

/// Color tokens — hex value in the name; role in the comment.
class ThemeColor {
  /// Standard alpha used when tinting a surface with a semantic accent color.
  static const double tintAlpha = 0.16;

  // ────────────────────────────────────────────
  // 舊語意色票（Legacy — 保留待 §P49b 遷移）
  // ────────────────────────────────────────────
  static const Color color9E9E9E = Color(0xFF9E9E9E); // grey — muted text
  static const Color colorF44336 = Color(0xFFF44336); // red — error
  static const Color colorFF9800 = Color(0xFFFF9800); // orange — warning
  static const Color color2196F3 = Color(0xFF2196F3); // blue — info
  static const Color color4CAF50 = Color(0xFF4CAF50); // green — success

  // ────────────────────────────────────────────
  // 表面與邊框（Graphite Surfaces & Borders）
  // ────────────────────────────────────────────
  static const Color color13161B = Color(0xFF13161B); // panel bg / on-accent
  static const Color color1B1F25 = Color(0xFF1B1F25); // card, dialog, input bg
  static const Color color2C323B = Color(0xFF2C323B); // 1px border / divider

  // ────────────────────────────────────────────
  // 文字層級（Typography）
  // ────────────────────────────────────────────
  static const Color colorE6E9EE = Color(0xFFE6E9EE); // primary text
  static const Color colorA0A8B4 = Color(0xFFA0A8B4); // secondary / unselected
  static const Color color8A93A0 = Color(0xFF8A93A0); // hint (never on tint)

  // ────────────────────────────────────────────
  // 強調與語意色（Accent & Semantic）
  // ────────────────────────────────────────────
  static const Color color2BB5A3 = Color(0xFF2BB5A3); // primary teal accent
  static const Color color62CF8C = Color(0xFF62CF8C); // success (2xx)
  static const Color colorEDB13A = Color(0xFFEDB13A); // warning / slow
  static const Color colorEE8C48 = Color(0xFFEE8C48); // client error (4xx)
  static const Color colorF07676 = Color(0xFFF07676); // error / 5xx / badge
  static const Color color62A8EC = Color(0xFF62A8EC); // info / 3xx

  /// Maps an HTTP status code to its display color. [hasError] distinguishes
  /// a transport failure (no status code) from a plain pending/unknown request.
  static Color statusColor(int? statusCode, {bool hasError = false}) {
    if (hasError && statusCode == null) return colorF44336;
    if (statusCode == null) return color9E9E9E;
    if (statusCode >= 500) return colorF44336;
    if (statusCode >= 400) return colorFF9800;
    if (statusCode >= 300) return color2196F3;
    if (statusCode >= 200) return color4CAF50;
    return color9E9E9E;
  }
}
```

- [ ] **Step 4：執行測試與靜態分析（Green）**

```bash
flutter test test/ui/theme/theme_color_contrast_test.dart
dart analyze lib/src/ui/theme/theme_color.dart test/ui/theme/theme_color_contrast_test.dart
```

預期：4 個測試全通過，analyze 0 issues。

---

### Task 2 `標準`：`InspectorTheme.dark` 與內部 barrel 匯出

**Scope（寫入檔案）：**
- Create: `test/ui/theme/inspector_theme_test.dart`
- Create: `lib/src/ui/theme/inspector_theme.dart`
- Modify: `lib/src/ui/theme/theme.dart`

**Dependencies：** Task 1

**Interfaces：**
- Consumes：Task 1 於 `ThemeColor` 新增之 12 個石墨深色票與 `ThemeColor.tintAlpha`，以及既有的 `ThemeSize.radius8`
- Produces：
  - `InspectorTheme.dark`（`static final ThemeData`），定義於 `lib/src/ui/theme/inspector_theme.dart` 並透過 `lib/src/ui/theme/theme.dart` 匯出（不經 `lib/flutter_inspector_kit.dart` 公開）

- [ ] **Step 1：撰寫失敗測試（Red）**

建立 `test/ui/theme/inspector_theme_test.dart`：

```dart
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_inspector_kit/src/ui/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';

class _Data {
  static const double wcagAaThreshold = 4.5;
  static const String selectedFilterLabel = 'Filter Selected';
  static const String unselectedFilterLabel = 'Filter Unselected';
  static const String selectedChoiceLabel = 'Choice Selected';
  static const String unselectedChoiceLabel = 'Choice Unselected';
}

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('InspectorTheme.dark', () {
    test('returns a cached singleton dark Material 3 ThemeData', () {
      final first = InspectorTheme.dark;
      final second = InspectorTheme.dark;

      expect(identical(first, second), isTrue);
      expect(first.useMaterial3, isTrue);
      expect(first.brightness, Brightness.dark);
    });

    test('configures graphite surfaces, colorScheme, and legacy compatibility '
        'colors', () {
      final theme = InspectorTheme.dark;
      final scheme = theme.colorScheme;
      final expectedPrimaryContainer = Color.alphaBlend(
        ThemeColor.color2BB5A3.withValues(alpha: ThemeColor.tintAlpha),
        ThemeColor.color1B1F25,
      );

      expect(theme.scaffoldBackgroundColor, ThemeColor.color13161B);
      expect(theme.canvasColor, ThemeColor.color13161B);
      expect(theme.cardColor, ThemeColor.color1B1F25);
      expect(theme.dividerColor, ThemeColor.color2C323B);
      expect(theme.hintColor, ThemeColor.color8A93A0);
      expect(theme.disabledColor, ThemeColor.color8A93A0);

      expect(scheme.surface, ThemeColor.color13161B);
      expect(scheme.onSurface, ThemeColor.colorE6E9EE);
      expect(scheme.onSurfaceVariant, ThemeColor.colorA0A8B4);
      expect(scheme.surfaceContainerLowest, ThemeColor.color13161B);
      expect(scheme.surfaceContainerLow, ThemeColor.color1B1F25);
      expect(scheme.surfaceContainer, ThemeColor.color1B1F25);
      expect(scheme.surfaceContainerHigh, ThemeColor.color1B1F25);
      expect(scheme.surfaceContainerHighest, ThemeColor.color1B1F25);
      expect(scheme.primary, ThemeColor.color2BB5A3);
      expect(scheme.onPrimary, ThemeColor.color13161B);
      expect(scheme.primaryContainer, expectedPrimaryContainer);
      expect(scheme.onPrimaryContainer, ThemeColor.color2BB5A3);
      expect(scheme.secondary, ThemeColor.color2BB5A3);
      expect(scheme.onSecondary, ThemeColor.color13161B);
      expect(scheme.secondaryContainer, expectedPrimaryContainer);
      expect(scheme.onSecondaryContainer, ThemeColor.color2BB5A3);
      expect(scheme.error, ThemeColor.colorF07676);
      expect(scheme.onError, ThemeColor.color13161B);
      expect(scheme.outline, ThemeColor.color2C323B);
      expect(scheme.outlineVariant, ThemeColor.color2C323B);

      expect(
        _contrastRatio(scheme.onSurface, scheme.primaryContainer),
        greaterThanOrEqualTo(_Data.wcagAaThreshold),
      );
    });

    test('configures component themes and disables Material 3 surface tint', () {
      final theme = InspectorTheme.dark;

      expect(theme.appBarTheme.backgroundColor, ThemeColor.color13161B);
      expect(theme.appBarTheme.foregroundColor, ThemeColor.colorE6E9EE);
      expect(theme.appBarTheme.surfaceTintColor, Colors.transparent);
      expect(theme.appBarTheme.elevation, 0);
      expect(theme.appBarTheme.scrolledUnderElevation, 0);

      expect(theme.tabBarTheme.indicatorSize, TabBarIndicatorSize.tab);
      expect(theme.tabBarTheme.labelColor, ThemeColor.color13161B);
      expect(theme.tabBarTheme.unselectedLabelColor, ThemeColor.colorA0A8B4);
      expect(theme.tabBarTheme.dividerColor, ThemeColor.color2C323B);
      expect(theme.tabBarTheme.indicator, isA<BoxDecoration>());
      final indicator = theme.tabBarTheme.indicator as BoxDecoration;
      expect(indicator.color, ThemeColor.color2BB5A3);

      expect(theme.badgeTheme.backgroundColor, ThemeColor.colorF07676);
      expect(theme.badgeTheme.textColor, ThemeColor.color13161B);

      expect(theme.inputDecorationTheme.filled, isTrue);
      expect(theme.inputDecorationTheme.fillColor, ThemeColor.color1B1F25);
      expect(
        theme.inputDecorationTheme.hintStyle?.color,
        ThemeColor.color8A93A0,
      );
      expect(
        theme.inputDecorationTheme.labelStyle?.color,
        ThemeColor.colorA0A8B4,
      );
      expect(
        theme.inputDecorationTheme.prefixIconColor,
        ThemeColor.colorA0A8B4,
      );
      expect(
        theme.inputDecorationTheme.suffixIconColor,
        ThemeColor.colorA0A8B4,
      );
      expect(
        theme.inputDecorationTheme.focusedBorder?.borderSide.color,
        ThemeColor.color2BB5A3,
      );
      expect(
        theme.inputDecorationTheme.enabledBorder?.borderSide.color,
        ThemeColor.color2C323B,
      );
      expect(
        theme.inputDecorationTheme.disabledBorder?.borderSide.color,
        ThemeColor.color2C323B,
      );
      expect(
        theme.inputDecorationTheme.errorBorder?.borderSide.color,
        ThemeColor.colorF07676,
      );

      expect(theme.chipTheme.labelStyle?.fontWeight, FontWeight.w500);
      expect(theme.chipTheme.surfaceTintColor, Colors.transparent);

      expect(theme.cardTheme.color, ThemeColor.color1B1F25);
      expect(theme.cardTheme.surfaceTintColor, Colors.transparent);
      expect(theme.cardTheme.elevation, 0);

      expect(theme.dialogTheme.backgroundColor, ThemeColor.color1B1F25);
      expect(theme.dialogTheme.surfaceTintColor, Colors.transparent);

      expect(theme.bottomSheetTheme.backgroundColor, ThemeColor.color1B1F25);
      expect(
        theme.bottomSheetTheme.modalBackgroundColor,
        ThemeColor.color1B1F25,
      );
      expect(theme.bottomSheetTheme.surfaceTintColor, Colors.transparent);

      expect(theme.dividerTheme.color, ThemeColor.color2C323B);
      expect(theme.dividerTheme.thickness, 1);

      expect(theme.textTheme.bodyMedium?.color, ThemeColor.colorE6E9EE);
      expect(theme.textTheme.bodySmall?.color, ThemeColor.colorA0A8B4);
      expect(theme.textTheme.labelSmall?.color, ThemeColor.colorA0A8B4);
    });

    testWidgets(
      'FilterChip and ChoiceChip resolve selected and unselected label and '
      'border colors',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: InspectorTheme.dark,
            home: Scaffold(
              body: Wrap(
                children: [
                  FilterChip(
                    label: const Text(_Data.selectedFilterLabel),
                    selected: true,
                    onSelected: (_) {},
                  ),
                  FilterChip(
                    label: const Text(_Data.unselectedFilterLabel),
                    selected: false,
                    onSelected: (_) {},
                  ),
                  ChoiceChip(
                    label: const Text(_Data.selectedChoiceLabel),
                    selected: true,
                    onSelected: (_) {},
                  ),
                  ChoiceChip(
                    label: const Text(_Data.unselectedChoiceLabel),
                    selected: false,
                    onSelected: (_) {},
                  ),
                ],
              ),
            ),
          ),
        );

        Color? labelColorOf(String text) =>
            DefaultTextStyle.of(tester.element(find.text(text))).style.color;

        expect(
          labelColorOf(_Data.selectedFilterLabel),
          ThemeColor.color2BB5A3,
        );
        expect(
          labelColorOf(_Data.unselectedFilterLabel),
          ThemeColor.colorE6E9EE,
        );
        expect(
          labelColorOf(_Data.selectedChoiceLabel),
          ThemeColor.color2BB5A3,
        );
        expect(
          labelColorOf(_Data.unselectedChoiceLabel),
          ThemeColor.colorE6E9EE,
        );

        final side = InspectorTheme.dark.chipTheme.side;
        expect(side, isA<WidgetStateBorderSide>());
        final selectedSide = WidgetStateProperty.resolveAs<BorderSide?>(side, {
          WidgetState.selected,
        });
        final unselectedSide = WidgetStateProperty.resolveAs<BorderSide?>(
          side,
          const <WidgetState>{},
        );
        expect(selectedSide?.color, ThemeColor.color2BB5A3);
        expect(unselectedSide?.color, ThemeColor.color2C323B);
      },
    );
  });
}
```

- [ ] **Step 2：執行測試確認失敗（Red）**

```bash
flutter test test/ui/theme/inspector_theme_test.dart
```

預期：編譯失敗，提示找不到 `InspectorTheme`。

- [ ] **Step 3：實作 `lib/src/ui/theme/inspector_theme.dart` 與更新 `lib/src/ui/theme/theme.dart`（Green）**

建立 `lib/src/ui/theme/inspector_theme.dart`（每個靜態工廠函式精簡在 50 行內，不命名 `_build*`，且不建構丟棄用 `ThemeData.dark`）：

```dart
import 'package:flutter/material.dart';

import 'theme_color.dart';
import 'theme_size.dart';

/// Immutable graphite dark theme used internally by the inspector dashboard
/// and detail routes.
///
/// Not exported from `lib/flutter_inspector_kit.dart`: host apps interact with
/// the inspector through its public API while the inspector keeps its own
/// visual identity independent from the host theme.
abstract final class InspectorTheme {
  /// Cached dark [ThemeData] shared across all inspector entry points.
  static final ThemeData dark = _createDark();

  static final Color _primaryContainer = Color.alphaBlend(
    ThemeColor.color2BB5A3.withValues(alpha: ThemeColor.tintAlpha),
    ThemeColor.color1B1F25,
  );

  static final RoundedRectangleBorder _borderedShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(ThemeSize.radius8),
    side: const BorderSide(color: ThemeColor.color2C323B),
  );

  static ThemeData _createDark() => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: _colorScheme(),
    scaffoldBackgroundColor: ThemeColor.color13161B,
    canvasColor: ThemeColor.color13161B,
    cardColor: ThemeColor.color1B1F25,
    dividerColor: ThemeColor.color2C323B,
    hintColor: ThemeColor.color8A93A0,
    disabledColor: ThemeColor.color8A93A0,
    textTheme: const TextTheme(
      bodySmall: TextStyle(color: ThemeColor.colorA0A8B4),
      labelSmall: TextStyle(color: ThemeColor.colorA0A8B4),
    ),
    appBarTheme: const AppBarThemeData(
      backgroundColor: ThemeColor.color13161B,
      foregroundColor: ThemeColor.colorE6E9EE,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    tabBarTheme: _tabBarTheme(),
    badgeTheme: const BadgeThemeData(
      backgroundColor: ThemeColor.colorF07676,
      textColor: ThemeColor.color13161B,
    ),
    inputDecorationTheme: _inputDecorationTheme(),
    chipTheme: _chipTheme(),
    cardTheme: CardThemeData(
      color: ThemeColor.color1B1F25,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: _borderedShape,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: ThemeColor.color1B1F25,
      surfaceTintColor: Colors.transparent,
      shape: _borderedShape,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: ThemeColor.color1B1F25,
      modalBackgroundColor: ThemeColor.color1B1F25,
      surfaceTintColor: Colors.transparent,
    ),
    dividerTheme: const DividerThemeData(
      color: ThemeColor.color2C323B,
      thickness: 1,
    ),
  );

  static TabBarThemeData _tabBarTheme() => TabBarThemeData(
    indicatorSize: TabBarIndicatorSize.tab,
    indicator: BoxDecoration(
      color: ThemeColor.color2BB5A3,
      borderRadius: BorderRadius.circular(ThemeSize.radius8),
    ),
    labelColor: ThemeColor.color13161B,
    unselectedLabelColor: ThemeColor.colorA0A8B4,
    dividerColor: ThemeColor.color2C323B,
  );

  static ColorScheme _colorScheme() => ColorScheme.dark(
    surface: ThemeColor.color13161B,
    onSurface: ThemeColor.colorE6E9EE,
    onSurfaceVariant: ThemeColor.colorA0A8B4,
    surfaceContainerLowest: ThemeColor.color13161B,
    surfaceContainerLow: ThemeColor.color1B1F25,
    surfaceContainer: ThemeColor.color1B1F25,
    surfaceContainerHigh: ThemeColor.color1B1F25,
    surfaceContainerHighest: ThemeColor.color1B1F25,
    primary: ThemeColor.color2BB5A3,
    onPrimary: ThemeColor.color13161B,
    primaryContainer: _primaryContainer,
    onPrimaryContainer: ThemeColor.color2BB5A3,
    secondary: ThemeColor.color2BB5A3,
    onSecondary: ThemeColor.color13161B,
    secondaryContainer: _primaryContainer,
    onSecondaryContainer: ThemeColor.color2BB5A3,
    error: ThemeColor.colorF07676,
    onError: ThemeColor.color13161B,
    outline: ThemeColor.color2C323B,
    outlineVariant: ThemeColor.color2C323B,
  );

  static OutlineInputBorder _inputBorder(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(ThemeSize.radius8),
    borderSide: BorderSide(color: color),
  );

  static InputDecorationThemeData _inputDecorationTheme() =>
      InputDecorationThemeData(
        filled: true,
        fillColor: ThemeColor.color1B1F25,
        hintStyle: const TextStyle(color: ThemeColor.color8A93A0),
        labelStyle: const TextStyle(color: ThemeColor.colorA0A8B4),
        prefixIconColor: ThemeColor.colorA0A8B4,
        suffixIconColor: ThemeColor.colorA0A8B4,
        border: _inputBorder(ThemeColor.color2C323B),
        enabledBorder: _inputBorder(ThemeColor.color2C323B),
        disabledBorder: _inputBorder(ThemeColor.color2C323B),
        focusedBorder: _inputBorder(ThemeColor.color2BB5A3),
        errorBorder: _inputBorder(ThemeColor.colorF07676),
        focusedErrorBorder: _inputBorder(ThemeColor.colorF07676),
      );

  static ChipThemeData _chipTheme() => ChipThemeData(
    backgroundColor: ThemeColor.color1B1F25,
    selectedColor: ThemeColor.color2BB5A3.withValues(
      alpha: ThemeColor.tintAlpha,
    ),
    checkmarkColor: ThemeColor.color2BB5A3,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ThemeSize.radius8),
    ),
    side: WidgetStateBorderSide.resolveWith((states) {
      final color = states.contains(WidgetState.selected)
          ? ThemeColor.color2BB5A3
          : ThemeColor.color2C323B;
      return BorderSide(color: color);
    }),
    labelStyle: TextStyle(
      fontWeight: FontWeight.w500,
      color: WidgetStateColor.resolveWith((states) {
        return states.contains(WidgetState.selected)
            ? ThemeColor.color2BB5A3
            : ThemeColor.colorE6E9EE;
      }),
    ),
  );
}
```

更新 `lib/src/ui/theme/theme.dart`：

```dart
/// Barrel for the inspector's design tokens and internal theme. Import this
/// one file to get every token class ([ThemeSize], [ThemePadding],
/// [ThemeColor], [ThemeTextStyle], [ThemeFontSize]) and [InspectorTheme].
library;

export 'inspector_theme.dart';
export 'theme_color.dart';
export 'theme_padding.dart';
export 'theme_size.dart';
export 'theme_textstyle.dart';
```

- [ ] **Step 4：執行測試與靜態分析（Green）**

```bash
flutter test test/ui/theme/inspector_theme_test.dart test/ui/theme/theme_color_contrast_test.dart
dart analyze lib/src/ui/theme/ test/ui/theme/
```

預期：所有測試通過，analyze 0 issues。

---

### Task 3 `快/便宜`：`pushInspectorRoute` 深色主題注入（AC-3）

**Scope（寫入檔案）：**
- Create: `test/observers/inspector_route_theme_test.dart`
- Modify: `lib/src/observers/inspector_route_names.dart`

**Dependencies：** Task 2

**Interfaces：**
- Consumes：`InspectorTheme.dark`（`lib/src/ui/theme/inspector_theme.dart`）、既有的 `TableRowsView`（`lib/src/ui/dashboard/tabs/database/table_rows_view.dart`）
- Produces：`pushInspectorRoute(BuildContext context, String name, WidgetBuilder builder)`（簽章不變，推入之路由皆自動包覆 `Theme(data: InspectorTheme.dark, child: Builder(builder: builder))`）

- [ ] **Step 1：撰寫失敗測試（Red）**

建立 `test/observers/inspector_route_theme_test.dart`：

```dart
import 'package:flutter/material.dart';
import 'package:flutter_inspector_kit/src/models/database_browser_source.dart';
import 'package:flutter_inspector_kit/src/observers/inspector_route_names.dart';
import 'package:flutter_inspector_kit/src/ui/dashboard/tabs/database/table_rows_view.dart';
import 'package:flutter_inspector_kit/src/ui/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';

class _Data {
  static const String openButtonLabel = 'Open detail';
  static const String detailMarker = 'Inspector Detail Content';
  static const String tableName = 'users';
  static const String cellValue = 'cell_payload';
  static const String invalidRouteName = '/host_page';
}

class _FakeTableSource implements DatabaseBrowserSource {
  @override
  String get name => 'fake';

  @override
  Future<List<DatabaseTableInfo>> listTables() async => const [
    DatabaseTableInfo(name: _Data.tableName, rowCount: 1),
  ];

  @override
  Future<DatabaseTablePage> fetchRows(
    String tableName, {
    int limit = 200,
    int offset = 0,
  }) async {
    return const DatabaseTablePage(
      columns: ['value'],
      rows: [
        [_Data.cellValue],
      ],
      totalRows: 1,
    );
  }
}

void _expectInspectorDark(ThemeData? actual) {
  expect(actual, isNotNull);
  if (actual == null) return;
  expect(actual.brightness, Brightness.dark);
  expect(actual.scaffoldBackgroundColor, ThemeColor.color13161B);
  expect(actual.cardColor, ThemeColor.color1B1F25);
  expect(actual.dividerColor, ThemeColor.color2C323B);
  expect(actual.colorScheme, InspectorTheme.dark.colorScheme);
  expect(actual.dialogTheme, InspectorTheme.dark.dialogTheme);
  expect(actual.bottomSheetTheme, InspectorTheme.dark.bottomSheetTheme);
  expect(actual.tabBarTheme, InspectorTheme.dark.tabBarTheme);
}

void main() {
  group('pushInspectorRoute theme injection', () {
    for (final hostCase in <(String, ThemeData)>[
      ('light host', ThemeData.light()),
      ('dark host', ThemeData.dark()),
    ]) {
      testWidgets(
        'injects InspectorTheme.dark to both builder(ctx) and descendants '
        'under ${hostCase.$1}',
        (tester) async {
          ThemeData? builderCtxTheme;
          ThemeData? descendantTheme;

          await tester.pumpWidget(
            MaterialApp(
              theme: hostCase.$2,
              home: Scaffold(
                body: Builder(
                  builder: (context) => ElevatedButton(
                    onPressed: () {
                      pushInspectorRoute(
                        context,
                        kInspectorLogDetailRoute,
                        (routeCtx) {
                          builderCtxTheme = Theme.of(routeCtx);
                          return Scaffold(
                            body: Builder(
                              builder: (childCtx) {
                                descendantTheme = Theme.of(childCtx);
                                return const Text(_Data.detailMarker);
                              },
                            ),
                          );
                        },
                      );
                    },
                    child: const Text(_Data.openButtonLabel),
                  ),
                ),
              ),
            ),
          );

          await tester.tap(find.text(_Data.openButtonLabel));
          await tester.pumpAndSettle();

          expect(find.text(_Data.detailMarker), findsOneWidget);
          final injectedThemeWidget = tester.widget<Theme>(
            find
                .ancestor(
                  of: find.text(_Data.detailMarker),
                  matching: find.byType(Theme),
                )
                .first,
          );
          expect(injectedThemeWidget.data, same(InspectorTheme.dark));
          _expectInspectorDark(builderCtxTheme);
          _expectInspectorDark(descendantTheme);
        },
      );
    }

    testWidgets(
      'bottom sheet opened from a pushed detail page inherits '
      'InspectorTheme.dark under light host',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.light(),
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    pushInspectorRoute(
                      context,
                      kInspectorTableRowsRoute,
                      (_) => TableRowsView(
                        source: _FakeTableSource(),
                        tableName: _Data.tableName,
                      ),
                    );
                  },
                  child: const Text(_Data.openButtonLabel),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text(_Data.openButtonLabel));
        await tester.pumpAndSettle();

        await tester.tap(find.text(_Data.cellValue));
        await tester.pumpAndSettle();

        final sheetElement = tester.element(find.text('Cell Details'));
        final sheetTheme = Theme.of(sheetElement);
        _expectInspectorDark(sheetTheme);
        expect(
          sheetTheme.bottomSheetTheme.modalBackgroundColor,
          ThemeColor.color1B1F25,
        );
      },
    );

    testWidgets('still asserts that route name uses kInspectorRoutePrefix', (
      tester,
    ) async {
      late BuildContext capturedContext;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              capturedContext = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(
        () => pushInspectorRoute(
          capturedContext,
          _Data.invalidRouteName,
          (_) => const SizedBox.shrink(),
        ),
        throwsAssertionError,
      );
    });
  });
}
```

- [ ] **Step 2：執行測試確認失敗（Red）**

```bash
flutter test test/observers/inspector_route_theme_test.dart
```

預期：前 3 個主題測試失敗（`builderCtxTheme`、`descendantTheme`、`sheetTheme` 為宿主主題而非 `InspectorTheme.dark`）。

- [ ] **Step 3：修改 `lib/src/observers/inspector_route_names.dart`（Green）**

新增匯入 `../ui/theme/inspector_theme.dart`，並更新 `pushInspectorRoute`：

```dart
import 'package:flutter/material.dart';

import '../ui/theme/inspector_theme.dart';
```

```dart
void pushInspectorRoute(
  BuildContext context,
  String name,
  WidgetBuilder builder,
) {
  assert(
    name.startsWith(kInspectorRoutePrefix),
    'Inspector route name "$name" must start with '
    '"$kInspectorRoutePrefix" or the navigator observer will leak it into '
    'the host app history.',
  );
  Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      settings: RouteSettings(name: name),
      builder: (_) => Theme(
        data: InspectorTheme.dark,
        child: Builder(builder: builder),
      ),
    ),
  );
}
```

- [ ] **Step 4：執行測試與回歸驗證（Green）**

```bash
flutter test test/observers/inspector_route_theme_test.dart test/observers/inspector_route_filter_test.dart
dart analyze lib/src/observers/inspector_route_names.dart test/observers/inspector_route_theme_test.dart
```

預期：兩支測試檔全數通過（含既有 `inspector_route_filter_test.dart` 零退化），analyze 0 issues。

---

### Task 4 `標準`：`DashboardModal` 深色主題注入與 `customTab` 隔離（AC-1、AC-2、AC-4）

**Scope（寫入檔案）：**
- Create: `test/ui/dashboard_theme_test.dart`
- Modify: `lib/src/ui/dashboard/dashboard_modal.dart`

**Dependencies：** Task 2、Task 3（`dashboard_modal.dart` import `inspector_route_names.dart`，須待 Task 3 完成後執行）

**Interfaces：**
- Consumes：`InspectorTheme.dark`、`ThemeSize.space4`（`lib/src/ui/theme/theme.dart`）、既有的 `DashboardModal`、`ExportReportSheet`、`StorageTab`
- Produces：
  - `DashboardModal` 建構式與 `DashboardModal.show(...)` 公開簽章不變
  - 私有 `_DashboardScaffold` 確保整個 `Scaffold`、`AppBar`、`TabBarView` 與衍生 dialog / sheet 位於 `InspectorTheme.dark` 子樹之下
  - `_DashboardTabBar` 內 `TabBar` 套用 `indicatorPadding: const EdgeInsets.symmetric(vertical: ThemeSize.space4)`
  - `customTab` 隔離包覆宿主 `Theme` + `Material(color: hostTheme.scaffoldBackgroundColor)`

- [ ] **Step 1：撰寫失敗測試（Red）**

建立 `test/ui/dashboard_theme_test.dart`：

```dart
import 'package:flutter/material.dart';
import 'package:flutter_inspector_kit/src/core/flutter_inspector.dart';
import 'package:flutter_inspector_kit/src/models/key_value_browser_source.dart';
import 'package:flutter_inspector_kit/src/ui/dashboard/dashboard_modal.dart';
import 'package:flutter_inspector_kit/src/ui/dashboard/export_report_sheet.dart';
import 'package:flutter_inspector_kit/src/ui/dashboard/tabs/console_tab.dart';
import 'package:flutter_inspector_kit/src/ui/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';

class _Data {
  static const String openButtonLabel = 'Open dashboard';
  static const String customTabTitle = 'HostTab';
  static const String customBodyText = 'Host Custom Tab Body';
  static const String kvKey = 'api_token';
  static const String kvValue = 'secret_123';

  static final ThemeData customLightHostTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: const Color(0xFFFDF8F0),
    colorScheme: const ColorScheme.light(primary: Color(0xFF6A1B9A)),
  );

  static final ThemeData customDarkHostTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: const Color(0xFF0A192F),
    colorScheme: const ColorScheme.dark(primary: Color(0xFFFF6D00)),
  );

  static final ThemeData localOverrideHostTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: const Color(0xFFEEF7F2),
    colorScheme: const ColorScheme.light(primary: Color(0xFF00695C)),
  );
}

class _FakeKvSource implements KeyValueBrowserSource {
  @override
  String get name => 'Prefs';

  @override
  Future<List<KeyValueEntry>> listAll() async => const [
    KeyValueEntry(
      key: _Data.kvKey,
      value: _Data.kvValue,
      type: KeyValueType.string,
    ),
  ];

  @override
  Future<void> setValue(String key, Object? value) async {}

  @override
  Future<void> remove(String key) async {}

  @override
  Future<void> clear() async {}
}

void _expectInspectorDark(ThemeData actual) {
  expect(actual.brightness, Brightness.dark);
  expect(actual.scaffoldBackgroundColor, ThemeColor.color13161B);
  expect(actual.cardColor, ThemeColor.color1B1F25);
  expect(actual.dividerColor, ThemeColor.color2C323B);
  expect(actual.colorScheme, InspectorTheme.dark.colorScheme);
  expect(actual.dialogTheme, InspectorTheme.dark.dialogTheme);
  expect(actual.bottomSheetTheme, InspectorTheme.dark.bottomSheetTheme);
  expect(actual.tabBarTheme, InspectorTheme.dark.tabBarTheme);
}

void main() {
  group('DashboardModal dark theme consistency (AC-1)', () {
    for (final hostCase in <(String, ThemeData)>[
      ('light host', ThemeData.light()),
      ('dark host', ThemeData.dark()),
    ]) {
      testWidgets('direct mount uses InspectorTheme.dark under ${hostCase.$1}', (
        tester,
      ) async {
        final inspector = FlutterInspector(
          navigatorKey: GlobalKey<NavigatorState>(),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: hostCase.$2,
            home: DashboardModal(inspector: inspector),
          ),
        );

        final dashboardScaffold = find.descendant(
          of: find.byType(DashboardModal),
          matching: find.byType(Scaffold),
        );
        final injectedTheme = tester.widget<Theme>(
          find
              .ancestor(of: dashboardScaffold, matching: find.byType(Theme))
              .first,
        );
        expect(injectedTheme.data, same(InspectorTheme.dark));

        final scaffoldTheme = Theme.of(tester.element(dashboardScaffold));
        final consoleTheme = Theme.of(tester.element(find.byType(ConsoleTab)));
        _expectInspectorDark(scaffoldTheme);
        _expectInspectorDark(consoleTheme);

        final tabBar = tester.widget<TabBar>(find.byType(TabBar));
        expect(
          tabBar.indicatorPadding,
          const EdgeInsets.symmetric(vertical: ThemeSize.space4),
        );
      });

      testWidgets(
        'DashboardModal.show uses InspectorTheme.dark under ${hostCase.$1}',
        (tester) async {
          final inspector = FlutterInspector(
            navigatorKey: GlobalKey<NavigatorState>(),
          );

          await tester.pumpWidget(
            MaterialApp(
              theme: hostCase.$2,
              home: Scaffold(
                body: Builder(
                  builder: (context) => ElevatedButton(
                    onPressed: () => DashboardModal.show(context, inspector),
                    child: const Text(_Data.openButtonLabel),
                  ),
                ),
              ),
            ),
          );

          await tester.tap(find.text(_Data.openButtonLabel));
          await tester.pumpAndSettle();

          final dashboardScaffold = find.descendant(
            of: find.byType(DashboardModal),
            matching: find.byType(Scaffold),
          );
          final injectedTheme = tester.widget<Theme>(
            find
                .ancestor(of: dashboardScaffold, matching: find.byType(Theme))
                .first,
          );
          expect(injectedTheme.data, same(InspectorTheme.dark));

          final consoleTheme = Theme.of(
            tester.element(find.byType(ConsoleTab)),
          );
          _expectInspectorDark(consoleTheme);
        },
      );
    }
  });

  group('DashboardModal dialog and bottom sheet inheritance (AC-2)', () {
    testWidgets(
      'ExportReportSheet inherits InspectorTheme.dark under light host',
      (tester) async {
        final inspector = FlutterInspector(
          navigatorKey: GlobalKey<NavigatorState>(),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.light(),
            home: DashboardModal(inspector: inspector),
          ),
        );

        await tester.tap(find.byIcon(Icons.ios_share));
        await tester.pumpAndSettle();

        final sheetTheme = Theme.of(
          tester.element(find.byType(ExportReportSheet)),
        );
        _expectInspectorDark(sheetTheme);
        expect(
          sheetTheme.bottomSheetTheme.modalBackgroundColor,
          ThemeColor.color1B1F25,
        );
      },
    );

    testWidgets(
      'showKeyValueEditDialog and showInspectorConfirm inherit '
      'InspectorTheme.dark under light host',
      (tester) async {
        final inspector = FlutterInspector(
          navigatorKey: GlobalKey<NavigatorState>(),
          keyValueSources: [_FakeKvSource()],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.light(),
            home: DashboardModal(inspector: inspector),
          ),
        );

        await tester.tap(find.text('Storage'));
        await tester.pumpAndSettle();

        // Trigger showKeyValueEditDialog.
        await tester.tap(find.byIcon(Icons.edit));
        await tester.pumpAndSettle();
        final editDialogTheme = Theme.of(
          tester.element(find.byType(AlertDialog)),
        );
        _expectInspectorDark(editDialogTheme);
        expect(
          editDialogTheme.dialogTheme.backgroundColor,
          ThemeColor.color1B1F25,
        );

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Trigger showInspectorConfirm.
        await tester.tap(find.byIcon(Icons.delete_outline));
        await tester.pumpAndSettle();
        final confirmDialogTheme = Theme.of(
          tester.element(find.byType(AlertDialog)),
        );
        _expectInspectorDark(confirmDialogTheme);
        expect(
          confirmDialogTheme.dialogTheme.backgroundColor,
          ThemeColor.color1B1F25,
        );
      },
    );
  });

  group('DashboardModal customTab host theme isolation (AC-4)', () {
    for (final hostCase in <(String, ThemeData)>[
      ('custom light host', _Data.customLightHostTheme),
      ('custom dark host', _Data.customDarkHostTheme),
    ]) {
      testWidgets(
        'direct mount restores ${hostCase.$1} theme and Material surface '
        'for customTab',
        (tester) async {
          final inspector = FlutterInspector(
            navigatorKey: GlobalKey<NavigatorState>(),
            customTab: const Text(_Data.customBodyText),
            customTabTitle: _Data.customTabTitle,
          );

          await tester.pumpWidget(
            MaterialApp(
              theme: hostCase.$2,
              home: DashboardModal(inspector: inspector),
            ),
          );

          await tester.tap(find.text(_Data.customTabTitle));
          await tester.pumpAndSettle();

          final customElement = tester.element(find.text(_Data.customBodyText));
          final customTheme = Theme.of(customElement);
          expect(customTheme.brightness, hostCase.$2.brightness);
          expect(
            customTheme.scaffoldBackgroundColor,
            hostCase.$2.scaffoldBackgroundColor,
          );
          expect(
            customTheme.colorScheme.primary,
            hostCase.$2.colorScheme.primary,
          );

          final wrappingMaterial = tester.widget<Material>(
            find
                .ancestor(
                  of: find.text(_Data.customBodyText),
                  matching: find.byType(Material),
                )
                .first,
          );
          expect(wrappingMaterial.color, hostCase.$2.scaffoldBackgroundColor);
        },
      );
    }

    testWidgets(
      'DashboardModal.show preserves live MaterialApp theme updates for '
      'customTab when no local Theme override exists',
      (tester) async {
        final hostThemeNotifier = ValueNotifier<ThemeData>(
          _Data.customLightHostTheme,
        );
        addTearDown(hostThemeNotifier.dispose);

        final inspector = FlutterInspector(
          navigatorKey: GlobalKey<NavigatorState>(),
          customTab: const Text(_Data.customBodyText),
          customTabTitle: _Data.customTabTitle,
        );

        await tester.pumpWidget(
          ValueListenableBuilder<ThemeData>(
            valueListenable: hostThemeNotifier,
            builder: (context, theme, _) => MaterialApp(
              theme: theme,
              home: Scaffold(
                body: Builder(
                  builder: (homeContext) => ElevatedButton(
                    onPressed: () =>
                        DashboardModal.show(homeContext, inspector),
                    child: const Text(_Data.openButtonLabel),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text(_Data.openButtonLabel));
        await tester.pumpAndSettle();
        await tester.tap(find.text(_Data.customTabTitle));
        await tester.pumpAndSettle();

        expect(
          Theme.of(
            tester.element(find.text(_Data.customBodyText)),
          ).scaffoldBackgroundColor,
          _Data.customLightHostTheme.scaffoldBackgroundColor,
        );

        // Switch host MaterialApp theme while dashboard is open.
        hostThemeNotifier.value = _Data.customDarkHostTheme;
        await tester.pumpAndSettle();

        final updatedCustomTheme = Theme.of(
          tester.element(find.text(_Data.customBodyText)),
        );
        expect(
          updatedCustomTheme.scaffoldBackgroundColor,
          _Data.customDarkHostTheme.scaffoldBackgroundColor,
        );
        expect(
          updatedCustomTheme.colorScheme.primary,
          _Data.customDarkHostTheme.colorScheme.primary,
        );
      },
    );

    testWidgets(
      'DashboardModal.show forwards a nested local Theme to customTab while '
      'keeping built-in tabs dark',
      (tester) async {
        final inspector = FlutterInspector(
          navigatorKey: GlobalKey<NavigatorState>(),
          customTab: const Text(_Data.customBodyText),
          customTabTitle: _Data.customTabTitle,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: _Data.customLightHostTheme,
            home: Theme(
              data: _Data.localOverrideHostTheme,
              child: Scaffold(
                body: Builder(
                  builder: (localContext) => ElevatedButton(
                    onPressed: () =>
                        DashboardModal.show(localContext, inspector),
                    child: const Text(_Data.openButtonLabel),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text(_Data.openButtonLabel));
        await tester.pumpAndSettle();

        // Built-in tab must remain InspectorTheme.dark.
        _expectInspectorDark(Theme.of(tester.element(find.byType(ConsoleTab))));

        // Custom tab must receive the local override theme, not root or dark.
        await tester.tap(find.text(_Data.customTabTitle));
        await tester.pumpAndSettle();

        final customTheme = Theme.of(
          tester.element(find.text(_Data.customBodyText)),
        );
        expect(
          customTheme.scaffoldBackgroundColor,
          _Data.localOverrideHostTheme.scaffoldBackgroundColor,
        );
        expect(
          customTheme.colorScheme.primary,
          _Data.localOverrideHostTheme.colorScheme.primary,
        );

        final wrappingMaterial = tester.widget<Material>(
          find
              .ancestor(
                of: find.text(_Data.customBodyText),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(
          wrappingMaterial.color,
          _Data.localOverrideHostTheme.scaffoldBackgroundColor,
        );
      },
    );
  });
}
```

- [ ] **Step 2：執行測試確認失敗（Red）**

```bash
flutter test test/ui/dashboard_theme_test.dart
```

預期：AC-1、AC-2、AC-4 相關測試失敗（`DashboardModal` 尚未注入 `InspectorTheme.dark` 且尚未隔離 `customTab`）。

- [ ] **Step 3：修改 `lib/src/ui/dashboard/dashboard_modal.dart`（Green）**

1. 新增匯入 `../theme/theme.dart`（同時取得 `InspectorTheme` 與 `ThemeSize`）。
2. 修改 `DashboardModal.show`（以 `visitAncestorElements` 偵測局部 `Theme`）與 `DashboardModal.build`，抽出 `_DashboardScaffold`，並在 `_DashboardTabBar` 的 `TabBar` 補上 `indicatorPadding`（不更改 `_BadgeTabLabel`、`_LayoutBoundaryToggleAction`、`_LayoutInspectAction`）：

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/flutter_inspector.dart';
import '../../models/log_level.dart';
import '../../observers/inspector_route_names.dart';
import '../layout_inspect/layout_inspect_overlay.dart';
import '../theme/theme.dart';
import 'export_report_sheet.dart';
import 'tabs/console_tab.dart';
import 'tabs/database_tab.dart';
import 'tabs/navigator_tab.dart';
import 'tabs/network_tab.dart';
import 'tabs/storage_tab.dart';

/// The full-screen modal container for the inspector dashboard.
class DashboardModal extends StatelessWidget {
  const DashboardModal({
    required this.inspector,
    this.initialIndex = 0,
    super.key,
  });

  final FlutterInspector inspector;

  /// The tab selected when the dashboard opens. Console (0), Network (1),
  /// Navigator (2), Database (3).
  final int initialIndex;

  /// Displays the dashboard modal.
  static void show(
    BuildContext context,
    FlutterInspector inspector, {
    int initialIndex = 0,
  }) {
    final rootContext = Navigator.of(context, rootNavigator: true).context;
    final localTheme = _hasLocalThemeBelowRoot(context, rootContext)
        ? Theme.of(context)
        : null;

    showGeneralDialog(
      context: context,
      routeSettings: const RouteSettings(name: kInspectorDashboardRoute),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        final modal = DashboardModal(
          inspector: inspector,
          initialIndex: initialIndex,
        );
        if (localTheme == null) return modal;
        return Theme(data: localTheme, child: modal);
      },
    );
  }

  /// Returns whether [context] has a local [Theme] ancestor below
  /// [rootContext] (including the [Theme] produced by [AnimatedTheme]).
  static bool _hasLocalThemeBelowRoot(
    BuildContext context,
    BuildContext rootContext,
  ) {
    if (identical(context, rootContext)) return false;
    var found = false;
    context.visitAncestorElements((ancestor) {
      if (identical(ancestor, rootContext)) return false;
      if (ancestor.widget is Theme) {
        found = true;
        return false;
      }
      return true;
    });
    return found;
  }

  @override
  Widget build(BuildContext context) {
    final hostTheme = Theme.of(context);
    return Theme(
      data: InspectorTheme.dark,
      child: _DashboardScaffold(
        inspector: inspector,
        initialIndex: initialIndex,
        hostTheme: hostTheme,
      ),
    );
  }
}

/// Inner scaffold mounted strictly under [InspectorTheme.dark] so its
/// [BuildContext] — including modal sheets and dialogs opened from its
/// subtree — always inherits the inspector theme, while [hostTheme] is
/// restored exclusively for [FlutterInspector.customTab].
class _DashboardScaffold extends StatelessWidget {
  const _DashboardScaffold({
    required this.inspector,
    required this.initialIndex,
    required this.hostTheme,
  });

  final FlutterInspector inspector;
  final int initialIndex;
  final ThemeData hostTheme;

  @override
  Widget build(BuildContext context) {
    final customTab = inspector.customTab;
    final hasCustomTab = customTab != null;
    // Storage is opt-in: without a registered source the tab would be empty.
    final hasStorageTab = inspector.keyValueSources.isNotEmpty;
    final tabCount = 4 + (hasStorageTab ? 1 : 0) + (hasCustomTab ? 1 : 0);

    return DefaultTabController(
      length: tabCount,
      initialIndex: initialIndex.clamp(0, tabCount - 1),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Flutter Inspector'),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).pop(),
          ),
          actions: [
            if (kDebugMode) _LayoutBoundaryToggleAction(inspector: inspector),
            const _LayoutInspectAction(),
            IconButton(
              icon: const Icon(Icons.ios_share),
              tooltip: 'Export diagnostic report',
              onPressed: () => ExportReportSheet.show(context, inspector),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(kTextTabBarHeight),
            child: _DashboardTabBar(
              inspector: inspector,
              hasStorageTab: hasStorageTab,
              hasCustomTab: hasCustomTab,
              customTabTitle: inspector.customTabTitle,
            ),
          ),
        ),
        body: TabBarView(
          children: [
            ConsoleTab(inspector: inspector),
            NetworkTab(inspector: inspector),
            NavigatorTab(inspector: inspector),
            DatabaseTab(inspector: inspector),
            // Keep this list in the same order as the tabs above.
            if (hasStorageTab) StorageTab(inspector: inspector),
            if (customTab != null)
              Theme(
                data: hostTheme,
                child: Material(
                  color: hostTheme.scaffoldBackgroundColor,
                  child: customTab,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
```

並在 `_DashboardTabBarState.build` 內的 `TabBar(...)` 加上 `indicatorPadding`：

```dart
    return TabBar(
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      indicatorPadding: const EdgeInsets.symmetric(vertical: ThemeSize.space4),
      tabs: [
        Tab(
          child: _BadgeTabLabel(count: consoleErrorCount, label: 'Console'),
        ),
        Tab(
          child: _BadgeTabLabel(count: networkErrorCount, label: 'Network'),
        ),
        const Tab(text: 'Navigator'),
        const Tab(text: 'Database'),
        // Keep this list in the same order as TabBarView's children.
        if (widget.hasStorageTab) const Tab(text: 'Storage'),
        if (widget.hasCustomTab) Tab(text: widget.customTabTitle ?? 'Custom'),
      ],
    );
```

- [ ] **Step 4：執行測試與回歸驗證（Green）**

```bash
flutter test test/ui/dashboard_theme_test.dart test/ui/dashboard_modal_test.dart test/ui/dashboard_error_badge_test.dart test/ui/export_report_sheet_test.dart
dart analyze lib/src/ui/dashboard/dashboard_modal.dart test/ui/dashboard_theme_test.dart
```

預期：所有測試通過，analyze 0 issues。

---

### Task 5 `[原地修改]`：同步 `docs/architecture/file-reference.md`

**Scope（寫入檔案）：**
- Modify: `docs/architecture/file-reference.md`

**Dependencies：** Task 1–4

**Interfaces：** 無（純架構文件索引更新）

- [ ] **Step 1：更新 `docs/architecture/file-reference.md`**

1. 在 §6 的 `dashboard_modal.dart` 一列補充「注入 `InspectorTheme.dark` 石墨深色主題並隔離 `customTab` 宿主主題」。
2. 在 §7（`lib/src/ui/theme/`）新增 `inspector_theme.dart` 一列，並更新 `theme.dart` 與 `theme_color.dart` 說明：
   - `lib/src/ui/theme/inspector_theme.dart` | `InspectorTheme` | 建構並快取儀表板與詳情頁共用的石墨深色 `ThemeData`（`InspectorTheme.dark`，含 `ColorScheme` 與共用元件主題；內部型別，不從公開 barrel 匯出）。
   - `lib/src/ui/theme/theme.dart` | - | 內部 Barrel 檔案，導出所有設計 Token 與 `InspectorTheme`。
   - `lib/src/ui/theme/theme_color.dart` | `ThemeColor` | 定義石墨深色票（12 色與 `tintAlpha`）、舊語意色票與 HTTP status code 語意配色映射方法。

- [ ] **Step 2：確認修改範圍乾淨**

```bash
git diff -- docs/architecture/file-reference.md
```

---

## 4. 實測驗收清單（對應規格 AC-1 ~ AC-6）

實作完成後，依序執行下列命令驗證所有驗收條件：

| AC | 規格要求 | 驗證指令與通過條件 |
|:---:|:---|:---|
| **AC-1** | 儀表板本體主題一致性（淺／深宿主 × 直接掛載與 `DashboardModal.show`） | `flutter test test/ui/dashboard_theme_test.dart --plain-name "AC-1"` 全綠 |
| **AC-2** | 內部 Dialog（`showKeyValueEditDialog`、`showInspectorConfirm`）與 Bottom Sheet（`ExportReportSheet`）繼承深色主題 | `flutter test test/ui/dashboard_theme_test.dart --plain-name "AC-2"` 全綠 |
| **AC-3** | `pushInspectorRoute` 詳情頁（含 `builder(ctx)` 與子樹）及 `TableRowsView` 儲存格詳情表單繼承深色主題；`NavigatorObserver` 過濾零退化 | `flutter test test/observers/inspector_route_theme_test.dart test/observers/inspector_route_filter_test.dart` 全綠 |
| **AC-4** | `customTab` 宿主主題與 `Material` 底色隔離（含直接掛載、`DashboardModal.show`、局部 `Theme` 覆寫與 `MaterialApp` 主題動態切換） | `flutter test test/ui/dashboard_theme_test.dart --plain-name "AC-4"` 全綠 |
| **AC-5** | 新色票 WCAG 2.1 AA 對比度鎖定（9 前景色 × 雙底色、8 淡底色 × 雙底色、3 反色／高亮配對均 ≥ 4.5:1） | `flutter test test/ui/theme/theme_color_contrast_test.dart test/ui/theme/inspector_theme_test.dart` 全綠 |
| **AC-6** | 零公開 API 變更、既有測試無須改舊色斷言、格式與靜態分析合規 | 執行下方全套驗證指令，全部通過且無新增警告 |

### 最終全套驗證指令

```bash
# 1. 確認 lib/flutter_inspector_kit.dart 零異動（AC-6）
git diff -- lib/flutter_inspector_kit.dart

# 2. 格式檢查
dart format --output=none --set-exit-if-changed lib/src/ui/theme/ lib/src/ui/dashboard/dashboard_modal.dart lib/src/observers/inspector_route_names.dart test/ui/theme/ test/ui/dashboard_theme_test.dart test/observers/inspector_route_theme_test.dart

# 3. 靜態分析（本次異動檔案 0 issues；全專案 lib/ test/ 維持既有 7 info、0 errors/warnings）
dart analyze lib/src/ui/theme/ lib/src/ui/dashboard/dashboard_modal.dart lib/src/observers/inspector_route_names.dart test/ui/theme/ test/ui/dashboard_theme_test.dart test/observers/inspector_route_theme_test.dart
dart analyze lib/ test/

# 4. 全套單元與 Widget 測試（既有 1060 + 本次新增測試全綠）
flutter test
```

---

## 5. 執行方式建議

- **推薦：Subagent-Driven Development（本 session 逐任務派發）**
  - 由於 Task 1 → Task 2 → Task 3 → Task 4 存在明確的編譯依賴鏈，採用 `subagent-driven-development` 按序派發獨立 subagent（Task 1 `快/便宜` → Task 2 `標準` → Task 3 `快/便宜` → Task 4 `標準` → Task 5 `[原地修改]` 主進程直接改），每完成一個 Task 立即跑對應測試與 review gate，可快速收斂且避免中途型別或 SDK 行為（如 `ChipThemeData.labelStyle`）漂移。
- **備選：Parallel Session（另開獨立 session）**
  - 若希望保留目前 session 的純規劃脈絡，可另開 worktree session 讀取本計畫與規格檔，依 `executing-plans` 逐 Task 執行並於最終驗證 §4 全套驗收清單。
