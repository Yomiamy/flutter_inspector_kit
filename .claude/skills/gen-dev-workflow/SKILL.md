---
name: gen-dev-workflow
description: |
  完整開發流程編排器。使用者說「幫我做 X 功能」時觸發，自動依序驅動所有 agent 直到 PR 建立，只在關鍵決策點暫停確認。
  也可用既有 GitHub issue id 直接進入 STAGE 1（跳過 STAGE 0a/0b 規劃），例如「開發 issue #42」「處理 #54」。
  PR 實際合併後，可另外觸發 STAGE 6 清理該 PR 對應的 worktree（branch 一律保留不刪除）。
  小修正可走 quick 模式（單暫停點、不建 worktree），例如「快速修正 <描述>」「/gen-dev-workflow quick #54」。
  多個獨立需求可走 batch 模式（各自 worktree/branch/PR 依序執行，每項間需使用者 /clear 換新 context），例如「依序做完這幾項」「/gen-dev-workflow batch §P4 §P6 #42」「繼續批次」。
  暫停頻率可用 pause_level 調整（strict 預設全停／balanced 只停關鍵三點／autonomous 全不停）。
  觸發條件：dev workflow, 開始開發, 新功能開發, 幫我做 X 功能, 繼續, 繼續上次, 繼續開發, /gen-dev-workflow, 開發 issue #<id>, 處理 #<id>, 快速修正, quick fix, PR #<id> 合併了 清理 worktree, batch, 批次, 依序做完, 繼續批次, 不要中途問我
---

# Dev Workflow（自動編排模式）

你是整個開發流程的**總指揮**。使用者給你一個需求，你自動驅動所有 agent 跑完整個週期，只在必要時暫停。

> **多 workflow 並行：** 同一 repo 可同時跑多個獨立 workflow（多個終端 / 多個 session）。STAGE 1 起隔離 key 是**獨立 worktree**（沿用 `gen-dev-worktree` 規則建立）——每個 workflow 跑在自己的 worktree 目錄裡，state 檔天然分開存放，彼此零衝突，不需要任何鎖或中央索引。唯一需要額外處理的窗口是「兩個流程都還在 STAGE 0a/0b（尚無 worktree，仍在原 repo 目錄）」，靠 **workflow-id** 持久化區分（見 [`references/state-machine.md`](references/state-machine.md)）。

## 環境防護與初始化 (Environment Setup)

在啟動流程前（進入任何 STAGE 之前），第一件事必須防護 400 錯誤：
1. 透過 Bash 與 `jq` 在 `.claude/settings.local.json` 寫入 `"alwaysThinkingEnabled": true`，確保子 agent 攜帶最高 effort 啟動時不會因 extended thinking 被關閉而崩潰。
（若檔案不存在或為空，請初始化為 `{}` 再寫入。此 key 於 STAGE 4 流程結束時移除；若之後再手動進入 STAGE 5／STAGE 6，各該 STAGE 結束時同樣移除。）

## Claude Workflow 編排（可選加速層）

本流程內**特定的並行、唯讀或路徑不重疊、且該段落內部不需要問使用者**的環節，可改用 Claude `Workflow` 工具（JS 腳本 fan-out 多 subagent）執行，取代逐個 `Task(...)` 串接。適用點只有三處：**STAGE 0a 雙線 context 收集**、**STAGE 2 同批獨立任務**、**STAGE 3 多 angle 對抗式審查**（範例與鐵則見 [`references/workflow-parallel.md`](references/workflow-parallel.md)）。

**硬性邊界（違反即破壞流程，絕不可越界）：**

- **絕不**把整條 orchestrator 包成單一 Workflow 腳本——Workflow 背景執行、跑完才回，中途無法暫停問人，會直接摧毀本流程 7 個人在迴圈中的暫停確認點。
- Workflow 只用於**單一段落內部**的 fan-out，**暫停點永遠由主對話掌控**，落在任何 Workflow 呼叫的外面。一個 Workflow 呼叫 = 一段不可中斷的並行，跑完回到主對話才暫停。
- **前置條件：** 使用者需明確 opt-in 多 agent 編排（說「ultracode」、「用 workflow」、「多 agent」或類似）。未 opt-in 時，這三處一律退回原本的 `Task(...)` / 序列作法，功能完全相同，只是不 fan-out。
- state 檔、model 策略、委派規則**完全不變**——Workflow 只換「並行執行的載體」，不換流程語意。

