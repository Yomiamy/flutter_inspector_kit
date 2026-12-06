# 實作計畫：`NetworkDetailView` 與 `LogDetailView` 區塊獨立一鍵複製（§P35）

- **日期**：2026-11-28
- **規格**：[`docs/features/2026-11-28-detail-section-copy.md`](../features/2026-11-28-detail-section-copy.md)
- **來源**：`docs/brainstorm/2026-11-18-features-brainstorm.md` §P35（源自 §Z4）
- **Effort**：low
- **驗證基準（2026-11-28 實測）**：`flutter test` 共 **1005** 個測試全綠（CLAUDE.md 寫的 981 已過時）；`flutter analyze lib/ test/` 有 **7** 個既有 info
- **修訂**：2026-11-29 依 plan-verifier 初審（REVISE，第 1 次修正）調整：批次 3 改序列、T5 Edit 重新排序、320 dp 版面測試移到 T4 並附實測寬度預算與溢位備案，以及 5 項非致命修正

---

## 1. 資料結構與設計方向 Trade-off

**不新增模型欄位、buffer 或狀態，也不變更公開 API。** 資料流只有一條：`entry`（`RingBuffer` 內的原始物件指標）→ 點擊當下執行的 `ValueGetter<String>` → `String` → `Clipboard`。過程中不保存任何副本，不碰 `revision`／`mergedTimeline()`。

### 1.1 方案比較

**複製按鈕放在哪裡（規格 §5.2 的 A／B／C）**

1. **方案 C（採用）：`DetailSection` 新增 optional `copyText`（`ValueGetter<String>?`），另提供共用的 `DetailCopyButton`**
   - 「沒有內容就不顯示按鈕」直接對應「傳 `null`」，呼叫端不必另外寫判斷。
   - tooltip 一律由 `title` 組成 `Copy $title`，不會打錯字，也不會和標題對不上。
   - 標題列固定照 `[標題, trailing?, 複製鈕?]` 的順序排，Log Stack Trace 不必在呼叫端自己包 `Row`。
   - 用 getter 而不是 `String`：`prettyJson`／`rawJson` 會重新解析或編碼最多 10 KB 的內容，傳 `String` 等於每次 rebuild 都算一遍（違反 style guide §7.2）。用 getter 的話只有按下按鈕時才計算。
   - Network 的 Exception Details › Stack Trace 是子標題，不是 `DetailSection`，所以按鈕要做成獨立 widget（`DetailCopyButton`）讓兩邊共用。
2. **方案 A（不採用）：7 處各自寫 `IconButton`**：icon、tooltip、`onPressed` 重複 7 次，很容易漂移。
3. **方案 B（不採用）：共用按鈕塞進 `trailing`**：Log Stack Trace 已經用掉 `trailing`，呼叫端得再包一層 `Row`。若要把 `trailing` 改成 `List<Widget>`，等於改動既有 API，卻沒有實際收益。

**Log Data 的 JSON 編碼（規格 §5.5）**

1. **採用：把 `json_tree_viewer.dart` 的 `_rawJson` 改名為 `rawJson`**（只在 library 內公開；該檔沒有從 barrel 匯出）。這樣 `Copy Data` 和「Show raw」畫面共用同一個函式，輸出逐字相同。
2. 不採用：在 `log_detail_view.dart` 重寫一份 `JsonEncoder.withIndent`。兩套規則遲早會漂移，而且循環參照的處理也得再寫一次。
3. 不採用：讓 `JsonTreeViewer` 自己提供複製。按鈕屬於區塊標題列，不是樹狀檢視器的一部分。

### 1.2 定案細節（相對規格 §5 的定案與推翻）

| # | 問題 | 決定 | 相對規格 | 理由 |
|:---:|:---|:---|:---:|:---|
| 1 | 按鈕承載方式 | `DetailSection.copyText: ValueGetter<String>?`，加上 `DetailCopyButton({required title, required copyText})`，兩者都放在 `detail_section.dart` | 定案（C） | 見 1.1 |
| 2 | 標題列結構 | **一律渲染 `Row`**：`[Expanded(Text(title)), ?trailing, if (copyText case final copy?) DetailCopyButton(...)]`，刪掉原本 `if (trailing != null) Row else Text` 的分支和 `trailing!` | 補充 | 拿掉一個特殊分支和一個 `!`。沒有按鈕的區塊在視覺上不變（單一 `Expanded` 文字靠左，高度相同）；`?element` 語法專案已有前例（`network_tab.dart:270`）。代價是標題一律包在 `Expanded` 裡，所以 `DetailSection` 必須放在寬度有限的父層中（現有 14 處呼叫都在 `ListView` 內）；這一點寫進 `DetailSection` 的 doc comment |
| 3 | `formatHeaders` 簽章 | `String formatHeaders(Map<String, dynamic> headers, {bool redact = true})`，**參數不可為 null** | **推翻**（規格寫的是 `Map<String, dynamic>?`） | 兩個呼叫端在呼叫前都已經擋掉 null 和空值：`_writeHeaders` 會寫 `(none)`，UI 會隱藏按鈕。允許 null 只會在函式裡多出一個沒人會走到的分支 |
| 4 | `(none)` 佔位 | 留在 `_writeHeaders`，`formatHeaders` 只負責格式化 | 定案 | 同規格 §5.1 |
| 5 | `agent_prompt.dart` 的 `_writeHeaders` | 不動 | 定案 | 格式不同（有縮排和標籤） |
| 6 | Log Data 編碼 | `_rawJson` 改名為 `rawJson` 後重用 | 定案 | 循環參照時，複製出來的是降級提示文字 `… (circular reference — switch back to the tree to inspect it)`，與 Show raw 一致。這是已知限制：循環參照的 log data 本來就很少見，規格只要求不崩潰 |
| 7 | Headers／Data 為空 | 隱藏按鈕（`copyText: null`） | 定案 | 同規格 §5.4 |
| 8 | `safeCopyToClipboard` 找不到 messenger | **照常複製，只是不顯示 SnackBar**（`messenger?.showSnackBar`） | 解讀 | 規格寫「直接靜默結束」。若解讀成「整個不複製」，按鈕會按了沒反應，而且要多寫一個分支。用 `?.` 不需要分支，對使用者也比較有用 |
| 9 | Network Stack Trace 子標題 | 改用 `if (entry.errorStackTrace case final stackTrace? when stackTrace.isNotEmpty) ...[` | 補充 | 本來就要改這幾行，順手消掉兩個 `!`（style guide 禁止） |
| 10 | 按鈕外觀 | `IconButton(tooltip: 'Copy $title', iconSize: ThemeSize.size18, icon: Icon(Icons.copy))` | 定案 | 18 dp 和旁邊 `TextButton.icon` 的圖示一樣大；點擊區維持 IconButton 預設的 48 dp |
| 11 | 測試範圍 | 除了規格列的三個測試檔，**另外加** `test/utils/network_formatters_test.dart` 的 characterization 測試，以及 `test/ui/widgets/detail_section_test.dart` | **推翻**（規格認為既有測試足夠） | 驗收 #14 說既有 `network_formatters_test.dart` 能守住「逐字不變（含 `(none)`）」，但實查不成立：既有測試只用 `contains` 檢查單行，而且全檔沒有任何 `(none)` 斷言，所以換行結構壞掉也不會被抓到。必須在重構之前先釘住輸出。`DetailSection` 的契約（延遲求值、按鈕位置在 trailing 右側）由專屬測試守住 |
| 12 | 檔案索引 | 更新 `docs/architecture/file-reference.md`（新增 1 列、修改 3 列） | 補充 | 該索引列出了 `lib/src/utils/` 的每一個檔案，少列新檔會讓索引失真 |

