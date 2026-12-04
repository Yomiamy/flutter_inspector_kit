# 功能規格：診斷報告 Header 自動帶入純 Dart 平台環境快照（§P38）

- **日期**：2026-11-29
- **來源**：`docs/brainstorm/2026-11-18-features-brainstorm.md` §P38（【系統環境】純 Dart 環境與設備元數據自動快照）
- **Effort**：Low ｜ **排查價值**：⭐⭐⭐
- **增補（2026-12-03）**：新增「內建預設 `DiagnosticInfoSource`」，見第 10 節（AC-13 起；Issue #267、PR #268）。前文被推翻的敘述保留原文，旁註〔已由 §10 取代〕並指向新段落，保留決策歷史。

---

## 1. 使用者故事

> 作為收到 flutter_inspector_kit 匯出診斷報告的開發者／QA，
> 當宿主 App **沒有**實作 `DiagnosticInfoSource` 時，
> 我希望報告 header 仍然**自動列出平台、系統語系、螢幕尺寸與 DPR、image cache 水位**，
> 這樣我不必回頭追問回報者「你用什麼平台、什麼語系、什麼螢幕」，就能直接把 Timeline 上的事件放進正確的環境脈絡裡判讀。

### 為什麼需要

- 目前 header 的裝置資訊只來自宿主實作的 `DiagnosticInfoSource`（`lib/src/models/diagnostic_info.dart`）。多數宿主不會為了除錯工具另外接 `device_info_plus`／`package_info_plus`，結果是 `App version`／`Device`／`OS` 三列全是 `N/A`，報告連「這是哪個平台」都說不出來。〔三列 `N/A` 的問題另由 §10 處理〕
- 平台、語系、螢幕、image cache 這四類資訊 Flutter 自己就有（`defaultTargetPlatform`、`PlatformDispatcher`、`imageCache`），不需要任何原生 plugin。它們正好對應排查時最常被問的問題：
  - **平台**：行為差異是否為平台特定（iOS vs Android）。
  - **語系**：日期／數字格式、RTL、翻譯缺漏類問題。
  - **螢幕 / DPR**：版面溢出、斷點、圖片解析度問題。
  - **image cache 水位**：快取逼近上限時的反覆淘汰與重解碼，是圖片閃爍、捲動卡頓、記憶體壓力的常見線索。

---

## 2. 現況（已實查）

- `buildDiagnosticReport`（`lib/src/utils/diagnostic_report.dart`）是純同步函式，header 目前固定 7 列：`Generated`／`Package`／`Redaction`／`Time range`／`App version`／`Device`／`OS`。
- 唯一的正式呼叫端是 `ExportReportSheet._export()`（`lib/src/ui/dashboard/export_report_sheet.dart`）：先 `await` 宿主的 `collect()`（以 try-catch 隔離，失敗降級為 `null`），再同步呼叫 builder。測試端另有 `test/utils/diagnostic_report_test.dart`、`test/utils/diagnostic_report_bookmark_test.dart`、`test/interceptors/http_client_capture_test.dart` 直接呼叫 builder。
- `buildDiagnosticReport` 不在 barrel（`lib/flutter_inspector_kit.dart`）中匯出，屬內部 API；`DiagnosticInfo`／`DiagnosticInfoSource` 是公開 API。
- `lib/` 中目前**沒有**任何 `defaultTargetPlatform`／`PlatformDispatcher.views`／`imageCache` 的讀取，既有覆蓋為零。
- 既有 header 測試一律以 `contains('| Device | N/A |')` 這類單列斷言驗證，沒有斷言整張表的完整內容或列數。

---

## 3. 範圍邊界

### ✅ 做

1. 在報告 header 既有 7 列**之後**追加 4 列環境資訊，資料只取自 Flutter／`dart:ui` 的純 Dart 來源：
   | 列 | 來源 |
   |---|---|
   | `Platform` | `defaultTargetPlatform` |
   | `System locales` | `PlatformDispatcher.instance.locales`（系統偏好語系，依偏好順序） |
   | `Screen` | 主 view 的 `physicalSize` 與 `devicePixelRatio`，並推得 logical size |
   | `Flutter image cache` | `imageCache.currentSize`／`maximumSize`、`currentSizeBytes`／`maximumSizeBytes` |