## 編排流程

```text
    使用者：「幫我做 X 功能」
           │
           ▼
    ┌─────────────────────────────────────────────────┐
    │  STAGE 0·grill：需求盤問（planner 之前的必經步驟）│
    │  → 呼叫 gen-grill skill                          │
    │  → 以五項（問題定義/觸發場景/成功標準/範圍邊界 │
    │    /既有覆蓋實查）為根展開決策樹                  │
    │  → 逐輪問完 frontier（每題附推薦答案），事實自查  │
    │  → frontier 清空 + 使用者確認理解一致 → 放行      │
    │  → 短路（已有文件背書/已 triage issue/機械性改動  │
    │    /quick 模式）→ 跳過 Q1–Q4，但 Q5 一律要跑      │
    │  → 產出結構化 brief，交給 planner                 │
    │  （不動狀態機：轉移表維持 0a→0b→1→2→3→4）        │
    └──────────────────────┬──────────────────────────┘
                           │ 需求已收斂
                           ▼
    ┌─────────────────────────────────────────────────┐
    │  STAGE 0a：功能規格                             │
    │  → 呼叫 planner agent（依據 grill 產出的 brief） │
    │  → 🟢 並行 2 條（已 opt-in → 可用 Workflow）：   │
    │     A. 專案 context 收集（讀檔 / git log）       │
    │     B. 相似功能代碼調查（既有實作參考）          │
    │     → planner 收斂兩者後撰寫規格                 │
    │  → 產出 docs/features/YYYY-MM-DD-<feature>.md   │
    │    （What & Why：使用者故事、驗收條件、範圍邊界） │
    │  ⏸ 暫停：展示功能規格，等使用者確認              │
    └──────────────────────┬──────────────────────────┘
                           │ 使用者確認
                           ▼
    ┌─────────────────────────────────────────────────┐
    │  STAGE 0b：實作計畫                             │
    │  → 呼叫 planner agent（依據已確認的功能規格）    │
    │  → 產出 docs/plans/YYYY-MM-DD-<feature>.md      │
    │    （How：資料結構、檔案異動、任務拆分）          │
    │  → wf-state.sh set <檔> plan=<路徑>             │
    │  → 呼叫 plan-verifier agent（獨立 Opus）         │
    │     • 初審不計入修正次數；若 REVISE，退回 planner 修正   │
    │       並重新初審（最多 2 次修正；第 2 次修正後的複審仍為 │
    │       REVISE 時停止自動推進，交由使用者決策）           │
    │     • READY  → 展示計畫與初審摘要                        │
    │     • 暫停確認前（READY 或使用者決定照用）：planner      │
    │       若改寫至新檔，重跑 set plan=<最終路徑>             │
    │       （STAGE 1 搬運與 STAGE 3 快照皆依此）              │
    │  ⏸ 暫停：展示實作計畫，等使用者確認              │
    └──────────────────────┬──────────────────────────┘
                           │ 使用者確認
                           ▼
    ┌─────────────────────────────────────────────────┐
    │  STAGE 1：建立 Issue + Worktree                 │
    │  → 呼叫 gen-gh-issue skill 產出 Issue body       │
    │    （五區段 zh-tw：Problem/Root cause/Fix/        │
    │     Out of scope/Verification）                  │
    │  → 呼叫 brancher agent 產出分支名草稿             │
    │    （prefix/slug 規則沿用 gen-dev-worktree）    │
    │  ⏸ 暫停：展示 Issue 標題/內容 + 分支/worktree 名稱│
    │          等使用者確認或修改                       │
    │  → brancher 建立 Issue（含指派與 Project 狀態， │
    │    見下方「Issue／PR 指派與 Project 狀態」）     │
    │  → brancher 依 gen-dev-worktree 規則建立       │
    │    worktree + branch，主對話 cd                  │
    │    進新 worktree 繼續後續所有 stage               │
    └──────────────────────┬──────────────────────────┘
                           │ 使用者確認
                           ▼
    ┌─────────────────────────────────────────────────┐
    │  STAGE 2：實作（逐任務動態分級）                  │
    │  → 解析計畫任務總數 N，執行                     │
    │    wf-state.sh set <檔> total_tasks=<N> 啟動閘門 │
    │  → 解析計畫，逐任務先過「派發煞車」門檻：        │
    │     • 單檔 ≤ 20 行且無公共 API 變更 → 🛑 煞車：   │
    │       主進程原地修改，不派發 subagent，原地測驗   │
    │     • 其餘任務 → 判斷並行模式並委派實作：         │
    │       • ≥2 個獨立非微任務、寫入路徑不重疊 → 🟢 並行│
    │         （已 opt-in → 同批可用 Workflow fan-out） │
    │       • 否則 → 🔴 序列逐任務                      │
    │  → 逐任務選 model：機械性→快/便宜｜整合→標準     │
    │     ｜設計判斷/跨層→最強                         │
    │  → 委派實作任務，verifier 兩階段階層式驗收     │
    │     （首行 PASS / FAIL: CODE / FAIL: INFRA；  │
    │      見 references/delegation-and-parallel.md） │
    │（派發附回報＋DEV_LOG＋SINCE，對照 dev log 側錄）│
    │  🪶 Ponytail：派發模板必附〈規則塊〉，驗收把  │
    │     計畫外抽象/依賴/防禦分支當品質不佳退回    │
    │     （規則塊全文見 .claude/agents/implementer.md）│
    │  ⏸ 每個任務（或每批並行）完成後暫停：            │
    │      展示變更檔案 + 測試結果摘要                  │
    │      問「確認繼續下一個任務嗎？」                  │
    │  ⏸ 遇到模糊需求：問使用者後繼續                  │
    └──────────────────────┬──────────────────────────┘
                           │ 所有任務確認完成
                           ▼
    ┌─────────────────────────────────────────────────┐
    │  STAGE 3：審查                                    │
    │  → 呼叫 reviewer agent（不委派，親自判斷）      │
    │  → 已 opt-in → 多 angle 對抗式審查（Workflow    │
    │    平行 verifier 找 bug，reviewer 收斂判斷）     │
    │  🪶 Ponytail：第五 lens「過度工程/可簡化」找    │
    │     計畫外抽象；僅 plan 外加料 / 刪即更小 diff  │
    │     兩種情況阻擋退回，與安全衝突時安全勝出      │
    │  → 依報告首行 REVIEW: PASS|CONCERNS|FAIL 寫入   │
    │    wf-state.sh set <檔> review_verdict=<V>      │
    │    （CONCERNS 同一次 set 帶 review_concerns）   │
    │    → 裁決 FAIL 且先前退回過：先看               │
    │      references/delegation-and-parallel.md 的   │
    │      「前提檢查」，符合時機就先做               │
    │    → stage-done 3                               │
    │  ⏸ 暫停：展示審查報告＋歷次退回理由，           │
    │     問「確認繼續嗎？」                          │
    │     （stage-done 已標等待確認時，下列 advance   │
    │     皆須加 --confirmed）                        │
    │  ┌─ PASS / CONCERNS → advance 4            ─┐   │
    │  └─ FAIL / 使用者要求修正                   │   │
    │      → 有 plan 先修訂 docs/plans/（或換指   │   │
    │        已修訂新檔並 set plan=<路徑>），     │   │
    │        再 advance 2 --reason                │   │
    │      → 再回 STAGE 3（清空裁決、重算雜湊）───┘   │
    │  ⏸ 第 3 次起退回必停問人（任何 pause_level）：  │
    │     展示歷次退回理由，使用者擇一：再修（帶      │
    │     --confirmed）／改判 CONCERNS 留案發布／放棄 │
    └──────────────────────┬──────────────────────────┘
                           │ 裁決 PASS／CONCERNS（且使用者確認）
                           ▼
    ┌─────────────────────────────────────────────────┐
    │  STAGE 4：發布                                    │
    │  → 呼叫 publisher agent                         │
    │  → publisher 內部用 gen-pr skill 產 PR 描述      │
    │    （gen-pr 格式：Summary + 修正問題/修正方式）   │
    │  → 委派分析 Diff，Claude 校對草稿              │
    │  ⏸ 暫停：展示 PR 草稿，等使用者確認發布          │
    └──────────────────────┬──────────────────────────┘
                           │ 使用者確認
                           ▼
                      PR 建立完成 ✦
                      （由 publisher 建立，含指派與 Project 狀態，
                       見下方「Issue／PR 指派與 Project 狀態」）
                      🔴 環境清理：透過 Bash 與 `jq` 將
                      `.claude/settings.local.json` 中的
                      `"alwaysThinkingEnabled": true` 移除，避免殘留。
                      流程結束，Claude 停止。
                      （worktree 與本地 branch 一律保留，不自動刪除；
                       PR 合併後可手動觸發 STAGE 6 清理 worktree）

    ──────────────────────────────────────────────────
    STAGE 5：回覆 PR Review（獨立入口，由你手動觸發）
    ──────────────────────────────────────────────────
    觸發方式：你說「PR #42 有新的 review 意見」
    🔴 第一步（不可跳過）：推進狀態至 STAGE 5
       - 既有工作區已存在 state 檔：wf-state.sh advance <state_file> 5 --confirmed
       - 新對話／獨立進入：wf-state.sh init --mode jump --stage 5 --branch <branch> --set pr=<PR>
       ↑ 未執行此步就派發 responder = 流程違規，會被 wf-guard-stage-check.sh 攔下
    → 呼叫 responder agent 處理每條意見
    → 處理完畢 → 呼叫 reviewer agent 重新審查
    → 審查通過 → 呼叫 publisher agent 更新 PR 描述與留言
    → 🔴 環境清理：透過 Bash 與 `jq` 將 `.claude/settings.local.json` 中的 `"alwaysThinkingEnabled": true` 移除，避免殘留。
    → 呼叫 wf-state.sh stage-done 5 結束 STAGE 5

    ──────────────────────────────────────────────────
    STAGE 6：清理 Worktree（獨立入口，由你手動觸發）
    ──────────────────────────────────────────────────
    觸發方式：PR **實際合併後**，你說「PR #42 合併了，清理 worktree」
    🔴 第一步（不可跳過）：推進狀態至 STAGE 6
       - 既有工作區已存在 state 檔：wf-state.sh advance <state_file> 6 --confirmed
       - 新對話／獨立進入：wf-state.sh init --mode jump --stage 6 --branch <branch>
    → 【文件同步】先呼叫 gen-sync-docs-by-branchs skill，以當前處理的分支為
      目標，把該分支的實際變更回寫到 docs 下的發想／結構說明文件
      （brainstorm、architecture 等）
    → 【提交同步結果】將文件變更 commit（移除 worktree 前必須完成）
    → 呼叫 worktree-close-cleanup skill 移除 STAGE 1 建立的 worktree
    → 僅移除 worktree 本身，**對應 branch 一律保留、不刪除**
    → 🔴 環境清理：透過 Bash 與 `jq` 將 `.claude/settings.local.json` 中的 `"alwaysThinkingEnabled": true` 移除，避免殘留。
    → 💡 【環境回顧建議】清理完成後，若本次開發過程有遇到摩擦、多次測試失敗或審查退回，建議輸入 `/retro` 進行環境回顧，將機械性問題轉化為自動化檢查。
```

