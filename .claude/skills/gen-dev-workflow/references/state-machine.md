# 狀態追蹤（gen-dev-workflow 參考）

> 本檔是 `gen-dev-workflow` 主 skill 的狀態機參考。主檔（`../SKILL.md`）在需要 state 操作時指向這裡。
> guard 的唯一真實來源是 `../scripts/wf-state.sh`——本檔描述如何使用它，腳本本身才是強制點。

每個 stage 開始前，輸出一行進度提示。**前綴帶流程識別**（pending 階段帶 `<wf-id>`，已建 branch 後帶 branch slug），讓多個並行 workflow 的輸出能一眼分辨：

```text
[wf-1717400000-3f9a] [0a/5] 撰寫功能規格中...   ← 尚無 worktree，帶 wf-id
[feature-202605-42-cart] [1/5] 建立 Issue + Worktree 中...  ← 已建 worktree，帶 slug
[feature-202605-42-cart] [2/5] 實作中（共 N 個任務）...
[feature-202605-42-cart] [3/5] 審查中...
[feature-202605-42-cart] [4/5] 發布準備中...
[feature-202605-42-cart] [5/5] 完成 ✦ PR: <URL>
```

## 狀態機腳本（唯一存取入口，強制）

state 檔的**所有**建立、讀取、更新一律透過本 skill 的 `scripts/wf-state.sh`，**絕不手寫或手改 JSON**。guard 在腳本裡，不在本文件裡：

- **schema 校驗 + 原子寫入**：先寫 tmp、`jq` 驗過才 `mv`——壞資料進不了磁碟，寫到一半中斷也不會留下半套 state。
- **stage 轉移合法性**：sequence 模式接受 `0a→0b→1→2→3→4`、`3→2`（審查退回）、`4→done`，以及獨立入口銜接轉移 `4→5`、`5→4`、`5→5`、`4→6`、`5→6`、`6→done`，以及 `done→5`、`done→6`（STAGE 5／6 是 PR 發布後的獨立入口，流程已標 `done` 仍須可重入，否則 state 檔已存在、`init --mode jump` 亦被拒，無合法出路），其餘非法跳段直接 exit 1。quick/jump 模式不套用轉移表（quick 的階段本來就非正式、jump 是使用者明示跳段），但校驗與棘輪照常生效。
- **暫停點棘輪**：`stage-done` / `task-done` 之後 `awaiting_confirmation=true`，未帶 `--confirmed` 的 `advance` 一律拒絕。`--confirmed` 只能在**使用者真的在對話中確認後**帶上——跳過暫停點從「無聲遺忘」變成必須蓄意加旗標、在 Bash 歷史留下痕跡的動作。
- **STAGE 3 退回與裁決閘門**（退回規則不分模式；3→4 閘門僅 sequence）：
  - `3→2` 退回（任何模式）須帶 `--reason "<摘要>"`（空白視同未帶），腳本把 `{reason, at}`（`at` 為 UTC ISO 8601）追加到 `rework_history`；`--reason` 用在其他轉移一律拒絕，避免誤以為理由已被記錄。
  - `rework_history` 已有 2 筆時，再退回視同暫停點：未帶 `--confirmed` 即拒絕，**不看 `pause_level`**，拒絕訊息列出歷次理由。`rework_history` 不可 `set`、永不重置。
  - **計畫更新硬閘門（`plan_sha256`）**：進入 STAGE 3（任何模式 `advance <檔> 3` 與 `init --stage 3`）時，若 `state.plan` 非空，腳本會驗證計畫檔存在可讀並快照其 SHA-256 至 `plan_sha256`（缺檔或空字串直接拒絕，防漏搬計畫檔讓閘門失效）；`plan` 為 `null` 則記 `null`。`3→2` 退回在 `state.plan` 非空時，強制驗證計畫檔存在可讀、含非空白內容，且雜湊異於進入 STAGE 3 時的 `plan_sha256`（原地修訂原檔，或新建含實質修訂之檔案後 `set plan=<新路徑>` 皆放行；零修改複製檔被拒；`--confirmed` 不可繞過）。`state.plan == null` 豁免；舊 state 檔缺 `plan_sha256` 或於 STAGE 3 才首次由 `null` 綁定 `plan` 時，驗證檔案存在非空即放行，下次進 3 自動補建基準。第 3 次起退回會先命中上限詢問使用者，確認「再修」後再檢核計畫更新。
  - **強制力範圍**：退回上限與計畫更新閘門只在 sequence 由腳本完整強制。jump 下是**軟約束**——jump 的 `stage-done` 可直接改 stage 標籤、且無轉移表可走 `3→4→2`，都繞得過 `3→2` 這條邊；jump 的價值是理由留痕、計畫同步與正常路徑上的提醒，不是防繞過。
  - sequence 的 `3→4` 須先 `set review_verdict`：放行 ⇔ `PASS` 且 `review_concerns` 為空，或 `CONCERNS` 且 `review_concerns` 非空；`null`、`FAIL`、矛盾組合一律拒絕，`--confirmed` 不可覆寫。jump 不強制（可 `init --stage 4` 直接進 4，閘門形同虛設），但主對話照常寫入裁決供 publisher 使用。
  - 任何模式 `advance <檔> 3` 都清空 `review_verdict`／`review_concerns`（裁決只屬於本輪審查），並依當前 `state.plan` 重算 `plan_sha256`；`rework_history` 不動。

