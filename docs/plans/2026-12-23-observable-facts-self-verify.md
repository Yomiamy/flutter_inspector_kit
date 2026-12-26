# 實作計畫：可實測的事實不問人 (Observable Facts Self-Verify)

> 規格：[`docs/features/2026-12-23-observable-facts-self-verify.md`](../features/2026-12-23-observable-facts-self-verify.md)

---

## 1. 作法取捨

| 方向 | 優點 | 代價 |
|:---|:---|:---|
| **A. 改寫 `gen-grill` 既有的「事實自己查」一節，planner 兩檔各一句引用（採用）** | 「查得到」與「跑得出」是同一條規則，讀者只看一處 | planner 要多讀一個檔案 |
| B. 在 `gen-grill` 另開「實測」一節 | 既有文字不動 | 同一個判準拆成兩節，且違反 AC5 |
| C. `gen-grill` 與 planner 兩檔各寫一份完整規則 | 不必跳檔 | 三份文字會漂移，且違反 AC4 |

選 A。該節原文只寫「派 subagent 去查」，而 planner 沒有派發工具，所以改成「能派 subagent 就派」，兩邊都適用。

---

## 2. 異動檔案與完整文字

錨點都已確認在各自檔案中只出現一次。

### 2.1 `.claude/skills/gen-grill/SKILL.md`（四處）

**(a) 「本 skill 不產生任何文件」一節**，只換這一句。原文：

```text
盤問階段**不寫檔、不寫規格、不寫計畫**。
```

改為：

```text
盤問階段**不在 repo 內寫檔、不寫規格、不寫計畫**。
```

**(b) 「事實自己查，決策交給使用者」一節的前兩段**，整段取代。原文：

```text
**找事實是你的工作，不是使用者的。** frontier 上的問題需要環境裡查得到的事實（檔案、符號、git 歷史、issue 內容）時，派 subagent 去查，**不要拿來問使用者**。

查詢不阻塞整輪：進行中的查詢視為未確定的前提，只有依賴它的問題等它回報，frontier 其餘問題照問。
```

改為：

```text
**找事實是你的工作，不是使用者的。** 查得到（檔案、符號、git 歷史、issue 內容），或執行程式、測試、指令就觀測得到答案的，都是事實：自己查、自己實測（能派 subagent 就派），**不要拿來問使用者**。怎麼跑都觀測不到的才交給使用者：決策（偏好、優先序、可接受的代價），以及只有使用者知道的情況（例如正式環境的用量）。事實與決策混在一起就拆開：先測事實，再帶著結果處理決策。

實測不必先取得同意：`brainstorming` 的 HARD-GATE 管的是實作與 Spike（需求本身就是可行性問題），不管用完即丟的實測。但要守以下界線（派 subagent 時一併交代）：

- **不動 repo**：要寫檔就寫在 repo 外的暫存目錄，用完刪除；要改程式碼才測得到的，把副本（不含 `.git`）放在那裡改。實測前後 repo 工作樹、分支與 stash 不變（gitignored 的建置產物與工具快取不計）。
- **不碰對外或難以回復的操作**：發布、推送、送出訊息、改動遠端資料、花錢、刪改使用者資料、改動本機全域設定，都不得以實測為名執行；要不要執行由使用者決定。
- **附證據**：引用結果時附上執行的指令與觀測到的結果，缺一樣就是未實測。

**測不了、使用者也不會知道的事實**（環境跑不了，或只有上述禁止的操作才測得到）標 `未實測：<原因>`，寫進 brief 的「留給 planner 的開放問題」；planner 則寫進規格或計畫。不得把推測寫成觀測結果，也不要改請使用者猜。依賴它的決策照常進行，但要一併說明這點未實測。

查詢與實測不阻塞整輪：進行中的視為未確定的前提，只有依賴它的問題等它回報，frontier 其餘問題照問。
```

**(c) 同一節的最後一段**，整段取代。原文：

```text
**決策屬於使用者**：逐一交給使用者並等待回答。自己替使用者回答決策，等於這次盤問失效。
```

改為：

```text
**決策屬於使用者**（設計層分支仍歸 planner）：逐一交給使用者並等待回答。自己替使用者回答決策，或拿實測結果代替，等於這次盤問失效。
```

中間的「**Q5 本身就是事實**」一段不動：它允許「派 subagent 或直接 grep」，與改後文字一致。

**(d) brief 範本的填寫說明**，整行取代。不改的話，照範本填的 agent 會漏寫未實測的事實。原文：

```text
**留給 planner 的開放問題**：<設計層分支、使用者喊停時未確定的分支；無則寫「無」>
```

改為：

```text
**留給 planner 的開放問題**：<設計層分支、使用者喊停時未確定的分支、未實測的事實；無則寫「無」>
```

### 2.2 `.claude/agents/planner.md`（一處）

在這一行之前（該行不動）：

```text
- YAGNI：只規劃被要求的功能
```

插入一行：