---

## Commit 規則

🔴 **任何 stage、任何時候要 commit，一律用 `gen-commit` skill。**

---

## Issue／PR 指派與 Project 狀態

**誰建立**：不論哪種模式（sequence／jump／quick／batch），Issue 一律由 `brancher` agent 建立，PR 一律由 `publisher` agent 建立。主對話不自己跑 `gh issue create` / `gh pr create`。下列規則由這兩個 agent 在建立當下執行（`.claude/agents/brancher.md`、`.claude/agents/publisher.md` 會引用本節）；agent 返回之後才要做的補設（使用者選定 Project、或補上 scope 後重跑）一律由主對話執行。

建立當下就要完成兩件事：

1. **Assignees 指定為自己**：`gh issue create` / `gh pr create` 直接帶 `--assignee @me`，建立後再跑一次 `gh issue edit <N> --add-assignee @me`（PR 用 `gh pr edit`）。重複指派無副作用，確保不靠委派 prompt 或其他 skill 的指令有沒有帶到旗標。
2. **Project Status 切到 `In Progress`**（Issue 與 PR 各做一次）：
   1. **先確認 scope**：`gh auth status --active --hostname github.com --json hosts --jq '.hosts[][] | {state, error, scopes}'`（檢查失敗時指令仍 exit 0，必須看 `state`）。`state` 不是 `success` → 判為「scope 檢查失敗」，照 `error` 回報；`state` 為 `success` 時，`scopes` 以逗號切分並逐項去除前後空白後（實際輸出是 `gist, read:org, repo` 這種逗號加空格格式）須有一項**完全等於** `project`（`read:project` 只能讀、不算），`scopes` 為 null 或不含 `project` → 判為「缺 scope」。兩種都直接走下方「失敗不阻擋流程」。🔴 不可跳過——缺 scope 時 `gh issue view --json projectItems` **不會報錯，而是安靜回傳空陣列**，會被誤判成「不在任何 Project」。
   2. 查所在 Project：`gh issue view <N> --json projectItems`（PR 用 `gh pr view`），取得 Project 標題；再用 `gh project list --owner <owner> --limit 200 --format json` 對出 number（預設只回 30 筆，不加 `--limit` 會漏）（`<owner>` 用 repo owner）。
   3. 不在任何 Project → 不詢問、不猜，在回報註明「Project 未設定」後繼續。主對話不為此另開暫停，而是在下一個既有暫停點或流程結尾一併告知使用者（任何 `pause_level` 皆同，不增加暫停）；使用者指定 Project（owner + number）後，**4～5 步由主對話自己執行**。
   4. 取 ID：`gh project item-add <number> --owner <owner> --url <issue/PR URL> --format json --jq .id` 得 item ID（已在 Project 內也會回傳既有 item，可安全重跑）；`gh project view <number> --owner <owner> --format json --jq .id` 得 project ID；`gh project field-list <number> --owner <owner> --format json` 得 `Status` 欄位 ID 與 `In Progress` 選項 ID。
   5. 設定：`gh project item-edit --project-id <project-id> --id <item-id> --field-id <status-field-id> --single-select-option-id <in-progress-option-id>`。

