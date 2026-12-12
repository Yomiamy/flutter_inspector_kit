# 功能規格：STAGE 3→2 退回強制更新實作計畫閘門（Rework Plan Update Gate）

> **建立日期**：2026-12-09
> **關聯提案**：[`docs/brainstorm/2026-11-09-workflow-brainstorm.md`](../brainstorm/2026-11-09-workflow-brainstorm.md) R8（退回邊須產出「更新後的 plan」）；承接 [`docs/features/2026-11-20-stage3-rework-loop-and-verdict.md`](2026-11-20-stage3-rework-loop-and-verdict.md) §5 Out of Scope 遺留項
> **狀態**：草案（What & Why，待 STAGE 0a 確認）
> **模式**：Sequence
> **需求來源**：gen-grill brief（Q1–Q5 已與使用者確認）

---

## 1. 背景與痛點（Why）

### 1.1 現況實查（以程式碼為準）

| 位置 | 現況 |
|:---|:---|
| [`wf-state.sh:56-71`](../../.claude/skills/gen-dev-workflow/scripts/wf-state.sh#L56-L71) `validate` | schema v1，檢查 `review_verdict` / `review_concerns` / `rework_history`，未校驗 `plan` 型別，亦無任何計畫雜湊欄位 |
| [`wf-state.sh:169-201`](../../.claude/skills/gen-dev-workflow/scripts/wf-state.sh#L169-L201) `apply_sets` | L190 白名單含 `plan`，但僅寫入字串，未記錄雜湊或與退回聯動 |
| [`wf-state.sh:204-211`](../../.claude/skills/gen-dev-workflow/scripts/wf-state.sh#L204-L211) `check_rework` | 僅檢查 `--reason` 非空白與 `rework_history` 長度上限（`REWORK_CAP=2`），完全不讀取或驗證 `state.plan` |
| [`wf-state.sh:256-265`](../../.claude/skills/gen-dev-workflow/scripts/wf-state.sh#L256-L265) `init` | 初值設 `plan: null`，無 baseline 快照欄位 |
| [`wf-state.sh:375-402`](../../.claude/skills/gen-dev-workflow/scripts/wf-state.sh#L375-L402) `advance` | 進入 stage 3 時僅檢查 `total_tasks`（sequence）與清空 `review_verdict` / `review_concerns`；未記錄 `plan` 雜湊基準 |
| [`2026-11-20-stage3-rework-loop-and-verdict.md:157`](2026-11-20-stage3-rework-loop-and-verdict.md#L157) | Issue #255 明列「退回時要求產出更新後的 plan（R8 的 BMAD 作法）」為 Out of Scope |
| [`SKILL.md:144-146`](../../.claude/skills/gen-dev-workflow/SKILL.md#L144-L146)、[`command-cheatsheet.md:32`](../../.claude/skills/gen-dev-workflow/references/command-cheatsheet.md#L32) | 審查退回僅寫 `advance 2 --reason "<摘要>"`，未要求退回前先修訂計畫檔 |

### 1.2 核心缺陷

1. **修正計畫只活在對話記憶中**：目前 STAGE 3→2 退回只強制單行 `--reason`。一旦跨 session 續接（Token Budget Gate 主動切檔或手動 `/clear`）或將修正任務重新委派給 implementer subagent，審查指出的具體修正步驟與範圍極易遺漏或失真。
2. **`docs/plans/` 與實際改動漂移**：退回修正後的程式碼變更未回寫至實作計畫檔，導致後續 reviewer 重審（包含 Ponytail 第五 lens 核對「是否夾帶計畫外抽象」）與事後稽核以過期計畫為基準，進而產生誤判。
3. **只靠文件自律無效**：R8 查證已證明把狀態機條件寫在 markdown 指令裡會被跳過；既有 `wf-state.sh` 既已承擔 `3→2` 理由與上限閘門，計畫更新同樣必須落在腳本 exit code，不靠自律。

### 1.3 借鏡什麼、不借鏡什麼

- **借 R8 的退回邊輸出契約**：退回不只是狀態跳轉，當流程原本有實作計畫時，退回前必須交付更新後的計畫檔；並以 `wf-state.sh` 內容雜湊比對（exit 1 拒絕）強制執行。
- **不借 markdown 自律，也不引入重型流程**：維持既有 `3→2` 退回邊，由主對話依審查報告修訂計畫即可；**不**新增 `3→0b` 轉移邊、**不**強制重跑 `plan-verifier` 初審、**不**強制新建 `v2`/`v3` 檔案、**不**做 LLM 內容語意審核。

---

## 2. 使用者故事

- **身為流程編排者（主對話）**：在具備 `state.plan` 的流程中，若 reviewer 判 `FAIL` 而我忘記先更新實作計畫就直接執行 `advance <檔> 2 --reason "..."`，腳本直接 exit 1 攔下並提示先修訂計畫，防止空手退回。
- **身為續接的新 session 或 implementer subagent**：退回 STAGE 2 後讀取 `state.plan` 指向的實作計畫，就能看到包含最新審查修正項的計畫內容，不必拼湊殘缺對話紀錄。
- **身為 reviewer**：重審時對照的 `docs/plans/` 已反映前次退回的修訂範圍，第五 lens（計畫外加料檢查）不會因為計畫過期而誤傷合法修正。
- **身為走 `issue-id` 或未綁定 `plan` 之 `jump` 流程的使用者**：`state.plan == null` 時退回完全豁免，維持既有只需 `--reason` 的輕量體驗，不被迫憑空造檔。

---

## 3. 行為規格（What）

### 3.1 state schema 新增欄位（`schema_version` 維持 1）

| 欄位 | 型別 | `init` 初值 | 唯一寫入者 | 說明 |
|:---|:---|:---|:---|:---|
| `plan_sha256` | `null` \| string（64 位小寫 hex `\A[0-9a-f]{64}\z`） | `null`（若 `init --stage 3` 且 `plan != null` 則即時計算） | **僅**進入 STAGE 3（`advance … 3` 與 `init --stage 3`） | 進入本輪 STAGE 3 當下 `state.plan` 檔案內容的 SHA-256 基準雜湊 |

- **舊檔相容**：`plan_sha256` 缺席一律等同 `null`。`validate()` 對本欄採「缺席或為 `null` 即合法；有值時必須為符合 `\A[0-9a-f]{64}\z`（整串 64 位小寫 hex、不含換行）的字串」，與既有 `review_verdict` / `rework_history` 寫法同構，**不升 `schema_version`**。
- **`plan_sha256` 不進 `set` 白名單**：同 `rework_history`、`stage`、`awaiting_confirmation`，不可透過 `wf-state.sh set` 覆寫或清空，避免繞過基準比對。
- **`plan` 欄位型別收斂**：`validate()` 同步加入 `.plan == null or (.plan | type == "string")`；`apply_sets()` 將 `plan` 比照 `review_concerns` 處理（值非 `null` 一律以 `--arg` 存成字串，避免純數字檔名被 `jq_val` 轉成數字而校驗失敗；`plan=null` 仍為清空）。

### 3.2 計畫檔路徑解析與跨平台 SHA-256

#### 路徑解析（不呼叫 `git`）

`state.plan` 通常存 repo / worktree 相對路徑（如 `docs/plans/2026-12-09-foo.md`），測試或特殊情境亦可能存絕對路徑。解析規則如下：

1. 若 `state.plan` 以 `/` 開頭（絕對路徑）→ 原樣使用。
2. 若為相對路徑 → 取 `<state_file>` 所在目錄之規範絕對路徑 `state_dir`：
   - 若 `state_dir` 結尾為 `/.claude/workflow-state` → 錨定至剝除該後綴之父目錄（即該 state 檔所屬之 worktree 或 repo root），拼出 `<root>/<plan>`。
   - 否則（例如測試將 `WF_STATE_DIR` 指到自訂 `mktemp -d`）→ 錨定至當前工作目錄 `$PWD`，拼出 `$PWD/<plan>`。

> 此規則不呼叫 `git`，在 worktree root / repo root 內執行時結果與純 `$PWD` 完全一致，同時徹底消除「於主 repo 目錄以絕對路徑操作某 worktree 的 state 檔時，誤讀主 repo 內未更新的原始 `docs/plans/` 複本」的假放行／假阻擋風險（見 D6）。

#### 跨平台 SHA-256

macOS ≤ 14 僅內建 `shasum -a 256`，精簡 Linux 環境通常僅內建 `sha256sum`。計算函式依下列順序偵測，並以 stdin 重導向（`< "$plan_path"`）擷取首欄 64 位小寫 hex：

1. `command -v sha256sum` 存在 → `sha256sum < "$plan_path" | awk '{print $1}'`
2. 否則若 `command -v shasum` 存在 → `shasum -a 256 < "$plan_path" | awk '{print $1}'`
3. 兩者皆不存在 → `die`（明確告知需安裝 `sha256sum` 或 `shasum`）

> 透過 `< "$plan_path"` 走 stdin 讀取，兩工具輸出格式均為 `<64-hex>  -`，完全免疫以 `-` 開頭之檔名、含空白字元、以及 GNU `sha256sum` 對特殊字元加前綴 `\` 的解析邊界。

### 3.3 進入 STAGE 3 快照 `plan_sha256`（所有模式）

以下兩個入口在寫入 `stage == "3"` 時**一律**設定 `plan_sha256`（不分 mode，與 `advance … 3` 清空 `review_verdict` / `review_concerns` 同構）：

1. **`advance <檔> 3`**（於既有 sequence `total_tasks` 檢查通過後、原子寫入前）：
   - `state.plan == null` → 寫入 `plan_sha256: null`（清除前輪可能殘留的雜湊）。
   - `state.plan != null` → 依 §3.2 解析路徑，確認檔案存在且可讀（`[ -f ] && [ -r ]`）；**若不存在或不可讀則 `die`**（不修改 state，stderr 須含解析後路徑與目前工作目錄）。存在可讀則計算 SHA-256 寫入 `plan_sha256`。
2. **`init` 且最終 `stage == "3"`**（例如 `init --mode jump --stage 3 --branch <b> --set plan=docs/plans/foo.md`，於 `apply_sets` 後、`atomic_write` 前）：
   - 套用與上述相同規則：`plan != null` 則即時計算並寫入 `plan_sha256`；檔案不存在或不可讀則 `die`（既有 `trap 'rm -f "$f"' EXIT` 自動清掉佔位檔，不留殘檔）。
   - `stage != "3"` 的 `init`（含 `--stage 0a/2` 帶 `--set plan=...`）與所有 `set plan=...` 呼叫，均**不**檢查計畫檔存在、**不**更動 `plan_sha256`。

- **連續多次退回（`3→2→3→2`）**：每次重新 `advance <檔> 3` 皆會以當下磁碟上 `state.plan` 的最新內容重算並覆寫 `plan_sha256`。因此第 2 次退回必須相較「第 2 次進 3 時的計畫內容」再次變更，不會拿第 1 輪的舊雜湊當基準。
- **`stage-done` 不更動 `plan_sha256`**：無論主對話在 `stage-done 3` 之前或之後編輯計畫檔，STAGE 3 入口基準皆不被覆蓋。

### 3.4 STAGE 3→2 計畫更新閘門（所有模式）

規則在 **`cur == "3"` 且 `next == "2"`** 時生效，不分 mode（併入既有的 `check_rework`）：

| `state.plan` | `state.plan_sha256` | 磁碟檔案狀態 | 結果 |
|:---|:---|:---|:---|
| `null` | 任意 | — | **豁免放行**（不讀檔、不計雜湊） |
| 非 `null`（含 `""`） | 任意 | 不存在、非一般檔、或不可讀 | **`die`**（exit 1）：提示檔案不存在／無法讀取與目前路徑 |
| 非 `null` | 任意 | 存在可讀，但內容為空或僅含空白字元（無 `[^[:space:]]`） | **`die`**（exit 1）：拒絕空計畫檔 |
| 非 `null` | 64 位 hex | 存在非空，且 `sha256(plan) == plan_sha256` | **`die`**（exit 1）：計畫未更新，明示 `--confirmed` 不可覆寫，提示原地修訂原檔或 `set plan=<新路徑>` 後重跑 |
| 非 `null` | 64 位 hex | 存在非空，且 `sha256(plan) != plan_sha256` | **放行**（正常推進至 stage 2 並追加 `rework_history`） |
| 非 `null` | `null`（含舊檔缺席） | 存在可讀且非空白 | **放行**（向後相容舊 state 檔，以及於 STAGE 3 才首次由 `null` 綁定 `plan` 之情境；下次 `advance 3` 自動建立基準） |

關鍵不變式與邊界行為：

1. **`--confirmed` 不可繞過**：計畫未更新、檔案不存在或空檔，均屬硬閘門（同 `--reason` 缺失與 `FAIL` 推進 stage 4），即使帶 `--confirmed` 仍 `die` 且**不修改 state 檔**（`stage` 維持 `"3"`，`rework_history` 不新增）。
2. **`check_rework` 檢核順序**：
   1. `--reason` 非空白（硬閘門）。
   2. `rework_history` 上限（≥ 2 且未帶 `--confirmed` → 先停下展示歷史並詢問使用者）。
   3. 計畫更新閘門（硬閘門，`--confirmed` 不可覆寫）。
   > 將上限檢查排在計畫更新閘門之前：第 3 次退回時先由使用者決定「再修／留案發布／放棄」，避免主對話白改計畫檔後才發現使用者要放棄或改判 `CONCERNS`；一旦使用者確認「再修」並帶 `--confirmed` 重跑，計畫更新閘門仍確實把關。
3. **原地修訂 vs 換指新計畫檔**：
   - 原地修訂 `state.plan` → 內容改變（`cur_sha != plan_sha256`）→ 放行。
   - 新建含實際修訂內容的新計畫檔並執行 `wf-state.sh set <檔> plan=<新路徑>` → `set` 不動 `plan_sha256`，`advance 2` 檢核新檔存在非空且 `cur_sha != plan_sha256` → 放行。
   - 僅複製舊檔（`cp v1.md v2.md`，位元組完全相同）並執行 `set plan=v2.md` → `cur_sha == plan_sha256` → **拒絕**（換檔名不等於更新計畫）。
4. **`plan_sha256` 在 `3→2` 放行後不清空**：比照 `review_verdict` 留存至下次 `advance 3` 才重算覆寫，維持 `plan_sha256` 的單一寫入點（僅進 3 時寫入）。
5. **jump 模式強制力邊界**：與 Issue #255 D5 相同，jump 的 `stage-done` 可自由改 stage 標籤且無轉移表可走 `3→4→2`，因此 jump 下屬軟約束；腳本完整強制僅在 sequence 模式成立。

### 3.5 典型流程（`balanced`，sequence，具 `state.plan`）

```text
[2] 實作完成 ──advance 3（快照 plan_sha256 = H1）──▶ [3] reviewer: FAIL
    set review_verdict=FAIL
    advance 2 --reason "R1"                              ✗ 拒絕：plan 未更新（H1 == H1）
    原地修訂 docs/plans/<feature>.md（或新建並 set plan=...，內容雜湊 → H2）
    advance 2 --reason "R1"                              ✓ 放行（history=1，H2 != H1）
[2] 依最新計畫修正 ──advance 3（重算 plan_sha256 = H2）──▶ [3] reviewer: FAIL
    set review_verdict=FAIL
    advance 2 --reason "R2"                              ✗ 拒絕（H2 == H2，仍須再次修訂）
    修訂計畫（內容雜湊 → H3）
    advance 2 --reason "R2"                              ✓ 放行（history=2，H3 != H2）
[2] 修正 ──advance 3（重算 plan_sha256 = H3）──▶ [3] reviewer: FAIL
    set review_verdict=FAIL
    advance 2 --reason "R3"                              ✗ 拒絕：已達上限 2 次，先問使用者
    ⏸ 使用者擇一：
       ├─ 再修      → 修訂計畫（→ H4）→ advance 2 --reason "R3" --confirmed  ✓ 放行（未改計畫即使帶 --confirmed 仍 ✗ 拒絕）
       ├─ 留案發布  → set review_verdict=CONCERNS review_concerns="…" → advance 4（不需改計畫）
       └─ 放棄      → 依 state-machine.md 刪檔規則
```

---

## 4. 設計判斷與 Trade-off

| # | 決策 | 選擇 | 捨棄方案與理由 |
|:---|:---|:---|:---|
| D1 | 基準資料結構 | 頂層單一平鋪欄位 `plan_sha256`（`string \| null`），不升 `schema_version` | 巢狀 `plan_snapshot: {path, sha256}` 或平鋪雙欄 `(plan_baseline_path, plan_sha256)`：若允許「路徑不同但內容完全一字不差（`cp v1.md v2.md`）」放行，等於開出零編輯複製繞過漏洞；一旦要求「內容雜湊必須不同」，`path` 欄位即完全冗餘。單一 `plan_sha256` 同時以零特殊分支覆蓋「原地修訂」與「換指新檔」，且對齊 #255 D1 平鋪慣例 |
| D2 | 換指新計畫檔介面 | 複用既有 `wf-state.sh set <檔> plan=<新路徑>` | `advance --plan <新路徑>`：`plan` 已在 `apply_sets` 白名單內，新增旗標會重複既有功能、增加「非退回不可帶 `--plan`」等校驗分支，違反 YAGNI 且背離 #255 D4「欄位更新一律走 `set`」原則 |
| D3 | 變更偵測機制 | SHA-256 內容雜湊 | (a) `mtime`：`touch` 即可偽造，且受檔案系統 1 秒精度限制，快速測試會誤擋；(b) `git diff`：`wf-state.sh` 目前零 `git` 依賴（測試在無 git 的 `mktemp -d` 跑），且計畫更新於退回前先 commit 時 `git diff HEAD` 會變空導致誤擋，多輪退回對 `main` 的 diff 亦無法區分本輪與前輪 |
| D4 | 進入 STAGE 3 時 `plan` 缺檔行為 | Fail-closed 直接 `die`（不進 3、不寫 state） | 靜默記 `plan_sha256: null`：若忘記在 STAGE 1 搬移計畫檔至 worktree 或切錯目錄，靜默記 `null` 會讓本閘門在之後的 `3→2` 無聲失效；進 3 當下即報錯能立即暴露缺檔（reviewer 本就需要讀計畫檔），且確保「進 3 且 `plan != null` ⇒ 必有有效 `plan_sha256`」不變式 |
| D5 | `plan != null` 且 `plan_sha256 == null` 的退回處理 | 驗證檔案存在可讀且非空白後放行 | 強制 `die`：升級前已停在 STAGE 3 的舊 state 檔不含 `plan_sha256`，且該欄不可 `set`，硬擋會讓既有進行中流程卡死（破壞 userspace）；此外「STAGE 3 才由 `plan: null` 首次 `set plan=rework.md`」本身即從無到有建立計畫，要求先 `set` 再無意義多改一次違背直覺。放行後下次 `advance 3` 即自動建立基準 |
| D6 | 相對路徑解析錨點 | `<state_file>` 位於 `*/.claude/workflow-state` 時錨定其父目錄，否則錨定 `$PWD` | 純 `$PWD`：STAGE 1 搬移規則刻意保留主 repo 內的原始 `docs/plans/` 複本；若主對話偶發於主 repo 目錄以絕對路徑傳入 worktree state 檔，純 `$PWD` 會讀到主 repo 的過期複本，造成假放行或假阻擋。4 行字串剝離不呼叫 `git`、與正常 worktree 內 `$PWD` 完全等價，並兼容 `WF_STATE_DIR="$TEMP_DIR"` 測試 |
| D7 | `check_rework` 內部順序 | `--reason` → 次數上限（需 `--confirmed`）→ 計畫更新閘門（`--confirmed` 不可繞過） | 計畫更新閘門排在上限之前：第 3 次退回時會逼主對話先改計畫再問使用者，若使用者選擇放棄或留案發布，白白污染計畫檔 |
| D8 | `set plan=null` 解除綁定的信任模型 | 不在 `apply_sets` 新增「stage 3 禁止 `plan=null`」特例 | 沿用 #255 §9 Q1 的信任邊界：`wf-state.sh` 防止的是遺忘與漂移，不是防範惡意篡改（`set review_verdict=PASS`、`set total_tasks=null` 皆同）；且在 jump 模式綁錯檔時 `set plan=null` 屬正當操作，在 `apply_sets` 引入 stage 條件會破壞函式單純性 |
| D9 | 空檔與純空白檔處理 | 以 `grep -q '[^[:space:]]'` 拒絕 | 僅比對 SHA-256：清空檔案（`> plan.md`）也會改變雜湊值而通過；1 行非空白檢核即可堵住空檔意外，同時維持不做語意／markdown AST 審核的邊界 |

---

## 5. 範圍邊界

### 包含（In Scope）
1. `wf-state.sh`：
   - 新增 `plan_sha256` 欄位（`init` 初值、`validate` 相容校驗與 `plan` 型別校驗、`apply_sets` 將 `plan` 保持為字串或 `null`、`plan_sha256` 排除於 `set` 白名單）。
   - 計畫路徑解析輔助函式與跨平台 SHA-256 函式（`sha256sum` → `shasum -a 256` → `die`）。
   - 進入 STAGE 3（`advance … 3` 與 `init --stage 3`）快照 `plan_sha256`（§3.3）。
   - `check_rework` 併入計畫更新閘門（§3.4，含順序與 `--confirmed` 不可繞過）。
   - 更新 `usage()` 與檔頭註解。
2. 新增 bash 單元測試 `.claude/hooks/tests/test_wf_state_rework_plan_gate.sh`，完整覆蓋 §7 AC-1～AC-13。
3. 確認既有 `.claude/hooks/tests/` 全部測試零修改全綠。
4. 流程文件同步（§8）。

### 不包含（Out of Scope）
- 新增 `3→0b` 轉移邊或要求退回時重跑 `plan-verifier` 初審。
- 強制每次退回新建獨立 `v2`/`v3` 計畫檔。
- LLM 語意審核、markdown 結構／章節解析或最小 diff 行數門檻。
- 變更 `completed_tasks` 或 `total_tasks` 的退回行為（若修訂計畫追加任務，仍由主對話另行執行 `wf-state.sh set <檔> total_tasks=<N>`）。
- STAGE 2 內部 retry、STAGE 0b `plan-verifier` 迴圈、STAGE 5 PR review 迴圈。
- `brainstorm` / `architecture` 文件回寫（留待 STAGE 6 `gen-sync-docs-by-branchs`）。
- 變更任何 `.claude/agents/*.md` 或 `.agents/agents/*.yaml`（本閘門完全屬主對話編排與 `wf-state.sh` 職責）。

---

## 6. 破壞性分析

| 受影響對象 | 影響 | 處置 |
|:---|:---|:---|
| `.claude/hooks/tests/test_wf_state_rework_verdict.sh`、`test_wf_state_done_reentry.sh`、`test_wf_state_total_tasks.sh` | 三支測試全程維持 `plan: null` | `plan == null` 完全豁免，**零修改全綠** |
| 其他 `.claude/hooks/tests/` 測試（`test_dangerous_bash.sh`、`test_project_settings_hooks.sh`、`test_retro_skill.sh`、`test_wf_dev_log.sh`、`test_worktree_freeze.sh`、`test_delegate_cwd_logic.py`） | 不受影響（注意 `test_retro_skill.sh` 僅檢查 `SKILL.md` 含 `/retro`，不衝突） | 驗收時全數執行確認 |
| 進行中、已停在 STAGE 3 的舊 v1 state 檔（有 `plan`、無 `plan_sha256`） | 缺 `plan_sha256` 視為 `null` | `get` 校驗通過；`3→2` 驗證檔案存在非空後放行（D5），不卡死既有流程；下次進 3 自動建立基準 |
| 進行中、處於 STAGE 2 且設了不存在的假 `plan` 路徑的 state 檔 | 執行 `advance 3` 時會被 D4 擋下 | 屬本意：立即暴露遺漏搬移或錯誤路徑；若實質無計畫可先 `set plan=null` |
| `issue-id` 路徑 / `quick` 模式 / 未綁 `plan` 的 `jump` 流程 | `state.plan == null` | 完全豁免，行為零變化 |
| 同時欠缺 `sha256sum` 與 `shasum` 的極簡環境 | 僅於 `state.plan != null` 且進出 STAGE 3 時觸發 `die` | 錯誤訊息明確提示安裝任一工具；macOS 與主流 Linux 預設皆內建其一 |
| `wf-guard-stage-check.sh` 等既有 hooks | 不讀取 `plan_sha256` | 無影響 |

---

## 7. 驗收條件（Acceptance Criteria）

以下 AC-1～AC-13 由新增測試 `.claude/hooks/tests/test_wf_state_rework_plan_gate.sh` 以 bash 斷言覆蓋；AC-14 為既有全套測試驗證；AC-15 為文件閉環檢視。

1. **AC-1 `init` 初值與 `set` 白名單保護**：新 `init` 的 state 含 `plan_sha256: null`；`wf-state.sh set <檔> plan_sha256=<任意值>` 必 exit 1；`set <檔> plan=123` 存為字串 `"123"`（`type == "string"`），`set <檔> plan=null` 存為 `null`。
2. **AC-2 進 STAGE 3 自動快照**：sequence 模式設有效 `plan` 檔後 `advance <檔> 3` → exit 0，`.plan_sha256` 等於該檔實際 64 位小寫 SHA-256；`plan: null` 進 3 → `.plan_sha256 == null`（即使先前非 null 亦清空）。
3. **AC-3 進 STAGE 3 缺檔 fail-closed**：`state.plan` 指向不存在的檔案時，sequence `advance <檔> 3` → exit 1，stage 仍為 `"2"`；`init --mode jump --stage 3 --branch <b> --set plan=<不存在檔>` → exit 1 且不殘留 state 檔。
4. **AC-4 計畫未變更擋下（`--confirmed` 不可繞過）**：進 3 後未編輯計畫檔，執行 `advance <檔> 2 --reason "R1"` 與 `advance <檔> 2 --reason "R1" --confirmed` 皆 exit 1，stderr 含未更新與修訂指引，state 檔不變（stage 仍 `"3"`、`rework_history` 長度仍 `0`）。
5. **AC-5 原地修訂放行**：原地修改原計畫檔內容後，執行 `advance <檔> 2 --reason "R1"` → exit 0，stage 變 `"2"`、`rework_history` 追加 1 筆；無論修訂發生在 `stage-done 3` 之前或之後皆同。
6. **AC-6 連續兩輪退回重算基準**：首輪修訂退回（`H1 → H2`）後再次 `advance <檔> 3` → `.plan_sha256` 更新為 `H2`；第 2 輪未再修訂直接 `advance <檔> 2 --reason "R2"` → exit 1；再次修訂（`→ H3`）後 → exit 0、`rework_history` 長度為 `2`。
7. **AC-7 換指新計畫檔（有改過 vs 零修改複製）**：
   - 在 STAGE 3 複製原計畫檔（內容完全相同）並 `set plan=<copy>` → `advance 2 --reason "R"` 必 exit 1。
   - 在 STAGE 3 建立含實質不同內容之新計畫檔並 `set plan=<new>` → `advance 2 --reason "R"` 必 exit 0；之後進 3 時 `.plan_sha256` 更新為 `<new>` 的雜湊。
8. **AC-8 缺檔／空檔／純空白檔拒絕**：STAGE 3 內將 `state.plan` 檔案刪除、清空為 0 bytes、或僅寫入空白換行（即使雜湊已異於基準），`advance <檔> 2 --reason "R" --confirmed` 皆 exit 1，stage 仍 `"3"`。
9. **AC-9 `plan == null` 豁免**：`state.plan == null`（sequence 與 jump 皆測）時，`advance <檔> 2 --reason "R1"` 不檢查計畫檔直接 exit 0。
10. **AC-10 達退回上限與計畫閘門互動順序**：已完成 2 次退回（`rework_history` 長度 2）且第 3 輪尚未修訂計畫時：
    - `advance <檔> 2 --reason "R3"`（未帶 `--confirmed`）→ exit 1，stderr 顯示退回上限與歷史理由（先問人，不先報計畫未更新）。
    - `advance <檔> 2 --reason "R3" --confirmed`（已確認但仍未改計畫）→ exit 1，stderr 報計畫未更新（`--confirmed` 不可繞過），`rework_history` 長度仍為 `2`。
    - 修訂計畫後再執行 `advance <檔> 2 --reason "R3" --confirmed` → exit 0，`rework_history` 長度為 `3`。
11. **AC-11 舊檔相容、STAGE 3 首次綁定與壞值校驗**：
    - `jq 'del(.plan_sha256)'` 模擬無 `plan_sha256` 舊檔停在 STAGE 3 且 `plan` 指向有效非空檔 → `get` exit 0，`advance 2 --reason "R1"` exit 0；之後進 3 即補上有效 `plan_sha256`。
    - `init --mode jump --stage 3 --branch <b>`（`plan: null`）後於 STAGE 3 執行 `set plan=<有效非空檔>` → `advance 2 --reason "R1"` exit 0。
    - `init --mode jump --stage 3 --branch <b> --set plan=<有效檔>` → 即時寫入 `plan_sha256`，未改計畫直接 `advance 2 --reason "R1"` 必 exit 1。
    - 直接寫入 `plan_sha256: "not-a-sha"`、含換行壞值（`"bad\n<64-hex>"`／`"<64-hex>\n"`）或 `plan: 123` → `get` exit 1。
12. **AC-12 跨工作目錄錨定驗證**：建立模擬結構 `<tmp_wt>/.claude/workflow-state/<slug>.json` 與 `<tmp_wt>/docs/plans/p.md`，以及另一個目錄 `<tmp_main>/docs/plans/p.md`（內容不同）；於 `<tmp_main>` 為 `$PWD` 時操作 `<tmp_wt>/.claude/workflow-state/<slug>.json`，確認快照與比對皆以 `<tmp_wt>/docs/plans/p.md` 為準，不被 `<tmp_main>` 的同名檔干擾。
13. **AC-13 跨平台 SHA-256 fallback**：透過暫時 `PATH` 隔離（僅留 `shasum` 隱藏 `sha256sum`；以及兩者皆隱藏）驗證 fallback 正常產出相同雜湊，兩者皆缺時明確 `die`（exit 1）。
14. **AC-14 既有測試零修改全綠**：`.claude/hooks/tests/` 下所有既有測試（含 `test_wf_state_rework_verdict.sh`、`test_wf_state_done_reentry.sh`、`test_wf_state_total_tasks.sh`、`test_dangerous_bash.sh`、`test_project_settings_hooks.sh`、`test_retro_skill.sh`、`test_wf_dev_log.sh`、`test_worktree_freeze.sh`、`test_delegate_cwd_logic.py`）均零修改 exit 0。
15. **AC-15 文件鏈路閉環**：§8 所列文件皆已同步，人工檢視確認一致。

---

## 8. 需同步的文件

> 註：`.agents/skills` 為指向 `../.claude/skills` 的 symlink，更新 `.claude/skills/gen-dev-workflow/` 即自動同步兩處。

| 檔案 | 改動 |
|:---|:---|
| `.claude/skills/gen-dev-workflow/scripts/wf-state.sh` | 檔頭註解（第 8 行）與 `usage()`（第 35–39 行）補 `plan_sha256` 快照與 `3→2` 計畫更新閘門說明 |
| `.claude/skills/gen-dev-workflow/SKILL.md` | 編排流程圖 STAGE 3 區塊（L144–146）補「有 `state.plan` 時，退回前須先修訂計畫檔（或 `set plan=<新路徑>`）再 `advance 2 --reason`」；暫停點規則表「審查報告完成後」列（L242）同步補述 |
| `.claude/skills/gen-dev-workflow/references/state-machine.md` | 「STAGE 3 退回與裁決閘門」段（L24–29）補 `plan_sha256` 快照與 `3→2` 計畫更新硬閘門（含 `plan == null` 豁免、`--confirmed` 不可繞過與 jump 軟約束）；指令表（L43）同步；sequence JSON 範例與欄位說明（L115–145）補 `plan_sha256` |
| `.claude/skills/gen-dev-workflow/references/command-cheatsheet.md` | 啟動完整流程 STAGE 3 `[若 FAIL]` 行（L32）改為「先修訂 `docs/plans/` 計畫檔 → `wf-state.sh advance <檔> 2 --reason "<摘要>"`」；既有 issue id 啟動 `[若 FAIL]` 行（L52）註明 `plan` 為 `null` 時不觸發計畫更新閘門（維持原指令） |
| `.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md` | 「與 STAGE 3 退回的關係」段（L185）補一句：具實作計畫之流程退回前須先更新計畫檔（指向 `state-machine.md`） |

---

## 9. 開放問題（待使用者或 0b 決定）

1. **STAGE 3 退回後主對話修訂原計畫檔的建議格式**：本閘門刻意不做 markdown 語意／章節解析，僅檢查檔案內容變更；是否在 `SKILL.md` 附一句非強制建議（例如在原計畫尾端附加 `## Rework #N（YYYY-MM-DD）` 記錄審查意見與修正項目），以利續接閱讀？**建議**：在 `SKILL.md` / `state-machine.md` 帶一句輕量範例即可，不設格式強制。
2. **退回修訂計畫後是否立即 commit**：STAGE 1 搬移規劃文件後要求當場 commit 以保持乾淨工作區；退回 STAGE 2 前修訂 `docs/plans/` 可與 STAGE 2 修正 commit 一併提交，或在退回前單獨 commit——本閘門採 SHA-256 比對，兩種時機皆完全相容。**建議**：不強制額外獨立 commit，由 STAGE 2 照既有 `gen-commit` 分組提交即可。
