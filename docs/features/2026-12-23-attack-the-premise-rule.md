# 功能規格：兩敗質疑前提 (Attack the Premise)

- **日期**：2026-12-23
- **來源**：`docs/brainstorm/2026-12-20-workflow-brainstorm.md` 第八部分 §3.5 與 §5 表的 E5（借鏡 pstack `principle-attack-the-premise`）
- **Effort**：極低（只改規則文字）

---

## 1. 使用者故事與動機 (What & Why)

### 痛點背景
agent 修 bug 時，常在同一個錯的假設上連改好幾次症狀。現行規則在失敗 2 次後只會升級 tier，等於讓更貴的 model 沿用同一個錯前提再試一次。`gen-dev-workflow` 全流程沒有任何一步要求檢查「這兩次是不是錯在同一個假設」。

### 使用者故事
身為用 `gen-dev-workflow` 開發的人，我希望 agent 在同一道閘門失敗兩次後，先用實測檢查兩次嘗試共同依賴的前提，再決定下一步，這樣剩下的那次機會不會浪費在錯的方向上。

---

## 2. 規則內容

前提檢查只在既有流程中**插入一步**，不改該流程的重試次數、換 model 時機與停頓。以下「原流程」指觸發當下所在的那一個流程（§2.1 表的第一欄）。

### 2.1 何時觸發

| 原流程 | 觸發點 |
|:---|:---|
| STAGE 2 失敗流程樹 | 走到第 2 步，即同一任務的 `FAIL: CODE` 歸為邏輯/實作失敗累計 2 次，在判斷是否升級 tier **之前** |
| `subagent-driven-development` 修復迴圈（MCP 不可用時的 Fallback） | 同一任務的首次 task review 與後續 re-review，累計第 2 次仍有未解 finding，在派發下一輪修復**之前** |
| STAGE 3 退回 | 本輪裁決為 `FAIL` 且 `rework_history` 恰有 2 筆，在 `stage-done 3` **之前** |

- **不另立計數**：三個觸發點都是既有流程本來就看得到的事件，且各只會出現一次，因此不會重複檢查（STAGE 3 第 4 次退回時 `rework_history` 已是 3 筆）。
- **不計次**（沿用現行規則）：`FAIL: INFRA`、基礎設施錯誤（400／429／5xx／斷線）、`MISSING COVERAGE` 都不是 `FAIL: CODE`。
- **STAGE 3 的時點不隨 `pause_level` 改變**：`strict` 在 `stage-done 3` 就會展示歷次退回理由，所以檢查一律排在它之前，三種 `pause_level` 相同。
- **裁決為 `PASS`／`CONCERNS`，而使用者主動要求修正時不觸發**：這不是審查失敗。

### 2.2 要產出什麼

由負責重派或退回的一方（主對話或 implementer）完成：

1. **前提**：一句話，寫下兩次嘗試共同假設了什麼。
2. **測試**：設計一個「前提若為假，觀測結果就會不同」的直接測試，並**實際執行**。
3. **結果**：實際觀測到什麼，據此判定前提為真或為假。

找不到共同前提，或測不出真假時，以一句理由取代以上三項，下一步比照前提為真。

### 2.3 下一步去哪

由上而下，取第一個符合的：

| 情況 | 下一步 |
|:---|:---|
| 原流程本來就要停下（流程樹已是最高 tier；STAGE 3 第 3 次退回） | 照樣停下，在同一次停頓附上檢查結果與建議方向，由使用者決定 |
| 前提為真（含找不到共同前提、測不出真假） | 照原流程走 |
| 前提為假，且該前提出自計畫內容 | 照原流程處理計畫錯誤的方式：流程樹走「計畫本身有誤」分支；`subagent-driven-development` 依該 skill 自行裁定並記入 ledger |
| 前提為假，其餘 | 下一次嘗試換方向，次數與 tier 照原流程 |

`subagent-driven-development` 不適用第一列：第 2 次未解時離它的 5 輪上限還遠，即使已在最高 tier 也不停下，照該 skill 進入下一輪。

---

## 3. 驗收條件 (Acceptance Criteria)

- [ ] **AC1 — 觸發可判斷**：只讀「退回路徑（失敗 retry 迴圈）」一節，就能判斷 STAGE 2 與 STAGE 3 各在何時觸發、哪些失敗不計次，且觸發以失敗次數定義，不綁定升級 tier 的動作。
- [ ] **AC2 — 產出明確**：該節列出前提、測試、結果三項產出，並寫明測試必須實際執行。
- [ ] **AC3 — 去向明確**：只讀該節，就能判斷 §2.3 四種情況的下一步，且流程樹、`subagent-driven-development` 修復迴圈、STAGE 3 退回三者都有明確去向；以實作計畫的情境表驗證。
- [ ] **AC4 — 與現行規則不矛盾**：重試次數上限、最多升級一次 tier、最高 tier 失敗 2 次即停止回報、`REWORK_CAP=2` 第 3 次退回必停，全部維持原樣；暫停點數量不變。
- [ ] **AC5 — 單一來源**：完整規則只出現在 `delegation-and-parallel.md`；`SKILL.md`、`implementer.md`、`implementer.yaml` 各只有一句引用，不重述次數或步驟，且後兩者的引用句相同。
- [ ] **AC6 — 零破壞**：`.claude/hooks/tests/` 全數通過；`lib/`、`wf-state.sh` 與 `.claude/hooks/` 零改動。

---

## 4. 範圍邊界 (Scope Boundaries)

### In Scope
- `.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md`：「退回路徑（失敗 retry 迴圈）」一節，主規則唯一所在
- `.claude/skills/gen-dev-workflow/SKILL.md`：一句引用
- `.claude/agents/implementer.md`：一句引用
- `.agents/agents/implementer.yaml`：同一句引用（獨立檔案，須手動同步）

### Out of Scope
- `wf-state.sh`、`.claude/hooks/`、`lib/`：本規則不做程式強制，也不新增 state 欄位。
- `.claude/skills/subagent-driven-development/SKILL.md`：檔案不改。Fallback 時只在第 2 次未解後插入一步檢查，其 5 輪修復迴圈、第 4 輪換 model 與計畫衝突的裁定方式都照舊。
- `implementer.md` 與 `implementer.yaml` 之間的既存差異：不順手拉齊。
- 沒有 verifier 驗收的路徑（派發煞車的微任務、quick 模式）：不產生 `FAIL: CODE`，流程樹觸發點不適用。
- `docs/brainstorm/` 的 E5 狀態回寫：由 STAGE 6 文件同步處理。