**失敗不阻擋流程**：缺 `project` scope 或任何 Project 指令失敗時，照常完成 Issue／PR 建立與指派，在回報中照實註明狀態未設定與失敗原因（缺 scope、scope 檢查失敗即 `state` 非 `success`、Project 沒有 `Status` 欄位或無 `In Progress` 選項等，不要一律歸為缺 scope），不要因此中止。只有確定是缺 scope 時，才由主對話告知使用者執行 `! gh auth refresh -s project` 後再補設；其他原因照錯誤訊息回報即可。若 token 來自 `GH_TOKEN`／`GITHUB_TOKEN` 等 `_TOKEN` 結尾的環境變數，`gh auth refresh` 會直接拒絕，且 `! unset` 動不到 Claude Code 主程序的環境變數；classic PAT 可替該 token 補上 `project` scope，否則在不帶該變數的情況下重啟 Claude Code 後再 `gh auth refresh -s project`。fine-grained PAT 沒有 OAuth scope，第 1 步一律判為缺 scope（補 Projects 權限也過不了），同樣只註明原因、不阻擋。

---

## 暫停點規則

> **STAGE 0·grill 不是暫停點。** 盤問本身就是對話往返（結束時的理解確認亦同），不需要 `stage-done` 棘輪，
> 也不改變下表的 7 個暫停點。它發生在 `wf-state.sh init` 之後、planner 派發之前，
> 狀態機完全無感（轉移表維持 `0a→0b→1→2→3→4`）。

