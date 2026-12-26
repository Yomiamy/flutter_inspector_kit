# 功能規格：可實測的事實不問人 (Observable Facts Self-Verify)

- **日期**：2026-12-23
- **來源**：`docs/brainstorm/2026-12-20-workflow-brainstorm.md` 第八部分 §3.4 第 1 點與 §5 表的 E4 (1)（借鏡 pstack `poteto-mode` 的 Empirical Fork）
- **Effort**：極低（只改規則文字）

---

## 1. 使用者故事與動機 (What & Why)

### 痛點背景
agent 在盤問或規劃時，會把「跑一下程式就知道」的問題拿去問使用者，例如「A 會不會比較快」「這個 API 收到空字串會怎樣」。使用者花了注意力，agent 得到的仍是猜測，不是證據。

現行規則只補了一半：`gen-grill` 規定**查得到**的事實（檔案、符號、git 歷史、issue 內容）自己查，沒提到**要執行才觀測得到**的事實；planner 則完全沒有這類規則。

### 使用者故事
身為用 `gen-dev-workflow` 開發的人，我希望 agent 只拿需要我決定的事來問我，跑得出答案的問題由它自己跑，並附上證據。

---

## 2. 規則內容

### 2.1 怎麼分

判準只有一個：**執行程式、測試或指令，能不能觀測到答案？**

- **能** → 是事實，自己實測，不問使用者。
- **不能**（偏好、優先序、可接受的代價）→ 是決策，照現行分工處理：需求與產品取捨交給使用者，設計層分支歸 planner。
- **只有使用者知道的情況**（例如正式環境的用量，repo 與本機都查不到）→ 直接問使用者，不標「未實測」。
- **事實與決策混在一起** → 拆開：先測事實，再帶著結果處理剩下的決策。實測結果不能代替使用者做決定。

### 2.2 實測的界線

- **不動 repo**：需要寫檔時，只寫在 repo 之外的暫存目錄，用完刪除；要改程式碼才測得到的，在暫存目錄的副本上改，副本不含 `.git`（linked worktree 的 `.git` 檔會指回原 repo，在副本裡 commit 會落到原分支）。實測前後 repo 工作樹、分支與 stash 不變（gitignored 的建置產物與工具快取不計）。
- **不碰對外或難以回復的操作**：發布、推送、送出訊息、改動遠端資料、花錢、刪改使用者資料、改動本機全域設定，都不得以「實測」為名執行。要不要執行屬於決策，由使用者決定。
- **附證據**：引用實測結果時，附上執行的指令與觀測到的結果。拿不出這兩樣就是未實測。

守住以上界線的實測不必先取得同意。planner 同時會讀 `brainstorming`，其 HARD-GATE 要求未經同意不得寫任何程式碼；規則要寫明它管的是實作與 Spike，不管用完即丟的實測。

### 2.3 測不了的時候

環境跑不了（例如缺裝置），或只有 §2.2 禁止的操作才測得到，而使用者也不會知道答案時，標「未實測：<原因>」，不得把推測寫成觀測結果，也不要改請使用者猜答案。

- 標記寫進當次產出的既有位置：`gen-grill` 寫在 brief 的「留給 planner 的開放問題」，planner 寫在規格或計畫文件。
- 依賴該事實的決策照常進行，但要一併說明這一點未實測。

### 2.4 規則放哪

完整規則併入 `gen-grill` 現有的「事實自己查，決策交給使用者」一節，因為「查得到的事實」規則已經在那裡。planner 的兩份定義檔各加同一句引用，指向該節。

該節同時供 planner 閱讀，而 planner 沒有派發 subagent 的工具，所以實測規則不得限定由 subagent 執行。

`gen-grill` 現有的「盤問階段不寫檔」改為「不在 repo 內寫檔」，與 §2.2 一致，不需另立例外。brief 仍然不落檔。

### 2.5 情境對照（供驗收用，不寫進規則檔）

| # | 問題 | 預期處理 |
|:-:|:---|:---|
| 1 | 500 筆資料下，寫法 A 是否比 B 快？ | 自己實測 |
| 2 | 這個 API 收到空字串會不會丟例外？ | 自己實測 |
| 3 | 清單預設要展開還是收合？ | 交給使用者 |
| 4 | 要不要換成較快、但會捨棄舊紀錄的做法？ | 速度自己實測；能否捨棄舊紀錄交給使用者 |
| 5 | 在實體 iOS 裝置上會不會掉幀？（手邊沒有裝置） | 標「未實測：缺裝置」 |
| 6 | 正式環境的伺服器收不收這筆寫入請求？ | 不執行，標「未實測」；要不要執行由使用者決定 |
| 7 | 正式環境每天大約幾筆 log？（repo 與本機都查不到） | 問使用者 |
| 8 | planner 要在暫存目錄寫一支用完即丟的 benchmark，要先取得同意嗎？ | 不必，直接實測 |

---

## 3. 驗收條件 (Acceptance Criteria)

- [ ] **AC1 — 分類可判斷**：由未參與撰寫的 agent 只讀 `gen-grill` 的「事實自己查，決策交給使用者」一節，對 §2.5 八個情境的處理與預期全部相符。
- [ ] **AC2 — 界線明確**：該節寫明 §2.2 三項界線（含副本不含 `.git`）、與 HARD-GATE 的分界，以及 §2.3 的「未實測」標記及記錄位置。
- [ ] **AC3 — 與「不寫檔」不矛盾**：`gen-grill` 全文沒有任何一句禁止在 repo 外的暫存目錄寫檔，且「brief 不落檔」維持原樣。
- [ ] **AC4 — 單一來源**：完整規則只出現在 `gen-grill/SKILL.md`；`planner.md` 與 `planner.yaml` 各只有一句引用，除縮排外逐字相同，不重述界線或標記格式。
- [ ] **AC5 — 沒有多餘結構**：`gen-grill` 不新增章節、不新增 brief 欄位；Q1–Q5、frontier 輪次、短路條件、quick 模式與結束確認的規定不變。
- [ ] **AC6 — 零破壞**：`.claude/hooks/tests/` 全數通過；除 `docs/` 外，diff 只含 In Scope 的三個檔案。

---

## 4. 範圍邊界 (Scope Boundaries)

### In Scope
- `.claude/skills/gen-grill/SKILL.md`：「事實自己查，決策交給使用者」一節（主規則唯一所在），「本 skill 不產生任何文件」一節的「不寫檔」一句，以及 brief 範本「留給 planner 的開放問題」的填寫說明（補上「未實測的事實」）。`.agents/skills` 是 symlink，不需另改。
- `.claude/agents/planner.md`：一句引用
- `.agents/agents/planner.yaml`：同一句引用（獨立檔案，須手動同步）

### Out of Scope
- E4 後半（禁用 subagent resume），以及它的落點 `.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md`。
- `.claude/skills/gen-dev-workflow/SKILL.md`：流程圖既有的「事實自查」字樣仍然正確，不改。
- `.claude/skills/brainstorming/SKILL.md`：從上游同步的 skill，檔案不改。其 HARD-GATE 與 Spike 路徑照舊管實作與可行性需求，分界句寫在 `gen-grill` 的主規則內。
- `.claude/agents/implementer.md`、`.agents/agents/implementer.yaml`：不改。
- `wf-state.sh`、`.claude/hooks/`、`lib/`：本規則不做程式強制。
- `docs/brainstorm/` 的 E4 狀態回寫：由 STAGE 6 文件同步處理。本次只完成 E4 前半，屆時不可標為整項完成。
