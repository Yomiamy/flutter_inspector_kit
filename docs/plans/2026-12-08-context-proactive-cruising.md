# Token Budget Gate 主動巡航控管 — 實作計畫

> **規格**：[`docs/features/2026-12-08-context-proactive-cruising.md`](../features/2026-12-08-context-proactive-cruising.md)
> **日期**：2026-12-08 ｜ **模式**：Sequence ｜ **預估 Effort**：低（純 workflow 規範文件重構，共 6 檔；`lib/`、`test/`、`wf-state.sh`、`.claude/hooks/` 零改動）
> **不涉及 Dart 程式碼**：不需跑 `flutter analyze` / `flutter test`；回歸基準為 `.claude/hooks/tests/` 全部 9 支測試腳本與 `grep` 不變式檢驗。

---

## 1. 核心判斷

【核心判斷】✅ 值得做：現行四段寫死絕對值（`60k / 100k / 150k`）屬被動剎車且散布於 4 個 workflow 文件，既讓主對話在高污染區（100k–150k）持續產出並 commit，又綁死 200k 視窗假設。收斂為三段百分比規則與單一事實來源，零腳本變動即可同時解決品質劣化與跨檔漂移。

【關鍵洞察】
- **資料結構（單一事實來源）**：只有 `token-budget-gate.md` 持有數值定義（`< 40%`、`40% ≤ context ≤ 60%`、`> 60%` 與 200k 附註 `< 80k`、`80k–120k`、`> 120k`）；其餘 5 個文件只持有三個具名常數語彙（**正常區**／**巡航降載區**／**超限區**）與指向 `token-budget-gate.md` 的連結。未來調門檻只需改 1 處。
- **可消滅的複雜度**：合併原 `60k–100k` 與 `100k–150k` 為單一**巡航降載區**，消除人為割裂的兩段降載分支，邊界採互斥窮盡分割（$[0\%,40\%)$、$[40\%,60\%]$、$(60\%,100\%]$），無缺口亦無重疊。
- **最大破壞風險**：零破壞。`wf-state.sh`、`interrupted_by="context_budget"` schema 與 `.claude/hooks/*` 完全不動；`.agents/skills` 為指向 `../.claude/skills` 的 symlink，自動同步；6 項既有模式／並行不變式逐條鎖定保留。

---

## 2. 實作方向與 Trade-off

| 方向 | 作法 | 優點 | 缺點 | 結論 |
|:---|:---|:---|:---|:---|
| **A. 單一事實來源 + 統一區間語彙（採用）** | `token-budget-gate.md` 獨占三段百分比與 200k 附註；其餘 5 檔一律改以**正常區**／**巡航降載區**／**超限區**連結引用，不寫數字 | 徹底消除跨檔數字漂移；視窗大小無關（適用 200k / 1M）；零腳本風險；`grep` 可機械驗證零硬編碼殘留 | 讀者從他檔跳讀具體百分比須點一次連結（可接受，連結即在句內） | ✅ |
| B. 各檔同步改寫為新絕對值（`80k / 120k`） | 把散落 4 檔的 `60k/100k/150k` 全數搜尋替換為 `80k/120k` | 改動最直覺，不需建立語彙 | 仍綁死 200k 視窗，且繼續維持 4 處重複定義的漂移風險（違反規格 D2 / AC-3） | ❌ |
| C. 新增 Hook 解析 transcript 估算 token | 撰寫新 PreToolUse/PostToolUse hook 依字元數換算百分比並寫入 state | 看似自動化 | transcript 大小與實際 context token 經壓縮後無穩定線性關係，屬假精確，且違反規格 Q4（不動 hooks / `wf-state.sh`） | ❌ |

---

## 3. 檔案異動清單（共 6 檔，寫入路徑互不重疊）

