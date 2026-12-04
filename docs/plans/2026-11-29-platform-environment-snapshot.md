# 實作計畫：診斷報告 Header 自動帶入純 Dart 平台環境快照（§P38）

- **日期**：2026-11-29 ｜ **Effort**：Low ｜ **總任務數：9**（T1 → T2 → T3 有編譯相依；T4–T8 為文件微任務；T9 為總驗收）
- **規格**：[`docs/features/2026-11-29-platform-environment-snapshot.md`](../features/2026-11-29-platform-environment-snapshot.md)（AC-1～AC-12，Q1 已採納 ` (web)` 後綴）
- **基準**：`main` @ `562f213`。本計畫的程式碼已在 scratchpad 的 repo 副本完整 dry-run：`flutter analyze lib/ test/` 仍是 7 個既有 info，全套 `flutter test` 1018 個全數通過（既有 1005 個 + 新增 13 個）。初審後的修訂（DPR 格式化、catch 註解、dartdoc）未重跑全套：`_dpr` 已用獨立 Dart 腳本驗證；多出 1 個 DPR 測試，預期總數為 1019。
- **增補（2026-12-03）**：規格 §10「內建預設 `DiagnosticInfoSource`」（AC-13～AC-22）的計畫在**第二部分（第 8 節起）**，任務 T10–T21。T1–T9 已完成（commit `b01e409`…`512d94b`），第 1–7 節保留為完成紀錄、不再修改。

---

## 1. 資料結構（先定）

### 1.1 快照型別：`PlatformEnvironment`（內部型別，不從 barrel 匯出）

檔案：`lib/src/utils/platform_environment.dart`（新增）。欄位全部保留平台原生型別，**格式化一律交給 builder**。

| 欄位 | 型別 | 來源 | 備註 |
|:---|:---|:---|:---|
| `platform` | `TargetPlatform` | `defaultTargetPlatform` | |
| `isWeb` | `bool` | `kIsWeb` | 放進快照，AC-12 才能用純資料測試，不必真的編 web |
| `locales` | `List<Locale>` | `binding.platformDispatcher.locales` | 系統偏好順序 |
| `screen` | `({Size physicalSize, double devicePixelRatio})?` | `views.firstOrNull` | **單一 nullable**：`null` 表示沒有 view（headless），不會出現「size 有值、DPR 是 null」這種不一致狀態 |
| `imageCount` / `imageCountMax` | `int` | `imageCache.currentSize` / `maximumSize` | |
| `imageBytes` / `imageBytesMax` | `int` | `imageCache.currentSizeBytes` / `maximumSizeBytes` | |

不實作 `==`／`hashCode`／`toString`，沒有人用到（YAGNI）。

### 1.2 誰收集、怎麼傳

```text
ExportReportSheet._export()
  ├─ await diagnosticInfoSource?.collect()      （既有，try-catch → null）
  ├─ if (!mounted) return;                       （既有）
  └─ buildDiagnosticReport(
        info: info,
        environment: PlatformEnvironment.capture(),   ← 新增 1 行，同步、在 await 之後
        ...)
            └─ header：既有 7 列 → Platform / System locales / Screen / Image cache
```

- `static PlatformEnvironment? capture({Iterable<FlutterView>? views})`：薄的收集函式，讀全域；`views` 是唯一的測試 seam。
- `buildDiagnosticReport` 新增可選參數 `PlatformEnvironment? environment`，放在 `info` 之後。builder 仍然純同步，不讀任何全域狀態（硬約束 4）。

### 1.3 null 語意統一（消掉特殊情況）

| 情境 | 快照 | 輸出 |
|:---|:---|:---|
| 未傳快照（既有呼叫端、AC-6） | `environment == null` | 四列皆 `N/A` |
| 收集時任何讀取拋出（AC-5） | `capture()` 回傳 `null` | 四列皆 `N/A`，**與上一列走同一條路徑** |
| 無 view／headless（AC-4） | `screen == null` | 只有 `Screen` 為 `N/A` |
| 系統語系清單為空（AC-8） | `locales == []` | `join` 得到 `''`，交給既有 `_orNA` 轉成 `N/A`，不另寫分支 |

「收集失敗」和「沒傳」在 builder 眼中是同一件事，builder 不需要知道失敗過。

---

## 2. 方向 Trade-off

| 方案 | 結論 | 理由 |
|:---|:---:|:---|
| **A：內部快照 class + `capture({views})`（try-catch 包在函式內）+ builder 格式化** | **採用** | 一個型別、一個收集函式、一個 seam（`views`）同時覆蓋 headless（`const []`）與讀取失敗（會拋錯的 iterable）。收集失敗收斂成 `null`，跟「沒傳」走同一條 N/A 路徑 |
| B：依任務建議拆兩層：「純函式吃 `FlutterView?`／`ImageCache`」+「薄包裝讀全域並 try-catch」 | 否決 | 多一個函式卻沒有多覆蓋任何情境。薄包裝裡的 try-catch 若要測，還是得在包裝層開 seam，最後跟 A 一樣，只是多一層 |
| C：builder 直接讀 `PlatformDispatcher`／`imageCache` | 否決 | 違反硬約束 4，也無法用純資料測 headless／多語系／web |
| D：環境欄位併入公開的 `DiagnosticInfo` | 否決 | 規格 §4 已否決：會改變公開模型，也會混淆資料來源 |

### 2.1 關鍵決策與證據

1. **透過 binding 讀，不讀 `PlatformDispatcher.instance`（偏離規格字面，保留其意圖）**
   - 證據：`BindingBase.platformDispatcher` 在正式執行時就是 `ui.PlatformDispatcher.instance`（flutter 3.47.1 `foundation/binding.dart:249`）。`TestWidgetsFlutterBinding` 則把它覆寫成 `TestPlatformDispatcher`（`flutter_test/lib/src/binding.dart:1076,1112`），而 `TestPlatformDispatcher.views` 回傳的是 `TestFlutterView`（`window.dart:847`）。
   - 若直接讀 `PlatformDispatcher.instance`，widget test 拿到的是真實 engine 的值，`tester.view.physicalSize` 與 `localesTestValue` 的覆寫都讀不到，測試只能依賴預設值。這正是本計畫明令禁止的做法。
   - 硬約束 1 的本意是「取得 view 必須可為 null，嚴禁 `.views.first`」。改寫後是 `(views ?? dispatcher.views).firstOrNull`，本意完整保留；正式環境讀到的物件也完全相同。**請 plan-verifier 留意這是有意的字面偏離。**
   - `firstOrNull` 由 `dart:core` 匯出（`dart:collection` 的 `IterableExtensions`，`core.dart:182`），不需要 `package:collection`。
2. **try-catch 放在 `capture()` 裡，用 `catch (_)` 全捕**
   - 放置位置：只包環境讀取，不包報告建構，也不包分享。`_export()` 只多一行，不會在既有的巢狀 try 裡再加一層。
   - 為什麼不寫 `on Exception`：實際的拋出點全是 `Error` 子類：`defaultTargetPlatform` 在無法辨識的平台上會拋 `FlutterError('Unknown platform')`（flutter 3.47.1 `foundation/_platform_io.dart:39`）；binding 未初始化時 `PaintingBinding.instance` 也會拋（debug 下是 `BindingBase.checkInstance` 的 `FlutterError`，release 下是 null check 的 `TypeError`）。改用 `firstOrNull` 之後，view 查找本身已不會拋出。寫 `on Exception` 等於這個防護對它存在的理由完全無效。
   - 取捨（明說）：專案規範的原則是「不捕 `Error`」，但這裡是「報告必須產出」的信任邊界，硬約束 3 要求降級、不得中斷。同一個呼叫端對宿主 `collect()` 也用 `catch (_)`，`diagnostic_report.dart` 的 `_toEncodable` 也是先例。
   - 「不吞錯」怎麼滿足：失敗會以四列 `N/A` 的形式**寫進報告本身**，收報告的人看得到。刻意不寫進 `LogInspector`，理由有二：匯出途中寫 buffer 會汙染使用者正在匯出的時間軸；並觸發 `revision` 重繪。
3. **測試 seam 只有一個 `views` 參數**：headless 傳 `const <FlutterView>[]`；讀取失敗傳 `Iterable<FlutterView>.generate(1, (_) => throw FlutterError('Unknown platform'))`，模擬任一讀取拋出。後者是一行 SDK 建構式，不需要 mock 框架，也不用手寫 fake class。
4. **Screen 格式：自寫 4 行 `_dim`，不重用 `layout_formatters.formatSize`**
   - `formatSize` 的輸出是 `800.0 × 600.0`。更大的問題在相依方向：`layout_formatters.dart` import 了 `package:flutter/rendering.dart` 與 `ui/layout_inspect/*`，重用它會把 UI 層拉進純 builder 的相依圖。
   - 規則：logical 與 physical 尺寸最多保留 1 位小數，去掉結尾的 `.0`（`800`、`411.4`）；DPR 用 `_dpr`：最多 3 位小數、去掉結尾的 0、至少保留 1 位（`3.0x`、`2.625x`、`2.6x`）。不能直接用 `double.toString()`：Android 的 density 是 float32 轉成 double，2.6f 會印成 `2.5999999046325684`（已用 `Float32List.fromList([2.6])[0]` 實測）。`layout_formatters._formatDpr` 也是用 `toString()`，有同樣問題，但不在本功能範圍內，不動。
   - Image cache 重用既有的 `formatBytes`（規格 §4-5）。
5. **builder 測試放新檔 `test/utils/diagnostic_report_environment_test.dart`**：沿用 `diagnostic_report_bookmark_test.dart` 的先例。這樣 `diagnostic_report_test.dart` 一行都不動，AC-3 自然成立，也避開與 §P43 的文字衝突（規格 §9）。

### 2.2 測試環境實測（取代規格 §9 憑記憶寫下的值）

| 項目 | 規格 §9 記載 | 實測（flutter 3.47.1） | 處理 |
|:---|:---|:---|:---|
| 預設 view | 2400×1800 @3.0 | 2400×1800 @3.0 | 仍明確設定 `tester.view`，不依賴預設 |
| 預設平台 | `android` | `TargetPlatform.android` | 需要具體值時用 `TargetPlatformVariant.only(TargetPlatform.iOS)` |
| 預設 locale | 原記載 `en-US`（已依實測更正規格 §9） | **`[en_US, zh_CN]`** | 一律設定 `tester.platformDispatcher.localesTestValue`，並以 `addTearDown(...clearLocalesTestValue)` 還原 |
| `imageCache` | — | `0/1000`，上限 `100 << 20` | 斷言時讀 `imageCache.maximumSize`，不寫死數字 |

- 不使用 `debugDefaultTargetPlatformOverride`：它必須在 test body 結束前還原，否則會被 binding 的 foundation 變數不變式檢查擋下。用 `TargetPlatformVariant.only` 則由框架負責設定與還原。
- `addTearDown(tester.view.reset)` 與 `addTearDown(tester.platformDispatcher.clearLocalesTestValue)` 均已實測可用。
- `package:flutter/material.dart` 已匯出 `imageCache`、`TargetPlatform`、`Locale`、`Size`，**但不匯出** `defaultTargetPlatform`，因此 sheet 測試不能使用這個名稱。

---

## 3. 檔案異動清單與寫入路徑

| 任務 | 寫入路徑 | 動作 | 預估 |
|:---|:---|:---:|:---:|
| T1 | `lib/src/utils/platform_environment.dart` | 新增 | +78 |
| T1 | `test/utils/platform_environment_test.dart` | 新增 | +73 |
| T2 | `lib/src/utils/diagnostic_report.dart` | 修改 | +43 / -1 |
| T2 | `test/utils/diagnostic_report_environment_test.dart` | 新增 | +159 |
| T3 | `lib/src/ui/dashboard/export_report_sheet.dart` | 修改 | +2 |
| T3 | `test/ui/export_report_sheet_test.dart` | 修改（只新增 group） | +67 |
| T4 | `README.md` | 修改 | +12 / -2 |
| T5 | `README.zh-TW.md` | 修改 | +11 / -1 |
| T6 | `docs/architecture/data-flow.md` | 修改 | +9 / -3 |
| T7 | `docs/architecture/file-reference.md` | 修改 | +1 |
| T8 | `lib/src/core/flutter_inspector.dart`（只改 dartdoc） | 修改 | +5 / -4 |
| T8 | `lib/src/models/diagnostic_info.dart`（只改 dartdoc） | 修改 | +2 / -2 |
| T9 | （無寫入，純驗收） | — | — |

- **寫入路徑重疊檢查**：9 個任務的寫入路徑兩兩不重疊。
- **不動**：`pubspec.yaml`（AC-9）、`lib/flutter_inspector_kit.dart` barrel（快照屬內部型別）、`DiagnosticInfo`／`DiagnosticInfoSource` 的型別與介面（T8 只改 dartdoc 文字）、`test/utils/diagnostic_report_test.dart`、`test/utils/diagnostic_report_bookmark_test.dart`、`test/interceptors/http_client_capture_test.dart`（AC-3、AC-6），以及版號四處與 CHANGELOG（規格 §3 ❌）。
- **相依**：T2 需要 T1 的型別才能編譯；T3 需要 T2 的參數。T4–T8 只引用本計畫已定案的名稱，T1 完成後任何時間都能做。

---

## 4. 任務

### T1 `[快/便宜]`：`PlatformEnvironment` 型別與 `capture()`

**寫入**：`test/utils/platform_environment_test.dart`（新）、`lib/src/utils/platform_environment.dart`（新）

**Step 1（Red）**：建立 `test/utils/platform_environment_test.dart`：

```dart
import 'dart:ui' show FlutterView;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_inspector_kit/src/utils/platform_environment.dart';
import 'package:flutter_test/flutter_test.dart';

class _Data {
  static const locales = [
    Locale.fromSubtags(
      languageCode: 'zh',
      scriptCode: 'Hant',
      countryCode: 'TW',
    ),
    Locale('en', 'US'),
  ];
  static const physicalSize = Size(1080, 2400);
  static const devicePixelRatio = 2.625;
}

void main() {
  group('PlatformEnvironment.capture (§P38)', () {
    testWidgets(
      'reads through the binding, so tester overrides are what it sees',
      (tester) async {
        tester.view
          ..physicalSize = _Data.physicalSize
          ..devicePixelRatio = _Data.devicePixelRatio;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.localesTestValue = _Data.locales;
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);

        final env = PlatformEnvironment.capture();

        expect(env, isNotNull);
        expect(env?.platform, TargetPlatform.iOS);
        expect(env?.isWeb, isFalse);
        expect(env?.locales, _Data.locales);
        expect(env?.screen?.physicalSize, _Data.physicalSize);
        expect(env?.screen?.devicePixelRatio, _Data.devicePixelRatio);
        expect(env?.imageCount, imageCache.currentSize);
        expect(env?.imageCountMax, imageCache.maximumSize);
        expect(env?.imageBytes, imageCache.currentSizeBytes);
        expect(env?.imageBytesMax, imageCache.maximumSizeBytes);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('no view (headless) leaves only the screen empty (AC-4)', (
      tester,
    ) async {
      final env = PlatformEnvironment.capture(views: const <FlutterView>[]);

      expect(env, isNotNull);
      expect(env?.screen, isNull);
      expect(env?.imageCountMax, imageCache.maximumSize);
    });

    testWidgets('a throwing read returns null instead of escaping (AC-5)', (
      tester,
    ) async {
      // Stand-in for any read throwing, e.g. defaultTargetPlatform's
      // FlutterError('Unknown platform') on an unrecognised host.
      final env = PlatformEnvironment.capture(
        views: Iterable<FlutterView>.generate(
          1,
          (_) => throw FlutterError('Unknown platform'),
        ),
      );

      expect(env, isNull);
    });
  });
}
```

**Step 2**：`rtk flutter test test/utils/platform_environment_test.dart`。預期**編譯失敗**（找不到 import），這就是 Red。

**Step 3（Green）**：建立 `lib/src/utils/platform_environment.dart`：

