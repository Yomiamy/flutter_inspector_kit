# 功能規格：Token Budget Gate 主動巡航控管（Context Proactive Cruising）

> **建立日期**：2026-12-08
> **關聯提案**：[`docs/brainstorm/2026-11-09-workflow-brainstorm.md`](../brainstorm/2026-11-09-workflow-brainstorm.md) 第三部分 §2.2 ACE-FCA / §3(B) 第 1 項（context 主動巡航）
> **狀態**：草案（What & Why，待 STAGE 0a 確認）
> **模式**：Sequence
> **需求來源**：gen-grill brief（Q1–Q5 已與使用者確認）

---

## 1. 背景與痛點（Why）

### 1.1 現況實查（以實際檔案與行號為準）

全倉實查 `.claude/skills/gen-dev-workflow/` 與 `.claude/agents/`（註：`.agents/skills` 為指向 `../.claude/skills` 的 symlink，`.claude/agents/` 與 `.agents/agents/` 皆無命中），現行 Token Budget Gate 規則與硬編碼數值分布如下：

| 位置 | 現況 |
|:---|:---|
| [`token-budget-gate.md:3`](../../.claude/skills/gen-dev-workflow/references/token-budget-gate.md#L3) | 評估時機僅列「每個 stage 切換前、以及 STAGE 2 每個任務完成後」，未納入 STAGE 3 審查 lens 收斂評估 |
| [`token-budget-gate.md:5-10`](../../.claude/skills/gen-dev-workflow/references/token-budget-gate.md#L5-L10) | 四段寫死絕對值：`< 60k`（正常）／`60k ≤ context < 100k`（提示精簡＋只回摘要）／`100k ≤ context ≤ 150k`（強制 MCP 委派）／`> 150k`（強制 checkpoint 切 session） |
| [`token-budget-gate.md:16, 32`](../../.claude/skills/gen-dev-workflow/references/token-budget-gate.md#L16) | 切 session 閉環觸發條件寫死 `` `> 150k` ``；批次模式說明寫死「不該在單項內撞到 `150k`」 |
| [`SKILL.md:248, 290`](../../.claude/skills/gen-dev-workflow/SKILL.md#L248) | 「主動中斷（非暫停）」寫死 `context > 150k`；References 摘要寫死「大於 `150k` 時強制打 WIP commit 並切換 session」 |
| [`execution-modes.md:47`](../../.claude/skills/gen-dev-workflow/references/execution-modes.md#L47) | Quick 模式規則手寫 `` `> 150k` `` 與 `` `100k ≤ context ≤ 150k` `` |
| [`workflow-parallel.md:66, 73, 75`](../../.claude/skills/gen-dev-workflow/references/workflow-parallel.md#L66) | STAGE 3 Context 警戒收斂手寫 `` `100k ≤ context ≤ 150k` ``、`` `context > 150k` `` 與註解 `100k ~ 150k`；腳本條件旗標為 `isNearTokenBudgetLimit` |
| [`delegation-and-parallel.md:152`](../../.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md#L152) | 並行契約寫「context 在並行中途超標 → 等當前所有並行單元跑完 → 才執行 Token Gate 的切 session 閉環」（無寫死數字，未引用統一區間語彙與連結） |
| [`state-machine.md:128, 137`](../../.claude/skills/gen-dev-workflow/references/state-machine.md#L128) | `interrupted_by: "context_budget"` 說明為「因 context 超標主動切 session（見 `token-budget-gate.md`）」（無寫死數字） |
| [`wf-state.sh`](../../.claude/skills/gen-dev-workflow/scripts/wf-state.sh) 與 `.claude/hooks/` | 僅支援 `interrupted_by=context_budget` 欄位存取，完全不含任何 token 閾值常數 |

### 1.2 核心缺陷

1. **被動剎車允許在高污染區持續產出**：現行四段規則讓主對話在 `100k–150k`（200k 視窗的 50%–75%）持續執行、寫入決策並 commit，直到撞上 `> 150k`（75%）才強制切 session。長流程後段注意力衰減與歷史噪訊累積的產出早已落地，造成後段品質下滑。
2. **硬編碼絕對數字造成跨檔漂移與視窗綁死**：`60k / 100k / 150k` 散布在 4 個 workflow 文件中（`token-budget-gate.md`、`SKILL.md`、`execution-modes.md`、`workflow-parallel.md`）。這些絕對數值暗自假設 200k context window，無法適應不同視窗上限（如 1M 模型），且每次調整門檻都必須跨多檔人工搜尋替換，極易出現不同步。
3. **中間兩段人為割裂**：原 `60k–100k`（提示精簡＋摘要回報）與 `100k–150k`（強制 MCP 委派＋STAGE 3 收斂）同屬「在觸頂前主動控管 context 膨脹」的降載動作，拆成兩段反而延遲了高槓桿降載手段的介入時機。

### 1.3 借鏡什麼、不借鏡什麼

- **借 ACE-FCA（Dex Horthy / HumanLayer）的「40%–60% 主動巡航」**：不把 context 用到 75% 才踩剎車，而是將 40%–60% 定為主動巡航降載區、超過 60% 即主動 checkpoint 切 session，讓主對話長期工作在低污染區。
- **不借 Ralph 的「每輪重置即丟進度」**：本 workflow 已有 per-branch state 檔與 `interrupted_by=context_budget` 續接閉環，切 session 是「清空 context 但保留進度與決策」，不走無狀態重跑。
- **不造假精確的程式量測**：LLM 無法在 prompt 規則層面精確讀取自身 token 用量；維持啟發式百分比評估，不為此新增無實質強制力的 hook 或腳本。

---

## 2. 使用者故事

- **身為長流程開發者（主對話編排者）**：當我在 `gen-dev-workflow` 執行多個任務或跨階段開發時，系統在 context 進入 40%–60%（`巡航降載區`）時就提早切換到精簡回報、MCP 委派與精簡審查 lens；一旦超過 60%（`超限區`），在品質劣化前即自動保存進度並交接至新 session。
- **身為 workflow 維護者**：所有 context 閾值百分比與 200k 視窗對照只定義在 `token-budget-gate.md` 一處；其他文件一律使用統一的區間名稱引用，未來若調整門檻或切換不同 context 視窗大小，不需跨檔掃描與修補硬編碼數字。
- **身為 Quick / Batch / 並行模式使用者**：升級為三段百分比巡航後，既有的安全邊界（Quick 不對直接實作步驟套用 MCP 委派、Batch 撞上限絕不 `batch-done`、並行中途超限等當前批次跑完再切）全數維持不變。

---

## 3. 行為規格（What）

### 3.1 單一事實來源與統一區間命名

**唯一規則定義處**：`.claude/skills/gen-dev-workflow/references/token-budget-gate.md`。

三段區間採**互斥且窮盡**（覆蓋 $[0\%, 100\%]$ 無缺口、無重疊）的視窗占比劃分，並確立**統一區間語彙**供所有 workflow 文件引用：

| 統一區間名稱 | Context 用量（視窗占比） | 200k 視窗對應（**僅此檔附註**） | 行為 |
|:---|:---|:---|:---|
| **正常區** | `< 40%` | `< 80k` | 正常流程，不做任何降載或提示。 |
| **巡航降載區** | `40% ≤ context ≤ 60%` | `80k–120k` | ⚠️ 主動巡航降載（詳細行動見 §3.3）：提示使用者當前用量、委派只回摘要、完整流程強制 MCP 委派（含不可用 Fallback）、STAGE 3 多 angle 審查收斂至核心基線。 |
| **超限區** | `> 60%` | `> 120k` | ⛔ **強制 checkpoint，主動切 session** — 執行「超限區切 session 閉環」（見 §3.4）。 |

**跨檔引用規範（Single Source of Truth 契約）**：
- **僅 `token-budget-gate.md`** 可出現百分比數值（`40%`、`60%`）與 200k 視窗換算附註（`< 80k`、`80k–120k`、`> 120k`）。
- 其他所有 workflow 文件（`SKILL.md`、`execution-modes.md`、`workflow-parallel.md`、`delegation-and-parallel.md`、`state-machine.md`）**禁止出現任何絕對 token 數值**（不得出現 `60k`、`80k`、`100k`、`120k`、`150k`），一律以統一區間名稱（**正常區**／**巡航降載區**／**超限區**）搭配連結指向 `token-budget-gate.md`。

### 3.2 評估時機（三個觸發點）

任何執行 `gen-dev-workflow`（`sequence`／`quick`／`jump`／`batch`）的主對話，於以下**三個時機**評估主對話 context 所在區間並執行對應行動：

1. **每個 stage 切換前**
2. **STAGE 2 每個任務（或每批並行任務）完成後**
3. **STAGE 3 決定多 angle 對抗式審查 lens 數量時**（已 opt-in `Workflow` 時，對照 `workflow-parallel.md` 適用點 3）

### 3.3 巡航降載區（`40% ≤ context ≤ 60%`）行為細節

合併並前置原 `60k–100k` 與 `100k–150k` 的所有防膨脹措施，進入**巡航降載區**即同時生效：

1. **主動提示**：提示使用者「context 已達 `<用量>`，進入巡航降載區，自動啟用精簡模式」。
2. **精簡委派回報**：委派 subagent 時要求只回報摘要，不回貼完整 diff 或大檔全文回主對話（註：主對話將 implementer 回報轉交 STAGE 2 verifier 做 dev-log 對照時，既有原文轉交契約不受影響）。
3. **強制 MCP 委派（完整流程且 MCP 可用時）**：implementer／publisher 強制走 MCP 委派（不在主對話自行讀大檔），主對話只保留高層判斷。
   - **MCP 不可用時**：走既定 Fallback 或直接依**超限區**規則切 session，**絕不**卡住等待 MCP 恢復。
   - **Quick 模式例外**：Quick 模式本無 implementer 委派，此項強制 MCP 委派不適用於 Quick 模式的直接實作步驟。
4. **STAGE 3 多 angle 審查收斂**（已 opt-in `Workflow` 時）：依 `workflow-parallel.md` 適用點 3，一律收斂為僅派發核心基線 2 個 lens（`correctness` + `過度工程`），專門 lens（`security`、`回歸風險`、`測試覆蓋`）不額外派發獨立子 agent，改由主 Reviewer 親自速審並依「主審兜底契約（Guard Clause Record）」於報告明載免除理由與覆核結果。

### 3.4 超限區（`> 60%`）切 session 閉環與續接

觸發條件由原 `> 150k` 改為進入**超限區**；完整 5 步交接閉環與續接行為**全數保留不變**：

1. **完成最小單元**：完成當前正在進行的最小單元（如 STAGE 2 的當前任務，或並行中的當前批次），不切在半途。
2. **寫入中斷標記**：`wf-state.sh set <檔> interrupted_by=context_budget`（已建 branch 寫 `<branch-slug>.json`；STAGE 0a/0b 尚無 branch 寫 `.pending-<wf-id>.json`，必含 `workflow_id`）。
3. **保存磁碟與思路**：若有未 commit 的變更，依 `gen-commit` 規則先 commit；若當前任務在緩衝內收不了尾被迫半途切，打 WIP commit 並在 message 附上交接筆記（做到哪、下一步、為何選此作法）。
4. **告知識別碼**：明確告知使用者 `<wf-id 或 branch-slug>`、當前 `<用量>` 與已保存至 `STAGE <N>`，請使用者開新 session 後輸入「繼續」或 `/gen-dev-workflow`。
5. **立即停止**：不再推進任何後續 stage。

**續接行為（不變）**：新 session 讀到 `"interrupted_by": "context_budget"` 時，視為系統保護性中斷（**非暫停點**），不問「繼續還是開新流程」，直接從 state 記錄的 `STAGE <N>` 接續。

### 3.5 跨模式與並行不變式（必須完整保留）

| 面向 | 既有不變式 | 在三段巡航規則下的對應 |
|:---|:---|:---|
| **Quick 模式**（`execution-modes.md`） | Token Budget Gate 照常適用；Quick 不委派 implementer | **超限區**切 session 規則照常適用；**巡航降載區**的強制 MCP 委派不適用於 Quick 的直接實作步驟（其餘如提示精簡仍適用） |
| **Batch 模式**（`token-budget-gate.md`） | 單項撞上限只處理該項 state 檔，不動批次檔與游標，**絕不**因此 `batch-done` | 單項進入**超限區**時，照超限區閉環處理該項自己的 state 檔；批次檔不動、游標不前進、**絕不 `batch-done`**，續接後回到同一項的 STAGE N |
| **並行執行**（`delegation-and-parallel.md`） | 並行中途超標不切在半途 | 並行中途進入**超限區**時，等當前所有並行單元跑完，才執行 `token-budget-gate.md` 的超限區切 session 閉環 |
| **MCP 不可用**（`token-budget-gate.md`） | 不得為等待 MCP 恢復而卡死 | **巡航降載區**遇 MCP 不可用時，走 Fallback 或直接按**超限區**規則切 session |
| **保護性中斷語意**（`SKILL.md`） | 切 session 不是暫停點，續接不問重開 | 進入**超限區**觸發的主動中斷仍非暫停點，續接直接接回原 stage |
| **STAGE 3 主審兜底**（`workflow-parallel.md`） | 收斂專門 lens 不等於放棄維度 | **巡航降載區**收斂專門 lens 為空（僅派 `correctness` + `過度工程`）時，主審須親自速審兜底並記錄理由；若已處於**超限區**則先切 session |

---

## 4. 設計判斷與 Trade-off

| # | 決策 | 選擇 | 捨棄方案與理由 |
|:---|:---|:---|:---|
| D1 | 區間數與命名 | 收斂為 3 段：**正常區**（`< 40%`）／**巡航降載區**（`40%–60%`）／**超限區**（`> 60%`） | 保留 4 段百分比（如 `<30% / 30–40% / 40–60% / >60%`）：原 `60k–100k` 與 `100k–150k` 本就是同性質的降載措施，拆兩段徒增判斷分支與記憶負擔，且壓縮正常作業區間；3 段最簡潔且精準對應 ACE-FCA 40%–60% 巡航理念 |
| D2 | 門檻單位 | 以視窗占比（百分比）為主規則，僅在 `token-budget-gate.md` 附註 200k 換算（`< 80k` / `80k–120k` / `> 120k`） | 改寫成新的絕對值（80k / 120k）並散落各檔：仍綁死 200k 視窗，遇到 1M 視窗或未來模型時立即過時，且持續存在跨檔漂移風險 |
| D3 | 邊界開閉區間 | `< 40%`、`40% ≤ context ≤ 60%`、`> 60%` | `40%–60%` 若採半開 `< 60%` 搭配 `> 60%` 會漏掉正好 `60%` 的邊界；現行閉區間與開區間配對覆蓋完整實數區間，零邊界漏洞 |
| D4 | 估算方式與零腳本改動 | 維持既有啟發式評估，不動 `wf-state.sh` 與任何 hook | 新增 hook 試圖從 transcript 計算 token 數：超出本案範圍、且不同宿主／壓縮狀態下檔案大小與實際 context token 並無穩定線性對應，引入高維護成本的假精確 |
| D5 | `.agents/skills/` 同步處理 | 不另列改動清單 | 實查確認 `.agents/skills` 為指向 `../.claude/skills` 的 symlink（同 inode `169167951`），修改 `.claude/skills/gen-dev-workflow/` 即自動生效；`.claude/agents/` 與 `.agents/agents/` 均無引用 |

---

## 5. 範圍邊界

### 包含（In Scope）

1. 改寫 `.claude/skills/gen-dev-workflow/references/token-budget-gate.md` 為三段百分比巡航規則（含統一區間名稱、三個評估時機、唯一 200k 換算附註、完整保留既有不變式與切 session 閉環）。
2. 更新所有跨檔引用處，全面改以統一區間語彙（`巡航降載區`／`超限區`）引用 `token-budget-gate.md`，清除所有散落的 `60k / 100k / 150k` 硬編碼數字：
   - `.claude/skills/gen-dev-workflow/SKILL.md`
   - `.claude/skills/gen-dev-workflow/references/execution-modes.md`
   - `.claude/skills/gen-dev-workflow/references/workflow-parallel.md`
   - `.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md`（對齊區間語彙並補連結）
   - `.claude/skills/gen-dev-workflow/references/state-machine.md`（對齊區間語彙）

### 不包含（Out of Scope）

- 修改 `wf-state.sh` 或其 state JSON schema（`interrupted_by="context_budget"` 維持原狀）。
- 新增或修改任何 `.claude/hooks/` 腳本或測試（既有 hook 測試僅跑回歸驗證）。
- 順手夾帶 brainstorm 中的其他 context 提案：
  - **H1**（Subagent 40 行回報上限＋暫存原證落盤）
  - **H2**（主指揮 200 行預消化＋5 分鐘 Prompt Cache 密集回合）
  - **§3 提案 3**（`wf-truncate.sh` shell 輸出截斷）
  - 獨立 `HANDOFF.md` 檔產生機制
- 同步更新 `docs/brainstorm/` 與 `docs/architecture/`（依流程紀律留待 STAGE 6 `gen-sync-docs-by-branchs` 處理）。
- 修改歷史文件（`docs/features/`、`docs/plans/` 既有紀錄維持原貌）。

---

## 6. 破壞性分析

| 受影響對象 | 影響評估 | 處置 |
|:---|:---|:---|
| 進行中的 workflow state 檔（`.pending-*.json`／`<branch-slug>.json`） | `interrupted_by` 欄位值維持 `"context_budget"`，schema 零變動 | 零破壞，100% 向後相容 |
| `wf-state.sh` 與 `.claude/hooks/*` | 完全不修改任何腳本或 hook | 零破壞，既有 9 支 hook/state 測試維持全數通過 |
| Quick / Batch / 並行模式行為邊界 | 所有模式例外與並行等待規則完整保留（見 §3.5） | 零破壞，僅觸發門檻由被動 75% 提前至主動 40%–60%／>60% |
| 長流程切 session 頻率 | 切 session 門檻由 150k（75%）提前至 > 60%（200k 下約 > 120k），單一長任務較早觸發降載或換 session | **刻意設計效果**：以提早換乾淨 context 換取長流程後段輸出品質，透過既有 state 檔閉環確保不丟進度 |
| `workflow-parallel.md` 腳本範例變數名 | 範例中 `isNearTokenBudgetLimit` 若更新為語意對齊巡航降載區（或保留註解說明）屬純文件偽碼，無任何執行期相依 | 0b 計畫確認註解與變數名語意一致即可 |

---

## 7. 驗收條件（Acceptance Criteria）

1. **AC-1 單一事實來源完整性**：`token-budget-gate.md` 明確定義三段統一區間名稱（**正常區** `< 40%`、**巡航降載區** `40% ≤ context ≤ 60%`、**超限區** `> 60%`），列出全部三個評估時機（stage 切換前、STAGE 2 任務完成後、STAGE 3 決定多 angle 審查 lens 數量時），並僅在該檔附註 200k 視窗對應換算（`< 80k`、`80k–120k`、`> 120k`）。
2. **AC-2 舊硬編碼數字零殘留**：執行以下命令輸出為空（0 命中）：
   ```bash
   grep -rnE "60k|100k|150k" .claude/skills/gen-dev-workflow/ .claude/agents/
   ```
3. **AC-3 跨檔不重複硬編碼新數字**：執行以下命令僅命中 `token-budget-gate.md`（其餘 workflow 與 agent 檔 0 命中）：
   ```bash
   grep -rnE "80k|120k|40%|60%" .claude/skills/gen-dev-workflow/ .claude/agents/
   ```
4. **AC-4 統一區間語彙一致引用**：`SKILL.md`、`execution-modes.md`、`workflow-parallel.md`、`delegation-and-parallel.md`、`state-machine.md` 全部改以統一區間名稱（`巡航降載區`／`超限區`）引用 `token-budget-gate.md`，不再各自重述門檻數值。
5. **AC-5 既有不變式完整保留**：人工逐項核對 §3.5 全部 6 項不變式（Quick 不適用 MCP 委派、Batch 撞上限不動批次檔且絕不 `batch-done`、並行中途超限等當前批次跑完再切、MCP 不可用走 Fallback 或切 session 不卡死、超限切 session 屬保護性中斷非暫停點、STAGE 3 收斂後主審仍兜底記錄）皆完整保留於對應檔案。
6. **AC-6 腳本與 Hook 零變動**：`git diff --name-only` 確認未觸碰 `wf-state.sh`、`.claude/hooks/*`、`docs/brainstorm/*`、`docs/architecture/*`。
7. **AC-7 既有測試全數通過**：`.claude/hooks/tests/` 下所有既有測試腳本（`test_dangerous_bash.sh`、`test_delegate_cwd_logic.py`、`test_project_settings_hooks.sh`、`test_retro_skill.sh`、`test_wf_dev_log.sh`、`test_wf_state_done_reentry.sh`、`test_wf_state_rework_verdict.sh`、`test_wf_state_total_tasks.sh`、`test_worktree_freeze.sh`）皆維持 exit 0。

---

## 8. 需同步的檔案清單

| 檔案 | 現行位置 | 改動摘要 |
|:---|:---|:---|
| `.claude/skills/gen-dev-workflow/references/token-budget-gate.md` | 第 3, 5–10, 16, 27, 32 行 | 改為三段百分比規則（正常區／巡航降載區／超限區），補齊第 3 個評估時機（STAGE 3 lens 數量決定），僅於此檔附註 200k 視窗換算（`< 80k`、`80k–120k`、`> 120k`）；將閉環與批次說明中的 `150k` 改為「超限區」；保留全部交接與續接契約 |
| `.claude/skills/gen-dev-workflow/SKILL.md` | 第 248, 290 行 | 將 `context > 150k` 與「大於 150k 時」改為「進入超限區時」，引用 `references/token-budget-gate.md` |
| `.claude/skills/gen-dev-workflow/references/execution-modes.md` | 第 47 行 | 將 `` `> 150k` `` 與 `` `100k ≤ context ≤ 150k` `` 改為引用 `token-budget-gate.md` 的**超限區**與**巡航降載區**，保留 Quick 直接實作不適用強制 MCP 委派的說明 |
| `.claude/skills/gen-dev-workflow/references/workflow-parallel.md` | 第 66, 73, 75 行 | 將警戒收斂條件與偽碼註解中的 `100k–150k`／`> 150k` 改為引用 `token-budget-gate.md` 的**巡航降載區**／**超限區**；維持僅派 `correctness` + `過度工程` 與主審速審兜底不變式 |
| `.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md` | 第 152 行 | 將「context 在並行中途超標」對齊為「context 在並行中途進入**超限區**」，並補上 `token-budget-gate.md` 連結，保留「等當前所有並行單元跑完才切 session」不變式 |
| `.claude/skills/gen-dev-workflow/references/state-machine.md` | 第 137 行 | 將 `"context_budget"` 說明中的「因 context 超標」對齊為「因 context 進入**超限區**（見 [`token-budget-gate.md`](token-budget-gate.md)）」 |