> 註：`.agents/skills` 為指向 `../.claude/skills` 的 symlink（同 inode），修改下列檔案即自動同步；`.claude/agents/`、`.agents/agents/`、`wf-state.sh`、`.claude/hooks/`、`docs/brainstorm/`、`docs/architecture/` 均不在異動範圍內。

| # | 檔案 | 現行行號 | 動作摘要 | 任務 | 複雜度等級 |
|:-:|:---|:---|:---|:-:|:---|
| 1 | `.claude/skills/gen-dev-workflow/references/token-budget-gate.md` | L3, L5–10, L12, L14, L16, L19, L27, L32, L38 | 重寫為三段百分比規則、補齊第 3 個評估時機、唯一 200k 換算附註、更新閉環與批次說明至「超限區」 | T1 | `快/便宜` |
| 2 | `.claude/skills/gen-dev-workflow/SKILL.md` | L248, L290 | 清除 `150k`，改以「超限區」引用 `references/token-budget-gate.md` | T2 | `[原地修改]` |
| 3 | `.claude/skills/gen-dev-workflow/references/execution-modes.md` | L47 | 清除 `> 150k` 與 `100k ≤ context ≤ 150k`，改以「超限區」／「巡航降載區」引用並保留 Quick 例外 | T3 | `[原地修改]` |
| 4 | `.claude/skills/gen-dev-workflow/references/workflow-parallel.md` | L66, L73, L75 | 清除 `100k–150k` 與 `> 150k`，改以「巡航降載區」／「超限區」引用並同步偽碼旗標為 `isInCruisingZone` | T4 | `[原地修改]` |
| 5 | `.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md` | L152 | 「超標」對齊為「進入**超限區**」並補 `token-budget-gate.md` 連結，保留並行等批次跑完不變式 | T5 | `[原地修改]` |
| 6 | `.claude/skills/gen-dev-workflow/references/state-machine.md` | L137 | `"context_budget"` 說明對齊為「因 context 進入**超限區**主動切 session」 | T6 | `[原地修改]` |

---

## 4. 任務清單與精確改動內容（共 6 個任務，每項 2–5 分鐘）

> **依賴關係**：T1 先確立單一事實來源（`token-budget-gate.md`）；T2–T6 彼此無相依、寫入檔案完全不重疊，依序或批次完成皆可。
> **派發煞車判定**：T1 總異動 ~30 行（重寫單一事實來源核心規則）→ `快/便宜`（委派 implementer + 獨立 verifier 驗收）；T2–T6 皆為**單檔 1–3 行且無公共 API 變更**，嚴格命中派發煞車（`delegation-and-parallel.md`）→ `[原地修改]`，由主進程原地修改並原地驗收，免除不必要的 subagent 冷啟動成本。

---

### Task 1：重寫單一事實來源 `token-budget-gate.md`（對應 AC-1、AC-2、AC-5）

- **複雜度等級**：`快/便宜`（觸及 1 檔、規格完整、機械性重寫；因異動行數約 30 行超過微任務門檻且屬單一事實來源核心文件，保留獨立 verifier 驗收）
- **寫入檔案**：`.claude/skills/gen-dev-workflow/references/token-budget-gate.md`
- **預估耗時**：3–5 分鐘

#### 精確改動內容

**改動前**（全檔 L1–L41）：
- L3：`這是長流程（6 stages + 每任務暫停）的存活機制。**每個 stage 切換前、以及 STAGE 2 每個任務完成後**，評估主對話 context 用量並依下表行動：`
- L5–L10：四段表（`< 60k`、`60k ≤ context < 100k`、`100k ≤ context ≤ 150k`、`> 150k`）
- L12：`## context 超標切 session 閉環`
- L14：`這是本 workflow 相對其他系統的關鍵優勢：**已有 per-branch state 檔，所以 Token Gate 撞牆時不會丟失進度**。`
- L16：`` `> 150k` 觸發時，**不是只丟一句「建議切 session」**，而是執行完整交接： ``
- L19：`1. 完成當前正在進行的最小單元（如 STAGE 2 的當前任務），不要切在半途`
- L27：`「[<wf-id 或 branch-slug>] context 已達 <用量>，為避免品質下降已保存進度至 STAGE <N>。`
- L32：`> **批次模式下的 Token Gate**：... 不該在單項內撞到 150k。... **絕不因為 context 超標就 `batch-done`**...`
- L38：`→ 開場白改為：「[<wf-id 或 branch-slug>] 偵測到上次因 context 超標而保存（STAGE <N>），現在 context 乾淨，直接續接。」`

