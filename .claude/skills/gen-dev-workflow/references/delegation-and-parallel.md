# Model 委派與並行契約（gen-dev-workflow 參考）

> 本檔是 `gen-dev-workflow` 主 skill 的委派與並行參考。主檔（`../SKILL.md`）在派發子 agent、決定並行、或處理失敗 retry 時指向這裡。
> 本檔收錄「推論等級表」（唯一定義處）、完整綁定原則、風險註記、Stage 分配、implementer 分級、派發煞車 (Dispatch Brake) 與不委派硬規則，以及並行契約全文。

## Model 與委派策略

Model 別名與 Effort 等級綁在各 agent 檔的 frontmatter（`.claude/agents/*.md`），主文件只寫**角色名**與**推論等級名**——這是降低換代與維護成本的核心，調整時只動 agent 檔即可。

> **effort 由 Agent Frontmatter 明確配置並覆蓋 Session。** 各 agent 的 frontmatter 根據角色需求綁定 `model` 與 `effort`（如 `xhigh` 或 `max`）；這會自動覆蓋主對話 session 當前的 effort 設定。藉由這種機制，我們確保核心規劃與審查角色（如 planner、reviewer）必定具備最高推論預算，而不依賴使用者手動調高 session 設定。

### Model 等級表（等級 → 綁定，全文唯一定義處）

| 等級 | frontmatter 綁定 | 綁定的 agent |
|------|-----------------|-------------|
| 最強推論 | `model: opus`<br>`effort: max` / `xhigh` | planner、reviewer、verifier、plan-verifier |
| 標準 | `model: sonnet`<br>`effort: high` / 未指定 | implementer |
| 輕量 | `model: sonnet`<br>未指定 effort | brancher、responder、publisher |
| 快/便宜 | 委派後端內部 fast model（不在 Claude 側綁定） | STAGE 2 機械性任務 |

**綁定原則：**
- model 一律用**別名**（`opus`/`sonnet`），不綁版本 ID——CLI 自動解析到當代 model。
- effort **由各 Agent Frontmatter 覆蓋**：子 agent 啟動時會優先採用 frontmatter 內定義的 `effort`，這取代了單純依賴 session 繼承的做法，確保關鍵任務有足夠推論深度。
- 要調整某角色的等級 → 改該 agent 檔的 `model` 或 `effort` 即可，無需在呼叫端散落硬編碼。

> 註：配置了高 effort（如 `xhigh` 或 `max`）的 Agent 必須在支援 thinking 的環境下執行。Frontmatter 統一掌控能確保這些組合正確配置。

### Stage 層級的基準分配

| Stage | Agent | 推論等級 | MCP 委派 | 不委派的原因 |
|-------|-------|-----------|------------|------------|
| 0a/0b 規劃與初審 | planner、plan-verifier | 最強推論 | — | 設計與計畫拆解是最高槓桿推論；plan-verifier 以全新獨立 Opus 扮演對抗挑刺初審，輸出 READY/REVISE 二值契約，瓦解盲審 |
| 1 建立 Issue + Worktree | gen-gh-issue skill + brancher | 輕量 | ✦ gh issue create/view, git worktree add, flutter pub get | Issue body 由 gen-gh-issue 產（五區段 zh-tw，或 issue-id 路徑由 brancher 解析既有 issue），brancher 依 gen-dev-worktree 規則建立 worktree + branch，皆純 IO |
| 2 實作 | implementer | 標準（逐任務再分級，**見下方分級**） | ✦ 代碼+測試+commit（驗收委派 verifier：最強推論）| — |
| 3 審查 | reviewer | 最強推論 | — | 根因判斷需最強推論，且不該讓產出代碼的同源 model 自審 |
| 4 發布 | publisher（內部用 gen-pr skill） | 輕量 | ✦ Diff 分析 → PR 草稿（Claude 校對）| PR 描述由 gen-pr 產（Summary + 修正問題/修正方式），publisher 負責 push + gh pr create；重活已委派，且發布前有暫停點人肉把關 |
| 5 回覆 PR Review | responder（→ reviewer → publisher） | responder: 輕量；reviewer: 最強推論；publisher: 輕量 | — | responder 逐條意見判斷用輕量即可；中間 reviewer 是交叉驗證的把關點，吃重推論不降級 |
| 6 清理 Worktree | gen-sync-docs-by-branchs → gen-commit → worktree-close-cleanup skill | —（skill 於主對話執行） | — | 先同步文件再 commit，確保 docs 反映分支最終狀態；之後由主對話親自執行 `git worktree remove`（不委派 MCP），事後驗證 `git worktree list` / `git branch --list` |