| 時機 | 指令 |
|------|------|
| 流程啟動（STAGE 0a） | `wf-state.sh init` → 回傳 pending 檔路徑（內含 wf-id） |
| jump / quick 啟動（已知 branch） | `wf-state.sh init --mode jump\|quick --stage <S> --branch <branch>` |
| STAGE 1 建好 worktree | `wf-state.sh promote <pending-檔> --branch <branch> --dest <worktree>/.claude/workflow-state`（自動推進至 stage 1，詳見下方生命週期表） |
| 欄位更新（spec/plan/issue/pr…） | `wf-state.sh set <檔> k=v`（`stage`、`awaiting_confirmation`、`rework_history`、`plan_sha256` **改不了**，防繞過閘門與棘輪） |
| STAGE 2 起手設定總任務數 | `wf-state.sh set <檔> total_tasks=<N>`（依實作計畫設定，啟動 STAGE 3 任務完成度檢驗閘門） |
| stage 完成、進入暫停點 | `wf-state.sh stage-done <檔> <stage>` |
| STAGE 2 單一任務完成 | `wf-state.sh task-done <檔> <n>` |
| 使用者確認（stage 不變，如 STAGE 2 任務間） | `wf-state.sh confirm <檔>` |
| 使用者確認並推進 stage | `wf-state.sh advance <檔> <next> --confirmed` |
| STAGE 3 記錄審查裁決 | `wf-state.sh set <檔> review_verdict=PASS\|CONCERNS\|FAIL`；`CONCERNS` 同一次 `set` 帶 `review_concerns="$(cat <未結案項檔案>)"`（先寫成檔案，理由見下方欄位說明） |
| STAGE 3 退回 STAGE 2 | 有 `state.plan` 時先修訂計畫檔（如於檔尾附加 `## Rework #N` 記錄審查修正項，或新建計畫檔後 `set plan=<新路徑>`），再執行 `wf-state.sh advance <檔> 2 --reason "<摘要>"`（`stage-done 3` 標了等待確認時須加 `--confirmed`；已退回 2 次後不論 `pause_level` 都須先取得使用者確認並加 `--confirmed`；未更新計畫即使帶 `--confirmed` 仍被拒） |
| 設定暫停粒度 | `wf-state.sh init --pause-level strict\|balanced\|autonomous`，或中途 `wf-state.sh set <檔> pause_level=<L>`（見主檔 [`../SKILL.md`](../SKILL.md) 的「暫停粒度」章節） |
| 建立批次佇列 | `wf-state.sh batch-init <項目> ... [--pause-level <L>]` → 回傳批次檔路徑 |
| 取批次下一項 | `wf-state.sh batch-next [<檔>]`（全跑完回傳 `DONE`；省略檔名自動定位唯一批次） |
| 批次項目完成 / 失敗 | `wf-state.sh batch-done [<檔>] [--pr <url>] [--branch <b>]` ／ `batch-fail [<檔>] [--note <s>]` |
| 中止批次 | `wf-state.sh batch-abort [<檔>]`（只刪批次檔，branch/PR/worktree 保留） |
| 續接時讀取 | `wf-state.sh get <檔>`（讀取即校驗，腐壞檔立即失敗而非靜默續接） |