### 1.3 呼叫端盤點

**`DetailSection(`（共 15 處：3 個檔案 14 處呼叫〔network 7、log 3、navigator 4〕，加上 1 處定義）**

| 檔案 | 呼叫處 | 本次異動 |
|:---|:---|:---|
| `network_detail_view.dart` | `Query Parameters`、`Request Headers`、`Response Headers`、`Response Preview`、`_generalSection`、`_bodySection`、`_exceptionDetailsSection`（共 7 處） | Request／Response Headers 傳 `_headersCopy(...)`；`_bodySection` 傳 body getter；Exception Details 的 Stack Trace 子標題改用 `DetailCopyButton`。其餘 3 處不傳 `copyText`，所以沒有按鈕 |
| `log_detail_view.dart` | `_generalSection`、`_stackTraceSection`、`_dataSection`（共 3 處） | Stack Trace 與 Data 傳 `copyText`；General 不變 |
| `navigator_detail_view.dart` | `General`、`Params (URL query)`、`Args`、`Raw Arguments`（共 4 處） | **不受影響**：沒有傳 `copyText`，也沒有 `trailing`，只有標題的 widget 結構從 `Text` 換成 `Row[Expanded[Text]]`，畫面相同。`NavigatorDetailView` 加按鈕不在本次範圍內 |

**`_writeHeaders`**：`network_formatters.dart` 裡被 `buildPlainText` 呼叫 2 次，改成內部呼叫 `formatHeaders`。`agent_prompt.dart:254/256` 的同名私有函式格式不同，**不受影響**。`buildCurl` 自己組 `-H`，沒有用到 `_writeHeaders`，**不受影響**。

**`prettyJson`**：`network_formatters.dart`（`buildPlainText` 用 2 次）、`network_detail_view.dart:204`（SelectableText 的退回路徑）、`test/utils/network_formatters_test.dart`。函式**原樣重用、不修改**，只是多了 `_bodySection` 的 copy getter 這個呼叫端。

**`_rawJson`**：只在 `json_tree_viewer.dart` 內部使用（第 78 行定義、第 319 行呼叫）。全 repo 沒有其他叫 `rawJson` 的識別字，改名不會撞名。

**公開 API**：`lib/flutter_inspector_kit.dart` 沒有匯出任何一個受影響的檔案（`network_formatters`、`json_tree_viewer`、`detail_section`、兩個 detail view、新的 `clipboard_utils`）。公開 API **零變更**。

本計畫所有「公開 API」欄位，指的都是 **barrel 匯出**（`lib/flutter_inspector_kit.dart`）。`formatHeaders`、`rawJson`、`DetailCopyButton`、`safeCopyToClipboard` 會成為 library 層級的 public 識別字（不以 `_` 開頭），但都不經 barrel 匯出，宿主 App 無法使用，所以一律算「否」。這也是 STAGE 2「派發煞車」條件裡「無公共 API 變更」的判準。

### 1.4 破壞性分析

- **AppBar 選單的 7 處 `Clipboard.setData` 不動**（規格 Q4），驗收 #13 由既有測試守住。
- `buildPlainText` 的輸出逐字不變：Task 2 在重構前先寫 characterization 測試釘住。
- 有複製鈕的區塊，標題列高度會從文字高度變成 48 dp（IconButton 的最小尺寸），這是預期中的畫面變化，和 Log Stack Trace 現有的切換鈕列一樣高。沒有按鈕的區塊高度不變。
- 不涉及條件匯出：`Clipboard` 來自 `flutter/services.dart`，IO 與 Web 共用同一份實作（不變式 #4）。不新增依賴（不變式 #5）。不寫 buffer、不進時間軸（不變式 #1–#3）。
- **320 dp 寬度預算（驗收 #11）**：標題列可用寬度是 **272 dp** = 320 − 24（`ListView` 的 padding 12×2）− 24（`DetailSection` 內 `Padding` 12×2；`Card` 的 margin 只有 bottom）。2026-11-29 用一個暫時的 probe 測試實測（Flutter 3.47.1、預設 M3 theme、dpr 1.0；跑完已刪除，`git status` 確認沒有殘留）。Roboto 是透過 `FontLoader` 載入 Flutter SDK cache 內的 `Roboto-Regular.ttf`／`Roboto-Medium.ttf`：

  | 字型 × 文字縮放 | 切換鈕 | 複製鈕 | 標題實得 | 標題需要 | 結果 |
  |:---|:---:|:---:|:---:|:---:|:---|
  | 測試字型 ×1.0，`Show raw` | 166.8 | 48 | 57.2 | 155.1 | 標題換行（高 80），無 overflow |
  | 測試字型 ×1.0，`Show concise` | 223.2 | 48 | **0.8** | 155.1 | 標題被擠成逐字換行（高 200），無 overflow；**距 overflow 只剩 0.8 dp** |
  | Roboto ×1.0，`Show raw` | 115.6 | 48 | 108.4 | 74.7 | 單行 |
  | Roboto ×1.0，`Show concise` | 142.0 | 48 | **82.0** | 74.7 | 單行，餘 7.3 dp |
  | Roboto ×1.3，`Show concise` | 160.9 | 48 | 63.1 | 96.7 | 標題換成 2 行，無 overflow |
  | Roboto ×1.5，`Show concise` | 173.4 | 48 | 50.6 | 111.5 | 標題換行（高 120），無 overflow |
  | Roboto ×2.0，`Show concise` | 204.8 | 48 | 19.2 | 148.3 | 標題逐字換行（高 400），仍無 overflow（204.8 + 48 = 252.8 < 272） |

  結論：
  - **在測試字型下標題確實會被擠扁**（0.8 dp）。驗收 #11 只要求「沒有 RenderFlex overflow」，這一點成立，但餘裕只有 0.8 dp，Flutter 若調整 `TextButton` 的 padding 就可能翻掉。加按鈕之前，測試字型下標題本來就只有 48.8 dp（= 272 − 223.2），已經是擠的狀態。
  - **實機 Roboto ×1.0 時標題有 82 dp，足夠單行顯示**（需要 74.7 dp）。放大字級後標題會換行，但到 2.0× 都不會 overflow，因為 `TextButton` 內部 padding 的縮放上限是 2.0。iOS 超過 2.0× 的輔助字級沒有實測。
  - 標題可讀性沒有寫成自動化測試：測試字型每個字約 14 dp 寬（約是 Roboto 的 2 倍），無法代表實機；要載入 Roboto 又得寫死本機 Flutter SDK cache 的路徑，不具可攜性。可讀性改由上表的實測數據背書。
  - **溢位備案由 T4 負責**（`detail_section.dart` 唯一的寫入者），只在 T4 的 320 dp 測試或 T6 的整合檢查出現 RenderFlex overflow 時才套用，內容見 Task 4 Step 2b。**禁止**用縮小 48 dp 點擊區（`visualDensity.compact`、`constraints`、`padding: EdgeInsets.zero`）、改切換鈕文字或隱藏複製鈕來解決，48 dp 是無障礙底線。
- **回滾**：每個 Task 的寫入檔案互不重疊，可以逐檔 revert。Task 4 回滾時，Task 5／6 要一起回滾，因為兩者都用到 `copyText`。

---

## 2. 檔案異動清單