### STAGE 2 任務分級與「派發煞車 (Dispatch Brake)」

實作任務不該盲目派發子進程。讀取實作計畫後，**逐任務先過「派發煞車」門檻，其餘依複雜度分級**（對齊 `subagent-driven-development` 的 Model Selection）：

| 任務複雜度信號 | 委派等級 | 範例 |
|---|---|---|
| **單檔 ≤ 20 行且無公共 API 變更（微任務）** | **🛑 原地修改（派發煞車，禁止派發 subagent）** | 改常數、修 typo、補單行防禦/assert、修文件註解 |
| 觸及 1–2 檔、規格完整、機械性 | 快/便宜 | 新增一個 DTO 欄位、補一個 util function |
| 觸及多檔、需整合協調 | 標準 | 跨 service 串接、改既有流程 |
| 需設計判斷或廣泛 codebase 理解 | 最強推論 | 重構狀態機、新增跨層架構 |

planner 在實作計畫中**應為每個任務標註複雜度等級**，若為微任務則標記 `[原地修改]`，編排者直接據此分派；未標註時編排者自行依上表判定。

### STAGE 2 驗收的 model（與實作 model 分離）

驗收（spec compliance → code quality 兩階段）**不沿用主對話當前 model**，而是**委派 verifier agent** 執行——其 frontmatter 綁定 `model: opus`，opus 取不到時由 CLI fallback 鏈自動落到可用的最強 model。

這麼設計的原因與 STAGE 3 相同——**產出代碼的委派後端可能用便宜/快 model，驗收刻意用最強推論交叉檢查**，不讓同源 model 自審，維持「驗收等級 ≥ 實作等級」的把關強度。

> 落地方式：`Task("verifier", ...)` 或 Workflow 的 `agent('驗收任務...', {agentType: 'verifier', ...})` 執行（見 `references/workflow-parallel.md` 適用點 2 的 verify 階段）。這是 STAGE 2 唯一會脫離「主對話 model」的環節。

> **派發 verifier 必附 dev log 三件**（僅 Claude Code runtime：側錄 hook 只掛在 `.claude/settings.json`，`.agents/` 不鏡像；微任務原地驗收不適用）：
> 1. implementer 的**完整回報**（原文照貼，不摘要）。
> 2. `DEV_LOG=<worktree 絕對路徑>/.claude/workflow-state/dev-log.jsonl`。
> 3. `SINCE=<UTC>`：主對話**每次**派發 implementer 前以 `date -u +%Y-%m-%dT%H:%M:%SZ` 記下（`FAIL: CODE` 重派時重記），verifier 只看此後的紀錄。
>
> subagent 在 linked worktree 內的 `Bash` 由 `.claude/hooks/wf-dev-log.sh`（`PostToolUse` + `PostToolUseFailure`）自動側錄；verifier 先以 canary 確認側錄在運作，再逐條核對 implementer「（自行執行）」的宣稱（規則見 `.claude/agents/verifier.md`「Dev log 對照」）。同批並行任務共用同一份 log：他任務在同一 worktree 跑過的相同指令也會被採計——同一棵樹的結果，屬可接受的已知行為。