**改動後**（完整替換 `.claude/skills/gen-dev-workflow/references/token-budget-gate.md`）：

````markdown
# Token Budget Gate（context 用量控管）

這是長流程（6 stages + 每任務暫停）的主動巡航存活機制，將主對話維持在低污染區，而非撞牆才剎車。**每個 stage 切換前、STAGE 2 每個任務（或每批並行任務）完成後、以及 STAGE 3 決定多 angle 審查 lens 數量時**，評估主對話 context 視窗占比並依下表行動：

> **單一事實來源**：以下三段區間名稱（**正常區**／**巡航降載區**／**超限區**）與百分比門檻僅於本檔定義；其餘 workflow 文件一律以統一區間名稱引用本檔，不得重複硬編碼 token 數值或百分比。200k 視窗換算僅供參考附註。

| 區間名稱 | Context 視窗占比 | 200k 視窗附註 | 行為 |
|:---|:---|:---|:---|
| **正常區** | `< 40%` | `< 80k` | 正常流程，不做任何降載或提示。 |
| **巡航降載區** | `40% ≤ context ≤ 60%` | `80k–120k` | ⚠️ **主動巡航降載**（同時生效）：<br>1. 提示使用者「context 已達 `<用量>`，進入巡航降載區，自動啟用精簡模式」。<br>2. 委派 agent 時要求只回報摘要，不回貼完整 diff／大檔全文（主對話轉交 STAGE 2 implementer 回報給 verifier 做 dev-log 對照的原文契約不受影響）。<br>3. 完整流程且 MCP 可用時：implementer／publisher 強制走 MCP 委派（不自行讀大檔），主對話只保留高層判斷。**MCP 不可用時走 Fallback 或按超限區規則切 session，不得因此卡住等待 MCP 恢復**。Quick 模式本無 implementer 委派，此項不適用於其直接實作步驟。<br>4. STAGE 3 多 angle 審查（opt-in Workflow 時）依 [`workflow-parallel.md`](workflow-parallel.md) 收斂為僅派發 `correctness` + `過度工程` 基線，其餘維度由主審速審兜底。 |
| **超限區** | `> 60%` | `> 120k` | ⛔ **強制 checkpoint，主動切 session** — 走下方「超限區切 session 閉環」。 |

## 超限區切 session 閉環

這是本 workflow 相對其他系統的關鍵優勢：**已有 per-branch state 檔，所以進入超限區切 session 時不會丟失進度**。

進入**超限區**時，**不是只丟一句「建議切 session」**，而是執行完整交接：

```text
1. 完成當前正在進行的最小單元（如 STAGE 2 的當前任務，或並行中的當前批次），不要切在半途
2. 寫入本 workflow 的 state 檔：`wf-state.sh set <檔> interrupted_by=context_budget`
   ├─ 已建 branch → <branch-slug>.json（記錄 stage / mode / spec / plan / branch / completed_tasks）
   └─ 尚無 branch（STAGE 0a/0b）→ .pending-<wf-id>.json（務必含 workflow_id，否則新 session 認不回）
3. 若有未 commit 的變更 → 先 commit（避免 session 切換後遺失）。
   若當前任務真的收不了尾（緩衝內做不完，被迫半途切）→ 打 WIP commit，message **必須帶交接筆記**：
   做到哪、下一步打算做什麼、為什麼選這個作法——代碼會自己活在磁碟上，思路不寫下來就真的丟了
4. 明確告知使用者，並把識別碼一起給出去（讓使用者知道續接的是哪個流程）：
   「[<wf-id 或 branch-slug>] context 已達 <用量>（超限區），為避免品質下降已保存進度至 STAGE <N>。
     請開新 session 後輸入『繼續』或 /gen-dev-workflow，會自動從 STAGE <N> 接續。」
5. 停止，不再繼續任何 stage
```