| 檔案 | 動作 | 預估行數 | 公開 API | 說明 |
|:---|:---:|:---:|:---:|:---|
| `lib/src/utils/clipboard_utils.dart` | 新增 | +20 | 否 | `safeCopyToClipboard` |
| `test/utils/clipboard_utils_test.dart` | 新增 | +85 | — | 3 個測試 |
| `lib/src/utils/network_formatters.dart` | 修改 | +11／−2 | 否 | `formatHeaders`；`_writeHeaders` 改為呼叫它 |
| `test/utils/network_formatters_test.dart` | 修改 | +50 | — | 1 個 characterization 測試＋2 個 `formatHeaders` 測試 |
| `lib/src/ui/widgets/json_tree_viewer.dart` | 修改 | ±3 | 否 | `_rawJson` 改名為 `rawJson`，並更新 doc |
| `lib/src/ui/widgets/detail_section.dart` | 修改 | +38／−12 | 否 | `copyText`、統一的標題 `Row`（doc 註明需要有限寬度）、`DetailCopyButton` |
| `test/ui/widgets/detail_section_test.dart` | 新增 | +110 | — | 3 個測試（含 320 dp 版面預算） |
| `lib/src/ui/dashboard/tabs/network/network_detail_view.dart` | 修改 | +25／−8 | 否 | 4 個區塊加 `copyText`，Stack Trace 子標題加按鈕 |
| `test/ui/tabs/network_detail_view_test.dart` | 修改 | +230 | — | `pumpView` 增加 optional 參數、`captureClipboard`，以及 10 個測試 |
| `lib/src/ui/dashboard/tabs/console/log_detail_view.dart` | 修改 | +5／−1 | 否 | Stack Trace 與 Data 加 `copyText` |
| `test/ui/tabs/log_detail_view_test.dart` | 修改 | +135 | — | 1 個 import、`captureClipboard`，以及 4 個測試（320 dp 只留整合檢查） |
| `docs/architecture/file-reference.md` | 修改 | ±4 | — | 檔案索引同步 |

新增測試共 23 個，預期完成後為 **1028** 個。

---

## 3. 任務拆分

**總任務數：8**

| Task | 寫入檔案 | 預估行數 | 公開 API | 依賴 | 分級 |
|:---:|:---|:---:|:---:|:---|:---|
| 1 | `lib/src/utils/clipboard_utils.dart`（新）、`test/utils/clipboard_utils_test.dart`（新） | +20／+85 | 否 | 無 | `[快/便宜]` |
| 2 | `lib/src/utils/network_formatters.dart`、`test/utils/network_formatters_test.dart` | +11−2／+50 | 否 | 無 | `[快/便宜]` |
| 3 | `lib/src/ui/widgets/json_tree_viewer.dart` | ±3 | 否（barrel 未匯出） | 無 | 🛑 煞車（單檔 ≤ 20 行，主進程直接改） |
| 4 | `lib/src/ui/widgets/detail_section.dart`、`test/ui/widgets/detail_section_test.dart`（新） | +38−12／+110 | 否 | Task 1 | `[標準]` |
| 5 | `lib/src/ui/dashboard/tabs/network/network_detail_view.dart`、`test/ui/tabs/network_detail_view_test.dart` | +25−8／+230 | 否 | Task 2、4 | `[標準]` |
| 6 | `lib/src/ui/dashboard/tabs/console/log_detail_view.dart`、`test/ui/tabs/log_detail_view_test.dart` | +5−1／+135 | 否 | Task 3、4、**5**（編譯範圍重疊） | `[標準]` |
| 7 | `docs/architecture/file-reference.md` | ±4 | — | Task 1–6 | 🛑 煞車 |
| 8 | 不寫檔（只做格式檢查與全套驗證） | 0 | — | Task 1–7 | 主進程 |

**並行判準：編譯範圍（compile scope）不重疊，而不只是寫入路徑不重疊。** 一個 task 跑測試時，會編譯測試檔 import 鏈上的所有檔案；只要其中有檔案正被另一個 task 修改，就可能讀到改到一半、無法編譯的狀態。同理，**每個 task 內的多處 Edit 都要排成每一步都能編譯**（先加定義、再加使用）。

**批次**：

- 批次 1：T1、T2、T3 並行（T3 由主進程處理）。已逐一查過三者測試的 import 鏈：T1 只含 `clipboard_utils.dart`；T2 含 `network_formatters.dart`、`network_entry.dart`、`network_origin.dart`、`timestamped_entry.dart`、`redaction.dart`；T3 含 `json_tree_viewer.dart` 與 `theme/`。三組互不包含對方正在改的檔案。
- 批次 2：T4 單獨執行。
- 批次 3：**T5 → T6 序列**。兩者的測試檔，以及 `log_detail_view.dart` 本身，都會 import `core/flutter_inspector.dart`，再經 `ui/dashboard/dashboard_modal.dart` → `tabs/console_tab.dart`（同時 import 兩個 detail view）與 `tabs/network_tab.dart`，把兩個 detail view 一起編譯。寫入路徑雖然不重疊，編譯範圍卻重疊，所以不能並行。
- 批次 4：T7，接著 T8。

---

### Task 1 `[快/便宜]`：`safeCopyToClipboard`

**寫入路徑**：`test/utils/clipboard_utils_test.dart`（新）、`lib/src/utils/clipboard_utils.dart`（新）

#### Step 1：寫測試（Red）

建立 `test/utils/clipboard_utils_test.dart`：

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inspector_kit/src/utils/clipboard_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// Routes platform-channel calls to [handler] until the test ends.
  void mockPlatform(
    WidgetTester tester,
    Future<Object?>? Function(MethodCall call) handler,
  ) {
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, handler);
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
  }

  /// A button that copies [text] through the helper under test.
  Widget copyButton(String text) => MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => safeCopyToClipboard(context, text),
          child: const Text('copy'),
        ),
      ),
    ),
  );

  group('safeCopyToClipboard', () {
    testWidgets('writes the text and confirms with a SnackBar', (tester) async {
      String? copied;
      mockPlatform(tester, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });

      await tester.pumpWidget(copyButton('hello'));
      await tester.tap(find.text('copy'));
      await tester.pumpAndSettle();

      expect(copied, 'hello');
      expect(find.text('Copied to clipboard'), findsOneWidget);
    });

    testWidgets(
      'an unavailable clipboard shows a failure SnackBar instead of throwing',
      (tester) async {
        mockPlatform(tester, (call) async {
          if (call.method == 'Clipboard.setData') {
            throw PlatformException(code: 'unavailable');
          }
          return null;
        });

        await tester.pumpWidget(copyButton('hello'));
        await tester.tap(find.text('copy'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.text('Copy failed — clipboard unavailable'),
          findsOneWidget,
        );
        expect(find.text('Copied to clipboard'), findsNothing);
      },
    );

    testWidgets('without a ScaffoldMessenger it still copies, silently', (
      tester,
    ) async {
      String? copied;
      mockPlatform(tester, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      late BuildContext context;
      await tester.pumpWidget(
        Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      );

      await safeCopyToClipboard(context, 'quiet');

      expect(copied, 'quiet');
    });
  });
}
```

已用 Flutter 3.47.1 原始碼確認：mock handler 拋出 `PlatformException` 時，`TestDefaultBinaryMessenger.setMockMethodCallHandler` 會把它編碼成 error envelope，`Clipboard.setData` 的呼叫端因此真的會收到 `PlatformException`。所以測試 2 可以證偽：如果實作沒有 `try`，會出現未捕捉的 async error，測試就會失敗。

#### Step 2：確認 Red

```bash
rtk flutter test test/utils/clipboard_utils_test.dart
```

預期：import 的檔案不存在，測試檔載入失敗。

#### Step 3：實作

建立 `lib/src/utils/clipboard_utils.dart`：

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Copies [text] to the clipboard and reports the outcome in a SnackBar.
///
/// A clipboard that is unavailable (headless or restricted platforms) shows
/// a failure SnackBar instead of throwing. With no [ScaffoldMessenger] above
/// [context] the copy still happens, just without feedback.
Future<void> safeCopyToClipboard(BuildContext context, String text) async {
  // Looked up before the await: context may be unmounted once it returns.
  final messenger = ScaffoldMessenger.maybeOf(context);
  var message = 'Copied to clipboard';
  try {
    await Clipboard.setData(ClipboardData(text: text));
  } on Exception {
    message = 'Copy failed — clipboard unavailable';
  }
  messenger?.showSnackBar(SnackBar(content: Text(message)));
}
```

