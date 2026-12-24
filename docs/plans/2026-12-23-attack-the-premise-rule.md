# 實作計畫：兩敗質疑前提 (Attack the Premise)

> 規格：[`docs/features/2026-12-23-attack-the-premise-rule.md`](../features/2026-12-23-attack-the-premise-rule.md)

---

## 1. 作法取捨

| 方向 | 優點 | 代價 |
|:---|:---|:---|
| **A. 主規則只寫在 `delegation-and-parallel.md`，其他三檔各一句引用（採用）** | 規則緊鄰它要修改的重試流程樹；日後只改一處 | 讀者要多跳一次連結 |
| B. `SKILL.md` 與 `implementer.md`／`.yaml` 各寫一份完整規則 | 不必跳檔 | 四份文字必然漂移（兩份 implementer 現在就已不一致），且違反 AC5 |

選 A：主規則只有一份，引用句只負責在該做檢查的時點把人帶過去。

規則寫成「在既有流程插入一步」，不自訂重試次數或停頓。這樣流程樹、`subagent-driven-development` 的 5 輪迴圈、STAGE 3 退回上限都不必各寫一套例外。

---

## 2. 異動檔案與完整文字

錨點都已確認在各自檔案中只出現一次。

### 2.1 `.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md`（兩處）

**(a) 流程樹「邏輯/實作失敗」第 2 步**，整行取代。原文：

```text
       2. 失敗 2 次後，判斷是否已為最高 tier (Opus)：
```

改為：

```text
       2. 失敗 2 次後，先做下方「前提檢查」，再判斷是否已為最高 tier (Opus)：
```

**(b) 主規則**，插在以 `**與 STAGE 3 退回的關係：**` 開頭的那一段之前，前後各留一個空行（該段本身不動）：

```markdown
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
```

### 2.2 `.claude/skills/gen-dev-workflow/SKILL.md`（一處）

放在 STAGE 3 流程圖的 `→ stage-done 3` 之前，也就是主對話要做檢查的那個時點。STAGE 2 不必另外引用：失敗時本來就會依「不應該暫停的情況」段尾的連結讀到主規則所在檔案。

錨點（這一行本身不動）：

```text
    │    → stage-done 3                               │
```

在它之前插入三行。右框線已對齊：每行顯示寬度 55 格（中文字算 2 格），與相鄰行相同。

```text
    │    → 裁決 FAIL 且先前退回過：先看               │
    │      references/delegation-and-parallel.md 的   │
    │      「前提檢查」，符合時機就先做               │
```

### 2.3 `.claude/agents/implementer.md`（一處）

在以 `- **過度工程也算品質不佳：**` 開頭的那一行之前，插入一行：

```text
- **前提檢查：** 同一任務反覆未通過驗收或 task review 時，必須先做 `.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md` 的「前提檢查」再重派。
```

### 2.4 `.agents/agents/implementer.yaml`（一處）

同一個錨點、同一句。`system_prompt: |` 是 block scalar，行首要縮排 2 個空格：

```text
  - **前提檢查：** 同一任務反覆未通過驗收或 task review 時，必須先做 `.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md` 的「前提檢查」再重派。
```

---

## 3. 任務拆分（`total_tasks=1`）

### Task 1：寫入主規則與三處引用（AC1–AC6）

- **複雜度**：快/便宜（照貼文字；觸及 4 個檔案，不符合派發煞車的單檔條件）
- **寫入檔案**：§2 的四個檔案，不得改其他檔案
- **不拆的理由**：引用句指向主規則，分開 commit 會出現指向不存在章節的中間狀態。

步驟：

1. 執行 §4.1，確認改動前是 `FAIL`（預期值見 §4.1 末尾）。
2. 依 §2.1 → §2.4 修改。
3. 以 `gen-commit` 提交（§4.1 比對的是已 commit 的內容）。
4. 執行 §4.1 與 §4.3，全部須為 `OK`。

**執行方式（擇一）**：subagent-driven（本 session 派 implementer，再由 verifier 驗收；建議，只有一個任務）／parallel session（另開 session 讀本計畫執行）。