> **批次模式下的 Token Gate**：批次的每一項本來就靠使用者 `/clear` 換全新 context，所以正常情況不該在單項內進入**超限區**。若真的進入（單項過大），照上述閉環處理**該項自己的 state 檔**即可——批次檔不動、游標不前進，使用者續接後會接回同一項的 STAGE N，而不是跳到下一項。**絕不因為 context 進入超限區就 `batch-done`**，那會把做到一半的項目標記成完成。

續接時（新 session 讀到 `"interrupted_by": "context_budget"`）：
```text
→ 定位本 workflow 的 state 檔（已建 branch 靠當前 branch；尚無 branch 靠使用者帶回的 <wf-id>，
   或在只有單一 pending 檔時直接認領）
→ 開場白改為：「[<wf-id 或 branch-slug>] 偵測到上次因 context 進入超限區而保存（STAGE <N>），現在 context 乾淨，直接續接。」
→ 不問「繼續還是開新流程」（因為這不是使用者主動離開，是系統保護性中斷，意圖明確）
→ 直接從 state 記錄的 stage 接續
```
````

#### 驗證步驟（Task 1）

```bash
# 1. 舊數字 0 命中（預期無輸出，exit 1 表示沒找到）
! grep -nE "60k|100k|150k" .claude/skills/gen-dev-workflow/references/token-budget-gate.md

# 2. 新三段區間名稱、百分比門檻與 200k 附註皆逐項存在（各預期 ≥ 1）
grep -c "正常區" .claude/skills/gen-dev-workflow/references/token-budget-gate.md
grep -c "巡航降載區" .claude/skills/gen-dev-workflow/references/token-budget-gate.md
grep -c "超限區" .claude/skills/gen-dev-workflow/references/token-budget-gate.md
grep -cF "< 40%" .claude/skills/gen-dev-workflow/references/token-budget-gate.md
grep -cF "40% ≤ context ≤ 60%" .claude/skills/gen-dev-workflow/references/token-budget-gate.md
grep -cF "> 60%" .claude/skills/gen-dev-workflow/references/token-budget-gate.md
grep -cF "< 80k" .claude/skills/gen-dev-workflow/references/token-budget-gate.md
grep -cF "80k–120k" .claude/skills/gen-dev-workflow/references/token-budget-gate.md
grep -cF "> 120k" .claude/skills/gen-dev-workflow/references/token-budget-gate.md

# 3. 既有關鍵不變式留存（各預期 ≥ 1）
grep -c "interrupted_by=context_budget" .claude/skills/gen-dev-workflow/references/token-budget-gate.md
grep -c "batch-done" .claude/skills/gen-dev-workflow/references/token-budget-gate.md
grep -c "Quick 模式本無 implementer 委派" .claude/skills/gen-dev-workflow/references/token-budget-gate.md
grep -c "不得因此卡住等待 MCP 恢復" .claude/skills/gen-dev-workflow/references/token-budget-gate.md
```

---

### Task 2：更新 `SKILL.md` 主流程引用（對應 AC-2、AC-3、AC-4、AC-5）

- **複雜度等級**：`[原地修改]`（單檔 2 行異動、無公共 API 變更，命中派發煞車）
- **寫入檔案**：`.claude/skills/gen-dev-workflow/SKILL.md`
- **預估耗時**：2 分鐘

#### 精確改動內容

