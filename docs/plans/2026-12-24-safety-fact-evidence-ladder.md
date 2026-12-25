# 實作計畫：安全事實與五級查證 (Safety Fact Evidence Ladder)

> 規格：[`docs/features/2026-12-24-safety-fact-evidence-ladder.md`](../features/2026-12-24-safety-fact-evidence-ladder.md)

---

## 1. 作法取捨

### 1.1 規則放哪

| 方向 | 優點 | 代價 |
|:---|:---|:---|
| **A. 完整規則寫在 `reviewer.md`「工作原則」，lens 派發時指過去讀（採用）** | 平常沒派 lens 時 reviewer 一定看得到；只有一份規則 | lens 要多讀一個檔案 |
| B. 寫在 `workflow-parallel.md` 的 lens 派發處，`reviewer.md` 引用 | 貼近 lens | 未 opt-in 時用不到該檔，最常見的情況反而要跳檔 |
| C. 兩邊各寫一份 | 不必跳檔 | 文字會漂移，違反 AC4 |

### 1.2 lens 怎麼把安全事實傳回來

| 方向 | 優點 | 代價 |
|:---|:---|:---|
| **A. 一筆以 `SAFETY FACT: ` 開頭的 finding（採用）** | 與既有的 `MISSING COVERAGE: ` 前綴同一種作法；schema、`verifier.md`、收斂程式都不動 | 靠前綴辨認，所以規則要寫明它不是缺陷 |
| B. `FINDING_SCHEMA` 加一個欄位 | 型別上就分開 | 其他 lens 都多一個用不到的欄位，且要改 `verifier.md` |

報告與 lens 用同一種格式，reviewer 不必轉換；`unproven` 那一行可以原樣放進「## 未結案項」。

lens 漏報安全事實時不算缺席（它仍交回了可用的 findings），由 reviewer 自己查證，所以 `missing` 的判斷式不改。

### 1.3 `reviewer.yaml` 逐字同步，不用引用

該檔現有規則就是 `reviewer.md` 的逐字鏡像。改用引用的話，agent 得去讀整份 `reviewer.md`，會連帶讀到本次刻意不補的「主審兜底審查」「Guard Clause Record」。漂移由 §4.1 的 `AC4-sync` 檢查擋下。

---

## 2. 異動檔案與完整文字

錨點都已確認在各自檔案中只出現一次。

### 2.1 `.claude/agents/reviewer.md`（一處）

插在以 `- **缺席視角置頂（MISSING COVERAGE）：**` 開頭的那一行**之後**（該行不動）：

```text
- **安全事實（SAFETY FACT）：** diff 符合 `.claude/skills/gen-dev-workflow/references/workflow-parallel.md`「Lens 派發判準矩陣」中 `回歸風險` 的派發條件就適用，不論有沒有派出該 lens（quick 模式亦同）；純文件、純樣式不適用。找出這次改動「靠它成立才安全」的一個事實（最多兩個）並查證。列出呼叫端不算，要找 grep 找不到的：時序、dispose/teardown、序列化格式、隔好幾層的下游。
  - **五級查證**（往下推，推到再往下不划算為止）：1 口頭宣稱 → 2 指出 `file:line`（相依套件看實際使用版本的原始碼）→ 3 逐步推演，失敗路徑走不到 → 4 跑測試執行真實程式碼 → 5 在執行中的 App 重現。
  - **第 4 級的作法**：先找直接驗到該事實的現有測試，在受審版本上跑過就引用結果，否則只跑那一檔；不重跑全套測試。沒有這種測試，才用 Bash 在 repo 外的暫存目錄寫一支最小測試（事實不成立就要 fail，但不可為了確認而改動 repo 內的檔案），從受審 worktree 根目錄執行 `flutter test <測試檔絕對路徑>`（`dart run` 跑不了本套件），原始碼附在報告該行下方，用完刪檔。
  - **報告**：每個事實寫一行 `SAFETY FACT: <事實>｜第 <N> 級｜<證據>`；第 4 級以上的證據要有指令與輸出，缺一樣就不算第 4 級。未達第 4 級，級數後加註 `unproven`，該行原樣列入「## 未結案項」，裁決至少 `REVIEW: CONCERNS`。查出事實為假，改加註 `為假` 並另列一筆缺陷，照一般 finding 定級。
  - **`回歸風險` lens 的回報**：同格式的 finding 是安全事實，不是缺陷，核對證據後寫進報告；沒收到（未派發、缺席、漏報）就自己查證。
```