`on Exception` 只接 `PlatformException`／`MissingPluginException` 這類例外，不接 `Error`（規格 §2.3、style guide §6.1）。捕捉後會顯示失敗提示，不算吞錯。

#### Step 4：確認 Green 並格式化

```bash
rtk dart format lib/src/utils/clipboard_utils.dart test/utils/clipboard_utils_test.dart
rtk flutter test test/utils/clipboard_utils_test.dart
```

預期：3 個測試全部通過。

---

### Task 2 `[快/便宜]`：抽出 `formatHeaders`

**寫入路徑**：`test/utils/network_formatters_test.dart`、`lib/src/utils/network_formatters.dart`

#### Step 1：先釘住既有輸出（characterization，預期直接通過）

在 `group('buildPlainText redaction', ...)` 結束之後插入：

```dart
  group('buildPlainText headers block', () {
    test('writes one line per header and (none) when empty', () {
      final entry = NetworkEntry(
        method: 'GET',
        url: 'https://api.test/items',
        requestHeaders: {
          'Accept': 'application/json',
          'Authorization': 'Bearer secret',
        },
        timestamp: fixedTime,
      );
      final text = buildPlainText(entry);
      expect(
        text,
        contains(
          '\n=== Request Headers ===\n'
          'Accept: application/json\n'
          'Authorization: ••••\n'
          '\n=== Response Headers ===\n'
          '(none)',
        ),
      );
      expect(text, endsWith('=== Response Headers ===\n(none)'));
    });
  });
```

```bash
rtk flutter test test/utils/network_formatters_test.dart
```

預期：**在現行程式碼上通過**。它是重構前的基準，驗收 #14 由它負責守住。

#### Step 2：寫 `formatHeaders` 測試（Red）

接在上一個 group 之後：

```dart
  group('formatHeaders', () {
    test('one key: value line per header, in order, no trailing newline', () {
      expect(
        formatHeaders({
          'Content-Type': 'application/json',
          'X-Ids': [1, 2],
        }),
        'Content-Type: application/json\nX-Ids: [1, 2]',
      );
    });

    test('masks sensitive values unless redact is false', () {
      final headers = {'Authorization': 'Bearer secret', 'Set-Cookie': 'sid=1'};
      expect(formatHeaders(headers), 'Authorization: ••••\nSet-Cookie: ••••');
      expect(
        formatHeaders(headers, redact: false),
        'Authorization: Bearer secret\nSet-Cookie: sid=1',
      );
    });
  });
```

```bash
rtk flutter test test/utils/network_formatters_test.dart
```

預期：找不到 `formatHeaders`，編譯失敗。

#### Step 3：實作

在 `void _writeHeaders(` 之前插入：

```dart
/// Formats [headers] as `key: value` lines joined by `\n`, with no trailing
/// newline, keeping the original key order and casing.
///
/// When [redact] is true (the secure default), sensitive headers (see
/// [redactHeaders]) are masked first.
String formatHeaders(Map<String, dynamic> headers, {bool redact = true}) {
  final shown = redact ? redactHeaders(headers) : headers;
  return shown.entries.map((h) => '${h.key}: ${h.value}').join('\n');
}
```

並把 `_writeHeaders` 結尾的這兩行：

```dart
  final shown = redact ? redactHeaders(headers) : headers;
  shown.forEach((k, v) => b.writeln('$k: $v'));
```

改成：

```dart
  b.writeln(formatHeaders(headers, redact: redact));
```

`headers` 是參數，經過前面 `if (headers == null || headers.isEmpty) return` 的檢查後，型別已提升為非 null。原本每行 `writeln` 一次（每行結尾都有 `\n`），改寫後是 `join('\n')` 再 `writeln` 一次，輸出位元組完全相同。

#### Step 4：確認 Green 並格式化

```bash
rtk dart format lib/src/utils/network_formatters.dart test/utils/network_formatters_test.dart
rtk flutter test test/utils/network_formatters_test.dart
```

預期：該檔全部通過，包含 Step 1 的 characterization 測試。

---

### Task 3 🛑 煞車：公開 `rawJson`

**寫入路徑**：`lib/src/ui/widgets/json_tree_viewer.dart`（±3 行，主進程直接改）

**煞車條件**：單檔 ≤ 20 行，且無公共 API 變更。這裡的「公共 API」指 **barrel 匯出**（`lib/flutter_inspector_kit.dart`）。`rawJson` 改名後會變成 library 層級的 public 函式，但 `json_tree_viewer.dart` 不在 barrel 裡，宿主 App 無法 import，所以仍符合煞車條件。

1. 第 71 行的 doc 開頭：

   ```dart
   /// Re-encodes [value] as indented JSON for the raw view. Values that are not
   ```

   改成：

   ```dart
   /// Re-encodes [value] as indented JSON for the raw view and for the Log
   /// detail `Copy Data` button, so the two never disagree. Values that are not
   ```

   （若 `dart format` 重新換行，以格式化結果為準。）
2. 第 78 行 `String _rawJson(Object? value) {` 改成 `String rawJson(Object? value) {`。
3. 第 319 行 `_rawJson(widget.data),` 改成 `rawJson(widget.data),`。

這裡只有同一個檔案內的 2 處引用。有 Serena 時用 `rename_symbol`（一次原子完成）；沒有的話用兩次 Edit 也可以：兩次 Edit 之間檔案會暫時無法編譯，但批次 1 裡其他 task 的編譯範圍都不含這個檔案。

```bash
rtk dart format lib/src/ui/widgets/json_tree_viewer.dart
rtk flutter test test/ui/widgets/json_tree_viewer_test.dart
```

預期：全部通過。既有的 3 個 raw view 測試（切換、非 JSON 值、循環參照）已涵蓋這個函式的行為。

---

### Task 4 `[標準]`：`DetailSection.copyText` 與 `DetailCopyButton`

**寫入路徑**：`test/ui/widgets/detail_section_test.dart`（新）、`lib/src/ui/widgets/detail_section.dart`
**依賴**：Task 1

#### Step 1：寫測試（Red）