> 腳本路徑：`.claude/skills/gen-dev-workflow/scripts/wf-state.sh`（相對當前工作目錄的 repo root；`cd` 進 worktree 後用 worktree 內的同路徑 checkout）。

## 狀態檔：每個 workflow 一個檔，用 branch 命名

**STAGE 1 之後（已建 worktree）的隔離 key 是工作目錄本身。** 自 STAGE 1 起每個 workflow 都在自己的 worktree 內，state 檔自然分開存放於各自 worktree 的 `.claude/workflow-state/`，不會與其他 workflow 或主 repo 衝突，比舊版「同目錄切 branch」更徹底——連檔名撞名的可能性都不存在。

**STAGE 0a/0b（尚無 worktree）階段**：這段仍在**原 repo 目錄**下執行（規劃階段不需要獨立工作區），此時多個並行 workflow 仍共用同一個 `.claude/workflow-state/`，隔離 key 維持 `<wf-id>`（見下方說明）。

**檔案路徑規則：**

```text
<worktree-path>/.claude/workflow-state/<branch-slug>.json   ← 已建 worktree 的 workflow（STAGE 1 之後，存於新 worktree 內）
.claude/workflow-state/.pending-<wf-id>.json                ← 尚無 worktree 時的暫存（STAGE 0a / 0b，存於原 repo）
```

- `<branch-slug>`：當前 branch 名稱把 `/` 換成 `-`。
  例：`feature/202605/42-cart` → `feature-202605-42-cart.json`
- `<wf-id>`：**workflow-id**，流程啟動當下產生的唯一識別碼，格式 `wf-<epoch>-<rand4>`
  （`echo "wf-$(date +%s)-$(head -c2 /dev/urandom | xxd -p)"`，例 `wf-1717400000-3f9a`）。
  即使兩個流程在「同一秒、同一 base branch」上同時啟動，`<rand4>` 也保證檔名不撞。

**workflow-id 是 pending 階段的隔離 key（取代舊的「靠 context 記住路徑」）：**

舊設計把「本 session 對應哪個 pending 檔」只存在對話 context 裡——session 一中斷，pending 檔就成了無主孤兒，新 session 因為還沒 branch 而推導不到它。改用 workflow-id 後，這個識別碼**同時寫進 state 檔內容、並由 session 在每次進度回報行帶上**，所以續接時能精準認領自己的 pending 檔，不會誤撿別人的。

```json
// .pending-<wf-id>.json 內容（STAGE 0a/0b 階段，由 wf-state.sh init 產生，勿手寫）
{
  "schema_version": 1,
  "workflow_id": "wf-1717400000-3f9a",
  "stage": "0a",
  "mode": "sequence",
  "branch": null,
  "spec": null,
  "plan": null,
  "completed_tasks": [],
  "awaiting_confirmation": false
}
```text

進度回報行格式（每次 stage 切換、每個任務完成時輸出）：
```text
[wf-1717400000-3f9a] [1/5] 建立 Issue + Worktree 中...
```text
worktree 建立後改帶 branch slug，不再需要 workflow-id：
```text
[feature-202605-42-cart] [2/5] 實作中（共 5 個任務）...
```text

**state 檔生命週期（解決「尚無 worktree」這個唯一邊界）：**