**位置 1：L248**
- **改動前**：
  ```markdown
  **主動中斷（非暫停）：** context > 150k 時依 Token Budget Gate 主動保存並切 session，這**不是暫停點，是保護性中斷**——續接時不問「繼續還是開新流程」，直接接回原 stage（見 [`references/token-budget-gate.md`](references/token-budget-gate.md)）。
  ```
- **改動後**：
  ```markdown
  **主動中斷（非暫停）：** context 進入**超限區**時依 Token Budget Gate 主動保存並切 session，這**不是暫停點，是保護性中斷**——續接時不問「繼續還是開新流程」，直接接回原 stage（見 [`references/token-budget-gate.md`](references/token-budget-gate.md)）。
  ```

**位置 2：L290**
- **改動前**：
  ```markdown
  - **Token 預算與強制交接機制**：[`references/token-budget-gate.md`](references/token-budget-gate.md)（涵蓋大於 150k 時強制打 WIP commit 並切換 session 的閉環處理）
  ```
- **改動後**：
  ```markdown
  - **Token 預算與強制交接機制**：[`references/token-budget-gate.md`](references/token-budget-gate.md)（涵蓋三段主動巡航區間，以及進入超限區時強制打 WIP commit 並切換 session 的閉環處理）
  ```

#### 驗證步驟（Task 2）

```bash
! grep -nE "60k|100k|150k|80k|120k|40%|60%" .claude/skills/gen-dev-workflow/SKILL.md
grep -n "超限區" .claude/skills/gen-dev-workflow/SKILL.md    # 預期命中 L248、L290 共 2 行
bash .claude/hooks/tests/test_retro_skill.sh                # 確認 SKILL.md 其他章節未受損
```

---

### Task 3：更新 `execution-modes.md` Quick 模式規則引用（對應 AC-2、AC-3、AC-4、AC-5）

- **複雜度等級**：`[原地修改]`（單檔 1 行異動、無公共 API 變更，命中派發煞車）
- **寫入檔案**：`.claude/skills/gen-dev-workflow/references/execution-modes.md`
- **預估耗時**：2 分鐘

#### 精確改動內容

**位置：L47**
- **改動前**：
  ```markdown
  - Token Budget Gate 照常適用（`> 150k` 切 session 規則不變；`100k ≤ context ≤ 150k` 的強制 MCP 委派不適用於 Quick 的直接實作步驟，Quick 模式本來就不委派 implementer）。
  ```
- **改動後**：
  ```markdown
  - Token Budget Gate 照常適用（見 [`token-budget-gate.md`](token-budget-gate.md)：**超限區**切 session 規則不變；**巡航降載區**的強制 MCP 委派不適用於 Quick 的直接實作步驟，Quick 模式本來就不委派 implementer）。
  ```

#### 驗證步驟（Task 3）

```bash
! grep -nE "60k|100k|150k|80k|120k|40%|60%" .claude/skills/gen-dev-workflow/references/execution-modes.md
grep -n "巡航降載區" .claude/skills/gen-dev-workflow/references/execution-modes.md   # 預期命中 L47
```

---

### Task 4：更新 `workflow-parallel.md` STAGE 3 審查收斂引用（對應 AC-2、AC-3、AC-4、AC-5）

- **複雜度等級**：`[原地修改]`（單檔 3 行異動、無公共 API 變更，命中派發煞車）
- **寫入檔案**：`.claude/skills/gen-dev-workflow/references/workflow-parallel.md`
- **預估耗時**：2 分鐘

#### 精確改動內容

**位置 1：L66**
- **改動前**：
  ```markdown
  > ⚠️ **Context 警戒收斂**：若 `100k ≤ context ≤ 150k`（依 Token Budget Gate 警戒區間；`context > 150k` 則強制切 session），為防中斷，一律收斂為僅派發 `correctness` + `過度工程`，其餘維度改由主 Reviewer 親自速審。
  ```