建立 `test/ui/widgets/detail_section_test.dart`：

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inspector_kit/src/ui/theme/theme.dart';
import 'package:flutter_inspector_kit/src/ui/widgets/detail_section.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(DetailSection section) =>
      MaterialApp(home: Scaffold(body: section));

  group('DetailSection copy button', () {
    testWidgets('no copyText means no copy button', (tester) async {
      await tester.pumpWidget(
        host(const DetailSection(title: 'Body', child: Text('x'))),
      );

      expect(find.text('Body'), findsOneWidget);
      expect(find.byIcon(Icons.copy), findsNothing);
    });

    testWidgets(
      'copyText adds a Copy <title> button after trailing, read only on tap',
      (tester) async {
        String? copied;
        final messenger = tester.binding.defaultBinaryMessenger
          ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = (call.arguments as Map)['text'] as String?;
            }
            return null;
          });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        var reads = 0;

        await tester.pumpWidget(
          host(
            DetailSection(
              title: 'Body',
              trailing: const Text('toggle'),
              copyText: () {
                reads++;
                return 'payload';
              },
              child: const Text('x'),
            ),
          ),
        );

        final copy = find.byTooltip('Copy Body');
        expect(copy, findsOneWidget);
        // Copy sits right of trailing, the same spot in every section.
        expect(
          tester.getCenter(copy).dx,
          greaterThan(tester.getCenter(find.text('toggle')).dx),
        );
        // Building must not pay for the text.
        expect(reads, 0);

        await tester.tap(copy);
        await tester.pumpAndSettle();

        expect(reads, 1);
        expect(copied, 'payload');
      },
    );

    testWidgets('title row with the widest Log toggle fits 320 dp', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Mirrors LogDetailView: same list padding, same raw-mode toggle.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              padding: ThemePadding.paddingAll12,
              children: [
                DetailSection(
                  title: 'Stack Trace',
                  trailing: TextButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.unfold_less),
                    label: const Text('Show concise'),
                  ),
                  copyText: () => 'trace',
                  child: const Text('x'),
                ),
              ],
            ),
          ),
        ),
      );

      // Measured margin under the test font is 0.8 dp (plan §1.4).
      expect(tester.takeException(), isNull);
      // 48 dp is the a11y tap-target floor: overflow is never fixed by
      // shrinking it.
      expect(tester.getSize(find.byType(IconButton)).width, 48);
    });
  });
}
```

第 3 個測試的 trailing 和 `LogDetailView` raw 模式的切換鈕完全相同（`Icons.unfold_less` 加上 `Show concise`，也就是最寬的那個 label），外層的 `ListView(padding: ThemePadding.paddingAll12)` 也一樣，所以可用寬度同樣是 272 dp。這個 widget 以前一律在 T6 測，現在移到唯一能改 `detail_section.dart` 的 T4：測試失敗時，修正它的 task 和偵測到問題的 task 是同一個。

```bash
rtk flutter test test/ui/widgets/detail_section_test.dart
```

預期：`copyText` 參數不存在，編譯失敗。

#### Step 2：實作

`detail_section.dart` 的 import 區塊改成：

```dart
import 'package:flutter/material.dart';

import '../../utils/clipboard_utils.dart';
import '../theme/theme.dart';
```

把 `DetailSection` 整個 class 換成下面這段，並在它之後、`DetailKeyValueRow` 之前插入 `DetailCopyButton`（`DetailKeyValueRow` 不動）：

```dart
/// A standard card container for sections in detail views.
///
/// The title always sits in an [Expanded], so the section needs a bounded
/// width (a [ListView] or a finite-width [Column], as every caller has).
class DetailSection extends StatelessWidget {
  const DetailSection({
    required this.title,
    required this.child,
    this.trailing,
    this.copyText,
    super.key,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  /// Produces the text the title row's copy button puts on the clipboard;
  /// null hides the button. Read on tap only, so build never pays for it.
  final ValueGetter<String>? copyText;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: ThemeSize.space12),
      child: Padding(
        padding: ThemePadding.paddingAll12,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                ?trailing,
                if (copyText case final copy?)
                  DetailCopyButton(title: title, copyText: copy),
              ],
            ),
            const SizedBox(height: ThemeSize.space8),
            child,
          ],
        ),
      ),
    );
  }
}

/// Copy button for a detail-view heading. Its `Copy <title>` tooltip is also
/// the screen-reader label.
class DetailCopyButton extends StatelessWidget {
  const DetailCopyButton({
    required this.title,
    required this.copyText,
    super.key,
  });

  final String title;
  final ValueGetter<String> copyText;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Copy $title',
      iconSize: ThemeSize.size18,
      icon: const Icon(Icons.copy),
      onPressed: () => safeCopyToClipboard(context, copyText()),
    );
  }
}
```

補充：

- `ValueGetter` 經由 `material.dart` → `widgets.dart` → `framework.dart` 匯出（已在 SDK 原始碼確認），不需要另外 import foundation。
- `?trailing` 與 `if (x case final y?)` 的語法已在 Dart 3.13.1 用 `dart analyze` 驗證，沒有問題。pubspec 的 SDK 下限是 `^3.10.1`，支援這兩種語法。

Edit 順序：先改 import，這時只會有 unused import 警告，仍可編譯；再一次換掉 `DetailSection` class 並插入 `DetailCopyButton`。

#### Step 2b：溢位備案（只在出現 RenderFlex overflow 時套用）

**觸發條件**：Step 3 的 `title row with the widest Log toggle fits 320 dp` 失敗，或 T6 的 `stack trace title row integrates at 320 dp in raw mode` 失敗，且原因是 RenderFlex overflow。以實測數據來看，現況不會觸發，因為測試字型下還有 0.8 dp 的餘裕。**負責的 task：T4。** 若 T6 在執行時才觸發，T6 不可以自己改 `detail_section.dart`，必須停下來回報，由主進程退回 T4 套用。

**做法**：把 `DetailSection` 標題列的 `Row` 包進 `LayoutBuilder`，替 `trailing` 設一個「扣掉複製鈕之後」的最大寬度。`TextButton.icon` 內部是 `Row(mainAxisSize: min, children: [icon, Flexible(child: label)])`（已在 Flutter 3.47.1 的 `_TextButtonWithIconChild.build` 原始碼確認），所以 label 被限寬時會換行，而不會溢出。複製鈕永遠保留完整的 48 dp：

```dart
            LayoutBuilder(
              builder: (context, constraints) => Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  if (trailing case final t?)
                    ConstrainedBox(
                      // Copy keeps its full tap target; the label wraps.
                      constraints: BoxConstraints(
                        maxWidth:
                            constraints.maxWidth -
                            (copyText == null ? 0 : kMinInteractiveDimension),
                      ),
                      child: t,
                    ),
                  if (copyText case final copy?)
                    DetailCopyButton(title: title, copyText: copy),
                ],
              ),
            ),
```

不預先套用的理由：依實測寬度，這個上限在目前的情況下都不會生效，但 `LayoutBuilder` 會讓每個區塊多一次版面計算。也不採用 `Flexible(child: trailing)`：`Flexible` 會和標題的 `Expanded` 依 flex 平分剩餘空間，320 dp、Roboto ×1.0 時會把原本放得下的 142 dp 切換鈕壓到 112 dp，讓它在不需要的時候也換行。

#### Step 3：確認 Green，並確認既有使用端不受影響

```bash
rtk dart format lib/src/ui/widgets/detail_section.dart test/ui/widgets/detail_section_test.dart
rtk flutter test test/ui/
```

預期：新的 3 個測試通過；`test/ui/` 下既有測試全部通過。範圍要涵蓋整個 `test/ui/`，不能只跑 `test/ui/tabs/`：`test/ui/dashboard/renderflex_badge_test.dart` 也會渲染 `LogDetailView`，而 navigator、log、network detail 的測試都在 `test/ui/tabs/` 下。

---

### Task 5 `[標準]`：`NetworkDetailView` 接上複製

**寫入路徑**：`test/ui/tabs/network_detail_view_test.dart`、`lib/src/ui/dashboard/tabs/network/network_detail_view.dart`
**依賴**：Task 2、Task 4

#### Step 1：讓 `pumpView` 接受選用參數

原本的寫法：

```dart
  Future<void> pumpView(WidgetTester tester, NetworkEntry entry) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(home: NetworkDetailView(entry: entry)));
  }
