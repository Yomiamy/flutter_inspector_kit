# 實作計畫：診斷報告 Header 自動帶入純 Dart 平台環境快照（§P38）

- **日期**：2026-11-29 ｜ **Effort**：Low ｜ **總任務數：9**（T1 → T2 → T3 有編譯相依；T4–T8 為文件微任務；T9 為總驗收）
- **規格**：[`docs/features/2026-11-29-platform-environment-snapshot.md`](../features/2026-11-29-platform-environment-snapshot.md)（AC-1～AC-12，Q1 已採納 ` (web)` 後綴）
- **基準**：`main` @ `562f213`。本計畫的程式碼已在 scratchpad 的 repo 副本完整 dry-run：`flutter analyze lib/ test/` 仍是 7 個既有 info，全套 `flutter test` 1018 個全數通過（既有 1005 個 + 新增 13 個）。初審後的修訂（DPR 格式化、catch 註解、dartdoc）未重跑全套：`_dpr` 已用獨立 Dart 腳本驗證；多出 1 個 DPR 測試，預期總數為 1019。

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