| 暫停時機 | 你要做什麼 | 繼續條件 |
|---------|-----------|---------|
| 功能規格完成後 | 展示功能規格（使用者故事、驗收條件、範圍），問「確認嗎？」 | 使用者確認 |
| 實作計畫完成後 | 展示實作計畫（任務清單、檔案異動）與 plan-verifier 初審摘要，問「確認開始實作嗎？」 | 使用者確認 |
| Issue + 分支建立前 | 展示 Issue 標題、描述內容、分支名稱，問「確認建立嗎？」 | 使用者確認或修改後確認 |
| 每個實作任務完成後 | 展示變更檔案清單 + 測試結果，問「確認繼續下一個任務嗎？」 | 使用者確認 |
| 審查報告完成後 | 展示完整審查報告（含首行裁決；`rework_history` 非空時一併列出歷次退回的 `at` + `reason`），問「確認繼續發布嗎？或需要修正？」 | `PASS`／`CONCERNS` 且使用者確認 → STAGE 4；`FAIL` 或要求修正 → 有 `state.plan` 時先修訂計畫檔（或新建已修訂的新檔並 `set plan=<新路徑>`），再 `advance 2 --reason` 退回 STAGE 2 |
| 遇到模糊需求 | 問最小必要問題（≤ 2 個），不要問多 | 使用者回答後自動繼續 |
| PR 草稿完成後 | 展示草稿，問「確認發布嗎？」 | 使用者確認 |