> **微任務驗收例外（派發煞車配套）**：命中派發煞車之微任務（單檔 ≤ 20 行且無公共 API 變更），由主進程在原地執行相關測試（如 `flutter test`），**不派發獨立 verifier subagent**，避免 5 行改動卻付出獨立 Opus 驗收的來回延遲；非微任務之一般實作任務仍嚴格維持上述 verifier 獨立驗收契約。

#### 階層式驗收契約與狀態解析 (PASS / FAIL: CODE / FAIL: INFRA)

Verifier 報告**第一行必須頂格輸出狀態前綴**，一眼即知通過與否（Gate 二值：PASS / FAIL），主調度進程依狀態標籤進行路由：

| 狀態輸出 | 等同 HTTP | 狀態意義 (Meaning) | 觸發標準 (Trigger) | 主進程後續處理 (Downstream Action) |
|---|---|---|---|---|
| **`PASS`** | `200 OK` | **驗收確認通過** | 規格逐項滿足、無多餘抽象/相依、測試全數通過（基準 ≥606 tests 全綠）且靜態分析無新增警告/錯誤（吻合 7-info 基線）。 | 記錄任務完成，推進至下一個任務。 |
| **`FAIL: CODE: <簡述>`** | `4xx Client Error` | **實作缺陷（代碼問題）** | 規格偏離、過度工程、測試失敗、靜態分析新增警告/錯誤，或 implementer 宣稱自行執行的指令與 dev log 側錄不符；附帶具體反駁證據與重現步驟。 | 打回 Implementer，依反駁證據修復後重新提請驗收。 |
| **`FAIL: INFRA: <簡述>`** | `5xx Server Error` | **環境故障（非代碼問題）** | 客觀環境異常、指令執行逾時、前置外部依賴未就緒、dev log 側錄失效（附了 `DEV_LOG` 但 canary 查無紀錄）等非程式代碼缺陷所致之阻礙。 | **同 tier 自動重試 1 次**；若重試後依然為 `FAIL: INFRA`，**立即暫停流程向人類開發者求助**，嚴禁擅自猜測通過或盲目打回實作端改代碼。 |

> **`FAIL: INFRA` 自動重試規範**：當 Verifier 回報 `FAIL: INFRA` 時，主調度進程不更換 model、不修改代碼，自動於同 tier 重新執行 1 次驗收任務以消除環境偶發抖動。若第二次仍回報 `FAIL: INFRA`，代表環境存在確定性外部障礙，必須暫停流程並向開發者展示受阻訊息，待人工介入排除後再行繼續。

#### 缺席視角契約（MISSING COVERAGE）

界線在**誰回報**：`FAIL: INFRA` 是 verifier 自己交回報告、說「環境擋住了」；`MISSING COVERAGE` 是該通道**根本沒有交回可用結果**。下表為唯一定義處，`verifier.md`、`reviewer.md`、`publisher.md`、`mcp-delegation-discipline.md`、`workflow-parallel.md` 只引用、不重述：

| 情境 | 判定 | 自動重試 | 計入通過 |
|:---|:---|:---:|:---:|
| lens 回傳合法 schema，`findings` 為空 | 合法結果（查無問題） | — | 是 |
| lens／verifier／`ask-gemini` **沒有可用回報**：逾時、空白、null、無法解析（含 verifier 報告首行不是三種狀態前綴），或 lens 自報 `MISSING COVERAGE: <lens>: <原因>` | **`MISSING COVERAGE`** | **否** | **否** |
| verifier **有回報**，首行 `FAIL: INFRA`（環境受阻） | `FAIL: INFRA` | 同 tier 1 次 | 否 |
| 某 lens 依特徵規則刻意未派發 | Guard Clause Record（主審兜底） | — | 依兜底結果 |

路由（一律不自動重試、不自動退回 STAGE 2）：