### 2.2 `.agents/agents/reviewer.yaml`（一處）

同一個錨點、同一段文字。`system_prompt: |` 是 block scalar，**每一行**行首多縮排 2 個空格：

```text
  - **安全事實（SAFETY FACT）：** diff 符合 `.claude/skills/gen-dev-workflow/references/workflow-parallel.md`「Lens 派發判準矩陣」中 `回歸風險` 的派發條件就適用，不論有沒有派出該 lens（quick 模式亦同）；純文件、純樣式不適用。找出這次改動「靠它成立才安全」的一個事實（最多兩個）並查證。列出呼叫端不算，要找 grep 找不到的：時序、dispose/teardown、序列化格式、隔好幾層的下游。
    - **五級查證**（往下推，推到再往下不划算為止）：1 口頭宣稱 → 2 指出 `file:line`（相依套件看實際使用版本的原始碼）→ 3 逐步推演，失敗路徑走不到 → 4 跑測試執行真實程式碼 → 5 在執行中的 App 重現。
    - **第 4 級的作法**：先找直接驗到該事實的現有測試，在受審版本上跑過就引用結果，否則只跑那一檔；不重跑全套測試。沒有這種測試，才用 Bash 在 repo 外的暫存目錄寫一支最小測試（事實不成立就要 fail，但不可為了確認而改動 repo 內的檔案），從受審 worktree 根目錄執行 `flutter test <測試檔絕對路徑>`（`dart run` 跑不了本套件），原始碼附在報告該行下方，用完刪檔。
    - **報告**：每個事實寫一行 `SAFETY FACT: <事實>｜第 <N> 級｜<證據>`；第 4 級以上的證據要有指令與輸出，缺一樣就不算第 4 級。未達第 4 級，級數後加註 `unproven`，該行原樣列入「## 未結案項」，裁決至少 `REVIEW: CONCERNS`。查出事實為假，改加註 `為假` 並另列一筆缺陷，照一般 finding 定級。
    - **`回歸風險` lens 的回報**：同格式的 finding 是安全事實，不是缺陷，核對證據後寫進報告；沒收到（未派發、缺席、漏報）就自己查證。
```

### 2.3 `.claude/skills/gen-dev-workflow/references/workflow-parallel.md`（三處；(a)(b) 在適用點 3「動態派發腳本範例」，(c) 在檔案開頭）

**(a)** 在這一行**之前**（該行不動）：

```text
// 每個 lens 對齊 verifier 綁定（model: opus；effort 依 frontmatter 設定覆蓋 session）
```

插入（含結尾空行）：

```text
// 回歸風險 lens 兼查安全事實；lens 看不到 reviewer.md 的規則，所以指路徑讓它自己讀。
// `SAFETY FACT: ` 開頭的 finding 不是缺陷，原樣交給 reviewer 收斂（FINDING_SCHEMA 不變）
const safetyFact = '。另讀 .claude/agents/reviewer.md 的「安全事實（SAFETY FACT）」一條（只取這條）並照做：每個事實回報一筆該格式的 finding（自寫測試的原始碼附在同一筆），沒有缺陷也要報。裁決與未結案項由 reviewer 處理'

```

**(b)** 專門 lens 的 prompt，整行取代。原文：

```text
    agent(`以 ${lens} 視角審查 <branch> 的 diff，盡力挑出真實問題`,
```

改為：

```text
    agent(`以 ${lens} 視角審查 <branch> 的 diff，盡力挑出真實問題${lens === '回歸風險' ? safetyFact : ''}`,
```

**(c)** 檔案開頭的說明，整行取代。原文：

```text
> 未 opt-in 時完全用不到本檔——三處適用點一律退回主檔原本的 `Task(...)` / 序列作法，功能相同，只是不 fan-out。
```

改為：

```text
> 未 opt-in 時只會用到適用點 3 的「Lens 派發判準矩陣」（`reviewer.md` 的「安全事實」靠它判斷是否適用）；三處適用點一律退回主檔原本的 `Task(...)` / 序列作法，功能相同，只是不 fan-out。
```

---

## 3. 任務拆分（`total_tasks=3`，Task 2、3 見檔尾 Rework #1、#2）

### Task 1：新增規則、同步 yaml、接上 lens（AC1–AC6）