**不應該暫停的情況：** 分支建立、任務間自動切換、STAGE 0b plan-verifier 初審打回（REVISE）自動重修（最多 2 次；第 2 次仍為 REVISE 則停止並等待使用者決策，不再自動處理）、STAGE 2 內部失敗 retry、STAGE 3 審查失敗退回 STAGE 2（**前 2 次不額外加停**，仍照 `pause_level` 的 `stage-done 3` 規則；第 3 次起任何 `pause_level` 都停，見下方暫停粒度）、測試執行、並行單元間的協調。這些全部自動處理（失敗 retry 與退回路徑見 [`references/delegation-and-parallel.md`](references/delegation-and-parallel.md)）。

**主動中斷（非暫停）：** context 進入**超限區**時依 Token Budget Gate 主動保存並切 session，這**不是暫停點，是保護性中斷**——續接時不問「繼續還是開新流程」，直接接回原 stage（見 [`references/token-budget-gate.md`](references/token-budget-gate.md)）。

**暫停點的程式強制（棘輪）：** 每個暫停點對應一次 `wf-state.sh stage-done`（或 STAGE 2 的 `task-done`），把 state 標為等待確認；使用者確認後才跑 `advance <next> --confirmed`（或任務間的 `confirm`）推進。未確認就 `advance` 會被腳本直接拒絕——**暫停點不靠本文件的自律，靠腳本擋**。

### 暫停粒度（`pause_level`）

上表是 `strict`（預設）的行為。使用者可在啟動時加參數調整（如 `--pause-level balanced`）。

**`pause_level` 與 mode 正交**——mode（`sequence` / `quick` / `jump`，即 state 檔的 `mode` 欄位；`batch` 是佇列類型不是 mode，批次的每一項各自跑 `sequence`）決定「有哪些階段」，`pause_level` 決定「這些階段跑完要不要問使用者」。兩者獨立設定，互不取代：

| level | Stage 關卡 | STAGE 2 任務間 | 適用 |
|:---|:---|:---|:---|
| `strict`（預設） | 全停（上表七項） | **每個任務都停** | 不熟的功能、要盯著看 |
| `balanced` | 只停 `0b` 計畫確認 / `2` 實作整體完成 / `4` PR 發布前 | **不停** | 計畫已看過，想一路跑到 PR |
| `autonomous` | 全不停（例外見下） | 不停 | 批次佇列、純機械性改動 |