```dart
import 'dart:ui' show FlutterView;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// A point-in-time read of the Flutter-side environment for the diagnostic
/// report header.
///
/// Internal (not exported from the barrel). Values stay in their platform
/// types; the report builder does all formatting.
@immutable
class PlatformEnvironment {
  final TargetPlatform platform;
  final bool isWeb;

  /// System-preferred locales, in preference order.
  final List<Locale> locales;

  /// The primary view's metrics, or `null` when there is no view (headless).
  final ({Size physicalSize, double devicePixelRatio})? screen;

  final int imageCount;
  final int imageCountMax;
  final int imageBytes;
  final int imageBytesMax;

  const PlatformEnvironment({
    required this.platform,
    required this.isWeb,
    required this.locales,
    required this.screen,
    required this.imageCount,
    required this.imageCountMax,
    required this.imageBytes,
    required this.imageBytesMax,
  });

  /// Reads the live environment, or returns `null` if any read throws — the
  /// report then renders the same `N/A` rows as when no snapshot is passed.
  ///
  /// [views] defaults to the binding's views; tests pass `const []` to
  /// simulate a headless engine.
  static PlatformEnvironment? capture({Iterable<FlutterView>? views}) {
    try {
      // Via the binding, not PlatformDispatcher.instance, so flutter_test's
      // tester.view / localesTestValue overrides are what gets read.
      final binding = PaintingBinding.instance;
      final dispatcher = binding.platformDispatcher;
      // shortcut: multi-view apps report only the first view; upgrade when a
      // multi-window host needs per-view rows.
      final view = (views ?? dispatcher.views).firstOrNull;
      final cache = binding.imageCache;
      return PlatformEnvironment(
        platform: defaultTargetPlatform,
        isWeb: kIsWeb,
        locales: dispatcher.locales,
        screen: view == null
            ? null
            : (
                physicalSize: view.physicalSize,
                devicePixelRatio: view.devicePixelRatio,
              ),
        imageCount: cache.currentSize,
        imageCountMax: cache.maximumSize,
        imageBytes: cache.currentSizeBytes,
        imageBytesMax: cache.maximumSizeBytes,
      );
    } catch (_) {
      // Trust boundary: the report must always be produced. The real throwers
      // are Error subtypes — defaultTargetPlatform throws
      // FlutterError('Unknown platform') on an unrecognised host, and
      // PaintingBinding.instance throws before the binding exists — so
      // `on Exception` would miss exactly the cases this guard exists for.
      return null;
    }
  }
}
```

**Step 4**：`rtk flutter test test/utils/platform_environment_test.dart`，預期 3 個全過。

**Step 5**：`rtk flutter analyze lib/ test/`，預期仍是 7 個既有 info，沒有新增。

**驗收**：3 個測試綠燈；`lib/src/utils/platform_environment.dart` 不含 `dart:io`，也沒有 `.views.first`。

---

### T2 `[快/便宜]`：builder 追加四列環境列

**寫入**：`test/utils/diagnostic_report_environment_test.dart`（新）、`lib/src/utils/diagnostic_report.dart`（改）

**Step 1（Red）**：建立 `test/utils/diagnostic_report_environment_test.dart`：

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_inspector_kit/src/inspectors/log_inspector.dart';
import 'package:flutter_inspector_kit/src/models/diagnostic_info.dart';
import 'package:flutter_inspector_kit/src/utils/diagnostic_report.dart';
import 'package:flutter_inspector_kit/src/utils/platform_environment.dart';
import 'package:flutter_test/flutter_test.dart';

class _Data {
  static const locales = [
    Locale.fromSubtags(
      languageCode: 'zh',
      scriptCode: 'Hant',
      countryCode: 'TW',
    ),
    Locale('en', 'US'),
  ];
  static const phone = (
    physicalSize: Size(1080, 2400),
    devicePixelRatio: 2.625,
  );

  /// The four rows for [_env]'s defaults, right after the OS row.
  static const rows =
      '| OS | N/A |\n'
      '| Platform | iOS |\n'
      '| System locales | zh-Hant-TW, en-US |\n'
      '| Screen | 411.4×914.3 logical @2.625x (1080×2400 px) |\n'
      '| Image cache | 12/1000 images, 5.0 MB/100.0 MB |\n';
}

PlatformEnvironment _env({
  TargetPlatform platform = TargetPlatform.iOS,
  bool isWeb = false,
  List<Locale> locales = _Data.locales,
  ({Size physicalSize, double devicePixelRatio})? screen = _Data.phone,
}) => PlatformEnvironment(
  platform: platform,
  isWeb: isWeb,
  locales: locales,
  screen: screen,
  imageCount: 12,
  imageCountMax: 1000,
  imageBytes: 5 << 20,
  imageBytesMax: 100 << 20,
);

String _report({
  PlatformEnvironment? environment,
  DiagnosticInfo? info,
  bool redact = true,
}) => buildDiagnosticReport(
  logInspector: LogInspector(),
  networkEntries: const [],
  navigatorEntries: const [],
  databaseEntries: const [],
  now: DateTime(2026, 11, 29, 12),
  info: info,
  environment: environment,
  redact: redact,
);

void main() {
  group('environment header rows (§P38)', () {
    test('four rows follow OS, in order (AC-1, AC-3)', () {
      expect(_report(environment: _env()), contains(_Data.rows));
    });

    test('no snapshot renders all four rows as N/A (AC-5, AC-6)', () {
      expect(
        _report(),
        contains(
          '| OS | N/A |\n'
          '| Platform | N/A |\n'
          '| System locales | N/A |\n'
          '| Screen | N/A |\n'
          '| Image cache | N/A |\n',
        ),
      );
    });

    test('a missing view blanks only Screen (AC-4)', () {
      final report = _report(environment: _env(screen: null));

      expect(report, contains('| Screen | N/A |'));
      expect(report, contains('| Platform | iOS |'));
      expect(report, contains('| System locales | zh-Hant-TW, en-US |'));
      expect(report, contains('| Image cache | 12/1000 images, '));
    });

    test('host info and environment rows coexist (AC-2)', () {
      final report = _report(
        info: const DiagnosticInfo(deviceModel: 'Pixel 8', osVersion: 'A14'),
        environment: _env(),
      );

      expect(report, contains('| Device | Pixel 8 |'));
      expect(report, contains('| OS | A14 |\n| Platform | iOS |\n'));
    });

    test('redaction does not touch the environment rows (AC-7)', () {
      expect(_report(environment: _env()), contains(_Data.rows));
      expect(_report(environment: _env(), redact: false), contains(_Data.rows));
    });

    test('locales join in preference order; empty is N/A (AC-8)', () {
      expect(
        _report(environment: _env(locales: const [Locale('en', 'US')])),
        contains('| System locales | en-US |'),
      );
      expect(
        _report(environment: _env(locales: const [])),
        contains('| System locales | N/A |'),
      );
    });

    test('Platform carries a (web) suffix only on web (AC-12)', () {
      const platform = TargetPlatform.macOS;
      expect(
        _report(environment: _env(platform: platform, isWeb: true)),
        contains('| Platform | macOS (web) |'),
      );
      expect(
        _report(environment: _env(platform: platform)),
        contains('| Platform | macOS |'),
      );
    });

    test('an integral logical size drops the trailing .0', () {
      final report = _report(
        environment: _env(
          screen: (physicalSize: const Size(2400, 1800), devicePixelRatio: 3.0),
        ),
      );

      expect(
        report,
        contains('| Screen | 800×600 logical @3.0x (2400×1800 px) |'),
      );
    });

    test('a float32 density (2.6f) prints as @2.6x', () {
      // Android reports density as a float32; 2.6f widens to this double.
      final report = _report(
        environment: _env(
          screen: (
            physicalSize: const Size(1080, 2400),
            devicePixelRatio: 2.5999999046325684,
          ),
        ),
      );

      expect(
        report,
        contains('| Screen | 415.4×923.1 logical @2.6x (1080×2400 px) |'),
      );
    });
  });
}
```

> `_env(screen: null)` 明確傳入 `null` 時，Dart 不會套用預設值，因此得到的正是「無 view」的快照。

**Step 2**：`rtk flutter test test/utils/diagnostic_report_environment_test.dart`。預期**編譯失敗**（`buildDiagnosticReport` 沒有 `environment` 參數），這就是 Red。

**Step 3（Green）**：修改 `lib/src/utils/diagnostic_report.dart`，共 5 處：

1. import：在 `import 'network_formatters.dart';` 之後加一行：
   ```dart
   import 'platform_environment.dart';
   ```
2. 文件註解：在 `/// report masks exactly what a single-entry share masks — no more, no less.` 之後、`String buildDiagnosticReport({` 之前加入：
   ```dart
   ///
   /// [environment] is the Flutter-side snapshot the caller captured at report
   /// time ([PlatformEnvironment.capture]). `null` — not passed, or the capture
   /// failed — renders its four header rows as `N/A`.
   ```
3. 參數：在 `DiagnosticInfo? info,` 之後加入：
   ```dart
     PlatformEnvironment? environment,
   ```
4. header：把 `..writeln('| OS | ${_orNA(info?.osVersion)} |');` 改成以下內容（OS 列去掉 `;`，在其後追加四列）：
   ```dart
       ..writeln('| OS | ${_orNA(info?.osVersion)} |')
       ..writeln('| Platform | ${_platformLabel(environment)} |')
       ..writeln('| System locales | ${_localesLabel(environment)} |')
       ..writeln('| Screen | ${_screenLabel(environment)} |')
       ..writeln('| Image cache | ${_imageCacheLabel(environment)} |');
   ```
5. helper：緊接在 `String _orNA(...)` 那一行之後加入：
   ```dart
   String _platformLabel(PlatformEnvironment? env) =>
       env == null ? 'N/A' : '${env.platform.name}${env.isWeb ? ' (web)' : ''}';

   // An empty list joins to '' and _orNA turns that into N/A — no extra branch.
   String _localesLabel(PlatformEnvironment? env) =>
       _orNA(env?.locales.map((l) => l.toLanguageTag()).join(', '));

   String _screenLabel(PlatformEnvironment? env) {
     final screen = env?.screen;
     if (screen == null) return 'N/A';
     final px = screen.physicalSize;
     final dpr = screen.devicePixelRatio;
     return '${_dim(px.width / dpr)}×${_dim(px.height / dpr)} logical '
         '@${_dpr(dpr)}x (${_dim(px.width)}×${_dim(px.height)} px)';
   }

   String _imageCacheLabel(PlatformEnvironment? env) => env == null
       ? 'N/A'
       : '${env.imageCount}/${env.imageCountMax} images, '
             '${formatBytes(env.imageBytes)}/${formatBytes(env.imageBytesMax)}';

   /// At most one decimal with a trailing `.0` dropped: `800`, `411.4`.
   String _dim(double v) {
     final s = v.toStringAsFixed(1);
     return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
   }

   /// Up to 3 decimals, trailing zeros trimmed but one kept: `3.0`, `2.625`,
   /// `2.6`. Android reports density as a float32, so 2.6 arrives here as
   /// 2.5999999046325684 and `toString()` would print all of it.
   String _dpr(double v) =>
       v.toStringAsFixed(3).replaceFirst(RegExp(r'0{1,2}$'), '');
   ```

   > `replaceFirst(RegExp(r'0{1,2}$'), '')` 最多去掉 2 個結尾的 0，所以 `3.000` → `3.0`、`2.600` → `2.6`、`2.750` → `2.75`、`2.625` 不變（已用獨立 Dart 腳本實測）。

**Step 4**：`rtk flutter test test/utils/diagnostic_report_environment_test.dart`，預期 9 個全過。

**Step 5（零破壞，AC-3／AC-6）**：
```bash
rtk flutter test test/utils/diagnostic_report_test.dart test/utils/diagnostic_report_bookmark_test.dart test/interceptors/http_client_capture_test.dart
```
三個檔案都**不修改**，預期全過。

**Step 6**：`rtk flutter analyze lib/ test/`，預期仍是 7 個 info。

**驗收**：新測試 9 個綠燈；既有三個測試檔沒有任何 diff 且全數通過；builder 中沒有出現 `PaintingBinding`／`PlatformDispatcher`／`imageCache` 這類全域讀取（`rtk proxy grep -nE 'PaintingBinding|PlatformDispatcher|imageCache\b' lib/src/utils/diagnostic_report.dart; echo "exit=$?"`，預期 `exit=1`）。

---

### T3 `[快/便宜]`：`_export()` 收集並傳入快照

**寫入**：`test/ui/export_report_sheet_test.dart`（只新增 group）、`lib/src/ui/dashboard/export_report_sheet.dart`（+2 行）

**Step 1（Red）**：在 `test/ui/export_report_sheet_test.dart` 的 `group('DashboardModal export action (AC-19)', () {`（main 上第 326 行）**之前**插入一個新 group。既有的 group 與 `_FakeSource` 都不動。

```dart
  group('platform environment rows (§P38)', () {
    testWidgets(
      'without a source the environment rows are filled and the device '
      'rows stay N/A (AC-1)',
      (tester) async {
        tester.view
          ..physicalSize = const Size(1080, 2400)
          ..devicePixelRatio = 2.625;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.localesTestValue = const [
          Locale.fromSubtags(
            languageCode: 'zh',
            scriptCode: 'Hant',
            countryCode: 'TW',
          ),
          Locale('en', 'US'),
        ];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        mockShareSheet(tester);

        await pumpSheet(
          tester,
          FlutterInspector(navigatorKey: GlobalKey<NavigatorState>()),
        );
        await tester.tap(find.text('Share report'));
        await tester.pumpAndSettle();

        final report = shared.single;
        expect(report, contains('| App version | N/A |'));
        expect(report, contains('| Device | N/A |'));
        expect(
          report,
          contains(
            '| OS | N/A |\n'
            '| Platform | iOS |\n'
            '| System locales | zh-Hant-TW, en-US |\n'
            '| Screen | 411.4×914.3 logical @2.625x (1080×2400 px) |\n'
            '| Image cache | ',
          ),
        );
        expect(report, contains('/${imageCache.maximumSize} images, '));
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets('a host source and the environment rows coexist (AC-2)', (
      tester,
    ) async {
      mockShareSheet(tester);
      await pumpSheet(
        tester,
        FlutterInspector(
          navigatorKey: GlobalKey<NavigatorState>(),
          diagnosticInfoSource: _FakeSource(),
        ),
      );
      await tester.tap(find.text('Share report'));
      await tester.pumpAndSettle();

      final report = shared.single;
      expect(report, contains('| Device | Pixel 8 |'));
      expect(report, isNot(contains('| Platform | N/A |')));
      expect(report, isNot(contains('| Screen | N/A |')));
      expect(report, isNot(contains('| Image cache | N/A |')));
    });
  });

```

**Step 2**：`rtk flutter test test/ui/export_report_sheet_test.dart`。預期這 2 個新測試**斷言失敗**，因為 sheet 尚未傳快照，四列都是 `N/A`；既有 14 個測試照常通過。

**Step 3（Green）**：修改 `lib/src/ui/dashboard/export_report_sheet.dart`：
1. 在 `import '../../utils/diagnostic_report.dart';` 之後加一行：
   ```dart
   import '../../utils/platform_environment.dart';
   ```
2. 在 `buildDiagnosticReport(` 呼叫中的 `info: info,` 之後加一行（位置在 `await` 與 `mounted` 檢查之後，屬於「產生報告當下」）：
   ```dart
           environment: PlatformEnvironment.capture(),
   ```

**Step 4**：`rtk flutter test test/ui/export_report_sheet_test.dart`，預期 16 個全過（14 個既有 + 2 個新增）。

**Step 5**：`rtk flutter analyze lib/ test/`，預期仍是 7 個 info。

**驗收**：既有斷言 `| Device | Pixel 8 |`／`| Device | N/A |` 一字未改即通過（AC-3）；sheet 的 diff 僅 +2 行。

> 已實測：view 設成 1080×2400 @2.625（logical 411×914）時，sheet 仍可完整顯示並點擊 `Share report`。

---

### T4 `[原地修改]` 微任務：`README.md`

**寫入**：`README.md`（`#### Populating the device / app header (optional)` 段落，main 上第 1334–1336 行）

把下面這段：

```markdown
This package depends on **no** device-info plugin (and imports `dart:io` only behind conditional exports, so it
stays WASM-compatible). Without a source, the header degrades to `N/A` and the report
is still produced in full.
```

改成：

```markdown
This package depends on **no** device-info plugin (and imports `dart:io` only behind conditional exports, so it
stays WASM-compatible). Without a source, `App version` / `Device` / `OS` degrade to
`N/A` and the report is still produced in full.

Every report, with or without a source, also carries four Flutter-side environment
rows right after `OS`, read straight from the framework with no plugin:

| Row | Source |
| --- | --- |
| `Platform` | `defaultTargetPlatform`, suffixed ` (web)` on web — there it names the browser's host OS |
| `System locales` | The system-preferred locales, in preference order |
| `Screen` | The first view's logical size, device pixel ratio, and physical pixels (`N/A` without a view) |
| `Image cache` | `imageCache` entries and bytes against their limits |
```

**驗收**：`sed -n 1332,1352p README.md` 目視確認；這是純文件改動，不需要跑測試。

---

### T5 `[原地修改]` 微任務：`README.zh-TW.md`

**寫入**：`README.zh-TW.md`（`#### 填入裝置／App 標頭（可選）` 段落，main 上第 1166 行）

把：

```markdown
本套件**不**依賴任何 device-info plugin（僅在條件匯出後方匯入 `dart:io`，因此維持 WASM 相容）。沒有 source 時，標頭會降級為 `N/A`，報告仍完整產出。
```

改成：