```

改成下面這樣（既有呼叫端都不必改）：

```dart
  Future<void> pumpView(
    WidgetTester tester,
    NetworkEntry entry, {
    bool redactSensitiveData = true,
    FlutterInspector? inspector,
  }) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: NetworkDetailView(
          entry: entry,
          redactSensitiveData: redactSensitiveData,
          inspector: inspector,
        ),
      ),
    );
  }

  /// Records every `Clipboard.setData` text; call the result for the latest.
  String? Function() captureClipboard(WidgetTester tester) {
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    return () => copied;
  }
```

#### Step 2：寫測試（Red）

在 `group('NetworkDetailView — Response Preview (T14)', ...)` 結束之後、`main()` 的右大括號之前（也就是 `class _Data` 之前）加入：

```dart
  group('NetworkDetailView — section copy (§P35)', () {
    NetworkEntry withSecrets() => NetworkEntry(
      method: 'POST',
      url: 'https://api.test/users?page=2',
      statusCode: 201,
      requestHeaders: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer secret',
      },
      requestBody: '{"name":"x"}',
      responseHeaders: {
        'content-type': 'application/json',
        'Set-Cookie': 'sid=abc',
      },
      responseBody: '{"id":1}',
      isComplete: true,
      timestamp: t,
    );

    Future<void> copy(WidgetTester tester, String section) async {
      await tester.tap(find.byTooltip('Copy $section'));
      await tester.pumpAndSettle();
    }

    testWidgets('only header and body sections offer a copy button', (
      tester,
    ) async {
      await pumpView(tester, withSecrets());

      for (final section in [
        'Request Headers',
        'Request Body',
        'Response Headers',
        'Response Body',
      ]) {
        expect(find.byTooltip('Copy $section'), findsOneWidget);
      }
      expect(find.byTooltip('Copy General'), findsNothing);
      expect(find.byTooltip('Copy Query Parameters'), findsNothing);
      expect(find.byIcon(Icons.copy), findsNWidgets(4));
    });

    testWidgets('headers copy masked by default while the screen shows raw', (
      tester,
    ) async {
      final clipboard = captureClipboard(tester);
      await pumpView(tester, withSecrets());

      await copy(tester, 'Request Headers');

      expect(
        clipboard(),
        'Content-Type: application/json\nAuthorization: ••••',
      );
      expect(find.text('Copied to clipboard'), findsOneWidget);
      expect(find.text('Bearer secret'), findsOneWidget);
    });

    testWidgets('redactSensitiveData false copies raw headers', (tester) async {
      final clipboard = captureClipboard(tester);
      await pumpView(tester, withSecrets(), redactSensitiveData: false);

      await copy(tester, 'Request Headers');

      expect(
        clipboard(),
        'Content-Type: application/json\nAuthorization: Bearer secret',
      );
    });

    testWidgets('the inspector setting wins over a stale false', (
      tester,
    ) async {
      final clipboard = captureClipboard(tester);
      await pumpView(
        tester,
        withSecrets(),
        redactSensitiveData: false,
        inspector: FlutterInspector(navigatorKey: GlobalKey<NavigatorState>()),
      );

      await copy(tester, 'Request Headers');

      expect(
        clipboard(),
        'Content-Type: application/json\nAuthorization: ••••',
      );
    });

    testWidgets('response Set-Cookie is masked', (tester) async {
      final clipboard = captureClipboard(tester);
      await pumpView(tester, withSecrets());

      await copy(tester, 'Response Headers');

      expect(clipboard(), 'content-type: application/json\nSet-Cookie: ••••');
    });

    testWidgets('JSON bodies copy pretty-printed', (tester) async {
      final clipboard = captureClipboard(tester);
      await pumpView(tester, withSecrets());

      await copy(tester, 'Request Body');
      expect(clipboard(), '{\n  "name": "x"\n}');

      await copy(tester, 'Response Body');
      expect(clipboard(), '{\n  "id": 1\n}');
    });

    // prettyJson returns non-JSON input unchanged, so this test cannot tell
    // an always-prettyJson implementation apart; the JSON test above covers
    // the branch that matters. Accepted.
    testWidgets('non-JSON and truncated bodies copy verbatim', (tester) async {
      final clipboard = captureClipboard(tester);
      await pumpView(
        tester,
        NetworkEntry(
          method: 'POST',
          url: 'https://api.test/upload',
          statusCode: 200,
          requestHeaders: {'Content-Type': 'application/json'},
          requestBody: '{"a":1$kTruncatedMarker',
          responseHeaders: {'content-type': 'text/plain'},
          responseBody: 'plain body',
          isComplete: true,
          timestamp: t,
        ),
      );

      await copy(tester, 'Request Body');
      expect(clipboard(), '{"a":1$kTruncatedMarker');

      await copy(tester, 'Response Body');
      expect(clipboard(), 'plain body');
    });

    testWidgets('empty headers show (none) and no copy button', (tester) async {
      await pumpView(
        tester,
        NetworkEntry(
          method: 'GET',
          url: 'https://api.test/ping',
          requestHeaders: {},
          isComplete: true,
          timestamp: t,
        ),
      );

      expect(find.text('(none)'), findsNWidgets(2));
      expect(find.byTooltip('Copy Request Headers'), findsNothing);
      expect(find.byTooltip('Copy Response Headers'), findsNothing);
    });

    testWidgets('stack trace copy carries only the trace', (tester) async {
      final clipboard = captureClipboard(tester);
      await pumpView(
        tester,
        NetworkEntry(
          method: 'GET',
          url: 'https://api.test',
          error: 'Boom',
          errorStackTrace: '#0 foo\n#1 bar',
          isComplete: true,
          timestamp: t,
        ),
      );

      expect(find.byTooltip('Copy Exception Details'), findsNothing);
      await copy(tester, 'Stack Trace');

      expect(clipboard(), '#0 foo\n#1 bar');
    });

    testWidgets('no stack trace, no stack trace copy button', (tester) async {
      await pumpView(
        tester,
        NetworkEntry(
          method: 'GET',
          url: 'https://api.test',
          error: 'Boom',
          isComplete: true,
          timestamp: t,
        ),
      );

      expect(find.text('Exception Details'), findsOneWidget);
      expect(find.byTooltip('Copy Stack Trace'), findsNothing);
    });
  });