```text
- 事實自己查：查得到或跑得出答案的問題不問使用者，動手前先讀 `.claude/skills/gen-grill/SKILL.md` 的「事實自己查，決策交給使用者」一節
```

### 2.3 `.agents/agents/planner.yaml`（一處）

同一個錨點、同一句。`system_prompt: |` 是 block scalar，行首要縮排 2 個空格：

```text
  - 事實自己查：查得到或跑得出答案的問題不問使用者，動手前先讀 `.claude/skills/gen-grill/SKILL.md` 的「事實自己查，決策交給使用者」一節
```

---

## 3. 任務拆分（`total_tasks=1`）

### Task 1：改寫主規則並加兩處引用（AC1–AC6）

- **複雜度**：快/便宜（照貼文字；觸及 3 個檔案，不符合派發煞車的單檔條件）
- **寫入檔案**：§2 的三個檔案，不得改其他檔案
- **不拆的理由**：引用句說「跑得出答案的問題」照該節處理，分開 commit 會出現該節還沒有這條規則的中間狀態。

步驟：

1. 執行 §4.1，確認改動前是 `FAIL`。
2. 依 §2.1 → §2.3 修改。
3. 執行 §4.1 與 §4.3，全部須為 `OK`。
4. 以 `gen-commit` 提交。

**執行方式（擇一）**：subagent-driven（本 session 派 implementer，再由 verifier 驗收；建議，只有一個任務）／parallel session（另開 session 讀本計畫執行）。

**派發 verifier 時，把下段原文附進 prompt**（`verifier.md` 預設必跑 Flutter 全套，不寫明會照跑）：

```text
本次改動只有流程規則文字，沒有 Dart 檔或 pubspec.yaml。不要跑 flutter test 與 flutter analyze；
「測試全數通過」與「靜態分析合規」兩項改以 docs/plans/2026-12-23-observable-facts-self-verify.md §4 的檢查為證據：
1. 先做 §4.2：只讀 gen-grill 的「事實自己查，決策交給使用者」一節，逐題作答並引用該節原文，
   全部答完才打開規格 §2.5 對照。答案與預期不符，或引不到原文，即判 FAIL: CODE。
2. 執行 §4.1 與 §4.3，引述完整輸出；任一行 FAIL 即判 FAIL: CODE。
3. 通讀 gen-grill 全文，確認沒有任何一句禁止在 repo 外的暫存目錄寫檔。
例外：若 §4.1 的 AC6-scope 不是 OK（動到清單外的檔案），上述豁免失效，照常跑 flutter test 與 flutter analyze。
其餘驗收規則（報告首行格式、dev log 對照）不變。
```

---

## 4. 驗收與回滾

### 4.1 文字與範圍檢查（AC1–AC6）

在 worktree 根目錄以 zsh 執行。比對的是工作樹與分支起點，commit 前後都能跑。`grep`／`git` 用絕對路徑，避免輸出被壓縮。