| 時機 | 動作 |
|------|------|
| STAGE 0a 啟動（流程剛開始，還沒 worktree，在原 repo 目錄） | `wf-state.sh init` → 腳本產生 `<wf-id>` 並於原 repo 建 `.pending-<wf-id>.json` → 之後進度行都帶 `[<wf-id>]` |
| STAGE 0b 產出實作計畫後 | 執行 `wf-state.sh set <檔> plan=<計畫路徑>` 綁定計畫（plan-verifier 初審期間若 planner 改寫至新檔，進入使用者確認前（READY，或第 2 次修正後仍 REVISE 而使用者決定照用）須重跑 `set plan=<最終路徑>`，STAGE 1 搬運與 STAGE 3 快照皆依 `state.plan`；STAGE 1 `promote` 原樣保留，進 STAGE 3 自動快照 `plan_sha256` 啟用退回計畫更新閘門） |
| STAGE 1 建好 worktree 後 | `wf-state.sh promote <pending-檔> --branch <branch> --dest <worktree>/.claude/workflow-state` → 腳本補上 `branch` 欄位（`workflow_id` 保留，便於追溯）、自動將 `stage` 推進為 `"1"`、寫入新 worktree、刪除原 repo 的 pending 檔；主對話 `cd` 進新 worktree，完成後執行 `stage-done <檔> 1`。 |
| STAGE 2 起手 | 解析實作計畫總任務數 $N$，執行 `wf-state.sh set <檔> total_tasks=<N>`，啟動 STAGE 3 任務完成度檢驗閘門 |
| STAGE 1 之後每次寫入 | 對新 worktree 內的 `<branch-slug>.json` 跑 `set` / `stage-done` / `task-done` / `advance`，因 worktree 本身已隔離，零衝突 |
| 直接 jump 進 STAGE 1+（已知 branch，已在該 worktree 內） | 略過 pending，`wf-state.sh init --mode jump --stage <S> --branch <branch>` 直接建當前 worktree 的 `<branch-slug>.json` |

> 關鍵：pending 階段（原 repo 目錄）靠 `<wf-id>` 認領，避免多個並行 workflow 在同一目錄搶檔；STAGE 1 之後每個 workflow 各自在專屬 worktree 內，天然零衝突，不需要再靠命名規則互相禮讓。

**每個 stage 完成後寫入對應 state 檔**（一律經 `wf-state.sh`，以下 JSON 僅為 schema 參考），讓新 session 可以從中斷點繼續：

**sequence 模式**（正常流程跑到這裡）：
```json
{
  "schema_version": 1,
  "workflow_id": "wf-1717400000-3f9a",
  "stage": "2",
  "mode": "sequence",
  "spec": "docs/features/2026-05-03-cart.md",
  "plan": "docs/plans/2026-05-03-cart.md",
  "plan_sha256": null,
  "branch": "feature/202605/42-cart",
  "issue": 42,
  "pr": null,
  "completed_tasks": [1, 2],
  "total_tasks": 5,
  "interrupted_by": "context_budget",
  "review_verdict": null,
  "review_concerns": null,
  "rework_history": [],
  "awaiting_confirmation": false
}
```text

`interrupted_by` 欄位（可選）：記錄上次為何中斷，續接時用來決定第一句話。
- `"context_budget"` → 因 context 進入**超限區**主動切 session（見 [`token-budget-gate.md`](token-budget-gate.md)）
- `null` 或不存在 → 正常暫停（使用者主動離開）

`plan_sha256` / `review_verdict` / `review_concerns` / `rework_history`（STAGE 3 專用；舊檔缺席等同 `null` / `null` / `null` / `[]`）：
- `plan_sha256`：進入本輪 STAGE 3 當下 `state.plan` 的 64 位小寫 SHA-256 雜湊，**僅**於 `advance … 3` 與 `init --stage 3` 寫入（不可 `set`）。`3→2` 退回時用來驗證計畫檔確已修訂；退回後不須為修訂計畫另建獨立 commit，可併入 STAGE 2 依 `gen-commit` 提交（SHA-256 比對對兩種時機皆相容）。修訂建議格式（非強制）：在原計畫檔尾附加 `## Rework #N（YYYY-MM-DD）` 記錄審查意見與修正項目。
- `review_verdict`：本輪審查裁決 `PASS` / `CONCERNS` / `FAIL`，主對話依 reviewer 報告首行 `REVIEW: <V>` 寫入。退回期間（stage 2）保留可見，重新 `advance 3` 才清空。
- `review_concerns`：未結案項 markdown（一行一項）。`CONCERNS` 必填、`PASS` 必空；保留至 STAGE 4 供 publisher 寫進 PR 描述。
- `rework_history`：`[{reason, at}]`，僅 `advance <檔> 2 --reason` 追加。續接 session 與 `/retro` 由此追溯退回次數與理由。
- `set review_concerns=<值>` 與 `set plan=<值>` 一律存成字串（純數字如 `42`、`123` 亦然），僅字面 `null` 代表清空。
- 內容可能含反引號、`$` 或引號時（未結案項幾乎都有），先用 Write 工具寫成 scratchpad 檔案，再以 `"$(cat <檔案>)"` 傳入。直接寫進雙引號會被 shell 展開而掉字，且指令仍 exit 0；改用單引號則遇到內容的單引號就中斷。`--reason`、`--note` 同理。