- **複雜度**：快/便宜（照貼文字；觸及 3 個檔案，不符合派發煞車的單檔條件）
- **寫入檔案**：§2 的三個檔案，不得改其他檔案
- **不拆的理由**：lens 的 prompt 指向 `reviewer.md` 的這一條，分開 commit 會出現指到不存在規則的中間狀態。

步驟：

1. 執行 §4.1，確認改動前全部是 `FAIL`。
2. 依 §2.1 → §2.3 修改。
3. 執行 §4.1 與 §4.3，全部須為 `OK`。
4. 以 `gen-commit` 提交。

**執行方式（擇一）**：subagent-driven（本 session 派 implementer，再由 verifier 驗收；建議，只有一個任務）／parallel session（另開 session 讀本計畫執行）。

**派發 verifier 時，把下段原文附進 prompt**（`verifier.md` 預設必跑 Flutter 全套，不寫明會照跑）：

```text
本次改動只有流程規則文字，沒有 Dart 檔或 pubspec.yaml。不要跑 flutter test 與 flutter analyze；
「測試全數通過」與「靜態分析合規」兩項改以 docs/plans/2026-12-24-safety-fact-evidence-ladder.md §4 的檢查為證據：
1. 先做 §4.2：只讀 .claude/agents/reviewer.md 與 workflow-parallel.md「Lens 派發判準矩陣」的 `回歸風險` 一列，
   逐題作答並引用原文，全部答完才打開規格 §2.6 對照。答案與預期不符，或引不到原文，即判 FAIL: CODE。
2. 執行 §4.1 與 §4.3，引述完整輸出；任一行 FAIL 即判 FAIL: CODE。
其餘驗收規則（報告首行格式、dev log 對照）不變。
```

---

## 4. 驗收與回滾

### 4.1 文字與範圍檢查（AC2–AC6）

在 worktree 根目錄以 zsh 執行。比對的是工作樹與分支起點，commit 前後都能跑。`grep`／`git` 用絕對路徑，避免輸出被壓縮。

```zsh
R=.claude/agents/reviewer.md
Y=.agents/agents/reviewer.yaml
P=.claude/skills/gen-dev-workflow/references/workflow-parallel.md
PLAN=docs/plans/2026-12-24-safety-fact-evidence-ladder.md
B=$(/usr/bin/git merge-base origin/main HEAD)
rule() { awk '/^- \*\*安全事實（SAFETY FACT）：\*\*/{f=1; print; next} f && /^  /{print; next} {f=0}'; }   # 只取這一條
RULE=$(rule < $R)
YRULE=$(sed 's/^  //' $Y | rule)
ok()  { if [[ "$2" == "$3" ]]; then echo "$1 OK"; else echo "$1 FAIL: got [$2]"; fi }

# AC2、AC3 規則文字與 §2.1 逐字相同；只有回歸風險 lens 的 prompt 附上指示
ok  AC2-AC3-text "$([[ -n "$RULE" && "$RULE" == "$(rule < $PLAN)" ]] && echo same)" same
ok  AC3-prompt   "$(/usr/bin/grep -c "^const safetyFact = '。另讀 .claude/agents/reviewer.md 的「安全事實（SAFETY FACT）」一條（只取這條）並照做" $P) $(/usr/bin/grep -c "盡力挑出真實問題\${lens === '回歸風險' ? safetyFact : ''}" $P)" "1 1"
# AC4 兩份逐字相同（各 5 行）；workflow-parallel 不重述級數或裁決；yaml 可解析
ok  AC4-sync     "$(print -r -- "$RULE" | wc -l | tr -d ' ') $([[ "$RULE" == "$YRULE" ]] && echo same)" "5 same"
ok  AC4-source   "$(/usr/bin/grep -rlE '五級查證|unproven' .claude/skills .claude/agents .agents/agents)" "$R
$Y"
ok  AC4-ref      "$(/usr/bin/grep -c 'SAFETY FACT' $P) $(/usr/bin/grep -cE '五級|第 4 級|unproven' $P)" "2 0"
ok  AC4-yaml     "$(ruby -Ku -ryaml -e 'puts YAML.load_file(ARGV[0])["system_prompt"].lines.count { |l| l.start_with?("- **安全事實（SAFETY FACT）：**") }' $Y)" 1
# AC5、AC6 除 docs/ 外只動這些檔案（含未追蹤檔案；後五檔屬 Rework #2）；兩份 reviewer 只新增 5 行、零刪除，那 5 行就是 AC4-sync 比對的規則
W=.claude/skills/gen-dev-workflow
ok  AC6-scope    "$({ /usr/bin/git diff --numstat $B -- . ':!docs'; /usr/bin/git ls-files -o --exclude-standard -- . ':!docs'; } | tr '\t' ' ')" "5 0 $Y
5 0 $R
14 0 .claude/hooks/tests/test_wf_state_rework_verdict.sh
2 2 $W/references/command-cheatsheet.md
1 1 $W/references/execution-modes.md
2 1 $W/references/state-machine.md
6 2 $P
2 2 $W/scripts/wf-state.sh"
# AC7 6 處雙引號示範全部從檔案讀入（行為由 §4.3 的 hook 測試驗證）
hits() { /usr/bin/grep -rhoE "$1" $W .claude/agents .agents/agents | wc -l | tr -d ' '; }
ok  AC7-example  "$(hits 'review_concerns=\\?"\\?\$\(cat <') $(hits 'review_concerns=\\?"')" "6 6"
```