```

```bash
rtk flutter test test/ui/tabs/network_detail_view_test.dart
```

預期：10 個新測試中有 8 個失敗，原因是找不到 `Copy …` tooltip。`empty headers…` 與 `no stack trace…` 兩個檢查「不應出現按鈕」的測試會直接通過，屬於守門測試。既有測試全部維持通過。

#### Step 3：實作（5 處 Edit，依序執行，每一步都能編譯）

順序是「先加定義、再加使用」：第 1 步插入的 `_headersCopy` 暫時沒人使用，只會出現 `unused_element` 警告，仍可編譯；第 2–3 步開始使用它；第 4、5 步各自獨立。

1. 在 `bool _hasBody(String? body) => ...` 之前插入：

   ```dart
     /// Null for absent headers: copying the `(none)` placeholder would only
     /// overwrite whatever the user already had on the clipboard.
     ValueGetter<String>? _headersCopy(Map<String, dynamic>? headers) =>
         headers == null || headers.isEmpty
         ? null
         : () => formatHeaders(headers, redact: redactSensitiveData);
   ```

   這裡一定要讀 getter `redactSensitiveData`，不能讀 `_redactParam`（規格 §2.2）。`headers` 是沒有被重新賦值的參數，所以在 closure 內仍保有非 null 的型別提升（已用 `dart analyze` 驗證）。

2. Request Headers 區塊：

   ```dart
             DetailSection(
               title: 'Request Headers',
               copyText: _headersCopy(entry.requestHeaders),
               child: KeyValueTable(data: entry.requestHeaders),
             ),
   ```

3. Response Headers 區塊：

   ```dart
             DetailSection(
               title: 'Response Headers',
               copyText: _headersCopy(entry.responseHeaders),
               child: KeyValueTable(data: entry.responseHeaders),
             ),
   ```

4. `_bodySection` 在 `title: title,` 之後加一行：

   ```dart
         copyText: () => isJson ? prettyJson(body) : body,
   ```

   這和 SelectableText 退回路徑用的是同一條運算式，與 `buildPlainText` 的 body 規則一致。`prettyJson` 解析失敗時會退回原文，所以截斷標記會原樣保留。

5. `_exceptionDetailsSection` 裡從 `if (entry.errorStackTrace != null &&` 開始到該 spread 結尾的 `],` 為止，整段換成：

   ```dart
             if (entry.errorStackTrace case final stackTrace?
                 when stackTrace.isNotEmpty) ...[
               const SizedBox(height: ThemeSize.space12),
               Row(
                 children: [
                   Expanded(
                     child: Text(
                       'Stack Trace',
                       style: Theme.of(context).textTheme.bodySmall?.copyWith(
                         fontWeight: FontWeight.w600,
                       ),
                     ),
                   ),
                   DetailCopyButton(
                     title: 'Stack Trace',
                     copyText: () => stackTrace,
                   ),
                 ],
               ),
               const SizedBox(height: ThemeSize.space8),
               Container(
                 width: double.infinity,
                 padding: ThemePadding.paddingAll8,
                 decoration: BoxDecoration(
                   color: Theme.of(context).colorScheme.surfaceContainerHighest,
                   borderRadius: BorderRadius.circular(ThemeSize.radius4),
                 ),
                 child: SelectableText(
                   stackTrace,
                   style: ThemeTextStyle.monospaceStyle,
                 ),
               ),
             ],
   ```

   `build()` 裡決定是否顯示 Exception Details 的條件（第 118–121 行）不在本次範圍內，不要動。

既有 import（`network_formatters.dart`、`detail_section.dart`）已經足夠，不需要新增。

#### Step 4：確認 Green 並格式化

```bash
rtk dart format lib/src/ui/dashboard/tabs/network/network_detail_view.dart test/ui/tabs/network_detail_view_test.dart
rtk flutter test test/ui/tabs/network_detail_view_test.dart
```

預期：該檔全部通過。

---

### Task 6 `[標準]`：`LogDetailView` 接上複製

**寫入路徑**：`test/ui/tabs/log_detail_view_test.dart`、`lib/src/ui/dashboard/tabs/console/log_detail_view.dart`
**依賴**：Task 3、Task 4、Task 5（T5 完成後才開始：兩者的編譯範圍重疊，見 §3）

#### Step 1：寫測試（Red）

在 import 區塊中，`log_detail_view.dart` 那一行之後加入：

```dart
import 'package:flutter_inspector_kit/src/utils/log_formatters.dart';
```

在 `minimalEntry()` 之後加入 `captureClipboard`。內容與 Task 5 Step 1 的同名 helper 完全相同；兩份測試檔各自保留一份，沿用 repo 慣例的測試內 helper，不另外抽共用檔：

```dart
  /// Records every `Clipboard.setData` text; call the result for the latest.
  String? Function() captureClipboard(WidgetTester tester) {
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    return () => copied;
  }
```

在 `group('LogDetailView — data tree', ...)` 之後、`main()` 的右大括號之前加入：

```dart
  group('LogDetailView — section copy (§P35)', () {
    const stack =
        '#0  main (file:///lib/main.dart:10:5)\n'
        '<asynchronous suspension>\n'
        '#1  runApp';

    LogEntry stackEntry() => LogEntry(
      message: 'boom',
      level: LogLevel.error,
      stackTrace: stack,
      timestamp: t,
    );

    testWidgets('stack trace copy follows the concise/raw toggle', (
      tester,
    ) async {
      final clipboard = captureClipboard(tester);
      await tester.pumpWidget(
        MaterialApp(home: LogDetailView(entry: stackEntry())),
      );
      final copy = find.byTooltip('Copy Stack Trace');
      expect(copy, findsOneWidget);
      expect(find.text('Show raw'), findsOneWidget);
      // Guards the fixture: identical modes would make this test vacuous.
      expect(normalizeStackTrace(stack), isNot(stack));

      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(clipboard(), normalizeStackTrace(stack));

      await tester.tap(find.text('Show raw'));
      await tester.pumpAndSettle();
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(clipboard(), stack);
    });

    testWidgets('stack trace title row integrates at 320 dp in raw mode', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(home: LogDetailView(entry: stackEntry())),
      );
      await tester.tap(find.text('Show raw'));
      await tester.pumpAndSettle();

      // The width budget is asserted in detail_section_test; this only
      // checks the real view wires the same widest toggle next to copy.
      expect(find.text('Show concise'), findsOneWidget);
      expect(find.byTooltip('Copy Stack Trace'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('data copy is the raw JSON view, non-JSON values included', (
      tester,
    ) async {
      final clipboard = captureClipboard(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: LogDetailView(
            entry: LogEntry(
              message: 'm',
              level: LogLevel.info,
              data: {
                'user': {'id': 1},
                'at': DateTime(2026, 6, 20, 10, 30),
              },
              timestamp: t,
            ),
          ),
        ),
      );

      await tester.tap(find.byTooltip('Copy Data'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        clipboard(),
        '{\n'
        '  "user": {\n'
        '    "id": 1\n'
        '  },\n'
        '  "at": "2026-06-20 10:30:00.000"\n'
        '}',
      );
      // Same text the JsonTreeViewer raw view shows.
      await tester.tap(find.text('Show raw'));
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (w) => w is SelectableText && w.data == clipboard(),
        ),
        findsOneWidget,
      );
    });

    testWidgets('null or empty data offers no copy button', (tester) async {
      for (final data in [null, <String, dynamic>{}]) {
        await tester.pumpWidget(
          MaterialApp(
            home: LogDetailView(
              entry: LogEntry(
                message: 'm',
                level: LogLevel.info,
                data: data,
                timestamp: t,
              ),
            ),
          ),
        );

        expect(find.text('(no data)'), findsOneWidget);
        expect(find.byTooltip('Copy Data'), findsNothing);
      }
    });
  });