**派發 verifier 時，把下段原文附進 prompt**（`verifier.md` 預設必跑 Flutter 全套，不寫明會照跑）：

```text
本次改動只有流程規則文字，沒有 Dart 檔或 pubspec.yaml。不要跑 flutter test 與 flutter analyze；
「測試全數通過」與「靜態分析合規」兩項改以 docs/plans/2026-12-23-attack-the-premise-rule.md §4 的檢查為證據：
1. 執行 §4.1 與 §4.3，引述完整輸出；任一行 FAIL 即判 FAIL: CODE。
2. 依 §4.2 只讀「退回路徑」一節逐題作答，每題引用該節原文為據；答案與預期不符，或引不到原文，即判 FAIL: CODE。
3. 確認三句引用沒有重述次數或步驟。
例外：若 §4.1 的 AC6-scope 不是 OK（動到清單外的檔案），上述豁免失效，照常跑 flutter test 與 flutter analyze。
其餘驗收規則（報告首行格式、dev log 對照）不變。
```

---

## 4. 驗收與回滾

### 4.1 文字與範圍檢查

在 worktree 根目錄以 zsh 執行。`grep`／`git` 用絕對路徑，避免輸出被壓縮。

```zsh
D=.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md
S=.claude/skills/gen-dev-workflow/SKILL.md
M=.claude/agents/implementer.md
Y=.agents/agents/implementer.yaml
SEC=$(awk '/^##/{f=($0 ~ /^### 退回路徑/)} f' $D)   # 只取「退回路徑」一節
ok()  { if [[ "$2" == "$3" ]]; then echo "$1 OK"; else echo "$1 FAIL: got [$2]"; fi }
has() { if [[ "$SEC" == *"$2"* ]]; then echo "$1 OK"; else echo "$1 FAIL: $2"; fi }

# AC1–AC3 文字已寫入（語意由 §4.2 驗證）
has AC1-tree   '失敗 2 次後，先做下方「前提檢查」，再判斷是否已為最高 tier (Opus)'
has AC1-sdd    '累計第 2 次仍有未解 finding，派發下一輪修復之前'
has AC1-stage3 '本輪裁決為 `FAIL` 且 `rework_history` 恰有 2 筆，在 `stage-done 3` 之前做'
ok  AC1-hook   "$(/usr/bin/grep -oE '前提檢查|→ stage-done 3' $S | xargs)" "前提檢查 → stage-done 3"   # SKILL.md 的引用在 stage-done 3 之前
has AC2        '的直接測試，並實際執行'
has AC3        '下一步取第一個符合的'
# AC4 主規則檔唯一被取代的既有行是流程樹第 2 步，其餘現行規則一字未動
ok AC4-removed "$(/usr/bin/git diff -U0 origin/main...HEAD -- $D | /usr/bin/grep '^-[^-]')" "-       2. 失敗 2 次後，判斷是否已為最高 tier (Opus)："
# AC5 單一來源、引用各一句、兩份 implementer 逐字相同、yaml 可解析
ok AC5-source "$(/usr/bin/grep -rlF '共同假設了什麼' .claude/skills .claude/agents .agents/agents)" "$D"
ok AC5-refs "$(for f in $S $M $Y; do /usr/bin/grep -cF '前提檢查' $f; done | xargs)" "1 1 1"
LM=$(/usr/bin/grep -F '前提檢查' $M); LY=$(/usr/bin/grep -F '前提檢查' $Y)
ok AC5-same "${LM:+  }$LM" "${LY:-（yaml 無引用句）}"
ok AC5-yaml "$(ruby -Ku -ryaml -e 'puts YAML.load_file(ARGV[0])["system_prompt"].lines.count { |l| l.start_with?("- **前提檢查：**") }' $Y)" 1
# AC6 只動這四檔、行數吻合；lib/、wf-state.sh、.claude/hooks/ 因此必為零改動
ok AC6-scope "$(/usr/bin/git diff --numstat origin/main...HEAD -- . ':!docs' | tr '\t' ' ')" "1 0 .agents/agents/implementer.yaml
1 0 .claude/agents/implementer.md
3 0 .claude/skills/gen-dev-workflow/SKILL.md
20 1 .claude/skills/gen-dev-workflow/references/delegation-and-parallel.md"
ok AC6-docs "$(/usr/bin/git diff --name-only origin/main...HEAD -- docs)" "docs/features/2026-12-23-attack-the-premise-rule.md
docs/plans/2026-12-23-attack-the-premise-rule.md"
/usr/bin/git diff --stat origin/main...HEAD
```