- **改動後**：
  ```markdown
  > ⚠️ **Context 巡航降載收斂**：若主對話處於**巡航降載區**（定義見 [`token-budget-gate.md`](token-budget-gate.md)；進入**超限區**則強制切 session），為防中斷與品質劣化，一律收斂為僅派發 `correctness` + `過度工程`，其餘維度改由主 Reviewer 親自速審。
  ```

**位置 2：L73–L75**
- **改動前**：
  ```js
  // 若 context 處於 100k ~ 150k 警戒區間，收斂為空（只派發基線 2 個，其餘主審速審）
  const activeSpecialLenses = []
  if (!isNearTokenBudgetLimit) {
  ```
- **改動後**：
  ```js
  // 若 context 處於巡航降載區（定義見 token-budget-gate.md），收斂為空（只派發基線 2 個，其餘主審速審）
  const activeSpecialLenses = []
  if (!isInCruisingZone) {
  ```

#### 驗證步驟（Task 4）

```bash
! grep -nE "60k|100k|150k|80k|120k|40%|60%" .claude/skills/gen-dev-workflow/references/workflow-parallel.md
grep -nE "巡航降載區|isInCruisingZone" .claude/skills/gen-dev-workflow/references/workflow-parallel.md   # 預期命中 L66、L73、L75
grep -c "主審兜底契約" .claude/skills/gen-dev-workflow/references/workflow-parallel.md                    # 預期 ≥ 1，確認不變式未動
```

---

### Task 5：對齊 `delegation-and-parallel.md` 並行超限語彙（對應 AC-4、AC-5）

- **複雜度等級**：`[原地修改]`（單檔 1 行異動、無公共 API 變更，命中派發煞車）
- **寫入檔案**：`.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md`
- **預估耗時**：1–2 分鐘

#### 精確改動內容

**位置：L152**
- **改動前**：
  ```markdown
  | context 在並行中途超標 | 等當前所有並行單元跑完（不切在半途）→ 才執行 Token Gate 的切 session 閉環 |
  ```
- **改動後**：
  ```markdown
  | context 在並行中途進入**超限區** | 等當前所有並行單元跑完（不切在半途）→ 才執行 [`token-budget-gate.md`](token-budget-gate.md) 的超限區切 session 閉環 |
  ```

#### 驗證步驟（Task 5）

```bash
! grep -nE "60k|100k|150k|80k|120k|40%|60%" .claude/skills/gen-dev-workflow/references/delegation-and-parallel.md
grep -n "超限區" .claude/skills/gen-dev-workflow/references/delegation-and-parallel.md   # 預期命中 L152
```

---

### Task 6：對齊 `state-machine.md` 中斷原因語彙（對應 AC-4）

- **複雜度等級**：`[原地修改]`（單檔 1 行異動、無公共 API 變更，命中派發煞車）
- **寫入檔案**：`.claude/skills/gen-dev-workflow/references/state-machine.md`
- **預估耗時**：1–2 分鐘

#### 精確改動內容

**位置：L137**
- **改動前**：
  ```markdown
  - `"context_budget"` → 因 context 超標主動切 session（見 [`token-budget-gate.md`](token-budget-gate.md)）
  ```
- **改動後**：
  ```markdown
  - `"context_budget"` → 因 context 進入**超限區**主動切 session（見 [`token-budget-gate.md`](token-budget-gate.md)）
  ```

#### 驗證步驟（Task 6）

```bash
! grep -nE "60k|100k|150k|80k|120k|40%|60%" .claude/skills/gen-dev-workflow/references/state-machine.md
grep -n "超限區" .claude/skills/gen-dev-workflow/references/state-machine.md   # 預期命中 L137
```

---

## 5. 端到端驗收指令與預期輸出（STAGE 2 收尾，對應 AC-1～AC-7）

完成 T1–T6 後，於 worktree 根目錄執行以下全部指令，逐項核對預期輸出：