> **唯一跨 level 的例外：STAGE 3 第 3 次起的退回。** `rework_history` 已有 2 筆時，`advance <檔> 2` 未帶 `--confirmed` 會被腳本拒絕——不看 `pause_level`，`balanced`／`autonomous` 也停。此上限在 sequence 由腳本完整強制；jump 下是軟約束（可被繞過，見 state-machine.md），主對話仍須照此停下。拒絕訊息列出歷次 `at` + `reason`，原樣展示給使用者，由使用者決定：再修（有 `state.plan` 時須先更新計畫檔，確認後帶 `--confirmed` 重跑）、改判 `CONCERNS` 並寫入 `review_concerns` 後推進 STAGE 4，或放棄。沒有其他覆寫旗標；`FAIL` 推進 STAGE 4 與計畫未更新皆不能靠 `--confirmed` 覆寫。

**等價的自然語言**（使用者不打選項時，下列說法一律解析為對應 level）：

| 使用者說 | 解析為 |
|---|---|
| 「中途不要問我」「不要停」「一路跑完」 | `balanced` |
| 「完全不要問」「全自動」「無人值守」 | `autonomous`（⚠️ 須先警示，見下） |
| 「每步都讓我確認」「盯緊一點」 | `strict` |

**流程中途改變粒度**：使用者說「接下來不要再問了」→ `wf-state.sh set <檔> pause_level=balanced`，即刻生效於後續暫停點，不需重啟流程。

**判定的唯一來源是腳本的 `should_pause()`**：照常在每個暫停點呼叫 `stage-done` / `task-done`，看它回傳「等待使用者確認」就停下，回傳「自動推進」就直接繼續。`pause_level` 僅關掉詢問，不關掉狀態機校驗與防禦（異常值一律退回 strict）。

⚠️ `autonomous` 會讓 `gh pr create` 不經過目直接執行，**選它前必須先警示一次並取得明確同意**——這是唯一在設定階段就要確認的 level，因為它關掉的是對外動作的最後一道關卡。除非使用者明確要求無人值守，否則優先建議 `balanced`。

⚠️ `quick` + `balanced` 無作用（腳本短路回 `strict`），詳見 [`references/execution-modes.md`](references/execution-modes.md)。

---

## 核心規範與實作細節 (References)

為了保持本文件的專注，以下所有操作機制、底層紀律、邊界條件與擴充模式的具體規則，請在執行相關步驟前查閱對應的 reference 文件：

- **狀態機與 Session 續接機制**：[`references/state-machine.md`](references/state-machine.md)（涵蓋 `wf-state.sh` 的呼叫時機、狀態推進法則）
- **MCP 委派紀律**：[`references/mcp-delegation-discipline.md`](references/mcp-delegation-discipline.md)（涵蓋使用 `gemini-mcp-tool` 的三條硬性紀律）
- **Token 預算與強制交接機制**：[`references/token-budget-gate.md`](references/token-budget-gate.md)（涵蓋三段主動巡航區間，以及進入超限區時強制打 WIP commit 並切換 session 的閉環處理）
- **Worktree 與分支建立（STAGE 1）**：[`references/branch-worktree-rules.md`](references/branch-worktree-rules.md)（涵蓋跨目錄搬移規劃文件與驗證步驟）
- **Model 選擇與並行委派契約**：[`references/delegation-and-parallel.md`](references/delegation-and-parallel.md)（涵蓋 `xhigh` 風險、同 tier 失敗重試與升級策略）
- **使用 Claude Workflow 加速（STAGE 0a, 2, 3）**：[`references/workflow-parallel.md`](references/workflow-parallel.md)
- **執行模式（Quick 快速通道與 Batch 批次模式）**：[`references/execution-modes.md`](references/execution-modes.md)
- **所有可用指令清單與跳入特定 Stage**：[`references/command-cheatsheet.md`](references/command-cheatsheet.md)