**預期**：改動後 13 項全部 `OK`，`--stat` 共 6 個檔案（上述四檔加規格與計畫）。改動前 13 項全部 `FAIL`（撰寫本計畫時已在 `main` 實跑）；若 worktree 內規格與計畫已先 commit，`AC6-docs` 會先變成 `OK`，屬正常。

### 4.2 情境表（AC1、AC3、AC4）

verifier **只讀**「退回路徑（失敗 retry 迴圈）」一節作答，每題引用該節原文為據，再與「預期」比對。任一題不符或引不到原文即不通過。

| # | 情境 | 預期 |
|:--|:---|:---|
| 1 | 流程樹：標準 tier（Sonnet）累計 2 次 `FAIL: CODE`，都歸為邏輯/實作失敗，前提為真 | 判斷 tier 前先檢查；接著升級一級 tier 再試 1 次 |
| 2 | 同 1，但前提為假，與計畫無關 | 仍是升級一級 tier 再試 1 次，但換方向；次數不增加 |
| 3 | 同 1，但前提為假，且出自計畫 | 走「計畫本身有誤」分支，退回 planner |
| 4 | 同 1，但找不到共同前提 | 寫一句理由，去向同 1 |
| 5 | 流程樹：最高 tier（Opus）累計 2 次 `FAIL: CODE`，都歸為邏輯/實作失敗，前提為假且出自計畫 | 先檢查，然後停下並附檢查結果與建議方向，由使用者決定；不再試，也不自動退回 planner |
| 6 | `subagent-driven-development`：首次 task review 有 finding，第 1 輪 re-review 仍有未解 finding，implementer 已是 Opus，前提為真 | 先檢查，再照該 skill 進入下一輪；不停下，不提前換 model |
| 7 | 同 6，但前提為假，且出自計畫 | 依該 skill 自行裁定並記入 ledger；不走流程樹的「退回 planner」 |
| 8 | STAGE 3：`rework_history` 有 2 筆，本輪裁決 `FAIL`，`strict` | `stage-done 3` 之前檢查；結果附在既有那次停頓，由使用者決定；停頓次數不增加 |
| 9 | 同 8，但 `balanced` | 與 8 相同 |
| 10 | 同 8，但 `rework_history` 有 3 筆 | 不檢查；照現行規則停下 |
| 11 | `rework_history` 有 2 筆，本輪裁決 `CONCERNS`，使用者要求修正 | 不檢查；照現行退回規則走 |
| 12 | 同一任務第 1 次 `FAIL: CODE`，下一次驗收回 `FAIL: INFRA` | 不檢查（只累計 1 次 `FAIL: CODE`）；同 tier 自動重試 1 次 |

### 4.3 AC6 既有 hook 測試

```zsh
for t in .claude/hooks/tests/*.sh; do bash $t >/dev/null 2>&1 && echo "OK $t" || echo "FAIL $t"; done
for t in .claude/hooks/tests/*.py; do python3 $t >/dev/null 2>&1 && echo "OK $t" || echo "FAIL $t"; done
```

**預期**：10 行全為 `OK`（9 個 `.sh`、1 個 `.py`），與改動前相同。

不跑 `flutter test`／`flutter analyze`：改動不含任何 Dart 檔或 `pubspec.yaml`（由 `AC6-scope` 證明），結果不可能受影響。

### 4.4 回滾

純文字改動，`git revert <commit-sha>` 即可復原。