```bash
# AC-2：舊硬編碼數字零殘留（預期：空輸出、exit 1）
grep -rnE "60k|100k|150k" .claude/skills/gen-dev-workflow/ .claude/agents/ || echo "PASS: AC-2 (0 hits)"

# AC-3：新百分比與 200k 換算僅存在於 token-budget-gate.md（預期：列出唯一檔名 token-budget-gate.md）
grep -rlE "80k|120k|40%|60%" .claude/skills/gen-dev-workflow/ .claude/agents/
# 預期精確輸出：
# .claude/skills/gen-dev-workflow/references/token-budget-gate.md

# AC-1 & AC-4：統一區間語彙涵蓋全部 6 檔（預期：每檔皆 ≥ 1）
grep -rcE "正常區|巡航降載區|超限區" \
  .claude/skills/gen-dev-workflow/references/token-budget-gate.md \
  .claude/skills/gen-dev-workflow/SKILL.md \
  .claude/skills/gen-dev-workflow/references/execution-modes.md \
  .claude/skills/gen-dev-workflow/references/workflow-parallel.md \
  .claude/skills/gen-dev-workflow/references/delegation-and-parallel.md \
  .claude/skills/gen-dev-workflow/references/state-machine.md

# AC-6：異動範圍邊界核對（以 origin/main 為基準涵蓋 committed + staged + unstaged，並以 git status 檢查 untracked）
# 預期僅含：
#   - 6 個 workflow 檔：
#     .claude/skills/gen-dev-workflow/SKILL.md
#     .claude/skills/gen-dev-workflow/references/token-budget-gate.md
#     .claude/skills/gen-dev-workflow/references/execution-modes.md
#     .claude/skills/gen-dev-workflow/references/workflow-parallel.md
#     .claude/skills/gen-dev-workflow/references/delegation-and-parallel.md
#     .claude/skills/gen-dev-workflow/references/state-machine.md
#   - STAGE 1 帶入的 2 份規劃文件：
#     docs/features/2026-12-08-context-proactive-cruising.md
#     docs/plans/2026-12-08-context-proactive-cruising.md
git diff --name-only origin/main
git status --short
# 禁止異動路徑斷言（預期 0 命中；exit 0 代表通過）：
! git diff --name-only origin/main | grep -E '^(wf-state\.sh|\.claude/skills/gen-dev-workflow/scripts/wf-state\.sh|\.claude/hooks/|docs/brainstorm/|docs/architecture/)'

# AC-7：既有 9 支 hook / state 測試全數通過（預期：全部 exit 0）
bash .claude/hooks/tests/test_dangerous_bash.sh
python3 .claude/hooks/tests/test_delegate_cwd_logic.py
bash .claude/hooks/tests/test_project_settings_hooks.sh
bash .claude/hooks/tests/test_retro_skill.sh
bash .claude/hooks/tests/test_wf_dev_log.sh
bash .claude/hooks/tests/test_wf_state_done_reentry.sh
bash .claude/hooks/tests/test_wf_state_rework_verdict.sh
bash .claude/hooks/tests/test_wf_state_total_tasks.sh
bash .claude/hooks/tests/test_worktree_freeze.sh
```

**AC-5 人工核對清單（審查 `git diff origin/main` 時逐項勾選）**：
- [ ] Quick 模式：`execution-modes.md` 與 `token-budget-gate.md` 皆明載「巡航降載區強制 MCP 委派不適用於 Quick 直接實作步驟；超限區切 session 規則照常適用」。
- [ ] Batch 模式：`token-budget-gate.md` 明載「單項進入超限區只處理該項 state 檔，批次檔不動、游標不前進、絕不因此 `batch-done`」。
- [ ] 並行執行：`delegation-and-parallel.md` 明載「並行中途進入超限區，等當前所有並行單元跑完才切 session」。
- [ ] MCP 不可用：`token-budget-gate.md` 明載「巡航降載區 MCP 不可用時走 Fallback 或按超限區規則切 session，不得卡住等待」。
- [ ] 保護性中斷：`SKILL.md` 與 `token-budget-gate.md` 明載「非暫停點、續接讀到 `interrupted_by: context_budget` 直接接回原 stage 不問重開」。
- [ ] STAGE 3 主審兜底：`workflow-parallel.md` 維持「收斂為僅派發 `correctness` + `過度工程`，其餘維度主 Reviewer 速審兜底並記錄理由」。