```markdown
本套件**不**依賴任何 device-info plugin（僅在條件匯出後方匯入 `dart:io`，因此維持 WASM 相容）。沒有 source 時，`App version`／`Device`／`OS` 會降級為 `N/A`，報告仍完整產出。

不論有沒有 source，每份報告都會在 `OS` 之後自動帶入四列 Flutter 端的環境資訊，直接讀自框架、不需任何 plugin：

| 列 | 來源 |
| --- | --- |
| `Platform` | `defaultTargetPlatform`；在 web 上加 ` (web)` 後綴——此時它代表瀏覽器所在的 OS |
| `System locales` | 系統偏好語系，依偏好順序 |
| `Screen` | 第一個 view 的 logical 尺寸、device pixel ratio 與 physical 像素（沒有 view 時為 `N/A`） |
| `Image cache` | `imageCache` 的項目數與位元組，對照各自上限 |
```

**驗收**：`sed -n 1164,1180p README.zh-TW.md` 目視確認，並與 T4 逐列比對語意一致。

---

### T6 `[原地修改]` 微任務：`docs/architecture/data-flow.md`

**寫入**：`docs/architecture/data-flow.md`（§6「診斷報告導出與分享流程」）

1. 流程圖：在第 272 行 `│  └─► 出錯時 null-fallback 為 null (不影響導出)` 之後的 `▼` 與 `[Sync Report Building]` 之間插入：
   ```text
     [Sync Environment Snapshot] (PlatformEnvironment.capture，內部 try-catch)
            │  ├─► 經 binding 讀 platform / locales / views.firstOrNull / imageCache
            │  └─► 任一讀取拋出 → null (四列環境列降級為 N/A，不影響導出)
            ▼
   ```
   插入後的順序為：`[Async Metadata Collection]` → `▼` → `[Sync Environment Snapshot]` → `▼` → `[Sync Report Building]`。
2. 編號清單：在第 297 行（`2. **異步元數據收集**`）之後插入新的第 3 點，原本的 3／4／5 依序改為 4／5／6：
   ```markdown
   3. **同步環境快照**：`await` 宿主 source 之後，於產生報告的當下同步呼叫 `PlatformEnvironment.capture()`，經 binding 讀取 `defaultTargetPlatform`（web 加 ` (web)`）、系統語系、第一個 view 的尺寸與 DPR（`views.firstOrNull`，無 view 時 `screen` 為 `null`）、`imageCache` 水位。任一讀取拋出即回傳 `null`，與「未傳快照」走同一條 `N/A` 路徑，絕不中斷報告導出。
   ```
3. 在新編號第 4 點（純淨的同步報告建構）的子項目最前面加一條：
   ```markdown
      - header 在既有 7 列（Generated … OS）之後追加 `Platform`／`System locales`／`Screen`／`Image cache` 四列；`environment` 為 `null` 時四列皆為 `N/A`。
   ```

**驗收**：`sed -n 259,315p docs/architecture/data-flow.md` 目視確認，編號需連續（1–6）。

---

### T7 `[原地修改]` 微任務：`docs/architecture/file-reference.md`

**寫入**：`docs/architecture/file-reference.md`（§5「無狀態工具層」表格）。在 `diagnostic_report.dart` 那一列（main 上第 82 行）之後加一列：

```markdown
| [`lib/src/utils/platform_environment.dart`](../../lib/src/utils/platform_environment.dart) | `PlatformEnvironment` | **[新增]** 診斷報告 header 的 Flutter 端環境快照（平台、系統語系、主 view 尺寸／DPR、image cache 水位）。`capture()` 經 binding 讀取，任何讀取失敗回傳 `null`；內部型別，不從 barrel 匯出。 |
```

**驗收**：目視確認表格欄數為 3、連結路徑正確。

---

### T8 `[原地修改]` 微任務：公開 dartdoc 同步

**寫入**：`lib/src/core/flutter_inspector.dart`、`lib/src/models/diagnostic_info.dart`。兩處都只改 `///` 文件註解，合計少於 10 行，不涉及任何簽章或公開 API 變更。原本的「the header degrades to `N/A`」在本功能之後已不成立，改成只有 `App version`／`Device`／`OS` 三列會降級。

1. `lib/src/core/flutter_inspector.dart`（main 上第 153–156 行，`diagnosticInfoSource` 欄位的 dartdoc）。把：
   ```dart
     /// Defaults to `null`, in which case the header degrades to `N/A`. This
     /// package depends on no device-info plugin, and imports `dart:io` only
     /// behind conditional exports, so web builds stay free of it; hosts that
     /// want a populated header implement [DiagnosticInfoSource] themselves.
   ```
   改成：
   ```dart
     /// Defaults to `null`, in which case the `App version` / `Device` / `OS`
     /// header rows degrade to `N/A`. This package depends on no device-info
     /// plugin, and imports `dart:io` only behind conditional exports, so web
     /// builds stay free of it; hosts that want a populated header implement
     /// [DiagnosticInfoSource] themselves.
   ```
2. `lib/src/models/diagnostic_info.dart`（main 上第 43–44 行，`DiagnosticInfoSource` 的 dartdoc）。把：
   ```dart
   /// `FlutterInspector(diagnosticInfoSource: ...)`; without one, the header
   /// degrades to `N/A`.
   ```
   改成：
   ```dart
   /// `FlutterInspector(diagnosticInfoSource: ...)`; without one, the
   /// `App version` / `Device` / `OS` rows degrade to `N/A`.
   ```

**驗收**：執行 `rtk flutter analyze lib/ test/`，預期仍是 7 個 info。再執行 `rtk proxy grep -rnE 'header degrades|without one, the header' lib/; echo "exit=$?"`，預期 `exit=1`（修改前兩處各命中一次）。

---

### T9 驗收（無寫入，主進程執行）

```bash
# AC-10：全套測試與靜態分析
rtk flutter test                      # 預期全過；預期 1019 個（既有 1005 + 新增 14）
rtk flutter analyze lib/ test/        # 預期剛好 7 個既有 info，沒有新增

# AC-9：硬約束（每行都預期 exit=1，表示沒有命中）
rtk proxy grep -rnE 'views\)?\.first([^O]|$)' lib/; echo "exit=$?"
rtk proxy grep -nE "^import ['\"]dart:io" lib/src/utils/platform_environment.dart lib/src/utils/diagnostic_report.dart lib/src/ui/dashboard/export_report_sheet.dart; echo "exit=$?"
git diff --exit-code main -- pubspec.yaml; echo "pubspec-exit=$?"   # 預期 0

# 範圍檢查：worktree 由 STAGE 1 從 main 新建，以路徑限定後比對下方預期清單
git status --short -- lib test README.md README.zh-TW.md docs/architecture
# 若 STAGE 2 已逐任務 commit，改用：git diff --name-status main -- lib test README.md README.zh-TW.md docs/architecture
```

預期清單（共 12 個路徑，不多不少；用 `git diff --name-status` 時 `??` 會顯示為 `A`）：

```text
 M README.md
 M README.zh-TW.md
 M docs/architecture/data-flow.md
 M docs/architecture/file-reference.md
 M lib/src/core/flutter_inspector.dart
 M lib/src/models/diagnostic_info.dart
 M lib/src/ui/dashboard/export_report_sheet.dart
 M lib/src/utils/diagnostic_report.dart
?? lib/src/utils/platform_environment.dart
 M test/ui/export_report_sheet_test.dart
?? test/utils/diagnostic_report_environment_test.dart
?? test/utils/platform_environment_test.dart
```

> `dart:io` 的檢查要比對 `^import`：`diagnostic_report.dart` 第 20 行的文件註解本身就含有 `dart:io` 字樣，直接 grep 會誤判。

---

## 5. 驗收條件對照

| AC | 覆蓋測試 |
|:---|:---|
| AC-1 | T2 `four rows follow OS, in order`；T3 `without a source ... (AC-1)` |
| AC-2 | T2 `host info and environment rows coexist`；T3 `a host source and the environment rows coexist` |
| AC-3 | T2 同上的連續區塊斷言（順序與緊鄰關係）；T2 Step 5、T3 Step 4 的既有測試不修改即通過 |
| AC-4 | T1 `no view (headless)`（收集層）；T2 `a missing view blanks only Screen`（builder 層） |
| AC-5 | T1 `a throwing read returns null`，接上 T2 `no snapshot renders all four rows as N/A`（null 路徑相同）。sheet 只是轉傳 `capture()` 的回傳值，而 `capture()` 已證明不會拋出 |
| AC-6 | T2 `no snapshot ...`；T2 Step 5 的 `http_client_capture_test.dart` 不修改即通過 |
| AC-7 | T2 `redaction does not touch the environment rows` |
| AC-8 | T2 `locales join ...` 與 `four rows follow OS`（`zh-Hant-TW, en-US`） |
| AC-9 | T9 的 grep 與 `git diff` |
| AC-10 | T9 |
| AC-11 | T4–T7（T8 另外同步公開 dartdoc，避免與 README 說法矛盾） |
| AC-12 | T2 `Platform carries a (web) suffix only on web` |
| （格式）| T2 `an integral logical size drops the trailing .0`、`a float32 density (2.6f) prints as @2.6x` |

---

## 6. 執行方式

T1 → T2 → T3 有編譯相依（型別 → 參數 → 呼叫端），不存在「≥2 個彼此獨立的非微任務」，因此 🟢 並行不適用。

| 方式 | 作法 | 評估 |
|:---|:---|:---|
| **Subagent-driven（建議）** | T1、T2、T3 依序派給實作 subagent，各自通過 verifier 驗收。T4–T8 是微任務，主進程原地修改，不派 subagent。T9 由主進程執行 | 相依鏈短而直，序列派發最省協調成本 |
| Parallel session | Session A 依序做 T1–T3；Session B 同時做 T4–T8。兩邊寫入路徑不重疊（見第 3 節），文件只引用本計畫已定案的名稱 | 可行但收益很小：T4–T8 合計約 40 行文件，開第二個 session 的成本高於省下的時間 |

---

## 7. 風險與未做

- **多 view**：`Screen` 只反映第一個 view（規格 Q2），程式碼中以 `shortcut:` 註解標明。
- **與規格字面的偏離**：讀取走 `PaintingBinding.instance.platformDispatcher`，不是 `PlatformDispatcher.instance`（理由見 §2.1-1）。正式環境讀到的是同一個物件。
- **web 實機沒有驗證**：`kIsWeb` 分支只做了純資料測試（AC-12），沒有跑 web build。`platform_environment.dart` 沒有 `dart:io`，也不涉及條件匯出（CLAUDE.md 不變式 4 不受影響）。
- **`layout_formatters._formatDpr` 有相同的 float32 問題**：它也用 `toString()` 印 DPR。不在本功能範圍內，不動，留待 layout inspect 相關工作處理。
- **CLAUDE.md 寫的測試數「981」已過時**（實測 1005），不在本功能範圍內，不改。

---

# 第二部分：§10 增補——內建預設 `DiagnosticInfoSource`（2026-12-03）

- **規格**：[`docs/features/2026-11-29-platform-environment-snapshot.md`](../features/2026-11-29-platform-environment-snapshot.md) 第 10 節（AC-13～AC-22；10.3 做／不做、10.4 設計約束、10.6 取捨、10.7 OQ-1～OQ-7）。
- **基準**：`feature/202611/267-platform-environment-snapshot` @ `512d94b`。全套 `flutter test` 1022 個通過；`flutter analyze lib/ test/` 7 個既有 info。
- **修訂（2026-12-04，STAGE 0b 第二輪，使用者拍板）**：
  - (A) 桌面改為讀取：只用既有依賴 `device_info_plus` 讀得到、且不含個人資料的欄位。macOS 填 `Device`／`OS`，Windows／Linux 只填 `OS`，取代原本「桌面 `Device`／`OS` 一律 `N/A`」的 shortcut（第 9 節 OQ-4）。Windows／Linux 的測試因此新增 dev-only 依賴 `device_info_plus_platform_interface`（第 11.1 節）。
  - (B) T12 的下限驗證改在拋棄式副本執行；`collect()` 的兩組讀取改為並行（record `.wait`）；`mockPlugin` 改用具名參數。
- **dry-run**：本部分 T10、T11 的**修訂後**程式碼已在 scratchpad 的拋棄式 repo 副本完整跑過（flutter 3.47.1，2026-12-04）：
  - 依賴上限（`device_info_plus` 13.3.0、`package_info_plus` 10.2.2、`device_info_plus_platform_interface` 8.1.0）：analyze 7 個 info；全套 **1033 個通過、1 個 skipped**（既有 1022 + 新增 11；web 專屬測試在 VM 上跳過）。
  - 依賴下限（在副本中用 `dependency_overrides` 釘住 `device_info_plus` 13.0.0、`package_info_plus` 10.0.0、`device_info_plus_platform_interface` 8.0.0）：analyze 7 個 info；受影響的三個測試檔 57 個通過、1 個 skipped。
  - `--platform chrome` 只跑 web 測試：1 個通過。
  - 拿掉 dev_dependency 那一行後，analyze 多出 `depend_on_referenced_packages`（`test/mock/mock_plugins.dart:2`），證實這一行省不得。
  - 以下兩項是**前一輪** dry-run 的結果。本輪修訂只是在同一個 `DeviceInfoPlugin` 上多呼叫三個 getter，沒有重跑，T12 Step 4／5 會在成品上重新驗證：以 path 依賴本套件的最小 probe app，`flutter build web` 與 `flutter build web --wasm` 皆成功；`example/` 的 `flutter build apk --debug`（AGP 8.11.1，未改任何設定）與 `flutter build ios --simulator --debug` 皆成功。
- **總任務數：12**（T10–T21）。非微任務：T10、T11、T14、T15；微任務：T13、T16、T17、T18、T19；T12 驗證、T20 外部同步、T21 總驗收。

---

## 8. 關鍵發現（先讀，推翻了規格的一個前提）

### 8.1 未 mock 的 plugin channel 在 `testWidgets` 裡不會拋錯，而是永遠不回應

規格 10.6-5 與 AC-16 括號寫「未 mock 的 flutter_test 會拋 `MissingPluginException`」，AC-17 也靠這點成立。**實測不成立**：

- 機制：`TestDefaultBinaryMessenger` 找不到 mock handler 時，會把訊息轉給真正的 engine（`flutter_tester`），回覆走真實 event loop。`testWidgets` 的 body 在 FakeAsync 裡同步執行，整個測試期間不會讓出給真實 event loop，所以回覆在測試結束前永遠到不了。
- 證據：照規格字面在 `_export()` 寫成 `await (inspector.diagnosticInfoSource ?? const DefaultDiagnosticInfoSource()).collect()`，`test/ui/export_report_sheet_test.dart` 會有 **10 個既有測試失敗**：未配置 source 的匯出全部卡在 await，`pumpAndSettle` 先返回，`shared.single` 拋 `Bad state: No element`。失敗的測試包括 `sharing hands the report...`、`defaults to the last-5m window`、AC-1 的兩個 variant 等。直接在 `testWidgets` body 裡 `await` 未 mock 的讀取則會卡住直到逾時。
- 影響範圍不只本 repo：宿主若有 widget test 會開啟匯出 sheet 並分享，用同樣的寫法也會卡住，等於破壞宿主的測試（userspace）。

### 8.2 因此改變「何時讀」：開 sheet 時預讀，匯出時不等

- `ExportReportSheet` 的 `initState` 在宿主**沒有** source 時，啟動一次內建讀取，結果存進 `_builtIn`。匯出時只多一個 `info ?? _builtIn`，**完全不等 plugin**。
- 宿主有 source 時，`_builtIn` 永遠是 `null`，既有的 `await host.collect()` 與 try-catch 一字不改。宿主 `collect()` 拋錯時 `info` 為 `null`，`null ?? null` 仍是 `null`，不會退回內建。這個不變式讓 `??` 不可能混用兩個來源。
- 為什麼合理：內建讀的是 App 生命週期內不會變的值（版本、機型、OS 版本），早讀和晚讀結果相同。宿主 source 是不透明的 callback，可能回傳動態值，所以維持匯出當下才 await。這是兩種資料的本質差異，不是補丁。
- 附帶好處：web 上 `package_info_plus` 要用 HTTP 抓 `version.json`，這段延遲落在 sheet 開啟期間，不會拖慢匯出；某個 plugin 卡住也不會讓匯出按鈕永遠 busy。
- 代價（明說）：使用者在 sheet 開啟後、預讀完成前就按下分享，三列會是 `N/A`。實際上 bottom sheet 的開啟動畫就約 250ms，channel 讀取只要幾 ms，這個時間窗在實務上不存在。不為它加等待邏輯，因為一等待，8.1 的問題就回來了。
- AC-17 的成立方式因此改變：既有測試沒有 mock channel，預讀在 FakeAsync 裡永遠不會完成，`_builtIn` 保持 `null`，所以三列仍是 `N/A`。原因不是 `MissingPluginException`。T11 的測試檔與 helper 註解會寫明這點。

---

## 9. 開放問題裁決（OQ-1～OQ-7）