2. 環境快照在呼叫端（`ExportReportSheet._export()`）於產生報告當下同步收集，以值的形式傳進 builder。
3. 文件同步：
   - `README.md` 的 「Populating the device / app header (optional)」段落說明：未配置 source 時 `App version`／`Device`／`OS` 仍為 `N/A`，但平台環境四列會自動帶入。〔「仍為 `N/A`」已由 §10 取代：Android／iOS 上三列改由內建預設 source 帶入，README 改寫要求見 AC-20〕
   - `docs/architecture/data-flow.md` 的匯出流程補上「環境快照收集」一步；若新增檔案，同步 `docs/architecture/file-reference.md`。
4. 單元測試與 widget 測試覆蓋第 6 節的驗收條件。

### ❌ 不做

- 原生裝置型號、OS 版本、App 版本的自動偵測（仍由宿主透過 `DiagnosticInfoSource` 提供）。〔已由 §10、AC-13 起取代：宿主未配置時改由套件內建的預設 source 自動偵測；宿主有配置時仍以宿主為準〕
- 修改 `DiagnosticInfo` 模型或 `DiagnosticInfoSource` 介面（含不把環境欄位塞進 `DiagnosticInfo`）。
- 報告以外的任何 UI 顯示（dashboard、ExportReportSheet 介面都不新增元件或文字）。
- 未列出的欄位：build mode、app 解析後的 `Localizations` locale、`textScaler`、`platformBrightness`、safe area／padding、`liveImageCount`／`pendingImageCount`、多 view 逐一列出等。
- Agent Prompt（`lib/src/utils/agent_prompt.dart`）匯出管道。
- 對環境列套用 redaction：這些不是憑證類資料，依 §D5 裁決不擴大遮蔽範圍。
- 版本號與 CHANGELOG：隨下次發版依 CLAUDE.md §4 四處同步處理，本功能不動版號。

---

## 4. 設計方向

主對話的傾向如下，planner 評估後**同意**，並補上兩點：

1. **環境列永遠出現**，與宿主 `DiagnosticInfo` 各自獨立、同時存在，不做「宿主沒給才補」的條件分支。
   - 理由：兩者語意不重疊。宿主提供原生視角（型號、OS 版本、App 版本），環境快照提供 Flutter 視角（平台、語系、螢幕、快取），本來就沒有「誰替誰補」的關係。加條件分支只會讓同一個套件產出兩種長相的報告，屬於可以直接消掉的特殊情況。〔「宿主提供原生視角」已由 §10 修正：宿主未配置時，原生視角改由內建預設 source 提供；「環境列永遠出現、與 `DiagnosticInfo` 各自獨立」的結論不變〕
2. **既有列語意不變（Never break userspace）**：既有 7 列的文字、順序、`N/A` 降級規則都不動；新列只追加在 `OS` 之後。
3. **builder 保持純同步**：環境在呼叫端收集，builder 只負責格式化，所以能用純資料測試各種情境，包含 view 為 `null`。builder 對環境快照的參數比照 `info` 設為可選：沒傳時四列照樣出現，值為 `N/A`，既有呼叫端與測試不必修改。
4. **（planner 補充）快照保留平台原生型別**：快照裡存的是 `TargetPlatform`、`List<Locale>`、可為 null 的 view 尺寸／DPR、image cache 的 `int` 計數，格式化全部集中在 builder。快照是內部型別，不從 barrel 匯出，不擴大公開 API。
5. **（planner 補充）位元組格式重用既有 `formatBytes`**（`lib/src/utils/network_formatters.dart`，builder 已經 import），不另寫一份格式化。

**已否決的做法**：把環境欄位併入公開的 `DiagnosticInfo`。這會改變公開模型的 `==`／`hashCode`／`toString`，也會把「宿主宣告的值」和「套件自動讀到的值」混成同一份資料，收報告的人分不清來源。

---

## 5. 輸出格式

在 flutter_test 預設 view（physical 2400×1800、DPR 3.0）、未配置 source 的情況下，header 預期如下（前 4 列省略；`Flutter image cache` 數值僅為示意）：〔註：此範例在無原生 plugin 的 flutter_test 環境仍成立；Android／iOS 實機上 `App version`／`Device`／`OS` 三列的預期值已由 §10、AC-13／AC-14 取代〕