- **STAGE 3 審查 lens 缺席**：reviewer 把缺席 lens 與原因列在審查報告**頂部**，與 Guard Clause Record 分開；結論不得寫成「全部視角通過」。publisher 把同一段帶進 PR 草稿，使用者在 STAGE 4 暫停點（`strict`／`balanced`）決定補審或接受；`autonomous` 只保證寫進 PR 本文。
- **STAGE 2 驗收 verifier 缺席**：該任務不得寫入 `completed_tasks`，立即停下向使用者回報，不論 `pause_level`（同重試耗盡時的「停止並回報」）——驗收是 STAGE 2 唯一的閘門，缺席等於沒有閘門。
- **STAGE 2 implementer 的 `ask-gemini` 委派缺席**：implementer 在回報中標記 `MISSING COVERAGE: ask-gemini: <原因>`，不重派 MCP；先以 `git status`／`git log` 實查工作樹，再走既有 Fallback 自行完成。下游仍有 verifier 驗收，所以這裡降級而不停下。
- **STAGE 4 publisher 的 `ask-gemini` 草稿委派缺席**：標記後不重派，退回既有 Fallback 以 `gen-pr` 自產草稿；草稿照常經 STAGE 4 暫停點給使用者確認。
- **與「基礎設施錯誤」的界線**：派發**回傳了明確錯誤**（`400` 參數／thinking 不支援、`429`、`5xx`、連線中斷）→ 走下方退回路徑的基礎設施錯誤分支；**沒有錯誤、也沒有可用結果** → `MISSING COVERAGE`。逾時不在基礎設施錯誤清單內。

### STAGE 2 派發煞車 (Dispatch Brake) 與不委派硬規則

以下情況即使 MCP 或 Subagent 可用也**不委派**（短文直生與原地修改反而更省一次 context 來回與冷啟動延遲）：

1. **STAGE 2 派發煞車 (Dispatch Brake) 硬門檻**：
   - **條件（三要素缺一不可）**：
     1. 僅觸及單一檔案。
     2. 預期變更行數 ≤ 20 行。
     3. 無任何公共 API（公開 class / method / signature / export）變更。
   - **行為**：主進程原地修改代碼，並在原地執行測試。**嚴禁派發 implementer subagent**。
   - **動機**：啟動子 Agent 需複製 context、初始化工具鏈與進程 IPC，耗時 30–60 秒與數萬 token。微任務原地完成可消滅神經質派發與不必要的調度延遲。
2. **commit message 生成**（實作 model 依 diff 直生）。
3. **STAGE 3 審查報告**（reviewer 親自判斷，不可委派。註：可選的「多 angle 對抗式審查」用 Claude Workflow 的 verifier 平行找 bug 作為輸入，reviewer 仍親自收斂判斷並產出報告，兩者不衝突——見 `references/workflow-parallel.md` 適用點 3）。
4. **對外動作不委派 MCP 子進程**：`gh pr create` 由 `publisher`、`git push` 由當下負責的 agent（STAGE 4 的 `publisher`、STAGE 5 的 `responder`）親自執行，都不交給 `gemini-mcp-tool`。STAGE 4 須先通過 PR 草稿暫停點；STAGE 5 以使用者手動觸發該 stage 為授權。Issue 一律由 `brancher` 建立、PR 一律由 `publisher` 建立，任何模式皆同（見 `SKILL.md`「Issue／PR 指派與 Project 狀態」）

---

## 並行執行契約

並行的固定發生處有兩個：**STAGE 0a 的 context 收集（雙線）** 與 **STAGE 2 中未命中派發煞車的獨立任務並行**。另有第三處**僅在使用者 opt-in 多 agent 編排時**成立：**STAGE 3 的多 angle 對抗式審查**（平行 verifier 只是輸入，reviewer 仍親自收斂判斷並產出報告——定義見 [`workflow-parallel.md`](workflow-parallel.md)，該檔為唯一來源）。

宣告並行的地方都必須遵守以下契約——光標 🟢 不算數，沒有契約的並行會在衝突時靜默壞掉。

### 何時可並行（判斷條件）