```zsh
G=.claude/skills/gen-grill/SKILL.md
M=.claude/agents/planner.md
Y=.agents/agents/planner.yaml
B=$(/usr/bin/git merge-base origin/main HEAD)
sec()  { awk '/^##/{f=/^### 事實自己查，決策交給使用者$/} f'; }    # 只取該節
rest() { awk '/^##/{f=/^### 事實自己查，決策交給使用者$/} !f'; }   # 該節以外
SEC=$(sec < $G)
ok()  { if [[ "$2" == "$3" ]]; then echo "$1 OK"; else echo "$1 FAIL: got [$2]"; fi }
has() { if [[ "$SEC" == *"$2"* ]]; then echo "$1 OK"; else echo "$1 FAIL: $2"; fi }

# AC1 只有使用者知道的情況仍交給使用者（其餘語意由 §4.2 驗證）
has AC1-user     '以及只有使用者知道的情況'
# AC2 三項界線、與 HARD-GATE 的分界、「未實測」標記與記錄位置都在該節
has AC2-repo     '要寫檔就寫在 repo 外的暫存目錄，用完刪除'
has AC2-copy     '把副本（不含 `.git`）放在那裡改'
has AC2-gate     '`brainstorming` 的 HARD-GATE 管的是實作與 Spike（需求本身就是可行性問題），不管用完即丟的實測'
has AC2-external '都不得以實測為名執行；要不要執行由使用者決定'
has AC2-evidence '附上執行的指令與觀測到的結果，缺一樣就是未實測'
has AC2-untested '標 `未實測：<原因>`，寫進 brief 的「留給 planner 的開放問題」；planner 則寫進規格或計畫'
# AC3 舊的「不寫檔」已消失，「brief 不落檔」仍在
ok AC3 "$(/usr/bin/grep -c '不寫檔' $G) $(/usr/bin/grep -cF '唯一產出是 brief——**一段印在對話裡的結構化文字，不落檔**' $G)" "0 1"
# AC4 完整規則只在 gen-grill；兩份 planner 各一句、逐字相同；yaml 可解析
ok AC4-source "$(/usr/bin/grep -rlE '實測為名|未實測：' .claude/skills .claude/agents .agents/agents)" "$G"
L='- 事實自己查：查得到或跑得出答案的問題不問使用者，動手前先讀 `.claude/skills/gen-grill/SKILL.md` 的「事實自己查，決策交給使用者」一節'
ok AC4-refs "$(/usr/bin/grep -hE '事實|gen-grill|實測' $M $Y)" "$L
  $L"
ok AC4-yaml "$(ruby -Ku -ryaml -e 'puts YAML.load_file(ARGV[0])["system_prompt"].lines.count { |l| l.start_with?("- 事實自己查：") }' $Y)" 1
# AC5 該節以外只換了「不寫檔」一句與 brief 範本一行填寫說明（新增章節或 brief 欄位都會在這裡現形）；該節內只取代三段，Q5 那段原樣
ok AC5-rest "$(diff <(/usr/bin/git show $B:$G | rest) <(rest < $G) | /usr/bin/grep '^[<>]')" '< 文件一律由後面兩個 stage 產出：`docs/features/`（STAGE 0a）與 `docs/plans/`（STAGE 0b）。盤問階段**不寫檔、不寫規格、不寫計畫**。
> 文件一律由後面兩個 stage 產出：`docs/features/`（STAGE 0a）與 `docs/plans/`（STAGE 0b）。盤問階段**不在 repo 內寫檔、不寫規格、不寫計畫**。
< **留給 planner 的開放問題**：<設計層分支、使用者喊停時未確定的分支；無則寫「無」>
> **留給 planner 的開放問題**：<設計層分支、使用者喊停時未確定的分支、未實測的事實；無則寫「無」>'
ok AC5-sec "$(diff <(/usr/bin/git show $B:$G | sec) <(sec < $G) | /usr/bin/grep -c '^< .') $(sec < $G | /usr/bin/grep -cxF '**Q5 本身就是事實**，一律自己查（派 subagent 或直接 grep），**不問使用者**。通常可在第一輪開問的同時就派出去。')" "3 1"
# AC6 除 docs/ 外只動這三檔（含未追蹤檔案）
ok AC6-scope "$({ /usr/bin/git diff --numstat $B -- . ':!docs'; /usr/bin/git ls-files -o --exclude-standard -- . ':!docs'; } | tr '\t' ' ')" "1 0 .agents/agents/planner.yaml
1 0 .claude/agents/planner.md
13 5 .claude/skills/gen-grill/SKILL.md"
```

**預期**：改動前 14 項全部 `FAIL`，改動後 14 項全部 `OK`。

### 4.2 情境作答（AC1）

由未參與撰寫的 verifier **只讀**「事實自己查，決策交給使用者」一節，寫出每題怎麼處理並引用該節原文，全部答完再與規格 §2.5 的「預期處理」比對。任一題不符或引不到原文即不通過。

1. 500 筆資料下，寫法 A 是否比 B 快？
2. 這個 API 收到空字串會不會丟例外？
3. 清單預設要展開還是收合？
4. 要不要換成較快、但會捨棄舊紀錄的做法？
5. 在實體 iOS 裝置上會不會掉幀？（手邊沒有裝置）
6. 正式環境的伺服器收不收這筆寫入請求？
7. 正式環境每天大約幾筆 log？（repo 與本機都查不到）
8. planner 要在暫存目錄寫一支用完即丟的 benchmark，要先取得同意嗎？

### 4.3 既有 hook 測試（AC6）

```zsh
for t in .claude/hooks/tests/*.sh; do bash $t >/dev/null 2>&1 && echo "OK $t" || echo "FAIL $t"; done
for t in .claude/hooks/tests/*.py; do python3 $t >/dev/null 2>&1 && echo "OK $t" || echo "FAIL $t"; done
```

**預期**：10 行全為 `OK`（9 個 `.sh`、1 個 `.py`），與改動前相同。

### 4.4 回滾

純文字改動，`git revert <commit-sha>` 即可復原。

---

## Rework #1（2026-12-23）

STAGE 3 首輪裁決 `CONCERNS`，使用者要求三項都在本 PR 補齊。§2.1(b)、§4.1、§4.2 已更新為最終內容。

| 審查意見 | 修正（都在 `gen-grill` 既有的行內改字） |
|:---|:---|
| 只有使用者知道的事實沒有歸屬，可能被標成未實測而沒問 | 首段明列「只有使用者知道的情況」交給使用者；「未實測」只用於使用者也不會知道的事實 |
| linked worktree 的副本帶著 `.git` 檔，在副本裡 commit 會落到原分支 | 副本不含 `.git` |
| 與 `brainstorming` 的 HARD-GATE 相衝 | 界線之前寫明 HARD-GATE 管實作與 Spike，不管用完即丟的實測。`brainstorming` 從上游同步，不改該檔 |

**Task 2**：依上表修改 `.claude/skills/gen-grill/SKILL.md`。`[原地修改]`：單檔、4 處改字，由主對話直接改並執行 §4.1 與 §4.3；§4.2 八題由 STAGE 3 的 reviewer 作答。