```
| App version | N/A |
| Device | N/A |
| OS | N/A |
| Platform | android |
| System locales | en-US |
| Screen | 800×600 logical @3.0x (2400×1800 px) |
| Flutter image cache | 12/1000 images, 3.4 MB/100.0 MB |
```

- `Platform`：直接輸出 `TargetPlatform.name`（`android`、`iOS`、`macOS`、`linux`、`windows`、`fuchsia`），不另建對照表。
- `System locales`：各 locale 的 `toLanguageTag()` 依偏好順序以 `, ` 串接；清單為空時顯示 `N/A`，與既有 `_orNA` 的「空字串視為 N/A」規則一致。
- `Screen`：logical size = physical size ÷ DPR。小數精度由實作計畫決定，原則是好讀、不出現冗長浮點；無 view 時整列值為 `N/A`。
- `Flutter image cache`：`<currentSize>/<maximumSize> images, <formatBytes(currentSizeBytes)>/<formatBytes(maximumSizeBytes)>`。

---

## 6. 驗收條件

- **AC-1（未配置 source 也有環境資訊）**：未配置 `DiagnosticInfoSource` 時，在一般有 view 的環境匯出報告，header 含 `Platform`、`System locales`、`Screen`、`Flutter image cache` 四列，且值都不是 `N/A`；`App version`／`Device`／`OS` 仍為 `N/A`。〔「`App version`／`Device`／`OS` 仍為 `N/A`」已由 AC-13／AC-14 取代（Android／iOS）；在無原生 plugin 的環境（如未 mock 的 flutter_test）仍為 `N/A`，見 AC-16〕
- **AC-2（與宿主資訊並存）**：已配置 source 時，`App version`／`Device`／`OS` 顯示宿主提供的值，四列環境列同時出現，雙方互不覆蓋。
- **AC-3（既有列零破壞）**：既有 7 列的文字與順序不變，四列新列緊接在 `| OS | ... |` 之後。`test/utils/diagnostic_report_test.dart` 的 header group、`test/ui/export_report_sheet_test.dart` 對 `| Device | ... |` 的既有斷言，**不修改**即通過。
- **AC-4（無 view／headless）**：當主 view 不存在（`PlatformDispatcher.instance.views` 為空），報告照常產出，`Screen` 值為 `N/A`，其餘三列照常顯示，過程不拋例外。builder 層以純資料測試驗證（傳入 view 缺值的快照）。
- **AC-5（收集失敗不中斷）**：環境收集過程中任何讀取拋出例外，都不會中斷報告產生與分享。此時四列環境列仍出現，值為 `N/A`。
- **AC-6（未傳快照）**：呼叫 builder 時不傳環境快照（例如 `http_client_capture_test.dart` 既有呼叫），四列照樣出現且值為 `N/A`，既有呼叫端不需修改即可編譯並通過。
- **AC-7（redaction 無關）**：`redact: true` 與 `redact: false` 兩種模式下，四列環境列內容完全相同。
- **AC-8（語系格式）**：多個系統語系依偏好順序以 `, ` 串接，例如 `zh-Hant-TW, en-US`；語系清單為空時顯示 `N/A`。
- **AC-9（硬約束可驗證）**：
  - `lib/` 中沒有 `.views.first` 的用法（`firstOrNull` 除外）。
  - 本功能新增或修改的 `lib/` 檔案沒有 import `dart:io`。
  - `pubspec.yaml` 的 dependencies 沒有新增任何套件。〔已由 AC-19 取代：允許且僅允許新增 `device_info_plus`、`package_info_plus`〕
- **AC-10（品質基準）**：`flutter analyze lib/ test/` 不超過既有 7 個 info；`flutter test` 全套通過。
- **AC-11（文件）**：README 與 `docs/architecture/data-flow.md` 已依第 3 節第 3 點更新。
- **AC-12（web 平台標示）**：`kIsWeb` 為真時，`Platform` 值帶 ` (web)` 後綴（例如 `macOS (web)`）；非 web 不帶。

---

## 7. 硬約束