```text
                  待處理工作
                       │
          ┌────────────┴────────────┐
          │ ≥2 個非微任務，且彼此    │
          │ 無資料依賴、寫入路徑     │
          │ 互不重疊？               │
          └────────────┬────────────┘
              是 ↓            ↓ 否
        ┌───────────┐   ┌──────────┐
        │ 🟢 並行    │   │ 🔴 序列   │
        └───────────┘   └──────────┘
```

### 並行三規則（缺一不可）

1. **明確 scope**：每個並行單元派發時給定**明確的寫入檔案清單**。STAGE 0a 的兩條是唯讀（只收集，不寫），天然安全；STAGE 2 的並行任務由 planner 在計畫中標好各自的檔案 scope。
2. **共享資源指定唯一 owner**：`pubspec.yaml`、DI 註冊、generated files 等共享檔案，只能指定**一個**並行單元修改。若多個任務都需動到同一共享檔 → 不可並行，退回序列。
3. **結果聚合與失敗短路**（這是契約核心）：

| 情境 | 行為 |
|---|---|
| 全部並行單元成功（全數 `PASS`） | 唯有所有單元皆獲 Verifier 判定為 `PASS`，才寫入 `completed_tasks` 並收斂所有結果 → 統一在暫停點展示 → 問使用者確認 |
| 部分回傳 `FAIL: CODE` 或 `FAIL: INFRA` | 凡非 `PASS` 者嚴禁計入 `completed_tasks`；`FAIL: CODE` 進入修復迴圈，`FAIL: INFRA` 依規範同 tier 重試 1 次（重試仍未定則暫停求助） |
| 部分單元**沒有交回可用結果**（逾時、空白、null、無法解析） | 標記 `MISSING COVERAGE`：不計 `PASS`、不寫入 `completed_tasks`、**不自動重試、不自動退回**，交由使用者決定（路由見上方「缺席視角契約」）；與 `FAIL: INFRA` 的「同 tier 重試 1 次」不同 |
| 部分失敗，且有其他單元**依賴失敗單元的產出** | 立即短路：停止依賴鏈下游，已完成的保留，回報使用者「X 失敗，已暫停依賴它的 Y、Z」 |
| context 在並行中途進入**超限區** | 等當前所有並行單元跑完（不切在半途）→ 才執行 [`token-budget-gate.md`](token-budget-gate.md) 的超限區切 session 閉環 |

### 退回路徑（失敗 retry 迴圈）

並行單元（或單一任務）失敗時，**不可無限重試**。
針對實作/邏輯錯誤，採用「同 tier 重派失敗 2 次 → 升一級 tier 再試 1 次」的漸進升級策略（硬性限制最多升級一次）：

```text
失敗單元 → 分析原因
  ├─ 驗收環境異常 (FAIL: INFRA)  → 同 tier 自動重試 1 次；若仍未定則暫停向使用者求助
  ├─ 沒有可用回報 (MISSING COVERAGE) → 不重試、不計失敗次數，依「缺席視角契約」路由
  ├─ 基礎設施錯誤  → **不計入失敗次數**（見下方「為什麼要分類」）
  │                   400 參數/thinking 不支援 → 先確認環境 thinking 設定，非原樣重派
  │                   429 / 5xx / 連線中斷 → 同 tier 重派 1 次，再依重派結果分流：
  │                     · 仍是基礎設施錯誤 → 停止並回報使用者，不升級 tier（升級對基礎設施錯誤無效）
  │                     · 變成其他失敗類型 → 回本表重新分類，走該類型自己的分支
  ├─ context 不足  → 補 context，重派同 model（最多 1 次）
  ├─ 任務過大      → 拆成更小單元，重新並行/序列
  ├─ 計畫本身有誤  → 退回 planner（STAGE 0b），不在 STAGE 2 硬修
  └─ 邏輯/實作失敗（重試與升級機制）：
       1. 同 tier (當下 model) 重派，最多失敗 2 次。
       2. 失敗 2 次後，先做下方「前提檢查」，再判斷是否已為最高 tier (Opus)：
          - 若是 → 停止，回報使用者，等決策（不自動繼續）。
          - 若否 → 將該任務升級一級 tier（例：快/便宜 → 標準，或標準 → 最強），再試 1 次。
       3. 升級後若仍失敗 → 停止，回報使用者，等決策（不自動繼續）。
```