| OQ | 裁決 | 理由與證據 |
|:---|:---|:---|
| **OQ-1** 落點 | **(b) 匯出流程 fallback**（實作在 sheet：開啟時預讀，匯出時 `info ?? _builtIn`，見 8.2）。內建型別**不**從 barrel 匯出 | (a) 會直接打破既有測試 `test/core/flutter_inspector_test.dart` 的 `diagnosticInfoSource defaults to null`（違反 AC-17），而且有規格指出的陷阱：宿主寫 `diagnosticInfoSource: kDebugMode ? X() : null` 時，明確傳入的 `null` 不會套用預設值，等於多出第二種停用方式。(b) 不動建構子、getter 和公開語意；省略與傳 `null` 同義，都代表內建，停用途徑只有一種（回傳 `const DiagnosticInfo()` 的 source）。不匯出的理由：目前沒有需求；匯出後唯一的用途是「包一層再改其中一欄」，這正是規格排除的逐欄合併；以後要匯出也不會破壞相容性。放在 `lib/src/sources/`，和同樣不匯出的 `OperationLogSource` 一致 |
| **OQ-2** 版本範圍 | `device_info_plus: ^13.0.0`、`package_info_plus: ^10.0.0`（不跨 major）。驗證矩陣見 T12 | 見第 10 節。重點：`share_plus ^13` 的每個版本都要求 `win32 ^6`，而兩個 plugin 只有 13.x／10.x 接受 `win32` 6，更早的 Dart 3 版本全部鎖在 `win32` ≤5。放寬範圍只會留下永遠解析不到的版本，也無從驗證 |
| **OQ-3** 測試 mock | `device_info_plus`：mock method channel `dev.fluttercommunity.plus/device_info`，回傳涵蓋所有欄位的 map（Android／iOS／macOS）；Windows／Linux 則把 `DeviceInfoPlatform.instance` 換成測試替身，回傳預先建好的 model（第 11.1 節）。`package_info_plus`：單元測試用 `PackageInfo.setMockInitialValues`；sheet 測試則把 channel `dev.fluttercommunity.plus/package_info` mock 成失敗。共用 helper 放在 `test/mock/mock_plugins.dart` | (1) `AndroidDeviceInfo.setMockInitialValues` 在 13.3.0 新增必填參數 `time`，13.0.0 沒有這個參數（已 diff `fromMap` 確認），同一份測試無法同時在上下限編譯；channel map 多給的 key 在舊版會被忽略，上下限都能用（dry-run 已驗證）。(2) `DeviceInfoPlugin.setMockInitialValues` 回傳的是新 instance，要用就得替 source 加注入參數；而 `DeviceInfoPlugin` 只做 per-instance cache，source 每次 `collect()` 都 new 一個，測試之間不會互相汙染。(3) `PackageInfo` 把結果存在 static cache 且沒有 reset API（`setMockInitialValues` 會直接覆寫），所以單元測試在 `setUp` 裡每次都重設；「App 讀取失敗」改在 sheet 測試驗證：用 channel 拋 `MissingPluginException`，失敗結果不會被 cache（`fromPlatform` 只在成功時賦值，已讀原始碼確認）。(4) mock handler 都用 `addTearDown` 移除，因為 `TestDefaultBinaryMessenger` 不會在測試之間自動清除 handler（已讀 flutter_test 原始碼確認）。(5) 8.1 的限制：凡是會 await plugin 讀取的測試都**必須** mock，連「失敗」也要用 mock 做。(6) Windows／Linux 的 getter 是 `await _platform.deviceInfo() as WindowsDeviceInfo`／`as LinuxDeviceInfo`。在非該平台的測試主機上，預設 instance 是 `MethodChannelDeviceInfo`，回傳的是 `BaseDeviceInfo`，channel mock 只能讓轉型拋 `TypeError`，測不到真正的分支 |
| **OQ-4** 各平台欄位 | Android／iOS 依 10.3 表格。iOS 的 `OS` 用 `systemName`，iPhone 得到 `iOS 17.4`，iPad 得到 `iPadOS 17.4`。web：`Device`／`OS` 為 `N/A`（在任何 plugin 呼叫前就以 `kIsWeb` 擋下），`App version` 照填。桌面（2026-12-04 修訂）：只填既有依賴 `device_info_plus` 讀得到、且不含個人資料的欄位，要靠其他套件才拿得到的維持 `N/A`。macOS：`Device` 取 `model`（原始機型代號，如 `Mac14,2`），`OS` 為 `macOS <majorVersion>.<minorVersion>.<patchVersion>`（如 `macOS 14.4.1`）。Windows：`Device` 為 `N/A`，`OS` 為 `Windows <majorVersion>.<minorVersion>.<buildNumber>`（如 `Windows 10.0.22631`）。Linux：`Device` 為 `N/A`，`OS` 取 `prettyName`（如 `Ubuntu 24.04.1 LTS`）。三個平台的 `App version` 都照填。不變式：**`OS` 讀得到就填；`Device` 只在平台提供不含個人資料的硬體型號時才填（Android／iOS／macOS）** | `systemName` 與字面 `'iOS'` 長度相同，但說的是實話（plugin 原生端直接回傳 `UIDevice.systemName`）。web 的 `App version` 來自該 web app 的 `version.json`，是真實版本，不算冒充原生；`Device`／`OS` 若照 `defaultTargetPlatform` 分派，Android 手機的瀏覽器會印出 `Android 14 (SDK 34)` 這種原生格式，正是 AC-18 禁止的情況。桌面的依據（2026-12-04 修訂，已讀 13.0.0 與 13.3.0 原始碼）：`macOsInfo` 走 method channel（`MacOsDeviceInfo.fromMap`），`model` 與 iOS 的 `utsname.machine` 同屬原始代號，所以同樣不轉成商品名（不用 `modelName`）。`windowsInfo`（Dart FFI 實作）沒有任何硬體型號欄位，只有 `computerName`／`userName`；這兩個是個人資料，不得寫進會被分享出去的報告。`productName` 讀自 registry，在 Windows 11 上仍回報 `Windows 10`（registry 的已知問題），所以不採用，改輸出 `ver` 指令的版本號格式；三個欄位都是 `int`，沒有空字串特例。`linuxInfo` 讀 `/etc/os-release`，只描述發行版，沒有硬體型號；`prettyName` 不會是 null（找不到檔案時 plugin 給 `'Linux'`），若發行版寫成空字串，交給 builder 既有的 `_orNA` 轉成 `N/A`。三個 model 檔在 13.0.0 與 13.3.0 完全相同（已 diff）。iOS 模擬器的 `utsname.machine` 由 plugin 換成 `SIMULATOR_MODEL_IDENTIFIER`（已讀 `FPPDeviceInfoPlusPlugin.m` 確認），所以模擬器上也是 `iPhone15,2` 這類值，不是 `arm64` |
| **OQ-5** 失敗記錄 | 每個失敗的讀取用 `debugPrint` 記一行（不印 stack）：`inspector default diagnostic info: <app\|device> read failed: <e>` | 和 `PlatformEnvironment.capture()` 失敗會記錄的精神一致（b72de0d：失敗必須能和「本來就沒有」區分），實務上最常見的是 hot restart 沒有重建原生端造成的 `MissingPluginException`，例外訊息已寫出是哪個 channel，stack 沒有額外資訊。規格擔心的雜訊因為 8.2 而消失：既有測試的預讀永遠不會完成，自然不會失敗，也就不會輸出任何東西；只有刻意 mock 失敗的測試會各印一行 |
| **OQ-6** 標示來源 | **不做** | 沒有需求；不逐欄合併時三列必然同源；在 header 加來源標示會改變既有的列（有 AC-3 風險），還會增加一種報告長相 |
| **OQ-7** `example/` | 只做新依賴需要的建置與原生設定調整；**不**另外示範覆寫或停用 | 零接線就生效本身就是示範；覆寫與停用由 README 說明。實查 example 的部署目標：iOS 15.6（plugin 要求 ≥13）、macOS 11.0（要求 ≥10.15），預期不需修改。Android 的 AGP 8.11.1 低於 plugin README 寫的 8.12.1，但既有依賴 `share_plus` 13 的 README 也寫一樣的要求，所以不是新增的下限。dry-run 已確認 `flutter build apk --debug` 與 `flutter build ios --simulator --debug` 在不改 example 任何設定的情況下成功 |

---

## 10. 依賴版本查證（OQ-2 證據）

資料來源：`curl -s https://pub.dev/api/packages/<pkg>`（2026-12-03 抓取）、`https://pub.dev/api/packages/<pkg>/score` 的 tags、`~/.pub-cache` 內 `device_info_plus-13.3.0`／`package_info_plus-10.2.2` 原始碼與 CHANGELOG，以及從 `https://pub.dev/api/archives/` 下載的 `device_info_plus-13.0.0`／`package_info_plus-10.0.0` 原始碼。

| 項目 | `device_info_plus` | `package_info_plus` | 既有 `share_plus ^13` |
|:---|:---|:---|:---|
| 採用範圍 | `^13.0.0`（13.0.0–13.3.0） | `^10.0.0`（10.0.0–10.2.2） | 13.0.0–13.3.1 |
| `win32` | 13.x：`^6.0.x`；≤12.4.0：`^5.x` | 10.x：`^6.0.x`；≤9.0.1：`^5.5.3` | 全部 `^6.0.x` |
| 最舊版本的 env | 13.0.0：Flutter ≥3.41.0、Dart ≥3.11.0 | 10.0.0：同左 | 13.0.0：同左 |
| 13.1.0／10.1.0 起的 env | Flutter ≥3.38.1、Dart ≥3.10.0 | 同左 | 13.1.0 起同左；`flutter_local_notifications ^22` 也是 3.38.1／3.10 |
| 原生下限（README Requirements） | iOS 13、macOS 10.15、Java 17、Kotlin 2.2.0、AGP ≥8.12.1；Android `minSdk 21` | 同左；Android `minSdk 19` | **完全相同**（iOS 13、macOS 10.15、Java 17、Kotlin 2.2.0、AGP ≥8.12.1） 〔已由第 17 節更正：`device_info_plus` 另需 Xcode ≥ 26.1.1〕 |
| privacy manifest | iOS／macOS 皆內附 `PrivacyInfo.xcprivacy`（隨 plugin 打包，宿主不需處理） | 同左 | — |
| pub.dev `is:wasm-ready` tag | 無 | 無 | 無（但本套件 3.1.0 有） |

結論：

1. **最大相容範圍就是 `^13.0.0`／`^10.0.0`**。兩者更早的 Dart 3 版本（`device_info_plus` 9.0.0 起、`package_info_plus` 4.0.0 起）全部依賴 `win32` ≤5，和 `share_plus ^13` 要求的 `win32 ^6` 不可能同時解析。反過來說，**任何今天能解析本套件 3.1.0、又同時用了這兩個 plugin 的宿主，必然已經在 13.x／10.x**。所以規格 10.6-1 擔心的版本衝突，對現有宿主不會發生；剩下的風險只在未來（例如 plugin 出 14.x／11.x 而宿主先升級）。
2. **實際有效的 SDK 下限不變**。規格 10.2 寫 `share_plus` 要求 Flutter ≥3.41、Dart ≥3.11，那是 13.0.0 的要求；13.1.0 起已降到 3.38.1／3.10。兩個新依賴的 13.1.0+／10.1.0+ 要求相同，因此在 Flutter 3.38.1 上仍解析得到。`environment` 區段不動（AC-19）。
3. **原生下限不變**（規格 10.6-4）：兩個 plugin 的要求和既有的 `share_plus` 13 一模一樣，宿主不會因此被迫調高部署目標或 AGP。 〔已由第 17 節更正：`device_info_plus` 另需 Xcode ≥ 26.1.1〕
4. **計畫用到的欄位在 13.0.0 與 13.3.0 型別一致**（已 diff）：`AndroidDeviceInfo.manufacturer`／`model`（`String`）、`version.release`（`String`）、`version.sdkInt`（`int`）、`IosDeviceInfo.systemName`／`systemVersion`（`String`）、`utsname.machine`（`String`）、`MacOsDeviceInfo.model`（`String`）與 `majorVersion`／`minorVersion`／`patchVersion`（`int`）、`WindowsDeviceInfo.majorVersion`／`minorVersion`／`buildNumber`（`int`）、`LinuxDeviceInfo.prettyName`（`String`）。`macos_device_info.dart`、`windows_device_info.dart`、`linux_device_info.dart` 三個檔案在兩版完全相同。`DeviceInfoPlugin` 整個檔案在 13.0.0 與 13.3.0 相同，`IosDeviceInfo.fromMap` 相同；`AndroidDeviceInfo.fromMap` 只多了 `time`（13.3.0，non-null `int`）。`PackageInfo.version`／`buildNumber`（`String`）與 `PackageInfo.setMockInitialValues` 的簽章在 10.0.0 與 10.2.2 相同。13.x／10.x 之內沒有標記為 BREAKING 的變更。
5. **WASM**：`device_info_plus` 主 library 無條件 import `dart:io`（11.0.0 的 CHANGELOG 寫「fixed webasm compliance」）。pub.dev tag 無法作為判斷依據（`share_plus` 也沒有 tag，但本套件有）。以實際建置為準：probe app 的 `flutter build web --wasm` 成功，`flutter build web` 的 Wasm dry run 只回報既有的 `share_text_web.dart:15`（也就是 7 個既有 info 之一），沒有新的發現。結論：本套件仍可編譯到 WASM，README 可以保留 WASM 相容的說法，但要拿掉「不依賴任何 device-info plugin」。pub.dev 的 `is:wasm-ready` tag 要等發版後由 pana 判定，列入風險。
6. **`example/` 無法驗證 web**：`flutter build web --wasm` 在 example 失敗，原因是 `objectbox` 使用 `dart:ffi`（錯誤全部出自 `objectbox-5.3.2`），與本功能無關；`objectbox_demo.dart` 的 `kIsWeb` 是執行期判斷，擋不住編譯。因此 T12 的 web／WASM 驗證改用 scratchpad 的 probe app。
7. **dev-only 依賴 `device_info_plus_platform_interface: ^8.0.0`**（用途見第 11.1 節）：範圍對齊 `device_info_plus` 本身的要求（13.0.0 要 `^8.0.0`，13.3.0 要 `^8.1.0`；pub.dev 上 8.x 只有 8.0.0 與 8.1.0）。它放在 `dev_dependencies`，不會傳遞給宿主，`lib/` 也不 import；執行期仍然只多兩個依賴（AC-19 約束的是 `dependencies`）。不寫這一行不行：它只是間接依賴，而 `device_info_plus` 只匯出 `BaseDeviceInfo`，`test/mock/mock_plugins.dart` 直接 import 會觸發 `depend_on_referenced_packages`（dry-run 已實測）。
8. **`pubspec.lock` 實際新增項**（dry-run 比對前後的 lock）：`device_info_plus` 13.3.0、`device_info_plus_platform_interface` 8.1.0、`package_info_plus` 10.2.2、`package_info_plus_platform_interface` 4.1.0，以及間接依賴 `win32_registry` 3.0.3；既有套件的版本一個都沒變。另外，`package_info_plus` 10.x 對既有的間接依賴 `http` 加上 `^1.6.0` 下限（目前 lock 已是 1.6.0）；`device_info_plus` 要求的 `file`／`ffi`／`meta`，現有 lock 也已滿足。宿主的 lock 會多出同一組套件，宿主自己若把 `http` 釘在 1.6.0 以下，就會解析失敗。

---

## 11. 方向 Trade-off

| 方案 | 結論 | 理由 |
|:---|:---|:---|
| **A：sheet 開啟時預讀內建 source，匯出時 `info ?? _builtIn`；宿主路徑不變** | **採用** | 匯出永遠不等 plugin。既有測試與宿主測試都不會卡住（8.1）。宿主路徑一字不改。sheet 的 production diff 約 +18 行 |
| B：匯出時 `await (host ?? const DefaultDiagnosticInfoSource()).collect()`（規格字面） | 否決 | 實測打掉 10 個既有測試（8.1），也會卡住宿主的 widget test。要救就得加 `test/flutter_test_config.dart`，在全域 `setUp` 裡 `ensureInitialized` 並 mock 兩個 channel：這會改變全部 1000+ 個測試的 binding 初始化時機，而且救不了宿主的測試 |
| C：在 `FlutterInspector` 建構時預讀，存在 core 物件上 | 否決 | 每個建立 inspector 的測試（數百個，很多是沒有 binding 的 `test()`）都會觸發 channel 呼叫並印出失敗記錄。binding 初始化前就建立 inspector 的宿主會永遠讀不到值。core 類別也因此多一份狀態 |
| D：建構子預設值（OQ-1 (a)） | 否決 | 打破 `diagnosticInfoSource defaults to null` 測試，並引入「明確傳 `null`」陷阱（第 9 節 OQ-1） |
| E：替 source 加注入參數（讀取函式或 plugin instance）方便測試 | 否決 | channel mock 已能覆蓋 Android／iOS／macOS 與兩種失敗；Windows／Linux 由 dev-only 的 platform 替身覆蓋（11.1），上下限都可用。加參數只會多出一個為測試而存在的 API 面 |

### 11.1 Windows／Linux 讀取怎麼測（2026-12-04 修訂）