1. 取主 view 一律用 `PlatformDispatcher.instance.views.firstOrNull`，或 `implicitView` 這類可為 null 的取法。**嚴禁 `.views.first`**：headless 或無 view 環境下它會拋 `StateError: Bad state: No element`。
2. 不引入任何新依賴（`device_info_plus` 等）；不 import `dart:io`，維持 WASM／web 相容。〔前半句「不引入任何新依賴」已由 §10、AC-19 取代；「不 import `dart:io`」仍有效並適用於 §10；「WASM 相容」是否仍成立依 OQ-2 驗證〕
3. 環境讀取失敗絕不能讓報告產生中斷，只能讓對應的值降級為 `N/A`。
4. `buildDiagnosticReport` 維持純同步，不接觸 `BuildContext`、不讀取任何全域狀態。環境讀取只發生在呼叫端。

---

## 8. 裁決紀錄

- **Q1（web 平台標示）— ✅ 已採納，見 AC-12**：在 web 上，`defaultTargetPlatform` 回傳的是瀏覽器所在的 OS（例如 macOS 上的 Chrome 回 `macOS`），收報告的人會誤以為這是原生 macOS App，`Platform` 列等於誤導。
  - **建議**：當編譯期常數 `kIsWeb` 為真時，`Platform` 值加上 ` (web)` 後綴，例如 `macOS (web)`。零依賴、單一表達式；修的是既有欄位的正確性，不是新增 build mode 之類的欄位。
  - 若採納，追加 **AC-12**：web 環境下 `Platform` 值帶 ` (web)` 後綴。若不採納，則在 README 註明 web 上 `Platform` 表示瀏覽器所在 OS。
- **Q2（多 view 已知限制，僅記錄、不處理）**：多 view 應用（桌面多視窗、web multi-view 嵌入）的 `Screen` 只反映第一個 view。目標使用情境是單 view 的行動 App，接受此限制，並在程式碼中以 `shortcut:` 註解標明。

---

## 9. 相依與風險

- **與 §P43 的檔案重疊**：§P43（待辦）也會修改 `lib/src/utils/diagnostic_report.dart` 與 `test/utils/diagnostic_report_test.dart`，但改的是 Navigation 區段與 `_routeLabel`，與 header 不重疊。若兩者並行開發，只會有文字層級的合併衝突，沒有語意衝突。
- **測試環境差異**：flutter_test 中 `defaultTargetPlatform` 預設為 `android`、系統 locale 清單預設為 `[en-US, zh-CN]`（2026-11-29 以 flutter 3.47.1 實測）、view 預設為 2400×1800 @3.0。widget 測試的斷言應以這些預設值或 `debugDefaultTargetPlatformOverride`／`tester.view` 覆寫為準，不要寫死實機數值。

---

## 10. 增補：內建預設 `DiagnosticInfoSource`（2026-12-03）

本節擴充 §P38 的範圍：宿主未配置 `DiagnosticInfoSource` 時，改由套件內建的預設 source 讀取原生資訊，填入 `App version`／`Device`／`OS`。前文被推翻的敘述保留原文，旁註〔已由 §10 取代〕。設計層的未決事項列在 10.7，留給 STAGE 0b 裁決。

### 10.1 使用者故事

> 作為在 Android／iOS 裝置上測試的開發者／QA，
> 當宿主 App **沒有**另外接 `DiagnosticInfoSource` 就從 dashboard 匯出診斷報告時，
> 我希望 `App version`／`Device`／`OS` 三列**自動有值**，
> 這樣接手排查的人不必回頭追問「哪個版本、哪台裝置、哪版 OS」，就能判斷問題是否已在新版修掉、是否只發生在特定機型或 OS 版本。

#### 為什麼需要

- §P38 補上了 Flutter 視角的四列，但原生視角的三列在宿主未接線時仍是 `N/A`。這三項恰好是 bug 回報最先被追問的資訊。
- 現行做法要宿主自己加 `device_info_plus`／`package_info_plus` 並照 README 食譜實作 source。多數宿主不會為除錯工具做這件事，所以大多數報告的這三列永遠是 `N/A`。功能存在，但預設不生效。
- 一鍵診斷報告的原始構想就是用這兩個套件（brainstorm §3「一鍵診斷報告」，約第 233 行，當時寫作「可選相依」）；落地時改為宿主注入（Dart 套件沒有「可選相依」機制）。本增補把預設值補回來，代價是新增兩個原生依賴，取捨見 10.6。

### 10.2 現況（已實查，2026-12-03）