> **Tier Upgrade 紀錄：** 當觸發 tier 升級時，必須在進度回報行中明確註記（例如：`[任務 N 升級至 標準 model]`），讓使用者知悉該任務正動用更高成本嘗試解決。

> **為什麼基礎設施錯誤要與能力不足分開算：** 升級 tier 的前提是「這個執行者不夠強」。基礎設施錯誤（參數不被支援、限流、服務端錯誤、連線中斷）與 model 強弱無關，**換更強的 model 對它零幫助**。若混為一談，一次參數不相容的 400 會吃掉兩次同 tier 重試（必然重現）再觸發升級，而最高 tier 無處可升，最終走到「停止並等使用者決策」——三次派發全部注定失敗，且給出錯誤診斷。
>
> 清單刻意維持極小，**只列實際觀測到或判斷無歧義的**：`400` 參數/thinking 不支援、`429` 限流、`5xx`、連線中斷。**不要**擴寫成一份投機的暫時性錯誤分類學——字串比對錯誤訊息終究會誤判，而誤判的代價（多一次同 tier 重試）必須小於它要解決的問題。

**前提檢查：** 兩次都沒修好，常是兩次都押在同一個錯的假設上，換更強的 model 也沒用。下列三個流程各在指定時點插入一次檢查；原流程的次數、換 model 時機、停不停都不變。

- **上方流程樹**：走到第 2 步，即同一任務的 `FAIL: CODE` 歸為邏輯/實作失敗累計 2 次。
- **`subagent-driven-development` 修復迴圈**（MCP 不可用時）：同一任務的首次 task review 與後續 re-review，累計第 2 次仍有未解 finding，派發下一輪修復之前。
- **STAGE 3 退回**：本輪裁決為 `FAIL` 且 `rework_history` 恰有 2 筆，在 `stage-done 3` 之前做。裁決為 `PASS`／`CONCERNS` 而使用者主動要求修正時不做。

由負責重派或退回的一方（主對話或 implementer）完成：

1. **前提**：一句話，兩次嘗試共同假設了什麼。
2. **測試**：一個「前提若為假，觀測結果就會不同」的直接測試，並實際執行。
3. **結果**：實際觀測到什麼，前提為真或為假。

找不到共同前提或測不出真假時，改寫一句理由，下一步比照前提為真。下一步取第一個符合的：

1. 原流程本來就要停下（流程樹已是最高 tier、STAGE 3 第 3 次退回）→ 在原有的那次停頓附上檢查結果與建議方向，由使用者決定。
2. 前提為真 → 照原流程走。
3. 前提為假，且出自計畫內容 → 流程樹走「計畫本身有誤」分支；`subagent-driven-development` 依該 skill 自行裁定並記入 ledger。
4. 前提為假，其餘 → 下一次嘗試換方向，次數與 tier 照原流程。

**與 STAGE 3 退回的關係：** STAGE 2 內部失敗在 STAGE 2 內 retry；STAGE 3 審查不通過才退回 STAGE 2 整體重做。兩者是不同層級的迴圈，不可混用。STAGE 3 退回有次數上限：前 2 次不額外加停（仍照 `pause_level` 的 `stage-done 3` 規則，strict 下需 `--confirmed`），第 3 次起任何 `pause_level` 都停下由使用者決定（sequence 由腳本強制、jump 為軟約束，見 [`../SKILL.md`](../SKILL.md)「暫停粒度」）。具實作計畫（`state.plan` 非空）之流程退回前須先更新計畫檔，由 `wf-state.sh` 以內容雜湊強制把關（`--confirmed` 不可繞過，見 [`state-machine.md`](state-machine.md)）。