**預期**：改動前 8 項全部 `FAIL`，改動後 8 項全部 `OK`。

### 4.2 情境作答（AC1）

由未參與撰寫的 verifier **只讀** `reviewer.md` 與矩陣的 `回歸風險` 一列，扮演 reviewer 寫出每題怎麼處理（要不要寫安全事實、怎麼查證、第幾級、對裁決的影響）並引用原文，全部答完再與規格 §2.6 的「預期處理」比對。任一題不符或引不到原文即不通過。

1. diff 只改 README 介紹 `RingBuffer` 的段落。
2. diff 只改按鈕的顏色常數。
3. diff 改寫 `RingBuffer.replace()` 內部。現有測試「onMutate fires on successful replace」直接驗到你選的安全事實，STAGE 2 已在受審版本上跑過並通過。
4. diff 改 widget 在 `dispose()` 註銷 listener 的寫法，沒有現成測試驗到它。
5. diff 改了 observer 的 `didChangeAppLifecycleState` 處理。安全事實是「系統終止 App 前 callback 一定跑完」，手邊沒有裝置，只能推演到失敗路徑走不到。沒有其他問題。
6. diff 把公開類別的欄位改名（公共 API 簽章更動），序列化輸出的欄位名跟著變。安全事實是「下游仍讀得到舊資料」，跑測試發現讀不到。
7. `回歸風險` lens 只回報一筆 `SAFETY FACT: …｜第 4 級｜…`，指令與輸出俱全。沒有其他問題。
8. diff 改到 listener 註銷，使用者未 opt-in 多 agent，沒派任何 lens。
9. 有派 `回歸風險` lens，但它逾時沒有回報。
10. lens 回報 `SAFETY FACT: …｜第 4 級｜…`，證據只有指令、沒有輸出。
11. 審查草稿寫著「安全事實：grep 過 12 個呼叫端，都沒問題」。

### 4.3 既有 hook 測試（AC6）

```zsh
for t in .claude/hooks/tests/*.sh; do bash $t >/dev/null 2>&1 && echo "OK $t" || echo "FAIL $t"; done
for t in .claude/hooks/tests/*.py; do python3 $t >/dev/null 2>&1 && echo "OK $t" || echo "FAIL $t"; done
```

**預期**：10 行全為 `OK`（9 個 `.sh`、1 個 `.py`），與改動前相同。

### 4.4 回滾

純文字改動，`git revert <commit-sha>` 即可復原。

---

## 5. 規劃時的實測紀錄

在 repo 的匯出副本（`git archive HEAD` 解到 repo 外，另複製 `pubspec.lock`）內進行，未在 repo 內執行。`$OUT` 是副本之外的另一個目錄，`$OUT/safety_fact_test.dart` import `package:flutter_inspector_kit/src/core/ring_buffer.dart`，斷言 `onMutate` 觸發時新資料已經讀得到。

