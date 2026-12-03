# 功能規格：診斷報告 Header 自動帶入純 Dart 平台環境快照（§P38）

- **日期**：2026-11-29
- **來源**：`docs/brainstorm/2026-11-18-features-brainstorm.md` §P38（【系統環境】純 Dart 環境與設備元數據自動快照）
- **Effort**：Low ｜ **排查價值**：⭐⭐⭐

---

## 1. 使用者故事

> 作為收到 flutter_inspector_kit 匯出診斷報告的開發者／QA，
> 當宿主 App **沒有**實作 `DiagnosticInfoSource` 時，
> 我希望報告 header 仍然**自動列出平台、系統語系、螢幕尺寸與 DPR、image cache 水位**，
> 這樣我不必回頭追問回報者「你用什麼平台、什麼語系、什麼螢幕」，就能直接把 Timeline 上的事件放進正確的環境脈絡裡判讀。

### 為什麼需要

- 目前 header 的裝置資訊只來自宿主實作的 `DiagnosticInfoSource`（`lib/src/models/diagnostic_info.dart`）。多數宿主不會為了除錯工具另外接 `device_info_plus`／`package_info_plus`，結果是 `App version`／`Device`／`OS` 三列全是 `N/A`，報告連「這是哪個平台」都說不出來。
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
   - `README.md` 的 「Populating the device / app header (optional)」段落說明：未配置 source 時 `App version`／`Device`／`OS` 仍為 `N/A`，但平台環境四列會自動帶入。
   - `docs/architecture/data-flow.md` 的匯出流程補上「環境快照收集」一步；若新增檔案，同步 `docs/architecture/file-reference.md`。
4. 單元測試與 widget 測試覆蓋第 6 節的驗收條件。

### ❌ 不做

- 原生裝置型號、OS 版本、App 版本的自動偵測（仍由宿主透過 `DiagnosticInfoSource` 提供）。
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
   - 理由：兩者語意不重疊。宿主提供原生視角（型號、OS 版本、App 版本），環境快照提供 Flutter 視角（平台、語系、螢幕、快取），本來就沒有「誰替誰補」的關係。加條件分支只會讓同一個套件產出兩種長相的報告，屬於可以直接消掉的特殊情況。
2. **既有列語意不變（Never break userspace）**：既有 7 列的文字、順序、`N/A` 降級規則都不動；新列只追加在 `OS` 之後。
3. **builder 保持純同步**：環境在呼叫端收集，builder 只負責格式化，所以能用純資料測試各種情境，包含 view 為 `null`。builder 對環境快照的參數比照 `info` 設為可選：沒傳時四列照樣出現，值為 `N/A`，既有呼叫端與測試不必修改。
4. **（planner 補充）快照保留平台原生型別**：快照裡存的是 `TargetPlatform`、`List<Locale>`、可為 null 的 view 尺寸／DPR、image cache 的 `int` 計數，格式化全部集中在 builder。快照是內部型別，不從 barrel 匯出，不擴大公開 API。
5. **（planner 補充）位元組格式重用既有 `formatBytes`**（`lib/src/utils/network_formatters.dart`，builder 已經 import），不另寫一份格式化。

**已否決的做法**：把環境欄位併入公開的 `DiagnosticInfo`。這會改變公開模型的 `==`／`hashCode`／`toString`，也會把「宿主宣告的值」和「套件自動讀到的值」混成同一份資料，收報告的人分不清來源。

---

## 5. 輸出格式

在 flutter_test 預設 view（physical 2400×1800、DPR 3.0）、未配置 source 的情況下，header 預期如下（前 4 列省略；`Flutter image cache` 數值僅為示意）：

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

- **AC-1（未配置 source 也有環境資訊）**：未配置 `DiagnosticInfoSource` 時，在一般有 view 的環境匯出報告，header 含 `Platform`、`System locales`、`Screen`、`Flutter image cache` 四列，且值都不是 `N/A`；`App version`／`Device`／`OS` 仍為 `N/A`。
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
  - `pubspec.yaml` 的 dependencies 沒有新增任何套件。
- **AC-10（品質基準）**：`flutter analyze lib/ test/` 不超過既有 7 個 info；`flutter test` 全套通過。
- **AC-11（文件）**：README 與 `docs/architecture/data-flow.md` 已依第 3 節第 3 點更新。
- **AC-12（web 平台標示）**：`kIsWeb` 為真時，`Platform` 值帶 ` (web)` 後綴（例如 `macOS (web)`）；非 web 不帶。

---

## 7. 硬約束

1. 取主 view 一律用 `PlatformDispatcher.instance.views.firstOrNull`，或 `implicitView` 這類可為 null 的取法。**嚴禁 `.views.first`**：headless 或無 view 環境下它會拋 `StateError: Bad state: No element`。
2. 不引入任何新依賴（`device_info_plus` 等）；不 import `dart:io`，維持 WASM／web 相容。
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
