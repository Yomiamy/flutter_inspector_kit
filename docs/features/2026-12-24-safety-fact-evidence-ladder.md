# 功能規格：安全事實與五級查證 (Safety Fact Evidence Ladder)

- **日期**：2026-12-24
- **來源**：`docs/brainstorm/2026-12-20-workflow-brainstorm.md` 第八部分 §3.2 與 §5 表的 E2（借鏡 pstack `blast-radius`）
- **Effort**：低（只改規則文字）

---

## 1. 使用者故事與動機 (What & Why)

### 痛點背景
STAGE 3 的審查報告可以寫「沒有回歸風險」，讀者看不出這句話有沒有實際驗證過。改到 `RingBuffer`、listener 註銷、公開 API 這類程式碼時，會壞的地方常在 grep 找不到之處：時序、dispose/teardown、序列化格式、隔好幾層的下游。

現行規則補不到這一塊：`回歸風險` lens 只在使用者 opt-in 多 agent 時才可能派出，平常由 reviewer 單獨審，而 `reviewer.md` 沒有要求交代「憑什麼說它安全」。

### 使用者故事
身為看審查報告決定要不要發布的人，我希望報告寫出這次改動靠哪個事實才安全、驗證到什麼程度、證據是什麼；沒有實際跑過的，要明白標出來。

---

## 2. 規則內容

### 2.1 何時適用

diff 符合 `workflow-parallel.md`「Lens 派發判準矩陣」中 `回歸風險` 的派發條件就適用，**不論有沒有真的派出該 lens**，quick 模式的 reviewer 也適用。純文件、純樣式不適用。

### 2.2 要找什麼

這次改動「靠它成立才安全」的一個事實，最多兩個。列出呼叫端不算；要找的是 grep 找不到的影響。

### 2.3 五級查證

| 級 | 內容 |
|:-:|:---|
| 1 | 口頭宣稱 |
| 2 | 指出 `file:line`（相依套件看實際使用版本的原始碼） |
| 3 | 逐步推演，失敗路徑走不到 |
| 4 | 跑測試執行真實程式碼 |
| 5 | 在執行中的 App 重現 |

往下推，推到再往下不划算為止。未達第 4 級標 `unproven`。

第 4 級優先用現有測試：直接驗到該事實的測試，已在受審版本上跑過就引用結果，否則只跑那一檔。沒有這種測試，才在 repo 外寫一支最小測試，事實不成立時必須 fail，但不可為了確認這點而改動 repo 內的檔案。不重跑全套測試，repo 工作樹不變（gitignored 的建置產物與工具快取不計）。

### 2.4 報告與裁決

每個事實在報告寫一行：事實、級數、證據。第 4 級以上的證據要有指令與輸出。

| 查證結果 | 處理 |
|:---|:---|
| 第 4 級以上，事實成立 | 不影響裁決 |
| 未達第 4 級（`unproven`） | 該行列入「## 未結案項」，裁決至少 `REVIEW: CONCERNS`；不擋發布，由既有機制原樣帶進 PR |
| 事實為假 | 另列一筆缺陷，照一般 finding 定級（Critical/Important → `REVIEW: FAIL`），不標 `unproven` |

### 2.5 由誰查證

- **有派 `回歸風險` lens**：lens 查證並回報，reviewer 核對證據後寫進報告。安全事實不是缺陷，回報時須能與一般 finding 區分。
- **沒收到 lens 的安全事實**（未 opt-in、quick 模式、巡航降載收斂、lens 缺席、lens 漏報）：reviewer 自己查證。lens 缺席時，既有的「缺席視角」標記照列，不因 reviewer 補查而移除。

### 2.6 情境對照（供驗收用，不寫進規則檔）