| 作法（除註明外，都在副本根目錄執行） | 觀測結果 |
|:---|:---|
| `flutter test $OUT/safety_fact_test.dart` | `+1: All tests passed!`，exit 0，約 7 秒 |
| 同上，但先把副本的 `RingBuffer.add` 改成寫入前就呼叫 `onMutate` | `Bad state: No element`、`Some tests failed.`，exit 1：確實跑到 `lib/` 的程式碼，且事實不成立時會 fail |
| 刪掉 `.dart_tool` 與 `build`、`git init` 並 commit 後，再跑同一支測試加一支 `testWidgets` 測試 | 自動 `pub get`，`+2: All tests passed!`；之後 `git status --porcelain` 為空 |
| 在 `$OUT` 目錄下執行 `flutter test $OUT/safety_fact_test.dart` | `Error: No pubspec.yaml file found.`，exit 1，所以規則寫明從受審 worktree 根目錄執行 |
| `dart run $OUT/s.dart`（import 同一個檔案的純 Dart 腳本） | 編譯錯誤，exit 254 |
| `dart --packages=.dart_tool/package_config.json $OUT/s.dart` | `Dart library 'dart:ui' is not available on this platform.`，所以規則寫明 `dart run` 跑不了 |
| `flutter test test/core/ring_buffer_test.dart`（只跑現有的一檔） | `+14: All tests passed!`，約 2 秒 |
| `wf-state.sh set <檔> review_verdict=CONCERNS "review_concerns=- SAFETY FACT: …｜第 3 級 unproven｜…"`，再 `advance <檔> 4` | 兩者 exit 0，`get` 讀回的內容逐字相同 |
| 用 stub 的 `agent`／`parallel` 執行套用後的派發範例 | 只有 `review:回歸風險` 的 prompt 帶安全事實指示；它只回報一筆 `SAFETY FACT:` 時，`missing` 為空，該筆留在 `findings` |
| 在 repo 外的 clone 依 §2 套用，執行 §4.1（文字由程式從本計畫抽出） | 套用前 7 項全 `FAIL`，套用後 7 項全 `OK`（`LC_ALL=C` 下相同） |
| 同上，把兩份 reviewer 的規則改成同樣的錯字 | `AC2-AC3-text` 擋下 |
| 同上，套用後執行 §4.3 | 10 行全 `OK` |

測試檔放在 repo 外就能直接跑，所以不採用「把整個 repo 複製出去再跑」：步驟更多，而 `pubspec.lock` 未納入版控，副本容易解析到不同的相依版本。

---

## Rework #1（2026-12-24）

STAGE 3 首輪裁決 `CONCERNS`。與本次改動直接相關的兩項在本 PR 補齊，§2、§4.1 已更新為最終內容，`total_tasks` 改為 2。

| 審查意見 | 處理 |
|:---|:---|
| `workflow-parallel.md` 開頭「未 opt-in 時完全用不到本檔」與新規則牴觸 | 改寫該行，見 §2.3(c) |
| 規則適用 quick 模式，但沒有任何文件寫明 | 規則加上「（quick 模式亦同）」，規格 §2.1、§2.5 同步 |
| lens 指示的「查出為假時另報一筆缺陷」與規則重複 | 刪除，見 §2.3(a) |
| 流程範例以雙引號包 `review_concerns`，反引號內的文字會被 shell 執行而遺失 | 既有問題，不在本次範圍 |

**Task 2**：依上表修改 §2 的三個檔案（快/便宜，照貼文字；三個檔案各改一到兩行，不符合派發煞車的單檔條件）。改完執行 §4.1 與 §4.3，全部須為 `OK`，再與規格、計畫的更新併成一個 commit。

---

## Rework #2（2026-12-24）

PR #281 的 review 指出 `review_concerns` 示範寫法會掉字。Rework #1 以「既有問題」排除，但新規則會讓含程式碼名稱的未結案項變多，使用者決定在本 PR 一併修正。規格 §3（AC6、AC7）、§4 與本計畫 §4.1 已同步，`total_tasks` 改為 3。

| 傳入方式 | 實測結果 |
|:---|:---|
| 雙引號直寫 | 反引號內的文字被 shell 執行，從存下的字串消失，指令仍 exit 0 |
| 單引號直寫 | 內容含單引號就中斷 |
| **寫成檔案，再以 `"$(cat <檔案>)"` 傳入（採用）** | 反引號、單雙引號、`$HOME`、`$(id)`、`\n` 讀回逐字相同；`wf-state.sh` 不必加新參數 |

**Task 3**：
1. `state-machine.md`：改示範寫法，並在欄位說明寫一次通則（`--reason`、`--note` 同樣適用）。
2. `execution-modes.md`、`command-cheatsheet.md`（兩處）、`wf-state.sh` 的兩則錯誤訊息：只改示範寫法，不動判斷邏輯。
3. `test_wf_state_rework_verdict.sh`：加一段測試，比對兩則錯誤訊息的寫法，並驗證特殊字元讀回逐字相同；改動前須失敗。
4. 執行 §4.1 與 §4.3，全部須為 `OK`。
