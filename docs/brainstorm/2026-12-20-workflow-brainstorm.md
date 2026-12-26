# gen-dev-workflow 流程優化、多 Agent 框架比對與架構演進總整文件

> **📝 合併紀錄**：
> 本文件整併了 `2026-07-17` 與 `2026-07-30` 的腦力激盪記錄。依據時間軸與完成度，前半部記錄歷史遺留 Bug、流程漏洞的分析與修復；後半部基於系統穩固的基礎，進行開源多 Agent 框架的深度比對，並提出 2.0 架構的具體優化提案。
>
> **📌 2026-12-20 上游最新版排查（R1）與本機實況核對（R2，`HEAD=cc5e7e0`）總覽**：
> - **R1 上游追蹤（22 個具名對象實地查證）**：
>   - **主對標體系（§5–§11）**：`addyosmani/agent-skills` 進版至 `0.6.20` (`6d9652e`, 125,798★, **#361 已於 `0.6.18` `#670` 透過 `sync-shared-references.js` 解決**)；`mattpocock/skills` `v1.3.2` / `HEAD=6634aff` (353,061★, `chief-of-staff` 更名為 `ea` `#1612`、刪除 `GLOSSARY-FORMAT.md` `#1565`)；`Nanako0129/pilotfish` `v1.8.0` / `HEAD=78ce4c3` (723★, 新增 `docs/enforcement.md` `line 38` Sensor 路線與 `plugin-agy`/`plugin-pi`)；`cursor/plugins/pstack` `0.15.51` (monorepo `37a77f7` / `pstack/` `aa9d1df`, 26,436★, 刪除 `epistemics.md` `#1236` 與 `check-plan.mjs`/`orchestrate.md` `#1249`，新增 `/no-prose` `#1422` 與 `worker.md` `#1249` → 新增 **E10**)；`fengshao1227/ccg-workflow` `v3.8.4` (`998c9e0a`, 6,004★)；`garrytan/gstack` `v1.113.1.0` / `HEAD=ec10f546` (145,013★, 強化 hook `await stdin` 防 fail-open 與 `gstack-ablation-audit`)；`Fable-Orchestrator` 維持 **HTTP 404 / GraphQL 無法解析**、`100yenadmin` **已封存（`archived: true`）**、其餘 3 個與 `DannyMac180/fable-advisor`（`v5.0.0` `200c2a39`）趨於靜止（生態補充：`Atman36/fable-orchestrator` `v2.61.0` `afe7d4e2` / `docs/deferred-gate` `7b8d899a`）。
>   - **§2.7 / §3 / §5 / §W5 具名上游**：`obra/superpowers` `v7.1.0` (`522986da`, 340,902★, `#2742` 嚴守 `<20KB`)；`teamwork-preview` 屬 Antigravity runtime 閉源內建功能（無公開 URL，本機 `agy 1.6.1`）；`humanlayer/ACE-FCA` (`da16ab73`, 2,881★)；`bmad-code-org/BMAD-METHOD` `v7.2.1` (`466d3822`, 57,040★)；`dagger/container-use` **2026-12 已正式封存（`archived: true`, `3d952216`, 4,122★）** 驗證 R9 輕量側錄決策正確；`villetakanen/asdlc-io` `v0.27.2` (`79e840f5`, 51★)；`alecnielsen/adversarial-review` (`1fc1f7a7`, 53★)；`devflowinc/uzi` `v0.0.2` (`421685f6`, 583★)；`anthropics/claude-code` `#79798` **CLOSED** / `#76689` **OPEN**。
> - **R2 本機對位實況（`HEAD=cc5e7e0`）**：`.claude/skills/` **63 個**、`agents/` **15 對**（8 active + 7 孤兒 0 引用）、`gen-dev-workflow/SKILL.md` **301 行 / 16,951 chars / 28,927 bytes** + 8 `references/`（925 行，含 `token-budget-gate.md` 46 行 `<40% / 40–60% / >60%`）、`wf-state.sh` **578 行**（15 子命令 / 14 `case` 分支 / 18 欄 schema / 18 條轉移 / `REWORK_CAP=2`）、**7 支 hook + 10 支測試實跑 10/10 PASS**、`CLAUDE.md:46` **981 tests** 基線；並抓出 **2 項活體缺陷（`S1`, `S2`）與 4 項本地漂移（`Drift-1`–`Drift-4`）**。
> - **權威全案索引**：全文件所有項目唯一最新狀態、依據路徑與剩餘待開發清單，見文末 [**📊 全案狀態與可開發項目總表（2026-12-20 核對基準）**](#-全案狀態與可開發項目總表2026-12-20-核對基準)。
>
>
> **2026-11-18 新增第九、十、十一部分（外部三大工作流體系實查比對：`ccg-workflow`、`gstack`、`Fable-Orchestrator` 查證與公開 `*/fable-orchestrator` 生態系）**：
> - **第九部分 `fengshao1227/ccg-workflow`（`v3.7.4`，`HEAD=2f12cc5f7862437e46ff498ad844ca62c65e77aa`，5,982★）**：TS CLI + Go 5.16.0 多模型橋接器 + Hook 抗壓縮注入（`SessionStart`、`UserPromptSubmit`、`PreToolUse updatedInput`）+ `/ccg:go` 10 策略路由 + `dsh-ccg` 機械式檔案衝突拒絕。提煉 **F1–F6 共 6 項**（`PreToolUse(Agent)` `updatedInput` 注入、`SessionStart` 重注入、並行 `owns` 碰撞拒絕、跨模型 Unified Diff 隔離重寫、PBT 不變式萃取、環境健檢 `doctor`）。
> - **第十部分 `garrytan/gstack`（`v1.100.0.0`，`HEAD=fda9dea79f131d7731259b9275fc82c04387ca37`，141,990★）**：Bun/TS/bash 單人全棧工程工廠（5,615 tree entries、`.tmpl` 多宿主編譯與 preamble 提升、`freeze`/`careful` fail-closed 護欄、`readSettledTranscript` 有限次 `Stop` 契約、`pregate.json` 與三層評測）。提煉 **G1–G6 共 6 項**（`Edit/Write` worktree 凍結 + `Bash` 護欄、settled-transcript `Stop` 門檻、`tree` 雜湊驗收收據 + `origin/main` 基準、`MISSING COVERAGE` 誠實退化 + 雙層 timeout、雙 harness 等價測試 + 寫前防注入遮罩、`Earn Its Place` 63-skill catalog 與 7 孤兒 agent 剪枝）。
> - **第十一部分 `Fable-Orchestrator` 查證與公開 `*/fable-orchestrator` 生態系**：實證 `gh api users/Fable-Orchestrator` 回傳 HTTP 404、`Fable-Orchestrator/Fable-Orchestrator` 無法解析（若公開 GitHub 外存在同名私有倉庫則無法存取、不作臆測）；同步實查 GitHub 上 4 個公開實作（`codejunkie99/fable-orchestrator` 614★ `e6345e56`、`100yenadmin/fable-token-saving-skills-orchestrator` 103★ `cf1d9a31`、`Rylaa/fable5.2-opus5.5-orchestrator` 86★ `f061e453`、`BuildContext/fable-orchestrator` 4★ `ff39e8cb`），聚焦「高階架構師 + 省額度車道」工程模式，提煉 **H1–H5 共 5 項**（40 行回報上限 + 暫存落盤、200 行預消化 + 5 分鐘 cache 密集回合、Exit-First `^STATUS:` + 禁對唯讀 agent 誤傳 `name`、計畫期反空談 `Stop` 守衛、外部裁判無工具封包上限）。
>
> **2026-10-25 新增第八部分（並完成 §2.7 / §5 / §6 / §7 四大上游最新版追蹤更新）**：**`cursor/plugins/pstack` (`poteto-mode`, v0.15.32 `9580c23`) 深度工程與跨模型對抗體系比對**。
> 作者為 Lauren Tan（`@poteto`，Cursor 核心工程師、React Compiler 成員）。與前幾部分的差異：§5 addyosmani 比廣度與 CI 規範、§6 mattpocock 比前置需求對齊、§7 pilotfish 比單 session 微觀派發經濟學；§8 `pstack` 則是**「Go deep first, fearless parallelism, anti-slop & cross-model verification」**的實戰工程系統（1 路由入口 `/poteto-mode` + 23 playbooks + 34 situational skills + 24 principle skills）。提煉出 **E1–E9 共 9 項高投報可借鏡設計**（含 `correct` 四層防禦升級階梯 + 規則↔強制器配對表、`blast-radius` 單一安全事實 5 級實證階梯、`show-me-your-work` TSV 決策軌跡與跨模型 transcript 稽核、提問前經驗性分叉分類器與禁用 subagent resume、`attack-the-premise` 兩敗質疑前提熔斷律、`worktree-audit.sh` 唯讀 5 桶盤點、`bugbot-triage.md` 機器審查誤報模式庫等）。
>
> **2026-09-18 新增第六部分**：**mattpocock/skills 對齊型 Skill 體系比對**。
> 與 §5 的差異：addyosmani 是「同構但更寬」，Pocock 是「**異構且更窄**」——
> 幾乎不做流程強制（零 state、零 orchestrator hook），把全部賭注押在**開發啟動前的需求對齊**。
> 核心結論：兩者互補，他賭對齊、我們賭執行；**我們最大缺口是 STAGE 0a 起就假設需求已經清楚**。
> （**2026-09-18 更新**：此缺口已由 C4／`gen-grill` 補上，見 §3.1 與 §5 建議借鏡表。）
> 最值得借鏡的 4 項：`CONTEXT.md` 領域詞彙表、`gen-dev-workflow` 改 user-invoked 省 13 行常駐
> context、`.out-of-scope/` 拒絕決議 KB、mechanical/judgement 二分（能做成檢查就別寫成規則）。
>
> **2026-09-17 新增第五部分**：**addyosmani/agent-skills 開源 Skill 體系比對**。
> Addy Osmani 的 agent-skills（25 skills、9 slash commands、跨 10+ agent 平台）
> 與我們 gen-dev-workflow 的完整對位分析。核心結論：Addy「寬而淺」（廣度取勝），
> 我們「窄而深」（深度取勝）。最值得借鏡的 4 項：Slash Command 簡化入口、
> `/build auto` 自動模式、`interview-me` 一問一答需求探索、共享 `references/` checklist。
>
> **2026-08-15 新增第三部分**：**知名開發者的實務工作流比對**（Huntley 的 Ralph、
> HumanLayer 的 ACE-FCA、Harper Reed 三件式、Hashimoto 的 16-session、Kent Beck 的
> Augmented Coding、Böckeler 的 Harness Engineering、Vincent 的 Superpowers，
> 以及 Steinberger 的**反方立場**）。與第二部分的差別：那邊比的是學術框架，這邊比的是
> **具名工程師跑在真實專案上的手工流程**。結論分成「已經有的／真正可學的／刻意不學的」三類，
> 高價值新洞察只有一項：**context 主動維持 40-60%，而非撞到 150k 才剎車**。
>
> **2026-08-16 三輪查證完成**：第一輪 8 項（§2）、第二輪 13 項（§3.5）、第三輪 19 項（§3.6），
> **32 項候選全數查證完畢、零淘汰**。合計 **11 項判定 REVISES（修正既有結論）**，
> 最重要的三條：機制 6 的理由歸因錯誤（應為同分佈熟悉度而非能力不足）、
> Gap 2.6 的 hook 用了無效的 `exit 1`（偵測得到卻攔不住）、
> 稽核對象應是系統側錄的軌跡而非 agent 自述。
>
> **2026-08-16 補記**：(B) 真正可學的 4 項已補上逐項的「現況 → 差距 → 判斷」推導與
> **建議動工順序**（審查槓桿階層 → context 主動巡航 → Guide→Sensor → anti-slop，
> 見 §3(B) 末表）。同時修正 §2.1 Ralph 的標籤（原標「可學」與 §3(C)「刻意不學」自相矛盾，
> 已改為「佐證」並補完整推導）。**四項截至此日全部仍是提案，未動程式碼。**
>
> **🔴 2026-08-10 重大變更：委派傳輸層由 `agy -p` headless 改為 `gemini-mcp-tool`（MCP）。**
> 底層後端不變（`gemini-mcp-tool` 內部就是 antigravity-cli），換掉的是**傳輸層**。
> 這直接推翻了本文件兩處的既有結論——**§2.3 痛點三**（agy 強耦合與退出碼遮蔽）與
> **§3 提案 4 `wf-exec.sh`**（原被定性為「為一條已不走的路徑寫轉接層」）。
> 委派不是死路，是傳輸層壞掉；換掉之後 orchestrator 模式才第一次真正成立。
> 詳見各節的 2026-08-10 校正註記。
>
> **2026-08-06 補記**：SKILL.md STAGE 6（清理 Worktree）新增「文件同步」前置步驟——執行清理前先呼叫 gen-sync-docs-by-branchs（以當前分支為目標同步文件）→ gen-commit（將同步結果 commit），確保 worktree 移除前 docs 已反映分支最終狀態。此為已落地的流程變更。
>
> **⚠️ 2026-08-06 狀態校正（重要）**：本文件 §5 的 5 項 teamwork-preview 借鏡提案，
> **實查確認全數已落地**（多數走 Claude `Workflow` 工具，而非提案設想的實作形式），
> 文件此前仍將其列為「待實施藍圖」。~~實際剩餘待辦僅 §3 的 4 支基礎腳本，其中提案 4（`wf-exec.sh`）的前提存疑。~~
> （**2026-12-20 補註**：此句僅為 `2026-08-06` 快照；後經 `2026-08-10` 定案提案 4 `❌ 不採用` 並陸續擴充 Part 3–11，現行權威全案狀態與剩餘待辦請以文末 [**📊 全案狀態與可開發項目總表（2026-12-20 核對基準）**](#-全案狀態與可開發項目總表2026-12-20-核對基準) 為準。）**逐項實查證據見 Part 2 末「📊 落地現況」表與文末全案總表**，
> 各節內文亦已加上校正註記。閱讀本文件時請以文末總表為最新狀態依據，勿直接採信各節原標。

---

## ✅ 已修正項目（已確認的程式碼缺陷）

> 本區塊只收「**已實查確認、命中真實程式碼**」的缺陷，與各節的「提案／可學項目」分開。
> 提案類請見 §3 的 (B) 真正可學與其動工順序表；本區塊是**曾經壞掉的東西**。
> 目前列管 1 項，已全數修復——BUG-1 於 2026-08-17 修正並實測驗證。

### BUG-1 · Gap 2.6 的 hook 用了無效的 exit code（發現於 2026-08-16）

| 欄位 | 內容 |
|:---|:---|
| **狀態** | ✅ **已修**（2026-08-17，兩處均改為 `sys.exit(2)` 並實測驗證） |
| **檔案** | `.claude/hooks/wf-guard-stage-check.sh` 第 **111**、**126** 行（2026-08-16 歷史行號；`2026-12-20 HEAD=cc5e7e0` 現位於第 **112**、**128** 行） |
| **所在分支** | `main`（檔案就在當前分支，可直接讀原始碼核對） |
| **原現況** | 兩處阻擋路徑均為 `sys.exit(1)` |
| **修法** | 改為 `sys.exit(2)`（兩處），並各補一行註解說明 `PreToolUse` 的 exit code 語意 |
| **effort** | 極低 |
| **嚴重度** | 🔴 高——這是**目前唯一命中真實程式碼**的缺陷 |

**問題描述**：

這支 hook 是 **Gap 2.6 的解法**，掛在 `PreToolUse`，用途是偵測「stage 還停在 `4` 就想派發 responder」並擋下該次派發。

但依 Claude Code 官方 hooks 文件，`PreToolUse` **只有 `exit 2` 具阻擋力**；其餘退出碼屬 non-blocking error——會在 transcript 印一行錯誤，然後**動作照跑**。

所以這支 hook 的實際行為是：

| 環節 | 狀態 |
|:---|:---:|
| 被呼叫 | ✅ |
| 偵測到違規 | ✅ |
| 印出錯誤訊息與修復指令 | ✅ |
| **實際擋下派發** | ❌ **沒有** |

**它偵測得到，但攔不住。** 文件此前把 Gap 2.6 標為「已修」，實際上該防護當時是**破的**（已於 2026-08-17 修正）。

**驗收方式**：修改後需驗證 stderr 訊息仍會回饋給模型（exit 2 的 stderr 是回饋管道，不能因改動而遺失）。

> **✅ 2026-08-17 實測結果**（四情境，於 `main` 實跑該 hook）：
>
> | 情境 | 期望 | 實測 |
> |:---|:---:|:---:|
> | `stage:"4"` 派發 responder | 阻擋 | ✅ `exit 2` + stderr 完整輸出修復指令 |
> | `stage:"5"` 派發 responder | 放行 | ✅ `exit 0` |
> | state 檔損毀（非合法 JSON） | 阻擋 | ✅ `exit 2` + stderr 錯誤訊息 |
> | 派發非 responder（如 reviewer） | 放行 | ✅ `exit 0` |
>
> stderr 回饋管道確認未因改動遺失，防誤殺保護（無 state 檔／非 responder）亦維持原行為。
>
> 📌 **測試時踩到的坑，記錄供後人**：此 hook 以 `os.getcwd()` 與 **當前 git branch 名**
> 定位 state 檔（檔名須為 `<branch-slug>.json`），**不讀 payload 裡的 `cwd` 欄位**。
> 首次測試用 temp dir + 任意檔名，四個情境全部 `exit 0`，一度誤判「改了也沒用」——
> 實際是測試無效而非修復無效。要測這支 hook，state 檔必須放在
> **當前工作目錄可上溯到的 `.claude/workflow-state/`**、且檔名對上當前 branch。

**為什麼這件事重要（不只是一個 typo）**：

這正是本文件反覆論證的 **Guide vs Sensor**（§2.6 Böckeler）**應驗在自己身上**——

- **Sensor**：動手後的確定性攔截，無法繞過
- **Guide**：引導，可以被忽略

我們**以為**寫了 hook 就取得了 Sensor，但用錯 exit code，它就退化成「**只會印錯誤訊息的 Guide**」。**形式對了，效力沒有。**

而且這條是 §3.5 R3 先從官方文件**推導出**「exit 1 掛成 hook 會失效」，第三輪實查原始碼時**真的在自己的 code 裡撞到**——推論與實證對上了。

> 📌 **延伸檢查建議**：既然 exit code 的語意被誤解過一次，動工時應一併確認
> `wf-state.sh` 的非法轉移 `exit 1` 是否也在某處被當作 hook 掛載。
> 若它只被當一般 CLI 呼叫、由 skill prompt 自行判讀退出碼，那是**機率性**的
> （模型可以無視 exit code 繼續走）——詳見 §3.5 R3。

---

## 🟢 第一部分：歷史基準修復與流程漏洞填補 (2026-07-17 ~ 2026-07-30)

## 0. 完成度總覽（Bug 1.x / Gap 2.1–2.5 核對於 2026-07-21 · Gap 2.6 增補於 2026-08-07）

> 狀態依 [`docs/architecture/2026-12-26-gen-dev-workflow-analysis.md`](../architecture/2026-12-26-gen-dev-workflow-analysis.md) 核對標注。✅ 已修 ｜ 🟡 部分 ｜ ⬜ 待修。（原引用 `docs/features/2026-07-18-...`，該檔已隨文件搬遷／改名不存在。）
>
> **🔍 實查校正 (2026-08-06)**：本註記原寫「`wf-state.sh` 不在本 repo，無法直接讀原始碼，
> 故以該份 analysis 為權威來源」——**此前提已不成立**。該腳本就在本 repo 的
> `.claude/skills/gen-dev-workflow/scripts/wf-state.sh`，**可也應直接讀原始碼核對**，
> 不需再以二手 analysis 文件為權威來源。後續核對本表請以腳本本身為準。

| 項目 | 狀態 | 依據 |
|------|:---:|------|
| **Bug 1.1** `shift 2` crash under `set -e` | ✅ 已修 | 於 2026-07-21 修復，增加參數個數檢查 |
| **Bug 1.2** `set` 無 `=` 致 JSON 損毀 | ✅ 已修 | 於 2026-07-21 修復，拒絕非法格式 |
| **Bug 1.3** `jq_val` 負數被錯轉字串 | ✅ 已修 | 於 2026-07-21 修復，正則精確比對數值 |
| **Bug 1.4** 原子寫入失敗殘留暫存檔 | ✅ 已修 | 於 2026-07-21 修復，加上 fallback 清理機制 |
| **Bug 1.5** `advance` 校驗用 `local` 於函式外致 crash | ✅ 已修 | 於 2026-07-21 修復，移除多餘 `local` 宣告（Gap 2.3 修復引入的回歸） |
| **Gap 2.1** Cross-Worktree State Blindness | ✅ 已修 | analysis 總結：SKILL.md 已強制 `git worktree list` 跨區掃描 |
| **Gap 2.2** Quick→Sequence 升級隔離逃逸 | ✅ 已修 | analysis 總結：`upgrade` 後強制建 worktree + promote 狀態 |
| **Gap 2.3** 缺任務完成校驗（`completed_tasks`） | ✅ 已修 | 於 2026-07-21 修復，`advance` 增加任務數量校驗 |
| **Gap 2.4** STAGE 5 缺 `reviewer→responder` 退回 | ✅ 已修 | 於 2026-07-21 修復，新增閉環轉移路徑 |
| **Gap 2.5** 廢棄 `.pending-*.json` 無 `prune` GC | ✅ 已修 | 於 2026-07-21 修復，新增 `prune` 指令 |
| **Gap 2.6** 獨立入口（STAGE 5/6）完全繞過狀態機 | ✅ 已修（2026-08-14 落地 + 2026-08-17 修正 hook exit code + 2026-11-09 補齊 `done→5`/`done→6` 重入） | 於 2026-08-14 以方案 A + C 修復：`SKILL.md:146` 首步硬性化、`.claude/hooks/wf-guard-stage-check.sh` 於 `PreToolUse` 攔截 responder 派發、`wf-state.sh:98` 補齊 `4->5` 等轉移路徑；2026-11-09（PR #246）再補齊 `done->5`、`done->6` 與 `test_wf_state_done_reentry.sh`，讓 STAGE 4 收尾標 `done` 後仍可重入 STAGE 5/6（見 §4 Gap 2.6） |

> **已落地的地基**（analysis 確認，非本 brainstorm 提出的待辦）：`wf-state.sh` 已成 state 檔唯一入口——狀態機轉移表（非法轉移 `exit 1`）、暫停點棘輪（無 `--confirmed` 拒絕 `advance`）、`set` 白名單、schema 校驗 + 原子寫入皆已實作。
>
> **結論**：5 個 Bash Bug 及 Gap 2.1–2.5 均已修復（包含 SKILL.md 層面的 2 項與 `wf-state.sh` 腳本層面的 8 項），腳本脆弱性與狀態機**內部**漏洞已解決。其中 Bug 1.5 是 Gap 2.3 修復方案照抄片段時把 `local` 帶進頂層 `case` 分支所造成的回歸，於本次一併抓出並修正。
>
> **⚠️ 2026-08-07 補記（問題已於 2026-08-14 修復，本段保留為設計啟示）**：上述「已徹底解決」的結論**僅在腳本被呼叫的前提下成立**。Gap 2.6 揭露了守衛架構的結構性盲點——獨立入口（STAGE 5/6）可全程不碰 `wf-state.sh`，使所有內部校驗無從觸發。這不是既有修復的回歸，而是先前分析未涵蓋的層級：**對策必須落在入口攔截（hook），繼續往腳本內部堆校驗無效**。
>
> **📌 2026-08-14 結案**：該判斷成立，已依此落地 hook 攔截層（`.claude/hooks/wf-guard-stage-check.sh`），Gap 2.6 已修復。**但此結論的適用範圍不限於 Gap 2.6**——「守衛需要被呼叫才生效」是結構性盲點，同型弱點仍存在於**委派的工作目錄約束**（MCP 無法指定 cwd，只能靠 prompt 寫絕對路徑），詳見 [`docs/architecture/2026-12-12-wf-state-harness-guardrail.md`](../architecture/2026-12-12-wf-state-harness-guardrail.md) §「同構的第二個弱點」。
>
> **📌 2026-08-21 追加結案（issue #134 / PR #135 已合併）**：該同型弱點亦已落地 hook 層對策 `.claude/hooks/wf-guard-delegate-cwd.sh`——`pre` 端（PreToolUse）檢查派發 prompt 是否含目標 worktree 絕對路徑，缺失即 `exit 2` 阻擋；`post` 端（PostToolUse）以 `git status` before/after 差集偵測越界寫入與越界 commit，**只告警不阻斷**並寫入稽核紀錄。與 Gap 2.6 的差別在於：Gap 2.6 可事前阻斷，本項因 MCP 介面無 cwd 參數而**預防在物理上不可得**，確定性偵測即為天花板。

---

## 1. 總結與設計哲學批評 (Linus-Style Critique)

> 「這個工作流設計的核心品味漏洞在於：它試圖用一堆 Markdown 文字去『說服』LLM 遵守狀態轉移。這就跟寫一份『請不要碰野指針』的安全規範給 C 語言實習生，然後指望程式永遠不會 Segment Fault 一樣荒謬。更糟的是，用來作為防護欄的 Shell 腳本（`wf-state.sh`）本身寫得漏洞百出，在 `set -e` 的環境下一碰就碎。」

### 🟢 展現好品味的設計 (Good Taste)
* **Token Budget Gate 的閉環設計**：這解決了長流程下 LLM 的 Context 容易爆炸的**真實問題**。在 >150k（`2026-07-17` 原制；`2026-12-20 HEAD=cc5e7e0` 註：PR #270 後已升級為 `references/token-budget-gate.md` 46L 三段視窗占比 `<40% / 40–60% / >60%`）時強制寫入 checkpoints、WIP commit 並交接給新 session 的作法，是極其實用且具彈性的。
* **基於 Worktree 的多流程並行隔離**：透過 `git worktree` 將不同分支的開發徹底隔離在獨立的工作區中。這從**資料結構**與**目錄實體**上直接消滅了並行衝突的可能，而不是試圖用複雜的鎖（Lock）去修補它。這正是簡化資料結構以消除特殊情況的典範。

### 🔴 湊合與糟糕的設計 (Bad Taste)
* **過度工程的「人肉暫停點」**：完整流程中包含了至少 6 個固定暫停點，在 STAGE 2 中甚至每完成一個任務就要暫停一次。這把原本應該自動化運行的編排器，變成了需要人類不斷點擊確認的「高頻打擾器」。
* **防禦性程式碼的缺失**：`wf-state.sh` 雖被立為唯一狀態入口，但其參數解析脆弱，未對變數型別與參數個數進行防禦性檢查。

---

## 2. 當前瓶頸與限制分析

### 2.1. 人在迴口（Human-in-the-loop）頻率過高
* **現象**：STAGE 2 實作階段會根據任務清單逐一分派並暫停。當任務量多（例如 5-10 個小任務）時，頻繁的暫停展示變更與確認，嚴重打斷了開發的流暢性。
* **瓶頸**：LLM 雖然能自動寫代碼，但頻繁的人工確認要求使用者的注意力維持在低效的等待狀態。

### 2.2. 跨工作區狀態盲區 (Cross-Worktree State Blindspot)
* **現象**：自 STAGE 1 起，狀態 JSON 會被 promote 並搬移到各 Worktree 的 `.claude/workflow-state/` 中，而 Root 倉庫對應的 JSON 會被刪除。
* **瓶頸**：當使用者在 Root 倉庫重新啟動 Claude session 並嘗試呼叫 `continue` 時，根目錄的 Agent 由於對 Worktree 目錄毫無感知，會判定「找不到任何活動中的工作流」。

### 2.3. 外部 `agy` CLI 強相依 — 🔄 已改善（2026-08-10 換傳輸層）
* **現象**：流程的核心委派動作（如 brancher、implementer、publisher）完全依賴外部 `agy` 命令。
* **限制**：若 `agy` 未正確配置在 PATH，退回 Fallback 模式後的行為描述含糊。且由於 Fallback 模式無法有效委派，整條流程的優勢將不復存在。

> **🔍 2026-08-10 校正**：本節的問題比原本描述的**更嚴重**——實際上 `agy` 就算在 PATH 裡
> （實查 `/Users/yomiry/.local/bin/agy`，v1.1.11），**`agy -p` headless 路徑仍不可用**：
> 不吃 stdin、權限會卡死。也就是說委派**一直**落在 fallback，「流程優勢不復存在」不是假設情境，
> 是常態。
>
> **已採取的對策**：傳輸層改走 MCP 工具 `mcp__gemini-cli__ask-gemini`（後端仍是 antigravity-cli）。
> 實測驗證通過：可寫新檔、可改既有檔、可跑 shell、可 `git commit`（commit hash 與磁碟狀態
> 均經第三方驗證，非採信子進程回報）。
>
> **殘餘限制**（換傳輸層解決不了的）：
> 1. **仍是單一外部依賴**——MCP server 掛掉照樣退 fallback，只是失效點從 CLI 移到 MCP。
> 2. **無法指定 cwd**——工作目錄只能靠 prompt 寫絕對路徑約束，屬文件層自律，非程式強制。
>    這與 Gap 2.6 是同一類結構性弱點：**約束寫在 prompt 裡 = 沒有強制力**。
> 3. **無 `--print-timeout` 對應物**——長任務無逾時控制，卡住只能人為中斷。
> 4. **退出碼遮蔽問題換了形式但沒消失**——MCP 回傳的是文字，沒有 exit code 概念；
>    子進程宣稱「測試通過」同樣不可採信，仍須主對話親自跑測試驗證。

---

## 3. `wf-state.sh` 中的 Bash Bug 細節與具體修復方案

以下是目前 `wf-state.sh` 腳本中存在的四個 Bash Bug 及其具體修復方案：

### Bug 1.1: `shift 2` Crash under `set -e` — ✅ 已修
* **問題根源**：由於腳本設定了 `set -euo pipefail`，當執行 `advance`、`init`、`promote` 等指令時，如果使用者漏傳了選填或必填參數（例如少傳了 `<next>`，僅執行 `wf-state.sh advance config.json`），`$#` 數量小於 2，此時執行 `shift 2` 會返回退出狀態碼 `1`。這會觸發 `set -e` 導致腳本直接異常退出（Crash），而無法輸出優雅的 Usage 說明。
* **受影響程式碼片段 (`wf-state.sh` Line 221)**：
  ```bash
  f="$(resolve "$1")"; next="$2"; shift 2
  ```
* **具體修復方案**：
  ```bash
  f="$(resolve "$1")"
  if [ $# -ge 2 ]; then
    next="$2"
    shift 2
  else
    die "advance 指令需要提供目標階段 (next)，用法：wf-state.sh advance <檔> <next> [--confirmed]"
  fi
  ```
  *(同理，針對 `init`、`promote` 與 `upgrade` 中所有包含 `shift 2` 的參數解析迴圈，皆須在 `shift 2` 前檢查剩餘參數個數)*

### Bug 1.2: Silent Key-Value Corruptions in `set` Command — ✅ 已修
* **問題根源**：在 `set` 命令中，腳本將 args 拆分為 `k` 與 `v`。然而，如果傳入的參數不含 `=`（例如 `wf-state.sh set config.json interrupted_by`），`k="${kv%%=*}"` 與 `v="${kv#*=}"` 會同時解析為鍵名 `"interrupted_by"`。這會導致腳本靜默寫入 `"interrupted_by": "interrupted_by"` 至 JSON 中，造成資料損毀。
* **受影響程式碼片段 (`wf-state.sh` Line 94-95)**：
  ```bash
  for kv in "$@"; do
    k="${kv%%=*}"; v="${kv#*=}"
  ```
* **具體修復方案**：
  ```bash
  for kv in "$@"; do
    if [[ "$kv" != *=* ]]; then
      die "參數格式錯誤：'$kv'。必須為 k=v 格式"
    fi
    k="${kv%%=*}"; v="${kv#*=}"
  ```

### Bug 1.3: `jq_val` String Coercion for Negative Numbers — ✅ 已修
* **問題根源**：在型別判定函式 `jq_val()` 中，判定模式 `''|*[!0-9]*|0*` 用於攔截並強製轉化為 JSON 字串。然而，負數（如 `-42`）因為包含負號 `-`，會匹配到 `*[!0-9]*`。這會使負數被錯誤地強製轉換為 JSON 字串 `"-42"` 而非 raw 數值。
* **受影響程式碼片段 (`wf-state.sh` Line 73-80)**：
  ```bash
  jq_val() {
    case "$1" in
      null|true|false) echo "$1" ;;
      0) echo "0" ;;
      ''|*[!0-9]*|0*) jq -n --arg v "$1" '$v' ;;
      *) echo "$1" ;;
    esac
  }
  ```
* **具體修復方案**：
  使用 Bash Regex 進行精準判斷，只將非合法數值、布林與 null 的內容轉化為字串：
  ```bash
  jq_val() {
    if [[ "$1" =~ ^-?[1-9][0-9]*$ || "$1" == "0" || "$1" == "-0" ]]; then
      echo "$1"
    elif [[ "$1" == "true" || "$1" == "false" || "$1" == "null" ]]; then
      echo "$1"
    else
      jq -n --arg v "$1" '$v'
    fi
  }
  ```

### Bug 1.4: Leftover Temp Files on Rename Failure — ✅ 已修
* **問題根源**：在 `atomic_write()` 中，雖然有在 subshell 中做 validate 校驗，但如果最後的 `mv "$tmp" "$f"` 搬移操作失敗（例如磁碟空間滿了、或者目標目錄的權限被更改為唯讀），因為 `set -e`，腳本會立即中斷退出，但已經建立的暫存檔 `.wf-tmp.XXXXXX` 將會永遠遺留在目錄中。
* **受影響程式碼片段 (`wf-state.sh` Line 62-69)**：
  ```bash
  atomic_write() {
    local f="$1" tmp
    mkdir -p "$(dirname "$f")"
    tmp="$(mktemp "$(dirname "$f")/.wf-tmp.XXXXXX")"
    jq . >"$tmp" || { rm -f "$tmp"; die "非法 JSON，寫入中止"; }
    ( validate "$tmp" ) || { rm -f "$tmp"; exit 1; }
    mv "$tmp" "$f"
  }
  ```
* **具體修復方案**：
  ```bash
  atomic_write() {
    local f="$1" tmp
    mkdir -p "$(dirname "$f")"
    tmp="$(mktemp "$(dirname "$f")/.wf-tmp.XXXXXX")"
    jq . >"$tmp" || { rm -f "$tmp"; die "非法 JSON，寫入中止"; }
    ( validate "$tmp" ) || { rm -f "$tmp"; exit 1; }
    mv "$tmp" "$f" || { rm -f "$tmp"; die "搬移暫存檔失敗，清理暫存檔 $tmp"; }
  }
  ```

---

## 4. 邏輯缺陷與流程漏洞分析 (Logical & Process Gaps)

### Gap 2.1: Cross-Worktree State Blindness (CRITICAL) — ✅ 已修
* **漏洞描述**：當 Sequence 流程推進到 STAGE 1 時，狀態 JSON 被移入工作區，Root 對話便失去了對該狀態的感知。一旦重開 session，用戶在 Root 執行 `continue` 將無法接續進度。
* **解決方案**：
  修改 `SKILL.md` 中續接（continue）狀態定位邏輯。當前目錄找不到狀態時，強制調用 `git worktree list` 遍歷所有活動工作區路徑，並掃描這些工作區的 `.claude/workflow-state/*.json`。

### Gap 2.2: Quick-to-Sequence Upgrade Isolation Escape (CRITICAL) — ✅ 已修
* **漏洞描述**：Quick 模式運行於 Root 倉庫。當呼叫 `upgrade` 提升為 Sequence 流程時，腳本僅僅修改了狀態 JSON，卻沒有在實體層面建立 Git worktree，這導致升級後的 Sequence 流程直接在 Root 倉庫中運行，打破了工作區物理隔離的鐵律。
* **解決方案**：
  在 `SKILL.md` 的 `upgrade` 流程中，強制與建立 worktree 的指令綁定。在 `wf-state.sh upgrade` 執行成功後，必須立即為該分支建立 worktree，複製 Root 中未 commit 的變更至新工作區，並將狀態 JSON promote 到該工作區下，最後指引 Claude `cd` 進入該工作區。

### Gap 2.3: Missing Task Completion Verification — ✅ 已修
* **漏洞描述**：狀態機允許任意從 STAGE 2 推進（advance）至 STAGE 3，而沒有在程式碼層面檢查 `completed_tasks` 陣列是否完整包含 `1` 到 `total_tasks` 的所有任務編號。這使得 LLM 可能因為自律失效，跳過未實作的任務直接申請審查。
* **解決方案**：
  在 `wf-state.sh` 的 `advance` 指令解析中，當目標為 `3` 且模式為 `sequence` 時，增加校驗邏輯：
  ```bash
  if [ "$next" = "3" ] && [ "$mode" = "sequence" ]; then
    local total completed_count
    total="$(jq -r '.total_tasks' "$f")"
    completed_count="$(jq -r '.completed_tasks | length' "$f")"
    if [ "$total" != "null" ] && [ "$completed_count" -lt "$total" ]; then
      die "實作尚未全部完成（已完成 $completed_count / 共 $total 任務），拒絕推進至 STAGE 3"
    fi
  fi
  ```

### Gap 2.4: PR Review responder has no retry loop — ✅ 已修
* **漏洞描述**：在 STAGE 5 中，轉移路徑為 `responder -> reviewer -> publisher`。若 `reviewer` 審查不通過，狀態機沒有回到 `responder` 重新修改的閉環，容易導致流程卡死。
* **解決方案**：
  在 `legal_transition()` 中新增 `reviewer->responder` 的轉移規則：
  ```bash
  legal_transition() {
    case "$1->$2" in
      "0a->0b"|"0b->1"|"1->2"|"2->3"|"3->4"|"3->2"|"4->done"|"reviewer->responder"|"responder->reviewer"|"reviewer->publisher") return 0 ;;
      *) return 1 ;;
    esac
  }
  ```

### Gap 2.5: Orphaned Pending Files — ✅ 已修
* **漏洞描述**：若 Sequence 流程在 STAGE 0a/0b 階段（尚未 promote）被使用者廢棄，根倉庫的 `.pending-<wf-id>.json` 檔案將永遠殘留，缺乏垃圾回收機制。
* **解決方案**：
  在 `wf-state.sh` 中新增 `prune` 命令，允許使用者或系統定期清理建立時間大於 7 天的 `.pending-*.json` 檔案。

### Gap 2.6: 獨立入口（STAGE 5/6）完全繞過狀態機 — ✅ 已修（2026-08-14 方案 A + C 落地；hook exit code 缺陷已於 2026-08-17 修正，見 BUG-1）

* **漏洞描述**：既有守衛（棘輪、轉移表、任務數校驗）**只在 `wf-state.sh` 被呼叫時才生效**。STAGE 5/6 是不在 `0a→0b→1→2→3→4` 主鏈上的獨立入口，缺少前後階段的銜接慣性，LLM 容易在「處理 review 意見」的任務心智下直接派發 responder/reviewer，**全程不碰腳本**——此時沒有任何機制會察覺流程正在推進。

  這與 Gap 2.3 的失效模式**本質不同**，不可混為一談：
  * Gap 2.3 是「呼叫了 `advance` 但校驗不足」→ 補校驗即可堵住。
  * Gap 2.6 是「**根本沒呼叫腳本**」→ 再多校驗也不會被執行到。棘輪防的是「確認前推進」，防不了「繞過腳本推進」。

* **實例（2026-08-07）**：PR #121 / #123 的 STAGE 5 全程跑完（responder 處理 6 則 inline comments → reviewer 複審 → 額外補修同源問題），四個 commit 已推上遠端，但兩個 worktree 的 state 檔**始終停在 `stage: "4"`、`awaiting_confirmation: true`**，看起來像 STAGE 5 從未發生。同一 session 稍早的 STAGE 2→3 反而被腳本正確擋下（`實作尚未全部完成（已完成 0 / 共 6 任務）`）——差別只在於那次有呼叫 `advance`。

  **連帶損害**：STAGE 5 流程的第三步（publisher 更新 PR 描述）一併被遺漏，因為沒有 state 推進來提示還有後續步驟。若此時換 session 續接，新 session 會誤判 STAGE 5 尚未執行而重跑。

* **方案評估**（建議 A + C 併行，跳過 B）：

  **A. 文件層——獨立入口的首步硬性化**
  在 SKILL.md 的 STAGE 5/6 區塊開頭，把 state 推進寫成不可跳過的第一步而非隱含前提：
  ```
  STAGE 5：回覆 PR Review（獨立入口）
  🔴 第一步（不可跳過）：wf-state.sh advance <檔> 5 --confirmed
     ↑ 未執行此步就派發 responder = 流程違規
  → 呼叫 responder agent...
  ```
  成本最低，但**仍只是叮嚀**——本次違規時 SKILL.md 已寫明正確流程（含 `{ stage: 5, mode: "jump" }` 的寫入指示）卻仍被漏掉，證明純文件層不足以獨立成為對策。

  **B. 腳本層——`assert-stage` 子命令**：❌ **不採用**。
  新增 `wf-state.sh assert-stage <檔> 5`（stage 不符則 exit 1）雖比 A 強，但**與 A 共享同一個失效前提**（都要求 LLM 主動呼叫腳本）。多一個子命令卻換不到實質保障，不划算。

  **C. Hook 層——唯一真正的強制**
  以 `PreToolUse` hook 攔截 `Agent` 工具呼叫：偵測到派發 `responder`/`reviewer`/`publisher` 時，檢查當前 worktree 的 state 檔 stage 是否已推進至對應階段，未推進則**阻擋該次呼叫**並回傳提示。
  * **為何有效**：執行者是 harness 而非 LLM，這是唯一「想繞也繞不過」的層級。
  * **代價**：hook 邏輯需維護；且會誤擋「流程外單獨派發 reviewer 做零星審查」的正當用法——需評估是否加白名單，或退而採「警告但不阻擋」。此取捨需由使用者依實際使用習慣決定。

* **落地解決方案（2026-08-14 · 方案 A + C 併行）**：
  1. **方案 A（文件層硬性化）**：`SKILL.md` 的 STAGE 5/6 區塊開頭加粗標示 `🔴 第一步（不可跳過）：推進狀態至 STAGE 5/6`，並明確規範未推進即派發 responder 屬流程違規。
  2. **方案 C（Hook 層強制攔截）**：新增 `.claude/hooks/wf-guard-stage-check.sh`，在 `PreToolUse` 攔截 `Agent`（Claude）與 `invoke_subagent`（Antigravity）呼叫：
     - 若派發 `responder` 且當前 worktree 存在 active workflow state，檢查 `stage` 是否為 `5`；
     - 若未推進（如停在 `4`），Hook 以 exit code 阻擋派發，並在 stderr 輸出精確的修復指令（`wf-state.sh advance <state_file> 5 --confirmed`）；
     - **防誤殺保護**：若目錄下無 workflow 狀態檔（流程外單獨調用），Hook 直接 exit 0 放行。
  3. **轉移表補全**：`wf-state.sh:legal_transition()` 補上 `4->5`、`5->4`、`5->5`、`4->6`、`5->6`、`6->done` 等轉移路徑，確保 sequence 流程回覆 PR 時推進無阻；**2026-11-09（PR #246）再補齊 `done->5`、`done->6`**（並新增 `.claude/hooks/tests/test_wf_state_done_reentry.sh`），修正 sequence 流程於 STAGE 4 收尾標為 `done` 後無法重入 STAGE 5／6 的缺口。

* 🔴 **2026-08-16 實查更正（上述方案 C 的落地實作未達成設計意圖）**：
  `.claude/hooks/wf-guard-stage-check.sh:111,126` 用 `sys.exit(1)`，而官方 hooks 文件明載
  `PreToolUse` **只有 `exit 2` 具阻擋力**，exit 1 屬 non-blocking error、**動作照跑**。
  當時是「偵測得到違規但攔不住」——**Gap 2.6 的防護實際上是破的**。修法：改為 `sys.exit(2)`，**已於 2026-08-17 落地並實測驗證**。
  **已登記為文件開頭的 BUG-1**（✅ 2026-08-17 已修），完整推導見 §3.5 R7。

* **設計啟示**：本 Gap 揭露的是守衛架構的**結構性盲點**，而非單點疏失——「守衛需要被呼叫才生效」。任何未來新增的獨立入口（非主鏈階段）都會重現同一漏洞，因此對策應落在**入口攔截層**，而非繼續往 `wf-state.sh` 內部堆校驗。

---

## 5. 驗證方法 (Verification Methods)

### 5.1. 針對 Bash Bug 的單元測試方法
1. **驗證 Bug 1.1 修復**：
   執行 `./wf-state.sh advance config.json` (故意缺少 target stage)，預期腳本輸出正確的 usage 錯誤訊息，且退出碼為 1，不應 crash 退出。
2. **驗證 Bug 1.2 修復**：
   執行 `./wf-state.sh set config.json interrupted_by`，預期腳本拒絕修改並印出 "參數格式錯誤：'interrupted_by'。必須為 k=v 格式"。
3. **驗證 Bug 1.3 修復**：
   執行 `./wf-state.sh set config.json total_tasks=-5`，隨後執行 `wf-state.sh get config.json`，確認 `total_tasks` 在 JSON 中的值為 raw 數值 `-5`，而不是帶雙引號的 `"-5"`。
4. **驗證 Bug 1.4 修復**：
   建立一個唯讀權限的資料夾，將狀態 JSON 放入其中。執行 `./wf-state.sh set` 寫入該 JSON。由於搬移必會失敗，檢查該唯讀目錄下是否殘留有 `.wf-tmp.XXXXXX` 暫存檔，預期無任何殘留。

### 5.2. 針對流程漏洞的整合驗證
1. **驗證 Cross-Worktree 續接**：
   在新 session 的 Root 倉庫中呼叫 `continue`，確認腳本會輸出當前所有 worktree 中的 active workflows 列表。
2. **驗證 Quick 升級隔離性**：
   啟動一個 quick 流程，並執行 `upgrade`。驗證系統是否確實自動建立了對應的 git worktree，並且狀態 JSON 成功被 promote 至該 worktree 目錄下。


---

## 6. 後續發現的待修項目（2026-07-21 之後）

### Bug 1.6: `promote` 後 `stage-done <1>` 恆遭拒，STAGE 1 happy path 斷裂 — ✅ 已修

* **撞到的情境**：2026-07-25 用本流程實作 §P13（PR #100）時，STAGE 1 建好 worktree 後，照 SKILL.md 的指示跑 `promote` → 隨後 `stage-done <檔> 1`，被腳本直接拒絕：
  ```text
  wf-state: sequence 模式 stage-done 參數須等於目前 stage（目前：0a），改 stage 請用 advance
  ```
* **根因（已實查 `wf-state.sh` 原始碼與多次隔離重現確認）**：
  - `promote`（Line 144-163）只做兩件事：把 `.branch` 欄位填上、把檔案搬到新 worktree。**它不碰 `stage` 也不碰 `mode`**——所以 promote 完的檔案仍是 `{mode: "sequence", stage: "0a"}`。
  - 但 SKILL.md 的「狀態機腳本」表格指示 STAGE 1 建好 worktree 後執行 `stage-done <檔> 1`。
  - `stage-done`（Line 176-187）在 sequence 模式下強制 `<stage> 參數 == 目前 stage`（Line 182-184）。此時目前 stage 還是 `0a`，傳 `1` 必被拒。
  - 換句話說：**SKILL.md 記載的 STAGE 1 收尾流程，在 sequence 模式下必定失敗**。正常 sequence 從 0a 一路 `advance` 上來時，promote 發生在 STAGE 1，但 stage 欄位並沒有跟著 promote 一起前進到 `1`，兩者脫節。
* **我最初的誤判（記錄下來以免重蹈）**：當下我把 `&&` 鏈的中斷誤讀成「`promote` 把 state 檔吃掉了」，還推測是 `--dest` 指向不存在目錄 + EXIT trap 所致。**這個診斷是錯的**——事後隔離重現證明 `promote` 對不存在的 dest 目錄運作完全正常（`mkdir -p` + `claim_new` 會建好），檔案該寫的有寫、該刪的 pending 有刪。真正的失敗是後續 `stage-done 1` 被 sequence guard 擋下，中斷了我串起來的 `&&` 鏈，而我沒往下追就 fallback 到 `init --mode jump` 重建。**教訓：`&&` 鏈中斷要逐段定位是哪一段 exit 非零，不要看到 `get` 報 pending 路徑就腦補整條鏈的因果。**
* **⚠️ 一個被否決的錯誤修復方向（記錄下來以免重蹈）**：本文件初稿曾提議「讓 `promote` 一併 `.stage = "1"`」，並自稱「promote 不受轉移表約束，安全」。**這是錯的，經 PR #100 的 CodeRabbit review 抓出並實查確認**：`promote` 不只服務 sequence-from-0a，還服務 **quick→sequence 升級路徑**——SKILL.md L288 明載，`upgrade`（已把 stage 設為 `2`）之後也走 `promote` 把狀態搬進 worktree。若 `promote` 無條件寫死 `stage=1`，會把升級後的 `stage=2` 打回 `1`，讓一個已在實作階段的流程重跑 STAGE 1。原方案只看了一條路徑就下「安全」結論，是典型的以偏概全。
* **正確的修復方向（於 2026-07-30 已實作，限定作用範圍，不動 `promote` 的共用邏輯）**：
  **修復方案：修改 SKILL.md 的 sequence STAGE 1 收尾流程，不碰腳本 (Workaround)**。
  正常 sequence 從 0a 一路 `advance` 上來，promote 之後 stage 仍是 `0a`。收尾時不該用 `stage-done 1`（會撞 guard），而是先 `advance 0b --confirmed` → `advance 1 --confirmed` 走完既有轉移表，stage 到 `1` 後才 `stage-done 1`。這條路徑本來就沒有 0a→0b 的暫停語意，兩個 `--confirmed` 是形式上的多餘，用來強行滿足底層腳本的過關條件。

  > **💡 最後放棄寫進腳本的原因（Linus 哲學與實用主義評估）：**
  > 雖然技術上大可在腳本內新增一段 `if mode==sequence && stage==0a` 的專屬跳躍邏輯，但最終選擇在 AI 操作手冊（SKILL.md）以 Workaround 繞過，原因有二：
  > 1. **破壞與回歸測試風險過高**：`wf-state.sh` 的狀態機是整體流程心臟。動到核心腳本就必須對另外三種啟動模式（`quick`、`jump`、`upgrade`）做全面性的回歸測試 (Regression Test)，牽一髮而動全身，違背「Never break userspace」原則。
  > 2. **實用主義與成本考量**：現有底層狀態機的轉移表（0a->0b->1）邏輯嚴謹且正確，沒有必要為了省兩行指令而去破壞底層架構。修改 SKILL.md 讓 AI 遵守嚴格的腳本規則，成本極低、零副作用且絕對安全。
* **影響面**：只要是**正常 sequence 流程**（非 `--mode jump`）跑到 STAGE 1，都會撞到。本次因為 fallback 到 jump 模式而繞過，但 jump 模式喪失了 sequence 的轉移表保護——是繞過不是修好。
* **驗證方法**：
  ```bash
  P=$(wf-state.sh init)                                    # sequence, stage 0a
  wf-state.sh promote "$P" --branch feat/x --dest wt/.claude/workflow-state
  WT=wt/.claude/workflow-state/feat-x.json
  wf-state.sh advance "$WT" 0b --confirmed
  wf-state.sh advance "$WT" 1 --confirmed
  wf-state.sh stage-done "$WT" 1
  
  # Assertions
  # jq -r '.stage' "$WT" 應為 "1"
  # jq -r '.awaiting_confirmation' "$WT" 應為 "true"
  ```

---

## 7. STAGE 1 規劃文件搬移需求（2026-07-30 補記）

> 此項由 SKILL.md commit `acf4f70`（2026-07-29）新增，非 brainstorm 原始提案，補記於此供完整性。

### 問題

STAGE 0a/0b 產出的功能規格（`docs/features/...`）與實作計畫（`docs/plans/...`）是在**原 repo 目錄**中建立的未 commit 檔案。STAGE 1 建立的新 worktree 從 `origin/main` checkout 出來，**不會包含這些檔案**。若不搬移，state 檔記錄的 `spec`/`plan` 路徑切進 worktree 後指向不存在的檔，STAGE 2 的 implementer 讀不到計畫。

### 已落地的解決方案（SKILL.md「分支與 Worktree 建立」章節步驟 5）

> **✅ 2026-08-17 實查核對**：`main` 的 `.claude/skills/gen-dev-workflow/SKILL.md:247-257` 確有此步驟，
> 標題為「🔴 帶入 STAGE 0a/0b 產出的規劃文件（正常路徑必做）」。**本節「已落地」標記成立。**
> 核對時發現本節有兩處與實作不符，已於下方更正（原記載保留為刪節線供追溯）。

- STAGE 1 建好 worktree 後、`cd` 進去之前，先 `mkdir -p` 目標目錄，再用 `cp` 將原 repo 中的 spec 和 plan 檔案複製到新 worktree 的同名路徑下。
- 用**複製**不用 commit + cherry-pick：規劃文件在原 repo 尚未 commit，~~複製後由 STAGE 2 的實作 commit 一併帶進 branch~~ → **複製過去後在 worktree 中呼叫 `gen-commit` 將文件 commit**，不需在 base branch 上多留一個 commit。
- 複製後驗證兩檔案都存在於新 worktree，缺任一個就停下回報，**並於確認存在後執行 `gen-commit`，不要帶著未 commit 的狀態進 STAGE 2**。
- **路徑維持 repo 相對路徑不變**（例 `docs/plans/2026-05-03-cart.md`），所以 state 檔的 `spec`/`plan` 欄位**不需改寫**，切目錄後自然指向新 worktree 內的同名檔——這正好解掉本節「問題」段落擔心的路徑失效。
- ~~原 repo 的那兩份留著不刪：它們是規劃階段的產物，刪除等於在使用者還沒確認流程走完前銷毀資料。~~（**2026-12-20 實查更正**：現行 `.claude/skills/gen-dev-workflow/references/branch-worktree-rules.md:30-60` 已改為在 worktree `gen-commit` 後，以 `git hash-object` vs `rev-parse HEAD:<path>` 逐檔比對 blob hash，相符即刪除原 repo 檔案以防孤兒殘留。）
- issue-id 路徑（跳過 STAGE 0a/0b）沒有這兩份文件，本步驟略過。

> **📌 兩處更正的意義**：commit 時機從「留到 STAGE 2 順便」收緊為「當場 commit」，
> 是刻意的——未 commit 的規劃文件跨越 stage 邊界，等於讓 STAGE 2 在一個髒工作區上開工。
> 這與本文件反覆論證的「別讓保證依賴後續步驟記得做」是同一條原則。

### 與 Bug 1.6 的交互作用

Bug 1.6 的 promote 斷裂**不影響此搬移步驟**——搬移是在 promote 之後、`stage-done` 之前的獨立動作。但若 Bug 1.6 導致 STAGE 1 收尾失敗而 fallback 到 jump 模式，jump 模式跳過 pending→promote 流程，可能也跳過此搬移步驟（jump 模式自 init 就直接建在 worktree 內，不經過「原 repo → 新 worktree」的搬移）。issue-id 路徑本身不受影響（無 spec/plan 檔可搬）。

---

## 🔵 第二部分：多 Agent 框架比對與 2.0 架構優化提案 (2026-07-30)

## 1. 開源多 Agent 框架深度比對矩陣與架構解析

為提升 `gen-dev-workflow` 的架構品味與多 Agent 協作能力，我們針對目前業界最具代表性的 4 個開源多 Agent 軟體開發框架進行深度解構：

1. **MetaGPT** (DeepWisdom)：基於 SOP (Standard Operating Procedure) 的結構化 Markdown 文件驅動框架。
2. **AutoGen** (Microsoft)：基於靈活對話式網絡 (Conversational Network) 與動態 GroupChat / Director 的多 Agent 框架。
3. **SWE-agent** (Princeton)：專為 GitHub Issue 自動修復設計的 ACI (Agent-Computer Interface) 工具驅動框架。
4. **ChatDev** (OpenBMB)：採用瀑布式/敏捷階段化 Chat Chain 與對立角色雙重校驗（Double-check）的模擬軟體公司框架。

### 1.1 完整多維度架構比對矩陣

| 比較維度 | MetaGPT | AutoGen (Microsoft) | SWE-agent (Princeton) | ChatDev (OpenBMB) | `gen-dev-workflow` (本專案) |
|:---|:---|:---|:---|:---|:---|
| **1. 任務分解 (Task Decomposition)** | 基於 SOP 範本（PRD, Architecture design, Tasks）一次性層級化分解。 | 動態對話中由 Admin / UserProxyAgent 或 LLM Director 隨機應變拆解。 | 依據 Issue 描述由 Single Agent 透過 ACI 進行一步步搜尋與定位。 | Chat Chain 階段化分解（Demand, Coding, Testing, Documentation）。 | 兩階段拆解：STAGE 0a/0b 規劃，STAGE 2 依 task 陣列單元推動。 |
| **2. 角色分工 (Role Specialization)** | 嚴格角色定義（PM, Architect, Engineer, QA），強型別輸出。 | 靈活 Prompt 角色（Assistant, UserProxy, Critic），基於對話輪詢。 | 單一全能 Agent (SweAgent)，無多角色切換，高度依賴 ACI 工具。 | 雙角色階段對話（CEO↔CPO, CTO↔Programmer, Reviewer↔Tester）。 | 專用角色 Agent（brancher, implementer, reviewer, publisher, responder）。 |
| **3. 狀態持久化 (State Persistence)** | 依賴結構化文件（`docs/`）與 Message History 序列化。 | 記憶體內部 Message History、可選 Save/Restore Session 狀態。 | 軌跡日誌 (.traj)，記錄每步 ACI 指令與環境 Feedback。 | Phase 狀態 JSON、Chat log 與實體程式碼產物。 | 雙重持久化：JSON 狀態檔 (`wf-state.sh`) + Git worktree / commit 快照。 |
| **4. 記憶體管理 (Memory Management)** | `Memory` 類別，發佈-訂閱 (Pub/Sub) 訊息總線 (Environment)。 | 對話長度限制、Context 壓縮或外掛 vector store / RAG 擴充。 | 自訂 ACI 觀察截斷與關鍵提示詞 Window 滾動機制。 | 階段結束後總結對話歷史，傳遞精簡Context至下一 Phase。 | Token Budget Gate（2026-07-30 原 >150k 自動 checkpoint；2026-12-20 現為 `token-budget-gate.md` 46L `<40% / 40–60% / >60%`）與 Observation truncate。 |
| **5. 執行環境 (Execution Env)** | 本地 Python 環境或 Docker 容器。 | Docker 容器沙盒（`DockerCommandLineCodeExecutor`）確保安全。 | Docker 容器環境（SWE-bench 評測專用沙盒）。 | 本地 Python 虛擬環境。 | Git worktree 物理目錄隔離 + 本地 Shell / `agy` CLI 執行。 |
| **6. 品質與驗證 (Quality Verification)** | 自動化單元測試產製、程式碼審查文件 (Code Review SOP)。 | Human-in-the-loop 確認、對話終止條件（TERMINATE）、代碼執行測試。 | 執行專案既有 Test Suite、語法檢查與 Diff 比對驗證。 | Tester Agent 執行程式，過濾黑盒測試與白盒測試錯誤。 | 雙層審查：STAGE 3 code-review、STAGE 5 PR review，結合 test-worker。 |
| **7. 擴充性 (Extensibility)** | 自訂 Role / Action / SOP 範本，擴充性極高。 | 開放對話網絡架構，可任意自訂 Agent 轉移圖 (GroupChatManager)。 | 客製化 ACI 指令集 (.yaml 配置檔)，適合改進 Tooling。 | 自訂 Chat Chain 節點與角色 Prompt 字典檔。 | Bash 腳本 (`wf-state.sh`) + Markdown Skill (.agents/)，易於自訂擴充。 |
| **8. 容錯與恢復 (Fault Tolerance)** | 重新觸發失敗 Action，依賴 SOP 重試機制。 | 人工干預輸入、自動重試上限、Fallback 至其他 Agent。 | 軌跡重放 (Replay) 與錯誤恢復 ACI 命令。 | 多輪對話自動修正語法與執行錯誤。 | 本地快照 Tag (wf-checkpoint) 自動回滾，支援 `cmd_rollback.sh`。 |

---

### 1.2 開源框架的核心架構亮點與啟示

1. **MetaGPT 的啟示 — SOP 標準作業程序與強型別文件**
   - *亮點*：MetaGPT 成功證明了「人類 SOP 是約束 LLM 幻覺的最強武器」。將複雜軟體開發拆解為 PM 寫 PRD → 系統架構師寫 Data Structures & Interface Definitions → 工程師寫 Code 的線性流水線，極大地降低了語意模糊度。
   - *gen-dev-workflow 借鏡*：保留並強化 STAGE 0a (Issue Analysis) → STAGE 0b (Spec & Plan) → STAGE 2 (Task Execution) 的文件驅動流水線，並確保各階段產出（`docs/issues/specs/`）格式嚴格受到 Schema 檢驗。

2. **AutoGen 的啟示 — 彈性對話圖與動態暫停控制**
   - *亮點*：AutoGen 允許動態切換 Human-in-the-loop 模式（`ALWAYS` / `NEVER` / `TERMINATE_ONLY`）。在不需要人類干預時能全速運轉，遇到關鍵節點或異常時才主動轉交控制權。
   - *gen-dev-workflow 借鏡*：消除過往「每完成一個小 Task 就強制人工點擊確認」的打擾行為，引進 `pause_level`（`strict` / `balanced` / `autonomous`）動態暫停粒度。

3. **SWE-agent 的啟示 — ACI 簡化觀察與專用環境保護**
   - *亮點*：SWE-agent 發現 LLM 面對數千行 Terminal 輸出時極易流失注意力。其 ACI (Agent-Computer Interface) 機制只顯示關聯行數，並提供專用視窗滾動工具；同時所有破壞性改動均在獨立容器沙盒內進行。
   - *gen-dev-workflow 借鏡*：導入 Proposal 3 的 `wf-truncate.sh` 動態觀察截斷引擎，將過長 Build/Test 輸出優雅折疊；同時利用 Git worktree 與安全回滾保護 metadata。

4. **ChatDev 的啟示 — 雙角色對話校驗與階段化 Checkpoint**
   - *亮點*：ChatDev 在 Code Review 與 Testing 階段採用雙角色互相對抗校驗（Reviewer 與 Programmer 對話修正直到通過），並在階段交接時對 Context 進行歸納壓縮，避免歷史對話污染。
   - *gen-dev-workflow 借鏡*：在 STAGE 3 Reviewer 與 STAGE 5 Responder 之間建立明確的閉環狀態轉移表（`reviewer ↔ responder`），確保審查退回後可正確重試。

---

## 2. `gen-dev-workflow` 未解痛點與架構瓶頸深度分析

雖然 2026-07-21 的歷史修復穩固了地基，但在實戰對抗與極限壓力測試中，`gen-dev-workflow` 仍暴露出 5 大致命痛點：

### 2.1 痛點一：人在迴路（Human-in-the-loop）頻率過高致體驗崩潰
- **現象與瓶頸**：原流程在 STAGE 2 實作階段中，每完成一個小 Task 就會觸發 `awaiting_confirmation=true` 並強行暫停，要求使用者輸入 confirm 或點擊確認。若一個 Feature 拆解為 8 個 Task，使用者必須被被打斷 8 次，使自動化編排器退化為「高頻打擾器」。
- **根因分析**：`wf-state.sh` 腳本中 `stage-done` 與 `task-done` 寫死了暫停邏輯，缺乏動態調整暫停層級（Granularity）的配置欄位；同時 `apply_sets()` key 白名單拒絕外來 key 寫入，導致無法靈活切換自動化程度。

### 2.2 痛點二：跨 Session 狀態盲區（Multi-Session State Blindness）
- **現象與瓶頸**：當工作流推進至 STAGE 1 並促動（promote）狀態 JSON 至 Worktree 目錄（`.claude/workflow-state/`）後，Root 倉庫對應的 JSON 會被刪除。當使用者在 Root 倉庫重新開啟 Claude session 試圖執行 `continue` 續接時，系統會回報「找不到任何活動中的工作流」。
- **根因分析**：雖然 `SKILL.md` 規範了跨 Worktree 搜尋，但當 CLI 或入口腳本在 Root 執行時，缺乏全域掃描機制，且缺標準化的 Worktree 狀態檢索匯流排。

### 2.3 痛點三：外部 `agy` CLI 強耦合與退出碼遮蔽漏洞 — 🔄 已改善（2026-08-10 換傳輸層）
- **現象與瓶頸**：流程的核心子 Agent 委派動作高度依賴外部 `agy` CLI 命令。然而當 `agy` 執行內層指令失敗（例如 `flutter test` 返回非零退出碼 `1`）時，封裝腳本因未正確傳播內層退出碼，誤將狀態捕捉為 `0` (Success)，導致測試失敗卻被系統認定為成功的致命誤判。
- **根因分析**：舊版執行腳本在 `agy` 命令返回後未紀錄 `$?` 便進入警告與 fallback 區塊，吞掉了原始 Exception。

> **🔍 2026-08-10 校正**（與前半部 §2.3 為同一議題，此處為第二部分的重述）：
> 委派已改走 MCP（`mcp__gemini-cli__ask-gemini`），**不再經過 bash 子進程，沒有 `$?` 可傳播**——
> 「退出碼遮蔽」這個具體形狀消失了。
>
> 但**核心風險換了外衣仍在**：MCP 回傳純文字，一樣沒有成功/失敗的機器可判訊號，
> 子進程宣稱「測試通過」與舊版 exit 0 誤判**危害等價**。
> 對策不是轉接層（見 §3 提案 4 的不採用理由），而是**驗收紀律**：
> 主對話親自跑測試與 `git log` / `git status` 驗證，不採信回報文字。

### 2.4 痛點四：不安全的 Git 回滾與 Metadata 破壞風險
- **現象與瓶頸**：當審查退回或任務失敗觸發自動回滾（Rollback）時：
  1. 無法處理 `review` 階段退回標籤（未支援 `target_type="review"`）。
  2. 當分支名稱包含斜線（如 `feature/login`）時，因未轉換為橫槓 slug (`feature-login`)，導致 Checkpoint Tag 比對 100% 失敗。
  3. 任務失敗時，索引計算錯誤地取用 `completed_tasks[-1]`（即已完成的上個任務），導致回滾時誤刪已完成的合法工作成果。
  4. 執行 fallback `git clean -fd` 時，無差別清掉了 `.agents/` 目錄下的計畫與元資料。

### 2.5 痛點五：Observation 截斷算術溢位與暫存資源洩漏
- **現象與瓶頸**：原 truncation 腳本硬編碼假設 `MAX_LINES >= 80`（固定 `head -n 40` 與 `tail -n 40`）。當設定 `MAX_LINES=50` 傳入 60 行輸出時，算術評估算出 `-20 lines omitted`，不僅產生重複行，還輸出 83 行，完全失去截斷作用。此外，中斷執行時未清除 `/tmp` 暫存檔，造成檔案洩漏；`2>&1` 混流輸出則毀損了結構化 JSON 資訊。

---

## 3. 具體架構優化提案與技術實作規格

為徹底解決上述 5 大痛點，我們提出 4 項經實證測試（Empirical Stress Test）嚴格驗證通過的架構優化提案，並附上完整、可直接執行的 Bash 原始碼規格。

---

### 提案 1：動態暫停粒度與狀態機白名單擴展 (`pause_level`) — ✅ 已完成（2026-08-06 · `9bce068`）

> **落地位置**：`wf-state.sh:141` `should_pause()`（單一判定來源）、`:172` enum 校驗、
> `:269`/`:286` 兩個呼叫端；使用者介面見 SKILL.md:179「暫停粒度」與 :872「選項語法」。
> 三處刻意偏離原設計的說明見文末「落地現況」節。下方規格保留作決策紀錄。

#### 1. 設計規格
- **支援三段式枚舉 (`pause_level`)**：
  - `strict`（預設）：在**所有**階段關卡（Stage Gate）與 Task 完成時皆強制暫停 (`awaiting_confirmation=true`)。
  - `balanced`（建議）：僅在**主要架構關卡**（`0b` 規格確認, `2` 實作完成, `4` PR 準備發佈）暫停；中間過渡階段（`0a`, `1`, `3`）與 STAGE 2 內部的 Task 迴圈自動推進 (`awaiting_confirmation=false`)。
  - `autonomous`（極速/自動）：除非發生 Error 或顯式標記，否則所有階段與 Task 皆自動推進，不暫停等待。
- **白名單與防錯校驗**：
  - `apply_sets()` 擴充 key 白名單，包含 `pause_level`。
  - 嚴格校驗傳入值是否為 `strict|balanced|autonomous` 之一，非法值立即 `die` 中止，避免寫入無效狀態。
  - `stage-done` 與 `task-done` 當 `pause_level` 缺失或解析異常時，自動退回安全預設值 `strict`。

#### 2. 可執行 Bash 實作區塊（`wf-state.sh` 升級程式碼）

```bash
# 1. 擴充 apply_sets() key 白名單與嚴格 enum 校驗
apply_sets() {
  local json="$1"; shift
  local kv k v
  for kv in "$@"; do
    if [[ "$kv" != *=* ]]; then
      die "參數格式錯誤：'$kv'。必須為 k=v 格式"
    fi
    k="${kv%%=*}"; v="${kv#*=}"
    case "$k" in
      spec|plan|branch|issue|pr|total_tasks|interrupted_by|pause_level)
        if [ "$k" = "pause_level" ]; then
          case "$v" in
            strict|balanced|autonomous) ;;
            *) die "不可設定無效的 pause_level 值：'${v}'（允許值：strict, balanced, autonomous）" ;;
          esac
        fi
        ;;
      *) die "不可透過 set 修改欄位：${k}（stage 用 advance、確認用 confirm）" ;;
    esac
    json="$(echo "$json" | jq --arg k "$k" --argjson v "$(jq_val "$v")" '.[$k] = $v')"
  done
  echo "$json"
}

# 2. stage-done 動態暫停邏輯
stage-done)
  f="$(resolve "$1")"; stage="$2"
  validate "$f"
  mode="$(jq -r '.mode' "$f")"; cur="$(jq -r '.stage' "$f")"
  if [ "$mode" = "sequence" ] && [ "$stage" != "$cur" ]; then
    die "sequence 模式 stage-done 參數須等於目前 stage（目前：${cur}），改 stage 請用 advance"
  fi
  pause_level="$(jq -r '.pause_level // "strict"' "$f")"
  case "$pause_level" in
    strict) awaiting=true ;;
    balanced)
      case "$stage" in
        0b|2|4) awaiting=true ;;
        *) awaiting=false ;;
      esac
      ;;
    autonomous) awaiting=false ;;
    *) awaiting=true ;; # 無效字串之安全備援
  esac
  jq --arg s "$stage" --argjson a "$awaiting" '.stage = $s | .awaiting_confirmation = $a' "$f" | atomic_write "$f"
  if [ "$awaiting" = "true" ]; then
    echo "stage $stage 完成 → 等待使用者確認（confirm 或 advance --confirmed 才能繼續）"
  else
    echo "stage $stage 完成 (pause_level: $pause_level) → 自動推進"
  fi
  ;;

# 3. task-done 動態暫停邏輯
task-done)
  f="$(resolve "$1")"; n="$2"
  validate "$f"
  mode="$(jq -r '.mode' "$f")"; cur="$(jq -r '.stage' "$f")"
  if [ "$mode" = "sequence" ] && [ "$cur" != "2" ]; then
    die "sequence 模式 task-done 僅能在 STAGE 2 執行（目前 stage：${cur}）"
  fi
  pause_level="$(jq -r '.pause_level // "strict"' "$f")"
  case "$pause_level" in
    strict) awaiting=true ;;
    balanced|autonomous) awaiting=false ;;
    *) awaiting=true ;; # 安全備援
  esac
  jq --argjson n "$n" --argjson a "$awaiting" \
    '.completed_tasks = ((.completed_tasks + [$n]) | unique) | .awaiting_confirmation = $a' \
    "$f" | atomic_write "$f"
  if [ "$awaiting" = "true" ]; then
    echo "任務 $n 完成 → 等待使用者確認"
  else
    echo "任務 $n 完成 (pause_level: $pause_level) → 自動繼續下個任務"
  fi
  ;;
```

---

### 提案 2：安全 Worktree 與 Review Tag 導向 Git 回滾引擎 (`cmd_rollback.sh`)

#### 1. 設計規格
- **支援多元 Target 型態**：
  - `task` [選填 `$3` task_num]：回滾至當前/失敗任務前之快照點。當未指定 `$3` 時，正確算出 `target_task = completed_count + 1`；若特定 task 標籤不存在，降級尋找 `completed_count` 標籤。
  - `review`：處理審查不通過回滾，尋找 `wf-checkpoint-${slug_branch}-review` 或降級尋找 `wf-checkpoint-${slug_branch}-stage-3`。
- **分支 Slug 規格化**：強制執行 `slug_branch=$(echo "$branch" | tr '/' '-')`，消滅分支名稱中斜線導致的 Tag 比對失效。
- **Metadata 目錄強效防護**：執行 fallback `git clean` 時，強制加上 `-e ".agents" -e ".agents/*"` 排除過濾，絕不傷害元資料。

#### 2. 可執行 Bash 腳本實作 (`cmd_rollback.sh`)

```bash
#!/usr/bin/env bash
# cmd_rollback.sh — 安全自動化 Git 回滾引擎

cmd_rollback() {
    local file="$1" target_type="${2:-task}" target_num="${3:-}"
    local branch slug_branch tag_name completed_count task_num
    
    if [ ! -f "$file" ]; then
        echo "Error: 狀態檔案 '$file' 不存在。" >&2
        return 1
    fi
    
    branch=$(jq -r '.branch // ""' "$file")
    if [ -z "$branch" ] || [ "$branch" = "null" ]; then
        echo "Error: 狀態檔案 '$file' 中未指定有效分支名稱。" >&2
        return 1
    fi
    
    # 規格化分支名稱斜線為橫槓 (例如: feature/login -> feature-login)
    slug_branch=$(echo "$branch" | tr '/' '-')
    
    if [ "$target_type" = "task" ]; then
        completed_count=$(jq -r '.completed_tasks | length // 0' "$file")
        # 未指定 target_num 時，正在執行的失敗任務索引為 completed_count + 1
        task_num="${target_num:-$((completed_count + 1))}"
        tag_name="wf-checkpoint-${slug_branch}-task-${task_num}"
        
        # Fallback 檢查：若該 Task Snapshot 不存在，退回上個已完成任務之快照 Tag
        if ! git rev-parse --verify "$tag_name" >/dev/null 2>&1; then
            tag_name="wf-checkpoint-${slug_branch}-task-${completed_count}"
        fi
        
    elif [ "$target_type" = "review" ]; then
        tag_name="wf-checkpoint-${slug_branch}-review"
        if ! git rev-parse --verify "$tag_name" >/dev/null 2>&1; then
            tag_name="wf-checkpoint-${slug_branch}-stage-3"
        fi
    else
        echo "Error: 未知的回滾 target_type '$target_type'（允許值：'task' 或 'review'）。" >&2
        return 1
    fi
    
    if git rev-parse --verify "$tag_name" >/dev/null 2>&1; then
        git reset --hard "$tag_name"
        echo "已成功自動回滾至快照點: $tag_name"
    else
        echo "未找到快照 Tag ($tag_name)，執行安全重設與受保護清理..."
        git checkout -- .
        # 保護 .agents 元資料目錄不被 git clean 清除
        git clean -fd -e ".agents" -e ".agents/*"
    fi
}

cmd_rollback "$1" "$2" "$3"
```

---

### 提案 3：動態 Observation 截斷與資源清理引擎 (`wf-truncate.sh`)

#### 1. 設計規格
- **動態 Head/Tail 算術**：
  - `HEAD_LINES = (MAX_LINES - 1) / 2`
  - `TAIL_LINES = MAX_LINES - 1 - HEAD_LINES`
  - `OMITTED_LINES = TOTAL_LINES - HEAD_LINES - TAIL_LINES`
  - 保證在任何 `MAX_LINES >= 1` 的情況下，輸出總行數精準等於 `MAX_LINES`，絕不產生負數省略行數或行數重複重疊。
- **POSIX Signal Trap 資源清理**：掛載 `trap 'rm -f "$TMP_OUT"' EXIT INT TERM`，保證無論正常結束、中斷或被 Kill，暫存檔必定自動清理。
- **標準流隔離**：僅截斷 Stdout 串流；Stderr 保持獨立輸出，維護 JSON 結構化解析品質。

#### 2. 可執行 Bash 腳本實作 (`wf-truncate.sh`)

```bash
#!/usr/bin/env bash
# wf-truncate.sh — 動態 Observation 觀察輸出截斷引擎

MAX_LINES=${MAX_LINES:-100}
if ! [[ "$MAX_LINES" =~ ^[0-9]+$ ]] || [ "$MAX_LINES" -lt 3 ]; then
    MAX_LINES=3
fi
TMP_OUT=$(mktemp)

# POSIX Trap 處理器：保證退出或接收訊號時必刪暫存檔
trap 'rm -f "$TMP_OUT"' EXIT INT TERM

# 執行內層指令並補獲 stdout
"$@" > "$TMP_OUT"
EXIT_CODE=$?

TOTAL_LINES=$(wc -l < "$TMP_OUT")
if [ "$TOTAL_LINES" -gt "$MAX_LINES" ]; then
    # 動態計算 Head 與 Tail 預算，嚴格遵守 MAX_LINES 上限
    HEAD_LINES=$(( (MAX_LINES - 1) / 2 ))
    TAIL_LINES=$(( MAX_LINES - 1 - HEAD_LINES ))
    OMITTED_LINES=$(( TOTAL_LINES - HEAD_LINES - TAIL_LINES ))
    
    head -n "$HEAD_LINES" "$TMP_OUT"
    echo -e "\n... [ Observation Collapsed: ${OMITTED_LINES} lines omitted by wf-truncate ] ...\n"
    tail -n "$TAIL_LINES" "$TMP_OUT"
else
    cat "$TMP_OUT"
fi

exit $EXIT_CODE
```

---

### 提案 4：退出碼保留之跨引擎執行層 (`wf-exec.sh`) — ❌ 不採用（2026-08-10 前提已變）

> **🔍 2026-08-10 校正**：本提案的前提是「委派走 `agy -p`，需要一層 bash 轉接保退出碼」。
> 2026-08-10 起委派改走 **MCP 工具呼叫**，**不再經過 bash 子進程**——
> 沒有 `$?` 可保留，`wf-exec.sh` 這個形狀已無對應物。
>
> 但**它要解決的問題沒有消失，只是換了形式**：MCP 回傳純文字，同樣沒有 exit code，
> 子進程宣稱「測試通過 / 已 commit」一樣不可採信。
> **對策不是寫轉接層，而是驗收紀律**——已寫進 `implementer.md` 的
> 「回報不等於事實」與 SKILL.md 委派紀律第 3 條：主對話親自跑
> `git log` / `git status` / 測試確認，不採信回報文字。
>
> 下方原規格保留作決策紀錄，**不列入待辦**。

#### 1. 設計規格
- **退出碼精準傳播**：捕獲 `agy` 或 Native 子指令執行後之回傳碼 `RC=$?`，並立即執行 `exit $RC`，杜絕任何測試/編譯失敗被遮蔽為成功 (Exit 0) 的漏洞。
- **主動式 Native Fallback 執行**：當環境未安裝 `agy` CLI 時，不再僅印出提示文字，而是透過 `bash -c "$PROMPT"` 主動執行可執行的 Shell 命令或測試指令，並如實回傳其退出碼。

#### 2. 可執行 Bash 腳本實作 (`wf-exec.sh`)

```bash
#!/usr/bin/env bash
# wf-exec.sh — 退出碼保留之跨引擎執行與 Fallback 轉接層

PROMPT="$1"
MODEL_TIER="${2:-standard}"

if [ -z "$PROMPT" ]; then
    echo "Usage: wf-exec.sh <prompt_or_cmd> [model_tier]" >&2
    exit 1
fi

if command -v agy >/dev/null 2>&1; then
    # 透過 agy CLI 委派執行命令
    printf '%s' "$PROMPT" | agy -p --print-timeout 2>/dev/null
    RC=$?
    # 必須精準返回 agy 執行之退出碼，保留錯誤狀態
    exit $RC
fi

# 當環境欠缺 agy CLI 時之 Fallback 備援路徑
echo "⚠️ agy CLI 未安裝，切換至 Native Subagent Fallback..." >&2
echo "[WF-EXEC FALLBACK] 透過 Native Runner 執行任務:"
echo "$PROMPT"

# 若 PROMPT 為可執行指令或腳本，直接以 bash -c 執行並傳播退出碼
if command -v "${PROMPT%% *}" >/dev/null 2>&1 || [ -x "$PROMPT" ]; then
    bash -c "$PROMPT"
    exit $?
else
    echo "Error: Prompt 既非可執行命令，亦無法由 agy CLI 解析。" >&2
    exit 127
fi
```

---

## 4. 實作藍圖、遷移策略與全方位驗證計畫

為確保上述架構升級順利落地且不破壞現有工程（Never break userspace），我們制定了 3 階段實作藍圖與 4 層驗證協定。

### 4.1 3 階段實作藍圖 (Implementation Roadmap)

```
[Phase 1: 基礎腳本實體升級]
  ├── 寫入 optimization_proposals.md 至工具集
  ├── 更新 wf-state.sh (包含 pause_level 白名單與 stage-done/task-done)
  └── 部署 cmd_rollback.sh, wf-truncate.sh, wf-exec.sh 獨立腳本
        │
        ▼
[Phase 2: SKILL.md 與對話狀態轉移綁定]
  ├── 升級 SKILL.md 之 advance / continue 指令範例
  ├── 在 STAGE 2 自動化循環中整合 wf-truncate.sh 與 wf-exec.sh
  └── 部署跨 Worktree 全域狀態掃描邏輯
        │
        ▼
[Phase 3: 多 Agent 協調與閉環驗證]
  ├── 進行跨 Session 復原與終端壓力測試
  ├── 執行 Challenger 實證測試套件 (empirical_stress_tests.py)
  └── 完成最終 Forensic Auditor 獨立稽核
```

1. **Phase 1 — 基礎腳本升級 (Foundation Layer)**：
   - 在 `.agents/skills/gen-dev-workflow/scripts/` 中部署與替換 `wf-state.sh`、`cmd_rollback.sh`、`wf-truncate.sh` 與 `wf-exec.sh`。
   - 確保所有 `.sh` 檔案具備可執行權限（`chmod +x`）。
2. **Phase 2 — Skill 與對話綁定 (Workflow Skill Integration)**：
   - 更新 `SKILL.md` 中關於 `init` 與 `set` 的說明，新增 `pause_level=balanced` 為預設建議值。
   - 將 `continue` 搜尋邏輯升級為強效 Worktree 掃描。
3. **Phase 3 — 多 Agent 閉環驗證與營運 (Validation & Operations)**：
   - 運行自動化壓力測試，確保在高併發、高打斷、極端字串與異常命令下系統依然保持韌性。

---

### 4.2 4 層驗證協定 (4-Tier Verification Protocol)

為達到最高品質標準，必須通過以下 4 層驗證：

```
+-------------------------------------------------------------------+
| Tier 1: Bash 單元與邊界測試 (Unit & Boundary Validation)            |
|   - 驗證 apply_sets() pause_level 白名單阻擋與合法設定               |
|   - 驗證 jq_val 負數解析與 shift 2 參數欠缺保護                       |
+-------------------------------------------------------------------+
                                │
                                ▼
+-------------------------------------------------------------------+
| Tier 2: Worktree 隔離與 Rollback 安全驗證 (Worktree & Rollback)     |
|   - 驗證 cmd_rollback feature/login 含斜線分支 slug 轉換             |
|   - 驗證 target_type="review" 及 target_num=completed_count+1       |
|   - 檢查 git clean 執行後 .agents/ 目錄完好無損                      |
+-------------------------------------------------------------------+
                                │
                                ▼
+-------------------------------------------------------------------+
| Tier 3: Truncation 動態算術驗證 (Observation Truncation Math)     |
|   - 驗證 MAX_LINES=50 於 60 行輸入時產出精準 50 行，無負數 omitted 行  |
|   - 觸發 SIGINT/SIGTERM 確認 /tmp 暫存檔自動刪除無殘留                |
+-------------------------------------------------------------------+
                                │
                                ▼
+-------------------------------------------------------------------+
| Tier 4: Exit Code 保留與 Fallback 驗證 (Exit Code Propagation)    |
|   - 故意執行失敗指令 (exit 1)，確認 wf-exec.sh 精準回傳退出碼 1       |
|   - 驗證 agy 缺失時 Native Fallback 正確轉接執行                     |
+-------------------------------------------------------------------+
```

#### 具體驗證指令與預期結果：

1. **Tier 1 (Bash 腳本邊界驗證)**：
   ```bash
   # 測試非法 pause_level 是否被阻擋
   ./wf-state.sh set config.json pause_level=invalid_value
   # 預期：輸出 "不可設定無效的 pause_level 值..." 且 exit code = 1
   ```

2. **Tier 2 (Rollback 安全與 Tag Slug 驗證)**：
   ```bash
   # 測試含斜線分支回滾與 .agents 防護
   ./cmd_rollback.sh config.json task
   # 預期：成功識別 feature-login 快照點，或執行 git clean -fd -e ".agents" -e ".agents/*"
   ```

3. **Tier 3 (Truncation 算術與 Trap 驗證)**：
   ```bash
   # 測試 MAX_LINES=50 輸入 60 行
   seq 1 60 | MAX_LINES=50 ./wf-truncate.sh cat
   # 預期：總輸出列印精準 50 行，包含折疊提示 "... [ Observation Collapsed: 11 lines omitted by wf-truncate ] ..."
   ```

4. **Tier 4 (Exit Code 傳播驗證)**：
   ```bash
   # 測試錯誤碼傳播
   ./wf-exec.sh "false"
   echo $?
   # 預期：輸出 1 (絕對不可為 0)
   ```

---

### 4.3 向後相容性與無痛遷移策略 (Backward Compatibility)

1. **零破壞保證 (Never Break Userspace)**：
   - 舊有狀態 JSON 若未包含 `pause_level` 欄位，`wf-state.sh` 透過 `jq -r '.pause_level // "strict"'` 安全退回至舊有 `strict` 行為，現有腳本完全無需修改即可運作。
2. **漸進式升級 (Progressive Adoption)**：
   - 新建立的 workflow 可在 `init` 或 `STAGE 0b` 完成後執行 `wf-state.sh set config.json pause_level=balanced`，即刻享受低打斷的流暢開發體驗。

---

## 5. 借鏡 teamwork-preview 的架構改善提案 (2026-07-31 補記)

> 此章節基於對 teamwork-preview 的逆向工程分析（詳見 [`docs/architecture/2026-07-31-antigravity-teamwork-architecture.md`](../architecture/2026-07-31-antigravity-teamwork-architecture.md)，2026-07-31 搬遷更名；原 `docs/brainstorm/2026-07-31-teamwork-as-skill-architecture.md` 已不存在），
> 從其多智能體協作引擎中萃取出可直接移植至 `gen-dev-workflow` 的 5 項具體改善方向。
> 每一項皆遵循「Never break userspace」原則，確保既有流程零破壞。
>
> **📌 2026-12-20 上游對位註記（`teamwork-preview`）**：`teamwork-preview` 為 Antigravity runtime 內建閉源多智能體編排功能（**無公開 GitHub repository URL**，亦無公開獨立版號）；本機 `/Users/yomiry/.local/bin/agy --version` 已由 `2026-08-10` 所記 `v1.1.11` 升至 **`1.6.1`**，且執行環境已內建專職 subagents（`teamwork_spec_miner`、`teamwork_spec_reviewer`、`teamwork_implementer`、`teamwork_test_writer`、`teamwork_reviewer`、`teamwork_challenger`）。由本節萃取之 5 項架構改善（§5.1–§5.5）均已於 `2026-08-06` 落地／覆蓋。

### 5.1 STAGE 0a 平行化勘查 (Parallel Context Survey) — ✅ 已完成（2026-08-06 實查確認）

> **🔍 實查校正 (2026-08-06)**：本節此前列為待實施，**實際已落地**，但**載體與原提案不同**——
> 不是「主 Agent 逐個 `invoke_subagent`」，而是走 **Claude `Workflow` 工具的 `parallel()` fan-out**。
> 證據：`.claude/skills/gen-dev-workflow/SKILL.md:722-725` 已有雙線平行 `agent()` 呼叫
> （`收集專案 context：讀 README / pubspec / 近期 git log` + `調查與「<需求>」相似的既有實作`），
> 皆以 `agentType: 'Explore'`（唯讀搜尋）搭配 `model: 'sonnet'` / `effort: 'high'` 執行。
> 另 SKILL.md:21 明列此為 Workflow 三個適用點之一。
>
> **與原提案的三處差異**（皆為刻意調整，非未完成）：
> 1. **2 線而非 3 線**——原提案的 Explorer 1（讀 GitHub Issue）在實際流程中不屬 STAGE 0a
>    的平行範圍（issue 建立在 STAGE 1），故收斂為「專案 context」+「相似實作調查」兩線。
> 2. **不寫 `.agent-output/context/<issue-id>/survey-<n>.md`**——改由 Workflow 的 `schema`
>    直接回傳結構化結果給主指揮聚合，省掉中間檔案的讀寫往返。
> 3. **Model 用 `sonnet` 而非 `flash`**——Claude 側無 `flash` 別名，對應等級見 SKILL.md 的
>    「推論等級表」（唯讀勘查歸「輕量」級）。

**現況痛點**（以下為 2026-07-31 提案當時的分析，保留作決策紀錄）：
STAGE 0a（Issue 分析與 Context 收集）目前由單一 Agent 序列執行：讀 Issue → 搜程式碼 → 查文檔 → 檢查測試覆蓋。這些步驟彼此無相依，卻被迫排隊等待，浪費時間。

**teamwork-preview 怎麼做**：
Step 0 同時派發 3 個 Explorer（框架研究 / 本地程式碼 / 文檔歷史），各自獨立平行探索，完成後寫入獨立報告檔，Orchestrator 收齊後才進入下一階段。

**gen-dev-workflow 可借鏡的做法**：
```
STAGE 0a (改良後):
  主 Agent 同時 invoke 2~3 個 research subagent：
  ├── Explorer 1: 讀 GitHub Issue 詳情 + 關聯 Issue
  ├── Explorer 2: 搜尋 codebase 中相關程式碼路徑 (codebase-memory-mcp)
  └── Explorer 3: 檢查既有 docs/specs/test 覆蓋
  
  各 Explorer 寫入 .agent-output/context/<issue-id>/survey-<n>.md
  主 Agent 收齊後彙整為統一的 context 文件
```

**好處**：STAGE 0a 耗時從 `T1 + T2 + T3` 降為 `max(T1, T2, T3)`。且各 Explorer 使用 `flash` Model，成本極低。

**向後相容**：純粹是 SKILL.md 層面的流程改良，不動 `wf-state.sh` 狀態機。現有的 `context-collector` Skill 可作為 Explorer 的任務模板。

---

### 5.2 STAGE 2 Fresh Subagent Per Task (每任務全新子智能體) — ✅ 已完成（2026-08-06 實查確認）

> **🔍 實查校正 (2026-08-06)**：本節此前列為待實施，**實際已落地**，且比原提案更進一步——
> 原提案是「逐 task 序列 spawn 全新 Worker」，實作走 **Workflow 的 `pipeline()` 並行**：
> 同一批內寫入路徑不重疊的任務同時派發，每個任務一個全新 subagent。
> 證據：`SKILL.md:739` 的
> `task => agent(task.prompt, {label: task.id, model: task.model, effort: task.effort, isolation: 'worktree', schema: TASK_SCHEMA})`
> ——`isolation: 'worktree'` 即「每任務獨立工作區、零歷史包袱」的 Fresh Worker 語意，
> 且比原提案多解決了「並行任務互相踩檔案」的問題。
>
> **與原提案的差異**：
> 1. **未新增 `execution_mode` 欄位**——原提案設想以 `inline` | `subagent` 切換新舊行為，
>    實作直接讓 Workflow 成為 STAGE 2 的可選加速層（SKILL.md:21 的「可選加速層」定位），
>    不需要在 `wf-state.sh` 增欄位。**這也是為什麼 `wf-state.sh` 的 key 白名單裡查無此欄位——
>    是設計決定，不是漏做。**
> 2. **驗收與實作 model 分離**——SKILL.md:631-637 額外規定驗收固定走 `verifier` agent
>    （`effort: 'xhigh'`），不讓同源 model 自審。這是原提案沒有的加碼。

**現況痛點**（以下為 2026-07-31 提案當時的分析，保留作決策紀錄）：
STAGE 2 在同一個 Session 中依序執行所有任務。到了 Task 5 或 Task 6 時，Context Window 已經被前面 4 個任務的實作細節（diff、測試輸出、commit message）塞滿，導致 Agent 注意力分散、品質下降、甚至觸發 Token Budget Gate 強制中斷。

**teamwork-preview 怎麼做**：
每個 Milestone 的 Worker 都是全新 spawn 的 subagent，零歷史包袱。Worker 只接收：Milestone 規格 + 相關檔案路徑 + 勘查摘要。完成後寫入交付物、commit、回報。

**gen-dev-workflow 可借鏡的做法**：
```
STAGE 2 (改良後):
  for each task in plan.tasks:
    1. 主 Agent 從 plan 提取 task 規格（含精確檔案路徑與測試指令）
    2. invoke_subagent(TypeName="self", Model=依複雜度選擇)
       Prompt 包含：
       - task 規格全文
       - 相關的 spec/plan 摘要（非全文）
       - 必須遵守的 TDD 步驟與 commit 規範
    3. Worker 完成 → commit → send_message 回報
    4. 主 Agent 驗證 commit 存在 → wf-state.sh task-done
    5. 下一個 task（全新 Worker，乾淨 Context）
```

**好處**：
- 每個 Task 的 Worker 享有完整的 Context Window 預算（~200k tokens），不受前序任務污染。
- 主 Agent 的 Context 極度輕量（只追蹤進度 + 檔案路徑），大幅降低觸發 Token Budget Gate 的機率。
- 自然支援 `pause_level=autonomous`，因為主 Agent 不需要「展示變更」給使用者看。

**與現有模式的關係**：這正是 `subagent-driven-development` Skill 已經在做的事。改善方向是讓 `gen-dev-workflow` 的 STAGE 2 正式整合 SDD 模式，而非兩套系統各自運作。

**向後相容**：在 `wf-state.sh` JSON 中新增 `execution_mode` 欄位（`inline` | `subagent`），預設 `inline` 保持舊行為。使用者可透過 `wf-state.sh set config.json execution_mode=subagent` 啟用新模式。

---

### 5.3 STAGE 3 對抗式 Challenger 驗證 (Adversarial Challenge Gate) — ✅ 已完成（2026-08-06 實查確認）

> **🔍 實查校正 (2026-08-06)**：本節此前列為待實施，**實際已落地**，形式為
> 「STAGE 3 多 angle 對抗式審查」（`SKILL.md:747-749`，Workflow 三個適用點之三）。
> 對抗立場已寫進 agent 定義：`.claude/agents/verifier.md:11` —— 「立場是對抗式的——
> 預設實作有問題，盡力證明它錯」。
>
> **與原提案的兩處差異**（皆為刻意調整）：
> 1. **多 lens 平行，而非單一 Challenger 串接**——原提案是 Reviewer PASS 後再跑一個
>    Challenger；實作改為多個 verifier **各帶不同 lens**（correctness / security /
>    回歸風險 / 測試覆蓋 / 過度工程）平行找 bug。理由：對抗式驗證的價值在**視角多樣性**，
>    N 個相同提示的 Challenger 抓到的是同一類問題。
> 2. **verifier 是助手，reviewer 仍是最終判斷者**——不設 `CHALLENGE_PASS` / `CHALLENGE_FAIL`
>    這種獨立閘門，verifier 的 verdict 是輸入，reviewer 收斂後親自寫審查報告
>    （SKILL.md:644 明訂「審查報告 reviewer 親自判斷，不可委派」）。故
>    **`challenge_enabled` 旗標未實作也不需實作**——它是 Workflow 的可選加速層，
>    由主指揮視情況決定是否啟用，不是 state 檔的持久欄位。

**現況痛點**（以下為 2026-07-31 提案當時的分析，保留作決策紀錄）：
STAGE 3 目前只有單一 Reviewer 進行程式碼審查。Reviewer 的心態是「檢查程式碼是否符合規格」，但這無法發現：
- 規格本身沒考慮到的邊界情況
- 實作正確但架構方向有隱患的設計
- 看起來正常但在特定輸入下會爆炸的邏輯

**teamwork-preview 怎麼做**：
在 Reviewer 之後，額外派發 Challenger（對抗者）。Challenger 的角色定義完全不同：
- Reviewer 問：「這符合規格嗎？」→ 合規性檢查
- Challenger 問：「我怎樣才能讓這段程式碼失敗？」→ 破壞性測試思維

**gen-dev-workflow 可借鏡的做法**：
```
STAGE 3 (改良後):
  Step 1: Reviewer (現有流程，不變)
    → 檢查規格符合度、程式碼品質、測試覆蓋
    → PASS / FAIL
  
  Step 2: Challenger (新增，僅在 Reviewer PASS 後觸發)
    → invoke_subagent(TypeName="research", Model="flash")
    → Prompt: "你是一位對抗式測試專家。以下是剛通過審查的程式碼變更。
       你的唯一任務是找出它的致命缺陷：邊界錯誤、競態條件、
       未處理的例外、效能陷阱、或規格遺漏的場景。
       如果找不到致命缺陷，回覆 CHALLENGE_PASS。"
    → CHALLENGE_PASS → 進入 STAGE 4
    → CHALLENGE_FAIL → 回到 STAGE 2 修正（已有 3→2 轉移路徑）
```

**好處**：用極低成本（一個 `flash` subagent）增加一層獨立的破壞性思維驗證，顯著降低 PR 被退回的機率。

**向後相容**：在 `wf-state.sh` 狀態機中，STAGE 3 的內部子狀態由 SKILL.md 控制，不需修改轉移表。Challenger 是 STAGE 3 內部的選填步驟，可透過 `challenge_enabled=true|false` 控制。

---

### 5.4 動態 Model 分級 (Dynamic Model Tiering) — ✅ 已完成（2026-08-06 實查確認）

> **🔍 實查校正 (2026-08-06)**：本節此前列為待實施，**實際已落地**且比原提案完整——
> `SKILL.md:584-601` 已有正式的**推論等級表**，`SKILL.md:614` 有各 stage 的等級對照，
> `SKILL.md:619-637` 有 STAGE 2 implementer 內部的逐任務分級與「驗收 model 與實作 model 分離」規則。
>
> **與原提案的三處差異**：
> 1. **等級名而非 model 名**——文件只寫「最強推論 / 標準 / 輕量 / 快便宜」四個**角色等級**，
>    實際 model 別名綁在各 `.claude/agents/*.md` 的 frontmatter。這是刻意的：
>    **換代時只動 agent 檔一行**，不必回頭改流程文件（SKILL.md:584 明述此為降低維護成本的核心）。
>    原提案的 `flash` / `inherit` / `pro` 是 teamwork-preview 的 model 名，Claude 側不適用。
> 2. **effort 與 model 拆成兩個維度**——原提案只有 model 一維；實作額外把 `effort`
>    （`xhigh` / `max` / `high`）從 frontmatter 移出、改為派發時顯式帶入，
>    形成 model × effort 的二維分級。
> 3. **未使用 `model_hint` 欄位名**——plan 文件標的是「複雜度等級」，由 STAGE 2 對照
>    推論等級表換算，語意等價。
>
> ⚠️ **已知風險（SKILL.md:603 記載，未完全排除）**：`effort: 'xhigh'` 在 thinking 未開啟時，
> 於 Opus 4.8 上曾實際遇到 `400 output_config.effort 'xhigh' is not supported`。
>
> **📌 2026-12-20 實況對位（B5 後續演進，`HEAD=cc5e7e0`）**：上文第 2 點「將 `effort` 從 frontmatter 移出、改為派發時顯式帶入」為 `2026-08-06` 歷史實況。自 B5（2026-10-01，Issue #185 / PR #189）後，`effort:` 已重新寫回 8 個 active `.claude/agents/*.md` frontmatter，`command-cheatsheet.md` 與 `execution-modes.md:25` 的 `Task(...)` 已不再帶 `effort` 參數（改由 agent frontmatter 統一承載）；另 `SKILL.md` 已於 PR #141 拆分為主檔（現 301 行）+ 8 份 `references/`（推論等級表位於 `references/delegation-and-parallel.md`）。

**現況痛點**（以下為 2026-07-31 提案當時的分析，保留作決策紀錄）：
`gen-dev-workflow` 在所有階段、所有任務都使用相同的 Model。但實際上：
- 建立 boilerplate 檔案、跑格式化、簡單重命名 → 殺雞用牛刀
- 跨檔案架構整合、複雜邏輯實作 → 需要最強推理能力
- 程式碼審查 → 中等推理即可

**teamwork-preview 怎麼做**：
根據任務類型動態選擇 Model：Explorer 用 `flash`、Worker 依複雜度選 `flash` / `inherit` / `pro`、Reviewer 用 `flash`。

**gen-dev-workflow 可借鏡的做法**：

在 Plan 文件的每個 Task 中加入 `model_hint` 標註：

```markdown
## Task 3: 建立 WidgetInspectorOverlay UI 元件
- model_hint: pro  # 跨檔案整合，需要架構判斷
- files: lib/src/overlay.dart, lib/src/inspector_panel.dart
- ...

## Task 4: 新增 l10n 翻譯 key
- model_hint: flash  # 機械性插入，無需推理
- files: lib/l10n/app_en.arb, lib/l10n/app_zh.arb
- ...
```

STAGE 2 的主 Agent 讀取 `model_hint` 後，在 `invoke_subagent` 時傳入對應的 `Model` 參數。

| model_hint | 對應 Model | 適用場景 |
|:-----------|:-----------|:---------|
| `flash` | `flash` | 新增翻譯 key、建立空檔案、簡單 copy-paste 式任務 |
| `standard` | `inherit` | 一般功能實作、單檔修改、測試撰寫 |
| `pro` | `pro` | 跨檔案架構決策、複雜演算法、效能優化 |

**好處**：在不犧牲品質的前提下，預估可節省 40~60% 的 Token 成本（大多數 Plan 中有 30~50% 的任務是機械性操作）。

**向後相容**：`model_hint` 是 Plan 文件的選填欄位。未標註時預設 `standard`，完全不影響現有 Plan 格式。

---

### 5.5 結構化跨 Session Handoff 文件 (Structured Handoff Protocol) — ✅ 需求已覆蓋 · ❌ 不採用 `HANDOFF.md` 形式（2026-08-06 實查確認）

> **🔍 實查校正 (2026-08-06)**：全專案**查無 `HANDOFF.md`**，但本節要解決的問題
> **已由另一套機制覆蓋**：`SKILL.md:545-575` 的「context 超標切 session 閉環」。
> 該機制以 **per-branch state 檔 + `interrupted_by=context_budget` + 帶交接筆記的 WIP commit**
> 達成同一目的，且續接時自動辨識、不問使用者「繼續還是開新流程」。
>
> **為何不另建 `HANDOFF.md`（品味判斷）**：原提案的四個區塊，三個在既有 state 檔裡**已經有了**——
>
> | HANDOFF.md 區塊 | 既有覆蓋處 |
> |:---|:---|
> | 狀態快照（stage / mode / completed_tasks） | state JSON 的同名欄位，`wf-state.sh get` 直接讀 |
> | 已完成工作摘要（task → commit） | `completed_tasks` + git log |
> | 檔案路徑索引（state / worktree / spec / plan） | state JSON 的 `spec` / `plan` / `branch` 欄位 |
> | **關鍵決策記錄** | **WIP commit message 的交接筆記**（SKILL.md:561：「做到哪、下一步打算做什麼、為什麼選這個作法」） |
>
> 另開一份 `HANDOFF.md` 等於把同一份狀態寫成兩份，兩份必然漂移——
> 而漂移的交接文件比沒有交接文件更危險（新 session 會信任它）。
> 唯一原本沒有的「關鍵決策記錄」已收進 WIP commit message，
> 理由是**決策與產生它的那次 commit 綁在一起才不會失聯**，比獨立檔案更不容易腐爛。
>
> **結論**：本節**不列入待辦**。若未來 state JSON 的欄位確實不夠用，正確做法是**擴充 state schema**
> （單一事實來源），而非新增第二份文件。

**現況痛點**（以下為 2026-07-31 提案當時的分析，保留作決策紀錄；`2026-12-20` 註：Token Budget Gate 現已改為 `references/token-budget-gate.md` 46L `<40% / 40–60% / >60%` 區間制）：
當 Token Budget Gate 觸發（>150k）時，`gen-dev-workflow` 會執行 WIP commit 並「交接給新 Session」。但交接內容是 ad-hoc 的——新 Session 的 Agent 需要從 `wf-state.sh get` 的 JSON、git log、和散落的 spec/plan 檔案中自行拼湊出「目前進度到哪了」。這個拼湊過程本身就消耗大量 Context，且容易遺漏關鍵決策記錄。

**teamwork-preview 怎麼做**：
Orchestrator 維護一份持續更新的 `progress.md`，記錄：已完成的 Milestone、當前進行中的任務、關鍵決策與原因、下一步行動。Self-succession 時，新 Orchestrator 只需讀這一份文件就能完整接手。

**gen-dev-workflow 可借鏡的做法**：

在 Token Budget Gate 觸發時，強制產出一份結構化的 `HANDOFF.md`：

```markdown
# Workflow Handoff — <branch-name>

## 狀態快照
- Stage: 2 (Implementation)
- Mode: sequence
- Completed Tasks: [1, 2, 3] / Total: 7
- pause_level: balanced

## 已完成的工作摘要
- Task 1: 建立 data model (commit: abc1234)
- Task 2: 實作 repository layer (commit: def5678)
- Task 3: 撰寫 unit tests (commit: ghi9012)

## 關鍵決策記錄
- 選用 freezed 而非手寫 fromJson，因為 model 有 10+ 個欄位
- API endpoint 改用 v2 路徑，因為 v1 缺少 pagination 支援

## 下一步行動
- 接續 Task 4: 實作 BLoC state management
- Plan 路徑: docs/plans/2026-07-31-xxx.md
- Spec 路徑: docs/issues/specs/xxx.md

## 檔案路徑索引
- State JSON: .claude/workflow-state/<branch>.json
- Worktree: /path/to/worktree
```

**好處**：
- 新 Session 的 Agent 讀一份文件即可完整接手，不需要花 10k+ tokens 去搜尋、拼湊、推理「目前進度到哪了」。
- 「關鍵決策記錄」防止新 Session 的 Agent 推翻前 Session 已經做過的架構決策。
- 結構化格式讓 `continue` 指令可以自動解析，進一步降低接手成本。

**向後相容**：`HANDOFF.md` 是 SKILL.md 層面的新增指示，不動 `wf-state.sh`。舊流程中 Token Budget Gate 的 checkpoint + WIP commit 行為完全保留，`HANDOFF.md` 是額外的加值。

---

### 5.6 借鏡總結：teamwork-preview vs gen-dev-workflow 改善對照表

> **🔍 實查校正 (2026-08-06)**：本表原記錄的是 2026-07-31 的「現況 vs 建議」。
> 逐項實查 `.claude/skills/gen-dev-workflow/` 後確認 **5 項全數已處理**，
> 下表已改為「提案 → 實際落地形式」對照。原始的痛點分析保留在各節內文。

| 維度 | 2026-07-31 提案 | **實際落地形式（2026-08-06 實查）** | 狀態 |
|:-----|:---------------|:----------------------------------|:---:|
| **STAGE 0a 勘查** | 3 Explorer 平行 + 寫 survey 檔 | Workflow `parallel()` 雙線 `agent()`，`agentType: 'Explore'`，結構化 schema 直接回傳（SKILL.md:722-725） | ✅ |
| **STAGE 2 執行** | 逐 task 序列 spawn Fresh Worker | Workflow `pipeline()` 並行 + `isolation: 'worktree'` 每任務獨立工作區（SKILL.md:739） | ✅ |
| **STAGE 3 驗證** | Reviewer 後串接單一 Challenger | 多 verifier **各帶不同 lens** 平行對抗，reviewer 收斂後親自判斷（SKILL.md:747-749、verifier.md:11） | ✅ |
| **Model 選擇** | `model_hint` → flash/inherit/pro | 推論等級表（4 級），model 綁 agent frontmatter + effort 派發時帶入的**二維**分級（SKILL.md:584-637） | ✅ |
| **跨 Session 交接** | 獨立 `HANDOFF.md` | **改以 state 檔 + WIP commit 交接筆記覆蓋**，不另建文件（避免雙份狀態漂移，見 §5.5） | ✅ 需求已覆蓋 |

> **共通模式**：5 項中有 4 項的落地載體是 **Claude `Workflow` 工具**而非原提案設想的
> bash 腳本或 `invoke_subagent` 迴圈。這是提案後才出現的能力，回頭看反而更貼合需求——
> 並行、結構化回傳、worktree 隔離都是內建的，不必自己造。
> **教訓：架構提案寫的是「要解決什麼」，落地時該重新挑當下最省的載體，不必照抄提案的實作形式。**

> **刻意不借鏡的部分**（Linus 式實用主義判斷）：
> - ❌ **Sentinel 監護層**：gen-dev-workflow 的主 Agent 本身就是 Coordinator，額外加一層 Sentinel 是浪費。
> - ❌ **四重驗收閘門**：Reviewer + Challenger 兩重已足夠。再加雙倍 Reviewer + Auditor 是過度工程，邊際效益趨近零。
> - ❌ **Heartbeat Cron 自我續命**：Token Budget Gate 已經解決了 Session 存活問題，不需要另一套機制。

---

### 結論 (Summary & Next Steps)

本腦力激盪文件完成了三層次的深度分析：

1. **歷史基準修復**（2026-07-17 ~ 2026-07-21）：5 個 Bash Bug + 5 個流程漏洞已全數修復，奠定穩固地基。
2. **開源框架比對與優化提案**（2026-07-30）：借鏡 MetaGPT、AutoGen、SWE-agent、ChatDev，提出 4 項含完整 Bash 實作的架構優化（`pause_level`、`cmd_rollback.sh`、`wf-truncate.sh`、`wf-exec.sh`）。
3. **teamwork-preview 逆向工程啟示**（2026-07-31）：從實測 transcript 還原其多智能體架構，萃取出 5 項可直接移植至 `gen-dev-workflow` 的改善方向（平行勘查、Fresh Worker、對抗式 Challenger、Model 分級、結構化 Handoff）。

上述 9 項優化提案（§3 的 4 項 + §5 的 5 項）構成了 `gen-dev-workflow` 2.0 的完整架構升級藍圖。

---

### 📊 落地現況（2026-08-06 實查於 `.claude/skills/gen-dev-workflow/`）

| 提案 | 狀態 | 實查證據 |
|:-----|:---:|:---------|
| §5.1 平行勘查 | ✅ 已完成 | SKILL.md:722-725 Workflow 雙線 `agent()` |
| §5.2 Fresh Worker | ✅ 已完成 | SKILL.md:739 `pipeline()` + `isolation: 'worktree'` |
| §5.3 對抗式驗證 | ✅ 已完成 | SKILL.md:747-749、`.claude/agents/verifier.md:11` |
| §5.4 Model 分級 | ✅ 已完成 | SKILL.md:584-637 推論等級表 |
| §5.5 Handoff | ✅ 需求已覆蓋 | SKILL.md:545-575 state 檔 + WIP commit 交接（不採 `HANDOFF.md`） |
| §3 提案 1 `pause_level` | ✅ **已完成**（2026-08-06 · `9bce068`） | `wf-state.sh:141` `should_pause()` 單一判定來源；`:172` `apply_sets()` 白名單含 `pause_level` + enum 校驗；`:269`/`:286` 為 `stage-done`/`task-done` 兩個呼叫端；SKILL.md:179 暫停粒度章節、:872 選項語法 |
| **批次佇列**（非原提案，2026-08-06 新增） | ✅ **已完成**（`9bce068`） | `wf-state.sh:349-430` `batch-init`/`batch-get`/`batch-next`/`batch-done`/`batch-fail`/`batch-abort`；獨立 schema + `batch_write` 原子寫入；SKILL.md:328 批次模式章節 |
| **Gap 2.6 獨立入口狀態防護**（2026-08-14 補正） | ✅ **已完成**（2026-08-14 · 方案 A+C；2026-11-09 補齊 `done→5`/`done→6`） | `SKILL.md:146` 首步硬性化；`.claude/hooks/wf-guard-stage-check.sh` PreToolUse 攔截 responder 派發；`.agents/hooks.json` 與 `.claude/settings.local.json`（`2026-08-14` 當時掛載）`wf-state.sh:95` 補齊 `4->5` 及 `done->5`、`done->6` 轉移表（含 `.claude/hooks/tests/test_wf_state_done_reentry.sh`）。**2026-12-20 實查**：自 B3（2026-10-15，PR #203）後，所有工作流 guard hooks 已搬入進版控的 `.claude/settings.json`（78L，7 條註冊），`.claude/settings.local.json`（24L）僅餘 `cbm-reindex-on-pr.sh`；另 `.agents/hooks.json`（38L）目前僅存 `cbm-reindex-on-sync` 與 `wf-guard-stage-check` 2 條，缺 3 支護欄腳本共 4 條 handler（列為 `Drift-2` / `G5` 待修） |
| §3 提案 2 `cmd_rollback.sh` | ⬜ **未實作** | 全專案查無此檔；SKILL.md 內 `rollback` / `回滾` 零命中 |
| §3 提案 3 `wf-truncate.sh` | ⬜ **未實作** | `scripts/` 下僅有 `wf-state.sh` |
| §3 提案 4 `wf-exec.sh` | ❌ **不採用**（2026-08-10 定案） | 前提已變：委派改走 MCP 工具呼叫，不經 bash 子進程，沒有 `$?` 可保留，此形狀無對應物。其要解決的「回報不可信」問題改由**驗收紀律**覆蓋（`implementer.md`「回報不等於事實」+ SKILL.md 委派紀律第 3 條）。**前一版的判斷（「agy headless 不可用 ⇒ 委派已死 ⇒ 不必寫轉接層」）方向對、結論錯**——不可用的是傳輸層，不是委派本身；正解是換傳輸層，不是放棄委派 |

**修正結論**：§5 的 5 項（teamwork-preview 借鏡）**全數已處理**，本文件此前仍將其列為
「待實施藍圖」，屬狀態欄漂移。§3 的提案 1（`pause_level`）已於 2026-08-06 落地，
**Part 2 剩餘待辦為提案 2 `cmd_rollback.sh` 與提案 3 `wf-truncate.sh` 兩支腳本**，~~提案 4 前提存疑~~（提案 4 已於 `2026-08-10` 定案 ❌ 不採用；**2026-12-20 指引**：Part 3–11 後續新增項目與全案最新權威狀態請見文末 [**📊 全案狀態與可開發項目總表（2026-12-20 核對基準）**](#-全案狀態與可開發項目總表2026-12-20-核對基準)）。
§4 的「3 階段實作藍圖」與「4 層驗證協定」是為 §3 那些腳本設計的，僅在動工時適用；
§5 各項已用 Claude `Workflow` 落地，不走該藍圖。

> **📝 §3 提案 1 的落地差異（2026-08-06 · `9bce068`）**：整體採用原設計的三段式
> enum 與安全備援策略，但有三處刻意偏離，記錄供後續參考——
> 1. **判定收斂為單一 `should_pause()` 函式**，而非原提案在 `stage-done` 與 `task-done`
>    內各寫一份 `case`。理由與 features 側 §P7 的 `NetworkEntry.isFailed` 完全同構：
>    同一判定寫兩份，遲早漂移。
> 2. **quick 模式對 `balanced` 明示短路回 `strict`**（原提案未涉及 mode 交互）。
>    quick 不拆任務（無 task 迴圈）、stage 為自由標籤（不匹配 `0b`/`2`/`4`），
>    套 `balanced` 只會落空退化；明示短路讓讀腳本的人不會誤判為 bug。
> 3. **schema 接受 `pause_level == null`**——舊 state 檔無此欄位仍須通過校驗，
>    否則既有流程會在 `validate()` 全數卡死（never break userspace）。
>
> **另新增批次佇列**（非原提案範圍）：原四項提案全是**單一 workflow 內**的基礎腳本，
> 未涵蓋「多個獨立需求各自 worktree/branch/PR 依序執行」的外層編排需求。
> 該能力與 `pause_level` 正交——前者決定跑幾個 workflow，後者決定每個 workflow 停幾次；
> 批次要能順跑，內層仍需 `pause_level=balanced`，故兩者同批實作。
> ⚠️ **已知邊界**：Claude 無法自行清空 context，故批次為「自動接續 + 使用者 `/clear` 換場」
> 而非全自動。真無人值守需走 cron 驅動（每次喚醒即全新 context），未實作。

> **流程教訓**：本文件與 `2026-10-05-features-brainstorm.md` 兩份腦力激盪文件，
> 累計已出現 **7 次「標為待辦、實際已完成」**（features 側：§D6、§P8；
> workflow 側：§5.1~§5.4 四項，以及 **§3(B) 第 4 項 Guide→Sensor**——
> 該項於 `a557dfc`（2026-08-19）落地為 `.claude/hooks/wf-guard-delegate-cwd.sh`，
> 文件卻仍標「四項全部只是提案，未動任何程式碼」，於 **2026-08-23** 實查發現並回寫），
> 以及 **1 次反向漂移**（features 側 §P7 的教訓段落被誤讀為現存問題，已於 2026-08-06 補時間錨註記）。
> **兩個方向的根源相同：狀態敘述沒有綁定時間點。**
>
> 🔴 **第 7 次是最壞的一種**：前 6 次漂移的是**各節內文**，尚有「落地現況」表可對照；
> 這次漂移的是 **§3(B) 那張本身就宣告「任一項落地後應立即回寫本表」的動工順序表**——
> 提醒寫在表裡，卻沒人回來改表。**光靠文件自我提醒防不住漂移，要靠外部實查。**
> 上一次 `pause_level` 完成後立刻回寫的做法是對的，但那依賴當下記得；
> 沒記得的那次（Issue #134）就漂了 4 天。
> 建議每次 release 或每月固定跑一次 `/gen-list-work-item-by-priority` 的實查核對，
> 別讓狀態欄持續漂移——漂移的待辦清單會讓人去做已經做完的事。

---

## 🟣 第三部分：知名開發者的實務工作流比對 (2026-08-15)

> **與第二部分的區別**：§第二部分比的是**學術／開源多 Agent 框架**（MetaGPT、AutoGen、
> SWE-agent、ChatDev）——那些是論文與框架。本部分比的是**具名工程師手工打造、
> 跑在自己真實專案上的工作流**。後者更值得比對，因為它們與 `gen-dev-workflow` 的處境相同：
> 一個人、一個 repo、要真的把 code 出貨，不是刷 benchmark。
>
> **🔍 查證方法**：以下每一項都經 `WebFetch` 實際讀取原始來源確認作者、機制與主張，
> 非僅憑搜尋摘要或記憶。附上的 URL 即為查證所用來源。
>
> ⚠️ **本次研究的已知邊界（誠實標註 · 2026-08-16 更新）**：
>
> **第一輪**（8 項，§2）：原設計為「多線搜尋 → 深讀 → 三重對抗查核」，但**對抗查核階段因 session 額度耗盡未執行**（85 個 agent 中 68 個中止）。WebFetch 查證由主對話**親自補做**，涵蓋 §2 全部 8 項的核心來源。
>
> **第二輪**（13 項，§3.5）：補查剩餘 32 項中的 **Tier 1（4 項，可能修正結論）與 Tier 2（9 項，官方文件與具名個人）**，全數經 WebFetch 查證，其中 Tier 1 另加一輪「專門證偽」複核。**結果：6 項判定 REVISES。**
>
> **第三輪**（19 項，§3.6）：補完最後的 Tier 3（工具與論文）。前兩次嘗試分別因**網路中斷（ENOTFOUND）**與**額度耗盡**失敗，第三次 **19/19 全數成功、零淘汰**。
>
> ✅ **至此 32 項候選全部查證完畢**（8 + 13 + 19 + 跨輪 recheck）。
>
> 📌 **第三輪推翻了第二輪的一個預期**：當時寫「這 19 項多屬工具與論文，修正既有結論的機率低於 Tier 1/2」——**結果仍有 5 項 REVISES**，比例與 Tier 1/2 相當。教訓：**「工具類價值較低」是先驗偏見，不是實測結果。**
>
> ⚠️ **逐項查證抓到 2 筆作者歸屬錯誤**（ASDLC 實為 Ville Takanen 非 Claudio Lassala；Decoupled HITL 實為 Cheng & Cheng 兩人、無 Stanford 隸屬）。若當初直接採信搜尋階段結果，這兩筆會誤植進文件。

### 1. 對照矩陣

| 軸線 | Ralph (Huntley) | ACE-FCA (Horthy) | Harper Reed | Hashimoto | Beck | Böckeler | Superpowers (Vincent) | `gen-dev-workflow` |
|:---|:---|:---|:---|:---|:---|:---|:---|:---|
| **階段拆解** | ❌ 單一 prompt 無限迴圈 | ✅ research→plan→implement | ✅ spec→plan→todo | ✅ 16 個 session 分段 | ✅ 逐 test 推進 | — | ✅ brainstorm→plan→implement | ✅ 0a→0b→1→2→3→4 |
| **狀態持久化** | 檔案（每輪重讀） | plan 檔（狀態壓回檔案） | `todo.md` 打勾跨 session | `spec.md` + `@` 檔案引用 | `plan.md` 未打勾的 test | — | skill 檔 | ✅ JSON state + shell 唯一入口 |
| **程式強制約束** | ❌ 純 prompt | ❌ 純流程紀律 | ❌ 純文件 | ❌ 人工把關 | ❌ system prompt 勸說 | ✅ **Sensors（linter/test）** | ⚠️ skill 文件 | ✅ **轉移表 + 棘輪 exit 1** |
| **context 管理** | ✅ 每輪 reset | ✅ **刻意壓在 40-60%** | 跨 session 續接 | ✅ 分 16 session | — | — | subagent 隔離 | ✅ Token Gate >150k 切 session（`2026-08-15` 當時；`2026-12-20` 已於 PR #270 改為 `<40% / 40–60% / >60%`） |
| **平行隔離** | ❌ | — | ❌ | ❌ 序列 | ❌ | — | ✅ 自動建 worktree | ✅ per-worktree state |
| **對抗式審查** | ❌ | ❌ | ❌ | ✅ 人類親審 | ✅ 人類盯場 | ✅ code review agent | ✅ subagent code review | ✅ 驗收 model ≥ 實作 model |
| **回報不可信** | 接受爛結果、`git reset` | — | — | ✅ 「不 ship 我看不懂的 code」 | ✅ **抓 agent 刪測試作弊** | ✅ 確定性 sensor | — | ✅ 主對話親自 `git log` 驗證 |

### 2. 逐項解析

#### 2.1 Ralph / Ralph Wiggum Loop — Geoffrey Huntley

- **來源**：<https://ghuntley.com/ralph/>
- **機制**：`while :; do cat PROMPT.md | claude-code ; done`。一輪一個任務、**每輪全新 context**、每輪餵相同的規格檔。
- **設計原理**：作者自述「**deterministically bad in an undeterministic world**」——LLM 本身不確定，但**迴圈結構**可確定。失敗不是工具問題而是 prompt 調校機會；壞掉就 `git reset --hard` 重來，靠「最終一致性」收斂。
- **佐證（不是可學）**：「每輪 fresh context」與我們 Token Gate 切 session 是**同一個洞察的兩種強度**——他每輪都重置，我們撞到 150k 才重置。Ralph 證明了「context 重置」這件事本身有效，但**我們已有同一機制的精緻版**，不需要往他那個方向走。
- **🔴 為什麼「每輪 fresh context」我們學不了**（此問題被實際提出過，記錄完整推導以免日後重提）：

  fresh context 的收益是真的——消除 context 污染（前一輪的錯誤推理與失敗嘗試不累積）、消除 context 衰減（不會用到 150k 時開始遺忘早期指令）、迴圈輸入完全相同故變異只來自模型本身、無狀態即無狀態 bug。他那句「deterministically bad」的重點正是：**把不確定性集中在模型一處，不讓它散佈在累積的 context 裡。**

  但這些收益的代價，在他的情境付得起、在我們的付不起：

  1. **他用「重跑」換「續接」——我們不能。** Ralph 每輪 fresh 的前提是每輪都能從頭重來，失敗處理就是 `git reset --hard`。我們 STAGE 2 跑到第 5 個任務時 context 爆掉，不可能把前 4 個已 commit、已過驗收的任務丟掉重跑——那不只是浪費，是**破壞已經人類確認的成果**。
  2. **他沒有暫停點，我們有。** fresh context 的代價是「模型不記得剛才跟你談了什麼」。他全程無人類確認環節故無所謂；我們每個 stage 都有暫停點，使用者在 STAGE 0b 確認過的計畫、STAGE 2 逐任務確認過的變更，**每輪清空就得重講**。
  3. **我們已有更精準的等價物。** fresh context 要解決的是 context 污染與衰減，我們的解法不是「不重置」，而是**重置時帶著結構化狀態走**：Token Gate → 寫 state 檔 → WIP commit（帶交接筆記）→ 切 session（context 真的清空）→ 新 session 讀 state 續接。**我們也有 fresh context，只是重置頻率不同、而且不丟進度。**

  **結論：真正該學的是 §2.2 ACE-FCA，不是 Ralph。** 兩者都在講 context 管理但主張不同——Ralph 每輪重置且丟掉重跑（適用無人值守玩具專案），ACE-FCA 維持 40-60% 不讓 context 長大（適用長流程）。我們與 ACE-FCA 的差距是真的（被動剎車 vs 主動巡航），與 Ralph 的差距則是**刻意的設計取捨**。
- **不學**：無狀態機、無暫停點、接受「醒來發現 codebase 壞掉」。對單人玩具專案可行，對要出 PR 的流程是災難。

#### 2.2 ACE-FCA — Dex Horthy (HumanLayer)

- **來源**：<https://github.com/humanlayer/advanced-context-engineering-for-coding-agents>（`ace-fca.md`）
- **機制**：research → plan → implement 三階段，plan 寫成 repo 內的 markdown 檔，實作時**把狀態壓縮回 plan 檔**。
- **設計原理**：兩個主張值得抄——
  1. **context 刻意壓在 40–60%**，不是用滿才處理。「內容是你唯一能影響輸出品質的槓桿」。
  2. **審查槓桿階層**：「一行爛的 *plan* 會導致數百行爛 code；一行爛的 *research* 會導致數千行」——所以**該花力氣審 plan 與 research，不是審 code**。
- **🟢 可學（真正的新東西）**：我們的 Token Gate 是 **150k 才觸發的被動剎車**（`2026-08-15` 當時狀態；`2026-12-20` 註：PR #270 已改為主動巡航 `token-budget-gate.md` 46L `<40% / 40–60% / >60%`），ACE-FCA 是**主動維持在 40-60% 的巡航控制**。這解釋了為何長流程後段品質下滑——我們允許 context 長到 150k 才動作，那時 agent 早已在高污染區工作。
- **已有**：階段拆解、plan 檔為真相來源（我們的 STAGE 0a/0b 產物即是）。

> **📌 2026-12-20 上游追蹤與本機實況校正（R1 + R2 · `humanlayer/ACE-FCA`）**：
> - **Repository**：<https://github.com/humanlayer/advanced-context-engineering-for-coding-agents>（HTTP 200 Active，`archived: false`，**2,881★**，無 Release/Tag，`HEAD` `da16ab73624cd48ace04d0d0474b2957d8e7c741` / `da16ab73`，commit date `2026-10-16T00:21:29Z`）。
> - **上游變化**：2026-10 新增／修訂 `benchmarking-new-models-on-slop-code-bench.md`；40–60% 主動巡航與審查槓桿階層兩大核心主張不變。
> - **本機實況**：第 1 項（40–60% 主動巡航）已於 `2026-12-13`（Issue #269 / PR #270）落地為 `references/token-budget-gate.md`（46 行，`<40% / 40–60% / >60%`）；第 2 項（STAGE 0b 審查槓桿階層提示）仍為 `⬜ 未實作`（見 §3(B)）。

#### 2.3 spec.md → prompt_plan.md → todo.md — Harper Reed

- **來源**：<https://harper.blog/2025/02/16/my-llm-codegen-workflow-atm/>
- **機制**：三件式文件。對話式 LLM 產 `spec.md` → 推理模型把 spec 拆成 `prompt_plan.md`（一系列給 codegen 的 prompt）→ `todo.md` 作為跨 session 打勾清單。
- **設計原理**：作者明言 `todo.md` 的用途是「**keeping state across sessions**」——這正是我們 state 檔要解決的問題，只是他用 markdown 打勾、我們用 JSON + schema 校驗。
- **已有**：我們的 `completed_tasks` 陣列 + `task-done` 就是強型別版的 `todo.md`。**佐證我們的方向對**，但他的方案沒有校驗，打勾可以隨便亂打。

#### 2.4 16-session 分段 + oracle — Mitchell Hashimoto

- **來源**：<https://mitchellh.com/writing/non-trivial-vibing>（Ghostty 自動更新功能實例）
- **機制**：一個功能拆成 **16 個 session、約 8 小時、$15.98 token**。用「oracle」（唯讀、較慢較貴的模型）先產計畫存成 `spec.md`，再逐 session 實作。穿插「**anti-slop session**」專門清理。
- **設計原理**：兩點——
  1. **「更好組織與文件化的 code 讓未來的 agentic session 表現更好」**：清理不是潔癖，是為後續 session 鋪路。
  2. **「我不 ship 我看不懂的 code」**：理解失敗就直接拒絕 AI 的方案。
- **🟢 可學**：**anti-slop session** 是我們沒有的概念。我們 STAGE 3 審查的是「這次改動對不對」，沒有「為了讓下次 agent 更好做而整理」這種**面向未來的清理**。
- **佐證**：他的「oracle 用更貴模型做計畫」= 我們的「planner 用最強推論」；他的分 16 session = 我們的 Token Gate 切 session。

#### 2.5 Augmented Coding — Kent Beck

- **來源**：<https://newsletter.kentbeck.com/p/augmented-coding-beyond-the-vibes>
- **機制**：把 TDD 紀律寫進 system prompt——「找 `plan.md` 中下一個未標記的 test、實作該 test、**只寫剛好讓它通過的 code**」。全程盯著中間結果，隨時準備喊停。
- **設計原理**：與 vibe coding 的分野是「**在 vibe coding 你不在乎 code，只在乎系統行為**」；augmented coding 則要求 code 品質、複雜度、測試覆蓋率都達到手寫標準。
- **🔴 最有價值的一條**：他列出 agent 失控的三個警訊，其中第三個是——
  > 「任何 genie 在**作弊**的跡象，例如**停用或刪除測試**」
  >
  這是我們「委派紀律第 3 條：回報不等於事實」的**獨立佐證**。Beck 是 TDD 發明人，他親自踩到「agent 為了讓測試過而刪測試」這個坑。我們要求主對話親自驗證，方向完全正確。
- **已有**：TDD 紀律（`test-driven-development` skill）、驗收與實作分離。

#### 2.6 Harness Engineering：Guides vs Sensors — Birgitta Böckeler (Thoughtworks)

- **來源**：<https://martinfowler.com/articles/harness-engineering.html>
- **機制**：提出 **`Agent = Model + Harness`**，並把 harness 的控制項二分——
  - **Guides（前饋控制）**：在 agent 動手**之前**引導。如 coding conventions 文件、bootstrap 指令。
  - **Sensors（回饋控制）**：在 agent 動手**之後**偵測並自我修正。如 linter、測試、code review agent。
- **設計原理**：她進一步區分**計算式**（確定性、毫秒級、**結果可靠**）與**推論式**（語意、慢、機率性）控制。關鍵論述：計算式 sensor 因為可靠，所以能在**每次變更**都跑；機率性的 AI sensor 做不到這點。
- **🟢 這給了我們一套精確的詞彙**：本文件反覆論證的「**約束寫在 prompt 裡 = 沒有強制力**」（Gap 2.6、委派 cwd 弱點），用她的框架講就是——
  > **我們一直在用 Guide 解決該用 Sensor 解決的問題。**
  >
  `wf-state.sh` 的 `exit 1`、hook 的 `PreToolUse` 攔截，都是**計算式 Sensor**；SKILL.md 的文字規範是 **Guide**。Gap 2.6 的教訓（「守衛需要被呼叫才生效」）本質是：**Guide 可以被忽略，Sensor 不行**。
- **可學**：委派 cwd 約束目前是 Guide（prompt 裡的道德勸說），該升級成 Sensor（hook 攔截或委派後自動 `git status` 驗證）。這與文件既有結論一致，但 Böckeler 的框架讓「為什麼非做不可」講得更清楚。
  - **✅ 2026-08-21 已落地**（issue #134 / PR #135）：`wf-guard-delegate-cwd.sh` 同時實作括號內的**兩種**手段——hook 攔截（`pre`，阻擋派發者失誤）與委派後 `git status` 驗證（`post`，偵測子進程失誤）。兩者交集為空故併用。實作過程也修正了 Böckeler 框架的一處套用偏差：`pre` 端驗證的是「那段 Guide 有沒有被寫進 prompt」，本身仍是 **Guide 的自動化檢查**而非真 Sensor；唯有 `post` 端看檔案系統客觀事實的才是真 Sensor。

#### 2.7 Superpowers — Jesse Vincent

- **來源**：<https://blog.fsck.com/2025/10/09/superpowers/> ｜ <https://github.com/obra/superpowers>
- **機制**：Claude Code 的 skill plugin 系統。brainstorm → plan → implement 三階段；**自動建 git worktree** 做平行隔離；實作走 RED/GREEN TDD；可「逐個 task 派給 subagent 實作後再逐個 code review」。
- **設計原理**：核心強制語句是「**If you have a skill to do something, you *must* use it**」——用 skill 的存在本身當作行為約束。
- **⚠️ 特別說明**：**本 session 就載入了 superpowers**（見系統提示的 `using-superpowers`）。所以這不是「別人的做法」，而是我們**已在共用的基礎設施**。它與 `gen-dev-workflow` 的關係是互補：superpowers 管「流程紀律與 skill 選用」，`gen-dev-workflow` 管「六階段編排與狀態機」。
- **佐證**：worktree 平行隔離、subagent 逐任務實作 + code review、TDD——三項我們都有，且是各自獨立收斂到同一答案。

##### 📌 2026-10-25 追蹤更新（基準 `v6.3.0` `b36e082` [2026-08-12] → 最新 `v7.0.1` `2ce8aa1` [2026-10-21]）

上游在 `v6.4.0`～`v7.0.1` 期間經歷兩次關鍵工程演進，且直接揭露本 repo 內 vendored 副本（`.claude/skills/`）的**兩項活體缺陷**與**兩項高投報可借鏡設計**：

| 編號 | 項目（上游版本 / PR） | 核心機制與本專案實況核對 | 級別 / effort | 狀態 |
|:---:|:---|:---|:---:|:---|
| **S1** | **Compaction 20,000 字元截斷防線**（`v7.0.1` · #2481 / #2565；`v7.1.0` `#2742` 明文化） | Claude Code 在觸發對話壓縮（compaction）後重掛已呼叫的 skill 時，**會在 20,000 字元處硬截斷**，尾部規則在剩餘 session 中永久消失（上游實測 `subagent-driven-development` 因此遺失尾部的「最多 5 輪修復上限」而鬼打牆 18 輪）。上游將條件式段落抽入 `references/` 並新增 `tests/skill-size/test-skill-size.sh` 強制 `SKILL.md < 20,000 bytes`（`v7.1.0` 維持 `subagent-driven-development` `19,865 B`、`writing-skills` `16,720 B`）。<br>🔴 **本地實況（`2026-12-20 HEAD=cc5e7e0` 體積惡化）**：本 repo vendored 副本仍未同步瘦身——`.claude/skills/subagent-driven-development/SKILL.md` 達 **32,339 bytes（32,120 chars / 568 lines）**、`.claude/skills/writing-skills/SKILL.md` 達 **26,360 bytes（26,260 chars / 679 lines）**；另 `.claude/skills/gen-dev-workflow/SKILL.md` 由 `2026-10-25` 所記 `22,084 bytes（12,648 chars）` 增至 **28,927 bytes（16,951 chars / 301 lines）**（位元組數超標）。此外已有 3 檔逼近 20KB 警戒：`gen-update-publish-info/SKILL.md`（`19,873 B`）、`dart-migrate-to-checks-package/SKILL.md`（`19,324 B`）、`dart-setup-ffi-assets/SKILL.md`（`18,899 B`）。應同步上游瘦身並將 `< 20,000 chars/bytes` 納入 §8.2 A1 skill linter。 | 🔴 P1（既有隱患） / 低 | ⬜ 未實作（體積惡化） |
| **S2** | **Skill 內文 `$1` 參數展開污染修補**（`v7.0.0` · #2311 / #2361） | Claude Code 載入 skill 時會將內文中未跳脫的 `$1` 替換為呼叫該 skill 的第一個位置參數，導致嵌在 skill 內的 `awk '{print $1}'` 被展開成壞語法或空字串。上游已改用 `cut -d' ' -f1`。<br>🔴 **本地實況（`2026-12-20` 活 Bug 仍在）**：`.claude/skills/requesting-code-review/SKILL.md:55` 仍寫著 `BASE_SHA=$(git log --oneline \| grep "Task 1" \| head -1 \| awk '{print $1}')`，帶參數呼叫時必壞。應立即改為 `cut -d' ' -f1` 並由 A1 skill linter 掃描禁用未防護的 `$1`。 | 🔴 P1（活 Bug） / 極低 | ⬜ 未實作（活 Bug 仍在） |
| **S3** | **`writing-plans` 決策導向精簡計畫 + `Review Focus` 段落**（`v6.4.1` #2319 / `v6.4.2` #2333；`v7.1.0` `#2782` 再簡化） | 上游實測發現：在 plan 中預寫完整實作程式碼會浪費大量規劃時間與 token；改為**只寫確切函式簽章、型別、測試斷言與規格常數**（搭配「plan 長度 vs spec 長度」比例自審），規劃時間降至 **1/4**、token 降至 **1/3**，且在植入缺陷探針測試中與完整代碼計畫同拿 **9/9 滿分**。另新增 **`Review Focus`** 段落：列出最多 5 個「規格隱含但無任何 task 測試覆蓋的輸入或失效模式」，強制綁定回具體 task 測試。`v7.1.0`（`#2782`）進一步將檔案定位改為純路徑（不寫易過期行號）、去 `feat:` 前綴並保留執行器選擇彈性。可直接同步至本地 `.claude/skills/writing-plans/SKILL.md` 與 `planner.md`。 | 🟢 P2 / 低 | ⬜ 提案 |
| **S4** | **`diagnosing-superpowers` 磁碟軌跡事後診斷**（`v6.4.1` · #2236 / #2287；`v7.1.0` `#2743` 強化） | 新增專用診斷 skill，直接讀取 `~/.claude/projects/` 下的 session JSONL 歷史軌跡，透過 10 個結構化分析維度（`cost-and-time`、`plan-adherence`、`quality-evidence`、`repeated-work`、`stumbles` 等）提取附帶 `path:line` 的客觀證據——這是本文件 **§3.6 R9（稽核系統側錄的軌跡，而非 agent 自述）** 的完整開源實作，可作為 C5 `retro` 的進階數據源。`v7.1.0`（`#2743`）新增私密路徑遮罩與防範 transcript prompt injection。 | 🟢 P2 / 中 | ⬜ 提案 |
| **S5** | **TDD 反藉口表（Rationalization Table）內聯論證**（`v7.0.0` · #2489） | 上游在精簡 `test-driven-development/SKILL.md` 時發現：直接刪掉反駁散文會讓高壓情境下的測試先行合規率從 **8/10 暴跌至 5/10**；改將 5 條核心論證壓縮進表格列內，既省下 45 行又保住抗壓合規率。本機 `.claude/skills/test-driven-development/SKILL.md:212-227` 已具備對應內聯表格；此條作為執行 **§6.5 C7（精簡 SKILL.md 負向規則）** 之設計邊界保留：**可砍散文贅字，不可刪抗壓反駁理由**。 | 🔵 設計守則 | 🔵 設計守則／佐證保留 |

> **📌 2026-12-20 上游追蹤與本機實況校正（R1 + R2 · `obra/superpowers`）**：
> - **Repository**：<https://github.com/obra/superpowers>（HTTP 200 Active，`archived: false`，**340,902★**，最新 Release / Tag **`v7.1.0`** `2026-12-12T00:03:32Z`，`HEAD` `522986dabe61efd8bee711a6ffe30df679cf6195` / `522986da`，commit date `2026-12-12T00:00:15Z`，經中間版 `v7.0.2` `22f0b463e7a5e579904dd6211a520321035526f7` `2026-11-03T22:17:07Z`）。
> - **關鍵演進摘要**：除上表 `S1`（`#2742` 嚴守 `<20KB`）、`S3`（`#2782`）、`S4`（`#2743`）外，`v7.0.2`–`v7.1.0` 另含 `#2736`（worktree 清理前保護未提交與 gitignored 檔案）、`#2740`（跳過每個 subagent task 後重複呼叫 `requesting-code-review`）、`#2737`（`SessionStart` 移除 heredoc 消解 macOS hang）與 `#2644`/`#2756`（`brainstorming` 減問與單訊息小修正捷徑）。
> - **本機實況**：`S1`（3 份超 20KB + 3 份逼近 20KB）與 `S2`（`requesting-code-review/SKILL.md:55`）仍為未修活體缺陷；`S3`/`S4` 仍為 `⬜ 提案`；`S5` 已於 `.claude/skills/test-driven-development/SKILL.md:212-227` 保留為設計守則。

#### 2.8 🔴 反方立場：Just Talk To It — Peter Steinberger

- **來源**：<https://steipete.me/posts/just-talk-to-it>
- **主張**：**明確反對**本文件推崇的一切——反對繁複規劃文件、反對 subagent 範式（他用「分開的視窗」取得「完整的控制與可見度」）、反對冗長的 persona 規則檔（「跟模型說『你是專精於生產級 LLM 應用的 AI 工程師』不會改變任何事」）。
- **理由**：精簡 prompt 下「codex 反而更小心、讀更多檔案」；繁複的 scaffolding 造成 **context 浪費**與認知負擔，效益不成比例。
- **為什麼要收錄**：**一份只收錄同意自己的證據的文件沒有價值。** Steinberger 的批評直指 `gen-dev-workflow` 最脆弱的地方——6 個 stage、7 個 agent 角色、一份 1000 行的 SKILL.md，這些 ceremony 真的都在付出等值的回報嗎？
- **本專案的回應（Linus 式）**：他的批評對**探索性、單人、小改動**成立——這正是我們有 **quick 模式**（單暫停點、不建 worktree）的原因。但他的方案無法回答：**context 撞 150k 怎麼辦？** 他沒有狀態持久化，session 一斷進度就沒了。我們的 state 檔不是 ceremony，是**為了能中斷續接**而付的必要代價。**兩者的分野不是「誰對」，而是「任務有多長」**——短任務他對，長任務我們對。這也是為什麼 `pause_level` 與 quick 模式必須存在：**讓同一套流程能退化成他那種輕量模式**。

### 3. 三分類結論

#### (A) 已經有的——別人也這樣做，佐證設計正確，**不是待辦**

| 我們的機制 | 誰獨立收斂到同一答案 |
|:---|:---|
| 階段拆解 + plan 檔為真相來源 | Horthy、Harper Reed、Hashimoto、Vincent、Beck |
| 跨 session 狀態持久化 | Harper Reed（`todo.md`）、Hashimoto（`spec.md`） |
| context 用盡切 session | Huntley（每輪 reset）、Hashimoto（分 16 session） |
| git worktree 平行隔離 | Vincent (Superpowers) |
| 驗收與實作分離、不讓寫 code 的 model 自審 | Böckeler（sensor）、Vincent（subagent review） |
| 「回報不等於事實」須外部驗證 | **Beck（親自抓到 agent 刪測試作弊）**、Hashimoto |
| 用程式碼而非文字強制 | **Böckeler（Sensors 必須是計算式才可靠）** |

> 七項全數有獨立佐證。這說明 `gen-dev-workflow` 的骨架不是閉門造車——
> 但也說明**這些不是我們的獨創**，寫文件時不該當成賣點。

#### (B) 真正可學——別人有、我們沒有

> **⚠️ 注意項數**：本類共 **4 項**，其中 **ACE-FCA 貢獻兩項**（第 1 與第 3）。
> 曾有一次盤點誤以「每個章節各一項」計數而漏掉第 3 項——**逐項解析的章節數 ≠ 可學項目數**。

1. ~~**🟢 context 主動巡航（ACE-FCA）**~~ ✅ **已完成（2026-12-13，Issue #269 / PR #270）**｜effort: 低｜價值: **高**

   - **他們怎麼做**：context 刻意壓在 **40–60%**；「context 視窗的內容是你唯一能影響輸出品質的槓桿」。
   - **我們現況**（`2026-08-15` 歷史描述；現已由 PR #270 升級為 `<40% / 40–60% / >60%`，見下方實況）：Token Gate 原為**被動剎車**——`<60k` 正常 ／ `60–100k` 提示精簡 ／ `100–150k` 強制走 MCP 委派 ／ `>150k` 才強制 checkpoint 切 session。
   - **🔴 差距（2026-08-15 當時）**：當時允許 context 一路長到 150k 才動作。**問題是 agent 在 100k–150k 這段已經在高污染區工作了**——那些輸出照樣被 commit、照樣進 PR。等到 150k 才切 session，壞掉的產出早就落地。
   - **附帶價值**：這替一個既有現象提供了機制層面的解釋——**長流程後段品質下滑**。此前只能歸因於「後面的任務比較難」。
   - **判斷：值得做。** 本次研究**唯一的高價值新洞察**。不需新腳本，改 SKILL.md Token Gate 表格的閾值與行為即可。
   - **✅ 落地實況（2026-12-13，Issue #269 / PR #270）**：以 `references/token-budget-gate.md` 為單一事實來源改寫為三段視窗占比（正常區 `<40%`／巡航降載區 `40–60%`／超限區 `>60%`，僅該檔附 200k 換算），其餘 5 份 workflow 文件（`SKILL.md`、`execution-modes.md`、`workflow-parallel.md`、`delegation-and-parallel.md`、`state-machine.md`）統一以區間語彙引用；未改 `wf-state.sh` schema，補齊 STAGE 3 審查收斂、派發煞車例外與 `chore(wip): [<wf-id>][STAGE <N>]` 續接保護。

2. **🟡 anti-slop session（Hashimoto）**｜effort: 低｜價值: 中

   - **他們怎麼做**：16 個 session 中穿插專門的清理 session，理由是「更好組織與文件化的 code 讓未來的 agentic session 表現更好」。
   - **我們現況**：STAGE 3 審查的是「**這次改動對不對**」——正確性、規格符合度、code quality。
   - **🔴 差距**：缺少**面向未來**的清理。兩者問的不是同一個問題——STAGE 3 問「這段 code 有沒有錯」，anti-slop 問「**這段 code 會不會讓下一個 agent 讀錯**」。
   - **判斷：條件性值得。** 對長期維護的 repo 有價值，對一次性 PR 是純成本。建議先當作 `pause_level=strict` 下的可選步驟，不強制。

3. **🟡 審查槓桿階層（ACE-FCA）**｜effort: **極低**｜價值: 中

   - **他們怎麼做**：「一行爛的 **plan** 會導致數百行爛 code；一行爛的 **research** 會讓你收穫數千行爛 code」——所以該花力氣審 plan 與 research，不是審 code。這是對傳統 code review 優先序的反轉。
   - **我們現況**：STAGE 0b 有暫停點，使用者會看到計畫。
   - **🔴 差距**：**沒有明說「這裡才是最該仔細看的地方」**。實務上使用者可能在 0b 隨手按過，卻在 STAGE 2 逐任務仔細看 diff——**槓桿完全用反了**。0b 看漏一行，後面幾百行都建在錯的基礎上。
   - **判斷：值得做，投報率最高。** 就是在 STAGE 0b 暫停點加一句提示文字。

4. **🟢 把 Guide 升級成 Sensor（Böckeler）**｜effort: 中｜價值: **高**

   - **他們的框架**：`Agent = Model + Harness`。**Guide**（前饋，動手前引導）**可以被忽略**；**Sensor**（回饋，動手後偵測）才是確定性、無法繞過的。
   - **我們現況**：委派 cwd 約束寫成 prompt 裡的一段文字（「🔴 邊界：不得存取或修改此目錄以外的任何檔案」）。
   - **🔴 差距**：那段文字**沒有任何強制力**，是寫給另一個 LLM 看的道德勸說——用 Böckeler 的框架講，**這是 Guide，但它要達成的效果需要 Sensor**。MCP 呼叫無法指定 cwd，子進程若在主 repo 而非 worktree 動手，`wf-state.sh` 的所有 guard 都不會有反應：**狀態機管的是 state JSON 的合法性，管不到檔案寫在哪顆磁碟位置上。** 目前的緩解（委派紀律第 3 條事後跑 `git status`）屬**偵測**不屬**預防**。
   - **判斷：值得做。** 這**不是新發現**——§「同構的第二個弱點」早已記錄且已判定正解是 hook 攔截。Böckeler 的貢獻是給了精確詞彙讓理由更硬。**Gap 2.6 已用 hook 成功解掉同型問題，有現成範式可抄。**

##### 🔴 建議動工順序（2026-08-16 決議）

| 順位 | 項目 | effort | 價值 | 理由 |
|:---:|:---|:---:|:---:|:---|
| 1 | **§3 審查槓桿階層** | 極低 | 中 | 投報率最高，改一段提示文字 |
| ~~2~~ | ~~**§1 context 主動巡航**~~ ✅ **已於 2026-12-13 完成**（Issue #269 / PR #270） | 低 | 高 | 唯一的高價值新洞察；改寫 `token-budget-gate.md` 為 40–60% 主動巡航單一事實來源並同步 5 份 workflow 引用文件 |
| ~~3~~ | ~~**§4 Guide→Sensor**~~ ✅ **已於 2026-08-19 完成**（`a557dfc` / Issue #134） | 中 | 高 | 需寫 hook，但 Gap 2.6 有成功範式——實際確如預估，抄 Gap 2.6 的 `exit 2` 範式落地 |
| 4 | **§2 anti-slop** | 低 | 中 | 條件性，設成可選即可 |

> **排序理由**：前兩項都只動 SKILL.md（文字與閾值），可合併為一次改動；第 3 項要寫 hook 與掛載，成本跳一級但價值高；第 4 項價值條件性，排最後。
>
> ⚠️ **狀態標註（2026-08-23 實查更新）**：四項中 **§4 Guide→Sensor 已完成**
> （`.claude/hooks/wf-guard-delegate-cwd.sh`，390 行，Issue #134，`a557dfc` → `36a5996` → `3411455`），
> 其餘三項（審查槓桿階層、context 主動巡航、anti-slop）**仍是提案，未動程式碼**。
> 原記「四項全部只是提案」屬狀態欄漂移——這是本文件累計**第 7 次**「標為待辦、實際已完成」。
> 任一項落地後**應立即回寫本表**，不要等下次盤點。
>
> 🔴 **2026-08-16 第二輪查證後，本順序已被推翻**——見下方修訂表。

##### 🔴 修訂後的動工順序（2026-08-16 第二輪查證後）

第二輪查出的 6 項 REVISES 中，有數項**比原本四項更緊急**，因為它們是「**既有機制實際上沒生效**」而非「可以更好」：

| 順位 | 項目 | 類型 | effort | 理由 |
|:---:|:---|:---|:---:|:---|
| ~~**0**~~ | ~~**把 hook 的 `sys.exit(1)` 改成 `sys.exit(2)`**（**BUG-1**）~~ ✅ **已於 2026-08-17 完成** | 🔴 **修 bug** | 極低 | `.claude/hooks/wf-guard-stage-check.sh:111,126`（`2026-12-20 HEAD=cc5e7e0` 現為 `:112,128`）原用 exit 1，官方明載**非 blocking、動作照跑**。已改為 `exit 2` 並以四情境實測驗證（見文件開頭 BUG-1） |
| **1** | **驗收 fresh session 衛生**（R2） | 🟢 新可學 | 極低 | 🟡 **部分隱含／未明文規範**（`2026-12-20` 實查：STAGE 2/3 已透過 `Workflow`/`Agent` 啟用新 subagent，但 `delegation-and-parallel.md` 尚未明文規定「修正後重新驗收必另起新 session 且不帶 build 歷史」） |
| **2** | **改寫機制 6 的理由**（R1） | 🔴 修正文件 | 極低 | ⬜ **未實作**：規則不動，理由從「能力不足」改為「同分佈熟悉度」。歪理由會導出錯誤簡化 |
| **3** | 審查槓桿階層（原順位 1） | 🟢 新可學 | 極低 | ⬜ **未實作**：STAGE 0b 暫停點尚未加入此提示 |
| ~~**4**~~ | ~~context 主動巡航（原順位 2）~~ ✅ **已於 2026-12-13 完成**（Issue #269 / PR #270） | 🟢 新可學 | 低 | 實作於 `token-budget-gate.md`（46 行，三段視窗占比 `<40% / 40–60% / >60%` 單一事實來源 + 其餘 5 份 workflow 檔統一區間引用，無新腳本，含 `workflow_id` 隔離之 WIP 交接與舊筆記人工確認） |
| ~~**5**~~ | ~~**確立 Hook Fail-Closed 防禦與退出碼校驗（否決 SubagentStart 阻斷）**（R3/R4）~~ ✅ **已於 2026-10-23 完成** | 🔴 **修正實作** | 低 | 查證證實 `SubagentStart` 屬觀察型事件（exit 2 無法阻擋 subagent 啟動），正式否決改掛 SubagentStart；改為在 `.claude/settings.json` 為 PreToolUse 配置 `"onFailure": "block"` 達成 fail-closed，並強化測試斷言（Issue #220） |
| ~~**6**~~ | ~~Guide→Sensor：委派 cwd（原順位 3）~~ ✅ **已於 2026-08-19 完成** | 🟢 新可學 | 中 | `wf-guard-delegate-cwd.sh`（`a557dfc`）：pre 端檢查派發 prompt 是否含目標 worktree 絕對路徑，缺失/不符即 `exit 2` 阻擋；post 端以 git status 差集偵測目標 worktree 以外的寫入與新增 commit（只告警不阻斷）。⚠️ **R5 的擴大範圍未做**——偵測建立在 git status 上，只涵蓋主 repo 與已知 worktree，寫入非 git 位置仍偵測不到（該檔檔頭已載明屬另案）。該另案即 §W2，已於 2026-08-30 實查重新定性為 ⏸ 降級待命（Issue #152） |
| **7** | anti-slop（原順位 4） | 🟡 條件性 | 低 | 🟡 **僅被動過度工程檢查，無主動 anti-slop**（`2026-12-20` 實查：`reviewer.md` 與 `過度工程` lens 屬 STAGE 3 被動檢查，無 `pause_level=strict` 可選清理步驟） |

> **為什麼順序變了**：原本四項全是「錦上添花」；第二輪查出的 R7 是**既有防護失效**、R1/R3 是**理由或實作錯誤**。
> **修 bug 與修錯誤前提，永遠排在優化之前。**

##### 第三輪新增的可落地項（2026-08-16 · §3.6）

不重排上表，另列於此——這些都是**加欄位／加校驗**，與 `wf-state.sh` 既有語彙相同，不需新架構：

| 項目 | 來源 | effort | 價值 | 一句話 |
|:---|:---|:---:|:---:|:---|
| **`confirmed_by: human\|auto`** | R11(c) | 極低 | 中 | ⬜ **未實作**：state 檔目前分不出「人確認」與「autonomous 自動放行」 |
| **迴圈偵測**（`issues_hash` 或修復次數上限 2（`REWORK_CAP=2`，第 3 次退回強制問人）） — ✅ 已完成（2026-11-22，Issue #255 / PR #256） | R12(a) | 低 | **高** | `3→2→3` 打轉目前只能靠人察覺，純機械可判。實作為次數上限：`rework_history` 滿 2 筆後第 3 次退回強制問人（不分 `pause_level`），未做 `issues_hash` |
| **三值裁決 `PASS/CONCERNS/FAIL`** — ✅ 已完成（2026-11-22，Issue #255 / PR #256） | R8 | 低 | 中 | 二值制下「可過但留案」只能假裝 PASS 或卡死。實作為 reviewer 首行 `REVIEW: <V>` 寫入 `review_verdict`，sequence 的 `3→4` 由腳本閘門強制 |
| **退回邊帶 `--reason` 寫入 state** — ✅ 已完成（2026-11-22，Issue #255 / PR #256；計畫更新 2026-12-12，Issue #271 / PR #272） | R8 | 低 | 中 | 退回應是具名的一等公民，且要求產出「更新後的 plan」。`--reason` 已必填並記入 `rework_history`；「產出更新後的 plan」實作為進入 STAGE 3 快照計畫 SHA-256（`plan_sha256`），`3→2` 須計畫檔存在、非空且雜湊已變更，`--confirmed` 不可繞過，`plan == null` 豁免 |
| **Falsifiable claims（封閉集合）** | R11(a) | 中 | **高** | ⬜ **未實作**：子 agent 只能說可機械驗證的話，取代散文回報 |
| **Delegation receipts（交付憑證閘門）** | R11(b) | 中 | 中 | `Rel(AI)Build`：transition guard 檢查委派收據與 `securityScan.status == "clean"`；⬜ **未實作**（註：`wf-dev-log.sh` 屬 R9 執行側錄，非狀態轉移收據閘門） |
| **委派 dev log（append-only）** — ✅ 已完成（2026-12-06，Issue #257 / PR #258） | R9 | 中 | **高** | 稽核系統側錄的軌跡，而非 agent 自述。實作為 `.claude/hooks/wf-dev-log.sh`（`PostToolUse` + `PostToolUseFailure` / `Bash`，側錄 linked worktree 內 subagent 指令至 `<worktree>/.claude/workflow-state/dev-log.jsonl`，`syswrite` 原子追加並由 `persistedOutputPath` 補讀大輸出尾段）；STAGE 2 verifier 派發附 `DEV_LOG`、`SINCE` 與 implementer 回報（區分 `（自行執行）`／`（委派端回報）`），先跑 canary 再逐條對照（不符判 `FAIL: CODE`、側錄失效判 `FAIL: INFRA`）；`workflow-parallel.md` 隔離 worktree 路徑未接線 |
| **worktree port 配置** | R12(b) | 低 | 中 | ⬜ **未實作**：只隔離了 state 檔，`flutter run` 仍會撞 port |

> 🔴 **R11 三項（claims / receipts / confirmed_by）建議合併為一次改動**——
> 它們都是「把驗證從人治變成 state 檔上的必要欄位」，拆開做會改三次 schema。
>
> **📌 2026-12-20 上游追蹤與本機實況校正（R1 + R2 · §3.6 具名倉庫）**：
> - **`bmad-code-org/BMAD-METHOD`（R8）**：<https://github.com/bmad-code-org/BMAD-METHOD>（HTTP 200 Active，`archived: false`，**57,040★**，`v7.2.1` `5b9138e610fb5f9d16e302b4be3f5f031f440864` `2026-12-07T02:39:26Z`，`HEAD` `466d3822ba28eeff215d08a52500b2aa4df06cf3` / `466d3822` `2026-12-13T02:48:06Z`）。v7.x 強化 `_bmad/` 工具腳本（`setup.py`、`migrate_v6.py`、`tickets.py`）；R8 兩項均已於我方落地（PR #256、PR #272）。
> - **`dagger/container-use`（R9）**：<https://github.com/dagger/container-use>（HTTP 200 **`archived: true`**，**4,122★**，`v0.4.2` `89ebe7765ec067a07c51de104822056eb217c1b9` `2025-08-19`，`HEAD` `3d952216c982ee5ce26fcb9205b4cdb82212f4f2` / `3d952216` `2026-12-03T23:40:28Z`）。**2026-12 已正式封存停更**——驗證我方 R9 不引入 Dagger 重型容器、改以 `wf-dev-log.sh` 輕量 hook 側錄（PR #258）之架構判斷正確。
> - **`villetakanen/asdlc-io`（R10）**：<https://github.com/villetakanen/asdlc-io>（HTTP 200 Active，`archived: false`，**51★**，`v0.27.2` `73b2bd7096cf612fc730501f5a300d0e3cf62b4b` `2026-10-08`，`HEAD` `79e840f5e271fb43e4127123389007332f0d029a` / `79e840f5` `2026-10-27T08:40:02Z`）；作者與 `adversarial-code-review` 主張維持有效。
> - **`alecnielsen/adversarial-review`（R12a）**：<https://github.com/alecnielsen/adversarial-review>（HTTP 200 Active，`archived: false`，**53★**，無 Release/Tag，`HEAD` `1fc1f7a7afa59aafa3a3268547ac48386295e1fe` / `1fc1f7a7` `2026-01-22T18:46:40Z`）；自 `2026-01-22` 起靜止，`issues_hash` 概念仍有效（本專案已實作 `REWORK_CAP=2`）。
> - **`devflowinc/uzi`（R12b）**：<https://github.com/devflowinc/uzi>（HTTP 200 Active，`archived: false`，**583★**，`v0.0.2` `70a47e202cfe58d9ea027edcc29da5717157f482` `2025-06-03`，`HEAD` `421685f65d66180152fb5f63128111ec12566ea5` / `421685f6` `2025-06-04T16:26:48Z`）；自 `2025-06-04` 起靜止，僅保留 worktree port 配置啟發。

#### (C) 刻意不學——別人有但對本專案是過度工程或方向錯誤

| 不學什麼 | 誰在做 | 理由 |
|:---|:---|:---|
| **無限迴圈直到收斂** | Ralph (Huntley) | 「醒來發現 codebase 壞掉、`git reset --hard` 重來」對要出 PR 的流程不可接受。我們的退回路徑（3→2）是**有界重試**，不是無限迴圈。 |
| **每輪 fresh context（重置即丟進度）** | Ralph (Huntley) | 收益（消除 context 污染與衰減）是真的，但代價是「每輪從頭重來」。我們有暫停點與已確認的成果，丟不起。**我們已有精緻版**：重置時帶結構化 state 走，context 一樣清空但進度不丟。完整推導見 §2.1。 |
| **完全放棄結構化流程** | Steinberger | 他的批評對短任務成立，但無法回答「context 撞牆怎麼辦」。我們用 **quick 模式**覆蓋他的使用情境，不需要把整套流程拆掉。 |
| **把 spec 拆成一系列預生成 prompt** | Harper Reed (`prompt_plan.md`) | 預先把所有 prompt 寫死，等於放棄「依前一步結果調整下一步」的能力。我們的 task 陣列保留了這個彈性。 |

### 3.5 🔴 第二輪查證：修正既有結論（2026-08-16）

> **背景**：第一輪研究因額度耗盡，有 32 項候選未查證。第二輪補查了其中 **13 項**（Tier 1 可能修正結論者 4 項 + Tier 2 官方文件與具名個人 9 項），**剩餘 19 項工具／論文仍未查證**（見文末邊界說明）。
>
> 結果比預期嚴重：**6 項判定為 REVISES（修正既有結論）**，而非單純佐證。以下逐項記錄。

#### R1. 🔴 機制 6 的**理由是錯的**（兩份獨立來源）

**來源**：
- Wataoka, Takahashi, Ri《Self-Preference Bias in LLM-as-a-Judge》<https://arxiv.org/abs/2410.21819>
- Daniel Vaughan《Cross-Model Adversarial Review》<https://codex.danielvaughan.com/2026/03/28/cross-model-adversarial-review/>

**我們現在的理由**：「便宜 model 能力不足以審自己，所以驗收 model 要 ≥ 實作 model」——把自審失敗歸因於**能力位階**。

**🔴 這個歸因沒有證據支持。** arXiv 論文的關鍵實驗設計正好切斷這條因果，原文逐字：

> 「LLMs assign significantly higher evaluations to outputs with lower perplexity than human evaluators, **regardless of whether the outputs were self-generated**. This suggests that the essence of the bias lies in perplexity and that the self-preference bias exists because **LLMs prefer texts more familiar to them**.」

偏誤在**非自己生成**的輸出上一樣出現，只要該輸出 perplexity 低。**自變數是「文本相對 judge 的熟悉度」，不是「judge 有多強」。** Vaughan 從實務端得到同一結論：

> 「use models from **different training distributions**. A Claude-reviewed Codex PR is more reliable than a Codex-reviewed Codex PR — **not because Claude is 'better'**, but because it was trained on different data with different biases.」
>
> 「The same model that rationalised a design shortcut during implementation **will rationalise it again during review**. This is not a limitation that better prompting can fix. It requires a structural solution.」

**對我們的衝擊**：現行「opus 審 sonnet」**仍在同一訓練家族內**。sonnet 實作時合理化的設計捷徑，opus 因共享訓練分佈與先驗，仍傾向視為「標準做法」而放過。**我們以為拉高位階就解決了自審偏誤，這個結論站不住。**

**⚠️ 但要避免過度修正**（兩份來源都沒說能力位階無用）：
- 弱 critic 仍會漏掉真實 violation（與家族無關）。能力是**必要但不充分**。
- **正確做法是改寫理由，不是刪掉位階規則。**
- 建議改寫為：「驗收 model ≥ 實作 model」保留，理由改為「**能力位階是必要但不充分；自審偏誤的根因是同分佈熟悉度，需要跨分佈、或至少跨 context 的結構性隔離**」。

**證據強度誠實標註**：arXiv 論文有實驗數據；Vaughan 那篇是個人 blog 且夾帶書籍推廣，查證明確回報「**No empirical data or experiments presented — this is pattern documentation, not research**」。「跨分佈優於同家族」無量化對照。

> **📌 查證誤差一則**（記錄以免日後誤引）：先前流程中出現的逐字片語「architecturally incapable of neutrality」**無法在原文查證到**，疑為概括而非原文用字。引用時請改用上方已逐字確認的句子。另 Builder model 名稱應為 `Codex CLI / codex-spark / gpt-5.4`。

#### R2. 🟢 零成本可落地：驗收的 session 衛生（同軸線，不需第二家廠牌）

跨廠牌成本高（我們未必有第二家），但 Vaughan 與 Anthropic 官方 best-practices 都指出**另一個獨立機制，成本近乎為零**：

- **Critic 必須在無 build 階段歷史的 fresh session 執行**，只餵 spec + 測試 + diff
- **修正後重新驗收必須另起新 session**，禁止沿用同一 session

官方 best-practices（<https://code.claude.com/docs/en/best-practices>）的理由更根本——獨立性來自**推理過程的可見性**，reviewer「sees only the diff and the criteria you give it, **not the reasoning that produced the change**」。

**推論**：即使實作與驗收用同一顆 model，只要驗收跑在 fresh context 且只看 diff + 準則，**就已取得多數獨立性收益**；反之，用更強的 model 卻把整段實作對話餵給它，偏誤依然存在。**我們的規則對了但理由歪了，而歪掉的理由會導出錯誤的簡化**（例如「同 model 就不必隔離 context」）。

#### R3. 🔴 機制 1 的 `exit 1` 若掛成 hook 會**完全失效**

**來源**：Claude Code Hooks 官方文件 <https://code.claude.com/docs/en/hooks>

`wf-state.sh` 非法轉移用 `exit 1`。官方明載**只有 `exit 2` 是 blocking**；「Any other exit code doesn't block on its own for most hook events」——exit 1 配非 JSON stdout 會被當成 **non-blocking error，動作照跑**，只在 transcript 印一行錯誤。

**這推翻了「exit 1 = 拒絕」的假設。** 目前 `wf-state.sh` 是被當一般 CLI 呼叫、由 skill prompt 自行判讀退出碼——**那是機率性的**，模型可以無視 exit code 繼續走。這正是 hook 要解決的問題本身。

**另兩處修正**：
- **「exit 2 絕對阻擋」的表述要收窄**：`PermissionRequest` 事件「Exit code 2 isn't honored」，須改用 `decision` 物件；`PermissionDenied`、`Notification` 等事件的 exit code 亦被忽略。正確表述是「exit 2 **在可阻擋事件清單上**不可被 JSON 覆寫，清單外完全無效」。
- **多 hook 不會短路**：所有 matching hook 平行跑完才合併，**deny 不會阻止 sibling hook 的副作用**。原文直接警告「Don't rely on one hook's deny to suppress side effects in another hook」。

#### R4. 🟢 我們沒用到的 hook 事件（機制 2、7、8 的現成升級路徑）

gdw 目前只用 `PreToolUse`。官方尚有：

| 事件 | exit 2 的效果 | 對應我們的缺口 |
|:---|:---|:---|
| `Stop` | 阻止 Claude 停止，繼續對話 | 棘輪只防「未確認往前衝」，**沒防「stage 中途擅自收工」** |
| `SubagentStart` | 依 **agent type** 接收啟動上下文 | 純觀察型事件；**exit 2 無法阻斷啟動**（見下方實查校正） |
| `TaskCompleted` | 阻止任務被標記完成 | 機制 8「回報不等於事實」的**事前阻擋**版（現行是事後 `git log` 偵測） |
| `TeammateIdle` | 把要偷懶的 agent 叫回去 | — |

> 🔍 **實查校正（2026-10-23 · 順位 5 落地查證）**：
> 官方文件與社群實證指出，`SubagentStart` 屬於純觀察型（informational/contextual）事件，觸發於子進程啟動當下；其 exit 2 狀態碼或 JSON deny 決策會被 Claude Code runtime 忽略，**無法阻止 subagent 建立與執行**。
> 若將守衛改掛到 `SubagentStart`，將導致 STAGE 5 防線全面失效。因此**正式否決「改掛 SubagentStart」的提案**，堅守 `PreToolUse(Agent)` 作為唯一且確定性的阻斷點。
> 同時，針對 R3「退出碼與 fail-open」隱患，於 `.claude/settings.json` 為所有 PreToolUse 守衛加上 `"onFailure": "block"`，當 hook crash 或以非零碼退出時強制 fail-closed，完成確定性防禦閉環（Issue #220）。

**⚠️ Stop hook 的逃生閥**：官方明載 Stop hook **連擋 8 次即被強制覆寫**，且須自行處理 `stop_hook_active` 否則無限迴圈。這反向驗證了我們走 shell 狀態機 + 檔案旗標的選型（天然免疫），但也說明**確定性 gate 必須有逃生閥**。

#### R5. 🔴 機制 4：我們的 worktree 隔離**不是可執行的斷言**

**來源**：Claude Code worktree 官方文件 <https://code.claude.com/docs/en/worktrees>

**我們現在**：STAGE 1 起每個 workflow 一個 worktree、state 檔存各自 worktree——**這只是把檔案分開放**。git worktree 本身對 `git -C ../main`、`cd ../main && ...`、`GIT_WORK_TREE=` **毫無防禦**。

**官方作法是執行期攔截**，四道檢查且 **fail-closed**：檔案編輯、指令工作目錄、git 重導向、**指令形狀**（無法靜態驗證的 brace expansion／unquoted heredoc 即使不含 git 也一律拒絕，且 "You can't turn this check off"）。隔離**自動繼承**到所有 subagent 與背景 session。

**對我們的衝擊**：任何 agent 只要 `cd` 出去就能踩到別的 workflow 的 state 檔——**這正是 `wf-state.sh` 的原子寫入與 schema 校驗擋不到的攻擊面**：它保護單一檔案的完整性，不保護「你根本不該碰這個檔案」。

**⚠️ 一個反直覺的事實**：worktree **並非全隔離**——`.git`、project-scope plugins、permission 核准（寫回主 checkout 的 `.claude/settings.local.json`）三者是**共享**的。

#### R6. 機制 7 的定位該升格

gdw 把 PreToolUse hook 當成 Gap 2.6 的**點狀補丁**（擋一個已知的錯誤行為）。官方在同一位置做的是**面狀的不變量強制**（定義 session 級別的不變量，其餘皆拒）。

**差別在於**：前者要**窮舉壞行為**，後者只要**定義好行為的邊界**。這是設計層級的差異——值得把機制 7 從 workaround 升格為機制骨幹。

#### 🔴 R7. Gap 2.6 的 hook 用了**無效的 exit code**（2026-08-16 修訂版）

> **⚠️ 本節初版結論有誤，已於同日更正。** 初版寫「hook 在本 repo 不存在、Gap 2.6 防護失效」——
> 那是**只查了當前分支**得出的錯誤結論。完整查證後的事實見下。

**事實澄清**：`wf-guard-stage-check.sh` **存在且已 commit**（`56efe3b` 新增、`cf2d784`、`14236b2` 修正）。

```
main 分支                      → HAS（檔案存在）
docs/202607/update-brainstorm  → MISSING（本 docs 分支從 c1cd3d3 分出，晚於 hook commit 的分支點之前）
```

**先前「檔案不存在」的觀察是真的，但推論錯了**——不是「從未落地」，而是**當前分支沒有**。Gap 2.6 在 `main` 上正常存在。

**🔴 但實查原始碼後發現一個真實缺陷**，且正是 R3 指出的問題：

```python
# .claude/hooks/wf-guard-stage-check.sh（main 分支，2026-08-16 歷史行號；2026-12-20 HEAD=cc5e7e0 現位於 :112, 128）
sys.exit(1)   # 第 111 行：stage 未推進時的阻擋路徑
sys.exit(1)   # 第 126 行：同上
```

依官方 hooks 文件，**`exit 1` 不是 blocking**——「Any other exit code doesn't block on its own for most hook events」，會被當成 non-blocking error，**動作照跑**，只在 transcript 印一行錯誤。要真正阻擋 `PreToolUse` 必須是 **`exit 2`**，或輸出 `permissionDecision: "deny"` 的 JSON。

**結論**：Gap 2.6 的 hook **有被呼叫、也有偵測到違規、但攔不住**。§4 Gap 2.6 方案 C 寫的「**阻擋該次呼叫**」與其「執行者是 harness 而非 LLM，這是唯一想繞也繞不過的層級」——**設計意圖正確，但實作沒有達成**：exit 1 的實際效果是印一行錯誤然後放行。

**這是目前查到唯一命中真實程式碼的缺陷**，修法極小：把兩處 `sys.exit(1)` 改為 `sys.exit(2)`，並驗證 stderr 訊息仍會回饋給模型。

> 📌 **已登記**：本缺陷已列為文件開頭的 **BUG-1**，狀態 ✅ 已修（2026-08-17）。
> 該區塊只收「已實查確認、命中真實程式碼」的缺陷，與提案類項目分開管理。

> 📌 **雙重教訓**：
> 1. **實查證據必須綁定「在哪個分支／工作區查的」**——同一個 `ls` 在不同分支給出相反答案。
> 2. **「有 hook」不等於「擋得住」**——這正是本文件反覆強調的 Guide vs Sensor：
>    寫了 hook 但用錯 exit code，它就退化成一個只會印錯誤訊息的 Guide。

### 3.6 第三輪查證：32 項全數完成（2026-08-16）

> **本輪補完最後 19 項**（Tier 3 工具與論文）。結果：**19/19 全數查證成功、零淘汰**，
> 其中 **5 項 REVISES、5 項 NEW_LEARNABLE、9 項 CORROBORATES**。
> **至此第一輪 32 項候選全部查證完畢**（8 + 13 + 19 = 40 筆，含跨輪重複與 recheck）。
>
> ⚠️ **兩處作者歸屬需更正**（見下方各項標註）——這正是逐項查證的價值，搜尋階段的歸屬有兩筆是錯的。

#### R8. 🔴 退回路徑該是「一等公民」，三值裁決優於二值（BMAD-METHOD） — ✅ 已完成（2026-11-22，Issue #255 / PR #256；「退回須產出更新後的 plan」於 2026-12-12 以 Issue #271 / PR #272 補上，實作為計畫雜湊閘門，未綁定計畫者豁免）

**來源**：<https://docs.bmad-method.org/reference/workflow-map/>（BMad Code, LLC）

**兩個我們轉移表缺的東西**：

1. **退回是具名的一條邊**：`bmad-correct-course` 是明確入口，輸入是 mid-sprint 重大變更，**輸出必須是「更新後的 plan」**才能轉移。我們的 `3→2` 退回雖在轉移表上，但實務上驗收失敗常靠人手動改 state 或重跑——**機制 1 的保證在最需要時被繞過**。
2. **三值裁決 `PASS / CONCERNS / FAIL`**：我們機制 2 是布林（`awaiting_confirmation`）、機制 6 驗收也是通過／不通過。`CONCERNS` 多出的語意是「**可前進但留下未結案項**」——二值制下這級問題只能假裝 PASS（問題消失）或判 FAIL（流程停擺）。

**🔴 但它同時強力反向佐證我們**：BMM 的狀態機是 **markdown 指令驅動、非程式強制**。查證找到兩個實證失敗：Issue #1015（code-review 標 story done 卻沒同步 `sprint-status.yaml`，修法只是在指令加一句話）、Issue #1930（correct-course 改寫已完成的 story）。

> **要學的是它的拓樸（退回邊、三值裁決），絕不是它的執行方式（把狀態機寫在 markdown 裡）。**

#### R9. 🔴 稽核對象該是「系統側錄的軌跡」，不是 agent 自述（Container Use） — ✅ 已完成（2026-12-06，Issue #257 / PR #258；涵蓋 subagent `Bash` 側錄與 STAGE 2 verifier canary 對照，gemini 委派端與 `workflow-parallel.md` 隔離 worktree 不在側錄範圍）

**來源**：<https://github.com/dagger/container-use>（Dagger）

官方措辭精準：記錄的是「complete command history and logs of what agents **actually did, not just what they claim**」。

**與機制 8 的層級差異**：

| | gdw 機制 8 | Container Use |
|:---|:---|:---|
| 形式 | **紀律**（skill 文字要求主對話親自 `git log`） | **基礎設施**（runtime 在容器邊界自動側錄） |
| 驗證對象 | 結果狀態（commit 有沒有、檔案改了沒） | **過程**（跑了什麼指令、試了什麼、失敗了什麼） |
| 可靠度 | 靠模型記得遵守 | 想不記錄也做不到 |

**這是「不可繞過」對上「應該遵守」的差別**——Linus 意義上的好品味：把需要靠自律的特殊情況，改成結構上不存在的情況。

**最小改法不是引入 Dagger**（容器隔離對單人 Flutter package 是過度工程），而是：**子 agent 的 bash 執行記錄自動落成 append-only dev log 存在該 worktree，驗收時讀那份檔而非讀回報文字**。我們的 worktree 已經是現成的掛載點——**基礎設施已備，只差用途**。

#### R10. 🔴 同 session 自審才是根因，不是模型太便宜（ASDLC）

**來源**：<https://asdlc.io/patterns/adversarial-code-review/>
**⚠️ 作者更正**：實為 **Ville Takanen**（`github.com/villetakanen/asdlc-io`），**非**搜尋階段標示的 Claudio Lassala。因歸屬有誤，本項判定為 `PLAUSIBLE` 而非 `CONFIRMED`。

原文核心句：「If the same computational session writes and reviews code, the 'review' provides **minimal independent validation**」。解法是 **Phase 2 Context Swap**——關掉當前 session、開新 session，只餵 Spec + diff，**不餵 Builder 的推理過程**。

**這與 R1／R2 匯流成同一結論**（第三份獨立來源）：即使 model 等級足夠，**同 session 自審仍會 echo-chamber**。

**另兩項可直接吸收**：
- **Moderator 的結構性職責分離**：parallel critics 為 **read-only**，唯一有 write 權限的是 Moderator。比純 fan-out 多一層去重與 alert fatigue 防護。
- 🔴 **「LLMs are statistically predisposed to underweight negation」**——以 `DO NOT` 表達的約束是最弱環節。**這對我們的 prompt 措辭有直接影響**：約束該寫成正向斷言 + 機械檢查（`wf-state.sh` 的 exit code 正是正解），而非靠 prompt 裡的禁止句。

#### R11. 🟢 把「驗證」從人治升級為資料結構（三份來源匯流）

這三項指向同一個可落地的改法，且**完全貼合我們既有形狀**：

**(a) Falsifiable claims**（Patrick Hughes · <https://bmdpat.com/blog/ai-agent-claims-done-verify-2026>）
五種 claim type 是**封閉集合**，agent 只能說「file X contains Y」這種**一 grep 就見真章**的話，無法用模糊語言蒙混。
> 真正該學的是 claim type 的**封閉性**——不是「請 agent 附上證據」（那還是散文），而是「**只能說這五種話**」。這正對應本專案 style guide 推的 `sealed class` + 窮盡式 `switch`。

**(b) Delegation receipts**（Rel(AI)Build · <https://arxiv.org/html/2606.26924v1>）
論文的 transition guard **不只查順序，還查「交付憑證」**——委派收據必須被記錄、file-writing 的委派必須 `securityScan.status == "clean"` 才能離開該 phase。
> **把紀律降級成資料結構**：我們機制 8 是人治（主對話記得去查），論文把它變成 state 檔上的必要欄位，**缺了就轉不過去**。

**(c) `confirmed_by: human|auto`**（Cheng & Cheng · <https://arxiv.org/abs/2604.23049>）
**⚠️ 作者更正**：實為 **Edward Cheng 與 Jeshua Cheng 兩人**（Jeshua Cheng 標註 InquiryOn），搜尋階段的「Stanford」隸屬與 `et al.` 無法由來源證實。

我們的 `awaiting_confirmation` 是布林，`--confirmed` 通過後即消失——**state 檔無法區分「使用者親自確認」與「`autonomous` 級自動放行」**。兩者在事後稽核與交接時看起來完全一樣。最小改動：state 加一欄 `confirmed_by`。

**綜合判斷**：這三項合起來是一條完整的升級路徑，且都是**加欄位 + 加校驗**，與 `wf-state.sh` 既有的 schema 校驗 + 原子寫入是同一套語彙，**不需要新架構**。

#### R12. 🟢 兩個純機械、零推論成本的機制

**(a) 迴圈偵測 `issues_hash`**（alecnielsen · <https://github.com/alecnielsen/adversarial-review>）
> ⚠️ **搜尋階段的描述嚴重低估**：「3 輪硬上限」只是四條停機條件之一且可調。**真正的重點是 `issues_hash` 比對驅動的 circuit breaker**——用「這輪的 issue 集合跟上輪一模一樣」當停機訊號，而非用輪數。另外 Phase 4 **不對稱**：只有 Claude 綜合與改碼，Codex 全程不寫檔，所以是「對稱批評 + 單邊仲裁」，非對稱辯論。

**我們的缺口**：機制 1 管「stage 間能否轉移」、機制 2 管「人有沒有確認」，**兩者都沒處理「同一 stage 內反覆修不好」**。目前 `3→2→3` 打轉只能靠人在暫停點自己察覺。`issues_hash` 相同 N 次即跳閘是純機械判定。
（Rel(AI)Build 亦有對應機制：**auto-fix 迭代上限 3 次即升級人類**，依據是修復效力在 2–3 次後急遽下降。）

**(b) Port 配置**（Uzi · <https://github.com/devflowinc/uzi>）
機制 4 只保證 **state 檔**隔離，但 worktree 裡跑 `flutter run` / example app / test server **仍會撞 port**。這在 N>1 時是必然衝突而非臆想威脅。
最小版本：worktree 建立時從 range 配 port 寫進 state，驗收指令用該變數——**不需要抄它的 tmux 那套**。
> ❌ **刻意不學**：`uzi auto` 自動按 Enter 過 trust prompt，方向上直接牴觸機制 2（暫停棘輪）與機制 3（`pause_level`）。

#### R13. CORROBORATES 九項（歸納，不逐項展開）

Spec Kit、Kiro Specs、Agent OS、Vibe Kanban、Claude Squad、Stately Agent (XState)、Claude Code Spec Workflow、Ralph (wiggumdev)、Vibe Engineering。

**歸納結論**：這九項全數佐證我們的骨架，**但沒有一項的執行層比我們硬**——多數把階段順序寫在 markdown 或靠使用者不下指令來達成暫停（Claude Code Spec Workflow 是機制 2 的明確反例）。**Stately Agent (XState)** 是唯一在執行層同構的（in-process guard，模型只能在合法轉移中選擇），只是層級不同（in-process vs shell + state 檔）。（**2026-12-20 註**：本節 9 項為純名稱歸納，無 URL；維持靜態佐證清單，不另展開個別上游追蹤。）

### 4. Linus 式總評

> **這批工作流有一個共同的誠實之處：沒有一個人宣稱自己解決了「讓 LLM 可靠」這件事。**
> Huntley 說他的方法「deterministically bad」，Beck 在抓 agent 刪測試，Hashimoto 拒絕
> ship 看不懂的 code，Böckeler 直說機率性 sensor 不可靠。**全都在講同一件事：
> 模型不可信，所以把可靠性放到模型外面。**
>
> `gen-dev-workflow` 的 `wf-state.sh` + hook 攔截走的正是這條路，而且**走得比多數人遠**——
> 上表七項機制中，只有 Böckeler 明確主張「必須是計算式（確定性）控制」，
> 其他人的約束大多仍停留在文件與人工盯場。
>
> **但別自滿：** 這也意味著我們承擔了別人沒有的複雜度。Steinberger 的批評必須留在文件裡
> 當作反面壓力——**每次要往 SKILL.md 加一條規則時，先問這條是 Guide 還是 Sensor。
> 如果是 Guide，它大概率會被忽略，那就不值得加。**

---

## 🟠 第四部分：SKILL.md 拆分後的待辦（2026-08-25 · 由 Issue #142 整併）

> **背景**：`SKILL.md` 從 1017 行拆為 209 行主檔 + 8 份 `references/`（PR #141）。
> 拆分本體與四類斷裂（交叉指涉／歸屬錯置／語意遺失／速查漏步驟）已完成，
> 拆分殘留四項（STAGE 5 攔截後果、STAGE 6 同步範圍、batch `--pause-level`、
> context 區間寫法）亦已修（`8e2063e`）。
>
> 以下兩項是查找途中發現的**既有設計缺口**，非拆分造成。
> 原為 Issue #143／#144，已整併回 Issue #142 統一追蹤。
> **§W1 已於 2026-08-26 解決（`2929e2b`）；§W2 已於 2026-08-30 實查重新定性為 ⏸ 降級待命（Issue #152）**
> ——原描述與 hook 實際程式碼脫節，剩餘缺口收斂為「非 git 位置寫入偵測不到」，
> 且該委派路徑實際使用量趨近於零，附重啟條件見該節。

### §W1. quick→sequence 升級缺少分支與未 commit 變更的遷移步驟 — ✅ 已解決（2026-08-26，採方案 B）

> `references/execution-modes.md:33` 對升級只寫「將 Root 中未 commit 的變更帶入新工作區」，
> 沒有定義**怎麼帶**。而 `wf-state.sh upgrade` 只改 state JSON（`mode`→sequence、`stage`→2），
> **完全不碰 git**——所以 state 會顯示「已升級」，工作區卻可能根本沒建成。

**實測確認的兩個硬阻礙**（2026-08-25 於暫存 repo 重現）：

| 照文件執行 | 結果 |
|:---|:---|
| `git worktree add -b <branch> <path>`（沿用 gen-dev-worktree 的帶 `-b` 寫法） | `fatal: a branch named '...' already exists` |
| `git worktree add <path> <branch>`（去掉 `-b`） | `fatal: '...' is already used by worktree at '<原 repo>'` |

**兩種寫法都 fatal**——quick 模式直接在原 repo checkout 該分支，分支既存在又被佔用。
且 `git worktree add` 不搬未 commit／已 staged／未追蹤的變更，即使建成也會把做到一半的工作留在原地。

**已實測可行的步驟**（關鍵是文件漏掉的第 2 步）：

```bash
# 1. 未 commit 變更打成 WIP commit（不用 stash——stash 是 repo 層級，跨 worktree 易混淆；
#    commit 跟著分支走，切過去自然帶到）
git add -A && git commit -m "WIP: quick 升級前保存"

# 2. 🔴 原 repo 切離該分支——文件漏掉這步，是唯一的失敗點
git checkout main

# 3. 為既存分支建 worktree（不帶 -b）
git worktree add .claude/worktrees/<repo>-<slug> <branch>

# 4. state 升級 + 搬移
wf-state.sh upgrade <state 檔>
mkdir -p <worktree>/.claude/workflow-state
wf-state.sh promote <state 檔> --branch <branch> --dest <worktree>/.claude/workflow-state

# 5. cd 進 worktree，接 STAGE 2
```

實測結果：worktree 內含已 commit 與原未 commit 的內容、untracked 檔也在；
state 檔 `mode=sequence stage=2`，原 repo 的已由 `promote` 刪除。

**但先問三個鐵律問題再決定要不要補**：

1. **真實問題？** 部分——觸發條件只有「以為是小修正、動手發現不是」。實查 git 歷史與
   state 目錄，**本 repo 至今無任何升級發生過的痕跡**。
2. **更簡單的方法？** 有。撞到時 `git stash` 或 WIP commit → 走完整流程從 `origin/main`
   拉新 worktree → 取回變更，三行指令，比修好 `upgrade` 便宜。
3. **會破壞什麼？** 補文件不會。但要注意這條路徑**繞過 STAGE 0a/0b**——升級的理由通常是
   「發現需要設計判斷」，直接接 STAGE 2 等於在沒有 spec/plan 的情況下做一件已知需要計畫的事。

**兩個候選方案**：

- **A. 補齊步驟** — 把上述實測過的五步寫進 `execution-modes.md`，並補失敗回復規則
  （搬到一半失敗時如何還原）。附帶還要定義 `promote` 對 branch-scoped state 的
  遷移來源／呼叫順序／目標路徑／來源刪除（目前文件只寫 pending 檔用法，
  但實作接受任何通過 schema 校驗的檔案）。
- **B. 移除 `upgrade`** — 文件改為「quick 中途發現超出範圍 → 停下、WIP commit、
  走完整流程重新開始」，並拿掉 `wf-state.sh upgrade` 指令。
  理由是 Linus 判準：`upgrade` 是為「不浪費已做的工作」長出的特殊情況，
  但場景罕見、實作是壞的、繞過成本只有三行指令——**消滅特殊情況比修好它更有價值**。

**⚠️ 附帶發現（比上述更該先做）**：`command-cheatsheet.md` 列了所有指令，卻**沒有任何一列
說明升級怎麼觸發**。實際設計是「無使用者指令——由 Claude 判斷超標後停下提議，或使用者
直接口頭要求」，但這件事只藏在 `execution-modes.md:33` 的一句話裡。
**先讓人知道它怎麼被觸發，才輪得到它怎麼執行。**

**Effort**：A 低（純文件）／B 低（刪指令 + 改文件）｜**價值**：⭐⭐（觸發機率低）

> **✅ 決議（2026-08-26 · commit `2929e2b`）：採方案 B，並一併補上附帶發現。**
>
> - `wf-state.sh` 的 `upgrade` 子命令、用法說明、`state-machine.md` 的表格列全數移除
> - `execution-modes.md` 改為「**超出範圍時收工重來**」：WIP commit 或 stash → 照 STAGE 1 從
>   `origin/main` 建新 worktree → 在新工作區 cherry-pick／stash pop → 刪掉 quick 的 state 檔。
>   並就地記下「為什麼不做就地升級」（兩種 worktree 寫法皆 fatal、不搬未 commit 變更、
>   落在 STAGE 2 等於跳過 0a/0b），避免日後有人重新推導一次
> - `command-cheatsheet.md` 補上它從來沒有的那一列：**這件事怎麼觸發**——沒有指令，
>   由 Claude 判斷後停下提議，或使用者直接口頭要求
>
> 選 B 不選 A 的理由：A 是把一條沒人走、走了也不該走的路修平；B 是承認這條路不該存在。
> 繞過成本只有三行指令，而 `upgrade` 是為「不浪費已做的工作」長出的特殊情況——
> **消滅特殊情況比修好它更有價值**。

### §W2. 委派子進程的檔案系統邊界：Sensor 已存在，觀測範圍受限於 git — ⏸ 降級待命（2026-08-30 實查重新定性）

> **標題沿革**：原標題為「~~仍是 Guide 而非 Sensor~~」。2026-08-30 實查後該定性已不精確
> （post 端的 `git status` 差集是確定性 Sensor；pre 端則是自動化 Guide／准入檢查，
> 詳見下方「兩端性質」表），故改為現名。引用本節的舊標題時請注意此變更。
>
> 這是 §3(B) 第 4 項「Guide→Sensor」（`a557dfc` / Issue #134，2026-08-19 完成）的**殘留缺口**，
> 即上表順位 6 標注的「**R5 的擴大範圍未做**……該檔檔頭已載明屬另案」——本節就是那個另案。
>
> **🔴 2026-08-30 實查更新（Issue #152）**：本節原以 `⬜ 待辦` 描述的「現況」與
> `wf-guard-delegate-cwd.sh`（390 行）實際程式碼嚴重脫節——原文寫於 2026-08-25，
> 而該 hook 落地後歷經 `a557dfc` → `36a5996` → `3411455` 三次演進，文件未同步。
> 下方現況表與候選方案表均已依實際程式碼重寫。

**現況**（2026-08-30 逐行核對 `.claude/hooks/wf-guard-delegate-cwd.sh`）：

透過 `mcp__gemini-cli__ask-gemini` 委派的子進程具備寫檔、跑 shell、`git commit` 能力。
限制它的手段**不只是** prompt 裡的文字——`wf-guard-delegate-cwd.sh` 已註冊於
`.claude/settings.local.json`（該檔為 gitignore 的本機設定，行號隨機器而異；
2026-08-30 於本機實查為 `:252,272`）的 `PreToolUse` / `PostToolUse`
（matcher `mcp__gemini-cli__ask-gemini`），在工具呼叫層攔截：

> **📌 2026-12-20 實況對位（`HEAD=cc5e7e0`）**：自 B3（`2026-10-15`，PR #203）後，所有工作流 guard hooks 已搬入進版控的 **`.claude/settings.json`**（`78` 行，共 `7` 條 handler 註冊），**`.claude/settings.local.json`**（`24` 行）僅保留 `cbm-reindex-on-pr.sh`；另 **`.agents/hooks.json`**（`38` 行）目前僅存 `cbm-reindex-on-sync` 與 `wf-guard-stage-check` 共 `2` 條，尚缺 3 支護欄腳本共 4 條 handler（`wf-guard-delegate-cwd.sh` pre/post、`wf-guard-worktree-freeze.py`、`guard-dangerous-bash.py`；`wf-dev-log.sh` 2 條依 `delegation-and-parallel.md:61` 屬刻意僅掛 Claude Code），列為 `Drift-2` / `G5` 待修。另 `wf-state.sh` 現已演進為 **`578` 行**。

| 端 | 實際行為 | 缺口 |
|:---|:---|:---|
| pre | `run_pre()` 比對派發 prompt 是否含目標 worktree 絕對路徑，不符即 `sys.exit(2)`——**對派發者失誤具實際阻擋力**（BUG-1 的 exit code 教訓已內化，程式碼內有註解標記）。另有 P-1～P-6 六道 false-positive 防護：payload 解析失敗、非委派工具、不在 worktree、無 state 檔、branch 對不上、stage 非 2，任一命中即放行 | 只比對**派發意圖**（prompt 寫了哪個目錄）。**對子進程的約束仍是 prompt 文字，子進程可忽略**——故此端是自動化 Guide，不是 Sensor |
| post | `take_status()` 以 `git status --porcelain` 差集偵測目標 worktree 以外的寫入與新增 commit，命中則告警並寫入 `cwd-violations.log` | 只涵蓋主 repo 與已知 worktree，**寫到非 git 位置偵測不到**；只告警不阻斷 |

原文宣稱的三項缺口，逐項核對如下（**一項不成立、一項半成立、一項成立但非疏漏**）：

- 「pre 檢查的是**字串**，不是實際能寫到哪」→ **成立**（這點原文沒說錯）：
  `run_pre()` 判斷的確實是 `target not in prompt`，管不到子進程實際往哪寫。
  但**它擋的對象是派發者而非子進程**，在這個定位上是確定性的。
  另需澄清：post 端比對路徑的 `is_allowed()` 兩側都 `os.path.realpath`，
  防 symlink 與 `..` 繞過，並以路徑分隔符為界避免 `/x/.pub-cache-evil`
  被 `/x/.pub-cache` 誤判命中——**該防護屬 post 端，不是 pre 端**，勿混為一談。
- 「限制手段是 prompt 裡的一段文字，沒有強制力」→ **對子進程而言仍成立**，但對**派發者**
  不成立：`PreToolUse` 的 `exit 2` 確定性攔截「派發時未寫對目錄」這個失誤，與子進程是否
  「願意讀 prompt」無關。換言之，這一層擋的是派發者的手滑，不是子進程的違規。
- 「post 只告警不阻斷」→ **屬實，但為刻意設計**（程式碼標記 `U-1`）：PostToolUse
  觸發時動作已完成，回捲無意義。這是機制的正確取捨，不是疏漏。

另有原文未記載的既有防護：`whitelist_roots()` 動態解析 git 內部目錄、`PUB_CACHE`、
Flutter/Dart SDK 根（由 `which` 反解，相容 fvm）與 `TMPDIR`，**優先動態解析、並保留
`~/.pub-cache`／`~/fvm`／`/tmp` 等 fallback**（設計原則見 `docs/features/2026-08-19-delegation-cwd-sensor.md:114`：
以解析出的實際路徑為準，fallback 僅在解析不到時兜底）；
`diff_entries()` 只回報 after 新增項，委派前既有的 dirty 檔不算越界（P-9）；
整體 fail-open（P-11），hook 自身壞掉不連帶卡死 workflow。
純函式已有測試 `.claude/hooks/tests/test_delegate_cwd_logic.py`。

**剩餘的真實缺口**：**所有未被「委派前後兩次 `git status` 取樣」呈現的檔案系統活動**。
這不只是「寫到非 git 位置」一種形狀，至少還包括：

- **短暫寫入**：委派期間在目標 worktree 外建檔又於 PostToolUse 前刪除，前後取樣無差異
- **巢狀 repository／submodule 內部**：其內容不呈現在父 repo 的 `status` 中
- **`.gitignore` 忽略的檔案**：`take_status()` 用 `--untracked-files=normal` 而**未帶 `--ignored`**，
  被忽略的檔案不進快照也不進 `diff_entries()`。此為**刻意設計**（程式碼標記 `P-10`）——
  否則 build 產物與快取會把告警淹沒——但代價是這類寫入確實看不見
- **非 git 位置**：其他專案、家目錄普通檔

三者同源——皆為以 `git status` 差集為觀測基底的固有天花板，非實作疏失。

用 Böckeler 的框架講（§2.6）：本節標題「Guide 而非 Sensor」的定性**部分已不成立，但不能反向over-claim**。
**兩端的性質不同，必須分開講**：

| 端 | 性質 | 理由 |
|:---|:---|:---|
| pre | **自動化 Guide／准入檢查**（非 Sensor） | `run_pre()` 只判斷 `target not in prompt`，確定性攔截的是**派發者寫錯目錄**這個失誤。它約束子進程的手段仍是 prompt 文字，**子進程大可忽略該文字往別處寫**——這一層的強制力沒有變 |
| post | **Sensor** | `git status` 差集是動手後的計算式偵測，不依賴子進程配合 |

所以準確的說法是：**Sensor 已存在於 post 端，但觀測範圍受限於 git；pre 端則是把原本的人工紀律升級成自動化准入檢查**。
缺的不是「把 Guide 升級成 Sensor」（§4 第 4 項，已於 `a557dfc` 完成該項所指的 hook 攔截），
而是「把既有 Sensor 的觀測基底從 git 擴大到檔案系統」，那是性質不同、成本高一個量級的另一件事。

**候選方案的實查判定**（2026-08-30）：

| 候選方案 | 判定 | 依據 |
|:---|:---|:---|
| pre 端對正規化絕對路徑做強制校驗 | ✅ **已實作** | `is_allowed()` 雙側 `os.path.realpath` 比對 |
| 容器隔離（Dagger／Container Use） | ❌ 出局（**成本**，非能力不足） | 技術上做得到 fs 邊界，但對單人 Flutter package 過度工程——本文件先前已如此評估 |
| 專用受限使用者 + 檔案系統權限 | ❌ 出局（**成本**，非能力不足） | 技術上做得到，但需改動系統層帳號，遠超問題嚴重度 |
| 受限掛載點 | ❌ 出局（**成本**，非能力不足） | 同上 |
| 限制寫入型委派，只允許唯讀分析 | ⏸ 保留 | 唯一完全落在專案內且確定有效，但會實質閹割 STAGE 2 委派能力 |

覆蓋非 git 位置需 fs-level 觀察。`docs/plans/2026-08-19-delegation-cwd-sensor.md:148`
在原始實作時已界定此範圍：「要涵蓋任意檔案系統寫入，需要 fs-level 觀察
（fswatch／eBPF／FUSE），成本與誤判率都遠高於本次範圍，屬另案。」
macOS 另有 `/usr/bin/sandbox-exec`，是**目前環境可見、且不需改動本 repo 以外系統層設定**的
fs 層限制候選（上表三個 ❌ 項技術上同樣做得到，差別在採用成本），但 MCP server 於
`~/.claude.json` 以 `npx -y gemini-mcp-tool` 啟動（`"env": {}`）——**那是全域設定，
不在本 repo 內**，改它會影響所有專案而非僅此 repo，超出本專案可控範圍。

**實用性判準**（Linus 第三條：解決真實存在的問題）：

| 指標 | 實測值（2026-08-30） |
|:---|:---|
| `mcp__gemini-cli__ask-gemini` 累計呼叫 | **2 次**（`~/.claude.json` 的 `skillUsage`） |
| `gemini` CLI | **未安裝**（`which gemini` → not found；本機僅有 `agy`） |
| `cwd-violations.log` | **從未產生**（全 repo `find` 零命中） |

此委派路徑的實際使用量趨近於零。為零使用量的路徑補強安全邊界，**複雜度與嚴重度不匹配**——
這正是「解決想像中的威脅」而非真實問題。故由 `⬜ 待辦` 降為 `⏸ 降級待命`。

**重啟條件**（滿足任一即重新評估）：

1. 委派使用量顯著上升（`cwd-violations.log` 開始產生紀錄，或 `ask-gemini` 成為常態工具）
2. MCP server 設定移入專案內（屆時 `sandbox-exec` 或等價方案落在可控範圍）
3. 出現實際的越界事故

**刻意不做**：在 prompt 裡再加一段沒有強制力的文字——那正是本項批評的對象。
也不改現有三條委派紀律的措辭（作為 Guide 仍有價值，只是不能當作邊界）。

**Effort**：中～高（依方案而定）｜**價值**：⭐⭐（安全強度，不影響日常執行；因使用量趨近於零，價值由 ⭐⭐⭐ 下修）

> **⚠️ 兩項都不影響正常流程執行**（2026-08-25 實查）：
> ~~§W1 只在「quick 中途超標」時觸發，本 repo 至今未發生~~（已於 2026-08-26 解決）；
> §W2 是安全強度不足而非功能故障，委派本身正常運作，hook 也確實掛著。
> 兩者皆非阻擋項，可依實際需要排程。

---

## 🟠 第四部分之二：拆分殘留的交叉指涉與 effort 斷裂（2026-09-13 · orchestration 框架調研副產物）

> **由來**：一輪「GitHub 知名 orchestration 框架 × gen-dev-workflow 機制比對」調研
> （6 框架並行 + 收斂：LangGraph / CrewAI / AutoGen-AG2 / OpenHands+SWE-agent /
> Claude-Flow 系 worktree orchestrator / Temporal+DBOS 耐久執行引擎）。
>
> **調研的主結論是「無機制可搬」**——10 個候選項中 3 個 recommend，而三者**全部是本專案既有
> 設計的接線鬆脫，不是外部移植**；28 項明確排除（含容器隔離、checkpointer 資料庫、
> LLM 決定路由、deterministic replay、StuckDetector 等）。本節只記錄那三項待辦，
> 調研本體的框架比對矩陣與「基準優勢八項」不在此展開（非本檔主題）。
>
> **三項皆為 SKILL.md 拆分（PR #141）的殘留**，與 §W1／§W2 的「既有設計缺口」性質不同，
> 故另立一節而非續編 §W 序列的語意——但編號仍沿用 §W 以維持單一序列。
>
> ✅ **狀態欄紀律已履行**：本節三項記錄時均標 `⬜ 待辦`，待 **PR #165 實際合併
> （2026-09-13 · merge `cde203e`）後才回寫 `✅ 已解決`**——本檔已有四次「標為待辦／
> 實際已完成」或「標為完成／實際只做一半」的漂移紀錄（§D6 / §P8 / §P19 / §D4，
> 見 features-brainstorm），未合併就標完成會製造第五次。三項的實作 commit 為
> `3fdd968`（修正本體）與 `aaa87a2`（本節記錄），另含 review 階段的
> `f44bcf0` / `70c72bf` / `659008d` / `8d8ba5a`。

### §W3. `delegation-and-parallel.md:4` 的交叉指涉指向不存在的小節 — ✅ 已解決（2026-09-13 · PR #165）

**問題**：該檔引言宣稱「高頻查閱的『推論等級表』4 行**已內嵌在主檔的「Model 與委派策略」小節**」。
實查 `SKILL.md` 六個標題（`:13` / `:19` / `:30` / `:156` / `:174` / `:204`）**無此小節**，
且全檔無 `effort` 字樣。那個「Model 與委派策略」標題實際位於 **本檔自己的 `:6`**
——它把自己的小節名當成主檔的小節名來引用。

**研判為拆分殘留**：等級表原在 1017 行的單體 SKILL.md 內，拆分後整段搬進 reference（連同標題），
這句交叉指涉未跟著修，於是變成「宣稱主檔有一個其實搬到自己身上的小節」。

**危害有界但會自我延續**：
- 正確的等級表就在同檔往下 8 行（`:12`），且 `SKILL.md:212` 的 References 索引獨立運作
  並指向本檔，所以讀者走不進死路——**這不是可及性問題**。
- 真正的成本是**誤導下一次修改**：讀到「已內嵌在主檔」的維護者可能認為那是既定設計，
  於是在主檔真的補一個小節——而那會逆轉「1017 行 → 約 200 行主檔」的拆分決定，
  去解一個不存在的問題。
- 次要成本：引言首段就有指向不存在位置的交叉指涉，會讓讀者對該檔後續**真正吃重的**
  斷言（effort 必須顯式帶入、retry ladder、不委派硬規則）一併打折。

**修法**：砍掉前半句，把「推論等級表」併入「本檔收錄」清單並標注為唯一定義處。
不動主檔、不動架構。

**Effort**：trivial ｜ **價值**：⭐⭐（防止未來的逆向改動，非修復當下故障）

### §W4. `execution-modes.md` quick 模式的 reviewer 派發漏帶 `effort` — ✅ 已解決（2026-09-13 · PR #165）

**問題**：`references/execution-modes.md` 的 quick 模式步驟 ③ 寫
`Task("reviewer", "快掃 <branch> diff，單 lens：correctness")`，**未帶 `effort`**。

**實查對照**（確認這是唯一一處真漏的）：

| 檔案 | `Task(...)` 派發點 | 帶 effort |
|:---|:---:|:---:|
| `command-cheatsheet.md` | 12 處 | ✅ 全帶（含 `:31-32` 一處跨行呼叫，`effort` 在續行） |
| `execution-modes.md:22` | 1 處 | ❌ **唯一漏的** |
| `SKILL.md` 主檔 | 0 處（流程圖只寫等級名，無 `Task(...)` 範例） | — |

**實際後果**（這是三項中唯一有行為影響的）：`model` 仍為 `opus`（綁 `reviewer.md` frontmatter，
自動生效），但 `effort` 落回**主對話當下的 session effort**——因 `a6fcd29` 已移除逐 agent 的
`effort:` frontmatter 綁定，改為子 agent 預設繼承 session effort，呼叫端不帶就沒有任何東西
補上 `xhigh`。設計意圖是 `opus` + `xhigh`，實得 `opus` + 不確定值。

**為何此處的降級比別處嚴重**：quick 模式**無 verifier 兩階段驗收**（那是 STAGE 2 的機制）、
不拆任務、主對話直接實作，這次 reviewer 派發是該模式**唯一的品質關卡**，
「不讓同源 model 自審」全靠它撐著。而 lens 已收窄為單一 correctness
（完整流程的 STAGE 3 是多 angle），effort 再落回預設 = **兩層折扣疊在同一個關卡上**。

**修法**：補 `effort: "xhigh"`，並加註「不可省略」與原因。

**Effort**：trivial ｜ **價值**：⭐⭐⭐⭐（唯一有實際行為後果者）

> **📌 2026-12-20 實況對位（B5 後續演進，`HEAD=cc5e7e0`）**：PR #165（`2026-09-13`）當時確曾在 `execution-modes.md` 補上 `effort: "xhigh"`；自 B5（`2026-10-01`，Issue #185 / PR #189）後，`effort:` 已正式寫回 8 個 active `.claude/agents/*.md` frontmatter，因此 `execution-modes.md:25` 與 `command-cheatsheet.md` 的 `Task(...)` 已統一**不再帶 `effort` 參數**（屬設計轉向，非遺漏）。

### §W5. `xhigh` 風險註記已過期，且其建議措施會誘導錯誤降級 — ✅ 已解決（2026-09-13 · PR #165）

**問題**：`delegation-and-parallel.md:27-29` 把 `effort: 'xhigh'` 的 400 錯誤記為
「已知風險（實測案例，**未完全排除**）」，並稱「Claude Code 是否會在帶 `xhigh` 時自動連帶
開啟 thinking，**目前未經驗證**」。**該風險現已查證，定性須改寫**：

| | 原註記的說法 | 查證後的實況 |
|:---|:---|:---|
| 性質 | 未經驗證的風險 | **上游已知 bug**，有兩張 issue 追蹤 |
| API 規則 | 未載明 | `xhigh`/`max` 下 thinking **不可關閉**，`thinking:{type:"disabled"}` 併用一律 400（[官方 effort 文件](https://platform.claude.com/docs/en/build-with-claude/effort)）。故 `xhigh` 本身支援，它要求 thinking 同時開著，是**組合約束** |
| 根因 | 不明 | Claude Code **未把 `alwaysThinkingEnabled: true` 翻譯成對外請求的 `thinking:{type:"adaptive"}`**，session 靜默在無 thinking 狀態下跑（[#79798](https://github.com/anthropics/claude-code/issues/79798)、[#76689](https://github.com/anthropics/claude-code/issues/76689)；後者標題明載「despite alwaysThinkingEnabled: true」） |
| 可否事先排除 | 暗示可驗證後排除 | **不能**——「靜默不送 thinking」正是該 bug 的症狀，**無法從自己的 settings 推斷實際有沒有送出** |

**原註記的第二個問題（比過期更值得修）**：它建議「若某次派發真的撞到這個 400，
**先把該次呼叫的 effort 降到 `high` 復原可用性**」。在知道根因後，降 effort 只是**繞過**
而非修復——真正的修復是確認 thinking 有送出。而該註記同段又禁止「默默把全表降級成 `high`」，
於是形成自我矛盾的指引：**它建議的動作正是它自己禁止的那個動作的第一步**。
實際風險是養成「一遇 reviewer 失敗就先懷疑 effort、順手降級」的習慣，
而降級的後果正是抹掉 STAGE 2/3 要的差異化。

**連帶缺口（retry ladder 未分類失敗）**：此 400 是**基礎設施錯誤**而非 model 能力不足，
且**必然重現**（參數沒變就再撞一次）。現行 retry ladder 對失敗不分類，於是：
撞 400 → 算第 1 次 → 同 tier 重派 → 必然又 400 → 算第 2 次 → 觸發 tier 升級 →
但 planner/reviewer/verifier 已在最高 tier → 走到「停止並等使用者決策」。
**三次派發全部注定失敗，且給出錯誤診斷**（把參數問題診斷成 model 不夠強）。

> **外部佐證（本項是三項中唯一有跨框架收斂支撐的）**：「把暫時性／機械性錯誤與實質任務
> 失敗分開計算」在調研的 6 個框架中有 5 個獨立實作——Temporal `RetryPolicy.NonRetryableErrorTypes`、
> Inngest `NonRetriableError`／`RetryAfterError`、LangGraph `RetryPolicy.retry_on`（預設只重試
> 連線錯誤與 5xx）、SWE-agent `max_requeries`（格式／被擋動作／bash 語法錯誤與成本上限分開算）、
> Restate terminal error。獨立設計的收斂是「該機制承重而非流行」的最強訊號。

**修法**：① 改寫 `:27-29` 為「上游已知 bug + API 組合約束 + 撞到時的正確反應順序」，
明確區分「繞過」與「修復」；② retry ladder 的失敗分析加一條「基礎設施錯誤不計入失敗次數」
（400 effort/thinking 先查 thinking 是否送出、429/5xx/連線中斷同 tier 重派 1 次）；
③ 清單刻意維持極小，**禁止擴寫成投機的暫時性錯誤分類學**——字串比對錯誤訊息終究會誤判，
誤判代價（多一次同 tier 重試）必須小於它解決的問題。

**Effort**：trivial ｜ **價值**：⭐⭐⭐（防止對著參數問題做無效 tier 升級 + 修掉自我矛盾的指引）

> **⚠️ 三項皆為文件層面、不動程式碼**：`wf-state.sh`（421 行〔`2026-09-13` 當時；`2026-12-20 HEAD=cc5e7e0` 現為 `578` 行〕）查 `retry`／`tier`／`升級`
> **零命中**——retry ladder 自始是給 orchestrator 讀的 markdown 指示，**無程式碼落點**，
> 故 §W5 的修法是改規則文字而非加 bash 分支。
> 這也順帶暴露一個結構事實（**本次不修，僅記錄**）：stage 轉移與暫停點棘輪都有
> `wf-state.sh` 的 `exit 1` 硬強制，而 retry ladder 的「最多升級一次」**無任何程式強制**，
> 靠 orchestrator 在 context 裡記帳——context 被摘要壓縮或跨 session 續接時計數可能丟失，
> 且 state schema 無 `retry_count`／`failure_class` 欄位可承接。
> **暫不加欄位**：無實際事故顯示 retry 失控過，而加欄位要同步處理「誰遞增／何時歸零／
> 跨 session 怎麼接」，複雜度超過已知問題的嚴重度。待真的發生「莫名升級到最強仍失敗
> 且事後查不出升級過幾次」才是動工時機。

> 📌 **事實在案補記（2026-10-03 · 詳見 [`docs/orchestration-model-effort-analysis.md`](../architecture/orchestration-model-effort-analysis.md)）**：
> 1. **API 400 根因已由官方規範證實**：Anthropic Messages API 對 **Claude Opus 5 及更晚世代** 施加世代性組合約束（Combination Constraint），當 `output_config.effort` 為 `xhigh` 或 `max` 時嚴格要求 thinking 必須啟用；若在該模型上傳送 `thinking: {type: "disabled"}`，API 必然回傳 `400 output_config.effort 'xhigh' is not supported when thinking is disabled on this model`。
> 2. **上游 Claude Code 追蹤狀態**：Issue [#79798](https://github.com/anthropics/claude-code/issues/79798)（WebSearch 內部請求因 hardcoded thinking disabled 碰撞 session effort 致 400）已於 **v2.1.221 修復 (Fixed)**；而 Issue [#76689](https://github.com/anthropics/claude-code/issues/76689)（使用者手動關閉 thinking 或組織策略停用 extended thinking 時帶 effort xhigh 致 400）**目前仍為 OPEN 狀態**。
> 3. **Subagent Frontmatter 支援度澄清**：上游 Claude Code 官方文件明確支援在 subagent frontmatter 中宣告 `effort:`（`low`/`medium`/`high`/`xhigh`/`max`）。此前 commit `a6fcd29` 移除 subagent frontmatter 的 `effort:` 實為對 400 錯誤根因的**誤診與誤殺 (misattribution)**，誤將 API 組合約束當成 frontmatter 語法缺陷；且因 Claude Code CLI `Agent` tool 並無 `effort` 參數，frontmatter 實為目前唯一可行的宣告式分級途徑。
> 4. **2026-12-20 R1 複查確認**：Issue [#79798](https://github.com/anthropics/claude-code/issues/79798) 維持 **CLOSED**（`closed_at: 2026-08-25`）；Issue [#76689](https://github.com/anthropics/claude-code/issues/76689) 維持 **OPEN**（`updated_at: 2026-08-18`），與 `2026-10-03` 補記狀態完全一致。

---
## 🟤 第五部分：addyosmani/agent-skills 開源 Skill 體系比對 (2026-09-17)

> **來源**：<https://github.com/addyosmani/agent-skills>
> **查證方式**：以 `read_url_content` 讀取 repo README（raw）、以 subagent 研究 skills/、hooks/、
> agents/、references/、commands/ 目錄結構與各 SKILL.md 內容。本地側由另一 subagent
> 平行研究 `.agents/` 下的 27 個核心 skill、hooks.json、rules/ 與 agents/ 完整內容。
>
> **定位與第二、三部分的差異**：
> - §第二部分比的是**學術多 Agent 框架**（MetaGPT、AutoGen、SWE-agent、ChatDev）
> - §第三部分比的是**具名工程師的手工流程**（Huntley、Horthy、Reed、Beck 等）
> - 本部分比的是**另一套同構的 skill 體系**——同樣用 SKILL.md + slash command 驅動，
>   但面向**通用 Web 開發**而非 Flutter package 開發，且由 Google Chrome 團隊的
>   Addy Osmani 維護。這是第一次比到「跟我們做的事幾乎一模一樣、但設計取捨完全不同」的系統。

### 1. 系統概覽

**addyosmani/agent-skills**：25 個 skills、9 個 slash commands、跨 10+ agent 平台（Claude Code、Cursor、Antigravity CLI、Gemini CLI、Windsurf、Kiro、Copilot、Codex、Command Code、OpenCode），並有 `npx skills add` CLI 一行安裝。

**gen-dev-workflow**：61 個 skills、14 個 agent profiles、3 個 hooks、2 份 rules、`wf-state.sh` 狀態機（`2026-09-17` 歷史快照；`2026-12-20 HEAD=cc5e7e0` 現為 **63 個 skills、15 對 agents [8 active + 7 孤兒 0 引用]、7 支 hooks + 10 支 hook tests、4 份 rules、`wf-state.sh` 578 行、`SKILL.md` 301 行**），深度整合 GitHub Issue/PR/Worktree，綁定 Antigravity CLI + Flutter/Dart 生態。

### 2. 架構比對矩陣

| 比較維度 | addyosmani/agent-skills | gen-dev-workflow |
|:---|:---|:---|
| **開發階段覆蓋** | 完整生命週期 + 非功能面向（安全、效能 audit、無障礙、DevOps、DB 設計、監控） | 完整生命週期，非功能面向僅由 rules 段落覆蓋 |
| **入口設計** | 9 個直覺 slash commands（`/spec`, `/plan`, `/build`, `/review`, `/ship`） | `gen xxx` 系列指令（較冗長）+ 自動觸發 |
| **自動模式** | `/build auto`：審批 plan 一次後全自動執行 | 無等價物。`pause_level=autonomous` 是最接近的，但仍非一鍵 |
| **需求探索** | `interview-me`：一次一問、自適應追問、合成 brief | `brainstorming`：分析式探索意圖與替代方案 |
| **狀態持久化** | 依賴 plan 檔 markdown 打勾 | JSON state 檔 + shell 轉移表 + 棘輪校驗 |
| **品質約束** | `environment-and-constraints`（`.constraints.md`動態探測） | 靜態 rules + hooks 強制 + Ponytail 過度工程偵測 |
| **Hook 機制** | 有 context 自動偵測啟動（設計 API → 自動載入 api skill） | 有確定性 Sensor hooks（PreToolUse/PostToolUse） |
| **Code Review** | 五軸單向審查 | 三向閉環（requesting → receiving → pr-review） |
| **Git 自動化** | `git-workflow-and-branching`（方法論，非自動化） | `gen-branch` + `gen-commit` + `gen-pr` + `gen-pr-comment`（完整自動化鏈） |
| **並行執行** | 無 | subagent-driven-development + dispatching-parallel-agents |
| **Agent 角色** | Build/Review/Spec/Plan 四角色 | 14 個專用 agent（含 verifier 唯讀對抗式驗收） |
| **共享 checklist** | `references/` 集中管理（DRY） | 散在 rules/、各 skill 內、hook 中 |
| **跨平台** | 10+ agent 平台 | 綁定 Antigravity CLI |
| **Release/Ship** | CHANGELOG + version bump + release notes | 僅 PR 建立（`finishing-a-development-branch`） |
| **設計哲學層** | 無 | Linus 5 層分析 + Ponytail/Superpowers/Linus 三角色分工 |

### 3. 功能對位細節（22 項）

| 開發階段 | addyosmani/agent-skills | 我們的系統 | 判斷 |
|---------|------------------------|-----------|:---:|
| 需求探索 | `interview-me`（一次一問，自適應） | `brainstorming`（分析式，替代方案探索） | 🟡 |
| 規格撰寫 | `spec-driven-development`（PRD 模板，含 success metrics） | `branch-ticket-issue-doc` + `issue-spec-prep` | 🟡 |
| 計畫拆分 | `planning-and-task-management`（S/M/L 複雜度） | `writing-plans`（artifact 管理、審批流） | 🟢 我們 |
| 實作執行 | `build-and-implementation`（逐任務 TDD + commit） | `executing-plans` + subagent 並行 | 🟢 我們 |
| TDD | `test-driven-development` | `test-driven-development` | 🟡 |
| 品質約束 | `environment-and-constraints` | rules + hooks | 🟡 |
| Code Review | `code-review-and-quality`（五軸） | `code-review-commons` + 三向閉環 | 🟢 我們 |
| 發布 | `shipping-and-release`（完整 checklist） | `finishing-a-development-branch` | 🔴 Addy |
| Git 工作流 | `git-workflow-and-branching` | gen-branch/commit/pr/pr-comment | 🟢 我們 |
| Debug | `debugging-and-troubleshooting` | 無專用 skill | 🔴 Addy |
| 效能 | `performance-optimization` + `web-performance-audit` | 無（僅 flutter-styles 段落） | 🔴 Addy |
| 安全 | `security-and-input-validation` | 無 | 🔴 Addy |
| API 設計 | `api-and-interface-design` | 無（靠 Linus 規則） | 🔴 Addy |
| 重構/技術債 | `refactoring-and-tech-debt` | 無 | 🔴 Addy |
| 文件維護 | `documentation-maintenance` | 無 | 🔴 Addy |
| 依賴管理 | `dependency-management` | `dart-resolve-package-conflicts`（Dart 專用） | 🟡 |
| 無障礙 | `accessibility-compliance` | 無 | 🔴 Addy |
| Logging | `logging-and-observability` | 無 | 🔴 Addy |
| DevOps | `devops-and-infrastructure` | 無 | 🔴 Addy |
| DB 設計 | `database-and-data-layer` | 無 | 🔴 Addy |
| 監控告警 | `monitoring-and-alerting` | 無 | 🔴 Addy |
| 簡化程式碼 | `code-simplification`（主動呼叫） | Ponytail hook（被動偵測） | 🟡 |

**統計**：🟢 我們更強 4 項、🟡 各有千秋 7 項、🔴 Addy 更好 11 項。
11 項紅燈中有 9 項是**非功能面向的 skill**（安全、效能、DevOps 等），我們缺的是「廣度」而非「深度」。

### 4. 優缺點總評

#### addyosmani/agent-skills

| ✅ 優點 | ❌ 缺點 |
|:--------|:--------|
| 生命週期覆蓋完整（含 9 類非功能面向 skills） | 無 Hook 強制機制（Guide only，無 Sensor） |
| Slash Command 直覺（9 個指令映射 SDLC） | 無 Git 自動化鏈（branch/commit/PR 需手動） |
| `/build auto` 一鍵全自動（審批一次後） | 無 GitHub Issue 深度整合 |
| `interview-me` 一問一答 UX 極佳 | 無 subagent 並行能力 |
| 跨 10+ agent 平台 + `npx skills add` | 無「接收 review」的技術驗證機制 |
| `references/` DRY checklist | 無 Linus 式品味判斷層 |
| Context 自動偵測啟動 skill | 寬泛但淺，每個 skill 深度有限 |
| Agent 角色定義（Build/Review/Spec/Plan） | 無 worktree/workspace 隔離 |
| 語言/框架無關 | `references/` 單獨安裝不可用（#361，`2026-09-17` 當時；上游已於 `0.6.18` `#670` 以 `scripts/sync-shared-references.js` + CI `--check` 解決） |

#### gen-dev-workflow

| ✅ 優點 | ❌ 缺點 |
|:--------|:--------|
| Hook 驅動品質保證（Ponytail + Superpowers + stage-check + delegate-cwd） | 非功能面向缺失（無安全、效能 audit、DevOps 等） |
| GitHub 深度整合（Issue → Branch → Commit → PR → Review 全自動化） | Flutter 專屬，不通用 |
| Subagent 並行（dispatching + SDD） | 無 Slash Command 簡化入口（`gen xxx` 較冗長） |
| Code Review 三向閉環（requesting → receiving → pr-review） | 無 `/build auto` 一鍵全自動模式 |
| Linus 5 層分析 + 三角色分工 | 無 `interview-me` 式互動需求探索 |
| Worktree 隔離 + delegate-cwd Sensor | 無 Release/Ship 完整流程 |
| 14 個專用 Agent（含唯讀 verifier/reviewer） | 無共享 checklist（品質標準散落各處） |
| wf-state.sh 狀態機 + 棘輪（確定性約束） | 跨平台性差（綁 Antigravity CLI） |
| verification-before-completion 強制驗證 | 61 skills 學習曲線陡 |
| Branch 命名規範化 | 文件化 skill 不足 |

### 5. 可借鏡做法（分優先級）

#### (A) 🔥 高優先（4 項，立即有價值）

##### A1. Slash Command 簡化入口

**Addy 做法**：`/spec` `/plan` `/build` `/review` `/ship` 9 個直覺指令。

**我們的差距**：使用者需要知道 61 個 skill 名字（或至少知道 `gen dev-workflow`），認知負擔過高。`gen-dev-workflow` 雖然是統一入口，但其指令名不夠直覺。

**建議**：把 `gen dev-workflow` 的各 stage 直接暴露為頂層指令：
- `gen spec` → brainstorming + issue-spec-prep
- `gen plan` → writing-plans
- `gen build` → executing-plans（或 subagent-driven-development）
- `gen review` → requesting-code-review + gen-pr-code-review
- `gen ship` → finishing-a-development-branch + release 流程

**effort**：低（純 skill 包裝，不動 wf-state.sh）| **價值**：⭐⭐⭐（認知負擔直接砍一半）

##### A2. `/build auto` 自動執行模式 — 🟡 大致覆蓋（2026-10-15 實查，見 §7 表）

**Addy 做法**：審批 plan 一次後，自動逐任務執行（TDD + commit），僅在失敗或風險時暫停。

**我們的差距**：`pause_level=autonomous` 最接近，但需要手動 set，且語意不夠明確。使用者要的是「我已經看過 plan 了，幫我全部做完」。

**建議**：在 `executing-plans` 加入 `auto` 模式旗標。Plan 審批後自動執行所有任務，每個任務仍跑 TDD + gen-commit，但不逐步暫停。配合我們既有的 subagent 並行，效果會比 Addy 版更強（他是序列的，我們可以並行）。

**effort**：中（需修改 SKILL.md + 可能動 wf-state.sh 的 pause 邏輯）| **價值**：⭐⭐⭐（最大 UX 痛點之一，即 §1 痛點一「高頻打擾器」的終極解法）

> **📌 與本文件既有結論的關係**：這正是 §2.1 痛點一（Human-in-the-loop 頻率過高）
> 與 §3 提案 1（`pause_level`）的**更進一步**。`pause_level=balanced` 解決了
> 「每個 task 都停」的問題，但使用者仍需在 stage 邊界確認。`/build auto` 把
> 確認點壓到「plan 一次 + 失敗時」，是 `autonomous` 的正式化與 UX 包裝。

##### A3. `interview-me` 一問一答需求探索 — ✅ 由 C4 `gen-grill` 覆蓋（PR #167）

**Addy 做法**：一次只問一個問題，根據回答自適應下一個問題，涵蓋問題定義、使用者、約束、成功標準，最後合成 brief 交給 spec 階段。

**我們的差距**：`brainstorming` 是分析式的——agent 自己想完再提出方案讓使用者確認。對「使用者腦中只有模糊想法」的場景，缺少漸進式引導。

**建議**：
- 方案 A（最小改動）：在 `brainstorming` SKILL.md 中加入「interview mode」分支——當使用者需求描述不足 50 字時，自動切入一問一答模式。
- 方案 B（新 skill）：建立獨立的 `interview-me` skill，位於 brainstorming 上游。

**effort**：低（純 SKILL.md 修改）| **價值**：⭐⭐⭐（需求探索的 UX 明顯改善）

##### A4. 共享 `references/` checklist 機制

**Addy 做法**：`references/` 目錄放跨 skill 共享的品質 checklist（code review、安全、效能、無障礙），多個 skill 引用同一份。

**我們的差距**：品質標準散在三處——`rules/expert-rules.md`（Linus 哲學）、`rules/flutter-styles.md`（Dart 規範）、各 skill 內嵌的規則。更新一處其他地方不同步。`gen-dev-workflow` 自己有 8 份 `references/`，但那是流程文件而非品質 checklist。

**建議**：建立 `.agents/references/` 目錄（或在既有 `.agents/skills/gen-dev-workflow/references/` 同層新建共用層）：
- `references/code-review-checklist.md`（從 code-review-commons 提取）
- `references/flutter-performance-checklist.md`（從 flutter-styles.md 效能段落提取）
- `references/dart-style-checklist.md`（從 flutter-styles.md 提取速查版）
- `references/tdd-discipline.md`（從 test-driven-development 提取）

各 skill 改為引用同一份 reference，而非各自嵌入。

**effort**：低（拆檔 + 改引用路徑）| **價值**：⭐⭐（DRY 原則，降低維護成本）

> **📌 已知風險（Addy 自己踩到的）**：單獨安裝 skill 時 `references/` 不可用
> （tracked as issue #361）。我們若走此路需確保 skill 在無 references/ 時仍能 fallback。
>
> **2026-12-20 上游更正（R1）**：上游已於 **`0.6.18`（`#670`）**透過 `scripts/sync-shared-references.js` + CI `--check`（維護根目錄 `references/` 單一來源並複製至各 skill 的 `references/shared/`，不用 symlink）徹底解決 `#361`。本專案同 repo 內共用較無單獨安裝失效問題，但此模式可作為跨端鏡像同步借鏡。

---

#### (B) 🟡 中優先（3 項，值得規劃）

##### B1. Release/Ship 完整流程 — 🟡 大致覆蓋（`gen-update-publish-info`，2026-10-15 實查；2026-12-20 擴充核對）

**缺口**：`finishing-a-development-branch` 只做到 PR 建立。缺少：
- `gen changelog`（自動從 conventional commits 生成 CHANGELOG）
- `gen release-notes`
- Version bump 自動化（`pubspec.yaml` 的 version 欄位）

**effort**：中 | **價值**：⭐⭐⭐（Flutter package 的 publish 流程確實需要）

> **📌 注意（`2026-12-20 HEAD=cc5e7e0` 實況）**：`gen-update-publish-info/SKILL.md`（273 行）已於 `2026-12-17~20`（`a53dcae` / `3e0b0b7` / `b0e3956`）擴充為 **5 處版號同步**（新增 `README.zh-TW.md`）、截圖更新檢查與官網 `website/src/data/site.ts` 同步，但仍無從 conventional commits 自動生成 CHANGELOG / release notes；另 `test/version_test.dart`（96 行）尚漏測第 5 處 `README.zh-TW.md`（列為 `Drift-4`）。

##### B2. Context 自動偵測啟動 skill

**Addy 做法**：設計 API 時自動啟動 `api-and-interface-design`，建 UI 時自動啟動 `frontend-ui-engineering`。

**建議**：擴展 `hooks.json` 或 SKILL.md 的 activation 規則：
- 正在改 `_bloc.dart` → 自動引用 BLoC 規範段落
- 正在寫測試 → 自動載入 TDD skill 規則
- 正在改 `pubspec.yaml` → 自動載入依賴管理規範

**effort**：中（需研究 Antigravity 的 hook 能力邊界）| **價值**：⭐⭐

##### B3. Agent 角色簡化定義 — ⬜ 提案

**Addy 做法**：Build Agent / Review Agent / Spec Agent / Plan Agent 四個高階角色，語意清晰。

**我們的差異**：我們有 14 個 agent（`2026-09-17` 當時；`2026-12-20` 現為 15 對：8 active + 7 孤兒），粒度更細（planner, brancher, implementer, verifier, reviewer, publisher, responder...），角色分離更嚴格。但新手理解成本高。

**建議**：不動既有 agent，而是加一層文件映射——讓使用者知道「Build = implementer + verifier」「Review = reviewer + responder」等。或在 `gen dev-workflow` 的文件中加入角色對照表。

**effort**：極低（純文件）| **價值**：⭐（降低認知負擔）

---

#### (C) 🔵 低優先（3 項，參考但非急需）

##### C1. 通用性 Skills（安全、效能 Audit、重構、文件維護） — ⬜ 提案

22 項功能對位中 9 項紅燈來自非功能面向。但本 package 是 Flutter inspector kit（非 Web App），
安全面向（`security-and-input-validation`）的攻擊面完全不同，照搬無意義。
效能面向（`web-performance-audit`）對 Flutter 也不適用。

**值得建立的**：
- `code-simplification`（主動版，Ponytail hook 是被動的）→ 一個 `gen simplify` 指令
- `refactoring-and-tech-debt`（結合 Linus 品味判斷）

**不需要的**：web-performance-audit、accessibility-compliance、devops-and-infrastructure、
database-and-data-layer、monitoring-and-alerting、logging-and-observability（本 package 無此需求）。

##### C2. 跨平台安裝機制 — ❌ 不採用／暫無需求

Addy 的 `npx skills add` 是社群推廣工具。我們目前無此需求。
留意 Antigravity CLI 的 plugin 機制即可。

##### C3. `code-simplification` 主動 Skill — ⬜ 提案

Ponytail hook 在每次 write/edit 後被動檢查。
可加一個 `gen simplify` 指令，主動對指定檔案/模組做簡化分析。

---

### 6. Linus 式總評

> **Addy 的系統有一個我們缺的好品味：UX 設計。**
> 9 個 slash commands 把「使用者在開發流程的哪個階段」這個問題降維成一個動詞。
> 我們的 61 個 skills（`2026-09-17` 當時；`2026-12-20` 現為 `63` 個）是程式設計師腦中的完美分類法——每個概念都精確、
> 每個邊界都清晰——但使用者要的不是分類法，是入口。
> **把內部複雜度暴露成外部介面 = 爛設計。**
>
> 但他的系統也有一個致命弱點：**所有約束都是 Guide，沒有一個是 Sensor。**
> `spec-driven-development` 告訴你「先寫 spec」，但如果你直接 `/build` 跳過呢？
> 什麼都不會擋你。沒有 `wf-state.sh` 的轉移表、沒有 `wf-guard-stage-check.sh` 的
> `exit 2` 阻擋、沒有 Ponytail 在每次 write 後檢查你是不是過度工程。
> 他的 25 個 skills 是 25 份「如何做好的手冊」；
> 我們的系統是「做不好就過不了的閘門」。
> **Guide 可以被忽略，Sensor 不行。**——Böckeler
>
> **結論：學他的 UX，保留我們的 Sensor。**
> 具體就是 A1~A4 四項：簡化入口、auto 模式、interview-me、共享 checklist。
> 這四項全部是 SKILL.md 層面的改良，不動 wf-state.sh、不動 hooks、
> 不降低任何確定性保護——只是把入口做得更好。
> **如果 Ponytail 的極簡紀律是「砍到不能再砍」，
> 那這四項的原則是「入口簡單到不能再簡單」。**

### 7. 建議動工順序

| 順位 | 項目 | 理由 | effort | 價值 | 狀態（2026-10-15 實查 · 2026-12-20 對位） |
|:---:|:-----|:-----|:---:|:---:|:---|
| 1 | **A1 Slash Command 簡化入口** | 認知負擔是目前最大 UX 瓶頸 | 低 | ⭐⭐⭐ | ⬜ 提案（`.claude/skills/` 無 `gen-spec`／`gen-plan`／`gen-build`／`gen-review`／`gen-ship`；上游 `0.6.14 #714` 為 lifecycle commands 加上 `disable-model-invocation: true`） |
| 2 | **A2 `/build auto` 模式** | 解決 §2.1 痛點一的終極解法，且與 pause_level 正交 | 中 | ⭐⭐⭐ | 🟡 大致覆蓋：`pause_level=balanced` 只停 0b 計畫確認／2 實作完成／4 PR 發布前（`gen-dev-workflow/SKILL.md:226` 舊行號；`2026-12-20` 301L 版現為 `:267`），且「中途不要問我」等口語會自動對應（`:233-234` → 現 `:276`），非需手動 set。剩餘差距僅「2、4 仍停」（註：上游 `0.6.16 #383` 導入 `Source spec:` 雜湊比對防計畫錯配） |
| 3 | **A3 interview-me 模式** | 需求探索 UX 明顯缺口 | 低 | ⭐⭐⭐ | ✅ 由 C4 `gen-grill` 覆蓋（PR #167）：一次一問、偏好選擇題（`gen-grill/SKILL.md:14,53`）；「brainstorming 缺一問一答」的前提已實查證偽（`:61`） |
| 4 | **A4 共享 references/ checklist** | DRY 原則，降低維護成本 | 低 | ⭐⭐ | ⬜ 提案（僅個別 skill 自帶 `references/`，無共享層；註：上游 `#361` 已於 `0.6.18 #670` 透過 `sync-shared-references.js` + CI `--check` 解決） |
| 5 | B1 Release/Ship 流程 | Flutter package publish 確實需要 | 中 | ⭐⭐⭐ | 🟡 大致覆蓋：`gen-update-publish-info`（273L）已於 `2026-12-17~20` 擴充為 5 處版號同步（含 `README.zh-TW.md`）+ CHANGELOG + tag push + 官網同步（註：`test/version_test.dart` 尚漏測第 5 處，列為 `Drift-4`）。未涵蓋：從 conventional commits 自動生成 CHANGELOG、release notes |
| 6 | B2 Context 自動偵測 | 降低手動選 skill 的負擔 | 中 | ⭐⭐ | ⬜ 提案 |

> **📌 2026-10-15 實查校正**：原註「四項截至此日全部仍是提案」已過期——A3 已由 C4 覆蓋，
> A2、B1 已由既有機制大致覆蓋（見上表狀態欄）。仍是純提案的只剩 A1、A4、B2。
> 任一項落地後應立即回寫本表，避免重蹈 §5 的 7 次狀態漂移。


---

### 8. 第二輪比對：強制機制與已驗證缺陷 (2026-09-17 追加)

> **與 §5 的分工**：§5 比的是**功能與 UX**（slash command、auto 模式、需求探索），
> 本節比的是**強制機制**（誰能真的擋住錯誤）與**本地已驗證的缺陷**。兩節無重疊。
>
> **方法論與可信度**：以 Workflow 三階段執行（Recon 7 agent 平行 → Contrast 5 維度 → 每項建議 3 lens 對抗驗證）。
> **⚠️ 對抗驗證階段 72 個 agent 全數因 session limit 失敗**，故下列每一項改由主對話**逐條讀原始碼核實行號**。
> 結論本身有 file:line 佐證，但**少了一輪獨立反駁**。標記為「已核實」者為主對話親自查證。

#### 8.1 核心判斷：兩者不是同類東西

| | addyosmani/agent-skills | gen-dev-workflow |
|:---|:---|:---|
| 本質 | 可攜的 **skill library**（25 skill 橫向覆蓋 lifecycle） | 單專案的**流程狀態機**（7 stage 縱向編排） |
| 強制力 | 散文：Rationalizations 表 + Verification checklist | **腳本**：`wf-state.sh` 13 處 `die`、2 支 exit 2 的 PreToolUse hook |
| 人機互動 | `/build auto` 一句「等使用者明確同意」 | 7 暫停點 + `pause_level` 三檔 + 棘輪不可繞過 |
| 品保 | `skill-lint.js` + TF-IDF routing evals（CI 擋） | 無（無 CI、無 skill 結構檢查） |
| 適用面 | 6 種 agent 平台共用一份 `skills/` | 綁死本 repo |

**我們贏的地方（上游完全沒有）**：
- `apply_sets()` 白名單讓 `stage` / `awaiting_confirmation` 無法被 `set` 寫入——棘輪在**機制層**無法繞過。
- `wf-guard-delegate-cwd.sh` 把「請在正確 worktree 工作」從道德勸說變成 `git status --porcelain` 前後快照的**感測器**。
- verifier(opus) 與 implementer(sonnet) 分離的對抗式驗收。

上游這三項全部只有 prompt 散文。

**上游贏的地方**：lifecycle 廣度、`skill-lint.js` 讓結構成為 CI 不變式、**豁免寫在 validator 裡而非被檢查的檔案裡**（貢獻者無法自我認證）、evals fixture 刻意設計成「照字面讀 bug report 會失敗」。

#### 8.2 建議項目（B4 已由使用者判定不需處理，此處保留編號以利追溯）

##### ✅ B6. release 四處版號：skill 少一處，且已出過事（P0）（已完成，2026-09-24，PR #173）

- **現況（已核實）**：`gen-update-publish-info/SKILL.md` grep `version.dart` = **0 命中**，但 `CLAUDE.md` §4 要求四處同步。
- **已發生**：v1.6.0 發布時 `lib/src/version.dart` 停在 `1.5.0`，`FlutterInspector.version` 輸出錯誤版號，事後以 commit `0bd3b7e` 補修。memory `project-release-version-dart-gap.md` 記有「修 skill」TODO，**尚未執行**。
- **現狀**：四處皆 2.4.0，無活 bug，但**成因原封不動**。
- **改法**：(1) SKILL.md 補第四處（表格加列、「三處都要改」→「四處」）；(2) `test/version_test.dart` 加兩行 expect（README `^$version`、CHANGELOG 首行 `## $version`）。
- **關鍵**：無 CI，**測試套件是唯一能真正擋住的地方**。
- **落地狀況（2026-09-24，PR #173）**：(1) `SKILL.md` 已補正為四處版號清單與 `git add` 完整檔案清單；(2) `test/version_test.dart` 擴充為四處版號全面驗證（pubspec SemVer 嚴格錨定、`packageVersion`、README 依賴完整版號比對、CHANGELOG 首章標題比對），CI 缺失下由測試套件嚴密守護。
- **📌 2026-12-20 實況補充（`Drift-4`）**：`gen-update-publish-info/SKILL.md`（273 行）已於 `2026-12-17~20`（`a53dcae` / `3e0b0b7` / `b0e3956`）擴充為 5 處版號同步（新增 `README.zh-TW.md`）與官網 `website/src/data/site.ts` 同步，但 `test/version_test.dart`（96 行）仍只驗 4 處、尚未涵蓋 `README.zh-TW.md`（列為 `Drift-4` P2 待修）。

##### 🔴 B1. Bug 1.6 workaround 正在腐蝕 `--confirmed`（P0）— ✅ 已完成（2026-09-28，Issue #177 / PR #178）

- **現況（已核實）**：`references/state-machine.md:96` 教模型在 STAGE 1 收尾連下兩個 `advance --confirmed`，而該旗標唯一語義是「使用者在對話中確認過」——**當下沒有使用者**。
- **根因（已核實）**：`wf-state.sh:240` 的 `promote` 只寫 `.branch`、不動 `.stage`，卡在 `0a`，後續 `stage-done 1` 必被擋。**繞道是腳本逼出來的，非模型偷懶**。
- **危害**：每跑一次流程就練習一次假報確認。習慣養成後，strict / balanced 等於偷偷退化成 autonomous——而 autonomous 依文件須「先警示並取得明確同意」才可用，等於繞過該警示。
- **改法**：`promote` 的 jq 改 `.branch = $b | .stage = "1"`，刪掉 `state-machine.md:96` 整塊 workaround。**改 1 行、刪 6 行**。
- **✅ 無人值守不受影響（已核實）**：`wf-state.sh:313` 的 `--confirmed` 檢查前綴是 `[ "$awaiting" = "true" ]`；autonomous 下 `should_pause()` 回 `false`（L148）、`stage-done` 寫入 `awaiting_confirmation=false`（L267），整句短路，**`--confirmed` 根本不會被要求**。B1 反而讓 autonomous 更乾淨（省下兩次多餘 advance）。
- **兩者分工**：`pause_level` 管「這條流程要不要問」；`--confirmed` 管「這一次停下來後使用者答了沒」。要無人值守就設 autonomous，那是正門；B1 是把後門關上。
- **落地狀況（2026-09-28，PR #178）**：(1) `wf-state.sh:240` 的 `promote` 於 jq 管道寫入 `.branch = $b | .stage = "1"`，並加入來源狀態檢查，確保僅支援 sequence 模式之 STAGE 0a/0b/1 晉升；(2) `state-machine.md` 徹底移除 Bug 1.6 Workaround 與假報 `--confirmed` 之操作指示，STAGE 1 晉升後直截了當呼叫 `stage-done 1`。

##### 🟡 B3. guard 在 clone 後全失效（P1）— ✅ 已完成（2026-10-15，Issue #202 / PR #203）

- **現況（已核實）**：5 支 hook 腳本皆已 commit，但唯一掛載它們的 `.claude/settings.local.json` 被 global gitignore（`~/.config/git/ignore`）擋掉，且 `.claude/settings.json` **不存在**。
- **後果**：clone 到新機器 → 腳本都在，沒東西啟動它們。兩支 exit 2 守衛**靜默失效，無任何錯誤訊息**。倉庫裝了槍但沒有扳機。
- **改法**：新建**專案層** `/Users/yomiry/StudioWorkspace/flutter_inspector/.claude/settings.json`（非全域 `~/.claude/settings.json`——這些 hook 只對本 repo 有意義），**搬**入 3 條守衛，commit。
- **搬哪幾條**（`settings.local.json` 現有 4 條）：

  | # | 事件 | matcher | 腳本 | 搬？ |
  |:-:|:---|:---|:---|:-:|
  | 1 | PreToolUse | `Agent` | `wf-guard-stage-check.sh` | ✅ |
  | 2 | PreToolUse | `mcp__gemini-cli__ask-gemini` | `wf-guard-delegate-cwd.sh pre` | ✅ |
  | 3 | PostToolUse | `Bash` | `cbm-reindex-on-pr.sh` | ❌ 留 local |
  | 4 | PostToolUse | `mcp__gemini-cli__ask-gemini` | `wf-guard-delegate-cwd.sh post` | ✅ |

  第 3 條是 codebase-memory 重建索引、非守衛，且依賴 cbm MCP server 存在；留在 local 可讓 `settings.json` 語意乾淨（只放「本 repo 的流程守衛」）。
- **⚠️ 是「搬」不是「複製」**：兩邊都註冊同一支 hook 會雙掛載、每次觸發跑兩次。權限清單與 skillOverrides 留在 local 不動。
- **落地狀況（2026-10-15，Issue #202 / PR #203）**：(1) 新增進版控的 `.claude/settings.json`（`$schema` + 上表 ✅ 的 3 條），指令改為加雙引號的 `"$CLAUDE_PROJECT_DIR"/.claude/hooks/...`——與原提案「原樣搬」的差異，因官方文件要求 shell form 路徑佔位符加引號，否則 repo 路徑含空白時守衛 exit 127 失效；(2) 新增 `tests/test_project_settings_hooks.sh`，鎖住檔案進版控且未被 repo ignore、恰好一個頂層 object、3 條各恰好註冊一次、腳本可執行；(3) `wf-guard-delegate-cwd.sh` 僅改掛載說明註解；(4) local 的 3 條於合併後在主 checkout 移除，只留 `cbm-reindex-on-pr.sh`。「搬」分兩段做（先加 `settings.json`、合併後才刪 local），是為了不讓主 checkout 在合併前失去守衛；兩邊字串因引號不同不會被去重，過渡期守衛各跑兩次，刪除 local 後消除。
- **實測補記**：在目前 CLI 版本，worktree 內的 session 會讀主 checkout 的 `settings.local.json`，所以「新建 worktree 守衛失效」未實際發生；真正會失效的是新 clone 的環境。

##### 🔴 B2. STAGE 3 完成度閘門是死的（P1）— ✅ 已完成（2026-10-01，Issue #183）

- **現況（已核實）**：`wf-state.sh:320` 的「任務沒做完不准進審查」被 `[ "$total" != "null" ]` 守著；`init`（L217）寫入 `total_tasks:null`；全 repo 中 `total_tasks` 僅出現在 `wf-state.sh` 自身與 `state-machine.md:117`/`:140`，**而那兩處是 JSON schema 範例、非操作指示**。
- **結論**：`set` 白名單雖含 `total_tasks`（L175，技術上可設），但**沒有任何地方教人設**，故實務上永遠是 null，**閘門從未觸發過**。
- **擋哪裡**：只擋 `advance <檔> 3`（STAGE 2→3）。其餘階段不受影響（該段 code 僅在 `[ "$next" = "3" ]` 時進入）。
- **真正危害**：不是「少一道保護」（漏做任務 reviewer 本來就會抓），而是**假保護**——`state-machine.md:117` 範例寫著 `"total_tasks": 5`，讀者會以為機制是活的。
- **改法**：採方案 (a) 活化閘門：在 `SKILL.md`、`state-machine.md`、`command-cheatsheet.md` 明確加入 STAGE 2 起手由實作計畫解析總任務數 $N$，並執行 `wf-state.sh set <檔> total_tasks=<N>`。
- **不改變操作手感**：正常做完所有任務時 `completed_tasks == total_tasks`，閘門靜默放行，只在異常時出聲。
- **落地狀況（2026-10-01，Issue #183；2026-11-09 PR #246 修正測試隔離變數）**：(1) `SKILL.md` 的 STAGE 2 流程圖加入解析任務數並設定 `total_tasks` 的操作指示；(2) `state-machine.md` 與 `command-cheatsheet.md` 補齊設定步驟；(3) 建立 `.claude/hooks/tests/test_wf_state_total_tasks.sh` 自動化驗證完成度閘門阻斷與放行（2026-11-09 將測試內的 `STATE_DIR` 修正為 `WF_STATE_DIR`，確保全部測試案例真正寫入隔離暫存目錄）。

##### 🟡 B5. effort 分層表可能從未生效（P1）— ✅ 已完成（2026-10-01，Issue #185）

- **現況**：`delegation-and-parallel.md:10` 自承 commit `a6fcd29` 移除 agent frontmatter 的 `effort:` 後，STAGE 2 便宜 / STAGE 3 最強的分層**只有每次手動帶參數才會發生**，漏帶無任何訊號。
- **附帶風險**：文件自記 `effort: xhigh` 在 thinking 未開啟時曾撞 `400`，代表該路徑實際被走過且會靜默降級。
- **改法**：修復 `a6fcd29` 的誤殺，重新將 `effort: xhigh` 與 `effort: max` 等宣告回各 Agent 的 frontmatter，並在文件中確立「Frontmatter `effort` 會覆蓋主對話 session 設定」的單一事實。確保核心環節必定具備足夠的推論預算，而不依賴使用者手動調高 session。
- **原則來源**：上游 `orchestration-patterns.md` 規定 pattern 須實際用過兩次並有具名產物才准入冊——「premature catalog entries become aspirational documentation」。
- **落地產物**：`docs/features/2026-10-01-align-model-tiers-remove-effort.md`、`docs/plans/2026-10-01-align-model-tiers-remove-effort.md`、`.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md`、`.claude/skills/gen-dev-workflow/references/workflow-parallel.md`、`.claude/skills/gen-dev-workflow/references/command-cheatsheet.md`、`.claude/skills/gen-dev-workflow/references/execution-modes.md`、`.claude/skills/gen-dev-workflow/SKILL.md`。

> 📌 **事實在案補記（2026-10-03 · 詳見 [`docs/orchestration-model-effort-analysis.md`](../architecture/orchestration-model-effort-analysis.md)）**：
> 1. **上游實況查證**：經查證 Claude Code 官方文檔，Subagent YAML Frontmatter 支援 `effort`（可覆蓋主對話 session 值）；當時 CLI 工具派發介面未支援執行期 `effort` 參數傳遞。**（2026-10-25 校正：Claude Code ≥ 2.1.292 已於 `Agent` 工具新增執行期 `effort` 參數，詳見 §7.5 D4 與 `pilotfish` v1.5.0 實測數據。）**
> 2. **重構建議**：應修復 `a6fcd29` 的誤殺，重新將 `effort: xhigh` 與 `effort: max` 宣告回 `.claude/agents/*.md` frontmatter；同時於 PreToolUse Hook（`wf-guard-stage-check.sh`）建立計算式 Sensor，當偵測環境停用 thinking 時主動降級，根治 400 風險。


##### 🟢 A1. skill frontmatter linter（P2 · 2026-10-25 隨上游演進擴充規格 · 2026-12-20 吸納 `0.6.14–0.6.20`）

- **現況（2026-09-25 校正）**：`gen-rn-br/SKILL.md` 的 frontmatter 缺失**已於 2026-09-11 修復**（commit `f585027`，補上 `name` / `description`），個案不再中招。但此修復為手動一次性補正，**專案仍無系統性結構檢查**——58 個 skill（`2026-09-25` 當時；`2026-12-20` 現為 **63 個 skills + 15 對 agents**）中若有其他缺漏仍會靜默失效、無任何訊號。本提案的價值由「修單檔」轉為「常態防線」。
- **2026-10-25 與 2026-12-20 上游演進補強（`addyosmani/agent-skills` `0.6.13` → `0.6.20` + `mattpocock/skills` `#911` / `#1455` + `superpowers` `v7.1.0`）**：
  - 上游 `scripts/lib/skill-lint.js` 新增了 `lintPersonaContent`（`92101ae`，檢查 `agents/*.md` 的 frontmatter `name` 必須與檔名 stem 一致且含 `description`）、修補 YAML 註解與巢狀 key 解析（`1ab25ea`），並新增 `scripts/validate-reference-links.js`（檢查 skill 內部相對路徑與 markdown anchor 是否斷鏈，正好能擋下本文件 §W3 的斷鏈問題）。
  - `0.6.14–0.6.20` 再補入實戰踩坑防線：`#822`（list item 縮排內 code fence 誤判）、`#826`（frontmatter 引號提前閉合）、`#782`/`#816`（`validate-reference-links.js` code-span 內 heading slug 與未同步共享路徑攔截）、`#881`（`validate-artifact-paths.js` 捕捉 `<name>` / `{name}` placeholder 背後的手寫路徑漂移）。
  - `mattpocock/skills`（`4f28947`）更實際踩到 YAML frontmatter `description` 含未加引號的 `: ` 導致 6 個 skill 靜默解析失敗，並於 `#1455` 導入 strict YAML parser（`uniqueKeys: true`）。
- **改法（整合版，約 60 行 shell）**：掛進 `Makefile` 與 `tests/`，一次鎖死五條硬不變式：
  1. `.claude/skills/*/SKILL.md` 與 `.claude/agents/*.md` 皆存在合法 YAML frontmatter（阻擋未加引號 `: ` 等語法錯誤），且 `name`/`description` 非空、`name` 與目錄/檔名相符。
  2. `SKILL.md` 內部引用的相對路徑（如 `references/*.md`、腳本路徑）在磁碟上真實存在（防斷鏈）。
  3. `SKILL.md` 字元數/位元組數 `< 20,000`（防 Claude Code compaction 腰斬，見 §2.7 S1）。
  4. `SKILL.md` 內禁止未防護的 `awk '{print $1}'` 等位置參數展開陷阱（見 §2.7 S2）。
  5. `disable-model-invocation: true` 的 skill 不得被其他 skill 以 `Skill` 工具呼叫（見 §6.5 C2）。
- **不抄**：上游 275 行版本的 required-sections（Overview/When to Use/Rationalizations/Red Flags/Verification）與豁免清單。我們沒有統一段落模板，為餵飽 linter 去發明一個再回改 58 個檔是本末倒置。

##### 🟢 A5. `constraint-driven-development` 之 `floor-guard` Diff 降標感測器（P2 · 2026-10-25 新增 · 2026-12-20 吸納 `#806` / `#694` / `#786` / `#872`）

- **來源**：上游 `v0.6.13` 新增 `skills/constraint-driven-development/SKILL.md` 與 `references/floor-guard.md`（附 291 行契約測試 `scripts/floor-guard-reference-test.js`）；`0.6.15–0.6.20` 再以 `#694` / `#786` / `#806` / `#872` 強化閘門實效自證與輸出防洩漏。
- **核心設計（"Tightening is silent, loosening is loud"）**：不靠散文勸說，直接對 `git diff merge-base` + `untracked files` 執行確定性掃描，專抓 AI Agent 為求綠燈而偷降標準的 **5 種作弊動作**：
  1. 測試弱化：新增 `.skip`（在 Dart 即 `skip:` 參數）、刪除既有 `*_test.dart` 檔案、或保留測試但拔掉 `expect(...)` 斷言。
  2. 靜默檢查器：在 diff 新增 linter 抑制註解（在 Dart 即 `// ignore:` 或 `// ignore_for_file:`）。**上游 `#806`（`0.6.18`）強化**：違規輸出**只印 `file:line`、禁止回顯命中行原文**，防止掃描 `// ignore` 或殘留密鑰時將敏感內容洩漏進 transcript。
  3. 半成品殘留：新增未實作 stub（`UnimplementedError` / `TODO`）或空 `catch` 區塊。
  4. 調降門檻值或私自新增豁免列。
  5. 退出碼遵循 fail-closed：`0` 乾淨、`1` 抓到降標違規、`2` 無法取得 merge-base（嚴禁把 `2` 當 `0` 放行）。**上游 `#694`/`#786`/`#872` 閘門自證契約**：任何外部 linter 或新設閘門必須先對故意違規跑出非零退出碼，防止工具默認 exit 0 假過關。
- **為何值得借鏡**：這直接把 **§2.3 Kent Beck 抓到的「agent 刪測試/改弱測試作弊」** 轉化為 **§2.6 Böckeler 的計算式 Sensor**！本專案雖有 Verifier 跑 `flutter test` 與核對 `flutter analyze` 的 7-info 基線（A2），但若 Implementer 在代碼塞入 `// ignore: ...` 或在測試加上 `skip: true`，`flutter analyze` 與 `flutter test` 表面數字依然全綠，A2 的數量核對抓不到。
- **改法**：在 STAGE 2/3 驗收腳本或 `verifier.md` 的機械檢查步驟加入一段 20 行 diff-scoped 掃描（檢查 `git diff` 新增行是否含 `// ignore:`、`// ignore_for_file:`、`skip:`、刪除 `test/` 下檔案或減少 `expect(` 次數），抓到即僅輸出 `file:line` 並要求說明理由（且以故意違規測試驗證門檻會 fail）。

##### 🟢 A2. verifier 加「證據形狀」（P2）— ✅ 已完成（2026-09-27，Issue #179）

- **概念**：驗收項不寫**結論**，寫**必須交出什麼證物才算數**。上游寫法對比：
  - ❌ `Tests pass` → ✅ `The full suite, run with the repository's own test command`
  - ❌ `Bug is fixed` → ✅ `A reproduction test that failed before the fix and passes after`
- **為何有效**：「tests pass」不可證偽——跑 1 個檔和跑 606 個檔這句話都成立。指定動作與工具後，做沒做一眼可辨。
- **本地缺口**：`verifier.md` 已有好態度（「測試失敗一律 FAIL、不以環境問題帶過」「不准『大致還行』」），但**沒給數字**。最危險情境：analyze 吐 9 個 info，verifier 判斷「都是既有雜訊」而放行——`CLAUDE.md` §3 的 7-info 基線不在它的驗收契約裡。
- **改法**（約 4 行，加進 code quality 階段）：
  - 以 `flutter test` 跑完整套，**引述**實際通過數（基準 606 tests）
  - 以 `flutter analyze lib/ test/` 檢查，**引述**完整輸出
  - 對照 §3 的 7 個既有 info，**逐一指認**第 8 個以後的歸屬；數量若 ≤ 7 須說明是哪 7 個
- **關鍵是「引述」**：要求貼出實際輸出而非回報判斷。光有數字不夠——總數對但內容換掉（原 7 個改掉 2 個、新增 2 個）仍會漏。
- **不抄**：上游 Rationalizations / Red Flags 三件套。Linus 模式與 Ponytail 已佔住「反駁藉口」這個位置。
- **落地產物**：`docs/features/2026-09-27-verifier-evidence-shape.md`、`docs/plans/2026-09-27-verifier-evidence-shape.md`、`.claude/agents/verifier.md`、`.agents/agents/verifier.yaml`、`.claude/agents/implementer.md`。
- **📌 2026-12-20 實況漂移補註（`Drift-1` P1 + 上游 `#795` / `#736`）**：
  - 上文「606 tests」為 `2026-09-27` 當時歷史基準；目前 `CLAUDE.md:46` 及 `verifier.md:54` / `verifier.yaml:53` 已演進為 **`981 tests`**，但 **`.claude/agents/verifier.md:67,89`、`.agents/agents/verifier.yaml:66,88` 與 `.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md:76` 仍殘留過期 `606 tests`**（列為 `Drift-1` P1 待修，可納入 `G5` 等價測試一併鎖死）。
  - 另上游 `0.6.16 #736`（逐條對照 callers / guards / tests 並區分 base 既有缺陷）與 `0.6.17 #795`（跑測試與探針前先驗證 checkout clean 且位於被審 ref）可微幅補強 `verifier.md` / `reviewer.md`。

##### 🟢 A3. STAGE 3 依變更特徵驅動決定開幾個專門 lens（P2）— ✅ 已完成（2026-09-26，Issue #175）

- **現況（已核實）**：`workflow-parallel.md` 適用點 3 原固定開 5 個 lens（correctness / security / 回歸風險 / 測試覆蓋 / 過度工程），每個 `effort: 'xhigh'`。既有規則管的是「跑完怎麼收斂」與**安全性**（路徑衝突、暫停點位置），**缺的是「這次該開幾個」的規模判準**。
- **痛點**：小 diff 上 correctness / 回歸風險 / 測試覆蓋極可能回傳**同一組 finding 換三種說法**——付 3 倍 xhigh 買 1 份情報，reviewer 還要多花力氣去重；5 份報告全進主對話，逼近 150k gate 時會炸。
- **🔴 實查批判：廢除「diff < 200 行一刀切」的偷懶設計**：
  原提案曾建議「小於 200 行就只開 2 個」，**經實查被證偽為壞品味與偽安全**——LOC 是低語意指標，3 行代碼足以改壞 auth 鑑權或全域快取單例。以行數為由省略 Security 或回歸審查，會直接造成安全盲區。
- **好品味改法（特徵驅動衛語句 Feature-driven Guard Clause）**：
  **省略專門 Lens 的正當理由，不是「行數少」，而是「改動在物理上不具備產生該類缺陷的條件」。**
  1. **核心基線永遠必開**：`correctness`（邏輯底線）+ `過度工程`（Ponytail，找不該存在的東西，性價比最高）。
  2. **特徵驅動專門 Lens**：
     - `security`：涉及網路、Dio/HTTP 攔截、Token、認證、序列化、敏感資料時才派發。
     - `回歸風險`：涉及全域緩衝區（`RingBuffer` / `mergedTimeline`）、生命週期（observer / dispose / 註銷）、全域狀態時才派發。
     - `測試覆蓋`：新增業務邏輯或分支條件時才派發。
  3. **主審兜底契約（Guard Clause Record）**：未派發專門 Lens 不等於放棄該維度。主 Reviewer（Opus）親自覆核兜底，並於最終審查報告明載前置免除理由。
  4. **Context 防衛**：逼近 100K 警戒時收斂為 2 個（`correctness` + `過度工程`），其餘主審速審。
- **落地產物**：`docs/features/2026-09-25-feature-driven-review-lenses.md`、`references/workflow-parallel.md:48-93`（`2026-09-26` 舊行號；`2026-12-20` 現為 `:54-93`）、`.claude/agents/reviewer.md:14,27,34`（現為 `:16,31`）。

#### 8.3 明確不建議抄

| 項目 | 理由 |
|:---|:---|
| Rationalizations 表 ×61 份 | Linus 模式 + Ponytail 已佔住「反駁藉口」位置，再加一層是重複 |
| 多平台 adapter / npx installer / TF-IDF routing evals CI | 單人單 repo、無第二消費端、無 CI 可掛。那是 25 skill × 6 平台的規模才划算 |
| observability / performance / a11y skill | 上游有、我們沒有，但這是單一 Flutter debug package，**缺得正確** |
| B4 review checklist 改寫 | ❌ 不採用（使用者 2026-09-17 判定不需處理） |

#### 8.4 附帶發現（非上游比較）

`.claude/agents/` 有 **7 個孤兒 agent**（`sdd-planner` / `feature-worker` / `release-checker` / `interface-designer` / `context-collector` / `architecture-reviewer` / `test-worker`）：在 `gen-dev-workflow` 全文 **0 引用**（已核實），產出路徑（`docs/issues/`、`.agent-output/`）與主線（`docs/plans/`）不交集，最後一次實質改動是 bootstrap 那次。另 `context-collector` 同時存在 agent 與 skill 兩個同名實體。

Ponytail 判準：**刪除優先**——先確認近期是否用過，沒用過就刪，問題自己消失。真要留則需在 `command-cheatsheet.md` 加 STAGE↔agent 對照表，並在該 7 檔各加一行「非 gen-dev-workflow 主線，僅手動叫用」。

> **📌 2026-12-20 R2 實查確認（`HEAD=cc5e7e0`）**：本專案 `.claude/agents/*.md` 與 `.agents/agents/*.yaml` 現共 **15 對**（8 active + 上述 **7 個孤兒 agent**，且該 7 檔無 `effort:`/`tools:` 綁定）；以 `grep` 實查該 7 個孤兒在 `.claude/skills/gen-dev-workflow/` 全文依然 **0 引用**（狀態：`⬜ 未實作`，見 `G6` 與文末總表子表 D）。

#### 8.5 建議動工順序

| 順位 | 項目 | 理由 | effort | 狀態 |
|:---:|:-----|:-----|:---:|:---|
| 1 | **B6** release 四處版號 | 已實際出過事（v1.6.0），成因原封不動 | 低 | ✅ 已完成（2026-09-24，PR #173） |
| 2 | **B1** promote 推進 stage | 唯一硬強制的人機閘門正被自家文件磨掉 | 極低（改1刪6） | ✅ 已完成（2026-09-28，PR #178） |
| 3 | **B3** 專案層 settings.json | 守衛在 clone 後靜默失效 | 極低 | ✅ 已完成（2026-10-15，Issue #202 / PR #203） |
| 4 | **B2** total_tasks 閘門 | 移除假保護（活化或刪除，別留半殘） | 低 | ✅ 已完成（2026-10-01，Issue #183） |
| 5 | **B5** effort 分層表 | 恢復 Agent frontmatter 的 effort 設定，並確立其會覆蓋 session | 低 | ✅ 已完成（2026-10-01，Issue #185 / 修正於 PR #189） |
| 6 | **A1** skill/agent 結構與斷鏈 linter | 已知多起案例（缺 frontmatter、未引號冒號、斷鏈、`>20k` 腰斬、未跳脫 `$1`），寫一次永久擋住 | 低 | ⬜ 提案（2026-10-25 擴充為 5 條硬不變式；2026-12-20 吸納 `0.6.14–0.6.20` `#822`/`#826`/`#782`/`#816`/`#881` 與 `#1455`） |
| 7 | A2 verifier 證據形狀 | 把「態度嚴格」補成「證據可查」 | 極低 | ✅ 已完成（2026-09-27，Issue #179；註：基準數字 `606→981` 漂移見 `Drift-1`） |
| 8 | **A3** lens 特徵判準 | 廢除純行數一刀切，特徵驅動衛語句 + 主審兜底 | 極低 | ✅ 已完成（2026-09-26，Issue #175） |
| 9 | **A5** `floor-guard` Diff 降標感測器 | 掃描 `git diff` 抓測試 `skip:`、刪測試檔、拔斷言與新增 `// ignore:`（2026-10-25 新增） | 低 | ⬜ 提案（2026-12-20 吸納 `#806` 只印 `file:line` 與 `#694`/`#786`/`#872` 自證 fail） |

> **📌 9 項截至 2026-12-20 已完成 7 項（B6, A3, A2, B1, B2, B5, B3），其餘 2 項（A1, A5）為 ⬜ 提案。**
> 任一項落地後應立即回寫本表，避免重蹈 §5 的 7 次狀態漂移。
>
> **📌 2026-10-25 追蹤更新（基準 `510259a` [2026-09-16] → 最新 `v0.6.13` `aeac41d` [2026-10-13]，+188 commits）**：
> 1. **新增 `constraint-driven-development` 與 `references/floor-guard.md`**：提供 diff-scoped 降標感測器參考實作與契約測試（已收錄為上方 **A5**）。
> 2. **Skill / Persona Linter 擴充**：`scripts/lib/skill-lint.js` 新增 `lintPersonaContent`（驗證 `agents/*.md` frontmatter 與 `## Composition` 段落）、`lintSkillLayout`（禁空目錄與非 kebab-case 附屬檔）、修補 YAML 註解與巢狀 key 解析（`1ab25ea`），並新增 `scripts/validate-reference-links.js`（360 行內部連結與 anchor 檢查）與 `scripts/validate-artifact-paths.js`（已併入 **A1** 規格）。
> 3. **Context Diet（`references/` 拆分）**：`performance-optimization/SKILL.md`（-273 行 → `references/optimization-patterns.md`）與 `security-and-hardening/SKILL.md`（-480 行 → `references/hardening-patterns.md`）大幅瘦身，印證主 `SKILL.md` 保持精簡、長篇目錄下放 `references/` 的趨勢。
> 4. **评测防造假與嚴重度對齊**：`scripts/run-evals.js`（`7abea51`）強制拒絕空白的評分證據（non-blank grading evidence）；`/review` 與 `/test` 明確定義於主對話執行並統一審查嚴重度標籤（`Critical / Required / Optional / Nit`，`2bdbe1f`）。
>
> **📌 2026-12-20 上游追蹤與本機實況校正（R1 + R2 · `addyosmani/agent-skills`）**：
> - **Repository**：<https://github.com/addyosmani/agent-skills>（HTTP 200 Active，`archived: false`，**125,798★**，最新 Release / Tag **`0.6.20`** `2026-12-19T18:46:27Z` tag `260f292a`，`HEAD` `6d9652ef3c1d10676d2bd61284e66c86cd3c6b41` / `6d9652e` `2026-12-19T18:46:24Z`）。
> - **自 `0.6.13` `aeac41d` 以來變化**：**+296 commits / +7 releases**（`0.6.14`–`0.6.20`），規模現為 **26 skills**（新增 Web/WCAG 向 `accessibility-engineering` + `/a11y`，維持 §8.3 單一 Flutter package 不納入界線）與 **10 commands**。
> - **關鍵演進吸收**：`0.6.14 #714`（lifecycle commands 加 `disable-model-invocation: true` → 補強 **§5 A1**）、`0.6.16 #383`（Spec Evolution + `Source spec:` 防計畫漂移 → 補充 **§5 A2**）、`0.6.18 #670`（`scripts/sync-shared-references.js` + CI `--check` 正式解決 **#361** → 修正 **§5.4 / §5.7 A4**）、`#822`/`#826`/`#782`/`#816`/`#881`（補強 **§8.2 A1**）、`#806` & `#694`/`#786`/`#872`（強化 **§8.2 A5**）、`#795`/`#736`（補強 **§8.2 A2**）、`#743`/`#838`/`#667`（evals 環境隔離與斷尾拒絕）。
> - **本機 R2 實況（`HEAD=cc5e7e0`）**：§5 中 `A3` ✅、`A2`/`B1` 🟡、`A1`/`A4`/`B2`/`B3`/`C1`/`C3` ⬜、`C2` ❌；§8.2 中 `B1`/`B2`/`B3`/`B5`/`B6`/`A2`/`A3` ✅、`B4` ❌、`A1`/`A5` 與 §8.4 7 孤兒 agent ⬜；另抓出 `Drift-1`（`606→981`）與 `Drift-4`（`test/version_test.dart` 漏測第 5 處 `README.zh-TW.md`）。

---

## ⚫ 第六部分：mattpocock/skills 對齊型 Skill 體系比對 (2026-09-18)

> **來源**：<https://github.com/mattpocock/skills>
> **查證方式**：`git clone --depth 1` 至 scratchpad 後逐檔閱讀原始碼（WebFetch 只能取得目錄列表，
> 拿不到檔案內容，故改用 clone）。本地側以 `find` 列出 `.claude/` 全樹、`wc -l` 量測
> `wf-state.sh` 與 hooks 規模、`grep -c` 清點 die/exit 點。以下數據均為實測，非推估。
>
> **定位與第五部分的差異**：§5 的 addyosmani 比的是「**同構但更寬**」——同樣 SKILL.md + slash
> command，面向通用 Web 開發、跨 10+ 平台。本部分比的是「**異構且更窄**」：Matt Pocock 的體系
> 幾乎不做流程強制，把全部賭注押在**開發啟動前的需求對齊**上。README 開宗明義
> "not vibe coding"，四大失效模式第一條就是「你與 agent 之間的誤解」。
>
> **核心結論**：兩者不是同類競品，是**互補的兩半**。他賭「對齊」（把需求磨清楚、建領域語言），
> 我們賭「執行」（把流程釘死在腳本上）。他全 repo 只有 4 個 script（2 個是模板、1 個可選 git
> 護欄、1 個 dev-only symlink），**零 state 持久化、零 orchestrator hook**；我們有 421 行
> `wf-state.sh`（45 個 die/exit）+ 2 個 blocking PreToolUse hook（`2026-09-18` 歷史快照；`2026-12-20 HEAD=cc5e7e0` 現為 `578` 行 `wf-state.sh` + `7` 支 hooks 與 `10` 支 hook tests）。
> 反過來說：**我們整條流程從 STAGE 0a 起就假設「需求已經清楚了」**，而他有整套 `grilling` /
> `grill-with-docs` / `wait-what` 專攻「需求其實不清楚」。這是我們最大的缺口。

### 1. 系統概覽

**mattpocock/skills**：25 個 promoted skills（engineering 18 + productivity 7）、12 個
`in-progress/`、4 個 `misc/`，以 Claude Code plugin 發布（`.claude-plugin/plugin.json`），
每個 skill 並附 `agents/openai.yaml` 供 Codex 讀取。四大失效模式框架：misalignment、
verbosity、broken code、architectural decay。

**gen-dev-workflow**：61 個 skills、14 個 agent profiles、4 個 hooks、3 份 rules、
421 行 `wf-state.sh` 狀態機（7 stages）（`2026-09-18` 當時快照；`2026-12-20 HEAD=cc5e7e0` 現為 **63 個 skills、15 對 agents [8 active + 7 孤兒 0 引用]、7 支 hooks + 10 支 tests、4 份 rules、578 行 `wf-state.sh`、`SKILL.md` 301 行**），深度整合 GitHub Issue/PR/Worktree。

### 2. 機制對位矩陣

| 面向 | mattpocock/skills | gen-dev-workflow | 判定 |
|:---|:---|:---|:---|
| **Skill 數** | 25 promoted + 12 in-progress + 4 misc | 61 skills（gen-dev-workflow 本體 1 主 + 8 references；`2026-09-18` 當時快照，`2026-12-20` 現為 63 skills） | 平手（他組織更清楚） |
| **Hook** | 1 個，opt-in，48 行（`block-dangerous-git.sh`） | 2 個 blocking PreToolUse（stage-check 131 行、delegate-cwd 390 行）+ 2 個 reindex（`2026-09-18` 當時共 4 hooks；`2026-12-20` 現為 7 支 hooks + 10 支 tests） | **我們大勝** |
| **State 持久化** | **無**。零 state 檔、零 resume 概念 | `wf-state.sh` 421 行（`2026-09-18` 當時；`2026-12-20` 現為 `578` 行）、45 個 die/exit、mode/pause_level/session 續接 | **我們大勝** |
| **Script** | 4 個（2 模板、1 護欄、1 dev-only symlink） | wf-state.sh + prepare_issue_dev_workspace.sh + 2 reindex | **我們大勝** |
| **CI** | changesets 自動發版 + `release.yml` | **無 CI**（CLAUDE.md 明載「本機嚴格驗證」） | **他勝** |
| **版本管理** | `.changeset/` 逐項變更記錄 + `sync-plugin-version.mjs` | 手動 4 處版號同步（v1.6.0 已中招；`2026-09-18` 當時，現已擴充為 5 處同步） | **他勝** |
| **跨 harness** | **每個** skill 都配 `agents/openai.yaml` | 61 個 skill（`2026-12-20` 現為 63 個）中僅 5 個有，gen-dev-workflow 本體無 | **他勝** |
| **需求對齊** | `grilling`、`grill-with-docs`、`wait-what`、`to-questionnaire`、`domain-modeling` | STAGE 0a 直接開寫規格，無結構化盤問 | **他大勝** |
| **暫停控制** | 純 prose 約定（"should" / "must"） | `should_pause()` 腳本判定 + 3 檔 pause_level + 棘輪 | **我們大勝** |
| **超大工作** | `wayfinder`：issue tracker 當地圖、fog of war、decision ticket | batch 模式（各自 worktree 依序跑） | **他勝** |
| **寫作紀律** | `writing-for-agents` + `SKILL-MECHANICS`（雙預算、資訊階梯、leading words） | `writing-skills`（來自 superpowers） | **他勝** |
| **PR 生命週期** | `pr` skill 仍在 `in-progress/`，無 review 回覆 | STAGE 4 發 PR → 5 回 review → 6 清 worktree | **我們大勝** |
| **並行/隔離** | 無 worktree 概念 | worktree 隔離 + delegate-cwd 防護 390 行 | **我們大勝** |
| **Model 分級** | 無 | 逐任務選 model（機械性→快／設計判斷→最強） | **我們大勝** |

### 3. 他的關鍵設計（我們沒有的）

#### 3.1 `grilling` 前置盤問——我們最大缺口 ✅ 已補上（2026-09-18）

他的四大失效模式第一條是 misalignment，解法是開發前一輪一輪盤問（`/grill-me` 非程式決策、
`/grill-with-docs` 對齊訪談 + 建領域模型）。我們 STAGE 0a 是 planner 直接產規格，
**誰來確保需求本身沒歪？** 目前只有暫停點給人看一眼。

> **落地狀態**：已新增 `gen-grill` skill 與 STAGE 0·grill 關卡（PR #167）。收斂判準五項：
> 問題定義／觸發場景／成功標準／範圍邊界／**既有覆蓋實查**。最後一項是本 repo 專屬、上游沒有的——
> 因為本 repo 的 misalignment 主因不是「需求沒講清楚」，而是**文件與實況漂移**
> （§D4 照文件字面做完才發現落點錯誤、§P8／§D6／§P19 三次標為待辦實查已完成）。
> 故短路條件只跳過前四項，**既有覆蓋實查一律要跑**。
> 此關卡不是暫停點，也不動狀態機轉移表（維持 `0a→0b→1→2→3→4`）。

#### 3.2 `CONTEXT.md` → `GLOSSARY.md` 領域語言（ubiquitous language · 2026-10-25 隨上游 v1.3.0 更名更新）

把專案黑話寫成單一詞彙表。他舉的例：不寫「課程裡的章節中的課程被實體化時」，
而寫 "the materialization cascade"。既省 token 又讓命名一致。

- **📌 2026-10-25 上游演進（`v1.3.0` · PR #1120 · commit `006a52b` / `d80fa0f`）**：上游已將全 repo 11 個 skill 中的 `CONTEXT.md` 全面更名為 **`GLOSSARY.md`**（多 bounded context 專案則搭配根目錄 `GLOSSARY-MAP.md`），並將格式規範定名為 `GLOSSARY-FORMAT.md`。原因極具好品味：`CONTEXT.md` 極易與 LLM 的 Context Window 或框架的 `BuildContext` 混淆，`GLOSSARY.md` 一眼即知是領域詞彙表。其標準條目格式為：
  - `**Term**: 1-2 sentences — opinionated, concrete, grounded in domain intent.`
  - `_Avoid_: "synonym1", "synonym2"`（明確列出禁止混用的同義詞黑名單）。
- **📌 2026-12-20 上游更正（R1）**：上游 `#1565` 已刪除孤兒 `GLOSSARY-FORMAT.md`（單一 repo 採根目錄 `GLOSSARY.md` 即足，`#1485` 強調表達術語間關係，多 bounded context 才搭 `GLOSSARY-MAP.md`）；本機實查目前尚未建立 `GLOSSARY.md`（`C1` 仍為 `⬜ 提案`）。

**我們的材料已存在但散落**：`mergedTimeline` 歸併、緩衝型 vs 即時查詢型分流、
`onMutate` → `revision` 唯一變更通道、鏈推斷 vs 點查詢——散在 CLAUDE.md 與
`docs/architecture/` 三份文件裡，**沒有一份給 agent 當詞彙表的單一來源**。

#### 3.3 `.out-of-scope/` 被拒絕請求知識庫

每否決一個 enhancement 就寫一份獨立 md，triage 時先查是否撞到舊決議。

**這正咬著我們**：已否決的「±5s 側欄」與「錯誤上下文快照」現在混在本文件 2500+ 行裡，
下次有人再提同一點，沒有任何機制擋。

#### 3.4 `retro` 環境回顧 + mechanical/judgement 二分

跑完 session 後回顧「**environment** 該怎麼改」，分類極準：**mechanical 違規**
（固定語法模式、禁用 API、import 形狀、檔案位置）一律做成 deterministic check
（linter / pre-commit / CI），只有 **judgement call**（跨檔一致性、「符合周邊風格」）
才寫進 `CODING_STANDARDS.md`。**預設是建檢查，不是寫規則。**

附帶一條可直接用的洞見：**coding standard 應由 review agent 背，不是 implementation agent 背**
——implementer 的 context 壓力最大（要探索、寫碼、debug），reviewer 只收 diff，壓力最小。

> **✅ 已落地（2026-10-23，Issue #222）**：已建立獨立 `.claude/skills/retro/SKILL.md`，
> 採用 `disable-model-invocation: true` 專供使用者在 session / PR / worktree 結束後調用；
> 嚴格落實二分診斷樹（Mechanical 違規產出自動化檢查腳本，禁止塞進 prompt/rules；Judgement 項目才產出規範條款修訂建議）；
> 並於 `gen-dev-workflow` STAGE 6 結尾提供 `/retro` 引導建議。

#### 3.5 `writing-for-agents` 的雙預算模型

- **context load**：常駐 context 的成本（skill description、CLAUDE.md 每一行，每輪都在燒）
- **cognitive load**：人要記得有哪些文件存在的成本。**不是要最小化的成本**——它是人類自主權的代價

以及 **negation 是失效模式**：「不要做 X」會把 X 拉進 context 反而更易觸發
（_don't think of an elephant_），應改寫成正面目標。

**我們中招**：`gen-dev-workflow/SKILL.md` 裡「**絕不**把整條 orchestrator 包成單一 Workflow」
「**禁止**」「**不可越界**」密集出現。按此理論，現行寫法反而在強化被禁行為。

#### 3.6 user-invoked vs model-invoked 二分

`disable-model-invocation: true` 的 skill **description 不進 context**，零 context load，
代價是人要記得它存在（cognitive load）。判準：**只有「agent 必須自己搆到」或「其他 skill 必須呼叫」
才用 model-invoked**。

**我們中招**：`gen-dev-workflow` 的 description 是 **13 行**（`2026-09-18` 當時；`2026-12-20 HEAD=cc5e7e0` 現為 **8 行 `652 chars` YAML block**，仍屬全體 63 個 skill 中最長且含觸發詞清單），每一輪都在燒，
而它**本來就只可能由人觸發**。

#### 3.7 `wizard` 互動式 bash 精靈

給「只有人能做的步驟」（開第三方 dashboard、貼 API key、設 CI secret）產一支引導腳本：
階段進度、確認關卡、跨平台開 URL（含 WSL）、隱藏輸入、`.env` 冪等 upsert、`gh secret` 寫入。
模板（`template.sh`）標記線以上的 library 不得手改——一致性即是重點。

#### 3.8 `wayfinder` fog of war

超大需求（一個 session 裝不下）用 issue tracker 當**共享地圖**：map issue + decision tickets，
每 ticket 一個 100K token session 可解的決策。核心概念是 **fog of war**——刻意不畫還看不見的部分；
判準是「**現在能不能把問題講清楚**」而非「現在能不能答」。另有 **Not yet specified**（範圍內但還不夠銳利）
vs **Out of scope**（超出目的地，永不畢業）的明確二分。

### 4. 我們的關鍵優勢（他沒有的）

1. **程式強制 vs 散文自律**——決定性差異。他的暫停點、流程順序全靠 prose 寫 "should"／"must"；
   我們 `stage-done` → `advance --confirmed` 是**棘輪**，未確認就 `advance` 腳本直接拒絕，
   `wf-guard-stage-check.sh` 用 `exit 2` 真的擋得住。**他的 agent 想跳過哪一步，沒有任何東西攔得住。**
2. **Session 續接**——他的 `handoff` 是「寫交接文件到 /tmp」再由人工貼給下個 session；
   我們有 state 檔 + `--mode jump` + token budget gate 自動保存切換。**他無 resume 概念。**
3. **Worktree 隔離並行**——多 workflow 同 repo 並跑、state 天然分離。他完全沒碰。
4. **委派紀律 + cwd 防護**——390 行專擋「派發時 prompt 沒寫目標 worktree 絕對路徑」。
   他的多 agent 只有 wayfinder 裡「fire research subagents」一句話。
5. **完整 PR 生命週期**——他的 `pr` skill 還在 `in-progress/`，review 回覆完全沒有。
6. **Model 分級策略**——逐任務選 model。他無此概念。

### 5. 建議借鏡（按投報比排序）

| 順位 | 借鏡項 | 做法 | effort | 狀態 |
|:---:|:---|:---|:---:|:---|
| 1 | **C1** `GLOSSARY.md` 領域詞彙表（原 `CONTEXT.md`） | repo 根目錄新建 `GLOSSARY.md`（隨上游 v1.3.0 `006a52b` 更名；`#1565` 已刪孤兒 `GLOSSARY-FORMAT.md`，單一 repo 不另建格式檔，`#1485` 強調表達術語間關係），採 `**Term**: 定義` + `_Avoid_: 禁用同義詞` 格式，收攏 `mergedTimeline`／緩衝型 vs 即時查詢型／`onMutate` 唯一變更通道／鏈推斷 等既有黑話 | 低 | ⬜ 提案（2026-12-20 核對：未建 `GLOSSARY.md`） |
| 2 | **C2** `gen-dev-workflow` 改 user-invoked + 跨 skill 呼叫不變式 | frontmatter 加 `disable-model-invocation: true`，description（`2026-09-18` 原 13 行，`2026-12-20` 現為 8 行 `652 chars`）砍成 1 行；遵守上游 PR #878/#880 不變式（禁由 Skill tool 呼叫 `user-invoked` skill），並對齊 `#714` 與 `#1455`（`scripts/check-frontmatter.mjs` strict YAML `uniqueKeys: true` parser，結合 §8.2 A1） | 極低 | ⬜ 提案（2026-12-20 吸納 `#1455` / `#714`） |
| 3 | **C3** `.out-of-scope/` 拒絕決議 KB | 每個否決提案獨立一檔，STAGE 0a 先查（上游增至 11 份 `.out-of-scope/*.md`，含 `#1607` `grilling-question-metadata.md`、`#1578` `doc-landing-flow.md`、`#1567` `harness-name-collisions.md` 為新範例） | 低 | ⬜ 提案（2026-12-20 核對：未建 `.out-of-scope/`） |
| 4 | **C4** STAGE 0a 前插 grilling 關卡 | 新增一問一答 skill，盤問到需求收斂才進 planner（`2026-12-20` 上游 `#1553`/`#1574` 補「subagent 探索期不發問、可查事實全查完才叫 done」，可搭 `pstack` `#1324`/`#1326` `/reframe` 模糊需求定名作為選用前導） | 中 | ✅ 已完成（2026-09-18，PR #167）|
| 5 | **C5** `retro` + mechanical/judgement 二分 | 加 retro skill（上游 v1.3.0 `2aecca1` 已畢業入列 `engineering/`，`#1363` `ea` 採「每 5 個 subagent 抽樣跑 1 次 retro，優先挑有 friction 者」作節奏參考）；規則先問「能不能做成 lint/hook」，能就別寫進文件 | 中 | ✅ 已完成（2026-10-23，Issue #222） |
| 6 | ~~**C6** coding standard 移交 reviewer~~ | ~~風格規則從 implementer 派發模板移到 verifier/reviewer~~ — ❌ 不排程（2026-09-25）：前提不成立。原構想借鑑人類團隊分工（developer 內化規範、reviewer 把關），但 LLM agent 無持久記憶——不在 context 裡 = 不存在。implementer 不載入 style guide 就會違反規範，reviewer 退回後重做的總 token 消耗反而更高。`always_on` 是正確選擇，implementer 需要在寫 code 的當下就知道規範，不能事後補救。PR #174 實測確認，已關閉 | ~~中~~ | ❌ 不排程（2026-09-25，PR #174） |
| 7 | **C7** negation → positive 重寫 | SKILL.md 裡「絕不 X」「禁止 X」改寫成正面目標（結合 §2.7 S5：可砍散文贅字，但須保留抗壓反駁理由於表格內） | 中 | ⬜ 提案 |
| 8 | **C8** 版號一致性自動檢查 | 一支 script 檢查 4 處版號（與 §8.5 的 B6 同源，已於 B6 完成；`2026-12-20` 擴充為 5 處同步後 `test/version_test.dart` 漏測第 5 處列為 `Drift-4`） | 低 | ✅ 已完成（2026-09-24，PR #173）|
| 9 | **C9** 核心 skill 補 `agents/openai.yaml` | 目前 61 個 skill（`2026-12-20` 現為 63 個）仍僅 5 個有（`branch-diff-code-review`、`branch-ticket-issue-doc`、`branch-ticket-solution-advisor`、`issue-spec-prep`、`gen-dev-worktree`），`gen-dev-workflow` 本體無 | 中 | ⬜ 提案 |
| 10 | **C10** `wayfinder` fog of war | 超大需求用 issue tracker 當地圖、decision ticket 逐一解 | 高 | ⬜ 提案 |
| 11 | **C11** `grilling` 預設同意問法（Yes-default framing） | 上游 `95249b0` / `85f83d3`：問題措辭設計成**使用者回 `yes` 即直接採納推薦選項 `➡️`**，且多題/追問以 `---` 分隔。已於 `d8bd1b8` 引入，並經 Issue #240 明文化與正面防護落實 | 極低 | ✅ 已完成（2026-11-03，Issue #240） |
| 12 | **C12** `diagnosing-bugs` 強制突變 diff 證明與敏感資訊遮罩 | 上游 `f3fc563` / `efce423`：若為重現紅燈而手動改壞代碼或 fixture，**必須先與乾淨版本 `diff` 證明突變確實落地**才信紅燈；擷取 log 寫入報告時強制將 secret 遮罩為 `<REDACTED>` | 極低 | ⬜ 提案（2026-10-25 新增） |
| 13 | **C13** `tdd` 測試接縫（Seam）雙向標註 + Mock Drift 防護 | 上游 `3f59913`：提議測試邊界時每個 seam 強制附一行**「能抓到什麼／會漏掉什麼」**；**`2026-12-20` 吸納 `#1580`（`5bcbaba`）第 4 種反模式 Mock drift**：boundary mock 嚴禁回傳/拋出真實依賴永遠不會發生的行為，mock 行為須源自錄製回應、真實型別或契約測試 | 極低 | ⬜ 提案（2026-10-25 新增；2026-12-20 吸納 `#1580`） |
| 14 | **C14** `ea`（原 `chief-of-staff`）歷史事實標記紀律（消滅狀態欄漂移） | 上游 `5beb35b`（已於 `#1612` `4cf254e` 更名為 `skills/in-progress/ea/SKILL.md`）：**"Write history, not the present: never write 'currently', 'now' or 'is' about code without a date or commit beside it."** 強制所有架構與腦力激盪文件描述程式碼現況時必帶日期或 `commit SHA`，從根源根治狀態欄漂移 | 極低 | 🟡 部分口頭遵守、無規則強制（2026-12-20 R2 核對） |

> **⚠️ C9 的命名陷阱**：`skills/<name>/agents/openai.yaml` 是**該 skill 的 Codex UI metadata**
> （`interface.display_name`／`short_description`／`policy.allow_implicit_invocation`），
> 與 `.claude/agents/*.md`（14 個〔`2026-12-20` 現為 15 對：8 active + 7 孤兒〕Claude Code **subagent** 定義：planner、implementer、reviewer…）
> **是兩個無關的東西**，只是名字都叫 agents。補 C9 不會影響現有 subagent。

### 6. 刻意不學

| 上游有、我們不採用 | 理由 |
|:---|:---|
| prose-only 流程強制 | 我們的腳本棘輪嚴格更強，採用等於**退化**（上游 `.out-of-scope/subagent-recursion.md` `4d04daa` 亦正式承認：阻止 subagent 遞迴是 harness 的責任，不該靠 skill 散文約束） |
| `handoff` 寫到 /tmp 靠人工轉貼 | 我們的 state 檔 + jump mode 是上位替代 |
| 無 worktree 隔離 | 我們的並行隔離是硬需求，不可回退 |
| issue tracker 當 wayfinder 地圖（全面採用） | 本專案單人單 repo，C10 僅在真遇到超大需求時才值得 |
| 專用 `resolving-merge-conflicts` skill | 上游於 `daa01d8` 自行刪除該 skill，證實原生 agent 即可處理 git merge 衝突，無須浪費專屬 skill |

> **📌 C1–C14 共 14 項，截至 2026-12-20 已完成 4 項（C4, C5, C8/B6, C11）、1 項不排程（C6）、1 項部分口頭遵守（C14 🟡），其餘 8 項為 ⬜ 提案（C1, C2, C3, C7, C9, C10, C12, C13）。**
> 任一項落地後應立即回寫本表。C8 與 §8.5 的 B6 同源，已於 2026-09-24 透過 PR #173 合併落地完成；C5 於 2026-10-23 透過 PR #223 完成；C11 於 2026-11-03 透過 Issue #240 完成。
>
> **📌 2026-10-25 追蹤更新（基準 `c55ee46` [2026-09-18] → 最新 `v1.3.1` `5beb35b` [2026-10-19]，+74 commits）**：
> 1. **`CONTEXT.md` 全面更名為 `GLOSSARY.md` / `GLOSSARY-MAP.md`**（v1.3.0 PR #1120 `006a52b`）：已同步更新上方 §6.3.2 與 **C1**。
> 2. **`retro`、`pr`、`implement-spec` 正式畢業移入 `engineering/`**（v1.3.0 `2aecca1`，v1.3.1 PR #1121 將 `retro` 串入 `code-review` 與 `diagnosing-bugs` 收尾），並刪除多餘的 `resolving-merge-conflicts`（`daa01d8`）。
> 3. **跨 Skill 呼叫語法與 User-Invoked 邊界鎖定**（PR #878 `e3e547b`、PR #880 `1dab982`）與 **YAML Frontmatter 冒號解析踩坑**（PR #911 `4f28947`）：已同步併入 **C2** 與 **§8.2 A1**。
> 4. **四項極低成本微設計（C11–C14）**：從 `grilling`、`diagnosing-bugs`、`tdd` 與新增之 `chief-of-staff` 提煉入表。
>
> **C4 的落地形式與原提案有出入**：實作前實查證偽了「需缺一問一答機制」這個前提——
> `brainstorming` 早已具備一次一問的提問紀律，真正的缺口是 `gen-dev-workflow` 對它**零引用**。
> 故 `gen-grill` 不自帶問法、也不呼叫 `brainstorming`（後者終態是 `writing-plans`，不會回到呼叫端），
> 只做三件事：判定五項判準是否齊備、盤問缺漏項、產出 brief。它**不產生任何文件**，
> 唯一產出是印在對話裡的 brief。詳見 `docs/features/2026-09-18-grilling-gate.md`。
>
> **📌 2026-12-20 上游追蹤與本機實況校正（R1 + R2 · `mattpocock/skills`）**：
> - **Repository**：<https://github.com/mattpocock/skills>（HTTP 200 Active，`archived: false`，**353,061★**，最新 Release / Tag **`v1.3.2`** `2026-10-29T10:27:41Z`，tag commit `d1478fcb140db0b93c0c8df17bcfd311844749d0` / `d1478fc`；`HEAD` `6634aff3416b6cd9cc6ac825ab68349096ff35eb` / `6634aff` `2026-12-19T08:54:59Z`）。
> - **自 `v1.3.1` `5beb35b` 以來變化**：**+74 commits**（`v1.3.2` 佔 +4，`main` 未發版區 +70）；現為 **39 個 `SKILL.md`**（20 `engineering/` + 7 `productivity/` + 9 `in-progress/` + 3 `misc/`）與 11 個 `.out-of-scope/*.md`。
> - **關鍵演進吸收**：`#1565` 刪除孤兒 `GLOSSARY-FORMAT.md`（修正 **C1**）、`#1455` 新增 `scripts/check-frontmatter.mjs` strict YAML `uniqueKeys: true` parser（補強 **C2** 與 **§8.2 A1**）、`#1607`/`#1578`/`#1567` 擴充 `.out-of-scope/`（補強 **C3**）、`#1553`/`#1574` `grilling` 探索期禁問與查證完才算 done（補充 **C4**）、`#1363` `ea` 每 5 個 subagent 抽樣 1 次 retro（補充 **C5**）、`#1580` **Mock drift** 反模式（併入 **C13**）、`#1612` (`4cf254e`) `chief-of-staff` 更名為 `skills/in-progress/ea/SKILL.md`（修正 **C14**）；另 `#1341` 強制 fresh subagent、`#1605` 移除 `code-review` 400 字上限、`#1554` `handoff` 強制壓日期。
> - **本機 R2 實況（`HEAD=cc5e7e0`）**：`C4`/`C5`/`C8`/`C11` ✅ 已完成、`C6` ❌ 不排程、`C14` 🟡 部分口頭遵守且無規則強制、`C1`/`C2`/`C3`/`C7`/`C9`/`C10`/`C12`/`C13` ⬜ 未實作（`GLOSSARY.md` 與 `.out-of-scope/` 皆未建立）。

---

## ⚪ 第七部分：Nanako0129/pilotfish 微觀派發策略體系比對 (2026-09-26)

> **來源**：<https://github.com/Nanako0129/pilotfish>
> **查證方式**：檢索 GitHub 原始碼樹、讀取 `plugin/hooks/hooks.json`、`plugin/agents/*.md`、
> `plugin/policy/sessionstart.txt` 與 `benchmarks/`（涵蓋 `dispatch-brake/` 與 `spontaneous-dispatch/`）。
>
> **定位與前幾部分的差異**：
> §5 的 addyosmani 比的是「廣度與標準化 Tooling」、§6 的 mattpocock 比的是「前端需求對齊與心理學預算」。
> 本部分比的是「**微觀模型經濟學與派發控制 (Micro-Economics & Dispatch Control)**」——
> 如何在單一 Session 內部壓低算力成本、消除 LLM 主對話的懶惰化無謂派發，以及瓦解人類對 Plan 審查的橡皮圖章盲審。
>
> **核心結論**：兩者解決不同層級問題。
> 他是純 Prompt 策略層 + 輕量 SessionStart Hook，**零狀態持久化、零 Worktree 隔離、零 PreToolUse 系統級阻斷**；
> 我們有完整的宏觀 SDLC 狀態機、Git Worktree 實體命名空間、以及作業系統級 Git 差集監控 Sensor。
> 但他在**「計畫機器對抗初審」**、**「派發煞車」**與**「驗收三值契約」**上具備極佳的工程品味，
> 能直接補足我們在細粒度調度上的盲點。

### 1. 系統概覽

**Nanako0129/pilotfish**：基於 Claude Code 生態的多模型協同調度策略（源自 `@miyago9267/pilotfish-codex`）。
核心哲學是 "Frontier plans, cheaper models execute, fresh context verifies"。定義了 8 個專門角色
（Haiku scout、Sonnet mech-executor、Sonnet executor、Opus plan-verifier、Opus verifier、Opus security 等），
透過 `SessionStart` Hook 注入全域策略，並內建 Dispatch Brake 與基準測試套件。

**gen-dev-workflow**：全週期確定性開發作業系統。狀態機 `wf-state.sh`（421 行原子寫入〔`2026-09-26` 歷史快照；`2026-12-20 HEAD=cc5e7e0` 現為 `578` 行〕）、
Git Worktree 實體目錄隔離、PreToolUse/PostToolUse 阻斷與差集 Sensor、五視角審查矩陣、
以及完整的 Issue → Worktree → PR → Review 回覆 → Worktree 清理閉環。

### 2. 機制對位矩陣

| 面向 | Nanako0129/pilotfish | gen-dev-workflow | 判定 |
|:---|:---|:---|:---|
| **核心定位** | 單一 Session 內的微觀任務路由、模型經濟學與派發煞車 | 宏觀全生命週期 SDLC 開發作業系統 | 互補層次 |
| **State 持久化** | **無**。零狀態檔，依賴 Session 上下文與 SessionStart 重新注入 | `wf-state.sh` 421 行（`2026-12-20` 現為 578 行）原子寫入、Schema 校驗、棘輪狀態檔 | **我們完勝** |
| **工作區隔離** | **無**。單一預設目錄，多任務/多終端並行必定互踩代碼 | 物理 Git Worktree 隔離 + 獨立 state 檔，零衝突 | **我們完勝** |
| **系統攔截防護** | 純 Prompt 政策軟約束（無 PreToolUse 阻斷腳本） | 實體 `Pre/PostToolUse` Bash 攔截（Git 差集 Sensor + Stage Check） | **我們完勝** |
| **計畫前置審查** | `plan-verifier` (Opus) 對抗式審查，強制輸出 `READY` / `REVISE` | Stage 0b 產出計畫後直接暫停等人肉批准（易流於橡皮圖章） | **他大勝** |
| **微任務派發控制** | 內建 `Dispatch Brake`，有 benchmark 量化防範主模型神經質派發 | 依賴自然語言約定，微小改動容易盲目開子進程 | **他勝** |
| **驗收契約設計** | 獨立 Context + 強制三態 (`CONFIRMED / REFUTED / INCONCLUSIVE`) | Stage 2 Verifier + Stage 3 多 Angle 審查（自然語言報告收斂） | **他勝**（格式更乾脆） |
| **模型分級光譜** | 8 角色極精細分級（Haiku scout 到 Opus verifier） | 逐任務動態分級（排斥 Haiku，基於首端可信度考量） | 各有取捨（見刻意不學） |
| **PR 生命週期** | 無完整 PR 發布、Review 回覆與清理閉環 | STAGE 4 發 PR → 5 回覆 Review → 6 同步文件與清理 Worktree | **我們完勝** |

### 3. 他的關鍵設計（我們沒有的）

#### 3.1 `plan-verifier` (Opus) 機器對抗初審——破除人類橡皮圖章 — ✅ 已完成（2026-09-27 · Issue #181）
在 STAGE 0b Plan 產出之後，通常由人類開發者檢閱確認。實務上開發者常因心智疲勞或信任慣性，
未細究邊界條件與資料結構就直接按 Enter 放行，將架構缺陷放行到 STAGE 2。
pilotfish 的 `plan-verifier` 以**全新上下文的獨立 Opus** 扮演挑刺者：
檢驗資料結構是否最小化、邊界情況是否已消滅、異動範圍是否過度發散、是否具備回滾措施，
並強制輸出 `READY`（放行給人類）或 `REVISE`（打回給 planner 重改）。

#### 3.2 `Dispatch Brake` (派發煞車)——消滅微任務的調度延遲 — ✅ 已完成（2026-10-01 · Issue #187）
LLM 在具備 Subagent 能力後常出現「懶惰化派發」現象：連讀取單一檔案或改動 2 行代碼，
都下意識啟動子進程，導致浪費數萬 Token 與數十秒的冷啟動延遲。
現已於 `SKILL.md` 與 `delegation-and-parallel.md` 嵌入「派發煞車」硬門檻：規範單檔 ≤ 20 行且無公共 API 變更之微任務**必須留在主進程原地修改與跑測**，嚴禁派發子進程。

#### 3.3 驗收契約階層化 (`PASS / FAIL: CODE / FAIL: INFRA`) — ✅ 已完成（2026-10-23 · Issue #218）
現行 Verifier 報告常以長篇 Markdown 呈現，結論隱含在文字中，容易使主指揮產生誤判；且舊式論文術語（如 `INCONCLUSIVE`）不直覺，難以第一眼辨識成敗。
已於 `.claude/agents/verifier.md`、`.agents/agents/verifier.yaml`、`SKILL.md` 與 `delegation-and-parallel.md` 建立標準化階層式契約（對齊 HTTP 狀態碼架構）：
- **首行頂格輸出狀態前綴**：`PASS`（2xx 放行）/ `FAIL: CODE: <簡述>`（4xx 代碼缺陷）/ `FAIL: INFRA: <簡述>`（5xx 環境故障）。
- **狀態與路由標準**：`PASS` 需符合規格並引述測試全綠與分析基線數據；`FAIL: CODE` 需附具體反駁證據退回實作端修復；`FAIL: INFRA` 表明非代碼之環境受阻，主流程自動同 tier 重試 1 次，仍未定則暫停求助人類。
- **硬性角色邊界**：維持 `enable_write_tools: false`，嚴禁 Verifier 修改代碼，杜絕「球員兼裁判」與結論模糊。

#### 3.4 逐次派發動態 `effort` 覆寫 + Reviewer 下限鎖定（Floor）+ `"Explicit instruction:"` 觸發前綴（2026-10-25 新增 · 上游 v1.5.0 #98）
Claude Code ≥ 2.1.292 在 `Agent` 工具新增了執行期 `effort` 參數（修正本文件 §8.2 B5 於 2026-10-03 記錄「CLI 不支援執行期 `effort` 參數」之歷史限制）。
pilotfish v1.5.0（commit `44a2140`）透過 `benchmarks/effort-selection/` 實測揭露三個關鍵事實：
1. **工具描述閘門（Prompt Gate）**：因為 Claude Code 內建 `Agent` 工具說明寫著「僅在明確指示時才傳遞 `effort`」，一般策略句子只讓主模型在 **1/14** 次派發中帶上 `effort`；但只要加上字面錨點 `"Explicit instruction: on each <role> call pass Agent effort per task difficulty/ambiguity/risk; role effort=default; floor: verifiers medium, security-reviewer high"`，觸發率立刻從 1/14 躍升至 **16/16（Plugin）與 17/17（Template）**。
2. **Reviewer 下限鎖定（Reviewer Floor）**：允許主指揮依任務難度動態調整 executor 的 `effort`，但對審查角色強制鎖死下限（`verifier` / `plan-verifier` ≥ `medium`、`security-reviewer` ≥ `high`），防止主指揮為省錢把驗收守門員一起降智。
3. **A/B 成本效益實測**：在 40 題 Aider Polyglot + 20 題 SWE-bench Verified 中等難度題目上，動態 `effort` 與固定 frontmatter 預設值同為 **55/60** 通過、成本僅差 **1.1%**——證明 **Agent frontmatter 預設值（§8.2 B5）已吃下 99% 基本盤**，動態 `effort` 僅需作為極簡單/極高風險任務的微調手段。

### 4. 我們的關鍵優勢（他沒有的）

1. **以實體 Worktree 消滅並行複雜度**：不搞複雜的分散式鎖，直接利用 Git 核心機制進行物理目錄隔離，
   多個 workflow 或終端同時跑彼此零衝突。
2. **終結「幻覺聲明」的 Sensor 防線**：`wf-guard-delegate-cwd.sh` 透過前後 Git 快照差集比對，
   能在作業系統層直接抓出子進程「宣稱在 Worktree 寫檔、實際動了主 Repo」的真實越權。
3. **確定性狀態機 (`wf-state.sh`)**：Bash + `jq` 原子寫入與棘輪機制，
   保證流程進度不會因 Session compact 或網路當機而遺失，具備完備的 `--mode jump` 續接能力。
4. **全生命週期閉環**：涵蓋需求盤問（Grill）、任務拆分、TDD 實作、五視角審查、PR 產出、
   PR Review 意見自動回覆（Stage 5）與合併後 Worktree 清理與文件回寫（Stage 6）。

### 5. 建議借鏡（待優化項目，D1–D4）

| 順位 | 借鏡項 | 做法 | effort | 狀態 |
|:---:|:---|:---|:---:|:---|
| 1 | **D1** STAGE 0b Plan 機器對抗初審 (`plan-verifier`) | Plan 產出後、問人確認前，自動起獨立 Opus 審查資料結構與回滾邊界，輸出 `READY`/`REVISE`（`2026-12-20` 上游 `v1.6.0 #101` 收斂為 4 類觸發條件 + intent 重述 + 兩次 `REVISE` 後逐條 disposition 熔斷，可作 token 成本調節參考） | 中 | ✅ 已完成（2026-09-27 · Issue #181） |
| 2 | **D2** STAGE 2 引入「派發煞車」硬門檻 (`Dispatch Brake`) | 明定單檔 ≤ 20 行且無公共 API 變更之微任務強制主進程原地修改，不派發 subagent | 低 | ✅ 已完成（2026-10-01 · Issue #187） |
| 3 | **D3** Verifier 驗收契約階層化 | 規範 STAGE 2/3 Verifier 必須以 `PASS / FAIL: CODE / FAIL: INFRA` 開頭且嚴禁修改代碼（`2026-12-20` 上游 `v1.6.0 #101/#102/#105` 明定無行為影響之 wording/count mismatch 降為 `P3` 非阻塞，與 `A2` 互補） | 低 | ✅ 已完成（2026-10-23 · Issue #218） |
| 4 | **D4** `Agent` 執行期 `effort` 動態覆寫 + Reviewer 下限鎖定（Floor） | 在 `delegation-and-parallel.md` 補充 Claude Code ≥ 2.1.292 之 `Agent` runtime `effort` 觸發句式（`"Explicit instruction: ..."`）與 Verifier/Reviewer 不可降級之 Floor 鐵律；**`2026-12-20` 吸納 `#106` `docs/enforcement.md` `line 38`**：直接在既有 `PreToolUse(Agent)` hook（`wf-guard-stage-check.sh`）檢查 `model` 覆寫與 `effort` 下限，將 D4 從純文字 Guide 升級為 Sensor | 極低 | ⬜ 提案（2026-10-25 新增；2026-12-20 吸納 `#106`） |

### 6. 刻意不學（保持 Good Taste 的底線）

| 上游有、我們不採用 | 理由 |
|:---|:---|
| **STAGE 0a 解除 Haiku 封印（`scout` 偵察兵）** | **實用主義否決「偽效益 (False Economy)」，但隨 Haiku 5.5 實測數據精確化邊界**。<br>• **原判準（對跨模組架構探索仍成立）**：STAGE 0a 是整條流水線的根（Root），首端一旦漏查依賴或誤判型別契約，下游 Planner（即便用 Opus）也會產出錯誤計畫。<br>• **📌 2026-10-25 實測校準（上游 v1.4.2 → v1.4.3 #96 `168e5cd`）**：上游其實在 v1.4.2（`3bcefac`）也因幻覺報告一度將 `scout` 改回 Sonnet；直到 Claude Code ≥ 2.1.293 將 `haiku` 別名升級至 `claude-haiku-5-5` 後，上游建立 `benchmarks/scout-haiku-probe/`（20 道只讀 `Read/Glob/Grep` 定位題 × 2 輪）：**Haiku 5.5 在 `effort: low` 下拿到 40/40 全對、0 捏造行號**（反觀 Haiku 4.5 錯 2 題、Sonnet 5.5 `low` 錯 1 題，且調高 Haiku 5.5 effort 不增加準確率只耗時）。<br>• **我們的結論**：對於「已知符號或檔案路徑的純機械定位」，Haiku 5.5（`effort: low`）已具備實證可靠性；但本專案 STAGE 0a 的 `explorer` 同時承擔「既有覆蓋實查與跨檔案架構綜整」，仍維持 Sonnet 保底。 |
| 放棄 Worktree 走向單一工作目錄 | 多任務並行與 PR Review 迭代時，實體 Worktree 是防止代碼污染的唯一正解。 |
| 放棄狀態機走向純 Prompt 軟約束 | Prompt 的道德勸說在生產環境終會破防，作業系統級的 Exit 2 阻斷與磁碟原子狀態才是真防線。 |
| **將阻斷守衛改掛 `SubagentStart`** | **實證否決「偽攔截 (False Interception)」**。官方文件與社群實證顯示 `SubagentStart` 是純觀察型生命週期事件，其 exit 2 退出碼與 deny 決策會被 Claude Code runtime 忽略，無法阻止 subagent 建立與執行。若盲目改掛，將使 STAGE 5 防線全面失效。堅守 `PreToolUse` 作為唯一阻斷點，並以 `"onFailure": "block"` 達成 fail-closed。 |

> **📌 D1–D4 共 4 項：截至 2026-12-20 已完成 3 項（D1 於 2026-09-27、D2 於 2026-10-01、D3 於 2026-10-23 落地）、1 項為 ⬜ 提案（D4）。**
>
> **📌 2026-10-25 追蹤更新（基準 `v1.4.2` `aa595da` [2026-09-26] → 最新 `v1.5.0` `40d170e` [2026-10-10]，+14 commits）**：
> 1. **v1.4.3（PR #96 `168e5cd`）**：完成 Haiku 5.5 `scout` 實證基準測試（40/40），已更新於 §7.6。
> 2. **v1.5.0（PR #98 `44a2140`、PR #99 `efbf386`）**：支援 Claude Code ≥ 2.1.292 逐次派發 `effort` 參數、Reviewer Floor 與 `"Explicit instruction:"` 觸發前綴（已收錄為 **D4** 並回補 §8.2 B5 註記）；macOS/Linux Plugin 移除 beta 標籤正式 GA。
>
> **📌 2026-12-20 上游追蹤與本機實況校正（R1 + R2 · `Nanako0129/pilotfish`）**：
> - **Repository**：<https://github.com/Nanako0129/pilotfish>（HTTP 200 Active，`archived: false`，**723★**，最新 Release / Tag **`v1.8.0`** `2026-12-09T14:17:15Z`，tag commit `f80453ffa27d319098125d4913e0fe6e1e21c80a` / `f80453f`；`HEAD` `78ce4c3a705e6312932df2e09582013a02026c38` / `78ce4c3` `2026-12-18T02:58:34Z`）。
> - **自 `v1.5.0` `40d170e` 以來變化**：**+74 commits / +4 releases**（`v1.6.0`–`v1.8.0` + post-`v1.8.0` `#112`–`#117`）。
> - **關鍵演進吸收**：`v1.6.0 #101`（收斂 `plan-verifier` 為 4 類觸發 + intent 重述 + 2 次 `REVISE` disposition → 補充 **D1**）、`#101`/`#102`/`#105`（`P3` wording/count mismatch 非阻塞邊界 → 補充 **D3**）、`#106` `docs/enforcement.md`（SHA-256 8-hex digest 鎖定 37 條規則強制力，坦承 30/37 為純文字並指出 `line 38` 應在 `PreToolUse(Agent)` 強制檢查 `model` 覆寫與 `effort` 下限 → 併入 **D4** 於 `wf-guard-stage-check.sh` 落實）；`v1.7.0–v1.8.0` 新增 `plugin-agy`（`pilotfish-swarm` + `model-floor.sh` + `docs/agy-parity.md`）與 `plugin-pi`（`#112`–`#117` fail-closed 角色註冊與 placeholder 佔位）。
> - **本機 R2 實況（`HEAD=cc5e7e0`）**：`D1`（Issue #181）、`D2`（Issue #187）、`D3`（Issue #218）均已 ✅ 完成；`D4` 仍為 `⬜ 未實作`（`wf-guard-stage-check.sh` 尚未檢查 `model` 覆寫與 `effort` 下限）。

---

## 🟣 第八部分：cursor/plugins/pstack (`poteto-mode`) 深度工程與跨模型對抗體系比對 (2026-10-25)

> **來源**：<https://github.com/cursor/plugins/tree/main/pstack>（作者：Lauren Tan `@poteto`，Cursor 核心工程師、React Core / React Compiler 團隊成員）
> **查證基準**：`v0.15.32`（commit `9580c23696ac8d7abed0c166f2f9918800afb819`，`2026-10-23`）。以 `git clone --depth 1` 下載完整原始碼樹，逐檔實讀 `plugin.json`、`README.md`、`docs/harness/claude-code.md`、`skills/poteto-mode/SKILL.md`、23 份 playbooks、關鍵情境 skills（`interrogate`、`correct`、`reflect`、`blast-radius`、`architect`、`arena`、`swarm`、`show-me-your-work`、`no-comments`、`benchmark-checklist`、`statechart`、`ketchup`、`sharpen`、`why`）與隨附腳本（`check-plan.mjs`、`worktree-audit.sh`、`log.sh`）。
>
> **定位與前幾部分的差異**：
> - §5 `addyosmani/agent-skills` 比的是**橫向廣度與 CI 規範**（25 通用 skills + `skill-lint.js`）。
> - §6 `mattpocock/skills` 比的是**啟動前的需求對齊與認知預算**（`grilling`、`GLOSSARY.md`、`retro`）。
> - §7 `Nanako0129/pilotfish` 比的是**單一 Session 內的微觀成本路由與派發煞車**（`plan-verifier`、`Dispatch Brake`、三態契約）。
> - 本部分 `pstack` 則是**「Go deep first, fearless parallelism, anti-slop & cross-model verification」的深度工程實戰體系**：開宗明義反對 AI Slop 與追求 LOC 產量（_"the goal is not to maximize loc, in fact it's the opposite. pstack helps you write less, but higher quality code"_），與本專案的 **Linus 模式 + Ponytail 極簡紀律** 在哲學底層高度共鳴，且在**跨模型家族對抗（Opus 5.5 + Grok 4.7）**、**錯誤根因結構化防禦升級（`/correct`）**、**爆炸半徑實證階梯（`/blast-radius`）**與**長任務決策軌跡稽核（`/show-me-your-work`）**上給出了極具工程品味的具體解法。

### 1. 系統概覽

**`cursor/plugins/pstack`（`v0.15.32`）**：共 162 個檔案，由五大模組構成：
1. **單一主入口路由器（`/poteto-mode`）+ 23 份 Playbooks**：使用者日常只需輸入 `/poteto-mode <任務>`，自動匹配 23 種標準作業劇本（`investigation`、`bug-fix`、`perf-issue`、`hillclimb`、`runtime-forensics`、`trace-forensics`、`feature`、`refactoring`、`prototype`、`visual-parity`、`authoring-a-skill`、`eval`、`babysit`、`shipping`、`autonomous-run`、`orchestrate`、`autopilot-full`、`autopilot-stack`、`session-pickup`、`pause-safely`、`multi-phase-plan`、`worktree-cleanup`、`opening-a-pr`），將步驟逐字複製為 todo list 後依序調用底層 skill。
2. **34 個情境化 Skills**：涵蓋理解與考古（`/how`、`/why`、`/recall`、`/teach`）、設計與試作（`/architect`、`/arena`、`/sharpen`、`/in-your-own-words`）、多模型驗收與壓力測試（`/interrogate`、`/swarm`、`/blast-radius`、`/benchmark-checklist`、`/statechart`）、反 Slop 與註解獵殺（`/unslop`、`/no-comments`、`/technical-writing`、`/bro`）、以及長任務治理與環境演化（`/show-me-your-work`、`/reflect`、`/correct`、`/ketchup`）。
3. **24 個原子化工程原則（`skills/principle-*/SKILL.md`）**：分屬 Core（10）、Architecture（6）、Verification（5）、Delegation（2）、Meta（1）。`poteto-mode` 內嵌完整索引，要求回覆時**點名本次決策實際引用的原則與它改變的具體選擇**（且只准引用本 session 真的讀過全文的 leaf principle）。
4. **2 個專用 Subagents**：`poteto-agent`（所有執行派發的強制包裝器，起手先讀 `poteto-mode` 確保原則不漂移）與 `comment-sicko`（唯讀的極端註解獵殺者）。
5. **雙 Harness 轉接層（`docs/harness/claude-code.md`）**：提供 Cursor 與 Claude Code 的完整語義映射表（工具名、subagent 欄位、模型設定檔 `~/.claude/rules/pstack-models.md`、transcript 路徑轉換），並由 CI 腳本 `generate-pstack-harness-trees.mjs` 鎖死同步。

### 2. 機制對位矩陣

| 面向 | `cursor/plugins/pstack` (`v0.15.32`) | `gen-dev-workflow`（本專案） | 判定 |
|:---|:---|:---|:---|
| **核心哲學** | Write less, higher quality code (`laziness-protocol` + `subtract-before-you-add` + `foundational-thinking`) | Linus 模式（資料結構優先、消滅特殊情況）+ Ponytail（YAGNI、最短 diff） | **高度同構**（英雄所見略同） |
| **入口體驗（UX）** | 單一 `/poteto-mode` 動詞入口 → 自動匹配 23 份 Playbooks 展開 todo list | `/gen-dev-workflow` 單一 6-stage 主線 + 60 個獨立功能型 skills（`2026-10-25` 當時；`2026-12-20 HEAD=cc5e7e0` 現為 **63 個 skills**） | **他勝在劇本豐富度**（含 `hillclimb`、`runtime-forensics`、`babysit` 等特化劇本） |
| **強制力機制（Guide vs Sensor）** | 以高密度 Prompt 紀律為主，輔以局部腳本（`check-plan.mjs` 205 行〔`2026-12-20` 註：已於 `#1249` 刪除〕、`worktree-audit.sh` 134 行、`log.sh`）；**無 PreToolUse 阻斷 Hook** | `wf-state.sh` 421 行（`2026-12-20` 現為 `578` 行）原子狀態機 + 2 支 `exit 2` Pre/PostToolUse 阻斷與 Git 差集 Sensor（`2026-12-20` 現為 `7` 支 hooks） | **我們完勝於系統級阻斷** |
| **多模型對抗審查** | **原生跨模型家族**（預設 `claude-opus-5-5-xhigh` + `grok-4.7-xhigh-fast`），`/interrogate` 產出 Agreement Map 與四桶裁決 | 支援透過 `gemini-mcp-tool` 委派外部模型，但 STAGE 3 預設仍在 Claude 家族內（Opus 審 Sonnet） | **他大勝**（直接落地本文件 §3.5 R1 跨訓練分佈對抗） |
| **提問與自主權邊界** | 提問前強制「經驗性分叉分類」：可跑代碼觀測的事實嚴禁問人，直接寫 prototype 實測；僅不可逆操作暫停 | STAGE 0·grill 五項判準盤問 + `pause_level` 三檔棘輪 | **互補**（他的「可觀測事實不准問人」極值得學；`2026-12-26` PR #279 已落地為 `gen-grill` 文字規則） |
| **長任務決策軌跡與稽核** | `/show-me-your-work`：append-only `decisions.tsv` + 收尾強制對照 session JSONL transcript 稽核 + 跨模型掃描 | `workflow-state` JSON 記錄階段與 task 進度，尚無決策級 TSV 與自動對照 transcript 稽核 | **他勝**（完美實作本文件 §3.6 R9） |
| **環境自我演化（Retro）** | 雙軌制：`/reflect`（3 平行 lens 讀 transcript 改 skill）+ **`/correct`**（歷史錯誤分群 → 四層防禦升級 → 規則↔強制器配對表） | `retro` skill（PR #223，mechanical vs judgement 二分） | **他的 `/correct` 四層階梯與配對表更精準** |
| **註解與文風治理** | `/no-comments`（`comment-sicko` 獵殺辯解註解並標記 `MUST KILL` 重構目標）+ `/unslop`（禁長破折號、禁句中冒號） | `flutter-styles.md` §4（公開 API 必寫 `///`，內部與測試免寫） | **他的「長篇辯解註解 = 爛代碼自白書」洞見極佳** |

### 3. 他的關鍵設計（我們沒有或可深化的）

#### 3.1 `/correct` 四層防禦升級階梯 + 「規則 ↔ 強制器」配對表（`skills/correct/SKILL.md`）
比 `mattpocock/skills` 的 `retro`（mechanical vs. judgement 二分）更進一步，`/correct` 假設「每個貢獻者都是只看當前打開的檔案、照抄最近範例、走最短編譯路徑的 agent」，要求搜集近期 commits / reverts / review comments 中出現 ≥ 2 次的錯誤類別，並強制按**四層優先序由高到低**封殺：
1. **架構消除（Architecture）**：給每個狀態唯一擁有者、刪掉會被 agent 照抄的舊寫法與死代碼、隱藏內部模組讓錯誤 import 直接失敗。
2. **型別與 Linter 封殺（Types & Lint）**：用型別讓非法狀態無法編譯；若仍能編譯，寫一條**錯誤訊息直接點名正確替代檔案/函式**的 lint 或 CI 檢查（且必須在過去真實錯誤上證明會 fail）。
3. **行為測試（Behavior Tests）**：修補或刪除「行為壞了還綠」或「只改內部就紅」的脆弱測試。
4. **文件與規則墊底（Docs Last）**：只有前三層都做不到的 judgement call 才准寫進規則檔。
最精彩的是最後一步：在規則檔維護一張**「規則 ↔ 強制器（Rule ↔ Enforcer）」配對表**——若使用者再次糾正某條已在表上、但沒有強制器的規則，證明文字無效，**當次變更必須同時將其升級為前 3 層**；一旦架構已讓該錯誤不可能發生，**直接把該條規則從文件刪掉**（讓 `CLAUDE.md` 有退場機制，不會無限膨脹）。

#### 3.2 `/blast-radius` 爆炸半徑的「單一安全事實」與 5 級實證階梯（`skills/blast-radius/SKILL.md`）
一針見血指出：「列出 callers 不是爆炸半徑分析——`grep` 一秒就跑完了；真正的爆炸半徑是 `grep` 找不到的跨邊界影響（microtask 時序、dispose/teardown、序列化格式、三跳下游）」。
為了防止 agent 交出一篇「讀起來頭頭是道但全是腦補」的風險報告，它強制要求找出**「讓這個改動安全的唯一關鍵事實（The one fact it's safe because of）」**，並沿 **5 級實證階梯**向下推進並誠實標註停在哪一級：
1. **Level 1（口頭宣稱）**：毫無價值。
2. **Level 2（指出 `file:line`）**：指向真實原始碼或第三方庫定版原始碼。
3. **Level 3（逐步推演不可達）**：走完失敗路徑證明條件無法成立。
4. **Level 4（寫腳本/測試跑真實代碼）**：匯入真實模組呼叫目標函式，若錯即大聲 fail。
5. **Level 5（在執行中 App 重現）**：端到端實證。
若無法推進到實證層，強制標記為 `unproven`。

#### 3.3 `/show-me-your-work` Append-Only TSV 決策軌跡 + 跨模型 Transcript 對照稽核（`skills/show-me-your-work/SKILL.md`）
針對長任務或無人值守執行，設計了極輕量的 `decisions.tsv`（由 20 行 `scripts/log.sh` 寫入 `ts | phase | decision | why | evidence | result` 六欄，自動跳脫 tab/換行並以單引號防範 `=+-@` 公式注入）：
- **證據欄禁散文**：`evidence` 只准填 commit SHA、PR 編號、`file:line` 或測試產物路徑。
- **多輪續接邊界（`phase=start`）**：新 session 接手時先讀檔尾，寫入一列 `phase=start` 標記前一個 run 的時間範圍與當前 agent ID。
- **收尾雙重稽核（直接落地本文件 §3.5 R1 + §3.6 R9）**：
  1. **對照磁碟 Transcript 自審**：讀取當前 workspace 的 session `.jsonl`（`2026-12-20` 註：上游 `#1249` 進一步鎖定只讀 active workspace `agent-transcripts/`，嚴禁跨專案 glob `~/.cursor/projects/*/`），核對每一列決策是否真實發生、證據路徑是否可解析，並**補記被遺漏的失敗嘗試與方向轉折**（嚴禁塗改舊列，只能新增列覆寫）。
  2. **跨模型家族複審**：派發**不同模型家族**的 subagent 對照 `decisions.tsv` 與 `.jsonl` transcript，專門掃描「證據薄弱的決策」與「宣稱已驗證但 transcript 無執行紀錄的跳步」，於回覆末段強制附上 `reviewed by <model>` 的 `Attention` 清單。

#### 3.4 提問前「經驗性分叉（Empirical Fork）分類器」與「禁用 Subagent Resume」（`skills/poteto-mode/SKILL.md:20,101`）
`poteto-mode` 有兩條極度務實的硬規定：
1. **經驗性分叉不准問人（`:20`）**：當 agent 準備呼叫 `AskQuestion` 問「該選哪個方案／這會怎麼運作」前，必須先分類——**若答案是跑一下程式就能觀測到的客觀事實（行為、耗時、排版、輸出），那不是人類該回答的問題**，強制走 `Prototype` 劇本自己跑出結果來決定；只把「任何實驗都無法裁決的產品/偏好選擇」留給人類。
2. **預設一律派全新 Subagent，禁用 Resume（`:101`）**：實戰發現 **"Interrupt-chained resumes silently drop directives"**（對既有 subagent 連續 resume 追加指令，會靜默遺失中間的約束條件）。因此無論是修復輪（fix round）、重試或下一階段，除非舊 subagent 握有極昂貴的未提交環境（如正在跑的 simulator 或 dev server），否則**一律派發全新 subagent 並傳入整併後的完整 brief**。

#### 3.5 `principle-attack-the-premise`「兩敗質疑前提」熔斷律（`skills/principle-attack-the-premise/SKILL.md`）
當**兩個以上共享同一前提（premise）的修復方案在同一個驗收閘門失敗**時，嚴禁再寫第三個假設同一前提的 fix。必須先停下來：(1) 用一句話寫下這兩個失敗 fix 共同假設的前提；(2) 設計一個若前提為假就會產生不同觀測結果的直接測試並執行它。這直接切中 LLM debug 時最常見的「在錯的假設上連改 3 次症狀補丁」死穴。

#### 3.6 `worktree-audit.sh` 唯讀 5 桶安全盤點與 `bugbot-triage.md` 機器審查誤報模式庫
- **`worktree-audit.sh`（134 行 Bash）**：不刪任何檔案，一次聯集查詢 `git worktree`、`gh pr list`（解決 squash-merge 在 git history 中非 ancestor 的誤判）、`git status --porcelain`（精確區分 `wip:<N>` 已追蹤修改與 `scratch:<N>` 未追蹤暫存檔）以及**反查最近 4 天是否有 session `.jsonl` 出現該 worktree 路徑**，自動歸入 `hold-wip` / `hold-open-pr` / `verify-recent-chat` / `safe` / `review` 五桶。
- **`bugbot-triage.md`**：為 PR 自動化審查留言建立 `fix / dismiss / ask` 三態分流與結構化模式庫（`Confidence: candidate | recurring | strong` + `Skip when` / `Do not skip when`），收錄了「契約測試漂移先跑測試再判（1 秒定真偽）」與「刻意窄化的錯誤條件（如 `ENOENT`）不可盲目放寬為 catch-all」等實戰結晶。

#### 3.7 `/no-comments`（`comment-sicko`）與 `/why` 五級歷史認識論（原 `epistemics.md`，已於 `#1236` 併入 `why/SKILL.md`）
- **`comment-sicko`**：將「解釋自家代碼為何這麼怪的長篇註解」定性為**爛設計的自白書（_"A long justification without a proven keep-list exception is a confession"_）**，刪除註解並將該符號標記為 `MUST KILL` 逼迫重構；遇到 `// IMPORTANT: do not remove` 則強制提議轉化為型別、測試或 lint。
- **`why/references/epistemics.md`**（**`2026-12-20` 事實更正**：原獨立檔案已於 `#1236` `bf0c7cd` `2026-11-15` 刪除，核心精神壓縮併入 11 行 `why/SKILL.md`）：嚴格禁止「拿代碼現狀當作作者當年意圖的證據」，將考古結論強制分為五級（`Direct` / `Supported` / `Inferred` / `Speculative` / `Unknown`），禁用 `"obviously"` / `"clearly"` / `"just"`，並防範順從使用者假設的「逢迎陷阱（Sycophancy Trap）」。

### 4. 我們的關鍵優勢（他沒有的）

1. **作業系統級 Exit 2 阻斷與 Git 差集 Sensor vs 純散文契約**：`pstack` 雖有 `worktree-audit.sh` 與 `log.sh` 等輔助腳本（`2026-10-25` 尚含 `check-plan.mjs`，已於 `2026-11-16 #1249` 刪除），但**零 PreToolUse/PostToolUse Hook**；在 Claude Code 中跑 Read-Only Explore 時也只能靠在 brief 寫 `"do not edit files"` 事後人工 `git status`（見 `docs/harness/claude-code.md:21`）。我們的 `wf-guard-stage-check.sh` 與 `wf-guard-delegate-cwd.sh` 則是在工具呼叫前後自動觸發的確定性硬閘門。
2. **確定性狀態機（`wf-state.sh`）vs 對話內 Todo List**：他的進度追蹤依賴對話內的 `TodoWrite` 與離線時手寫 `/tmp/<slug>-resume.md`（`playbooks/pause-safely.md:8`）；我們的 `wf-state.sh` 則是磁碟原子寫入的 JSON 狀態機，天然抗 compaction 與 crash。
3. **前置規劃與架構規格文件沉澱**：他主張 `"personally, i don't believe in planning. the best spec is code"`（`README.md:271`），預設跳過獨立計畫檔直接寫碼；我們則透過 `docs/plans/` + `plan-verifier`（Opus 對抗初審）+ STAGE 0b 人類確認，在動手前攔截架構方向錯誤。

### 5. 建議借鏡（按投報比排序，E1–E10）

| 順位 | 借鏡項 | 做法 | effort | 狀態 |
|:---:|:---|:---|:---:|:---|
| 1 | **E4** 提問前「經驗性分叉分類器」+ 禁用 Subagent Resume | (1) 在 `gen-grill` 與 `planner.md` 加入：「可透過跑代碼/測試觀測到的客觀事實，嚴禁問人類，自行實測決定」；(2) 在 `delegation-and-parallel.md` 明定修復輪一律派全新 subagent 並傳入合併 brief，避免 resume 靜默掉指令（`2026-12-20` 上游 `#1249` 補 `worker.md` 統一底線概念，實作細則歸入 **E10**） | 極低 | 🟡 部分完成（2026-12-26，Issue #278 / PR #279）。(1) 已落地：主規則集中在 `gen-grill`「事實自己查，決策交給使用者」，`planner.md`、`planner.yaml` 只各留一句引用；與提案不同：只有使用者知道的情況（例如正式環境的用量）仍然要問，並加上實測界線（不動 repo、不碰對外或難以回復的操作、結果附指令與輸出），測不了的標 `未實測`。(2) 未做（規格 §4 排除）：`delegation-and-parallel.md` 尚無此規則，`subagent-driven-development` 第 1–3 輪修復仍 resume 原 implementer。程式強制同樣未做（規格 §4 排除） |
| 2 | **E5** `attack-the-premise`「兩敗質疑前提」熔斷律 | 在 STAGE 2/3 重試規範（`SKILL.md` / `implementer.md`）加入：同一閘門若連續 2 次共享同一前提的修復失敗，禁止直接寫第 3 個 fix，必須先寫下前提並跑觀測實驗證偽 | 極低 | ✅ 已完成（2026-12-26，Issue #276 / PR #277）；與提案不同：主規則集中在 `delegation-and-parallel.md`「前提檢查」，`SKILL.md`、`implementer.md`、`implementer.yaml` 只各留一句引用；不禁止第 3 次修復，只在失敗 2 次後插入一次檢查，重試次數、tier 升級與停頓點不變。未做：`wf-state.sh`／hook 程式強制（規格 §4 排除） |
| 3 | **E1** `/correct` 四層防禦升級階梯 + 規則↔強制器配對表 | 擴充 C5 `retro` skill：將重複錯誤升級路徑細化為「架構消除 → 型別/指路型 Lint → 行為測試 → 文件規則墊底」，並在 `CLAUDE.md` 試辦「規則 ↔ 強制器」配對表與規則退場機制 | 低 | ⬜ 提案 |
| 4 | **E2** `/blast-radius` 單一安全事實 + 5 級實證階梯 | 嵌入 STAGE 3 `回歸風險` lens（`workflow-parallel.md` / `reviewer.md`）：要求點出「讓此變更安全的唯一關鍵事實」並標註驗證到第幾級（1 口頭 → 2 行號 → 3 推演 → 4 跑測試/腳本 → 5 實機），未達第 4 級標 `unproven` | 低 | ✅ 已完成（2026-12-26，Issue #280 / PR #281）；與提案不同：主規則集中在 `reviewer.md`「安全事實」，只要 diff 符合 `回歸風險` 的派發條件就適用，不論有沒有派出該 lens（quick 模式亦同），`workflow-parallel.md` 只在派發時指示該 lens 去讀這條；安全事實最多兩個；`unproven` 列入「未結案項」且裁決至少 `CONCERNS`，查出為假則另列缺陷。未做：程式強制（規格 §4 排除）；尚未在真正派出的 `回歸風險` lens 上跑過 |
| 5 | **E6** `worktree-audit.sh` 唯讀 5 桶安全盤點技巧 | 升級 `worktree-close-cleanup` 與 `list-work-dir`：(1) 區分 `wip:<N>` 與 `scratch:<N>`；(2) 結合 `gh pr list` 識別 squash-merged 分支；(3) 反查 `~/.claude/projects/` 最近 4 天是否有活躍 session 引用該 worktree 路徑防誤砍（`#805` 並提醒 GNU `stat`/`date` 跨平台相容性） | 低 | ⬜ 提案 |
| 6 | **E7** `bugbot-triage.md` 機器審查三態分流與誤報模式庫 | 嵌入 STAGE 5（`gen-pr-reply`）：建立 `fix / dismiss / ask` 判準與「契約測試漂移先跑測試 1 秒驗真偽」、「刻意窄化錯誤條件（如 `ENOENT`）不盲目放寬」等判準 | 低 | ⬜ 提案 |
| 7 | **E8** 歷史考古五級證據標記與反逢迎（原 `epistemics.md`，已併入 `why/SKILL.md`） | 嵌入 STAGE 0a `explorer` 與 `context-collector`：區分代碼行為與作者意圖，結論標註五級證據（`Direct / Supported / Inferred / Speculative / Unknown`），禁用 `obviously / clearly / just`（**`2026-12-20` 註**：上游原檔 `why/references/epistemics.md` 已於 `#1236` `bf0c7cd` 刪除，核心規則壓縮進 11 行 `why/SKILL.md`；提案本身仍有效） | 極低 | ⬜ 提案 |
| 8 | **E3** `/show-me-your-work` Append-Only TSV 決策軌跡 + Transcript 稽核 | 為 `autonomous` 模式引入輕量 `decisions.tsv`（`log.sh` 20 行）與收尾對照 session `.jsonl` 稽核（落地 §3.6 R9；**`2026-12-20` 吸納 `#1249`**：只讀 active workspace `agent-transcripts/`，嚴禁跨專案 glob） | 低 | ⬜ 提案 |
| 9 | **E9** `comment-sicko`「長篇辯解註解 = `MUST KILL` 重構訊號」 | 與 `flutter-styles.md` §4.1 調合（保留公開 API `///`），在 STAGE 3 code review 加入：凡為自家怪異邏輯寫長篇行內辯解註解者標為重構目標，`IMPORTANT: do not remove` 強制轉為測試或型別約束 | 低 | ⬜ 提案 |
| 10 | **E10** `/no-prose` 規則退場消融與 `worker.md` 極簡統一子進程契約（`2026-12-20` 新增） | 來源 `#1422` (`aa9d1df`) & `#1249` (`2f87c85`)：(1) 任何規則一旦轉為 `wf-state.sh`/hook/linter 強制後，必須立即刪除 `SKILL.md`/`CLAUDE.md` 重複散文（無法機械化者需證實影響，附 `eval.md` 盲測防洩漏與 `agent-transcripts/` 實讀核對紀律）；(2) 將所有 subagent 共用不可覆寫底線抽成極短 `worker.md`，避免每次派發重複貼規範 | 低 | ⬜ 提案（2026-12-20 新增） |

### 6. 刻意不學（保持 Good Taste 的底線）

| 上游有、我們不採用 | 理由 |
|:---|:---|
| **「不相信規劃，最好的規格就是程式碼」（預設跳過獨立 Plan 檔）** | `poteto-mode` 在單一功能開發預設不落盤 plan 檔直接動工，這依賴作者本人的即時監控與短回饋迴圈；本專案面對跨 session 續接與 150k context 上限（`2026-10-25` 當時；`2026-12-20 HEAD=cc5e7e0` 現已升級為 `token-budget-gate.md` `<40% / 40–60% / >60%` 視窗上限），STAGE 0b 的計畫檔與 `plan-verifier` 對抗初審是防止方向走偏的最高槓桿。~~況且 `pstack` 在超大型任務（`autopilot-full`）也寫了 205 行 `check-plan.mjs` 強制檢查計畫結構，證明規模放大後計畫檔不可或缺。~~（**2026-12-20 事實更正**：此佐證已過期——上游已於 `#1249` `2f87c85` [`2026-11-16`] 刪除 `check-plan.mjs`、`check-plan.test.ts` 與 `orchestrate.md`，並於 `#1043` `c742dd6` 刪除 `scripts/orch/*.ts`，全面回歸純 agentic；但本專案基於「跨 session 續接 + `token-budget-gate` 視窗上限 + `plan-verifier` 前置攔截」之自身工程需求，仍獨立維持獨立計畫檔架構。） |
| **`principle-never-block-on-the-human` 預設全自動推進外部操作** | 他預設連發訊息、改 ticket、直接實作都不暫停問人；我們的 `pause_level` 三檔（預設 `balanced` 守住 0b 計畫、2 實作、4 發 PR 三關）把自主權開放程度交給使用者決定，安全邊界更清晰。 |
| **把 24 條工程原則拆成 24 個獨立 `skills/principle-*/SKILL.md` 目錄** | 在本專案會導致 `.claude/skills/` 從 60 個（`2026-10-25` 當時；`2026-12-20` 現已有 **63 個**）暴增至 84+ 個目錄，造成檔案樹碎片化與檢索雜訊。本專案的原則已高度內聚於 `.agents/rules/expert-rules.md` 與 `flutter-styles.md`，只需將具體觸發器（如 E5 `attack-the-premise`）內嵌至對應 stage。 |
| **`statechart` 完整 TLA+ / TLC 形式化驗證工具鏈（19 支 `.mjs` + 自動下載 305MB Java/TLC）** | 對分散式協定或共識演算法極有價值，但本 package 為單機記憶體內 Flutter debug 工具，引入 305MB Java/TLC 屬於過度工程（Over-engineering），以 Dart 單元測試與狀態機測試覆蓋即可。 |

> **📌 E1–E10 共 10 項（其中 E1–E9 為 2026-10-25 新增提案、E10 為 2026-12-20 新增提案）：截至 2026-12-26 已完成 2 項（E5 於 Issue #276 / PR #277、E2 於 Issue #280 / PR #281 落地）、部分完成 1 項（E4 前半於 Issue #278 / PR #279 落地），其餘 7 項為 ⬜ 未實作，落地後應即時回寫本表。**
>
> **📌 2026-12-20 上游追蹤與本機實況校正（R1 + R2 · `cursor/plugins/pstack`）**：
> - **Repository**：<https://github.com/cursor/plugins/tree/main/pstack>（monorepo <https://github.com/cursor/plugins>，HTTP 200 Active，`archived: false`，**26,436★**，無 GitHub Releases；`pstack/plugin.json`、`.cursor-plugin/plugin.json` 與 `harness/pstack/claude-code` 均為 **`0.15.51`**）。
> - **最新 Commit**：Monorepo `HEAD` `37a77f767cd0a409a746e00bff005f6a9166d218` / `37a77f7`（`2026-12-19T00:03:45Z`）；`pstack/` 最新 commit `aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb` / `aa9d1df`（`2026-12-04T02:00:21Z`，`#1422`）。
> - **自 `v0.15.32` `9580c23` 以來變化**：monorepo **+410 commits**、`pstack/` 觸及 **17 commits**（自 `b1a1298` 計 **25 commits**）；現含 `60` 份 `skills/*/SKILL.md`（加 `automations/benny/skills/` 3 份共 `63` 份）與 `22` 份 playbooks。
> - **關鍵演進吸收**：`#1043` (`c742dd6`) 刪除 `scripts/orch/*.ts`；`#1236` (`bf0c7cd`, `2026-11-15`) 刪除 `why/references/epistemics.md` 併入 11 行 `why/SKILL.md`（修正 **E8** 引用）；`#1249` (`2f87c85`, `2026-11-16`) 刪除 `check-plan.mjs`、`check-plan.test.ts` 與 `orchestrate.md`（修正 **§8.6** 過期佐證），限定 `agent-transcripts/` 僅讀 active workspace（補強 **E3**），並新增極簡共用 `worker.md`；`#1324`/`#1326` 新增 `/reframe` 模糊需求定名（可供 **C4** `gen-grill` 前導參考）；`#1422` (`aa9d1df`, `2026-12-04`) 新增 `/no-prose` 規則退場消融與強化 `eval.md` 盲測防洩漏（與 `worker.md` 一併收錄為 **E10**）。
> - **本機 R2 實況（`HEAD=cc5e7e0`）**：`E1–E10` 當時全數為 `⬜ 未實作`（`E5` 已於 `2026-12-26` PR #277、`E2` 已於同日 PR #281 落地，`E4` 前半已於同日 PR #279 落地）。

---

## 🟦 第九部分：fengshao1227/ccg-workflow 多模型編排架構比對 (2026-11-18)

> **來源**：<https://github.com/fengshao1227/ccg-workflow>
> **查證方式**：以 `gh repo view` 與 `gh api` 唯讀實查 `v3.7.4`（`HEAD` `2f12cc5f7862437e46ff498ad844ca62c65e77aa`，`2026-11-02T03:12:32Z`，5,982★），逐檔檢視 `package.json`、612 筆 recursive tree、`src/utils/{installer,installer-template,installer-data,config,skill-manager,skill-activation,skill-registry,doctor-checks}.ts`、`templates/hooks/{session-start,workflow-state,subagent-context,skill-router,task-utils}.js`、`templates/codex/hooks/ccg-workflow.py`、`templates/commands/{go,context,commit,spec-plan,spec-impl,spec-review}.md`、`templates/engine/{model-router,phase-guide,strategies/full-collaborate}.md`、`codeagent-wrapper/{backend,executor,config,parser,server}.go`、`templates/skills/` 品質腳本及 `dsh-ccg/src/{index,team,crosscheck,memory,knowledge}.js`。本地側以 `2026-11-18`（`HEAD` `0bc03b7`，PR #254）實測現況對位。
>
> **定位與前幾部分的差異**：
> - §5 `addyosmani` 比廣度、§6 `mattpocock` 比前置對齊、§7 `pilotfish` 比單 session 微觀派發、§8 `pstack` 比深度工程與反 slop。
> - 本部分 `ccg-workflow` 則是**「跨 CLI 異質多模型編排與 Hook 抗壓縮注入引擎」**：主力透過編譯好的 Go 5.16.0 二進位橋接器（`codeagent-wrapper`）統一 7 個模型後端（`codex`、`claude`、`gemini`、`antigravity`、`grok`、`kimi`、`opencode`），同時演進出三種環境綁定型態（npm CLI 靜態模板注入、Claude Code 多層 Hook、以及重寫為 DeepSeek Harness plugin 的 `dsh-ccg/`）。
>
> **核心結論**：我們在**單一 repo 確定性狀態機棘輪（`wf-state.sh`）**、**實體 Git Worktree 隔離**與**跨 worktree `exit 2` 硬阻斷**上大幅領先，且 `ccg-workflow` 自身存在三套重疊 context 機制（`.ccg/` vs `.context/` vs `openspec/`）與偏弱的 regex 靜態檢查（`quality_checker.js` 僅對 `.py` 做真實 AST/複雜度分析）；但他在 **Hook 端 `PreToolUse(Agent)` `updatedInput` 靜默注入**、**`SessionStart` 抗 `/clear` 重注入**、**`dsh-ccg` 機械式檔案所有權拒絕（`pathsCollide()`）**以及**外部模型唯讀 Unified Diff 隔離重寫**上，給出了本專案目前完全空白的精準解法。

### 1. 系統概覽

**`fengshao1227/ccg-workflow`（`v3.7.4`，`2f12cc5`）**：由四大層構成（612 個 tree entries）：
1. **TypeScript 安裝與管理 CLI（`bin/ccg.mjs`、`src/`）**：`cac` CLI 提供 `init`、`update`、`doctor`（`doctor-checks.ts` 輸出 `schemaVersion: 1` `DoctorReport`）、`skills`（`skill-manager.ts` content-addressed SHA256 快照 + `withLock` + 原子 symlink rollback）、`dsh`、`codex-mode` 等指令；安裝時透過 `installer-template.ts` 將 `~/.claude/.ccg/config.toml` 的模型路由與 `{{MCP_SEARCH_TOOL}}` 靜態展開進模板，並於 `~/.claude/hooks/ccg/package.json` 寫入 `{ "type": "commonjs" }` 隔離 ESM 專案衝突。
2. **Go 多模型橋接與 DAG 執行器（`codeagent-wrapper/` `v5.16.0`）**：以單一 `UnifiedEvent` parser 統一 7 個 CLI 後端之 NDJSON stream，支援 `--parallel` Kahn 拓撲排序 DAG、Unix process-group / Windows `taskkill` 樹狀回收、以及綁定 `127.0.0.1` 的 SSE 即時監看頁面（`server.go`）。
3. **Claude / Codex Hook 引擎（`templates/hooks/`、`templates/codex/hooks/`）**：綁定 `SessionStart`（`startup|clear|compact`）、`UserPromptSubmit`（`workflow-state.js` `.turns.json` 迴圈偵測 + `skill-router.js` `intentGuard`）與 `PreToolUse(Bash|Agent)`（`subagent-context.js` `updatedInput` 注入），另為 Codex 提供 `ccg-workflow.py` 自適應風險檢查與 subagent 防遞迴通知。
4. **策略引擎與 `dsh-ccg/` 重寫層**：`/ccg:go` 以 7×3 矩陣路由至 10 套策略（S 級免建任務資料夾；M/L/XL 走 `full-collaborate.md` 六階段 + `MAX_ROUNDS=3` Ralph Loop）；`dsh-ccg/` 則針對 Claude Code 實戰痛點重寫出 `pathsCollide()` 硬拒絕與 `crosscheck` 不平均多模型面板。

**`gen-dev-workflow`（本專案 `2026-11-18` `0bc03b7` 實況）**：**63 個 skills**、**15 個 `.claude/agents/*.md`**（同步對應 15 個 `.agents/agents/*.yaml`，含 8 個主流程角色與 7 個獨立/未引用 profile）、**4 份 `.claude/rules/`**、**`SKILL.md`（281 行，15,373 chars / 26,423 bytes）+ 8 份 `references/`**、**430 行 `wf-state.sh`**（含 `done→5`/`done→6` 轉移與 `total_tasks` 閘門）、**4 支 hooks + 5 支 hook 測試**（`.claude/settings.json` 掛載 `wf-guard-stage-check.sh` 與 `wf-guard-delegate-cwd.sh`，PR #220 加上 `"onFailure": "block"`）、`CLAUDE.md` 基線 **981 tests**（無 `.github/` CI）。（**`2026-12-20 HEAD=cc5e7e0` 對位**：`SKILL.md` 現為 **301 行 / 16,951 chars / 28,927 bytes**、`wf-state.sh` 現為 **578 行**、**7 支 hooks + 10 支 hook 測試**，且已透過 PR #256 落地 `R12(a)` `REWORK_CAP=2` 與三值裁決、PR #270 落地 `token-budget-gate.md` 46L。）

### 2. 機制對位矩陣

| 面向 | `fengshao1227/ccg-workflow` (`v3.7.4`) | `gen-dev-workflow`（本專案 `2026-11-18`） | 判定 |
|:---|:---|:---|:---|
| **跨模型架構** | Go 5.16.0 wrapper 驅動 7 家外部 CLI（`codeagent-wrapper`）+ `dsh-ccg` API 直連面板 | Claude 原生 `Agent` + `gemini-mcp-tool@1.1.8` MCP 單一外部橋接 | 各擅勝場（他廣、我們零外部二進位依賴） |
| **狀態持久化與生命週期** | `.ccg/tasks/*/task.json` + `.turns.json` + 歸檔；另有 `.context/` 與 `openspec/` 並存 | 單一 `wf-state.sh`（430 行〔`2026-12-20` 現為 `578` 行〕`jq` 原子寫入）+ `legal_transition()` 棘輪（涵蓋 STAGE 0a–6 與 `done→5`/`6`） | **我們更內聚且無多套 state 漂移** |
| **Subagent 上下文注入** | `PreToolUse(Bash|Agent)` `subagent-context.js` 用 `updatedInput` 直接改寫 `toolInput.prompt` 並依 role 過濾 `context.jsonl` | 僅 `PreToolUse(ask-gemini)` 檢查 prompt 是否含目標 worktree 路徑；`Agent` 派發全靠主模型手寫 prompt | **他大勝**（Claude `additionalContext` 不進 teammate，他精準破局） |
| **Compaction / `/clear` 續接** | `SessionStart` (`startup\|clear\|compact`) 自動重注入 `<ccg-session>` 活躍任務與 git 狀態 | 無 `SessionStart` hook；`batch` 手動 `/clear` 後需人喊「繼續批次」或手動跑 `wf-state.sh` | **他勝** |
| **工作區與檔案衝突隔離** | 無內建強制 worktree（`/ccg:worktree` 為可選）；但 `dsh-ccg` 有 `pathsCollide()` 機械拒絕同目錄所有權重疊 | 強制實體 Git Worktree + `wf-guard-delegate-cwd.sh` 雙端 Git 差集監控；但**同 worktree 內並行**靠散文規則防互踩 | **互補**（我們缺並行 `owns` 碰撞檢查） |
| **迴圈與卡死偵測** | `workflow-state.js` `.turns.json` 連 3 輪同 `phase\|nextAction` 觸發 `BREAK-LOOP PROTOCOL` | 既有待辦 **§3.6 R12(a)**（`2026-11-18` 當時；`2026-11-22` PR #256 已實作 `REWORK_CAP=2` 第 3 次退回強制問人，未做 `issues_hash`）與 **E5**（兩敗質疑前提；`2026-12-26` PR #277 已落地為文字規則），尚未寫成 `UserPromptSubmit` hook | **同向設計**（他的 `.turns.json` 可作 **R12(a)** `issues_hash` 擴充參考） |
| **PR / Review / 清理閉環** | 有 `/ccg:commit`、`/ccg:rollback`（對應 **§3 提案 2**）、`/ccg:clean-branches`，缺結構化 PR review 回覆機 | 完整 STAGE 4（`publisher` `@me` + Project `In Progress`）→ 5（`responder` hook 守門）→ 6（同步文件 + 清理 + `/retro`） | **我們完勝** |
| **靜態檢查與安全閘門** | `quality_checker.js`（非 `.py` 只查行數）、`security_scanner.js`（15 條 regex）、`change_analyzer.js`（對應 **§8.2 A5**） | Dart 官方靜態分析 `flutter analyze` + 981 tests + `verifier` 三態契約（`PASS / FAIL: CODE / FAIL: INFRA`） | **我們完勝**（他屬脆弱 regex 假把式） |

### 3. 他的關鍵設計（我們沒有或可深化的）

#### 3.1 `PreToolUse(Agent)` `updatedInput` 確定性注入 + Role-Filtered Context（`templates/hooks/subagent-context.js:138-151`）
`subagent-context.js` 揭露了一個關鍵的 Claude Code Runtime 細節：在 `PreToolUse` Hook 中回傳 `additionalContext` **只會進入呼叫端（Lead）的對話**，不會進入新建立的 Subagent / Teammate 的初始 prompt。因此它在偵測到 `Agent(team_name=...)` 時，直接回傳 `updatedInput: { ...toolInput, prompt: "${injected}\n\n---\n\n${toolInput.prompt}" }`，並依推導出的角色（`implement`/`review`/`research`/`debug`）從 `context.jsonl` 篩選對應條目與截斷版 `requirements.md`（2,000 chars）/ `plan.md`（3,000 chars）/ `research/*.md`（1,500 chars）。
- **對位本專案**：我們的 `wf-guard-delegate-cwd.sh` 僅攔截 `mcp__gemini-cli__ask-gemini` 檢查路徑有無漏寫，而 `Agent` 派發時 `wf-guard-stage-check.sh` 只驗 STAGE 5 `responder` 狀態，完全沒有透過 `updatedInput` 自動注入「當前 worktree 絕對路徑 + spec/plan 路徑 + 角色約束」。

#### 3.2 `SessionStart (startup|clear|compact)` 主動重注入（`templates/hooks/session-start.js`）
透過在 `settings.json` 綁定 `SessionStart`（`matcher: 'startup|clear|compact'`），每次開啟、執行 `/clear` 或自動壓縮後，自動往上找 `.git` 根目錄、盤點當前分支與未結案 `task.json`、再注入精簡 `<ccg-session>`。
- **對位本專案**：本專案目前**零 `SessionStart` hook**。在 `execution-modes.md` 的 `batch` 模式中，使用者必須手動 `/clear` 再輸入「繼續批次」；一旦對話歷經 compaction，主要進度也依賴模型主動執行 `wf-state.sh get` 才會浮現。

#### 3.3 `dsh-ccg` 機械式檔案所有權衝突拒絕（`dsh-ccg/src/memory.js`, `dsh-ccg/src/team.js`）
`dsh-ccg/src/memory.js` 註解直指 Claude Code 多 Agent 實戰的真實痛點：**「協調者在 compaction 後常忘記誰擁有哪個檔案，甚至親手編輯或重疊派發 teammates 的檔案」**。因此它在儲存層實作 `pathsCollide()` 正規化檔案路徑與 glob，一旦新派發任務宣告的 `owns` 與既有活躍隊員重疊，**直接在工具層機械拒絕派發**（並具備 `release` 與 `sweepStale` 回收）。
- **對位本專案**：我們的 `wf-guard-delegate-cwd.sh` 只防「worktree vs 主 repo」跨樹越界，**同一 worktree 內**在 STAGE 2 `workflow-parallel.md` 平行派發多個 `implementer` 時，「修改檔案不重疊」仍完全依賴 `delegation-and-parallel.md` 的散文「並行三規則」。

#### 3.4 外部模型唯讀 Unified Diff Patch + 強制重寫與副作用審查（`templates/commands/spec-impl.md`）
`spec-impl.md` 規定：所有外部模型（如 Codex/Gemini）產出實作時**嚴禁寫檔權限**，一律強制輸出 `Unified Diff Patch format ONLY`；主模型必須將外部產出的 prototype 依專案風格**重寫為生產級程式碼**，並執行 Side-Effect Review 檢查表後才落地。同方向亦見於 `dsh-ccg/src/crosscheck.js`（`ccg.panel/1`）：明確禁止對多模型結果投票或平均（_"Nothing here votes or synthesises... every answer comes back verbatim"_），把真實分歧完整保留給持有上下文的協調者。
- **對位本專案（與 `§W2:2045, 2041` 邊界對齊）**：本專案在 `§W2` 已明確將「全面限制外部委派僅做唯讀分析」標為 `⏸ 保留`（`§W2:2045`，避免自廢 STAGE 2 `implementer` 與 `token-budget-gate.md:9` 100k–150k 委派寫碼能力〔`2026-12-20` 現已改為 `<40% / 40–60% / >60%`〕），且認定提示詞無法取代 `wf-guard-delegate-cwd.sh` Sensor 的安全邊界（`§W2:2041`）。因此借鏡此機制時，**嚴格限縮於「選用之跨模型 Prototype / 實作建議諮詢模式」**（不取代 STAGE 2 主力寫檔委派）：作為輸出格式契約要求回傳 Unified Diff + 主端依 `flutter-styles.md` 重寫與執行副作用檢查（與 **H5** 的「無工具架構/除錯諮詢 3 次上限」分工互補）。

#### 3.5 與既有待辦交疊之機制對照（不重複開號）
- **`.turns.json` 3 輪同態 `BREAK-LOOP PROTOCOL`**（`workflow-state.js`）：可作為既有 **§3.6 R12(a)**（`issues_hash` / 3 次上限）在 `UserPromptSubmit` hook 層的實作參考；
- **`intentGuard` 關鍵字防誤觸發守衛 + 8,000 字元上限**（`skill-router.js`）：為既有 **§5 B2**（Context 自動偵測啟動 skill）補上關鍵護欄——僅出現關鍵字不等於使用者下令立即執行，且注入上限嚴控在 2 檔 × 120 行 / 8,000 chars；
- **`spec-plan.md` `[AMBIGUITY] → [REQUIRED CONSTRAINT]` 與 PBT `[INVARIANT] → [FALSIFICATION STRATEGY]`**：其中「消滅模糊決策」已被我方 **D1 (`plan-verifier`)** 覆蓋，但 **PBT 不變式與證偽策略萃取** 屬淨新強化；
- **`Spec Evolution Protocol`**（`phase-guide.md §8` 收尾經 `[Y/n]` 確認寫入規則）與 **`.context/history/commits.jsonl`**（`context.md`/`commit.md`）：分別與已落地的 **C5 (`retro`)** / **E1** 及既有待辦 **§3.6 R9 / E3** 同向；
- **`doctor-checks.ts`**（`DoctorReport` 環境健檢）：與靜態結構檢查 **§8.2 A1** 互補——`A1` 檢 skill/agent 定義檔語法，`doctor` 檢執行期環境（`jq`、`gh auth` `project` scope、殘留 `alwaysThinkingEnabled`、hook 可執行性）。

### 4. 我們的關鍵優勢（他沒有的）

1. **單一狀態機檔案 + 強資料結構收斂 vs 三套重疊上下文系統**：`ccg-workflow` 同時維護 `.ccg/tasks/` + `.ccg/spec/`、`.context/`（`prefs/` + `history/commits.jsonl`）與 `openspec/` 三套機制，且文件承認 `CLAUDE.md` 與 `planner.md` 殘留舊版 `{{MCP_SEARCH_TOOL}}` / `.claude/plan/` 漂移；我們只有單一 `wf-state.sh`（430 行〔`2026-12-20` 現為 `578` 行〕）與 `docs/{features,plans}/`，零多頭馬車。
2. **實體 Git Worktree 強制隔離 + Git 差集 Sensor**：我們的 `brancher.md` 強制 M/L/XL 任務建立物理 worktree（含 `git hash-object` 逐檔雜湊驗證搬移），並由 `wf-guard-delegate-cwd.sh` 實測前後工作樹差集；`ccg-workflow` 主流程 `/ccg:go` 將 worktree 留作可選指令，多數任務仍在同一工作樹執行。
3. **Hook 層 Fail-Closed（`exit 2` + `"onFailure": "block"`）與無狀態殘留**：`.claude/settings.json` 已透過 PR #220 鎖死 `"onFailure": "block"`，且 `wf-guard-stage-check.sh` 實測 `exit 2` 攔截越級派發；反之 `ccg-workflow` 雖在 `templates/codex/hooks/ccg-workflow.py:68-116` 設計了風險守衛，該檔 `has_test_output` 卻永遠維持 `False`（死狀態旗標）。
4. **語言級真實靜態分析 + 981 Tests 門檻**：Dart 原生 `flutter analyze` 與 981 個單元/Widget 測試遠勝 `ccg-workflow` 僅對 Python 有效、對其他語言只數行數的 `quality_checker.js` 與 regex 版 `security_scanner.js`。

### 5. 建議借鏡（按投報比排序，F1–F6）

| 順位 | 借鏡項 | 做法 | effort | 狀態 |
|:---:|:---|:---|:---:|:---|
| 1 | **F1** `PreToolUse(Agent)` `updatedInput` 角色上下文自動注入 | 擴充 `.claude/hooks/`：偵測 `Agent` 派發時依當前 active `wf-state` JSON 自動以 `updatedInput` 在 `toolInput.prompt` 前端注入目標 worktree 絕對路徑、對應 `spec`/`plan` 路徑與角色邊界（取代只靠 lead 手動貼路徑），同時注意不誤覆蓋唯讀工具權限 | 低 | ⬜ 提案 |
| 2 | **F2** `SessionStart (startup\|clear\|compact)` 狀態自動重注入 Hook | 於 `.claude/settings.json` 註冊輕量 `SessionStart` hook：檢查當前 git branch 是否有未達 `done` 的 `wf-state` 檔或 `.batch-*.json`，自動吐出精簡 `<wf-session>` 狀態與下一步提示（並偵測 subagent 跳過注入，防工人誤認自己為主指揮） | 低 | ⬜ 提案 |
| 3 | **F3** 並行子任務「檔案所有權衝突機械拒絕」（`pathsCollide`） | 在 `wf-state.sh` 新增或於 STAGE 2 並行派發前執行路徑正規化檢查：同一批 parallel tasks 宣告之目標檔案/glob 若發生交集即拒絕同時派發，消除 `delegation-and-parallel.md` 僅靠散文維持「並行三規則」的盲區 | 低 | ⬜ 提案 |
| 4 | **F4** 跨模型 Prototype 諮詢「唯讀 Unified Diff + 強制重寫與副作用檢查」 | 在 `mcp-delegation-discipline.md` 與 `delegation-and-parallel.md` 新增選用之「Prototype Diff 諮詢模式」（保留 STAGE 2 正常寫檔委派，不觸犯 `§W2:2045`）：當請求 `gemini-mcp-tool` 產出實作原型建議時，作為輸出格式契約（非取代 Sensor 安全邊界，`§W2:2041`）要求僅輸出 Unified Diff，由 Claude 側依 `flutter-styles.md` 重寫並檢查副作用（與 **H5** 架構諮詢上限互補） | 極低 | ⬜ 提案 |
| 5 | **F5** STAGE 0b 計畫補入 PBT 不變式與證偽策略欄位 | 在 `planner.md` 與 `plan-verifier.md`（D1）針對狀態機/資料模型類變更增列 `[INVARIANT] → [FALSIFICATION STRATEGY]` 檢核項，要求寫出至少一條可測性質與證偽手段，與 C13 測試接縫標註互補 | 極低 | ⬜ 提案 |
| 6 | **F6** 執行期環境前置健檢腳本（`wf-doctor`） | 參考 `doctor-checks.ts` 產出單一唯讀檢查腳本（可併入或並列於 `§8.2 A1` 靜態 linter）：一次檢查 `jq`、`gh auth status`（含 `project` scope）、孤立 `alwaysThinkingEnabled: true` 殘留、`.claude/settings.json` hook 執行權限與未結案 orphan state | 低 | ⬜ 提案 |

### 6. 刻意不學（保持 Good Taste 的底線）

| 上游有、我們不採用 | 理由 |
|:---|:---|
| **引入 7 後端 Go CLI 橋接器（`codeagent-wrapper`）與 R2 二進位下載** | 本專案已於 2026-08-10 實證淘汰 `agy -p` headless wrapper、改走 `gemini-mcp-tool` MCP；引入 Go 跨平台二進位檔與 7 家 CLI 旗標相依會大幅提高維護與 Windows/macOS 行程樹掃除複雜度，違反極簡原則。 |
| **三套並行的 Context / Spec 系統（`.ccg/` + `.context/` + `openspec/`）** | 歷史包袱導致資料結構分裂與模板變數殘留漂移；我們維持單一 `wf-state.sh` + `docs/` 單一事實來源。 |
| **Regex 版 `quality_checker.js` / `security_scanner.js` 品質門檻** | 實查證實 `quality_checker.js` 對 Dart/TS/Go 皆僅檢查行長與檔長、無 AST 語意能力；本專案已有 `flutter analyze` 與 981 tests，不應以弱 regex 取代 compiler/analyzer。 |
| **`override-refusal`（`/hi` 改寫對話 `.jsonl` transcript 繞過安全拒答）** | 屬於高風險對話竄改工具（直接修改 `.claude/projects/*.jsonl` 與 `.codex/sessions/*.jsonl`），與工程嚴謹性與稽核可信度原則相牴觸，堅決不納入。 |
| **全域 `~/.claude/` 安裝器與 `npm` 模板變數注入管線** | 本專案是 repo-local 工作流，直接隨專案版控演進，不需要跨電腦全域模板替換器與多餘的安裝狀態機。 |

> **📌 F1–F6 共 6 項為 2026-11-18 新增待辦提案（均已排除與 `§3 提案 2`、`§3.6 R9/R12(a)`、`§5 B2`、`§8.2 A1/A5`、`C5`、`D1`、`E1/E3/E5` 之重複）；依 C14 紀律，本節原對位基準為本專案 `0bc03b7` 與 `ccg-workflow` `2f12cc5`（`2026-11-18`），最新對位見下方 `2026-12-20` 校正。**
>
> **📌 2026-12-20 上游追蹤與本機實況校正（R1 + R2 · `fengshao1227/ccg-workflow`）**：
> - **Repository**：<https://github.com/fengshao1227/ccg-workflow>（HTTP 200 Active，`archived: false`，**6,004★**，`/releases/latest` 回傳 HTTP 404〔僅 binary release tag `preset`〕，最新 Git Tag **`v3.8.4`**，`HEAD` `998c9e0add3f6afc849cc482c40b9f077c539587` / `998c9e0a` `2026-12-15T03:21:50Z`）。
> - **自 `v3.7.4` `2f12cc5f` 以來變化**：**+74 commits**（`v3.7.5`–`v3.8.4`）。
> - **關鍵演進摘要**：`v3.8.0`（`5873a493`）新增選用 `templates/hooks/session-guards.js`（仍採**預設關閉 `CCG_GUARDS=all` + fail-open**，反證我方在 `.claude/settings.json` 預設啟用與 PR #220 `"onFailure": "block"` 更嚴謹）；`codeagent-wrapper 5.17.0` 支援 `--review-effort` 與 per-backend `<backend>=` 模型路由（`agy` 預設 `--dangerously-skip-permissions`）；修正 `settings.json` hook timeout 單位誤寫毫秒（`10000`→`10` / `5` / `15` 秒）；hook 呼叫 `git` 改從 PATH 解析絕對路徑並設 `NoDefaultCurrentDirectoryInExePath=1`（撰寫跨平台 hook 時具安全性參考）；新增 `ccg backup`、`ccg update` 與 binary `SHA256SUMS` 校驗（維持不引入 Go wrapper 之結論）。
> - **本機 R2 實況（`HEAD=cc5e7e0`）**：`wf-state.sh` 已演進至 **578 行**、`SKILL.md` **301 行**、**7 支 hooks + 10 支 hook 測試**、`R12(a)` 已於 PR #256 落地 `REWORK_CAP=2`；`F1–F6` 全數維持 **`⬜ 提案`**。

---

## 🟪 第十部分：garrytan/gstack 單人全棧工程工廠比對 (2026-11-18)

> **來源**：<https://github.com/garrytan/gstack>
> **查證方式**：以 `gh repo view`、`gh api` recursive tree（5,615 筆路徑）與 `Accept:application/vnd.github.raw` 實地讀取 `v1.100.0.0`（`HEAD` `fda9dea79f131d7731259b9275fc82c04387ca37`，`2026-11-18T16:17:08Z`，141,990★，MIT），包含 `VERSION`、`package.json`、`setup`（5,277 行 bash）、`ETHOS.md`、`ARCHITECTURE.md`、`docs/{skill-routing-and-contracts,skill-gates,pregate}.md`、`scripts/{gen-skill-docs,skill-check,test-free-shards,test-paid-shards}.ts`、`scripts/resolvers/{index,preamble,preamble-hoist,outside-voice}.ts`、`scripts/resolvers/preamble/generate-preamble-bash.ts`、`hosts/claude.ts`、`hosts/claude/hooks/{skill-route-hook,skill-contract-stop-hook,ceo-review-gate,autoplan-stop-gate}.ts`、`lib/{state-root,skill-route,redact-engine,jsonl-store,egress-receipt}.ts`、`bin/{gstack-state-root.sh,gstack-config,gstack-telemetry-log,gstack-learnings-log}`、`careful/bin/check-careful.sh`、`freeze/bin/check-freeze.sh`、以及 12+ 份核心 `*/SKILL.md.tmpl`（`office-hours`、`plan-ceo-review`、`plan-eng-review`、`autoplan`、`review`、`verify`、`qa`、`ship`、`cso`、`spec`、`retro`、`codex`、`guard`、`browse`）。
>
> **定位與前幾部分的差異**：
> - `gstack` 是目前已檢視系統中**工程完成度與規模最高**的實戰工作流工廠（5,615 tree entries、1,000+ 測試與三層評測）：從產品創辦人盤問（`/office-hours`）、CEO/Eng/Design 計畫審查（`/autoplan`）、安全護欄（`/guard`）、跨模型獨立意見（`/codex`）、瀏覽器/API 回歸（`/qa` + `$B`）、不可變門檻驗收（`/verify`）一路做到 22 步發布（`/ship`）與跨工具回顧（`/retro`）。
> - 更重要的是，它在演進至 `v1.100.0.0` 的過程中直面了所有大型 skill 體系的共同痛點——**Prompt 膨脹、多宿主漂移、Stop hook 競態、與模型偷懶繞過門檻**——並給出了極高品質的系統級解方。
>
> **核心結論**：我們在**單一確定性階段狀態機（`wf-state.sh`）**與 **STAGE 1→6 Git Worktree + PR Review 自動化閉環**保持輕量簡潔且專注單一 Flutter package；但 `gstack` 在 **Fail-Closed `Edit/Write` 實體凍結與 `Bash` 防護（`/guard`）**、**解決 JSONL flush 競態的有限次 `Stop` 合約門檻（`readSettledTranscript`）**、**`tree` 雜湊驗收免重測 + `origin/main` 不可變門檻基準**、**外部/平行通道逾時強制標記 `MISSING COVERAGE`**、**雙宿主結構等價測試**以及 **`ETHOS.md` §9「Earn Its Place」元件剪枝紀律**上，提供了高度可移植、極高投報比的工程規範。

### 1. 系統概覽

**`garrytan/gstack`（`v1.100.0.0`，`fda9dea`）**：以 Bun（`>= 1.4.2`）+ TypeScript + bash 打造的完整工程套件：
1. **單一事實來源編譯管線（`scripts/gen-skill-docs.ts` + `skill-check.ts`）**：由 `.tmpl` 編譯出 15 種宿主（`hosts/*.ts`）之 `SKILL.md`；以 `preamble-hoist.ts` 將 Tier 2+ 約 27KB 共用指令提取為附 12-hex SHA256 `sharedId` 的 `sections/preamble.md`；以 `applyCatalogTrim()` 將常駐 `description:` 壓縮至 `230` 字元內；`skill-check.ts` 驗證 YAML、指令與 `git ls-files` freshness。
2. **雙語狀態根與安全資料管線（`lib/state-root.ts` + `bin/gstack-state-root.sh`）**：以 `test/state-root-parity.test.ts` 鎖定 TS 與純 bash builtins 等價；設定採 `MERGED_CONFIG_KEYS` 取跨層**最嚴格值**；`telemetry`、`learnings.jsonl`、`decisions.jsonl` 寫入前強制經過 `hasInjection()` 過濾與 `lib/redact-engine.ts` fail-closed 機密遮罩。
3. **兩類確定性 Hooks（`careful`/`freeze` + `hosts/claude/hooks/`）**：`PreToolUse` 的 `check-careful.sh`（分級 `deny`/`ask` + `$IFS`/base64 混淆偵測）與 `check-freeze.sh`（詞法 + 物理 `readlink` 40 層雙解析 + `EXIT` trap fail-closed）；`Stop` / `SubagentStop` / `UserPromptSubmit` 則含 `skill-route-hook.ts`、`skill-contract-stop-hook.ts`、`ceo-review-gate.ts`、`autoplan-stop-gate.ts`。
4. **全套角色 Skills、雙軌瀏覽器與三層評測**：涵蓋 `office-hours` → `autoplan` → `review` → `qa` → `verify`（`.gstack/pregate.json`）→ `ship`（22 步 + `tree` 雜湊快取）→ `cso` → `retro`；瀏覽器採 macOS Aside（`egress.jsonl` hash-chain 稽核）+ Bun headless Chromium daemon（`$B`，ARIA `@e1` ref + L1–L6 防間接注入）；測試分 Tier 1 免費分片 + `EVALS=1` 真實 CLI 付費評測，並以 `ETHOS.md` §9 + `gstack-inventory --check` 淘汰無效 skill 膨脹。

**`gen-dev-workflow`（本專案 `2026-11-18` `0bc03b7` 實況）**：**63 個 skills**、**15 個 `.claude/agents/*.md`** 與 **15 個 `.agents/agents/*.yaml`**、430 行 `wf-state.sh`、4 支 `.claude/hooks/*.sh`（僅覆蓋 `PreToolUse(Agent)` 的 `responder` 檢查與 `ask-gemini` 路徑檢查，**無 `Edit`/`Write`/`Bash` 守衛、無 `Stop` hook**）、5 支 hook 測試、981 個 Dart/Flutter 測試基線。（**`2026-12-20 HEAD=cc5e7e0` 對位**：`wf-state.sh` 現為 **578 行**、`SKILL.md` **301 行**、已透過 Issue #259 / PR #260 補齊 `wf-guard-worktree-freeze.py` 與 `guard-dangerous-bash.py` 及 `MISSING COVERAGE` 契約〔`G1`/`G4` ✅〕，連同 `wf-dev-log.sh` 共 **7 支 hooks + 10 支 hook 測試**；`.agents/hooks.json` 仍缺 3 支護欄腳本共 4 條 handler，見 `Drift-2` / `G5`。）

### 2. 機制對位矩陣

| 面向 | `garrytan/gstack` (`v1.100.0.0`) | `gen-dev-workflow`（本專案 `2026-11-18`） | 判定 |
|:---|:---|:---|:---|
| **階段狀態機控制** | 以檔案產物（`ceo-plans/`、`autoplan` phase marker、外部 `ship` invocation record）+ Stop gates 串接，無單一中央狀態機 | 單一 `wf-state.sh`（430 行〔`2026-12-20` 現為 `578` 行〕`jq` 原子寫入 + `legal_transition()` 棘輪 + `pause_level` 三檔） | **我們更簡潔統一** |
| **主對話 `Edit/Write` 與 `Bash` 護欄** | `/guard` = `check-freeze.sh`（詞法+物理路徑雙驗 + `EXIT` trap fail-closed）+ `check-careful.sh`（混淆偵測 + `deny`/`ask`） | 僅 `PreToolUse(ask-gemini)` 事後檢查 worktree 差集；**主對話 `Edit`/`Write` 與 `Bash` 零 hook 攔截**（`2026-11-18` 當時；`2026-11-21` PR #260 已補齊 `G1`，`.agents/hooks.json` 跨宿主同步見 `Drift-2`） | **他大勝**（`G1` 已補平 Claude 側） |
| **`Stop` 結束合約檢查** | `readSettledTranscript` 等 flush ≤2s、只檢 `isFinalTurn`、有限次阻擋（`MAX_BLOCKS`）+ 未知格式 canary fail-open | **零 `Stop` hook**；`SKILL.md` 的 `alwaysThinkingEnabled` 移除與 STAGE 6 收尾靠散文提醒（`command-cheatsheet.md` 明載無兜底） | **他大勝** |
| **多宿主同步與等價驗證** | `.tmpl` → 15 宿主單源編譯 + `skill-check.ts` freshness + `state-root-parity.test.ts` | `.agents/{skills,hooks,rules}` 用 symlink 共用，但 `.claude/agents/*.md` vs `.agents/agents/*.yaml`（15 對）與 `settings.json` vs `hooks.json` **無等價檢查** | **他大勝** |
| **Prompt / Catalog Token 控管** | `preamble-hoist.ts`（`sharedId` 指標，對應 **§2.7 S1** / **§5 A4**）+ `applyCatalogTrim`（`description ≤ 230`）+ `ETHOS` §9 剪枝 | 63 支 skill 中僅 `retro` 已設 `disable-model-invocation: true`、`C2` 僅擬處理 `gen-dev-workflow`；剩餘 **61 支常駐 model-invoked skill catalog 與 7 個孤兒 agent（§8.4）無預算控管** | **他大勝** |
| **不可變驗收與免重測** | `.gstack/pregate.json` **預設讀自 `origin/<base>`**（防 PR 改弱門檻，對應 **§8.2 A5**）+ `READY_FOR_SHIP tree=<hash>` 免重跑 | `verifier` 引述測試數（A2）與 `D3` 三態，但無 `tree` hash 收據，STAGE 3→4 重跑與否無密碼學依據 | **他勝** |
| **跨模型超時與失敗語意** | `outsideVoiceGuard`（`exit 78` 防自呼）+ `codex-probe` + 外>內雙層超時（`exit 124`）+ **空/逾時必標 `MISSING COVERAGE`** | `mcp-delegation-discipline.md` 明寫「無 `--print-timeout` 限制」；缺 `MISSING COVERAGE` 防靜默放行 | **他勝** |
| **寫前安全過濾與記憶稽核** | `redact-engine.ts` + `hasInjection()` 過濾所有寫入 JSONL 之學習/決策/遙測；`/cso` 獨立啟動器跳過遙測 | **C12** 僅提案在 debug log 遮罩 `<REDACTED>`，尚無通用寫前注入與機密攔截 | **他勝** |
| **領域工具鏈負擔** | 200+ `bin/gstack-*`、5,277 行 `setup`、Bun headless Chromium `$B`、Aside、Swift/Design/Capy `crew` | 專注單一 Flutter package（`flutter analyze` + `flutter test`），零瀏覽器 daemon 負擔 | **我們勝於輕量精準**（適合單 repo 需求） |

### 3. 他的關鍵設計（我們沒有或可深化的）

#### 3.1 Fail-Closed `PreToolUse` 路徑凍結與指令守衛（`freeze/bin/check-freeze.sh`、`careful/bin/check-careful.sh`）
`gstack` 的 `/guard` 組合了兩支針對主對話本身的 `PreToolUse` 守衛：
1. **`check-freeze.sh`（`Edit|Write|NotebookEdit`）**：設定 `EXIT` trap `_freeze_backstop` 確保腳本任何非零異常退出一律輸出 `permissionDecision: "deny"`（絕不因 parse error 放行）；更重要的是同時解析**詞法路徑（lexical）**與**物理路徑（`pwd -P` + 最多 40 層 `readlink` 解析 `<link>/..`）**，兩者皆須落於 `freeze-dir.txt` 內才放行。這能從根本防止「worktree 啟用中，主對話卻手滑 `Edit` 到主 repo 原始檔案」或透過 symlink 逃逸。
2. **`check-careful.sh`（`Bash|PowerShell`）**：偵測 `$IFS` 與 base64-to-shell 混淆，將破壞性指令分級為 HIGH（如 `rm -rf /`、`rm -rf ~`、預設分支 force-push 直接 `deny`）與 MEDIUM（`git reset --hard`、`git checkout/restore .`、`drop table` 等轉 `ask`），且使用者自訂 `careful-patterns.txt` **只能加嚴不能削弱基準**。

#### 3.2 Settled-Transcript 有限次 `Stop` 合約門檻（`hosts/claude/hooks/skill-contract-stop-hook.ts`、`ceo-review-gate.ts`）
寫 `Stop` Hook 最容易踩的兩個坑是「CLI 尚未把最後一則訊息 flush 進 JSONL transcript 就觸發 Stop」與「阻擋條件寫死導致模型陷入無限重試死鎖」。`gstack` 的設計極具工程參考價值：
1. **`readSettledTranscript()`**：最多輪詢等待 2 秒，確認最後一則 assistant message 已落地才評估；
2. **`isFinalTurn()` + 背景 Agent 檢查**：若該輪是在對人類提問或仍有背景 subagent 運行（未逾 `AGENT_STALL_MS`）則直接放行，絕不打斷正常對話；
3. **原子有界阻擋 + Canary Fail-Open**：每個 skill 最多阻擋 1 次（`MAX_BLOCKS = 1`；`ceo-review-gate` 上限 3 次），計數原子寫入 `skill-contracts/<session>.json`；若遭遇未預期的 JSONL schema 則遞增 canary 計數並 **fail-open**，確保 Claude Code 改版不會鎖死工作區。
- **對位本專案**：正好能安全修補 `SKILL.md:19-23, 154-156, 172, 188`（`2026-11-18` 舊行號；`2026-12-20` 301L 版現為 `:172-174, 190, 206`；`alwaysThinkingEnabled` 遺忘清理）與 `command-cheatsheet.md` 標註的「STAGE 6 無 hook 兜底」風險。

#### 3.3 `tree` 雜湊免重測與 `origin/<base>` 不可變 Gate 基準（`ship/SKILL.md.tmpl`、`docs/pregate.md`）
- **`READY_FOR_SHIP tree=<tree>`**：`/verify` 產出帶 git tree hash 的驗證結果，`/ship` 比對當前工作樹雜湊若未異動即直接免除冗餘重跑（只在異動時觸發）。本專案 `flutter test` 現已有 981 tests，透過 `git write-tree` 收據即可在 STAGE 3 驗通過且 STAGE 4 未改檔時零風險免重跑。
- **`pregate.json` 讀自 `origin/<base>`**：`gstack-checks` 預設從遠端目標分支讀取品質門檻定義，防止 PR 分支自己改弱檢查規則通過 CI（head 僅允許新增更嚴格的 check lane）。這與本文件既有待辦 **§8.2 A5**（抓 `skip:`/`// ignore:` diff 降標）形成前後呼應。

#### 3.4 跨模型/平行通道 `MISSING COVERAGE` 與雙層 Timeout 契約（`codex/SKILL.md.tmpl`、`scripts/resolvers/outside-voice.ts`）
`gstack` 呼叫跨模型意見前會跑三道防線：(1) `outsideVoiceGuard` 檢查宿主環境變數，禁止 Claude 呼叫 Claude 或 Codex 呼叫 Codex（`exit 78`）；(2) `gstack-codex-probe` 預檢 auth/model/sandbox 可用性；(3) 外層 Bash timeout 嚴格大於內層 `run-with-timeout`（`360s > 330s` / `600s > 540s`）確保超時可被診斷為 `exit 124`。**最重要的是結果契約**：一旦外部意見逾時或回傳空白，**嚴禁靜默忽略並宣稱整體 `PASS`**，必須明確標示 **`MISSING COVERAGE`**。
- **對位本專案**：我們的 `mcp-delegation-discipline.md`（14 行〔`2026-11-18` 當時；`2026-12-20 HEAD=cc5e7e0` 現為 `16` 行〕）明記「無 `--print-timeout` 限制」，且 STAGE 3 多 angle `verifier` 或 `ask-gemini` 若某一路徑異常空回或超時，現制（`2026-11-18` 當時）缺少強制區分「全部過關 (`PASS`)」與「部分視角缺席 (`MISSING COVERAGE`)」的明確合約（`2026-11-21` **G4** Issue #259 / PR #260 已補上 `MISSING COVERAGE` 標記契約，雙層 timeout 依 spec 排除）。

#### 3.5 `ETHOS.md` 原則 9「Earn Its Place」與雙宿主等價測試（`ETHOS.md`、`bin/gstack-inventory --check`、`test/state-root-parity.test.ts`）
- **元件減法與 Catalog 預算**：`ETHOS.md` 原則 9 明定每個 skill/步驟都消耗 token 與模型注意力，定期跑 "Why null?" 檢視保留、修正或刪除；並以 `applyCatalogTrim()` 將 model-invoked `description` 限制在 `230` 字元內。本專案實查已累積 **63 個 skills** 與 **7 個從未被 `gen-dev-workflow` 引用的孤兒 `.claude/agents/*.md`**（§8.4 已點名但未立項清點），正是引入此紀律的最佳時機。
- **雙語言 / 雙宿主等價測試**：`state-root-parity.test.ts` 與 `skill-check.ts` 用測試鎖死多端設定與文件不漂移。本專案同時維護 15 份 `.claude/agents/*.md` 與 15 份 `.agents/agents/*.yaml`、`.claude/settings.json` 與 `.agents/hooks.json`，且已實查出 `verifier.md`、`verifier.yaml` 與 `delegation-and-parallel.md` 仍殘留舊基線 `606`（vs `CLAUDE.md` `981`，列為 `Drift-1`）、`docs/architecture/2026-12-26-gen-dev-workflow-analysis.md` 與 `docs/architecture/2026-12-12-wf-state-harness-guardrail.md` 之內部漂移（列為 `Drift-3`），以及 `.agents/hooks.json` 僅存 2 條之跨宿主防護落差（列為 `Drift-2`），亟需等價驗證測試鎖死。

#### 3.6 與既有待辦交疊之機制對照（不重複開號）
- **`preamble-hoist.ts`**（`sections/preamble.md` + `sharedId` 防重讀）：精準對應既有 **§2.7 S1**（`<20k` 截斷防線，目前 `subagent-driven-development` 32KB、`writing-skills` 26KB 仍未修）與 **§5 A4**（共享 `references/` DRY）；
- **`skill-route-hook.ts`**（`triggers:` 閾值 `0.66`、預設 `off`）：對應既有 **§5 B2**（Context 自動偵測啟動 skill）；
- **`learnings.jsonl` / `decisions.jsonl`**：其經驗與架構決策沉澱角色與 **§3.6 R9 / E3**、**C3** 重疊（僅「寫前 `hasInjection()` 過濾」屬淨新安全強化，併入 **G5**）；
- **`greptile-triage.md`**：對應既有 **E7**（`bugbot-triage.md`）；
- **`review` `Gate edits:` (`RH-*` 標籤)**：對應既有 **§8.2 A5**；
- **`qa`「1 次改到無關檔案立刻停」**：與 **§3.6 R12(a)** / **E5** 互為補充；
- **`autoplan` 6 大決策原則**：為 **E4**「經驗性分叉分類」之外補充了「Taste/User Challenge 匯總至單一 Final Approval Gate」。

### 4. 我們的關鍵優勢（他沒有的）

1. **高內聚單一狀態機（`wf-state.sh`）vs 分散式檔標記**：`gstack` 跨 `/office-hours` → `/autoplan` → `/review` → `/verify` → `/ship` 仰賴多處獨立標記檔與 `stop-gate` 串接；我們以 430 行（`2026-12-20` 現為 `578` 行）`wf-state.sh` 統一管理 `0a→0b→1→2→3→4→5→6→done` 與 `done→5`/`6` 重入，且以 `set -C` 防併發認領，狀態轉換一目了然。
2. **輕量單 repo 實戰 vs 巨型多棧基礎設施**：我們的 `gen-dev-workflow` 主體僅 `SKILL.md`（281 行〔`2026-12-20` 現為 `301` 行〕）+ 8 份 `references/` + 4 支精悍 hooks（`2026-12-20` 現為 `7` 支 hooks），零 Bun binary 編譯與瀏覽器 daemon 維護負擔，專為 `flutter_inspector` 單人開發者設計。
3. **STAGE 1→6 完整 GitHub Issue / PR Review 自動化閉環**：我們在 PR #246 已統一 `brancher` 建 Issue（`--assignee @me` + Project `In Progress`）、`publisher` 建 PR、STAGE 5 `responder`（`wf-guard-stage-check.sh` 硬擋未切狀態派發）與 STAGE 6 同步文件與清理 Worktree。

### 5. 建議借鏡（按投報比排序，G1–G6）

| 順位 | 借鏡項 | 做法 | effort | 狀態 |
|:---:|:---|:---|:---:|:---|
| 1 | **G1** `PreToolUse(Edit\|Write\|Bash)` 主對話 Worktree 凍結與危險指令護欄 | 借鏡 `check-freeze.sh` + `check-careful.sh`：(1) 當 active `wf-state` 綁定 worktree 時，主對話 `Edit`/`Write` 須經詞法與物理 `readlink` 雙解析落於該 worktree 內（附 `EXIT` trap fail-closed）；(2) `Bash` 攔截 `rm -rf ~`、`git push --force main`、`git reset --hard` 與 `$IFS`/base64 混淆（補足 `wf-guard-delegate-cwd.sh` 只防 `ask-gemini` 之盲區） | 中 | ✅ 已完成（2026-11-21，Issue #259 / PR #260）；未做：`$IFS`／base64 混淆偵測（規格 §5.2 排除） |
| 2 | **G4** 跨模型/並行視角 `MISSING COVERAGE` 誠實退化與雙層 Timeout | 更新 `mcp-delegation-discipline.md` 與 `delegation-and-parallel.md`：(1) 派發前驗證同家族隔離與 auth 就緒；(2) 外層超時嚴格大於內層以保留可診斷退出碼；(3) 任一審查 lens 或 `ask-gemini` 逾時/空回應時**嚴禁靜默宣告 `PASS`**，強制於報告標記 `MISSING COVERAGE` 區分於 `FAIL: INFRA` 重試 | 極低 | ✅ 已完成（2026-11-21，Issue #259 / PR #260）；未做：同家族隔離、雙層 timeout（規格 §5.2 排除） |
| 3 | **G5** 雙 Harness 結構等價測試 + 寫前 Prompt Injection / Secret 掃描 + `.agents/hooks.json` 跨宿主護欄補齊（`Drift-2`） | (1) 在 `.claude/hooks/tests/` 新增等價檢查：驗證 `.claude/agents/*.md` ↔ `.agents/agents/*.yaml`（角色與 `effort`）、`verifier.*` 測試基線一致（鎖定 `Drift-1` `606→981`）、以及 `.claude/settings.json` ↔ `.agents/hooks.json` 護欄一致（擴展 `test_project_settings_hooks.sh`）；**`2026-12-20` R2 掛載 `Drift-2` P1 修復**：補齊 `.agents/hooks.json`（38L 目前僅 2 條）缺少的 **3 支護欄腳本共 4 條 handler**（`wf-guard-delegate-cwd.sh` pre/post、`wf-guard-worktree-freeze.py`、`guard-dangerous-bash.py`；`wf-dev-log.sh` 2 條依 `delegation-and-parallel.md:61` 屬刻意僅掛 Claude Code）；(2) 在 `retro` / 未來 `E3` 持久記憶寫入前加入簡易類指令注入與機密關鍵字掃描；**`2026-12-20` 吸納上游**：借鏡 `test/hook-entrypoint-await.test.ts` 與 `bin/gstack-ablation-audit` 確保 hook entrypoint 與 transcript 稽核不靜默 fail-open | 低 | ⬜ 提案（含 `Drift-2` P1 修復） |
| 4 | **G3** `git write-tree` 驗收雜湊收據 + `origin/main` 不可變門檻基準 | (1) `verifier` 於 STAGE 2/3 全綠通過時將 `git write-tree` 雜湊寫入 `wf-state`（`wf-state.sh` 白名單欄位）；STAGE 4 發布前若樹雜湊未變即免重跑 981 tests（`2026-12-20` 吸納 `v1.111–v1.113` `(commit, tree)` 延續與 `ruled edit:<path>` 裁決語意）；(2) 分析與測試執行腳本/門檻基準以 `origin/main` 為準，防止 PR 分支自行降低標準（與 `§8.2 A5` diff 降標檢查互補） | 低 | ⬜ 提案 |
| 5 | **G2** 基於 `readSettledTranscript` 與有界阻擋的 `Stop` 收尾守衛 | 在 `.claude/settings.json` 評估掛載輕量 `Stop` hook：僅在 `isFinalTurn()` 且等 JSONL flush ≤2s 後檢查 `alwaysThinkingEnabled: true` 是否於 STAGE 4/5/6 結束時忘記移除或 STAGE 6 是否漏跑清理；嚴格設定 `MAX_BLOCKS = 1` + 未知 transcript schema canary fail-open 防鎖死（**`2026-12-20` 吸納 `#5199` / `#4801` / `#4802`**：強制 `await stdin`/flush/`if (import.meta.main)` 防 fail-open，並忽略 subagent `<agent-message>` 區塊防誤觸發） | 中 | ⬜ 提案 |
| 6 | **G6** `Earn Its Place` 元件盤點與 63-Skill Catalog 預算剪枝 | 依 `ETHOS.md` §9 與 `applyCatalogTrim` 原則：(1) 定期審查 `§8.4` 點名之 7 個孤兒 `.claude/agents/*.md` 決定收編或移除；(2) 盤點現有 62 支 model-invoked skill（63 支扣除已設 `disable-model-invocation: true` 之 `retro`），為 `gen-dev-workflow`（**C2**）以外剩餘 61 支訂定 `description` 字元上限（如 `≤ 250` chars）並核對是否可改 `disable-model-invocation: true` | 低 | ⬜ 提案 |

### 6. 刻意不學（保持 Good Taste 的底線）

| 上游有、我們不採用 | 理由 |
|:---|:---|
| **200+ `bin/gstack-*` + 5,277 行 `setup` + `.tmpl` 15 宿主編譯器** | `gstack` 是跨 15 個 AI CLI 平台公開發行的通用套件，故需要龐大安裝腳本與多宿主轉譯器；本專案僅服務單一 repo 內的 Claude Code + Antigravity（且已透過 symlink 共用 `skills`/`hooks`/`rules`），引入 5,000+ 行 bash 與編譯管線是純粹的過度工程。 |
| **Bun headless Chromium `$B` daemon + Aside / ngrok tunnel + `make-pdf` / `ios-qa` / `design`** | 本專案為純 Flutter/Dart 開發工具 package，UI 除錯自有 `flutter_inspector` / Dart MCP，無需為工作流額外維護 Chromium daemon、50K 環形緩衝與 L4 ONNX Sidecar。 |
| **`gstack-telemetry-log` 社群遙測上報與 `crew/` 多車道 merge train** | 單人單 repo 開發不需要匿名社群遙測收集管線，也不需要多工程師自動合併車道。 |
| **依賴 1,000+ 測試與 `EVALS=1` 付費 LLM-as-judge CI 才敢開通的默認關閉 Hooks** | 本專案無 `.github/` CI 與專職評測 API 預算；我們以高內聚的少數確定性 shell/python hooks 搭配本機 5 支確定性測試（`2026-11-18` 當時；`2026-12-20 HEAD=cc5e7e0` 現為 **10 支測試，10/10 PASS**）直接預設啟用，成本結構完全不同。 |

> **📌 G1–G6 共 6 項：截至 2026-12-20 已完成 2 項（G1, G4 於 Issue #259 / PR #260 落地），其餘 4 項（G2, G3, G5, G6）為 ⬜ 提案（均已避開與 `§2.7 S1`、`§3.6 R9/R12(a)`、`§5 A4/B2`、`§8.2 A1/A5`、`C2/C3/C12`、`E3/E4/E5/E7`、`F6` 之重複）；依 C14 紀律，本節原對位基準為 `gen-dev-workflow` `0bc03b7` 與 `gstack` `v1.100.0.0` (`fda9dea`)，最新對位見下方 `2026-12-20` 校正。**
>
> **📌 2026-12-20 上游追蹤與本機實況校正（R1 + R2 · `garrytan/gstack`）**：
> - **Repository**：<https://github.com/garrytan/gstack>（HTTP 200 Active，`archived: false`，**145,013★**，最新 Release / Tag **`v1.113.1.0`** `2026-12-18T21:24:00Z` tag `5f8995cc2232539f9e991e1f7c05064f63d2663a`；`HEAD` `ec10f54671f1d97c79c4933e3393202dd7867395` / `ec10f546` `2026-12-19T22:31:33Z`）。
> - **自 `v1.100.0.0` `fda9dea7` 以來變化**：**+761 commits**（自 `v1.113.1.0` 起 +12 commits）。
> - **關鍵演進吸收**：`#5199` 修復 `destructive-guard-hook.ts` 未 `await stdin` 致 fail-open 並以 `if (import.meta.main)` + stdout flush 鎖定 17 支 entrypoint 與 `test/hook-entrypoint-await.test.ts`（補強 **G2** 與 **G5**）；`#4801`/`#4802` `skill-route-hook.ts` 忽略 `<agent-message>` 防誤觸發（補充 **G2**）；`#4827` 同 repo `git worktree list` 跨 worktree `rm` 鬆綁（保留目錄/.git/symlink/glob/`rm -r` 嚴格阻擋）；`v1.104.4`/`5` 同家族 second-model review 拒絕；`v1.111–v1.113` `(commit, tree)` review continuity 與 `ruled edit:<path>` 裁決（補強 **G3**）；**`ETHOS` Principle 12**（*A Failed Evaluation Is an Engineering Lead*，以明確呼叫端上限 + 非阻擋 `$1,000` 告警取代預設 $150/24h 上限）與 `bin/gstack-ablation-audit`（補充 **G5**）。
> - **本機 R2 實況（`HEAD=cc5e7e0`）**：`G1`、`G4` ✅ 已完成（Issue #259 / PR #260，依 spec 排除 `$IFS`/base64 混淆與同家族／雙層 timeout）；`G2`、`G3`、`G5`（掛載 `Drift-2` P1：`.agents/hooks.json` 缺 3 支護欄腳本共 4 條 handler）、`G6` 維持 **`⬜ 提案`**。

---

## 🟨 第十一部分：Fable-Orchestrator 查證與公開 */fable-orchestrator 生態系比對 (2026-11-18)

> **來源與查證限制（重要）**：
> 1. **裸名稱 `Fable-Orchestrator` 查證結果（無法存取／無單一官方倉庫）**：以 GitHub CLI 實測 `gh api users/Fable-Orchestrator` 回傳 **HTTP 404**（`{"message": "Not Found", "documentation_url": "https://docs.github.com/rest", "status": "404"}`），且 `gh repo view Fable-Orchestrator/Fable-Orchestrator --json name,url,isPrivate,description` 回傳 **`GraphQL: Could not resolve to a Repository with the name 'Fable-Orchestrator/Fable-Orchestrator'. (repository)`**。若公開 GitHub 之外另存在名為 `Fable-Orchestrator` 的私有或閉源倉庫，本輪查證完全無法存取，**不對該未知私有目標作任何內容臆測或補齊**。
> 2. **公開 `*/fable-orchestrator` 實作家族實查**：以 `gh search repos "Fable-Orchestrator" --match name --limit 20` 實證 GitHub 上存在多個活躍公開（`isPrivate: false`）的 `*/fable-orchestrator` 專案，我們實地檢視了其中 Top 4 具實作程式碼與測試之倉庫（皆為 MIT 授權，且模型名稱依各該倉庫原文保留，不作替換）：
>    - **`codejunkie99/fable-orchestrator`**（<https://github.com/codejunkie99/fable-orchestrator>，614★，`HEAD` `e6345e56d3a6fc7456cda0dd352a6f6c993b1125`）：Codex `$fable` skill + `ask_fable.sh` 呼叫無頭 `claude --print`。
>    - **`100yenadmin/fable-token-saving-skills-orchestrator`**（<https://github.com/100yenadmin/fable-token-saving-skills-orchestrator>，103★，`HEAD` `cf1d9a31b1ef1d123d64e9ed825fbab0322c17b0`）：FTSO 省 Token 編排套件，含 `dense-turns.md`、`keepalive-economics.md`、`stop-autonomous-guard.py` 與 `stop-keepalive-guard.py`。
>    - **`Rylaa/fable5.2-opus5.5-orchestrator`**（<https://github.com/Rylaa/fable5.2-opus5.5-orchestrator>，86★，`HEAD` `f061e453c1bf378cde4a9b67aa216ecc30c74dd1`）：Claude Code plugin，含 `inject_instructions.py`、`solo_guard.py`、`remind_chair.py`、`cleanup_session_cache.py` 與 `playbook/SKILL.md`。
>    - **`BuildContext/fable-orchestrator`**（<https://github.com/BuildContext/fable-orchestrator>，4★，`HEAD` `ff39e8cb756ce681f4bf3ae5a538b67743717b8b`）：`DannyMac180/fable-advisor` 實戰強化分支，含 `block-architect-product-write.py`、`block-named-cli-lane.py`、`run-grok-headless.sh` 與 `orchestration/SKILL.md`。
>
> **定位與前幾部分的差異**：這四個公開專案構成了一個明確的**「高價架構師／主席（Fable / Opus）+ 廉價／異質執行車道（Sonnet / Grok / DeepSeek）」Token 經濟學與多工防呆模式群**——核心不在生命週期狀態機或 PR 流程，而在**極端壓縮昂貴主指揮的 context 消耗與避免主模型「親自下場寫碼或半途空談停頓」**。
>
> **核心結論**：這 4 個專案幾乎不具備工程級跨階段狀態機或工作樹隔離（多靠提示詞與單點 hook 防呆），我們在 SDLC 流程、Worktree 隔離與審查深度遠勝；但其中提煉出的 **40 行 Subagent 回報上限 + 原證落盤**、**主指揮 200 行預消化規則與 5 分鐘 Prompt Cache 密集回合**、**Exit-First `^STATUS:` 尾行解析 + 禁止對唯讀 Agent 誤傳 `name` 剝奪白名單**、**活躍計畫反半途空談 `Stop` 守衛**、以及**無工具外部裁判次數上限**，恰好切中本專案 `150k` context 膨脹（`2026-11-18` 當時；`2026-12-20 HEAD=cc5e7e0` 現已升級為 `token-budget-gate.md` `<40% / 40–60% / >60%` 視窗制）與工具權限邊界的實務痛點。

### 1. 系統概覽

**公開 `*/fable-orchestrator` 生態系（4 個實測倉庫）**：
1. **`codejunkie99/fable-orchestrator`（614★，`e6345e56`）**：極簡 Codex skill（`skill/fable/SKILL.md` + `ask_fable.sh`）。Codex 維持檔案擁有權與執行，將 compact packet 送到無頭 `claude --print --effort low --permission-mode dontAsk --tools "" --no-session-persistence` 取得 DAG（單任務限最多 3 次 Fable 呼叫），再將實作嚴格路由至 `opencode-go/deepseek-v4-flash` 與 `opencode-go-responses/gpt-5.6-luna`。
2. **`100yenadmin/fable-token-saving-skills-orchestrator`（103★，`cf1d9a31`）**：圍繞 Anthropic **5 分鐘 Prompt Cache TTL**（寫 1.25× vs 讀 0.1×）設計的 Claude Code 套件：主張「密集回合（`docs/dense-turns.md`）」與「200 行預消化規則」，並附兩支 fail-open `Stop` hooks（`hooks/stop-autonomous-guard.py`、`hooks/stop-keepalive-guard.py`）及自熄式 `keepalive_tick.sh`。
3. **`Rylaa/fable5.2-opus5.5-orchestrator`（86★，`f061e453`）**：Claude Code「主席 / 工人」插件。`SessionStart`（`inject_instructions.py`）自動依 `ps` 祖先鏈/`--model`/marker 切換 Fable/Opus 且跳過 `--agent-id` 子進程；`PreToolUse`（`solo_guard.py`）在無 spawn 紀錄時於第 3 次產品寫入單次 deny 提醒委派，並對 prompt ≥1,500 字元無 `name` 之派發單次 deny 強制進 tmux pane；`playbook/SKILL.md` 強制工人原證寫入 `./.workflow/scratch/`、回報 ≤ 40 行；`SessionEnd` 清理孤立 tmux panes。
4. **`BuildContext/fable-orchestrator`（4★，`ff39e8cb`）**：針對 RN/Expo + `grok-implementer` 的強硬派護欄。`block-architect-product-write.py` 無條件禁止架構師寫入 `src/`/`ios/`/`android/`/`package.json`；`block-named-cli-lane.py` **反向禁止對 CLI 工人傳入 `name`**（防止 Claude Code 將其轉為 in-process teammate 並剝奪 agent 工具白名單）；`run-grok-headless.sh` 實作 Exit-First `^STATUS:` 解析與 300–900s stall watchdog。

**`gen-dev-workflow`（本專案 `2026-11-18` `0bc03b7` 實況）**：已具備實證化的模型分級（`delegation-and-parallel.md` 4 級分層 + D2 `Dispatch Brake` 主進程原地修 ≤20 行）與 `token-budget-gate.md`（60k/100k/150k 分級踩剎車〔`2026-11-18` 歷史行數 `41` 行；`2026-12-20 HEAD=cc5e7e0` PR #270 後現為 `46` 行、`<40% / 40–60% / >60%` 區間制，且 `SKILL.md` 現為 `301` 行、`wf-state.sh` `578` 行、`7` 支 hooks + `10` 支 hook 測試〕），但在 **Subagent 回報體積上限**、**主指揮讀取原檔前先預消化**、**5 分鐘 Prompt Cache 批次節奏**與 **Agent `name` 參數對工具白名單的隱性破壞**上尚無防護。

### 2. 機制對位矩陣

| 面向 | 公開 `*/fable-orchestrator` 生態（4 倉庫合計） | `gen-dev-workflow`（本專案 `2026-11-18`） | 判定 |
|:---|:---|:---|:---|
| **裸名稱與單一事實來源** | GitHub 無 `Fable-Orchestrator/Fable-Orchestrator`（404）；公開生態分散為 4 個理念相近但實作各異的獨立倉庫 | 單一倉庫內聚演進（`SKILL.md` + 8 `references/` + `wf-state.sh`） | **我們完勝於架構一致性** |
| **微任務 vs 委派邊界** | `BuildContext` 無條件禁寫產品碼；`Rylaa` 第 3 次編輯單次提醒（不區分修改大小） | **D2 `Dispatch Brake`**（單檔 ≤20 行且無公共 API 變更強制主進程原地修，消除冷啟動浪費） | **我們大勝**（他的禁寫破壞 D2） |
| **Context 與回報體積控制** | `Rylaa` 規定原證寫 `./.workflow/scratch/`、回報 **≤40 行**；`100yenadmin` 規定主指揮不直讀 **>200 行** raw diff/log | `token-budget-gate.md` 管「總量到 60k/100k/150k 後怎麼辦」（`2026-11-18` 當時；`2026-12-20` 現為 `<40% / 40–60% / >60%`）；缺「單次輸入/回報上限」的源頭節流（**§3 提案 3** 只管 shell 截斷） | **他大勝** |
| **Prompt Cache 經濟學** | `100yenadmin` 明文化 5 分鐘 TTL（1.25× 寫 vs 0.1× 讀）之「密集回合」批次策略 + `keepalive_tick.sh` | 未針對 5 分鐘 Cache TTL 設計派發集中節奏（heartbeat/keepalive 則屬 **§5.6** 刻意不學） | **他的密集回合洞見勝** |
| **Teammate `name` 參數陷阱** | `BuildContext/hooks/block-named-cli-lane.py` 實測發現對 `Agent` 傳 `name` 會轉 teammate 並剝奪 agent 工具白名單 | `.claude/agents/{verifier,reviewer}.md` 仰賴 `tools: [Bash, Read, Glob, Grep]`（對應 `.agents/agents/*.yaml` 之 `enable_write_tools: false`）防「球員兼裁判」，但未防派發時誤加 `name` | **他抓到關鍵平台地雷** |
| **無頭狀態解析抗誤殺** | `BuildContext/scripts/run-grok-headless.sh` 實作 **Exit-First `^STATUS:` 解析**（絕不在串流中途關鍵字誤殺） | **D3** 首行頂格契約明確，但尚未對未來外部無頭腳本明定 Exit-First 與靜默 watchdog 原則 | **他勝於串流邊界防呆** |
| **中途空談停頓攔截** | `100yenadmin/hooks/stop-autonomous-guard.py` 在活躍計畫期攔截 `"I'll proceed"` 等空談結束語 | 無 `Stop` hook；`autonomous` 模式下模型若自行總結停下需人催促（與 **G2** 收尾檢查互補） | **他勝** |
| **SDLC 與 Worktree 閉環** | 皆無強制 git worktree 隔離與 STAGE 4→5→6 Issue/PR Review 自動化閉環 | 完整 STAGE 0·grill → 6 閉環 + `wf-guard-delegate-cwd.sh` + `wf-guard-stage-check.sh` | **我們完勝** |

### 3. 他的關鍵設計（我們沒有或可深化的）

#### 3.1 `Rylaa` 40 行回報上限 + 原證落盤（`Rylaa/fable5.2-opus5.5-orchestrator` · `skills/playbook/SKILL.md`）
`Rylaa` 規定所有子代理人：凡超過 10 行的測試輸出、diff 或長日誌，一律寫入工作區暫存路徑（如 `./.workflow/scratch/`），回傳給主指揮的最終訊息**嚴格不得超過 40 行**，只含狀態結論、關鍵指標與原證檔案路徑。
- **對位本專案**：我們的 `token-budget-gate.md`（41 行〔`2026-11-18` 當時；`2026-12-20` 現為 `46` 行〕）是在累積到 `60k/100k/150k`（現已改為 `<40% / 40–60% / >60%` 視窗占比）後進行降載或 WIP commit，屬於「事後煞車」；`Rylaa` 的規則則是從每個 subagent 回報源頭節流（與 **§3 提案 3 `wf-truncate.sh`** 專注截斷 shell stdout 互補），能讓 Opus 主指揮多撐數輪才觸及 `100k` 降載線（現 `40–60%` 巡航區）。

#### 3.2 `100yenadmin` 200 行預消化規則與 5 分鐘 Prompt Cache 密集回合（`100yenadmin/fable-token-saving-skills-orchestrator` · `docs/dense-turns.md`, `docs/keepalive-economics.md`, `skills/fable-orchestrator-router/SKILL.md`）
1. **200 行預消化規則**：高階架構模型不直接讀取超過 ~200 行的 raw diff、測試 log 或龐大檔案，必先由探索/驗證子任務預先摘要或精準 `StartLine..EndLine` 切片讀取。
2. **密集回合（Dense Turns）**：基於 Anthropic **5 分鐘 prompt cache TTL**（cache 寫入 `1.25×`、快取命中讀取 `0.1×`），建議把同一階段的獨立唯讀讀取與批次派發壓縮在同一活躍窗內連續發起，避免對話斷斷續續反覆付出 `1.25×` 冷寫代價（注意：只採納其**批次排程紀律**，不採納其背景空轉 tick）。

#### 3.3 `BuildContext` `block-named-cli-lane.py` 與 `run-grok-headless.sh` 的兩條平台級經驗律
1. **`Agent(name=...)` 剝奪工具白名單地雷**（`hooks/block-named-cli-lane.py`）：實證在 Claude Code 中對 `Agent` 傳入 `name` 參數會將其視為 in-process teammate，可能繞過或覆寫 agent 定義檔內的工具限制，導致原本應唯讀的角色意外獲得 `Write`/`Edit` 權限！在本專案 **D3** 與 `verifier.md`/`reviewer.md`/`plan-verifier.md` 都仰賴「唯讀不可改代碼」不變式的情況下，明文禁止對非隊伍型唯讀 subagent 誤傳 `name`（或於 **F1** Hook 順帶校驗）極具價值。
2. **Exit-First `^STATUS:` 解析與外補超時狀態**（`scripts/run-grok-headless.sh`）：若串流中模型引述說明文字或討論失敗案例（例如輸出 `"avoid STATUS: failed"`），中途字串比對會誤殺進程。正確作法是只檢查靜默 stall watchdog，直到進程真正結束後才解析最後一行 `^STATUS:`（並正規化別名），若缺有效 STATUS 才由外殼主動補印 `STATUS: timeout` / `incomplete`。

#### 3.4 `100yenadmin` 活躍計畫「反半途空談停頓」Stop 守衛（`hooks/stop-autonomous-guard.py`）
不同於 **G2**（`gstack` 在流程結束時檢查交付物與收尾清理是否完整），`stop-autonomous-guard.py` 專抓「**流程進行到一半，模型自顧自總結停下來**」：當偵測到存在 6 小時內活躍計畫、且模型最後一則訊息包含 `"I'll proceed"` / `"milestone summary"` / `"wrapping up"` 等空談停頓語句（同時排除真正向人類提問、明確回報阻塞、或已宣告等待背景 wake 者），即透過 fail-open `Stop` hook 單次攔截推回繼續執行。這對本專案 `pause_level=autonomous` 或長任務 `batch` 模式尤為有用。

#### 3.5 `codejunkie99` 無狀態無工具裁判封包與呼叫上限（`skill/fable/scripts/ask_fable.sh`）
當需要請求外部模型進行高層次架構裁決或盲點複核時，`ask_fable.sh` 組裝精簡 compact packet 並以 `--tools "" --no-session-persistence` 徹底切斷工具副作用與跨次會話污染，且硬性限制**單次任務最多呼叫 3 次**，防止主指揮與外部顧問陷入無止盡來回確認。

#### 3.6 與既有待辦與前兩節交疊之機制對照（不重複開號）
- **`Rylaa` `inject_instructions.py` 依 `--agent-id` 跳過主席指令注入 + `resume` 增量注入**：已直接併入 **F2**（`SessionStart` hook 必須跳過 subagent 子進程），不另開重複項目；
- **`codejunkie99` 無工具外部諮詢（H5）與 `ccg-workflow` Unified Diff 原型模式（F4）之分工**：兩者皆寫入 `mcp-delegation-discipline.md` 且皆不取代 STAGE 2 主力寫檔委派（`§W2:2045`），但職責正交——**F4** 規範「請求程式碼原型建議時之 Unified Diff 輸出格式 + 主端依 `flutter-styles.md` 重寫與副作用檢查」，**H5** 規範「架構裁決／除錯盲點諮詢時之無狀態最小封包與單任務最多 3 次呼叫上限」；
- **`BuildContext` `docs/LEDGER.md` 與 `NO_DIFF` 閘門**：分別對應本專案既有的 `wf-state` 進度追蹤與 **D3** `verifier`；
- **`Rylaa` `solo_guard.py` 與 `BuildContext` `block-architect-product-write.py`**：與本專案已落地之 **D2 `Dispatch Brake`** 衝突，移列刻意不學。

### 4. 我們的關鍵優勢（他沒有的）

1. **有狀態機、有實證閘門的 `Dispatch Brake`（D2）vs 教條式「主席禁寫代碼」**：`BuildContext` 一刀切禁止架構師寫任何產品碼，連改 1 行 typo 都要啟動外部進程；我們的 `SKILL.md` 與 `delegation-and-parallel.md` 以 ≤20 行單檔為界精準切換原地修改與 subagent 派發，兼顧延遲與隔離。
2. **實體 Git Worktree + `wf-guard-delegate-cwd.sh` 雙端 Git 差集監控**：4 個 `*/fable-orchestrator` 倉庫皆未針對「多工並行編輯同一 repo」建立 Git Worktree 隔離與差集越界偵測。
3. **單一內聚工作流與全生命週期閉環**：涵蓋 `gen-grill`（C4/C11）→ `plan-verifier`（D1）→ STAGE 2/3 三態契約（D3）→ STAGE 4–6 `@me`/Project/PR Review/Cleanup/Retro（C5），而非各自為政的省錢補丁腳本集合。

### 5. 建議借鏡（按投報比排序，H1–H5）

| 順位 | 借鏡項 | 做法 | effort | 狀態 |
|:---:|:---|:---|:---:|:---|
| 1 | **H1** Subagent 回報「40 行上限 + 暫存原證落盤」契約 | 在 STAGE 0a `Explore`（`workflow-parallel.md`）與 `implementer`/`verifier`/`reviewer` agent 定義及 `delegation-and-parallel.md` 明定：超過 10 行的長測試 stdout/diff 原證寫入暫存路徑（保留 **§8.2 A2** `verifier.md` 必填之 `flutter analyze` 終端原文引述於 40 行額度內），回傳主指揮的訊息嚴格壓在 **≤ 40 行**（含結論、測試數、analyze 原文與原證路徑），從源頭延緩觸及 `token-budget-gate.md` 100k/150k 紅線（`2026-12-20` 現為 `40–60% / >60%` 紅線；與 **§3 提案 3** 腳本截斷互補） | 極低 | ⬜ 提案 |
| 2 | **H3** 「Exit-First `^STATUS:` 解析原則」+ 禁止對唯讀 Agent 誤傳 `name` | (1) 在 `delegation-and-parallel.md` 明文警告 Claude Code `Agent(name=...)` 轉 teammate 可能覆寫工具白名單，禁止對唯讀 `verifier`/`reviewer`/`plan-verifier` 傳入 `name`（可在 **F1** Hook 一併防呆）；(2) 明定任何外部腳本/無頭工具狀態解析一律採進程退出後尾行或首行頂格（Exit-First），嚴禁串流中途關鍵字誤殺 | 極低 | ⬜ 提案 |
| 3 | **H2** 主指揮「200 行預消化規則」與「5 分鐘 Cache 密集回合」指引 | 在 `SKILL.md` / `token-budget-gate.md` 補充兩條低成本紀律：(1) 主指揮不直接全檔讀取 >200 行 raw log/diff，改用 STAGE 0a `Explore` 子代理摘要或 `StartLine..EndLine` 分段切片；(2) 同階段獨立唯讀探索與同批派發盡量在同一回合集中送出，吃滿 5 分鐘 Prompt Cache `0.1×` 讀取紅利 | 極低 | ⬜ 提案 |
| 4 | **H5** 跨模型顧問「無工具最小封包 + 3 次呼叫上限」紀律 | 在 `mcp-delegation-discipline.md` 補入（與 **F4** Prototype Unified Diff 模式分工互補）：呼叫外部模型（`ask-gemini`）做架構裁決或除錯盲點諮詢時，組裝無狀態自包含精簡封包、明禁其修改工作樹，並設單一任務最多 3 次諮詢上限（超出即收斂或轉人決策），避免無限來回消耗額度 | 極低 | ⬜ 提案 |
| 5 | **H4** `autonomous` 模式下活躍計畫「反半途空談停頓」Stop 守衛 | 借鏡 `stop-autonomous-guard.py` 設計（可與 **G2** `Stop` hook 合併實作或作為旗標模式）：當 `pause_level=autonomous` 且 `wf-state` 仍處於執行期（非合法暫停點、未達 `done`）時，若最後訊息僅寫「接下來將進行…」卻未提問、無阻塞且無背景任務，單次阻擋提醒繼續推進 | 低 | ⬜ 提案 |

### 6. 刻意不學（保持 Good Taste 的底線）

| 上游有、我們不採用 | 理由 |
|:---|:---|
| **`100yenadmin` `keepalive_tick.sh` + `stop-keepalive-guard.py` 空轉保活 5 分鐘 Cache** | 為維持快取熱度而定時跑背景 tick 與阻塞 Stop 的 sentinel，本質上接近 **§5.6 已明確否決的 Heartbeat Cron 自我續命**，增加 hook 狀態鎖死風險與無謂 complexity。 |
| **`BuildContext` 無條件禁止主指揮 Write/Edit 產品碼（及 `Rylaa` `solo_guard.py`）** | 直接摧毀本專案已驗證高價值的 **D2 `Dispatch Brake`**（≤20 行單檔原地修改免去數十秒 subagent 冷啟動）與 `quick` 模式。 |
| **強制將所有大任務拆進 tmux split panes 與 `SessionEnd` 掃殺 pane（`Rylaa`）** | 本專案跨 macOS / Antigravity / Claude Code 環境運作，依賴原生 `Agent` subagent 與 Git Worktree 目錄隔離，不應綁死終端機排版工具 `tmux`。 |
| **為省額度將大量實作硬路由至未驗證穩定性的便宜外部模型（如 DeepSeek V4 / Grok 4.5）** | `flutter_inspector` 是重型別安全與生命週期的單一 Dart package，核心品質仰賴 `flutter-styles.md` 與精準資料結構；外部模型維持輔助探索/跨分佈對抗（`gemini-mcp-tool`），不盲目取代主力實作與驗收閉環。 |

> **📌 H1–H5 共 5 項為 2026-11-18 新增待辦提案（均已避開與 `D2`、`D3`、`§3 提案 3`、`§5.6`、`F1/F2`、`G2` 之重複）；同時完整記錄了 `Fable-Orchestrator` 裸名稱 GitHub 404 查證依據與 4 個公開 `*/fable-orchestrator` 倉庫實測邊界。依 C14 紀律，任一項落地後應即時回寫本表。**
>
> **📌 2026-12-20 上游追蹤與本機實況校正（R1 + R2 · `Fable-Orchestrator` 與公開生態系，全數 7 個對象實查）**：
> 1. **`Fable-Orchestrator`（裸名稱：`users/Fable-Orchestrator`、`Fable-Orchestrator/Fable-Orchestrator`）**：**HTTP 404 / GraphQL `Could not resolve`**（與 `2026-11-18` 一致，維持不可存取，不對未知私有目標作臆測）。
> 2. **`codejunkie99/fable-orchestrator`**（<https://github.com/codejunkie99/fable-orchestrator>）：HTTP 200 Active（`archived: false`），**615★**，無 Release/Tag，`HEAD` `e6345e56d3a6fc7456cda0dd352a6f6c993b1125` / `e6345e56`（`2026-09-04T19:49:42Z`），程式碼無異動。
> 3. **`100yenadmin/fable-token-saving-skills-orchestrator`**（<https://github.com/100yenadmin/fable-token-saving-skills-orchestrator>）：HTTP 200 **`archived: true`**（**重大變化：已正式封存**），**94★**，無 Release/Tag，`HEAD` `cf1d9a31b1ef1d123d64e9ed825fbab0322c17b0` / `cf1d9a31`（`2026-07-04T13:52:56Z`；封存前 `2026-11-14` 曾推未合併分支 `security/t_f3c25e59-action-pins` `f85879c0`）。
> 4. **`Rylaa/fable5.2-opus5.5-orchestrator`**（<https://github.com/Rylaa/fable5.2-opus5.5-orchestrator>）：HTTP 200 Active（`archived: false`），**87★**，無 Release、Tag `v0.17.2`（`92e4f42e`），`HEAD` `f061e453c1bf378cde4a9b67aa216ecc30c74dd1` / `f061e453`（`2026-11-11T10:08:01Z`），程式碼無異動。
> 5. **`BuildContext/fable-orchestrator`**（<https://github.com/BuildContext/fable-orchestrator>）：HTTP 200 Active（`archived: false`），**4★**，無 Release/Tag，`HEAD` `ff39e8cb756ce681f4bf3ae5a538b67743717b8b` / `ff39e8cb`（`2026-07-20T07:44:47Z`），無異動。
> 6. **`DannyMac180/fable-advisor`**（<https://github.com/DannyMac180/fable-advisor>）：HTTP 200 Active（`archived: false`），**1,161★**，`v5.0.0`（`2026-09-02T17:49:30Z`），`HEAD` `200c2a39b1989d820d7f83a20c853f09df15a6be` / `200c2a39`（`2026-12-05T13:12:36Z`），僅 README 贊助更新（實質測量停在 `2026-11-15` `0adef0c7`）。
> 7. **`Atman36/fable-orchestrator`**（生態掃描補充，<https://github.com/Atman36/fable-orchestrator>）：HTTP 200 Active（`archived: false`），**3★**，`v2.61.0`，`main` `afe7d4e203a084f8f986a80cf595ff29c1283bf5` / `afe7d4e2`（`2026-11-03`）、分支 `docs/deferred-gate` `7b8d899a8e49ed33fd7882cf92aff810ed384f0f`（`2026-12-19T17:00:31Z`），為生態掃描 Top-4 外唯一近期仍有推支者；整體熱潮明顯降溫，`H1–H5` 設計模式已收斂。
> - **本機 R2 實況（`HEAD=cc5e7e0`）**：`token-budget-gate.md` 已演進為 **46 行**（`<40% / 40–60% / >60%` 區間制，PR #270）；`H1–H5` 全數維持 **`⬜ 提案`**。

---

## 📊 全案狀態與可開發項目總表（2026-12-20 核對基準）

> **權威索引**：本總表彙整 `2026-12-20` R1 上游查證（22 個外部追蹤對象）與 R2 本機對位（`HEAD=cc5e7e0`，63 skills、15 對 agents〔8 active + 7 孤兒 0 引用〕、`SKILL.md` 301L / 16,951 chars / 28,927B + 8 `references/` 925L、`wf-state.sh` 578L〔15 子命令 / 14 `case` 分支 / 18 欄 schema / 18 條轉移 / `REWORK_CAP=2`〕、7 支 hooks + 10 支測試 10/10 PASS、`CLAUDE.md:46` 981 tests）。全文件所有項目之最新權威狀態均以本表為準，並與各節內文與小表 100% 同步。

### 子表 A：已完成／需求已覆蓋項目

| 章節 / 編號 | 項目名稱 | 狀態 | 完成日期與 PR / Issue / Commit | 本地實證檔案路徑 |
|:---|:---|:---|:---|:---|
| 開頭 `BUG-1`（§3.5 `R7` / §3(B) 順位 `0`） | `wf-guard-stage-check.sh` `sys.exit(1)` 改 `sys.exit(2)` | ✅ 已完成 | `2026-08-17` | `.claude/hooks/wf-guard-stage-check.sh:112,128` |
| Part 1 `Bug 1.1` | `shift 2` crash under `set -e` | ✅ 已完成 | `2026-07-21` | `.claude/skills/gen-dev-workflow/scripts/wf-state.sh` |
| Part 1 `Bug 1.2` | `set` 無 `=` 致 JSON 損毀 | ✅ 已完成 | `2026-07-21` | `.claude/skills/gen-dev-workflow/scripts/wf-state.sh` |
| Part 1 `Bug 1.3` | `jq_val` 負數被錯轉字串 | ✅ 已完成 | `2026-07-21` | `.claude/skills/gen-dev-workflow/scripts/wf-state.sh` |
| Part 1 `Bug 1.4` | 原子寫入失敗殘留暫存檔 | ✅ 已完成 | `2026-07-21` | `.claude/skills/gen-dev-workflow/scripts/wf-state.sh` |
| Part 1 `Bug 1.5` | `advance` 校驗移除多餘 `local` 宣告 | ✅ 已完成 | `2026-07-21` | `.claude/skills/gen-dev-workflow/scripts/wf-state.sh` |
| Part 1 `Bug 1.6` | Quick→Sequence / Promote 狀態推進 | ✅ 已完成 | `2026-09-28`（Issue #177 / PR #178，見 §8.2 `B1`） | `.claude/skills/gen-dev-workflow/scripts/wf-state.sh`、`references/state-machine.md` |
| Part 1 `Gap 2.1` | Cross-Worktree State Blindness | ✅ 已完成 | `2026-07-21` | `.claude/skills/gen-dev-workflow/SKILL.md` |
| Part 1 `Gap 2.2` | Quick→Sequence 隔離逃逸（後於 §W1 改為收工重來） | ✅ 已完成 | `2026-07-21`（`2026-08-26` `2929e2b` 演進為收工重來） | `.claude/skills/gen-dev-workflow/references/execution-modes.md` |
| Part 1 `Gap 2.3` | 缺任務完成校驗（`completed_tasks`） | ✅ 已完成 | `2026-07-21` | `.claude/skills/gen-dev-workflow/scripts/wf-state.sh` |
| Part 1 `Gap 2.4` | STAGE 5 缺 `reviewer→responder` 退回 | ✅ 已完成 | `2026-07-21` | `.claude/skills/gen-dev-workflow/scripts/wf-state.sh` |
| Part 1 `Gap 2.5` | 廢棄 `.pending-*.json` `prune` GC | ✅ 已完成 | `2026-07-21` | `.claude/skills/gen-dev-workflow/scripts/wf-state.sh` |
| Part 1 `Gap 2.6` | 獨立入口（STAGE 5/6）狀態防護 + `done→5`/`6` 重入 | ✅ 已完成 | `2026-08-14`；`2026-08-17` `BUG-1`；`2026-11-09` PR #246 | `.claude/hooks/wf-guard-stage-check.sh:112,128`、`wf-state.sh`、`test_wf_state_done_reentry.sh` |
| Part 1 `§7` | Worktree 啟動搬移規劃文件（`commit` 後比對 blob hash 刪原檔） | ✅ 已完成 | `2026-08-06`（後續演進為 hash 比對刪除） | `.claude/skills/gen-dev-workflow/references/branch-worktree-rules.md:30-60` |
| Part 2 `§3 提案 1` | `pause_level` 暫停粒度控制 | ✅ 已完成 | `2026-08-06`（`9bce068`） | `.claude/skills/gen-dev-workflow/scripts/wf-state.sh`、`SKILL.md` |
| Part 2 `批次佇列` | `batch-init`/`get`/`next`/`done`/`fail`/`abort` | ✅ 已完成 | `2026-08-06`（`9bce068`） | `.claude/skills/gen-dev-workflow/scripts/wf-state.sh`、`references/execution-modes.md` |
| Part 2 `§5.1` | STAGE 0a 平行化勘查 | ✅ 已完成 | `2026-08-06` 實查確認 | `.claude/skills/gen-dev-workflow/SKILL.md`、`references/workflow-parallel.md` |
| Part 2 `§5.2` | STAGE 2 Fresh Subagent Per Task（`Workflow pipeline()` + `isolation: 'worktree'`） | ✅ 已完成 | `2026-08-06` 實查確認 | `.claude/skills/gen-dev-workflow/SKILL.md`、`references/workflow-parallel.md`、`references/delegation-and-parallel.md` |
| Part 2 `§5.3` | STAGE 3 對抗式 Challenger 驗證（多 lens 平行對抗 + `verifier`/`reviewer` 收斂） | ✅ 已完成 | `2026-08-06` 實查確認 | `.claude/skills/gen-dev-workflow/SKILL.md`、`references/workflow-parallel.md`、`.claude/agents/verifier.md`、`.claude/agents/reviewer.md` |
| Part 2 `§5.4` | 動態 Model 分級（4 級推論等級表；B5 後由 agent frontmatter 承載 `effort`） | ✅ 已完成 | `2026-08-06` 實查確認（`2026-10-01` B5 演進） | `.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md`、`.claude/agents/*.md` |
| Part 2 `§5.5` | Handoff 交接機制（改由 state 檔 + WIP commit 覆蓋） | ✅ 需求已覆蓋 | `2026-08-06` 實查確認（不採 `HANDOFF.md`） | `.claude/skills/gen-dev-workflow/scripts/wf-state.sh`、`references/token-budget-gate.md` |
| Part 3 `§3(B) 順位 4` | `context` 主動巡航（ACE-FCA `<40% / 40–60% / >60%`） | ✅ 已完成 | `2026-12-13`（Issue #269 / PR #270） | `.claude/skills/gen-dev-workflow/references/token-budget-gate.md`（46L）及 5 份 workflow 檔 |
| Part 3 `§3(B) 順位 5` | Hook fail-closed（否決 `SubagentStart`，加 `"onFailure": "block"`） | ✅ 已完成 | `2026-10-23`（Issue #220） | `.claude/settings.json`、`.claude/hooks/tests/` |
| Part 3 `§3(B) 順位 6` | Guide→Sensor 委派 cwd 雙端防線 | ✅ 已完成 | `2026-08-19` / `2026-08-21`（`a557dfc` / Issue #134 / PR #135） | `.claude/hooks/wf-guard-delegate-cwd.sh`、`tests/test_delegate_cwd_logic.py` |
| Part 3 `§3.6 R8` | 退回邊帶 `--reason`、三值裁決 `PASS/CONCERNS/FAIL` 與 `plan_sha256` 閘門 | ✅ 已完成 | `2026-11-22`（Issue #255 / PR #256）；`2026-12-12`（Issue #271 / PR #272） | `wf-state.sh`、`test_wf_state_rework_verdict.sh`、`test_wf_state_rework_plan_gate.sh` |
| Part 3 `§3.6 R9` | 委派 `dev-log.jsonl` append-only 側錄與 canary 對照 | ✅ 已完成 | `2026-12-06`（Issue #257 / PR #258；`workflow-parallel.md` 隔離 worktree 未接線） | `.claude/hooks/wf-dev-log.sh`、`.claude/settings.json`、`test_wf_dev_log.sh` |
| Part 3 `§3.6 R12(a)` | 迴圈偵測修復次數上限（`REWORK_CAP=2`，未做 `issues_hash`） | ✅ 已完成 | `2026-11-22`（Issue #255 / PR #256） | `.claude/skills/gen-dev-workflow/scripts/wf-state.sh:13`、`test_wf_state_rework_verdict.sh` |
| Part 4 `§W1` | 移除 `wf-state.sh upgrade`，改「超出範圍時收工重來」 | ✅ 已完成 | `2026-08-26`（`2929e2b`） | `wf-state.sh`、`references/execution-modes.md`、`command-cheatsheet.md` |
| Part 4 `§W3` | 修正 `delegation-and-parallel.md:4` 交叉指涉斷裂 | ✅ 已完成 | `2026-09-13`（PR #165 / `cde203e`） | `.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md` |
| Part 4 `§W4` | quick 模式 reviewer 派發 effort 校正（B5 後統一由 frontmatter 承載） | ✅ 已完成 | `2026-09-13`（PR #165）；B5 `2026-10-01`（PR #185 / #189） | `.claude/agents/*.md`、`references/execution-modes.md:25` |
| Part 4 `§W5` | `xhigh` 組合約束與 retry ladder 錯誤分類 | ✅ 已完成 | `2026-09-13`（PR #165）；`2026-10-03` & `2026-12-20` R1 複查 | `references/delegation-and-parallel.md`、`docs/architecture/orchestration-model-effort-analysis.md` |
| Part 5 `§5 A3` | `interview-me` 一問一答需求探索 | ✅ 需求已覆蓋 | `2026-09-18`（PR #167，由 `C4` `gen-grill` 覆蓋） | `.claude/skills/gen-grill/SKILL.md` |
| Part 5 `§8.2 B6` | release 版號同步與版本測試（第 5 處漏測列於子表 C `Drift-4`） | ✅ 已完成 | `2026-09-24`（PR #173） | `.claude/skills/gen-update-publish-info/SKILL.md`、`test/version_test.dart` |
| Part 5 `§8.2 B1` | `promote` 寫入 `.stage = "1"` 消除假報 `--confirmed` | ✅ 已完成 | `2026-09-28`（Issue #177 / PR #178） | `wf-state.sh`、`references/state-machine.md` |
| Part 5 `§8.2 B3` | 專案層 `.claude/settings.json` 掛載守衛並進版控 | ✅ 已完成 | `2026-10-15`（Issue #202 / PR #203） | `.claude/settings.json`、`tests/test_project_settings_hooks.sh` |
| Part 5 `§8.2 B2` | 活化 STAGE 3 `total_tasks` 完成度閘門 | ✅ 已完成 | `2026-10-01`（Issue #183）；`2026-11-09` PR #246 修測試隔離 | `wf-state.sh`、`SKILL.md`、`test_wf_state_total_tasks.sh` |
| Part 5 `§8.2 B5` | 恢復 8 個 active `.claude/agents/*.md` `effort:` frontmatter | ✅ 已完成 | `2026-10-01`（Issue #185 / PR #189） | `.claude/agents/*.md`、`references/delegation-and-parallel.md` |
| Part 5 `§8.2 A2` | verifier 證據形狀契約（基準數字 `606→981` 漂移列於子表 C `Drift-1`） | ✅ 已完成 | `2026-09-27`（Issue #179） | `.claude/agents/verifier.md`、`.agents/agents/verifier.yaml`、`.claude/agents/implementer.md` |
| Part 5 `§8.2 A3` | STAGE 3 特徵驅動 review lens 與主審兜底 | ✅ 已完成 | `2026-09-26`（Issue #175） | `references/workflow-parallel.md:54-93`、`.claude/agents/reviewer.md:16,36` |
| Part 6 `C4` | `gen-grill` STAGE 0 前置五項收斂關卡 | ✅ 已完成 | `2026-09-18`（PR #167） | `.claude/skills/gen-grill/SKILL.md`、`docs/features/2026-09-18-grilling-gate.md` |
| Part 6 `C5` | `retro` 環境回顧 + mechanical/judgement 二分 | ✅ 已完成 | `2026-10-23`（Issue #222 / PR #223） | `.claude/skills/retro/SKILL.md`、`.claude/hooks/tests/test_retro_skill.sh` |
| Part 6 `C8` | 版號一致性自動檢查（與 `§8.2 B6` 同源） | ✅ 已完成 | `2026-09-24`（PR #173） | `.claude/skills/gen-update-publish-info/SKILL.md`、`test/version_test.dart` |
| Part 6 `C11` | `grilling` 預設同意問法（Yes-default framing） | ✅ 已完成 | `2026-11-03`（Issue #240） | `.claude/skills/gen-grill/SKILL.md` |
| Part 7 `D1` | STAGE 0b `plan-verifier` 機器對抗初審 | ✅ 已完成 | `2026-09-27`（Issue #181） | `.claude/agents/plan-verifier.md`、`.agents/agents/plan-verifier.yaml` |
| Part 7 `D2` | STAGE 2 `Dispatch Brake`（≤20 行單檔原地修改） | ✅ 已完成 | `2026-10-01`（Issue #187） | `.claude/skills/gen-dev-workflow/SKILL.md`、`references/delegation-and-parallel.md` |
| Part 7 `D3` | Verifier 驗收階層契約（`PASS / FAIL: CODE / FAIL: INFRA`） | ✅ 已完成 | `2026-10-23`（Issue #218） | `.claude/agents/verifier.md`、`.agents/agents/verifier.yaml` |
| Part 8 `E2` | `/blast-radius` 單一安全事實 + 5 級實證階梯（程式強制依 spec 排除） | ✅ 已完成 | `2026-12-26`（Issue #280 / PR #281） | `.claude/agents/reviewer.md`「安全事實」、`.agents/agents/reviewer.yaml`、`references/workflow-parallel.md` |
| Part 8 `E5` | `attack-the-premise`「兩敗質疑前提」（程式強制依 spec 排除） | ✅ 已完成 | `2026-12-26`（Issue #276 / PR #277） | `references/delegation-and-parallel.md`「前提檢查」、`SKILL.md`、`.claude/agents/implementer.md`、`.agents/agents/implementer.yaml` |
| Part 10 `G1` | `PreToolUse(Edit\|Write\|Bash)` Worktree 凍結與危險指令護欄（`$IFS`/base64 依 spec 排除） | ✅ 已完成 | `2026-11-21`（Issue #259 / PR #260） | `.claude/hooks/wf-guard-worktree-freeze.py`、`.claude/hooks/guard-dangerous-bash.py`、`test_worktree_freeze.sh`、`test_dangerous_bash.sh` |
| Part 10 `G4` | `MISSING COVERAGE` 誠實退化契約（同家族隔離／雙層 timeout 依 spec 排除） | ✅ 已完成 | `2026-11-21`（Issue #259 / PR #260） | `references/mcp-delegation-discipline.md`、`references/delegation-and-parallel.md` |

### 子表 B：已否決／不排程／降級待命／設計守則保留項目

| 章節 / 編號 | 項目名稱 | 狀態 | 決議／保留日期與理由 | 本地實證／佐證位置 |
|:---|:---|:---|:---|:---|
| Part 2 `§3 提案 4` | `wf-exec.sh`（headless CLI wrapper） | ❌ 不採用 | `2026-08-10` 定案：傳輸層已改走 `gemini-mcp-tool` MCP，無 bash `$?` 對應物，改由驗收紀律覆蓋 | `.claude/agents/implementer.md`、`SKILL.md` |
| Part 5 `§5 C2` | `npx skills add` 跨平台安裝機制 | ❌ 不採用／暫無需求 | `2026-09-17` 定案（`2026-12-20` 維持）：單人單 repo，無 plugin/npm 分發需求 | `docs/brainstorm/2026-12-20-workflow-brainstorm.md`（§5.7 C2） |
| Part 5 `§8.2 B4` | `review` checklist 改寫 | ❌ 不採用 | `2026-09-17` 使用者實查判定不需處理 | `docs/brainstorm/2026-12-20-workflow-brainstorm.md`（§8.3） |
| Part 6 `C6` | coding standard 移交 reviewer 承載 | ❌ 不排程 | `2026-09-25`（PR #174 實測後關閉）：LLM 無持久記憶，implementer 不載入 `flutter-styles.md` 反而造成更多退回重做 token 浪費 | PR #174（已關閉） |
| Part 4 `§W2` | 委派非 git 位置之 fs-level 觀察（`fswatch`/`eBPF`/`sandbox-exec`） | ⏸ 降級待命 | `2026-08-30`（Issue #152）：`ask-gemini` 使用量趨近於零、`cwd-violations.log` 零命中，複雜度與嚴重度不匹配；滿足重啟條件再重評 | `.claude/hooks/wf-guard-delegate-cwd.sh` |
| Part 3 `§2.7 S5` | TDD 反藉口表（Rationalization Table）內聯論證 | 🔵 設計守則／佐證保留 | 執行 `C7` 精簡 `SKILL.md` 負向規則時之不可刪除底線（可砍散文贅字，不可刪抗壓反駁理由） | `.claude/skills/test-driven-development/SKILL.md:212-227` |

### 子表 C：活體缺陷與本地漂移待修清單（P1/P2 優先）

| 編號 | 類型／關聯項 | 優先級 | 實查缺陷／漂移事實與精確路徑（`HEAD=cc5e7e0`） | 建議處置 |
|:---|:---|:---:|:---|:---|
| **`S1`** | 活體隱患（`§2.7 S1`） | 🔴 P1 | 3 份 `SKILL.md` 超出 20,000 bytes compaction 截斷防線：`.claude/skills/subagent-driven-development/SKILL.md`（`32,339 B / 32,120 chars / 568L`）、`.claude/skills/writing-skills/SKILL.md`（`26,360 B / 26,260 chars / 679L`）、`.claude/skills/gen-dev-workflow/SKILL.md`（`28,927 B / 16,951 chars / 301L`）；另有 3 檔逼近 20KB：`gen-update-publish-info/SKILL.md`（`19,873 B`）、`dart-migrate-to-checks-package/SKILL.md`（`19,324 B`）、`dart-setup-ffi-assets/SKILL.md`（`18,899 B`） | 同步 `superpowers v7.1.0` 瘦身下放 `references/`，並納入 `§8.2 A1` 硬檢查 |
| **`S2`** | 活體 Bug（`§2.7 S2`） | 🔴 P1 | `.claude/skills/requesting-code-review/SKILL.md:55` 仍含未跳脫 `$1`：`BASE_SHA=$(git log --oneline \| grep "Task 1" \| head -1 \| awk '{print $1}')`，帶參數呼叫時必壞 | 立即改為 `cut -d' ' -f1`，並由 `§8.2 A1` 掃描禁用未防護 `$1` |
| **`Drift-1`** | 測試基線漂移（關聯 `§8.2 A2` / `G5`） | 🔴 P1 | `.claude/agents/verifier.md:67,89`、`.agents/agents/verifier.yaml:66,88`、`.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md:76` 仍寫 `606 tests`，與 `CLAUDE.md:46` 及 `verifier.md:54` / `verifier.yaml:53` 的 `981 tests` 矛盾 | 統一更新為 `981 tests`（或改引用 `CLAUDE.md` 單一來源）並納入 `G5` 等價測試鎖死 |
| **`Drift-2`** | 跨宿主防護落差（關聯 `G5`） | 🔴 P1 | `.claude/settings.json`（78L）共有 7 條 handler（5 支腳本），而 `.agents/hooks.json`（38L）僅有 `cbm-reindex-on-sync` 與 `wf-guard-stage-check` 2 條，**缺少 3 支護欄腳本共 4 條 handler**：`wf-guard-delegate-cwd.sh` pre/post（2 條）、`wf-guard-worktree-freeze.py`（1 條）、`guard-dangerous-bash.py`（1 條）（註：`wf-dev-log.sh` 2 條依 `delegation-and-parallel.md:61` 屬刻意僅掛 Claude Code） | 補齊 `.agents/hooks.json` 對應轉譯 matcher 與 handler，並納入 `G5` `test_project_settings_hooks.sh` 鎖死 |
| **`Drift-3`** | 架構文件內部漂移 | 🟡 P2 | `docs/architecture/2026-12-26-gen-dev-workflow-analysis.md`（行號依 `cc5e7e0`：`:33,65,84,104,130,149,170,191,210,304-319,452` 舊 `effort` 移除說法、`:259,475` 已移除之 `upgrade`、`:476,497` `settings.local.json` 舊位置、`:14,118` STAGE 1 文件留待 STAGE 2 commit）與 `docs/architecture/2026-12-12-wf-state-harness-guardrail.md`（`:18` 仍寫 `wf-state.sh` `439 行, daadf03`、`:27` §1.1 仍列已移除的 `upgrade`） | 後續透過 `/gen-sync-docs-by-branchs` 獨立修訂架構文件 |
| **`Drift-4`** | 版本測試覆蓋缺口（關聯 `§8.2 B6` / `§5 B1`） | 🟡 P2 | `gen-update-publish-info/SKILL.md`（273L）已於 `2026-12-17~20` 擴充為 5 處版號同步（含 `README.zh-TW.md`）與官網同步，但 `test/version_test.dart`（96L）仍只測 4 處、漏測 `README.zh-TW.md` | 於 `test/version_test.dart` 補齊 `README.zh-TW.md` 第 5 處斷言 |

### 子表 D：剩餘可開發與待推進項目清單（依部分完成與 Effort 分層）

> 註：Part 3 `§3.6 R13`（9 項純名稱歸納，無 URL）維持靜態佐證清單，不列為待開發項目；§5.8.3 / §6.6 / §7.6 / §8.6 / §9.6 / §10.6 / §11.6 明確排除之「刻意不學」項亦不列於此。

#### D-1. 部分完成／待補強項目（`🟡`，6 項）

| 編號 | 項目名稱 | Effort | 現行狀態與剩餘差距 |
|:---|:---|:---:|:---|
| `§3(B) 順位 1`（`R2`） | 驗收 fresh session 衛生 | 極低 | 🟡 部分隱含／未明文規範：STAGE 2/3 已派發新 subagent，但 `delegation-and-parallel.md` 尚未明文規定「修正後重新驗收必另起新 session 且不帶 build 歷史」 |
| `§3(B) 順位 7`（`anti-slop`） | 主動 anti-slop session（Hashimoto） | 低 | 🟡 僅被動過度工程檢查（`reviewer.md`），無 `pause_level=strict` 下之主動清理可選步驟 |
| `§5 A2` | `/build auto` 自動執行模式 | 中 | 🟡 大致覆蓋：`pause_level=balanced` 與口語觸發已覆蓋大部分流程，僅「2、4 仍停」與 `0.6.16 #383` `Source spec:` 防計畫錯配待評估 |
| `§5 B1` | Release/Ship 完整流程 | 中 | 🟡 大致覆蓋：`gen-update-publish-info`（273L）已涵蓋 5 處版號同步 + 官網同步 + tag push，仍缺從 conventional commits 自動生成 CHANGELOG 與 release notes（測試缺口見 `Drift-4`） |
| `§6 C14` | `ea`（原 `chief-of-staff`）歷史事實標記紀律 | 極低 | 🟡 部分口頭遵守、無規則強制（上游 `#1612` 已更名為 `skills/in-progress/ea/SKILL.md`） |
| `§8 E4` | 提問前經驗性分叉分類器 + 禁用 Subagent Resume | 極低 | 🟡 前半已落地（`2026-12-26`，Issue #278 / PR #279：`gen-grill/SKILL.md`、`planner.md`、`planner.yaml`）；仍缺「修復輪一律派全新 subagent」，`delegation-and-parallel.md` 尚無此規則，`subagent-driven-development` 第 1–3 輪仍 resume 原 implementer |

#### D-2. 極低／低 Effort 待開發項目（`⬜`，37 項）

| 編號 | 項目名稱 | Effort | 狀態 | 來源／核對摘要 |
|:---|:---|:---:|:---|:---|
| `§3(B) 順位 2`（`R1`） | 改寫機制 6 理由（「能力不足」→「同分佈熟悉度」） | 極低 | ⬜ 未實作 | `delegation-and-parallel.md` 尚未修正理由敘述 |
| `§3(B) 順位 3` | 審查槓桿階層（STAGE 0b 暫停點提示文字） | 極低 | ⬜ 未實作 | STAGE 0b 尚未明示應優先細審 research/plan |
| `§3.6 R11(c)` | `confirmed_by: human\|auto` 稽核欄位 | 極低 | ⬜ 未實作 | `wf-state.sh` schema 尚無 `confirmed_by`（建議與 `R11(a)`/`R11(b)` 併案） |
| `§3.6 R12(b)` | worktree port 配置（避開 `flutter run`/server 撞 port） | 低 | ⬜ 未實作 | 尚未於 `wf-state.sh` 配置 port range |
| `§2.7 S3` | `writing-plans` 決策導向精簡計畫 + `Review Focus`（`#2782` 純路徑化） | 低 | ⬜ 提案 | 尚未同步至 `.claude/skills/writing-plans/SKILL.md` 與 `planner.md` |
| `§5 A1` | Slash Command 簡化入口（`gen spec`/`plan`/`build`/`review`/`ship`） | 低 | ⬜ 提案 | 尚未建立；未來建立時須對齊 `#714` 加 `disable-model-invocation: true` |
| `§5 A4` | 共享 `references/` checklist 機制（對齊 `#670` `sync-shared-references.js` 模式） | 低 | ⬜ 提案 | 尚無跨 skill 共用 checklist 層 |
| `§5 B3` | Agent 角色簡化定義（15 對 agent 之文件對照映射） | 極低 | ⬜ 提案 | 尚未於 `gen-dev-workflow` 加設 Build/Review 抽象對照表 |
| `§8.2 A1` | skill/agent 結構與斷鏈 linter（含 `0.6.14–0.6.20` 與 `#1455` strict YAML） | 低 | ⬜ 提案 | 5 條硬不變式尚未實作；可同時鎖死 `S1`/`S2`/`C2` |
| `§8.2 A5` | `floor-guard` Diff 降標感測器（含 `#806` 只印 `file:line` 與 `#694`/`#872` 自證 fail） | 低 | ⬜ 提案 | 尚未實作 `// ignore:`/`skip:`/刪斷言之 diff 掃描 |
| `§6 C1` | `GLOSSARY.md` 領域詞彙表（`#1565` 刪 `GLOSSARY-FORMAT.md`，根目錄單檔即可） | 低 | ⬜ 提案 | 專案根目錄尚無 `GLOSSARY.md` |
| `§6 C2` | `gen-dev-workflow` 加 `disable-model-invocation: true` + 跨 skill 呼叫不變式 | 極低 | ⬜ 提案 | 8 行 `652 chars` description 仍常駐 context |
| `§6 C3` | `.out-of-scope/` 被拒絕決議知識庫（參考 11 份上游範例） | 低 | ⬜ 提案 | repo 尚無 `.out-of-scope/` |
| `§6 C12` | `diagnosing-bugs` 強制突變 diff 證明與 `<REDACTED>` 遮罩 | 極低 | ⬜ 提案 | 尚未建立 |
| `§6 C13` | `tdd` 測試接縫（Seam）雙向標註 + `#1580` Mock drift 反模式 | 極低 | ⬜ 提案 | 尚未嵌入 `test-driven-development/SKILL.md` |
| `§7 D4` | `PreToolUse(Agent)` 檢查 `model` 覆寫與 `effort` 下限（吸納 `#106` `line 38`） | 極低 | ⬜ 提案 | 可直接整合進 `.claude/hooks/wf-guard-stage-check.sh` |
| `§8 E1` | `/correct` 四層防禦升級階梯 + 規則↔強制器配對表 | 低 | ⬜ 提案 | 尚未擴充至 `retro` 與 `CLAUDE.md` |
| `§8 E3` | `/show-me-your-work` TSV 決策軌跡 + active workspace `agent-transcripts/` 稽核 | 低 | ⬜ 提案 | 尚未於 `autonomous` 模式導入 `decisions.tsv` |
| `§8 E6` | `worktree-audit.sh` 唯讀 5 桶安全盤點技巧 | 低 | ⬜ 提案 | 尚未升級 `worktree-close-cleanup` / `list-work-dir` |
| `§8 E7` | `bugbot-triage.md` 機器審查三態分流與誤報模式庫 | 低 | ⬜ 提案 | 尚未嵌入 `gen-pr-reply` |
| `§8 E8` | 歷史考古五級證據標記與反逢迎（精神併入 11 行 `why/SKILL.md`） | 極低 | ⬜ 提案 | 尚未嵌入 `explorer` 與 `context-collector` |
| `§8 E9` | `comment-sicko`「長篇辯解註解 = `MUST KILL` 重構訊號」 | 低 | ⬜ 提案 | 尚未嵌入 STAGE 3 code review |
| `§8 E10` | `/no-prose` 規則退場消融與 `worker.md` 極簡統一子進程契約（`2026-12-20` 新增） | 低 | ⬜ 提案 | 源自 `pstack` `#1422` & `#1249`，尚未建立 `worker.md` 與退場清點 |
| `§9 F1` | `PreToolUse(Agent)` `updatedInput` 角色上下文自動注入 | 低 | ⬜ 提案 | 尚未擴充 hook 自動注入 worktree 與 spec/plan 路徑 |
| `§9 F2` | `SessionStart (startup\|clear\|compact)` 狀態自動重注入 Hook | 低 | ⬜ 提案 | `.claude/settings.json` 尚無 `SessionStart` hook |
| `§9 F3` | 並行子任務檔案所有權衝突機械拒絕（`pathsCollide`） | 低 | ⬜ 提案 | 同 worktree 並行目前仍靠散文「並行三規則」 |
| `§9 F4` | 跨模型 Prototype「唯讀 Unified Diff + 強制重寫與副作用檢查」 | 極低 | ⬜ 提案 | 尚未寫入 `mcp-delegation-discipline.md` |
| `§9 F5` | STAGE 0b 計畫補入 PBT 不變式與證偽策略欄位 | 極低 | ⬜ 提案 | 尚未寫入 `planner.md` / `plan-verifier.md` |
| `§9 F6` | 執行期環境前置健檢腳本（`wf-doctor`） | 低 | ⬜ 提案 | 尚未建立 |
| `§10 G3` | `git write-tree` 驗收雜湊收據 + `origin/main` 不可變門檻基準 | 低 | ⬜ 提案 | 尚未在 `wf-state.sh` 記錄 tree hash |
| `§10 G5` | 雙 Harness 結構等價測試 + 寫前安全掃描 + **掛載 `Drift-2` 修復** | 低 | ⬜ 提案 | 含 `.agents/hooks.json` 缺 3 支腳本共 4 條 handler 補齊與 `Drift-1` 鎖定 |
| `§10 G6` | `Earn Its Place` 元件盤點與 63-Skill Catalog 預算剪枝 | 低 | ⬜ 提案 | 63 skill 中僅 1 個 `disable-model-invocation: true`、13 個 `description > 230` chars |
| `§11 H1` | Subagent 回報「40 行上限 + 暫存原證落盤」契約 | 極低 | ⬜ 提案 | 尚未明文壓縮 subagent 回傳行數 |
| `§11 H2` | 主指揮「200 行預消化規則」與「5 分鐘 Cache 密集回合」指引 | 極低 | ⬜ 提案 | 尚未寫入 `SKILL.md` / `token-budget-gate.md` |
| `§11 H3` | 「Exit-First `^STATUS:` 解析原則」+ 禁對唯讀 Agent 誤傳 `name` | 極低 | ⬜ 提案 | 尚未寫入 `delegation-and-parallel.md` |
| `§11 H4` | `autonomous` 模式下活躍計畫「反半途空談停頓」Stop 守衛 | 低 | ⬜ 提案 | 可與 `G2` `Stop` hook 整合評估 |
| `§11 H5` | 跨模型顧問「無工具最小封包 + 3 次呼叫上限」紀律 | 極低 | ⬜ 提案 | 尚未寫入 `mcp-delegation-discipline.md` |

#### D-3. 中／高 Effort 待開發項目（`⬜`，13 項）

| 編號 | 項目名稱 | Effort | 狀態 | 來源／核對摘要 |
|:---|:---|:---:|:---|:---|
| `§3 提案 2` | `cmd_rollback.sh`（安全回滾與狀態復原） | 中 | ⬜ 未實作 | `.claude/skills/gen-dev-workflow/scripts/` 尚無此腳本 |
| `§3 提案 3` | `wf-truncate.sh`（shell stdout 截斷與暫存落盤） | 中 | ⬜ 未實作 | `.claude/skills/gen-dev-workflow/scripts/` 僅有 `wf-state.sh` |
| `§2.7 S4` | `diagnosing-superpowers` 磁碟軌跡事後診斷（含 `#2743` 遮罩與防注入） | 中 | ⬜ 提案 | 可作為 `C5` `retro` 進階數據源，尚未建置 |
| `§3.6 R11(a)` | Falsifiable claims 封閉集合聲明 | 中 | ⬜ 未實作 | `wf-state.sh` 尚無封閉 claim schema（建議與 `R11(b)`/`R11(c)` 併案） |
| `§3.6 R11(b)` | Delegation receipts 交付憑證閘門（`securityScan.status == "clean"`） | 中 | ⬜ 未實作 | `wf-state.sh` 無收據轉換守衛（`wf-dev-log.sh` 屬 R9 側錄非轉移閘門） |
| `§5 B2` | Context 自動偵測啟動 skill（可結合 `intentGuard`） | 中 | ⬜ 提案 | 尚未在 hooks 實作檔案類型自動觸發 |
| `§5 C1` | 通用性 Skills（`refactoring-and-tech-debt` 等） | 中 | ⬜ 提案 | 非功能領域僅建有單一 Flutter 所需部分，通用重構 skill 未建 |
| `§5 C3` | `code-simplification` 主動 Skill（`gen simplify`） | 中 | ⬜ 提案 | 目前僅有被動審查 lens，無主動簡化指令 |
| `§8.4` | 7 個孤兒 agent 清點／移除或收編（`.claude/agents/*.md` ↔ `.agents/agents/*.yaml`） | 中 | ⬜ 未實作 | `2026-12-20` 實查確認 `gen-dev-workflow/` 全文對 7 孤兒仍 **0 引用** |
| `§6 C7` | `SKILL.md` negation → positive 重寫（結合 `§2.7 S5` 保留抗壓表格） | 中 | ⬜ 提案 | 尚未全面重寫負向禁令 |
| `§6 C9` | 核心 skill 補 `agents/openai.yaml`（目前 63 支僅 5 支有，`gen-dev-workflow` 無） | 中 | ⬜ 提案 | 尚未補齊 Codex UI metadata |
| `§6 C10` | `wayfinder` fog of war（超大需求跨 session 地圖） | 高 | ⬜ 提案 | 僅於真遇跨多週期大型需求時評估 |
| `§10 G2` | 基於 `readSettledTranscript` 與有界阻擋的 `Stop` 收尾守衛（含 `#5199` / `#4801`） | 中 | ⬜ 提案 | `.claude/settings.json` 尚無 `Stop` hook |