```

補充：

- 預期的 JSON 字串（含 `DateTime` 轉成 `"2026-06-20 10:30:00.000"`）已用 `JsonEncoder.withIndent('  ', (o) => o.toString())` 實際跑過確認。
- 320 dp 的版面預算由 T4 的 `detail_section_test.dart` 負責。這裡只是薄薄的整合檢查，確認真實的 `LogDetailView` 在 raw 模式下用的是同一個最寬切換鈕，並且和複製鈕並排。若這個測試因 RenderFlex overflow 失敗、T4 的測試卻通過，代表 `LogDetailView` 的 trailing 和 T4 的複本已經不一致：**T6 不改 `detail_section.dart`**，停下來回報，由主進程依 Task 4 Step 2b 處理。
- `stackEntry` 沒有 data，所以畫面上只有 Stack Trace 的切換鈕會顯示「Show raw」。資料測試的 entry 沒有 stack trace，所以「Show raw」只來自 `JsonTreeViewer`。兩邊的 finder 都只會找到一個。

```bash
rtk flutter test test/ui/tabs/log_detail_view_test.dart
```

預期：4 個新測試中有 3 個失敗；`null or empty data…` 是守門測試，會直接通過。既有測試全部維持通過。

#### Step 2：實作

1. `_stackTraceSection` 的 `DetailSection(...)` 在 `trailing: TextButton.icon(...),` 之後加一行：

   ```dart
         copyText: () => displayedStackTrace,
   ```

   `displayedStackTrace` 本來就在 `build` 時依 `_isConcise` 計算，而 `setState` 會重建 closure，所以複製到的一定是當下畫面上顯示的版本。

2. `_dataSection` 整段換成：

   ```dart
     Widget _dataSection(BuildContext context) {
       final data = widget.entry.data;
       return DetailSection(
         title: 'Data',
         // An empty section has nothing worth replacing the clipboard with.
         copyText: data == null || data.isEmpty ? null : () => rawJson(data),
         child: JsonTreeViewer(data, emptyLabel: '(no data)'),
       );
     }
   ```

`json_tree_viewer.dart` 已經 import，不需要新增。

#### Step 3：確認 Green 並格式化

```bash
rtk dart format lib/src/ui/dashboard/tabs/console/log_detail_view.dart test/ui/tabs/log_detail_view_test.dart
rtk flutter test test/ui/tabs/log_detail_view_test.dart
```

預期：該檔全部通過。

---

### Task 7 🛑 煞車：同步檔案索引

**寫入路徑**：`docs/architecture/file-reference.md`（±4 行，主進程直接改）

1. 「5. 無狀態工具層」表格中，在 `agent_prompt.dart` 那一列之後新增：

   ```markdown
   | [`lib/src/utils/clipboard_utils.dart`](../../lib/src/utils/clipboard_utils.dart) | `safeCopyToClipboard()` | **[新增]** 寫入剪貼簿並以 SnackBar 回報結果；剪貼簿不可用時顯示失敗提示而不拋例外。供 detail view 區塊複製鈕使用。 |
   ```

2. `network_formatters.dart` 那一列的說明改成：`提供網絡格式化功能，包含 `buildCurl` 產生 cURL 指令、`prettyJson` 縮排工具與 `formatHeaders`（可遮蔽的 `key: value` 行）。`
3. `json_tree_viewer.dart` 那一列：關鍵符號欄加上 `<br>`rawJson()``，說明結尾加上 `；`rawJson` 同時供 Log `Copy Data` 重用。`
4. `detail_section.dart` 那一列：關鍵符號欄加上 `<br>`DetailCopyButton``，說明改成 `共用的詳細資訊卡片與鍵值佈局組件；`copyText` 提供標題列的區塊複製鈕。`

---

### Task 8：全套驗證（主進程）

```bash
rtk dart format --output=none --set-exit-if-changed lib/src/utils/clipboard_utils.dart lib/src/utils/network_formatters.dart lib/src/ui/widgets/json_tree_viewer.dart lib/src/ui/widgets/detail_section.dart lib/src/ui/dashboard/tabs/network/network_detail_view.dart lib/src/ui/dashboard/tabs/console/log_detail_view.dart test/utils/clipboard_utils_test.dart test/utils/network_formatters_test.dart test/ui/widgets/detail_section_test.dart test/ui/tabs/network_detail_view_test.dart test/ui/tabs/log_detail_view_test.dart
rtk flutter test
rtk flutter analyze lib/ test/
```

預期：

- format 檢查的 exit code 為 0。
- `flutter test` 全綠，共 **1028** 個測試（1005 + 23）。
- `flutter analyze lib/ test/` 仍然只有既有的 7 個 info（6 個 `deprecated_member_use`、1 個 `share_text_web.dart:15`），沒有新增。

---

## 4. 驗收條件對照

| 規格驗收 # | 守護的測試 |
|:---:|:---|
| 1 | `only header and body sections offer a copy button` |
| 2 | `headers copy masked by default while the screen shows raw` |
| 3 | `redactSensitiveData false copies raw headers` |
| 4 | `the inspector setting wins over a stale false` |
| 5 | `response Set-Cookie is masked` |
| 6 | `JSON bodies copy pretty-printed`、`non-JSON and truncated bodies copy verbatim` |
| 7 | `empty headers show (none) and no copy button` |
| 8 | `stack trace copy carries only the trace`、`no stack trace, no stack trace copy button` |
| 9 | `stack trace copy follows the concise/raw toggle` |
| 10 | `data copy is the raw JSON view, non-JSON values included`、`null or empty data offers no copy button` |
| 11 | `detail_section_test.dart` › `title row with the widest Log toggle fits 320 dp`（版面預算），以及 `log_detail_view_test.dart` › `stack trace title row integrates at 320 dp in raw mode`（整合檢查） |
| 12 | `clipboard_utils_test.dart` › `an unavailable clipboard shows a failure SnackBar instead of throwing` |
| 13 | 既有的 network／log detail view 選單測試（不修改） |
| 14 | `buildPlainText headers block` › `writes one line per header and (none) when empty`（新增的 characterization 測試），加上既有 `network_formatters_test.dart` |
| 15 | Task 8 |

---

## 5. 執行方式選擇

1. **Subagent-Driven，分批執行（建議）**
   - 並行判準是**編譯範圍不重疊**，不只是寫入路徑不重疊（見 §3）。
   - 批次 1：T1、T2 分別派給兩個 `[快/便宜]` subagent 並行，T3 由主進程同時原地完成（符合煞車條件）。三者的編譯範圍已確認互不重疊。
   - 批次 2：T4 派給 `[標準]` subagent。
   - 批次 3：T5 → T6 **序列**，各派一個 `[標準]` subagent。寫入路徑雖然不重疊，但兩者的測試都會經由 `core/flutter_inspector.dart` 一起編譯兩個 detail view。
   - 批次 4：T7 由主進程原地完成（煞車），T8 由主進程執行，之後交給 verifier 做兩階段驗收。
   - 每個 subagent 回報時，都要附上 Red 與 Green 的測試輸出。
2. **Parallel Session（不建議）**
   - 依賴鏈 T1 → T4 → T5 → T6 是序列的。真正能並行的只有批次 1，而且只有幾分鐘。另開 session／worktree 的成本高於省下的時間。
3. **主進程全程原地執行**
   - 總改動約 690 行，其中約 610 行是測試，涉及 12 個檔案，而且每段程式碼在計畫裡都已完整寫好。也可以照 T1 → T8 依序直接完成，省掉派發開銷。

---

## 6. 範圍外（交接備忘）

- AppBar 選單既有的 7 處 `Clipboard.setData` 以及其他模組的剪貼簿呼叫，是否改走 `safeCopyToClipboard`：另案處理（規格 §3）。
- README 與 CHANGELOG：依專案慣例，在 release commit 統一更新。
- CLAUDE.md 第 3 節寫的測試數（981）已過時，實測是 1005。是否更新由使用者決定，本計畫不動。
- `docs/brainstorm/2026-11-18-features-brainstorm.md` §P35 的狀態標記：PR merge 之後再處理。