**jump 模式**（直接指定特定 stage 執行）：
```json
{
  "schema_version": 1,
  "workflow_id": "wf-1717400500-b21c",
  "stage": "5",
  "mode": "jump",
  "pr": 42,
  "spec": null,
  "plan": null,
  "branch": null,
  "issue": null,
  "completed_tasks": [],
  "total_tasks": null,
  "awaiting_confirmation": false
}
```text

`mode` 的用途：
- `sequence` → 前面所有 stage 都有完整 context（spec、plan、branch），可以回頭參照
- `jump` → 只有當前 stage 的資訊，不應假設前面的 context 存在
- `quick` → 快速通道，只有 branch 與（可選）issue，無 spec/plan/worktree（見 [`execution-modes.md`](execution-modes.md) 的「Quick 模式」章節）

**狀態檔檢查時機（三種觸發）：**

**三種觸發點，發現狀態檔時走同一套邏輯：**

| 觸發 | 關鍵字 |
|------|--------|
| A | `/gen-dev-workflow` |
| B | 「幫我做 X 功能」/ 「開始開發」/ 「新功能開發」 |
| C | 「繼續」/ 「繼續上次」/ 「繼續開發」 |

**先定位「本 session 對應的 state 檔」（A / B / C 共用）：**
```text
→ 若本 session context 已持有 <wf-id>（這個流程在本 session 啟動過 STAGE 0a/0b）
   → 直接認領 .pending-<wf-id>.json，走「狀態檔存在時」（不必看 branch）

→ 否則 slug = 當前 branch（git branch --show-current）把 / 換成 -
→ 候選檔 = .claude/workflow-state/<slug>.json
→ 若候選檔存在 → 它就是本 session 的 state，走「狀態檔存在時」
→ 若候選檔不存在：
   ├─ 強制調用 `git worktree list` 取得所有活動中的工作區路徑
   ├─ 遍歷所有工作區路徑，列出它們底下所有的 `.claude/workflow-state/*.json`（已建 branch 的流程，排除 .pending-*）
   │   ├─ 0 個 → 再看有沒有 pending：
   │   │         列出 .claude/workflow-state/.pending-*.json
   │   │         ├─ 0 個 → 走「狀態檔不存在時」
   │   │         ├─ 1 個 → 提示「找到 1 個尚未建 branch 的流程 <wf-id>（STAGE <N>），要接續它嗎？」
   │   │         └─ ≥2 個 → 列出全部 <wf-id> + stage 讓使用者選，或開新流程
   │   ├─ 1 個 → 提示「當前 branch 無對應流程，但找到 1 個其他流程 <slug>，要接續它嗎？」
   │   └─ ≥2 個 → 列出全部讓使用者選，或開新流程
   └─（並行情境下，每個 session 都待在自己的 branch，候選檔通常一擊命中；
       多個流程同時卡在 STAGE 0a/0b 時，靠各自 context 的 <wf-id> 一擊命中，不會誤撿別人的 pending 檔）
```text

> **絕不**用 `git branch --show-current` 推導去認領 pending 檔——pending 階段可能多個流程共用同一 base branch，branch 推不出唯一的 pending 檔。pending 階段的唯一識別永遠是 `<wf-id>`。

> **🔴 定位期間，其他 state 檔唯讀。** 上面「列出其他流程讓使用者選」的分支裡，你對那些檔案的權限**只有列名**——不查它們的 PR 狀態、不讀內容做判斷、更不刪除。它們要等使用者**明確說「接續它」**才成為本 session 認領的檔。使用者若選擇「開新流程」，那些檔案維持原狀，**不因為你路過而被清理**（見下方「本 session 的 state 檔以外，一律不碰」）。

**狀態檔存在時（即上面定位到的 `<slug>.json`）：**
```text
→ wf-state.sh get <檔>（讀取即校驗；校驗失敗 → 告知使用者 state 已腐壞，不靜默續接）
→ 若 pr 欄位有值 → gh pr view <pr> --json state --jq '.state'
   ├─ MERGED → **先問是否要跑 STAGE 6**（同步文件 → commit → 清 worktree）。
   │            要跑 → 保留 state 檔，`advance <檔> 6 --confirmed` 進 STAGE 6，
   │                   待 `stage-done 6` 收尾後才刪。
   │            不跑 → 才刪檔，告知「PR 已合併，開發週期完成 ✦」
   ├─ CLOSED → 問使用者「PR 已關閉，要重新開 PR 還是放棄？」
   └─ OPEN   → 展示目前狀態（STAGE <N>），問「繼續還是開新流程？」
→ 若 pr 欄位為 null → 展示目前狀態（STAGE <N>），問「繼續還是開新流程？」
```text

**狀態檔不存在時：**
```text
→ 觸發 A → 問「要開始新的開發流程嗎？請描述需求」
→ 觸發 B → 直接用使用者描述的需求啟動新流程
→ 觸發 C → 告知「當前 branch 找不到未完成的流程，要開始新的嗎？」
```text

## 🔴 本 session 的 state 檔以外，一律不碰

**唯一可寫、可刪的 state 檔，是「先定位」步驟認領到的那一個。** 其他 `.claude/workflow-state/` 底下的檔案，無論看起來多像殘留物、PR 查起來多像已合併，都**不屬於本 session**，一律：

- ❌ 不刪除
- ❌ 不修改
- ❌ 不「順手清理」
- ✅ 只在「先定位」流程需要列出候選時**唯讀列名**

> **它們是別的流程的資產，不是你的垃圾。** 判斷「它已經沒用了」不是你的職權——那個流程的 owner（另一個 session、或使用者本人）才有權決定。你眼中的殘留物，可能是別人明天要續接的進度。

**曾經發生的真實錯誤（此規則的由來）：** 一個在 `main` 上啟動新流程的 session，定位不到自己的候選檔，卻看到目錄裡有另一個流程的 state 檔，於是自行 `gh pr view` 查到該 PR 已 MERGED，就套用下方「MERGED → 刪除」規則把它 `rm` 掉了。那個檔案跟它要開發的功能毫無關係。**下方的刪除時機表，主詞永遠是「本 session 認領到的那一個檔」，不是「任何一個 MERGED 的檔」。**

---

**狀態檔刪除時機**（主詞一律是**本 session 認領到的那一個 state 檔**）：

| 條件 | 動作 |
|------|------|
| **本 session 的** state 檔，其 PR 狀態為 `MERGED`，且 STAGE 6 已完成或使用者明確不跑 | 刪除**該檔** |
| 本 session 的 state 檔，PR 已 `MERGED` 但 STAGE 6 尚未跑 | **保留**——STAGE 6 要用它推 `4→6`；先刪會讓該轉移無從記錄，且逼使用者重新 `init --mode jump` |
| 使用者說「放棄這個功能」（指本 session 正在跑的流程） | 自動刪除**該檔** |
| 其他情況 | 一律保留，直到明確完成 |
| **不是本 session 認領到的檔** | **一律不動**——即使它的 PR 已 MERGED、即使它看起來是殘留物 |

刪除前先自問一句：**「這個檔是我在『先定位』步驟認領到的那一個嗎？」** 答案不是斬釘截鐵的「是」，就不要刪。

> 上述刪除只針對 **state 檔（JSON）**，**git branch 本身一律保留**——流程任何階段（含 PR MERGED 後）都不自動執行 `git branch -d/-D`，branch 由使用者自行決定何時刪除。

> 刪除只動「本 session 對應的那一個」state 檔，絕不清整個 `.claude/workflow-state/` 目錄——別的 session 的進度不可被波及。

> **想清理別人的殘留 state 檔？** 那是使用者的決定，不是你的。可以**告知**（「順帶一提，目錄裡有 X 的 state 檔，其 PR 已合併，你可能想清掉」），但**不要代勞**。