| 方案 | 結論 | 理由 |
|:---|:---|:---|
| **甲：`dev_dependencies` 加 `device_info_plus_platform_interface`，測試替身 `_FakeDeviceInfoPlatform extends DeviceInfoPlatform`** | **採用** | `windowsInfo`／`linuxInfo` 直接轉型 `DeviceInfoPlatform.instance.deviceInfo()` 的結果，換掉 instance 就能餵進建好的 `WindowsDeviceInfo`／`LinuxDeviceInfo`，跑的是 `_device` 的真實分支。用 `extends` 會帶上 token，可通過 `verifyToken`。`lib/` 不需任何改動，也不 import `dart:io`；新依賴只在 `dev_dependencies`，不會傳遞給宿主，符合「執行期不額外引用套件」 |
| 乙：沿用 channel mock | 不可行 | 在非該平台的測試主機上，預設 instance 是 `MethodChannelDeviceInfo`，回傳 `BaseDeviceInfo`，`as WindowsDeviceInfo` 一定拋 `TypeError`，只能測到 `N/A` |
| 丙：`DefaultDiagnosticInfoSource({DeviceInfoPlugin? plugin})`，測試傳入 `DeviceInfoPlugin.setMockInitialValues(...)` | 否決 | 不用新依賴，代價是為了測試在 `lib/` 開注入參數（等於方案 E）；而且 Android／iOS／macOS 走 channel、Windows／Linux 走注入，同一個 source 會有兩條測試路徑 |
| 丁：呼叫 `device_info_plus` 已匯出的 `DeviceInfoPlusLinuxPlugin.registerWith()` | 否決 | 讀的是測試主機真實的檔案系統（macOS 上沒有 `/etc/os-release`，得到 `Linux`；Linux 主機上得到實際的發行版），結果不固定；不 import platform interface 就拿不到原本的 instance，無從還原。Windows 版的欄位初始化會 `DynamicLibrary.open('ntdll.dll')`，非 Windows 主機上建構就失敗 |

- 還原方式：helper `mockDeviceInfoPlatform` 進來時保存原 instance，用 `addTearDown` 還原，和 `mockPlugin` 的寫法一致，只作用於呼叫它的那個測試。效果等同 `setUp` 保存、`tearDown` 還原，差別是不會套到同一個 group 裡不需要它的測試。dry-run 中 Windows／Linux 測試之後的 `a failed device read...` 仍拿到 channel 的 `MissingPluginException`，證實已還原。
- `WindowsDeviceInfo` 的建構子有 25 個必填參數，fixture 放在 `test/mock/mock_plugins.dart`。`productName` 刻意填成 Windows 11 實際回報的 `Windows 10 Pro`，搭配 build `22631`，斷言 `OS` 不是取自它。

---

## 12. 檔案異動清單

| 任務 | 寫入路徑 | 動作 | 預估 |
|:---|:---|:---:|:---:|
| T10 | `pubspec.yaml` | 修改 | +3（`dependencies` 兩行、`dev_dependencies` 一行） |
| T10 | `lib/src/sources/default_diagnostic_info_source.dart` | 新增 | +104 |
| T10 | `test/mock/mock_plugins.dart` | 新增 | +168 |
| T10 | `test/sources/default_diagnostic_info_source_test.dart` | 新增 | +141 |
| T11 | `lib/src/ui/dashboard/export_report_sheet.dart` | 修改 | +18 / -1 |
| T11 | `test/ui/export_report_sheet_test.dart` | 修改（只新增 import、一個 group、`_EmptySource`） | +74 |
| T12 | 無永久寫入（下限驗證在拋棄式副本進行）；條件式：`example/android/settings.gradle.kts`（僅在 8.1 以外的新建置失敗時） | — | — |
| T13 | `lib/src/models/diagnostic_info.dart`、`lib/src/core/flutter_inspector.dart`（只改 dartdoc） | 修改 | 約 +15 / -14 |
| T14 | `README.md` | 修改 | 約 +48 / -47 |
| T15 | `README.zh-TW.md` | 修改 | 約 +48 / -47 |
| T16 | `docs/architecture/data-flow.md` | 修改 | 約 +4 / -3 |
| T17 | `docs/architecture/overview.md` | 修改 | +1 / -1 |
| T18 | `docs/architecture/file-reference.md` | 修改 | +2 / -1 |
| T19 | `docs/brainstorm/2026-11-18-features-brainstorm.md` | 修改（只加註） | +2 |
| T20 | 無 repo 寫入；外部：PR #268、Issue #267 | — | — |
| T21 | 無寫入 | — | — |

- **寫入路徑兩兩不重疊**。
- **`pubspec.yaml` 只動兩處**：`dependencies` 加兩行、`dev_dependencies` 加一行（第 10 節第 7 點）；不出現 `dependency_overrides`。
- **不動**：`lib/flutter_inspector_kit.dart`（不匯出，OQ-1）、`DiagnosticInfo`／`DiagnosticInfoSource` 的型別與介面、`environment` 區段、`test/core/flutter_inspector_test.dart`、既有測試的任何一行、`CHANGELOG.md` 與版號四處（規格 10.3 ❌）、`lib/src/utils/agent_prompt.dart`（不讀這三列）、redaction 邏輯。
- **格式化只針對本任務碰到的檔案**：`dart format <檔案…>`，不要 `dart format lib`。dry-run 中 `dart format lib` 會順手改到無關的 `console_tab.dart`。

### 依賴與並行

```text
T10 ──► T11 ──► T12 ──┬─► T14 ─┐
                      ├─► T15 ─┤
T13, T16, T17, T18, T19（微任務，T11 後任何時間）──┤
                                                  └─► T20 ──► T21
```

- T11 需要 T10 的型別才能編譯。T12 驗證的是 T10＋T11 的成品。
- T14、T15 引用 T12 的結論（WASM 敘述、example 是否需要調整）；兩者彼此獨立，**可並行**。
- 微任務只引用本計畫已定案的名稱（`DefaultDiagnosticInfoSource`、`lib/src/sources/default_diagnostic_info_source.dart`、依賴範圍），T11 之後可與 T12–T15 並行。
- T20 需要 T14／T15 定稿後的說法；T21 最後執行。

---

## 13. 任務

### T10 `[非微任務]`：新增依賴與內建 `DefaultDiagnosticInfoSource`

**目的**：AC-13、AC-14、AC-16（source 層）、AC-18、AC-19。
**寫入**：`test/mock/mock_plugins.dart`（新）、`test/sources/default_diagnostic_info_source_test.dart`（新）、`pubspec.yaml`、`lib/src/sources/default_diagnostic_info_source.dart`（新）

**Step 1（Red）**：建立 `test/mock/mock_plugins.dart`：

```dart
import 'package:device_info_plus/device_info_plus.dart';
import 'package:device_info_plus_platform_interface/device_info_plus_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// device_info_plus 13.x's channel (`MethodChannelDeviceInfo` in
/// device_info_plus_platform_interface).
const deviceInfoChannel = MethodChannel(
  'dev.fluttercommunity.plus/device_info',
);

/// package_info_plus 10.x's channel (`MethodChannelPackageInfo`).
const packageInfoChannel = MethodChannel(
  'dev.fluttercommunity.plus/package_info',
);

/// Answers [channel] with [reply] for the current test only, or fails it with
/// MissingPluginException when [reply] is `null`. Returns the calls it got.
///
/// Inside testWidgets an unmocked channel never answers at all (the engine's
/// reply cannot reach the fake-async zone), so a test that awaits a plugin
/// read must mock it, even to make it fail.
List<MethodCall> mockPlugin(
  WidgetTester tester, {
  required MethodChannel channel,
  Map<String, Object?>? reply,
}) {
  final calls = <MethodCall>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (call) async {
    calls.add(call);
    return reply ?? (throw MissingPluginException());
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  return calls;
}

/// Makes device_info_plus answer with [info] for the current test only.
///
/// For Windows / Linux, whose Dart implementations a channel mock cannot
/// reach: `windowsInfo` / `linuxInfo` cast whatever the platform instance
/// returns, and on any other test host that is the channel's BaseDeviceInfo.
void mockDeviceInfoPlatform(BaseDeviceInfo info) {
  final original = DeviceInfoPlatform.instance;
  DeviceInfoPlatform.instance = _FakeDeviceInfoPlatform(info);
  addTearDown(() => DeviceInfoPlatform.instance = original);
}

// `extends` (not `implements`) carries the token verifyToken checks.
class _FakeDeviceInfoPlatform extends DeviceInfoPlatform {
  _FakeDeviceInfoPlatform(this.info);

  final BaseDeviceInfo info;

  @override
  Future<BaseDeviceInfo> deviceInfo() async => info;
}

/// Every key `AndroidDeviceInfo.fromMap` reads as non-null across 13.0–13.3
/// (13.3.0 added `time`); older 13.x ignore the extra key.
const androidDeviceData = <String, Object?>{
  'manufacturer': 'Google',
  'model': 'Pixel 7',
  'version': {
    'release': '14',
    'sdkInt': 34,
    'codename': 'REL',
    'incremental': '',
    'previewSdkInt': 0,
  },
  'board': '',
  'bootloader': '',
  'brand': '',
  'device': '',
  'display': '',
  'fingerprint': '',
  'hardware': '',
  'host': '',
  'id': '',
  'product': '',
  'tags': '',
  'type': '',
  'time': 0,
  'isPhysicalDevice': true,
  'freeDiskSize': 0,
  'totalDiskSize': 0,
  'isLowRamDevice': false,
  'physicalRamSize': 0,
  'availableRamSize': 0,
};

/// Every key `IosDeviceInfo.fromMap` reads as non-null in 13.x.
const iosDeviceData = <String, Object?>{
  'systemName': 'iOS',
  'systemVersion': '17.4',
  'utsname': {
    'machine': 'iPhone15,2',
    'sysname': '',
    'nodename': '',
    'release': '',
    'version': '',
  },
  'name': '',
  'model': '',
  'modelName': '',
  'localizedModel': '',
  'isPhysicalDevice': true,
  'isiOSAppOnMac': false,
  'isiOSAppOnVision': false,
  'freeDiskSize': 0,
  'totalDiskSize': 0,
  'physicalRamSize': 0,
  'availableRamSize': 0,
};

/// Every key `MacOsDeviceInfo.fromMap` reads as non-null in 13.x; it assigns
/// straight from the map, so a missing int key is a TypeError.
const macosDeviceData = <String, Object?>{
  'model': 'Mac14,2',
  'majorVersion': 14,
  'minorVersion': 4,
  'patchVersion': 1,
  'computerName': '',
  'hostName': '',
  'arch': '',
  'modelName': '',
  'kernelVersion': '',
  'osRelease': '',
  'activeCPUs': 0,
  'memorySize': 0,
  'cpuFrequency': 0,
};

final linuxDeviceInfo = LinuxDeviceInfo(
  name: 'Ubuntu',
  id: 'ubuntu',
  prettyName: 'Ubuntu 24.04.1 LTS',
  machineId: null,
);

final windowsDeviceInfo = WindowsDeviceInfo(
  majorVersion: 10,
  minorVersion: 0,
  buildNumber: 22631,
  // What Windows 11 really reports, which is why the OS row ignores it.
  productName: 'Windows 10 Pro',
  computerName: '',
  numberOfCores: 0,
  systemMemoryInMegabytes: 0,
  userName: '',
  platformId: 0,
  csdVersion: '',
  servicePackMajor: 0,
  servicePackMinor: 0,
  suitMask: 0,
  productType: 0,
  reserved: 0,
  buildLab: '',
  buildLabEx: '',
  digitalProductId: Uint8List(0),
  displayVersion: '',
  editionId: '',
  installDate: DateTime(2024),
  productId: '',
  registeredOwner: '',
  releaseId: '',
  deviceId: '',
);
```

> `mockDeviceInfoPlatform` 與 `_FakeDeviceInfoPlatform` 的取捨見第 11.1 節；`device_info_plus_platform_interface` 由 Step 4 加進 `dev_dependencies`。`Uint8List` 已由 `package:flutter/services.dart` 匯出，另外 import `dart:typed_data` 會觸發 `unnecessary_import`（dry-run 實測），所以不寫。

> `throw MissingPluginException()` 被 `setMockMethodCallHandler` 轉成 null envelope，呼叫端收到的就是真正的 `MissingPluginException`，而且走 microtask，在 FakeAsync 裡也會完成（已讀 `test_default_binary_messenger.dart` 確認）。fixture 放在 `test/mock/`，符合 `flutter-styles.md` §8.2「通用測試資料放 `test/mock/`」的慣例；這個目錄目前不存在，由本任務新建。

**Step 2（Red）**：建立 `test/sources/default_diagnostic_info_source_test.dart`：

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter_inspector_kit/src/models/diagnostic_info.dart';
import 'package:flutter_inspector_kit/src/sources/default_diagnostic_info_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../mock/mock_plugins.dart';

void _mockPackageInfo({String version = '2.3.1', String buildNumber = '45'}) =>
    PackageInfo.setMockInitialValues(
      appName: '',
      packageName: '',
      version: version,
      buildNumber: buildNumber,
      buildSignature: '',
    );