- `FlutterInspector.diagnosticInfoSource` 預設 `null`（`lib/src/core/flutter_inspector.dart:158`）。唯一的消費端是 `ExportReportSheet._export()`，呼叫 `inspector.diagnosticInfoSource?.collect()`（`lib/src/ui/dashboard/export_report_sheet.dart:68`），拋錯時降級為 `null`，三列變成 `N/A`。Agent Prompt 不讀這個 source。
- 兩處 dartdoc 明寫不依賴 device-info plugin：`lib/src/models/diagnostic_info.dart:40`（`DiagnosticInfoSource`）、`lib/src/core/flutter_inspector.dart:151-157`（`diagnosticInfoSource` 欄位）。
- README 英／繁中的「Populating the device / app header (optional)」／「填入裝置／App 標頭（可選）」段落，教宿主在自己的 App 加這兩個依賴並實作 source。
- brainstorm 把 `DiagnosticInfoSource` 當成「不引入 `device_info_plus`」的範例：§P15 品味守則「零新相依」（約第 892 行）、§P38 核心洞察「不引入原生 `device_info_plus`」（約第 2168 行）。
- `example/` 沒有引用 `DiagnosticInfoSource`，也沒有依賴這兩個套件。
- `pubspec.yaml` 已依賴 `share_plus: ^13.0.0`（要求 Flutter ≥3.41、Dart ≥3.11），實際有效的 SDK 下限已經高於 `environment` 宣告值。`device_info_plus` 13.x、`package_info_plus` 10.x 要求 Flutter ≥3.38.1，不會提高有效下限（實際版本範圍待 0b 驗證，見 OQ-2）。
- 測試：`test/ui/export_report_sheet_test.dart` 在未配置 source 的情境斷言 `| App version | N/A |`、`| Device | N/A |`，並以 `_FakeSource`／`_BrokenSource` 驗證宿主路徑；`test/utils/diagnostic_report_test.dart` 在 builder 層驗證未傳 `info` 時三列為 `N/A`。目前沒有任何測試 mock plugin 的 method channel。

### 10.3 範圍邊界

#### ✅ 做

1. 主套件 `dependencies` 新增 `device_info_plus`、`package_info_plus`。
2. 內建預設 source：宿主未傳 `diagnosticInfoSource` 時，匯出報告由它填入三列：

   | 列 | Android | iOS |
   |---|---|---|
   | `App version` | `<version>+<buildNumber>`，例 `2.3.1+45` | 同左 |
   | `Device` | `<manufacturer> <model>`，例 `Google Pixel 7` | `utsname.machine`（機型代號），例 `iPhone15,2` |
   | `OS` | `Android <release> (SDK <sdkInt>)`，例 `Android 14 (SDK 34)` | `iOS <systemVersion>`，例 `iOS 17.4` |

   只保證 Android／iOS。web 與桌面（macOS／Windows／Linux）有什麼值填什麼，讀不到維持 `N/A`；各平台取哪些欄位見 OQ-4。
3. 宿主優先：宿主有傳 source 時，三列整個以宿主結果為準，行為與現在完全相同。
4. 文件同步：README 英／繁中、兩處 dartdoc、brainstorm「零新相依」原則的例外說明、`docs/architecture/` 中描述此流程的段落（細節見 AC-20）。
5. `example/` 同步（見 AC-21）。
6. PR #268 標題／描述與 Issue #267 的範圍說明同步。
7. 單元測試與 widget 測試覆蓋 10.5 的驗收條件。

#### ❌ 不做

- companion 套件（把預設 source 拆成另一個 package 讓宿主自選）。
- iOS 機型代號轉商品名的對照表（`iPhone15,2` 不轉成商品名）。
- 宿主與內建結果逐欄合併：宿主欄位為 `null` 時也不拿內建值補。
- 停用開關參數。要停用內建讀取，宿主傳入回傳 `const DiagnosticInfo()` 的 source 即可。
- 修改 `DiagnosticInfo` 模型或 `DiagnosticInfoSource` 介面（沿用第 3 節「不做」第 2 點）。
- 三列以外的裝置資訊，特別是可識別裝置或使用者的欄位（序號、Android ID、`identifierForVendor`、build fingerprint 等）。
- 對三列套用 redaction：與 AC-7 同理，這些不是憑證類資料。
- 讓 Agent Prompt 讀取這三列。
- 改版號或發版：下次發版依 CLAUDE.md §4 四處同步處理。