---

## 6. 回滾方案

本次變更為純 Markdown 規範文件更新，未修改任何執行期腳本、hook 或 state schema：
- **合併前（worktree 內）**：先執行 `git status` 確認以下 6 個路徑沒有需要保留的其他本地修改，再明確列出這 6 個檔案路徑執行還原（勿對整個 `.claude/skills/gen-dev-workflow/` 目錄還原，以免誤捨棄目錄內其他無關檔案的未提交變更）：
  ```bash
  git restore --source=origin/main --staged --worktree -- \
    .claude/skills/gen-dev-workflow/SKILL.md \
    .claude/skills/gen-dev-workflow/references/delegation-and-parallel.md \
    .claude/skills/gen-dev-workflow/references/execution-modes.md \
    .claude/skills/gen-dev-workflow/references/state-machine.md \
    .claude/skills/gen-dev-workflow/references/token-budget-gate.md \
    .claude/skills/gen-dev-workflow/references/workflow-parallel.md
  ```
  （`.agents/skills` 為 symlink，自動同步復原）；若 STAGE 2 期間已產生獨立 commit 且欲一併撤回提交歷史，須先執行 `git status --short` 檢查整個工作樹（若有計畫文件等其他已追蹤或未追蹤檔的未提交修改需保留，先 `git stash push -u` 或先另行保存），再以 `git log --oneline <STAGE-2-前-SHA>..HEAD` 確認欲撤回的提交範圍，確認無誤後才執行 `git reset --hard <STAGE-2-前-SHA>`。
- **合併後**：執行任何 `git revert` 前，先執行 `git status --short` 與 `git diff --cached --quiet` 確認工作樹乾淨且暫存區為空（若暫存區有不相關修改，先 `git stash` 保存或取消暫存，避免於 `--no-commit` 後一併誤提交）。確認乾淨後，若為 merge commit 合併，執行 `git revert -m 1 <merge-sha>`（指定主線父節點）；若為多筆 commit 直接併入（rebase／fast-forward），執行 `git revert --no-commit <oldest-pr-commit>^..<newest-pr-commit> && git commit`（或從新到舊按逆序逐筆 `git revert` 全部 PR commits），即可乾淨無副作用回滾；所有既有與進行中的 workflow state 檔不受影響。

---

## 7. 可選執行方式

1. **派發煞車混合模式（推薦，嚴格對齊 `gen-dev-workflow` 規範）**：
   - T1（`快/便宜`）派發 `implementer` 改寫單一事實來源 `token-budget-gate.md`，由 `verifier`（Opus）獨立兩階段驗收。
   - T2–T6 全部命中派發煞車（`[原地修改]`，單檔 1–3 行且無公共 API 變更），由主進程原地逐檔修改並即刻執行各任務 grep 驗證，避免為 1–3 行純文字編輯浪費 5 次 subagent 冷啟動成本。
   - 收尾由主對話一次跑完 §5 端到端驗收（AC-1～AC-7）。
2. **純 Subagent-driven 模式**：
   - 若偏好所有檔案皆經獨立 implementer + verifier 隔離處理，可手動覆寫派發煞車：先跑 T1，待確認後將 T2–T6（5 檔寫入路徑完全不重疊）同批並行派發，最後執行 §5 整體驗收。
3. **Parallel session 模式**：
   - 在同一 worktree 開啟多個終端 session（例如 Session A 負責 T1，待確立後 Session B 負責 T2–T4、Session C 負責 T5–T6），各自改完不重疊的檔案後，由任一 session 統一執行 §5 端到端驗收與 `gen-commit`。