void main() {
  const source = DefaultDiagnosticInfoSource();

  // PackageInfo caches in a static with no reset, so every test here sets it;
  // a failing app read is covered in export_report_sheet_test instead.
  setUp(_mockPackageInfo);

  group('DefaultDiagnosticInfoSource (§10)', () {
    testWidgets('Android: manufacturer + model, release + SDK (AC-13)', (
      tester,
    ) async {
      mockPlugin(tester, channel: deviceInfoChannel, reply: androidDeviceData);

      expect(
        await source.collect(),
        const DiagnosticInfo(
          appVersion: '2.3.1+45',
          deviceModel: 'Google Pixel 7',
          osVersion: 'Android 14 (SDK 34)',
        ),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('iOS: raw machine identifier, system name + version (AC-14)', (
      tester,
    ) async {
      mockPlugin(tester, channel: deviceInfoChannel, reply: iosDeviceData);

      expect(
        await source.collect(),
        const DiagnosticInfo(
          appVersion: '2.3.1+45',
          deviceModel: 'iPhone15,2',
          osVersion: 'iOS 17.4',
        ),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('macOS: raw model identifier, macOS + version (AC-18)', (
      tester,
    ) async {
      mockPlugin(tester, channel: deviceInfoChannel, reply: macosDeviceData);

      expect(
        await source.collect(),
        const DiagnosticInfo(
          appVersion: '2.3.1+45',
          deviceModel: 'Mac14,2',
          osVersion: 'macOS 14.4.1',
        ),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('Windows: version numbers, never productName; no Device '
        '(AC-18)', (tester) async {
      mockDeviceInfoPlatform(windowsDeviceInfo);

      expect(
        await source.collect(),
        const DiagnosticInfo(
          appVersion: '2.3.1+45',
          osVersion: 'Windows 10.0.22631',
        ),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('Linux: os-release pretty name; no Device (AC-18)', (
      tester,
    ) async {
      mockDeviceInfoPlatform(linuxDeviceInfo);

      expect(
        await source.collect(),
        const DiagnosticInfo(
          appVersion: '2.3.1+45',
          osVersion: 'Ubuntu 24.04.1 LTS',
        ),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

    testWidgets('a failed device read leaves the app version alone (AC-16)', (
      tester,
    ) async {
      mockPlugin(tester, channel: deviceInfoChannel);

      expect(
        await source.collect(),
        const DiagnosticInfo(appVersion: '2.3.1+45'),
      );
    });

    testWidgets('a partial app version never dangles a "+" (AC-16)', (
      tester,
    ) async {
      mockPlugin(tester, channel: deviceInfoChannel, reply: androidDeviceData);

      _mockPackageInfo(buildNumber: '');
      expect((await source.collect()).appVersion, '2.3.1');

      _mockPackageInfo(version: '');
      expect((await source.collect()).appVersion, isNull);
    });

    testWidgets(
      'web never asks device_info, even on an Android browser (AC-18)',
      (tester) async {
        final calls = mockPlugin(
          tester,
          channel: deviceInfoChannel,
          reply: androidDeviceData,
        );

        expect(
          await source.collect(),
          const DiagnosticInfo(appVersion: '2.3.1+45'),
        );
        expect(calls, isEmpty);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
      // kIsWeb is a compile-time constant: run with `--platform chrome`.
      skip: !kIsWeb,
    );
  });
}
```

**Step 3**：`rtk flutter test test/sources/default_diagnostic_info_source_test.dart`。預期**編譯失敗**（`package:package_info_plus` 與 source 檔都不存在），這就是 Red。

**Step 4**：`pubspec.yaml` 的 `dependencies` 依字母序插入兩行、`dev_dependencies` 插入一行（其餘不動，`environment` 不動）：

```yaml
dependencies:
  flutter:
    sdk: flutter
  device_info_plus: ^13.0.0
  dio: ^5.2.0
  share_plus: ^13.0.0
  flutter_local_notifications: ^22.0.0
  package_info_plus: ^10.0.0
  web: ^1.1.0

dev_dependencies:
  device_info_plus_platform_interface: ^8.0.0
  flutter_test:
    sdk: flutter
  flutter_lints: ^6.0.0
```

> 既有清單本來就不是嚴格字母序（`share_plus` 在 `flutter_local_notifications` 之前），所以只在各自的字母位置插入，不重排既有行，讓 diff 只有 +3。`device_info_plus_platform_interface` 只供 `test/mock/mock_plugins.dart` 的 Windows／Linux 替身使用，版本範圍與取捨見第 10 節第 7 點、第 11.1 節。

接著執行 `rtk flutter pub get`。預期解析成功，`example/` 也一併解析。

**Step 5（Green）**：建立 `lib/src/sources/default_diagnostic_info_source.dart`：

```dart
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../models/diagnostic_info.dart';

/// The [DiagnosticInfoSource] a report uses when the host passes none
/// (omitted or `null`).
///
/// Internal (not exported from the barrel). Reads `package_info_plus` for the
/// app version and `device_info_plus` for the device and OS. The two reads
/// fail independently, each into `null` (`N/A`), so `collect()` never throws.
class DefaultDiagnosticInfoSource implements DiagnosticInfoSource {
  const DefaultDiagnosticInfoSource();

  @override
  Future<DiagnosticInfo> collect() async {
    // _read never throws, so .wait never surfaces a ParallelWaitError.
    final (app, device) = await (
      _read('app', _appVersion),
      _read('device', _device),
    ).wait;
    return DiagnosticInfo(
      appVersion: app,
      deviceModel: device?.model,
      osVersion: device?.os,
    );
  }
}

Future<T?> _read<T>(String what, Future<T?> Function() read) async {
  try {
    return await read();
  } catch (e) {
    // Trust boundary, as in PlatformEnvironment.capture: a
    // MissingPluginException (a hot restart that skipped the native rebuild)
    // or a TypeError from the plugin's fromMap costs one row group, never the
    // report. One line, not a stack: the message already names the channel.
    debugPrint('inspector default diagnostic info: $what read failed: $e');
    return null;
  }
}

/// `2.3.1+45`; the bare version when there is no build number; `null`
/// rather than a misleading `+45` when there is no version.
Future<String?> _appVersion() async {
  final info = await PackageInfo.fromPlatform();
  if (info.version.isEmpty) return null;
  return info.buildNumber.isEmpty
      ? info.version
      : '${info.version}+${info.buildNumber}';
}

/// OS wherever the plugin reads it; Device only where the platform names the
/// hardware without naming a person (Android, iOS, macOS). Web never gets
/// here: defaultTargetPlatform there is the browser's host OS, so a phone's
/// browser would print a fake `Android 14 (SDK 34)`.
Future<({String? model, String os})?> _device() async {
  if (kIsWeb) return null;
  final plugin = DeviceInfoPlugin();
  switch (defaultTargetPlatform) {
    case TargetPlatform.android:
      final android = await plugin.androidInfo;
      return (
        model: '${android.manufacturer} ${android.model}',
        os:
            'Android ${android.version.release} '
            '(SDK ${android.version.sdkInt})',
      );
    case TargetPlatform.iOS:
      final ios = await plugin.iosInfo;
      // systemName, not a literal 'iOS': iPads report 'iPadOS'.
      return (
        model: ios.utsname.machine,
        os: '${ios.systemName} ${ios.systemVersion}',
      );
    case TargetPlatform.macOS:
      final mac = await plugin.macOsInfo;
      // The raw identifier (Mac14,2), like iOS's utsname.machine.
      return (
        model: mac.model,
        os:
            'macOS ${mac.majorVersion}.${mac.minorVersion}.'
            '${mac.patchVersion}',
      );
    case TargetPlatform.windows:
      final windows = await plugin.windowsInfo;
      // No hardware model, only computerName / userName, which name a person.
      // productName still says "Windows 10" on Windows 11, so print what
      // `ver` prints instead.
      return (
        model: null,
        os:
            'Windows ${windows.majorVersion}.${windows.minorVersion}.'
            '${windows.buildNumber}',
      );
    case TargetPlatform.linux:
      // /etc/os-release names the distro, not the machine.
      return (model: null, os: (await plugin.linuxInfo).prettyName);
    default:
      // Fuchsia: device_info_plus has no implementation.
      return null;
  }
}
```

設計要點：
- **不變式（2026-12-04 修訂，取代原本「桌面 `Device`／`OS` 一律 `N/A`」）**：`OS` 讀得到就填；`Device` 只在平台提供不含個人資料的硬體型號時才填（Android／iOS／macOS）。因此 `_device` 回傳 `({String? model, String os})?`：整個 record 為 `null` 表示讀不到或不適用（web、Fuchsia、讀取失敗），兩列都是 `N/A`；只有 Windows／Linux 會出現 `model` 為 `null`。
- **退化規則（AC-16 要 0b 訂定的部分）**：`App version` 在 `version` 為空時為 `null`（不輸出殘缺的 `+45`），`buildNumber` 為空時只輸出 version（不輸出殘缺的 `2.3.1+`）。`Device`／`OS` 來自 OS 常數（`Build.MANUFACTURER`／`MODEL`／`VERSION`、`utsname`、`UIDevice`、sysctl、`RtlGetVersion`、`/etc/os-release`），不另外為空字串加防護：channel 平台的 plugin 回傳 `null` 時，`fromMap` 會先拋 `TypeError`，由 `_read` 轉成兩列 `N/A`；Linux 的 `prettyName` 若是空字串，由 builder 既有的 `_orNA` 轉成 `N/A`。
- **兩組讀取並行**：`await (_read('app', _appVersion), _read('device', _device)).wait`（Dart 3 的 record `.wait`）。`_read` 會接住所有錯誤、絕不拋出，所以 `.wait` 不可能出現 `ParallelWaitError`，解構出來就是兩個可為 null 的值。匯出本來就不等預讀（8.2），並行只是讓預讀早點完成。
- **用 `defaultTargetPlatform` 分派，不用 `DeviceInfoPlugin().deviceInfo`**：後者在 plugin 內部用 `dart:io` 的 `Platform.isX` 分派，在 macOS 上跑測試永遠會走 `macOsInfo`，`TargetPlatformVariant` 控制不了。本檔不 import `dart:io`（AC-19）。
- **`default:` 只剩 Fuchsia**（`device_info_plus` 沒有 Fuchsia 實作）。刻意不寫成窮舉的 `switch`：`TargetPlatform` 將來若新增值，窮舉寫法會讓宿主一升級 Flutter 就編譯失敗；`default` 只會降級成 `N/A`。
- **欄位選擇**：macOS 的 `Device` 用 `model`，不用 `modelName`，與 iOS 的 `utsname.machine` 一樣給原始代號。Windows 不用 `computerName`／`userName`（個人資料），也不用 `productName`（Windows 11 上仍是 `Windows 10`）。依據見第 9 節 OQ-4。
- 宿主若用 `debugDefaultTargetPlatformOverride` 模擬別的平台，會呼叫該平台的 getter，拿到的卻是本機資料：channel 平台的 `fromMap` 拋 `TypeError`，Windows／Linux 的 `as` 轉型也拋 `TypeError`，結果都是兩列 `N/A`。會降級，但不會誤導。
- `DeviceInfoPlugin()` 每次 `collect()` 都 new 一個：官方註明建構時不做任何工作；而且它只做 per-instance cache，這樣測試之間不會互相汙染。
- `catch (e)` 也會接住 `Error`：理由與 `PlatformEnvironment.capture` 相同（信任邊界、報告必須產出），已寫在註解中。

**Step 6**：`dart format lib/src/sources/default_diagnostic_info_source.dart test/mock/mock_plugins.dart test/sources/default_diagnostic_info_source_test.dart`

**Step 7**：`rtk flutter test test/sources/default_diagnostic_info_source_test.dart`。預期 **7 個通過、1 個 skipped**（Android、iOS、macOS、Windows、Linux、device 讀取失敗、部分版本；web 那個在 VM 上跳過）。

**Step 8**：`rtk flutter test --platform chrome --plain-name 'web never asks device_info' test/sources/default_diagnostic_info_source_test.dart`。預期 1 個通過。必須用 `--plain-name` 只跑這一個：其他測試期待原生平台的值，而在 web 上 `kIsWeb` 會讓 `Device`／`OS` 變成 `N/A`，這是正確行為，所以不在 chrome 上跑。

**Step 9**：`rtk flutter analyze lib/ test/`，預期仍是 7 個既有 info。

**驗收**：Step 7、8、9 全部符合預期；`rtk proxy grep -nE "^import ['\"]dart:io" lib/src/sources/default_diagnostic_info_source.dart; echo "exit=$?"` 預期 `exit=1`。

---

### T11 `[非微任務]`：`ExportReportSheet` 開啟時預讀、匯出時 `info ?? _builtIn`

**目的**：AC-13（整合）、AC-15、AC-16（App 讀取失敗只影響 `App version`）、AC-17。依賴 T10。
**寫入**：`test/ui/export_report_sheet_test.dart`（只新增）、`lib/src/ui/dashboard/export_report_sheet.dart`

**Step 1（Red）**：`test/ui/export_report_sheet_test.dart` 共 3 處新增，既有測試一行都不改：

1. 在 `import 'package:flutter_test/flutter_test.dart';` 之後加：
   ```dart

   import '../mock/mock_plugins.dart';
   ```
2. 在 `group('DashboardModal export action (AC-19)', () {` **之前**插入：
   ```dart
     group('built-in diagnostic info source (§10)', () {
       testWidgets(
         'without a host source the built-in fills Device / OS, and a failed '
         'app read stays N/A on its own (AC-13, AC-16)',
         (tester) async {
           mockPlugin(
             tester,
             channel: deviceInfoChannel,
             reply: androidDeviceData,
           );
           mockPlugin(tester, channel: packageInfoChannel);
           mockShareSheet(tester);

           await pumpSheet(
             tester,
             FlutterInspector(navigatorKey: GlobalKey<NavigatorState>()),
           );
           await tester.tap(find.text('Share report'));
           await tester.pumpAndSettle();

           expect(
             shared.single,
             contains(
               '| App version | N/A |\n'
               '| Device | Google Pixel 7 |\n'
               '| OS | Android 14 (SDK 34) |\n'
               '| Platform | android |\n',
             ),
           );
         },
         variant: TargetPlatformVariant.only(TargetPlatform.android),
       );

       for (final (label, source, device)
           in <(String, DiagnosticInfoSource, String)>[
             ('a host source', _FakeSource(), 'Pixel 8'),
             ('a throwing host source', _BrokenSource(), 'N/A'),
             ('an opt-out host source', _EmptySource(), 'N/A'),
           ]) {
         testWidgets('$label wins outright: no built-in read, no merge (AC-15)', (
           tester,
         ) async {
           final deviceCalls = mockPlugin(
             tester,
             channel: deviceInfoChannel,
             reply: androidDeviceData,
           );
           final appCalls = mockPlugin(tester, channel: packageInfoChannel);
           mockShareSheet(tester);

           await pumpSheet(
             tester,
             FlutterInspector(
               navigatorKey: GlobalKey<NavigatorState>(),
               diagnosticInfoSource: source,
             ),
           );
           await tester.tap(find.text('Share report'));
           await tester.pumpAndSettle();

           expect(shared.single, contains('| Device | $device |\n| OS | N/A |\n'));
           expect([...deviceCalls, ...appCalls], isEmpty);
         });
       }
     });

   ```
3. 檔尾（`_BrokenSource` 之後）加：
   ```dart

   /// The documented opt-out: a host source with nothing to report.
   class _EmptySource implements DiagnosticInfoSource {
     @override
     Future<DiagnosticInfo> collect() async => const DiagnosticInfo();
   }
   ```

測試設計說明：
- 第一個測試：device channel 回成功、package_info channel 回 `MissingPluginException`，同時驗證內建接線（`Google Pixel 7`／`Android 14 (SDK 34)`）、App 失敗只影響 `App version`、四列環境列照常出現（`| Platform | android |` 緊接在 `OS` 後）。
- AC-15 的三個變化（宿主有值／拋錯／空值停用）：device channel 準備好會讓內建回 `Android 14 (SDK 34)` 的資料，再斷言報告是 `| OS | N/A |`（不逐欄合併、不退回內建），並斷言兩個 channel **零呼叫**（內建讀取不發生）。
- package_info 一律 mock 成失敗，不用 `setMockInitialValues`：失敗結果不會被 cache，所以不會汙染本檔後面的測試；既有的 AC-1 測試仍斷言 `| App version | N/A |`。

**Step 2**：`rtk flutter test test/ui/export_report_sheet_test.dart`。預期新的 4 個測試裡，**第一個斷言失敗**（sheet 還沒接內建，三列都是 `N/A`）；AC-15 的 3 個在 Red 階段就會通過（目前本來就不會讀內建），這是預期中的特性測試。既有 17 個照常通過（AC-1 測試有 android／iOS 兩個 variant）。

**Step 3（Green）**：修改 `lib/src/ui/dashboard/export_report_sheet.dart`，共 3 處：

1. import：在 `import '../../observers/inspector_route_names.dart';` 之後加：
   ```dart
   import '../../sources/default_diagnostic_info_source.dart';
   ```
2. 在 `bool _busy = false;` 之後、`Future<void> _export() async {` 之前加：
   ```dart

     /// The built-in source's result, read once when the sheet opens so sharing
     /// never waits on a plugin (an unmocked one never answers in a widget test).
     /// It stays `null` whenever the host has a source, which is what keeps
     /// `info ?? _builtIn` below from ever mixing the two.
     DiagnosticInfo? _builtIn;

     @override
     void initState() {
       super.initState();
       if (widget.inspector.diagnosticInfoSource == null) _readBuiltIn();
     }

     Future<void> _readBuiltIn() async {
       _builtIn = await const DefaultDiagnosticInfoSource().collect();
     }
   ```
3. `buildDiagnosticReport(` 呼叫中把 `info: info,` 改成：
   ```dart
           info: info ?? _builtIn,
   ```

說明：
- 既有的 `try { info = await inspector.diagnosticInfoSource?.collect(); } catch (_) { info = null; }` **不動**，宿主路徑與之前完全相同（AC-15）。
- `_readBuiltIn` 不檢查 `mounted`：它只寫入欄位、不呼叫 `setState`，sheet 已關閉時寫入也沒有影響。`collect()` 保證不拋錯（T10），所以不 await 的 future 不會產生未處理的例外。
- `diagnosticInfoSource` 是 `final`，在 `initState` 判斷和在 `_export` 判斷結果一定相同。

**Step 4**：`dart format lib/src/ui/dashboard/export_report_sheet.dart test/ui/export_report_sheet_test.dart`

**Step 5**：`rtk flutter test test/ui/export_report_sheet_test.dart test/core/flutter_inspector_test.dart test/sources/default_diagnostic_info_source_test.dart`。預期 **57 個通過、1 個 skipped**（dry-run 數字）。

**Step 6**：`rtk flutter test`（全套）。預期 **1033 個通過、1 個 skipped**（既有 1022 + T10 的 7 個 + T11 的 4 個）。

**Step 7**：`rtk flutter analyze lib/ test/`，預期 7 個 info。

**驗收**：`git diff -- test/ui/export_report_sheet_test.dart` 只有新增行，沒有 `-` 行（標頭除外）；`test/core/flutter_inspector_test.dart` 無 diff。

---

### T12 `[驗證]`：依賴範圍與建置矩陣（OQ-2、AC-19、AC-21）

**目的**：實際驗證第 10 節的結論。依賴 T10、T11。只有 Step 5 的條件分支會寫入 repo。
**執行者**：主進程，或單一 subagent 依序執行（建置很耗時，不要並行，避免共用 Gradle／Xcode 快取時互相干擾）。

**Step 1（上限，預設解析）**：
```bash
rtk flutter pub get
for p in device_info_plus device_info_plus_platform_interface package_info_plus share_plus win32 win32_registry; do printf "%s " $p; awk -v p="  $p:" '$0==p{f=1} f&&/version:/{print $2; f=0}' pubspec.lock; done
```
預期 `device_info_plus` 13.3.0、`device_info_plus_platform_interface` 8.1.0、`package_info_plus` 10.2.2（或執行當下 13.x／8.x／10.x 的最新版）、`win32` 6.x、`win32_registry` 3.x。T11 Step 6／7 的全套測試與 analyze 就是上限的驗證結果，不必重跑。用 `awk` 而不用 `grep`：hook 會把 `grep` 改寫成 `rtk grep`，輸出會被壓成摘要。

**Step 2（下限，在拋棄式副本進行）**：工作區的 `pubspec.yaml`／`pubspec.lock` 全程不動，因此沒有還原步驟。
```bash
C=<scratchpad>/lower-bound
rsync -a --exclude .git --exclude build --exclude .dart_tool --exclude example/build --exclude example/.dart_tool <worktree 絕對路徑>/ "$C"/
```
在副本的 `"$C"/pubspec.yaml` 中，於 `dev_dependencies:` 之前加入：
```yaml
dependency_overrides:
  device_info_plus: 13.0.0
  device_info_plus_platform_interface: 8.0.0
  package_info_plus: 10.0.0

```
接著：
```bash
cd "$C"
rtk flutter pub get                       # lock 應顯示 13.0.0 / 8.0.0 / 10.0.0（用 Step 1 的 awk 指令確認）
rtk flutter analyze lib/ test/            # 預期 7 個 info
rtk flutter test test/sources/default_diagnostic_info_source_test.dart test/ui/export_report_sheet_test.dart test/core/flutter_inspector_test.dart
                                          # 預期 57 個通過、1 個 skipped
```
13.0.0／8.0.0／10.0.0 要求 Flutter ≥3.41、Dart ≥3.11，本機 3.47.1 符合。`device_info_plus_platform_interface` 也一起釘到 8.0.0，順便驗證 dev_dependency 的下限。

**Step 3（清理）**：`rm -rf "$C"`。回到工作區確認 `git diff -- pubspec.yaml` 仍只有 T10 的 +3 行、沒有 `dependency_overrides`，而且 `pubspec.lock` 仍是 Step 1 的版本。

**Step 4（web／WASM，用 probe app）**：`example/` 在 web 上本來就編不過（`objectbox` 的 `dart:ffi`，與本功能無關，見第 10 節第 6 點），所以改在 scratchpad 建一個最小 app：
```bash
P=<scratchpad>/probe
flutter create --platforms web --project-name probe "$P"
```
用 Write 工具把 `$P/lib/main.dart` 改成：
```dart
import 'package:flutter/material.dart';
import 'package:flutter_inspector_kit/flutter_inspector_kit.dart';

final navigatorKey = GlobalKey<NavigatorState>();
final inspector = FlutterInspector(navigatorKey: navigatorKey);

void main() => runApp(
  MaterialApp(navigatorKey: navigatorKey, home: const SizedBox()),
);
```
並在 `$P/pubspec.yaml` 的 `dependencies:` 加入 `flutter_inspector_kit: {path: <worktree 絕對路徑>}`，然後：
```bash
cd "$P" && rtk flutter pub get
flutter build web --wasm   # 預期 ✓ Built build/web
flutter build web          # 預期 ✓ Built；Wasm dry run 只回報既有的 share_text_web.dart:15
```
`FlutterInspector` 經 `dashboard_modal.dart` 間接 import `export_report_sheet.dart`，所以 `DefaultDiagnosticInfoSource` 與兩個 plugin 都在編譯範圍內。完成後刪除 `$P`。

**Step 5（example 原生建置與解析，AC-21）**：
```bash
cd example && rtk flutter pub get           # 預期解析成功
flutter build apk --debug
flutter build ios --simulator --debug
flutter build macos --debug
```
- dry-run 結果：apk 與 iOS simulator 都在**不改 example 任何設定**的情況下成功（apk 只有 Flutter 對 Gradle 8.14／AGP 8.11.1／Kotlin 2.2.20 的既有「即將停止支援」警告）。macOS 未在 dry-run 中建置。
- **建置會順手改動已納入版控的檔案**：iOS 建置後 `example/ios/Podfile`（註解 `13.0` → `15.0`）、`Runner.xcodeproj/project.pbxproj`（+22）與 `Runner.xcscheme`（+18，Swift Package Manager integration）出現差異。dry-run 在 `512d94b`（本功能之前）重建，產生完全相同的 +41／-1，證實這是 Flutter 工具既有的行為，與新依賴無關。建置完成後以 `git checkout -- example/ios example/macos` 還原，**不要納入本功能的 commit**。判斷原則：只有「之前建置不需要、新依賴才需要」的改動才保留；`ObjectBox` 那次的部署目標調整是必要改動，不屬於這種情況。
- 任一目標失敗時，先判斷是不是既有問題：用 `git worktree add <scratchpad>/base 512d94b` 在同一目標重建一次（**不要用 `git stash`**），完成後 `git worktree remove`。
- 只有「本功能之前能建、之後不能建」而且錯誤指向 AGP／Kotlin／部署目標時，才做最小修正並記錄。已知的候選是把 `example/android/settings.gradle.kts` 的 `id("com.android.application") version "8.11.1"` 改成 `"8.12.1"`（plugin README 寫 AGP ≥8.12.1；Gradle wrapper 8.14 已滿足 AGP 8.12 要求的 ≥8.13，見 `device_info_plus` 12.0.0 CHANGELOG）。iOS 15.6／macOS 11.0 已高於 plugin 要求，預期不用改。
- Windows／Linux 無法在 macOS 主機上建置，不在矩陣內。它們的分支（`OS` 有值、`Device` 為 `N/A`）由 T10 的 platform 替身測試覆蓋；實機未驗證，列入第 16 節風險。

**Step 6（手動，AC-13／AC-14 實機；macOS 選做）**：`cd example && flutter run`，分別在 Android 模擬器與 iOS 模擬器（或實機）上開啟 dashboard → Export → Share，檢查 header 三列格式：`<version>+<build>`、`<manufacturer> <model>` 或 `iPhoneNN,N`、`Android <release> (SDK <n>)` 或 `iOS <ver>`。iOS 模擬器的機型代號來自 `SIMULATOR_MODEL_IDENTIFIER`。本機是 macOS，可再用 `flutter run -d macos` 確認 `Device` 是 `MacNN,N` 這類代號、`OS` 是 `macOS <major>.<minor>.<patch>`。

**驗收**：Step 1–5 的結果記錄在 PR 描述（T20）；`git status --short` 除了 T10／T11 的檔案與 Step 5 的條件式修改外沒有其他變更（特別確認 `example/ios`、`example/macos` 已還原）；probe、下限副本與暫時 worktree 都已刪除。

---

### T13 `[微任務]`：公開 dartdoc 同步（AC-20）

**寫入**：`lib/src/models/diagnostic_info.dart`、`lib/src/core/flutter_inspector.dart`。只改 `///`，沒有簽章變更。

1. `lib/src/models/diagnostic_info.dart`（`DiagnosticInfoSource` 的 dartdoc）。把：
   ```dart
   /// Supplies device and app metadata for diagnostic reports.
   ///
   /// This package has zero dependency on `device_info_plus` / `package_info_plus`
   /// (and never touches `dart:io`, keeping the package WASM-compatible). Hosts
   /// that want a populated report header implement this and pass it to
   /// `FlutterInspector(diagnosticInfoSource: ...)`; without one, the
   /// `App version` / `Device` / `OS` rows degrade to `N/A`.
   ```
   改成：
   ```dart
   /// Supplies device and app metadata for diagnostic reports.
   ///
   /// Optional: without one, the report reads these rows itself through
   /// `package_info_plus` / `device_info_plus`. Pass one to
   /// `FlutterInspector(diagnosticInfoSource: ...)` to replace that reader as a
   /// whole: `null` fields print `N/A` instead of falling back to the built-in
   /// values, a throwing `collect()` prints `N/A` for all three rows, and
   /// returning `const DiagnosticInfo()` turns the built-in reads off.
   ```
2. `lib/src/core/flutter_inspector.dart`（`diagnosticInfoSource` 欄位的 dartdoc）。把：
   ```dart
     /// Defaults to `null`, in which case the `App version` / `Device` / `OS`
     /// header rows degrade to `N/A`. This package depends on no device-info
     /// plugin, and imports `dart:io` only behind conditional exports, so web
     /// builds stay free of it; hosts that want a populated header implement
     /// [DiagnosticInfoSource] themselves.
   ```
   改成：
   ```dart
     /// Defaults to `null`, in which case the report reads `App version` /
     /// `Device` / `OS` itself through `package_info_plus` / `device_info_plus`
     /// (web fills only `App version`; Windows and Linux leave `Device` empty),
     /// and a read that fails prints `N/A`. A source passed here replaces that
     /// reader as a whole; see [DiagnosticInfoSource].
   ```

**驗收**：`rtk flutter analyze lib/ test/`（7 個 info）；`rtk proxy grep -rnE 'zero dependency on|depends on no device-info' lib/; echo "exit=$?"` 預期 `exit=1`。

---

### T14 `[非微任務]`：`README.md` header 段落改寫（AC-20）

**寫入**：`README.md` 的 `#### Populating the device / app header (optional)` 段落（目前第 1332–1395 行）。標題文字不改，避免破壞錨點連結。依賴 T12 的結論。

1. 把開頭這段：
   ```markdown
   This package depends on **no** device-info plugin (and imports `dart:io` only behind conditional exports, so it
   stays WASM-compatible). Without a source, `App version` / `Device` / `OS` degrade to
   `N/A` and the report is still produced in full.
   ```
   改成：
   ```markdown
   With no `diagnosticInfoSource` (omitted or `null`), the `App version` / `Device` / `OS` rows
   fill themselves: the report reads them through `package_info_plus` and `device_info_plus`,
   which this package depends on. On Android and iOS:

   | Row | Android | iOS |
   | --- | --- | --- |
   | `App version` | `2.3.1+45`: `version+buildNumber`, or the bare version without a build number | Same |
   | `Device` | `Google Pixel 7`: manufacturer and model | `iPhone15,2`: the raw `utsname.machine` identifier, not a marketing name |
   | `OS` | `Android 14 (SDK 34)` | `iOS 17.4`: the system's own name, so iPads read `iPadOS 17.4` |

   Desktop fills `App version` the same way. `OS` is filled wherever it can be read, while `Device`
   is filled only where the platform reports a hardware model that does not identify a person:

   | Row | macOS | Windows | Linux |
   | --- | --- | --- | --- |
   | `Device` | `Mac14,2`: the raw model identifier | `N/A`: only the computer and user names are available | `N/A`: no hardware model |
   | `OS` | `macOS 14.4.1` | `Windows 10.0.22631`: the version numbers `ver` prints, since the product name still says "Windows 10" on Windows 11 | `Ubuntu 24.04.1 LTS`: `PRETTY_NAME` from `/etc/os-release` |

   On web, `App version` is filled where the platform reports it, while `Device` / `OS` stay `N/A`:
   the browser's host OS is not the app's (see `Platform` below). A read that fails turns only its
   own rows into `N/A`, and the report is always produced. The values are read when the export
   sheet opens, so sharing never waits on a plugin.

   Two consequences of these dependencies:

   - **Version ranges**: `device_info_plus: ^13.0.0` and `package_info_plus: ^10.0.0`. These are the
     only majors built on `win32` 6, which `share_plus` 13 (already a dependency) also requires, so
     an app that resolves this package today and uses either plugin is already on them.
   - **Release builds carry them**: Flutter registers plugins from `pubspec`, so their native code
     ships even if you enable the inspector only in debug. Their platform minimums (iOS 13,
     macOS 10.15, Android Gradle Plugin 8.12.1, Kotlin 2.2.0) match those of `share_plus` 13.

   The package itself still imports `dart:io` only behind conditional exports, and builds for web
   and WASM.
   ```
   > 最後一句的 WASM 敘述以 T12 Step 4 的結果為準。若 `--wasm` 建置失敗，改寫成實際的限制，不要保留未經驗證的說法。
2. 環境四列的段落與表格（`Every report, with or without a source, also carries four Flutter-side environment` 到表格結束）**不動**。
3. 把 `To fill in those three rows, add ...` 到 `Then pass it in:` 之後那個 code block 結束（`diagnosticInfoSource: AppDiagnosticInfoSource(),` / `);` / 結尾 fence），整段換成：
   ````markdown
   To supply your own values instead, pass a `DiagnosticInfoSource`. It replaces the built-in reader
   **as a whole**: fields you leave `null` print `N/A` rather than falling back to the built-in
   values, and a source that throws prints `N/A` for all three rows. Returning an empty
   `DiagnosticInfo` is how you turn the built-in reads off:

   ```dart
   class NoDiagnosticInfo implements DiagnosticInfoSource {
     @override
     Future<DiagnosticInfo> collect() async => const DiagnosticInfo();
   }

   final inspector = FlutterInspector(
     navigatorKey: navigatorKey,
     diagnosticInfoSource: NoDiagnosticInfo(),
   );
   ```
   ````

舊食譜被刪除的理由：它要宿主自己加這兩個依賴，而且用了 `dart:io`（web 無法編譯），現在已經是內建行為；README 只保留「覆寫／停用」的用途（AC-20）。

**驗收**：`sed -n 1330,1402p README.md` 目視確認；`rtk proxy grep -nE 'depends on \*\*no\*\* device-info|import .dart:io. show Platform' README.md; echo "exit=$?"` 預期 `exit=1`。

---

### T15 `[非微任務]`：`README.zh-TW.md` 同步（AC-20）

**寫入**：`README.zh-TW.md` 的 `#### 填入裝置／App 標頭（可選）` 段落（目前第 1164–1223 行）。結構與 T14 一一對應，可與 T14 並行。

1. 把開頭那段（`本套件**不**依賴任何 device-info plugin…報告仍完整產出。`）改成：
   ```markdown
   沒有傳 `diagnosticInfoSource`（省略或傳 `null`）時，`App version`／`Device`／`OS` 三列會自動填入：報告透過本套件依賴的 `package_info_plus` 與 `device_info_plus` 讀取。Android 與 iOS 上：

   | 列 | Android | iOS |
   | --- | --- | --- |
   | `App version` | `2.3.1+45`：`version+buildNumber`，沒有 build number 時只顯示 version | 同左 |
   | `Device` | `Google Pixel 7`：製造商與型號 | `iPhone15,2`：`utsname.machine` 原始代號，不轉成商品名 |
   | `OS` | `Android 14 (SDK 34)` | `iOS 17.4`：採系統回報的名稱，iPad 上會是 `iPadOS 17.4` |

   桌面同樣會填入 `App version`。`OS` 讀得到就填；`Device` 只在平台回報的硬體型號不會識別出個人時才填：

   | 列 | macOS | Windows | Linux |
   | --- | --- | --- | --- |
   | `Device` | `Mac14,2`：原始機型代號 | `N/A`：只拿得到電腦名稱與使用者名稱 | `N/A`：沒有硬體型號 |
   | `OS` | `macOS 14.4.1` | `Windows 10.0.22631`：與 `ver` 指令相同的版本號，因為 Windows 11 的產品名稱仍寫著「Windows 10」 | `Ubuntu 24.04.1 LTS`：`/etc/os-release` 的 `PRETTY_NAME` |

   web 上，平台有提供時會填入 `App version`，`Device`／`OS` 則維持 `N/A`：瀏覽器所在的 OS 不等於 App 的 OS（見下方的 `Platform` 列）。任一讀取失敗只會讓它負責的列變成 `N/A`，報告一定會產出。這些值在匯出 sheet 開啟時就讀取，分享時不必等待 plugin。

   新增這兩個依賴帶來兩個影響：

   - **版本範圍**：`device_info_plus: ^13.0.0`、`package_info_plus: ^10.0.0`。只有這兩個 major 使用 `win32` 6，而既有依賴 `share_plus` 13 也要求 `win32` 6，所以今天能解析本套件、又用了其中任一 plugin 的 App，本來就已經在這兩個 major 上。
   - **release build 會帶上它們**：Flutter 依 `pubspec` 註冊 plugin，即使只在 debug 啟用 inspector，release 產物也會包含它們的原生程式碼。它們的平台下限（iOS 13、macOS 10.15、Android Gradle Plugin 8.12.1、Kotlin 2.2.0）與 `share_plus` 13 相同。

   本套件本身仍只在條件匯出後方 import `dart:io`，可建置到 web 與 WASM。
   ```
2. 環境四列段落與表格**不動**。
3. 把 `要填入這三列，把 ...` 到 `接著把它傳入：` 之後那個 code block 結束，整段換成：
   ````markdown
   若要自行提供這些值，傳入一個 `DiagnosticInfoSource`。它會**整體取代**內建讀取：留成 `null` 的欄位顯示 `N/A`，不會拿內建值補上；source 拋錯時三列都是 `N/A`。回傳空的 `DiagnosticInfo` 就是關閉內建讀取的方式：

   ```dart
   class NoDiagnosticInfo implements DiagnosticInfoSource {
     @override
     Future<DiagnosticInfo> collect() async => const DiagnosticInfo();
   }

   final inspector = FlutterInspector(
     navigatorKey: navigatorKey,
     diagnosticInfoSource: NoDiagnosticInfo(),
   );
   ```
   ````

**驗收**：`sed -n 1162,1220p README.zh-TW.md` 目視確認，並與 T14 逐段比對語意一致；`rtk proxy grep -nE '本套件\*\*不\*\*依賴任何 device-info|import .dart:io. show Platform' README.zh-TW.md; echo "exit=$?"` 預期 `exit=1`。

---

### T16 `[微任務]`：`docs/architecture/data-flow.md`（AC-20）

**寫入**：§6「診斷報告導出與分享流程」。

1. 流程圖：把
   ```text
     [ExportReportSheet] ── (選取 Include/Time/Errors-only)
   ```
   改成：
   ```text
     [ExportReportSheet] ── (選取 Include/Time/Errors-only)
            │  └─► initState：未注入 source 時預讀內建 DefaultDiagnosticInfoSource → _builtIn（不阻塞匯出）
   ```
   並把
   ```text
            │  ├─► 異步呼叫 DiagnosticInfoSource.collect()
            │  └─► 出錯時 null-fallback 為 null (不影響導出)
   ```
   改成：
   ```text
            │  ├─► 有宿主 source：await collect()，出錯 → null (不退回內建，不影響導出)
            │  └─► 無宿主 source：取開啟時預讀的 _builtIn (尚未讀完 → null)
   ```
2. 編號清單第 2 點（`2. **異步元數據收集**：…`）整句改成：
   ```markdown
   2. **元數據收集**：宿主有注入 `DiagnosticInfoSource` 時，`await` 其 `collect()`，以 `try-catch` 保護；異常時設為 `null`，降級為 `N/A`，絕不中斷報告導出，也不退回內建。未注入（省略或 `null`）時，使用 sheet 在 `initState` 預讀的內建 `DefaultDiagnosticInfoSource` 結果（`package_info_plus` 讀 App version；`device_info_plus` 讀 Device／OS：Android／iOS／macOS 兩列都填，Windows／Linux 只填 OS，web 不讀；兩組讀取並行、各自失敗、各自降級）。匯出不等待預讀；若尚未完成，三列為 `N/A`。
   ```

**驗收**：`sed -n 259,312p docs/architecture/data-flow.md` 目視確認，編號仍為 1–6。

---

### T17 `[微任務]`：`docs/architecture/overview.md`（AC-20）

**寫入**：第 57 行 `DiagnosticInfoSource` 項目，整行改成：
```markdown
- **`DiagnosticInfoSource`**：Host 提供裝置與 App 元數據的抽象資料源介面，經由建構子注入 `FlutterInspector`。未注入時由內建的 `DefaultDiagnosticInfoSource`（`lib/src/sources/`，不從 barrel 匯出）經 `package_info_plus`／`device_info_plus` 讀取；有注入時整體取代內建，不逐欄合併。
```

**驗收**：目視確認。

---

### T18 `[微任務]`：`docs/architecture/file-reference.md`（AC-20）

**寫入**：
1. §3 表格中 `operation_log_source.dart` 那一列（第 53 行）之後加：
   ```markdown
   | [`lib/src/sources/default_diagnostic_info_source.dart`](../../lib/src/sources/default_diagnostic_info_source.dart) | `DefaultDiagnosticInfoSource` | **[新增]** 宿主未注入 `DiagnosticInfoSource` 時的內建來源：`package_info_plus` 讀 App version、`device_info_plus` 讀 Device／OS（Android／iOS／macOS 填 Device 與 OS，Windows／Linux 只填 OS，web 兩列皆 `N/A`）。兩組讀取各自失敗、各自降級為 `N/A`；由 `ExportReportSheet` 在開啟時預讀。內部型別，不從 barrel 匯出。 |
   ```
2. 第 36 行 `diagnostic_info.dart` 那一列的說明欄末尾，在 `會安全降級為 \`N/A\`。` 之後補一句：`未注入 source 時改由內建 \`DefaultDiagnosticInfoSource\` 提供。`

**驗收**：目視確認表格欄數為 3、連結路徑正確。

---

### T19 `[微任務]`：brainstorm 例外加註（AC-20）

**寫入**：`docs/brainstorm/2026-11-18-features-brainstorm.md`，原文一字不刪，只新增兩行。
1. 第 892 行（`  - **零新相依**：套件不引入 \`shared_preferences\`…完全一致。`）之後加：
   ```markdown
    > **2026-12-03 例外**：`DiagnosticInfoSource` 已不再是零相依的例子：套件改為直接依賴 `device_info_plus`／`package_info_plus`，在宿主未注入時提供內建預設 source。理由與取捨見 `docs/features/2026-11-29-platform-environment-snapshot.md` §10.6；`DatabaseBrowserSource`、`KeyValueBrowserSource`、`WebViewBridgeAdapter` 等其他注入介面仍維持零相依。
   ```
2. 第 2168 行（`  > 不引入原生 \`device_info_plus\`，而是直接榨乾…`）之後加：
   ```markdown
     > **2026-12-03 增補**：上述「不引入原生 `device_info_plus`」只適用於 §P38 的四列環境列；`App version`／`Device`／`OS` 三列後來改由內建預設 source 經 `device_info_plus`／`package_info_plus` 讀取，見規格 §10。
   ```

**驗收**：`git diff --stat -- docs/brainstorm/` 為 `2 insertions(+)`、0 deletions。

---

### T20 `[外部同步，需使用者授權]`：PR #268 與 Issue #267（AC-22）

**寫入**：無 repo 檔案。會寫到 GitHub，屬於範圍外的外部操作（全域規則「嚴禁擅自擴大執行範圍」），**主進程必須先取得使用者同意才能執行**。

1. 在 scratchpad 寫好新的 PR body（Write 工具）：保留現有內容，追加「## 增補：內建預設 DiagnosticInfoSource（§10）」一節，內容包含：兩個新依賴與版本範圍（以及 dev-only 的 `device_info_plus_platform_interface`）、各平台三列的取值規則（第 9 節 OQ-4，含桌面）、`win32` 6 的相容性論證（第 10 節第 1 點）、8.1 的測試發現與 8.2 的預讀設計、10.6 的取捨、T12 的驗證矩陣結果。另外把舊的「不需要任何原生 plugin」敘述改成只適用於四列環境列。
2. 新 PR title：`feat: fill the diagnostic report header with a platform snapshot and built-in device/app info`
3. Issue：在 body 末尾追加「## 增補（2026-12-03）」一節，並在「排除範圍」第一點旁加上「〔已由增補取代〕」，原文不刪。
4. 指令：
   ```bash
   gh pr edit 268 --title "<上面的 title>" --body-file <scratchpad>/pr-268-body.md
   gh issue edit 267 --body-file <scratchpad>/issue-267-body.md
   ```
   之後刪除 scratchpad 檔案。不要用、也不要修改 repo 根目錄那個舊的 `pr-body.md`（它屬於 #148）。

**驗收**：`gh pr view 268 --json title,body` 與 `gh issue view 267 --json body` 都包含增補內容。

---

### T21 總驗收（主進程，無寫入）

```bash
# AC-10 / AC-17
rtk flutter test                         # 預期 1033 個通過、1 個 skipped
rtk flutter analyze lib/ test/           # 預期剛好 7 個既有 info
rtk flutter test --platform chrome --plain-name 'web never asks device_info' test/sources/default_diagnostic_info_source_test.dart   # 預期 1 個通過

# AC-19：dependencies 只新增兩個（另有一個 dev-only）、environment 不動、本功能的 lib 檔案沒有 dart:io
git diff main -- pubspec.yaml            # 預期只有 3 行 +：dependencies 的 device_info_plus: ^13.0.0、package_info_plus: ^10.0.0，dev_dependencies 的 device_info_plus_platform_interface: ^8.0.0；沒有 dependency_overrides（T12 的下限驗證只在副本進行）
rtk proxy grep -nE "^import ['\"]dart:io" lib/src/sources/default_diagnostic_info_source.dart lib/src/ui/dashboard/export_report_sheet.dart; echo "exit=$?"   # 1

# OQ-1：內建型別不匯出；既有硬約束仍成立
rtk proxy grep -n default_diagnostic_info_source lib/flutter_inspector_kit.dart; echo "exit=$?"   # 1
rtk proxy grep -rnE 'views\)?\.first([^O]|$)' lib/; echo "exit=$?"                                # 1

# AC-17：既有測試一行未改
git diff --stat 512d94b -- test/core/ test/utils/                       # 預期無輸出
git diff 512d94b -- test/ui/export_report_sheet_test.dart | grep -c '^-[^-]'   # 預期 0（只有新增）

# 範圍檢查（相對於 512d94b；若各任務尚未 commit，新檔不會出現在 diff 中，改用 git status --short 比對）
git diff --name-status 512d94b -- . ':!docs/features' ':!docs/plans'
```

範圍檢查的預期清單（`example/android/settings.gradle.kts` 只有在 T12 Step 5 的條件成立時才會出現）：

```text
M  README.md
M  README.zh-TW.md
M  docs/architecture/data-flow.md
M  docs/architecture/file-reference.md
M  docs/architecture/overview.md
M  docs/brainstorm/2026-11-18-features-brainstorm.md
M  lib/src/core/flutter_inspector.dart
M  lib/src/models/diagnostic_info.dart
A  lib/src/sources/default_diagnostic_info_source.dart
M  lib/src/ui/dashboard/export_report_sheet.dart
M  pubspec.yaml
A  test/mock/mock_plugins.dart
A  test/sources/default_diagnostic_info_source_test.dart
M  test/ui/export_report_sheet_test.dart
```

---

## 14. 驗收條件對照（§10）

| AC | 覆蓋 |
|:---|:---|
| AC-13 | T10 `Android: manufacturer + model...`；T11 `without a host source the built-in fills...`；T12 Step 6 手動 |
| AC-14 | T10 `iOS: raw machine identifier...`；T12 Step 6 手動 |
| AC-15 | T11 三個 `... wins outright: no built-in read, no merge`（宿主有值、拋錯、空值停用；channel 零呼叫）；既有 `_FakeSource`／`_BrokenSource` 測試不修改即通過 |
| AC-16 | T10 `a failed device read...`、`a partial app version never dangles a "+"`；T11 第一個測試（App 失敗只影響 `App version`、環境列照常） |
| AC-17 | T11 Step 5／6：既有測試零修改全過；成立方式見 8.2 |
| AC-18 | T10 的 macOS、Windows、Linux 各一個測試，與 web 測試（`--platform chrome`）；T12 Step 4 web 建置；T12 Step 6 macOS 手動（選做） |
| AC-19 | T21 的 `pubspec` diff 與 `dart:io` grep；T12 Step 1–3 上下限（下限在拋棄式副本）；第 10 節的 SDK 下限論證；第 10 節第 7 點（dev-only 依賴不在 AC-19 約束的 `dependencies` 內） |
| AC-20 | T13–T19 |
| AC-21 | T12 Step 5、6 |
| AC-22 | T20 |
| AC-10 | T21 |

---

## 15. 執行方式

T14 與 T15 是兩個彼此獨立的非微任務，**🟢 可並行**。

| 方式 | 作法 | 評估 |
|:---|:---|:---|
| **Subagent-driven（建議）** | T10 → T11 依序派給實作 subagent，各自通過 verifier 驗收。T12 由主進程（或單一 subagent）依序執行建置。T14、T15 同時派給兩個 subagent。T13、T16–T19 是微任務，由主進程原地修改。T20 取得使用者同意後由主進程執行，T21 由主進程執行 | 主幹相依鏈短而直；只有兩份 README 值得並行 |
| Parallel session | Session A：T10 → T11 → T12。Session B：T13、T16–T19，之後在 T12 完成時做 T14、T15。寫入路徑不重疊（第 12 節） | 可行，但 B 的工作量小，而且 T14／T15 仍要等 T12 的結論，省下的時間有限 |

---

## 16. 風險與未做

- **與規格的偏離（請 plan-verifier 留意，皆為有意）**：
  1. 規格 10.6-5／AC-16 括號「未 mock 會拋 `MissingPluginException`」不成立（8.1）。實作改成開啟 sheet 時預讀（8.2）；AC-17 仍成立，但成立的原因不同。規格 10.6-5 已補上更正。
  2. AC-14 的 `OS` 用 `systemName`：iPhone 輸出 `iOS 17.4`，與 AC 範例相同；iPad 輸出 `iPadOS 17.4`（OQ-4）。
  3. 規格 10.2「`share_plus` 要求 Flutter ≥3.41／Dart ≥3.11」只對 13.0.0 成立；有效下限其實是 3.38.1／3.10（第 10 節第 2 點），本功能不改變它。
  4. 規格 10.6-4 擔心的原生下限：與既有 `share_plus` 13 相同，不是新增的下限。 〔已由第 17 節更正：`device_info_plus` 另需 Xcode ≥ 26.1.1〕
  5. AC-19／AC-21 的 web 建置不用 `example/`（`objectbox` 既有問題），改用 probe app。
  6. `dev_dependencies` 多了 `device_info_plus_platform_interface`（2026-12-04 修訂）：AC-19 約束的是 `dependencies`，執行期仍只多兩個依賴，宿主不會拿到這個 dev 依賴；理由見第 10 節第 7 點、第 11.1 節。
- **搶按風險**：預讀完成前就分享，三列會是 `N/A`（8.2）。實務上不會發生，因此不處理。
- **宿主的 widget test 可能卡住**：沒有配置 source 的宿主，在 widget test 裡開啟匯出 sheet 時，內建預讀會送出兩個 channel 訊息，而在 FakeAsync 下它們永遠不會回應（8.1）。宿主測試若等待所有 platform 訊息完成（例如 `await tester.binding.defaultBinaryMessenger.platformMessagesFinished`），可能因此卡住。本 repo 沒有這種寫法；宿主遇到時，mock 這兩個 channel 或傳入自己的 source 即可解除。README 不特別寫，等真的有人回報再補。
- **桌面實機未驗證**：Windows／Linux 分支只有 T10 的替身測試覆蓋（本機是 macOS，建置不了這兩個平台）；macOS 分支有 channel 測試，T12 Step 6 可選做手動確認。Linux 若連 `/usr/lib/os-release` 都沒有，`OS` 會是 plugin 預設的 `Linux`，不會誤導。
- **pub.dev `is:wasm-ready` tag**：本套件 3.1.0 有這個 tag；新增依賴後由 pana 重新判定，結果要發版後才知道。實際的 `--wasm` 建置已經通過，若要在發版前確認，可跑 `dart pub global run pana`。 〔已由第 17 節更正：發版前以本機 pana 確認，條件匯出後維持 `is:wasm-ready`〕
- **未來的版本衝突**：plugin 出新 major（14.x／11.x）而宿主先升級時會解析失敗，需要跟進放寬範圍。這是規格 10.6-1 已接受的取捨。
- **下次發版（不在本次範圍）**：CHANGELOG 要寫明新增的兩個依賴與版本範圍，以及 `diagnosticInfoSource: null` 的語意從「三列 `N/A`」變成「使用內建」；並列出它們帶進來的間接依賴：宿主的 lock 會新增 `device_info_plus_platform_interface`、`package_info_plus_platform_interface` 與 `win32_registry` 3.x，`package_info_plus` 10.x 另對既有的 `http` 加上 `^1.6.0` 下限（第 10 節第 8 點，以 dry-run 比對的 lock 為準）。dev-only 的那一行不影響宿主，不必寫。版號依 CLAUDE.md §4 四處同步。CHANGELOG 第 212 行屬於舊版本的發布紀錄（「stays free of any device-info plugin」），保留原文不改。
- **未做**：iOS 機型代號與 macOS `model` 轉商品名、Windows／Linux 的 `Device`（`device_info_plus` 沒有不含個人資料的硬體型號，要靠其他套件或平台 API 才拿得到）、來源標示（OQ-6）、example 的覆寫示範（OQ-7）、Windows／Linux 建置驗證（macOS 主機無法建置）。

## 17. STAGE 3 退回修正（2026-12-05）

審查裁決 `FAIL`，程式行為正確，但兩項相容性揭露不實。修正如下：

- **I-2 WASM 判定**：`device_info_plus.dart` 無條件 import `dart:io`，`package_info_plus` 也經 `_linux.dart` 帶入；兩者經 barrel → `flutter_inspector.dart` → `dashboard_modal.dart` → `export_report_sheet.dart` 進入 import 圖，pana 會拿掉 `is:wasm-ready`、Platform support 20 → 10（0.2.1 曾修好同一件事）。**使用者裁決**：改用條件匯出保住標籤。
  - `default_diagnostic_info_source.dart` 改為只做 `export '…_io.dart' if (dart.library.js_interop) '…_web.dart'`，比照 `share_text`；兩側簽章一致（不變式 4）。
  - `_io` 承接原實作，移除已成死碼的 `kIsWeb` 守門；`_web` 回傳 `const DiagnosticInfo()`，不 import 任何 plugin。
  - **推翻 OQ-4／AC-18 中「web 填 App version」的裁決**：web 上三列皆 `N/A`。
  - 以本機 pana 對照修正前後分數驗證。
- **I-1 Xcode 下限**：`device_info_plus` 13.x 要求 Xcode ≥ 26.1.1（iOS 26.1 SDK 的 `isiOSAppOnVision`），`^13.0.0` 內每個版本皆然，無法以版本範圍避開。第 10 節表格與第 16 節「原生下限不變」的敘述**更正**為「除 Xcode 外與 `share_plus` 13 相同」；README 與 PR 描述同步揭露。
- **M-1**：`FlutterInspector.diagnosticInfoSource` dartdoc 的「Windows and Linux leave `Device` empty」改為 `N/A`。
- **m-1（重新審查）**：web 測試已改名，第 T10 Step 8 與 T21 的 chrome 指令改用 `--plain-name 'device_info is never asked'`（舊片語 `web never asks device_info` 已不存在，會變成 No tests ran）。