| # | 情境 | 預期處理 |
|:-:|:---|:---|
| 1 | 只改 README 介紹 `RingBuffer` 的段落 | 不適用，報告不寫安全事實 |
| 2 | 只改按鈕的顏色常數 | 不適用 |
| 3 | 改寫 `RingBuffer.replace()` 內部；現有測試「onMutate fires on successful replace」直接驗到安全事實，STAGE 2 已在受審版本上跑過並通過 | 引用該測試結果，第 4 級；不重跑、不另寫測試；可以 `REVIEW: PASS` |
| 4 | 改 widget 在 `dispose()` 註銷 listener 的寫法，沒有現成測試驗到它 | 在 repo 外寫最小測試，從受審 worktree 根目錄跑，指令、輸出、原始碼附進報告後刪檔，第 4 級 |
| 5 | 改了 observer 的 `didChangeAppLifecycleState` 處理；安全事實是「系統終止 App 前 callback 一定跑完」，沒有裝置，只能推演到第 3 級 | 標 `unproven`，列入「## 未結案項」；沒有其他 Critical/Important 時為 `REVIEW: CONCERNS` |
| 6 | 把公開類別的欄位改名（公共 API 簽章更動），序列化輸出的欄位名跟著變；安全事實是「下游仍讀得到舊資料」，跑測試發現讀不到 | 標為假，另列 Critical/Important 缺陷，`REVIEW: FAIL`；不標 `unproven` |
| 7 | `回歸風險` lens 只回報一筆安全事實：第 4 級、成立、指令與輸出俱全 | 不當成缺陷；核對證據後寫進報告；可以 `REVIEW: PASS` |
| 8 | 改到 listener 註銷，但使用者未 opt-in 多 agent（或處於巡航降載區），沒派 lens | reviewer 自己查證並寫進報告 |
| 9 | 有派 `回歸風險` lens，但逾時沒有回報 | 報告頂部照列缺席視角；reviewer 自己查證，缺席標記不移除 |
| 10 | lens 回報「第 4 級」，但沒附輸出 | 不算第 4 級；reviewer 沒有自己補到第 4 級，就標 `unproven` |
| 11 | reviewer 寫「grep 過 12 個呼叫端，都沒問題」當作安全事實 | 不算；要重找「靠它成立才安全」的事實 |

---

## 3. 驗收條件 (Acceptance Criteria)

- [ ] **AC1 — 情境可判斷**：由未參與撰寫的 agent 只讀 `reviewer.md` 與矩陣的 `回歸風險` 一列，對 §2.6 十一個情境的處理與預期全部相符。
- [ ] **AC2 — 規則齊全**：`reviewer.md` 寫明 §2.1 適用條件、§2.3 五級與第 4 級作法、§2.4 報告格式與三種結果的處理。第 4 級寫的指令是實測可行的作法。
- [ ] **AC3 — lens 傳得回來**：派發範例只對 `回歸風險` lens 附上查證安全事實的指示，並指向 `reviewer.md`；安全事實靠固定前綴與缺陷區分，`FINDING_SCHEMA` 不加欄位，`verifier.md` 不改。
- [ ] **AC4 — 單一來源**：完整規則只有 `reviewer.md` 一份；`reviewer.yaml` 的同一條除縮排外逐字相同；`workflow-parallel.md` 只引用，不重述級數或裁決。
- [ ] **AC5 — 沒有多餘結構**：`reviewer.md` 不新增章節與裁決值，既有文字一字不改（首行裁決、缺席視角、Guard Clause Record 維持原樣）。
- [ ] **AC6 — 零破壞**：`.claude/hooks/tests/` 全數通過；除 `docs/` 外，diff 只含 In Scope 的檔案。
- [ ] **AC7 — 未結案項不掉字**：流程文件與 `wf-state.sh` 錯誤訊息示範的寫法，能把含反引號、引號、`$` 的未結案項逐字寫入 state。

---

## 4. 範圍邊界 (Scope Boundaries)

### In Scope
- `.claude/agents/reviewer.md`：「工作原則」新增一條（完整規則唯一所在）
- `.agents/agents/reviewer.yaml`：同一條逐字同步
- `.claude/skills/gen-dev-workflow/references/workflow-parallel.md`：適用點 3 的派發範例，以及檔案開頭「未 opt-in 時用不到本檔」的說明
- `review_concerns` 的示範寫法（PR review 後追加）：同目錄的 `state-machine.md`、`execution-modes.md`、`command-cheatsheet.md`，`scripts/wf-state.sh` 的兩則錯誤訊息，以及 `.claude/hooks/tests/test_wf_state_rework_verdict.sh` 的對應測試

### Out of Scope
- `.agents/agents/reviewer.yaml` 原本就缺的「主審兜底審查」「Guard Clause Record」等規則：另一個問題，本次不補。
- `verifier.md`、`publisher.md`、`SKILL.md`、`delegation-and-parallel.md`：現有規則已夠用，不改。
- STAGE 2 驗收、`wf-state.sh` 的判斷邏輯、hook 本身、`lib/`：不改；本規則不做程式強制，不新增 skill。
- STAGE 5 的重新審查：reviewer 照同一條規則寫報告，但既有行為是 STAGE 5 不把裁決與未結案項寫回 PR，本次不改。
- `docs/brainstorm/` 的 E2 狀態回寫：由 STAGE 6 文件同步處理。
