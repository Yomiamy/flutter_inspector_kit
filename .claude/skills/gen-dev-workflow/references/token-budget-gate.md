# Token Budget Gate（context 用量控管）

這是長流程（6 stages + 每任務暫停）的主動巡航存活機制，將主對話維持在低污染區，而非撞牆才剎車。**每個 stage 切換前、STAGE 2 每個任務（或每批並行任務）完成後、以及 STAGE 3 決定多 angle 審查 lens 數量時**，評估主對話 context 視窗占比並依下表行動：

> **單一事實來源**：以下三段區間名稱（**正常區**／**巡航降載區**／**超限區**）與百分比門檻僅於本檔定義；其餘 workflow 文件一律以統一區間名稱引用本檔，不得重複硬編碼 token 數值或百分比。200k 視窗換算僅供參考附註。

| 區間名稱 | Context 視窗占比 | 200k 視窗附註 | 行為 |
|:---|:---|:---|:---|
| **正常區** | `< 40%` | `< 80k` | 正常流程，不做任何降載或提示。 |
| **巡航降載區** | `40% ≤ context ≤ 60%` | `80k–120k` | ⚠️ **主動巡航降載**（同時生效）：<br>1. 首次進入巡航降載區時提示使用者一次：「context 已達 `<用量>`，進入巡航降載區，自動啟用精簡模式」（停留同區間不重複提示）。<br>2. 委派 agent 時要求只回報摘要，不回貼完整 diff／大檔全文（主對話轉交 STAGE 2 implementer 回報給 verifier 做 dev-log 對照的原文契約不受影響）。<br>3. 完整流程且 MCP 可用時：implementer／publisher 強制走 MCP 委派（不自行讀大檔），主對話只保留高層判斷。**MCP 不可用時走 Fallback 或按超限區規則切 session，不得因此卡住等待 MCP 恢復**。Quick 模式（無 implementer 委派）與 STAGE 2 命中派發煞車之微任務（原地修改，不派發 implementer）皆不適用此項。<br>4. STAGE 3 多 angle 審查（opt-in Workflow 時）依 [`workflow-parallel.md`](workflow-parallel.md) 收斂為僅派發 `correctness` + `過度工程` 基線，其餘維度由主審速審兜底。 |
| **超限區** | `> 60%` | `> 120k` | ⛔ **強制 checkpoint，主動切 session** — 走下方「超限區切 session 閉環」。 |

## 超限區切 session 閉環

這是本 workflow 相對其他系統的關鍵優勢：**已有 per-branch state 檔，所以進入超限區切 session 時不會丟失進度**。

進入**超限區**時，**不是只丟一句「建議切 session」**，而是執行完整交接：

```text
1. 完成當前正在進行的最小單元（如 STAGE 2 的當前任務，或並行中的當前批次），不要切在半途；若剛完成一個 stage 且無須等待使用者確認，先完成 `advance` 再寫入中斷標記，避免續接重跑已完成階段
2. 寫入本 workflow 的 state 檔：`wf-state.sh set <檔> interrupted_by=context_budget`
   ├─ 已建 branch → <branch-slug>.json（記錄 stage / mode / spec / plan / branch / completed_tasks）
   └─ 尚無 branch（STAGE 0a/0b）→ .pending-<wf-id>.json（務必含 workflow_id，否則新 session 認不回）
3. 若有未 commit 的變更 → 先 commit（避免 session 切換後遺失）。
   若當前任務或並行批次未能完整收尾（包含緩衝內做不完被迫半途切，或並行單元均已返回但部分為 `FAIL: CODE` 待修）→ 打 WIP commit（標題前綴 `chore(wip): [<wf-id>][STAGE <N>] ...`，無檔案異動時可用 `--allow-empty`），message **必須帶本 workflow 的 `workflow_id`、當前 `STAGE <N>` 與交接筆記**：
   做到哪、失敗原因／未通過單元、下一步打算做什麼、為什麼選這個作法——代碼會自己活在磁碟上，思路與失敗原因不寫下來就真的丟了
4. 明確告知使用者，並把識別碼與實際觸發原因（超限區，或巡航降載區且 MCP 不可用）一起給出去：
   「[<wf-id 或 branch-slug>] context 已達 <用量>（<超限區／巡航降載區且 MCP 不可用>），為避免品質下降已保存進度至 STAGE <N>。
     請開新 session 後輸入『繼續』或 /gen-dev-workflow，會自動從 STAGE <N> 接續。」
5. 停止，不再繼續任何 stage
```

> **批次模式下的 Token Gate**：批次的每一項本來就靠使用者 `/clear` 換全新 context，所以正常情況不該在單項內進入**超限區**。若真的進入（單項過大），照上述閉環處理**該項自己的 state 檔**即可——批次檔不動、游標不前進，使用者續接後會接回同一項的 STAGE N，而不是跳到下一項。**絕不因為 context 進入超限區就 `batch-done`**，那會把做到一半的項目標記成完成。

續接時（新 session 讀到 `"interrupted_by": "context_budget"`）：
```text
→ 定位本 workflow 的 state 檔（已建 branch 靠當前 branch；尚無 branch 靠使用者帶回的 <wf-id>，
   或在只有單一 pending 檔時直接認領）
→ 開場白改為：「[<wf-id 或 branch-slug>] 偵測到上次因 Token Budget Gate（context 進入超限區或巡航降載區 MCP 不可用）而保存（STAGE <N>），現在 context 乾淨，直接續接。」
→ 不問「繼續還是開新流程」（因為這不是使用者主動離開，是系統保護性中斷，意圖明確）
→ 依 state 記錄接續：若 `awaiting_confirmation` 為 true（中斷前已停在 `stage-done`／`task-done` 暫停點），照常展示該關卡摘要並等使用者確認（`confirm`／`advance --confirmed`），不繞過既有棘輪；否則直接從 state 記錄的 stage 繼續，並從 `HEAD` 往回僅檢視連續的 `chore(wip):`（或含 `wip` 前綴）提交區段（遇到第一筆非 WIP 正常 commit 即停止，不讀取先前已修復並提交後遺留的舊 WIP 筆記）：
   - 該區段內含 `[<wf-id>][STAGE <N>]`（`workflow_id` 與 state `stage` 皆相符）→ 讀取該交接筆記以取回未完進度或待修失敗原因；嚴禁採用標記屬於其他 `workflow_id` 的筆記。
   - 若僅見更新前遺留、未帶 `[wf-...]` 標籤的舊版 WIP commit → 展示該 commit 內容並先向使用者確認是否屬於本流程，確認後才採用，不靜默套用。
   - 若 `HEAD` 本身不符 `chore(wip):`／`wip` 前綴（可能是單元完成後乾淨切換，亦可能是更新前未依 `wip` 前綴命名的舊版 WIP commit）→ 若 `HEAD` 不含其他 `workflow_id` 標記，於續接提示附上 `git log -1` 主旨供人工核對：正常乾淨切換直接續接，不自動套用其訊息；若屬更新前無前綴的舊版交接筆記，須待使用者人工檢視並確認屬於本流程後才採用（標記為其他 `workflow_id` 者一律禁止採用）。
   若續接動作未呼叫 `advance`（如僅執行 `confirm` 或同 stage 內繼續），以 `wf-state.sh set <檔> interrupted_by=null` 清除中斷標記（`advance` 會自動清除）
```