### 10.4 設計約束

只規範行為，不指定實作。

1. **宿主結果整體優先，不逐欄合併**。一份報告的三列一定來自同一個來源，不會出現「App version 來自宿主、Device 來自內建」的混合，因此沒有第 4 節「已否決」擔心的來源混淆問題。既有宿主的行為一字不變（Never break userspace）。
2. **降級規則與宿主 source 一致**：任何讀取失敗只讓對應的列變成 `N/A`，絕不中斷匯出。App 資訊（`package_info_plus`）與裝置資訊（`device_info_plus`）的失敗互不牽連。
3. **寧可 `N/A`，不可誤導**：讀到的值不完整時，不輸出殘缺格式（例如 `2.3.1+`）；web 上不輸出冒充原生 App 的值（比照第 8 節 Q1 的 web 標示精神）。
4. **沿用既有硬約束**：`buildDiagnosticReport` 維持純同步（§7 第 4 點），內建讀取和宿主 `collect()` 一樣在呼叫端完成；本功能新增或修改的 `lib/` 檔案不直接 import `dart:io`（§7 第 2 點後半、AC-9 第二點）。

### 10.5 驗收條件

AC-10（品質基準）同樣適用於本增補。

- **AC-13（Android 自動帶入）**：Android 上未傳 `diagnosticInfoSource` 時匯出報告，三列分別為 `| App version | 2.3.1+45 |`、`| Device | Google Pixel 7 |`、`| OS | Android 14 (SDK 34) |` 這種形式（格式見 10.3 表格），四列環境列照常出現。自動化測試以 mock 的 plugin 回傳值驗證格式，實機以 `example/` 手動確認。
- **AC-14（iOS 自動帶入）**：iOS 上未傳 `diagnosticInfoSource` 時匯出報告，`Device` 為 `utsname.machine` 原值（例如 `iPhone15,2`，不轉商品名），`OS` 為 `iOS <systemVersion>`（例如 `iOS 17.4`），`App version` 同 AC-13。驗證方式同 AC-13。
- **AC-15（宿主 source 整體優先）**：已傳 source 時，三列完全取自宿主 `collect()` 的結果，與本功能之前的行為一致：
  - 宿主欄位為 `null`：該列 `N/A`，不以內建值補。
  - 宿主 `collect()` 拋錯：三列 `N/A`，不退回內建。
  - 內建讀取不發生。
  - 宿主傳入回傳 `const DiagnosticInfo()` 的 source：三列全為 `N/A`（停用途徑）。
  - `test/ui/export_report_sheet_test.dart` 中以 `_FakeSource`／`_BrokenSource` 寫的既有測試不修改即通過。
- **AC-16（讀取失敗降級、各列獨立）**：未傳 source 且內建讀取失敗時（例如無原生 plugin 的環境，未 mock 的 flutter_test 會拋 `MissingPluginException`；或任一讀取拋錯），報告照常產生並分享，讀不到的列為 `N/A`，四列環境列不受影響。App 資訊讀取失敗只影響 `App version`，裝置資訊讀取失敗只影響 `Device`／`OS`。部分值缺失時不輸出殘缺格式（例如 `2.3.1+`），具體退化規則由 0b 訂定。
- **AC-17（既有測試與呼叫端零修改）**：AC-3、AC-6 持續成立。既有測試不修改即通過，包含 `test/ui/export_report_sheet_test.dart` 未配置 source 情境下的 `| App version | N/A |`、`| Device | N/A |` 斷言，以及 `test/utils/diagnostic_report_test.dart` 的 header group。`buildDiagnosticReport` 的既有呼叫端不因本功能而需要修改。
- **AC-18（web 與桌面盡力而為、不誤導）**：web、macOS、Windows、Linux 上未傳 source 匯出時，報告照常產生、不拋例外；讀得到的值填入，讀不到維持 `N/A`。web 上不得出現冒充原生 App 的值，例如在 Android 手機的瀏覽器上不得出現 `Android 14 (SDK 34)` 這類原生格式。各平台欄位依 OQ-4 裁決。〔STAGE 0b 裁決（2026-12-04，使用者拍板）：web 的 `Device`／`OS` 一律 `N/A`（以 `kIsWeb` 在任何 plugin 呼叫前擋下），`App version` 照填。桌面只填既有依賴 `device_info_plus` 讀得到、且不含個人資料的欄位，要靠其他套件才拿得到的維持 `N/A`：macOS 的 `Device` 為 `model`（原始機型代號，例 `Mac14,2`），`OS` 為 `macOS <major>.<minor>.<patch>`（例 `macOS 14.4.1`）；Windows 的 `OS` 為 `Windows <major>.<minor>.<build>`（例 `Windows 10.0.22631`），`Device` 為 `N/A`（plugin 只提供電腦名稱與使用者名稱這類個人資料）；Linux 的 `OS` 為 `/etc/os-release` 的 `PRETTY_NAME`，`Device` 為 `N/A`。三個桌面平台的 `App version` 都照填。詳見計畫第 9 節 OQ-4〕
- **AC-19（依賴約束，取代 AC-9 第三點）**：
  - `pubspec.yaml` 的 `dependencies` 只新增 `device_info_plus`、`package_info_plus` 兩個套件。
  - 版本範圍取可解析、可編譯的最大相容範圍，並依 OQ-2 定案的驗證矩陣實際驗證，至少 Android、iOS、web 建置成功。
  - 不修改 `environment` 區段，也不提高實際有效的 SDK 下限（目前由 `share_plus` 決定）。
  - 本功能新增或修改的 `lib/` 檔案不直接 import `dart:io`。
- **AC-20（文件）**：
  - README 英／繁中的 header 段落改寫，涵蓋：Android／iOS 未配置 source 也有值及其格式；宿主 source 是整體取代、不逐欄合併；停用方式；web／桌面只是盡力而為；新增原生依賴與版本衝突的取捨。原本「自行實作 source」的食譜改為「覆寫預設」的用途。WASM 相容的敘述依 OQ-2 的驗證結果修正。
  - dartdoc：`lib/src/models/diagnostic_info.dart` 的 `DiagnosticInfoSource` 與 `lib/src/core/flutter_inspector.dart` 的 `diagnosticInfoSource`，拿掉「不依賴 device-info plugin」「沒有 source 就 `N/A`」的敘述，改寫為新行為。
  - brainstorm：約第 892 行（§P15「零新相依」）與約第 2168 行（§P38「不引入原生 `device_info_plus`」）旁加註例外說明並指向本規格第 10 節，原文不刪。
  - `docs/architecture/`：`data-flow.md` 匯出流程的 metadata 收集步驟、`overview.md` 的 `DiagnosticInfoSource` 說明依新行為更新；若新增檔案，同步 `file-reference.md`。
- **AC-21（example）**：`example/` 能以新依賴完成解析與建置；在 Android／iOS 上不需額外接線，就能匯出三列有值的報告。若新 plugin 要求調整原生設定（例如已納入版控的 `Podfile` 部署目標），一併更新。example 原本支援的平台不因新依賴而無法建置（驗證範圍依 OQ-2）。
- **AC-22（追蹤同步）**：PR #268 的標題與描述、Issue #267 的範圍說明反映本增補，包含內建預設 source、新增的兩個依賴，以及 10.6 的取捨。

### 10.6 已知取捨與風險

1. **與宿主既有版本衝突**：這兩個套件很常見，宿主若已依賴不相容的 major 版本，`flutter pub get` 會解析失敗。對這類宿主而言，升級本套件就是建置壞掉。緩解方式：版本範圍取最大相容範圍（AC-19）；下次發版的 CHANGELOG 明列新增的依賴與版本範圍。
2. **推翻 brainstorm「零新相依」原則**：`DiagnosticInfoSource` 原本是 host-injection 零相依的代表例子。本功能是刻意的例外，理由是「預設不生效」讓這三列對多數使用者形同不存在。例外只涵蓋這兩個套件；`DatabaseBrowserSource`、`KeyValueBrowserSource`、`WebViewBridgeAdapter` 等其他注入介面仍維持零相依。
3. **宿主 release build 會帶上原生 plugin**：Flutter 依 `pubspec` 自動註冊原生 plugin。宿主即使只在 debug 模式啟用 inspector，release 產物也會包含這兩個 plugin 的原生程式碼與原生端要求（最低部署版本、iOS privacy manifest 等，待 0b 實查，見 OQ-2）。
4. **原生平台下限**：若兩個 plugin 的 Android `minSdk` 或 iOS deployment target 高於宿主現況，宿主得跟著調高。example 先前加入原生 plugin 時踩過部署目標的問題，0b 需實查。
5. **測試環境**：flutter_test 沒有原生 plugin，未 mock 的既有測試全部走失敗降級路徑（三列 `N/A`），AC-17 正是靠這點成立。但若讀取失敗時會輸出記錄，每次匯出都會產生雜訊（見 OQ-5）。
   > **更正（2026-12-04，STAGE 0b 實測）**：`testWidgets` 中未 mock 的 plugin channel 並不拋 `MissingPluginException`，而是**永不回應**（engine 回覆進不了 FakeAsync zone），匯出流程若 `await` 內建讀取會卡死。AC-17 改由計畫第 8.2 節的「sheet 開啟時預讀、匯出時 `info ?? _builtIn`」成立：預讀在 FakeAsync 下不會完成，`_builtIn` 維持 `null`，三列照常 `N/A`。AC-16 括號內的 `MissingPluginException` 敘述僅適用於非 FakeAsync 的情境。

### 10.7 待裁決／開放問題（留給 STAGE 0b）

- **OQ-1（預設 source 的落點）**：
  - (a) `FlutterInspector` 建構時給預設值：`diagnosticInfoSource` getter 預設不再是 `null`，公開語意從「宿主有沒有提供」變成「實際會用的 source」。另外，Dart 具名參數的預設值只在省略時套用，宿主明確傳 `null`（例如 `diagnosticInfoSource: kDebugMode ? X() : null`）會得到 `null`，等於多出第二種停用方式。
  - (b) 匯出時 fallback（宿主 source 為 `null` 才用內建）：getter 語意不變，省略與傳 `null` 同義；內建行為只存在於匯出流程。
  - 附帶：內建 source 的型別是否從 barrel 匯出（目前沒有需求）。
- **OQ-2（依賴版本範圍與驗證方式）**：兩個依賴實際可採用的最大相容範圍（是否跨 major）；驗證矩陣（`flutter pub get`、以版本下限解析驗證、example 的 Android／iOS／web 建置、是否涵蓋 WASM 與桌面）；兩個 plugin 的原生平台下限與 privacy manifest 等要求；README／dartdoc 中「WASM 相容」的敘述是否仍成立。
- **OQ-3（測試如何 mock plugin）**：用 `TestDefaultBinaryMessenger` mock method channel、用套件自帶的測試掛鉤（例如 `PackageInfo.setMockInitialValues`、替換 platform interface instance），或讓內建 source 可注入讀取函式。前提是 AC-17 的既有測試不需修改。
- **OQ-4（各平台欄位）**：web、macOS、Windows、Linux 各取哪些欄位填三列，以及 web 上怎麼避免冒充原生（AC-18）。另外，iPad 的 `OS` 前綴沿用 `iOS` 還是採系統回報值。〔已裁決（STAGE 0b，2026-12-04）：web 與桌面見 AC-18 旁註；iPad 採系統回報值，輸出 `iPadOS 17.4`。理由見計畫第 9 節 OQ-4〕
- **OQ-5（讀取失敗是否記錄）**：是否比照 `PlatformEnvironment.capture()` 失敗時以 `debugPrintStack` 記錄；需權衡 flutter_test 中每次匯出都失敗所產生的輸出雜訊。
- **OQ-6（報告是否標示三列來源）**：是否讓收報告的人看得出三列來自宿主還是內建。不逐欄合併下三列必然同源；目前沒有需求，傾向不做。
- **OQ-7（`example/` 改動範圍）**：只處理新依賴帶來的建置與原生設定調整（零接線即生效本身就是示範），還是另外示範覆寫或停用。

> **更正（2026-12-05，STAGE 3 審查）**：web 上 `App version` 也改為 `N/A`（AC-18 中 web 填 App version 的部分作廢）。兩個 plugin 會把 `dart:io` 帶進 web／WASM 的 import 圖，使 pub.dev 失去 `is:wasm-ready`；內建來源因此改用條件匯出，web 端不 import 任何 plugin。另：`device_info_plus` 13.x 要求 Xcode ≥ 26.1.1，10.6 的「原生下限不變」更正為「除 Xcode 外不變」。詳見計畫第 17 節。
