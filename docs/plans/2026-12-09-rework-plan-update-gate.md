# STAGE 3→2 退回強制更新實作計畫閘門 — 實作計畫

> **規格**：[`docs/features/2026-12-09-rework-plan-update-gate.md`](../features/2026-12-09-rework-plan-update-gate.md)
> **日期**：2026-12-09 ｜ **模式**：Sequence ｜ **預估 Effort**：低（`wf-state.sh` 約 55 行增量 + 1 支新 bash 測試 + 4 份流程文件同步）
> **不涉及 Dart 程式碼**：`lib/`、`test/` 零改動，不需跑 `flutter test` / `flutter analyze`；驗收全數以 `bash -n` 與 `.claude/hooks/tests/` 測試為準。
> **修訂（0b 初審 REVISE，第 1 次）**：① T2 驗收指令改以 `計畫更新硬閘門` 檢核 `state-machine.md`、`更新計畫檔` 僅檢核 `SKILL.md` 與 `delegation-and-parallel.md`（修正原本自相矛盾的 grep 目標）；② `validate()` 的 `plan_sha256` 正規由 `^[0-9a-f]{64}$` 收緊為 `\A[0-9a-f]{64}\z`（修正 jq/Oniguruma `^`/`$` 允許含換行壞值之問題），並於 AC-11 補含換行壞值證偽斷言（規格 §3.1 同步更新）；③ `resolve_plan_path()` 改為 `CDPATH='' cd -- "$(dirname "$state_file")" >/dev/null && pwd -P`，且 AC-13 `make_bin_dir()` 改用 `if ...; then ...; fi` 防末項指令缺席觸發 `set -e`。
> **修訂（0b 初審 REVISE，第 2 次）**：AC-13 `make_bin_dir()` 的 `for cmd in ... "$@"` 改為 `${1:+"$@"}`，修正 macOS `/bin/bash` 3.2 + `set -u` 在無額外參數呼叫（`shift` 後 `$# == 0`）時拋出 `$@: unbound variable` 之問題。
> **修訂（第 2 次複審修補，已獲使用者確認放行進入 STAGE 1）**：針對 bash `$(...)` 子 shell 不繼承 `errexit` 之特性，補齊 3 處顯式錯誤傳遞與輸出形狀斷言：① `resolve_plan_path()` 的 `state_dir="$(...)"` 補 `|| die`；② `sha256_file()` 對 `sha256sum`/`shasum` 補 `|| die` 並驗證 `out` 符合 `^[0-9a-f]{64}$`；③ `hash_plan_file()` 的 `plan_path="$(resolve_plan_path ...)"` 補 `|| return 1`；同步補述於 §2 防呆細節。

---

## 1. 核心判斷

【核心判斷】✅ 值得做：目前 STAGE 3→2 退回只強制單行 `--reason`，修正計畫只存於對話記憶，跨 session 續接或委派 implementer 時容易失真，且 `docs/plans/` 過期會干擾後續 reviewer（含 Ponytail 第五 lens）審查。只需在 state 新增單一平鋪欄位 `plan_sha256` 並於進出 STAGE 3 加入內容雜湊比對，即可在腳本層機械性封住缺口，零額外依賴、零既有測試破壞。

【關鍵洞察】
- **資料結構**：頂層單一平鋪欄位 `plan_sha256`（`null | "<64-hex>"`），不升 `schema_version`、不進 `set` 白名單，**唯一寫入者**為「進入 STAGE 3」（`advance … 3` 與 `init --stage 3`）。不另存 `plan_baseline_path`——一旦要求內容雜湊必須異於基準，「原地修訂」與「換指含實質更新之新計畫檔」走同一條 `cur_sha != plan_sha256` 不變式，零修改複製檔（`cp v1.md v2.md`）亦天然被擋，完全消除特殊分支。
- **可消滅的複雜度**：換指新計畫檔複用既有 `set plan=<新路徑>`，不替 `advance` 新增 `--plan` 旗標；跨平台雜湊改採純 bash 參數展開 `${out%%[[:space:]]*}` 搭配 stdin 重導向（`< "$path"`），省掉 `awk` 子程序且完全避開檔名特殊字元；相對路徑錨定以 POSIX `CDPATH='' cd -- "$(dirname "$1")" >/dev/null && pwd -P` 偵測 `*/.claude/workflow-state` 後綴，零 `git` 依賴且不需 GNU `realpath`／`readlink -f`。
- **最大破壞風險**：① 進行中已停在 STAGE 3 的舊 v1 state 檔無 `plan_sha256`——以「缺席等同 `null`，驗證檔案存在非空後放行、下次進 3 補建基準」保住向後相容；② 既有 3 支 `wf-state` 測試全程維持 `plan: null`，完全命中豁免路徑，零修改全綠。

---

## 2. 實作方向與 Trade-off

| 方向 | 作法 | 優點 | 缺點 | 結論 |
|:---|:---|:---|:---|:---|
| **A. `wf-state.sh` 內聯 4 個短函式 + `init`/`advance` 接線**（採用） | 新增 `resolve_plan_path`、`sha256_file`、`hash_plan_file`、`check_plan_updated`（各 ≤ 18 行、縮排 ≤ 2 層）；進入 STAGE 3 快照 `plan_sha256`，`check_rework` 尾端呼叫 `check_plan_updated` | 所有狀態機守衛仍集中於 `wf-state.sh` 單一真相來源；單次 `atomic_write`；不新增 CLI 子指令或旗標 | `wf-state.sh` 增加約 55 行 | ✅ |
| B. 巢狀 `plan_snapshot: {path, sha256}` + `advance --plan <p>` | 另存基準路徑並為 `advance` 新增換檔旗標 | 介面看似顯式 | 允許「路徑不同但內容相同」開出 `cp` 繞過洞；不允許則 `path` 冗餘；`--plan` 重複既有 `set plan=`（規格 D1、D2 已否決） | ❌ |
| C. 以 `git diff` 或檔案 `mtime` 判斷變更 | 不存 `plan_sha256`，退回時跑 `git diff` 或比較 `mtime` | 不加 state 欄位 | `wf-state.sh` 原零 `git` 依賴且提前 commit 會誤擋；`mtime` 可被 `touch` 偽造且受 1 秒精度限制（規格 D3 已否決） | ❌ |

關鍵 bash 實作防呆細節：
- **防 `SC2155` 與 `$(...)` 不繼承 `errexit` 吞錯**：所有呼叫 `die` 函式的命令替換（`plan_path="$(resolve_plan_path ...)"`、`cur_sha="$(sha256_file ...)"`、`init_sha="$(hash_plan_file ...)"`）一律先獨立一行宣告 `local`，絕不寫成 `local x="$(...)"`；同時因 bash（含 macOS 3.2）在 `$(...)` 子 shell 內不繼承外層 `errexit`（須 `shopt -s inherit_errexit`，bash 4.4+ 才有），凡會被外層以 `$(...)` 呼叫的輔助函式（`resolve_plan_path`、`sha256_file`、`hash_plan_file`）內部之命令替換一律顯式加上 `|| return 1` 或 `|| die` 傳遞錯誤，確保失敗立即中止且不殘留半套狀態。
- **`init` 失敗零殘檔**：`init --stage 3` 的 `hash_plan_file` 位於 `claim_new "$f"` 與 `trap 'rm -f "$f"' EXIT` 之後、`atomic_write` 與 `trap - EXIT` 之前；若缺檔或空字串觸發 `die`，`EXIT` trap 自動刪除 0-byte 佔位檔。
- **空字串 `plan: ""` 顯式拒絕**：`set plan=` 會將 `.plan` 設為 `""`（非 `null`）。`jq -e '.plan != null'` 視為「有綁定」，進 `resolve_plan_path` 第一行即以 `[ -n "${plan//[[:space:]]/}" ] || die` 擋下，避免拼成 `<root>/` 誤指向目錄或輸出怪異訊息。
- **POSIX 規範目錄**：使用 `state_dir="$(CDPATH='' cd -- "$(dirname "$state_file")" >/dev/null && pwd -P)"`，消除 `CDPATH` 輸出多行與 `-` 開頭路徑段風險，在 macOS BSD 與精簡 Linux（無 GNU `realpath`／`readlink -f`）皆成立；且 `init` 在 `claim_new`、`advance` 在 `validate` 之後呼叫，保證 `$(dirname "$state_file")` 必然存在。
- **`check_rework` 維持在 `if ...; then ... fi` 內呼叫**：沿用 `wf-state.sh:380-382` 既有寫法（非 `&&` 串列），保留函式內部的 `errexit` 語意。

---

## 3. 資料結構與資料流

### 3.1 欄位（`schema_version` 維持 1）

| 欄位 | 型別 | `init` 初值 | 唯一寫入者 | 讀取者 |
|:---|:---|:---|:---|:---|
| `plan`（既有，補型別校驗） | `null` \| string | `null` | `set`（非 `null` 一律存為字串） | `init --stage 3`、`advance … 3`、`check_plan_updated`、implementer／reviewer |
| `plan_sha256`（新增） | `null` \| string（`\A[0-9a-f]{64}\z`） | `null`（`init --stage 3` 且 `plan != null` 時即時計算） | **僅**進入 STAGE 3（`advance … 3` 與 `init --stage 3`） | `check_plan_updated` |

- 舊檔缺席 `plan_sha256`：`validate()` 以 `.plan_sha256 == null or (...)` 判定（jq 中缺席鍵即 `null`），向後相容；`check_plan_updated` 讀取 `.plan_sha256 // ""`，為空字串時驗證檔案存在非空即放行。
- `plan_sha256` 不進 `apply_sets()` 白名單，任何 `set plan_sha256=...` 皆 `die`。

### 3.2 `init` 與 `advance` 檢核資料流（任一 `die` 即不寫檔／自動清佔位檔）

```text
[init]
  claim_new "$f" + trap 'rm -f "$f"' EXIT
    → 組初始 JSON（含 plan_sha256: null）
    → apply_sets（plan 非 null 一律存字串）
    → 若 stage == "3" 且 .plan != null：
        hash_plan_file "$f" "$plan"   （空字串／缺檔／不可讀／缺 sha 工具 → die，trap 清佔位檔）
        寫入 .plan_sha256
    → atomic_write "$f" + trap - EXIT

[advance <檔> <next>]
  解析旗標 → validate → awaiting 棘輪 → sequence legal_transition → --reason 誤用檢核
    ├─ 若 cur == "3" && next == "2"（所有模式）→ check_rework：
    │    1. --reason 非空白（硬閘門）
    │    2. rework_history 長度 ≥ REWORK_CAP(2) 且無 --confirmed → die 列歷史（先問人）
    │    3. check_plan_updated（硬閘門，--confirmed 不可繞過）：
    │         · .plan == null → 豁免放行
    │         · resolve_plan_path（空字串 → die；*/.claude/workflow-state → 錨定父目錄，否則 $PWD）
    │         · [ -f ] && [ -r ] 失敗 → die
    │         · grep -q '[^[:space:]]' 失敗 → die（拒空檔／純空白）
    │         · baseline = .plan_sha256 // ""；為空 → 放行（舊檔相容／stage 3 首次綁定）
    │         · sha256_file == baseline → die（未更新，拒原地未改與零修改複製）
    ├─ 若 sequence && cur == "3" && next == "4" → check_verdict（既有）
    ├─ 若 sequence && next == "3" → total_tasks 閘門（既有）
    ├─ 若 next == "3"（所有模式）：
    │    · .plan != null → plan_sha = hash_plan_file "$f" "$plan"（空字串／缺檔 → die）
    │    · .plan == null → plan_sha = ""（jq 寫回 null）
    └─ 單次 jq + atomic_write：
         · stage / awaiting_confirmation / interrupted_by（既有）
         · next == "3" → 清空 review_verdict / review_concerns，寫入 plan_sha256
         · rework → 追加 rework_history（plan_sha256 保持不動）
```

---

## 4. 開放問題裁決（採納規格 §9 兩項建議）

| # | 規格 §9 問題 | 裁決 | 落地處 |
|:-:|:---|:---|:---|
| 1 | STAGE 3 退回修訂原計畫檔的建議格式 | **採納建議**：在 `state-machine.md` 與 `command-cheatsheet.md` 附一句非強制範例（於原計畫檔尾附加 `## Rework #N（YYYY-MM-DD）` 記錄審查意見與修正項目），腳本不做格式或章節解析 | T2 |
| 2 | 退回前修訂計畫是否要求獨立 commit | **採納建議**：不強制額外獨立 commit（SHA-256 閘門對退回前 commit 或併入 STAGE 2 照 `gen-commit` 提交皆完全相容），於 `state-machine.md` 欄位說明明註 | T2 |

---

## 5. 檔案異動清單

| # | 檔案 | 動作 | 任務 |
|:-:|:---|:---|:-:|
| 1 | `.claude/skills/gen-dev-workflow/scripts/wf-state.sh` | 修改：檔頭註解、`usage()`、`validate()`、`apply_sets()`、4 個新函式（`resolve_plan_path`／`sha256_file`／`hash_plan_file`／`check_plan_updated`）、`check_rework()`、`init`、`advance` | T1 |
| 2 | `.claude/hooks/tests/test_wf_state_rework_plan_gate.sh` | 新增（mode `100755`），完整覆蓋 AC-1～AC-13 | T1 |
| 3 | `.claude/skills/gen-dev-workflow/SKILL.md` | 修改：STAGE 3 流程圖（L143–146）、暫停點規則表（L242）、暫停粒度跨 level 例外（L264） | T2 |
| 4 | `.claude/skills/gen-dev-workflow/references/state-machine.md` | 修改：guard 清單（L24–29）、指令表（L36、L43）、sequence JSON 範例（L122 後）與欄位說明（L140–145） | T2 |
| 5 | `.claude/skills/gen-dev-workflow/references/command-cheatsheet.md` | 修改：完整流程 STAGE 3 `[若 FAIL]` 行（L32）、既有 issue id 啟動 `[若 FAIL]` 行（L52） | T2 |
| 6 | `.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md` | 修改：「與 STAGE 3 退回的關係」段（L185）補計畫更新閘門一句 | T2 |

**明確不需修改清單**：
- `.agents/skills`：為指向 `../.claude/skills` 的 symlink，更新 `.claude/skills/gen-dev-workflow/` 即自動同步，無額外鏡像檔。
- `.claude/agents/*.md`、`.agents/agents/*.yaml`：`reviewer` 不寫 state 不改計畫、`implementer` 照常讀主對話給的計畫檔，本閘門全屬主對話與 `wf-state.sh` 職責。
- `.claude/hooks/tests/test_wf_state_rework_verdict.sh`、`test_wf_state_done_reentry.sh`、`test_wf_state_total_tasks.sh`：三支既有測試全程 `plan: null`，完全豁免，**零修改**。
- `.claude/hooks/wf-guard-stage-check.sh` 等既有 hooks：不讀 `plan_sha256`，不受影響。
- `docs/brainstorm/2026-11-09-workflow-brainstorm.md`：留待 STAGE 6 `gen-sync-docs-by-branchs` 回寫。

---

## 6. 任務拆分

`total_tasks=2`

| 任務 | 複雜度等級 | 寫入路徑（scope） | 可否並行 |
|:---|:---|:---|:---|
| **T1** `wf-state.sh` 計畫更新閘門 + 單元測試（TDD） | `[標準]` | `.claude/skills/gen-dev-workflow/scripts/wf-state.sh`、`.claude/hooks/tests/test_wf_state_rework_plan_gate.sh` | 🟢 與 T2 寫入路徑完全不重疊 |
| **T2** workflow 流程文件同步 | `[標準]`（`SKILL.md` 流程圖須精確對齊 49 欄框線） | `.claude/skills/gen-dev-workflow/SKILL.md`、`.claude/skills/gen-dev-workflow/references/state-machine.md`、`.claude/skills/gen-dev-workflow/references/command-cheatsheet.md`、`.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md` | 🟢 與 T1 寫入路徑完全不重疊 |

兩任務寫入路徑完全不重疊，且 T2 文件段落已於本計畫定稿、不引用 T1 錯誤訊息字面，**可同批並行派發**。

**並行驗收規則**（兩任務共用同一 worktree；implementer 先 commit 才交 verifier，不可用 `git status` 判定）：

```bash
BASE="$(git merge-base HEAD origin/main)"
{ git diff --name-only "$BASE" -- <本任務路徑…>; git ls-files --others --exclude-standard -- <本任務路徑…>; } | sort -u
```

- **範圍檢查**：上述輸出必須**恰好**等於本任務檔案清單（不多不少）。
- **越界檢查**：不帶路徑參數跑全量清單，不得出現 §5 清單（6 檔）與 STAGE 1 帶入之 spec / plan 以外的檔案；同批另一任務的檔案出現於全量清單屬正常。

---

### Task 1：`wf-state.sh` `plan_sha256` 快照與 STAGE 3→2 計畫更新閘門（TDD）`[標準]`

**寫入**：
- `.claude/skills/gen-dev-workflow/scripts/wf-state.sh`
- `.claude/hooks/tests/test_wf_state_rework_plan_gate.sh`（新增，mode `100755`）

#### 步驟 1.1（紅）：建立新測試檔

建立 `.claude/hooks/tests/test_wf_state_rework_plan_gate.sh`，完整內容如下：

```bash
#!/usr/bin/env bash
set -euo pipefail

# STAGE 3→2 退回強制更新實作計畫閘門（plan_sha256）。
# 規格：docs/features/2026-12-09-rework-plan-update-gate.md §7 AC-1～AC-13

REPO_ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
WF_STATE="$REPO_ROOT/.claude/skills/gen-dev-workflow/scripts/wf-state.sh"
BASH_BIN="$(command -v bash)"

TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT
export WF_STATE_DIR="$TEMP_DIR"

fail() { echo "FAIL: $*" >&2; exit 1; }

q() { "$WF_STATE" get "$1" | jq -r "$2"; }
expect() { [ "$(q "$1" "$2")" = "$3" ] || fail "$2 預期 '$3'，實得 '$(q "$1" "$2")'"; }

# must_fail <指令...>：斷言 exit≠0；輸出存入 $ERR 供 has 比對
must_fail() {
  set +e
  ERR="$("$@" 2>&1)"
  local code=$?
  set -e
  [ "$code" -ne 0 ] || fail "應失敗卻成功：$*"
}
has() { [[ "$ERR" == *"$1"* ]] || fail "輸出缺少 '$1'：$ERR"; }

# 直接改寫 state 檔（模擬舊檔／壞檔），刻意繞過 wf-state.sh
rewrite() { jq "$2" "$1" >"$1.tmp" && mv "$1.tmp" "$1"; }

# 獨立計算對照用 SHA-256（純 64 位小寫 hex）
expected_sha() {
  local out
  if command -v sha256sum >/dev/null 2>&1; then
    out="$(sha256sum < "$1")"
  else
    out="$(shasum -a 256 < "$1")"
  fi
  printf '%s\n' "${out%%[[:space:]]*}"
}

# 建立停在 STAGE 2 且綁定指定 plan 路徑（傳 "null" 表示不綁）之 sequence state
new_stage2() {
  local branch="$1" plan_path="${2:-null}" level="${3:-strict}" pending state
  pending="$("$WF_STATE" init --pause-level "$level")"
  if [ "$plan_path" != "null" ]; then
    "$WF_STATE" set "$pending" "plan=$plan_path"
  fi
  "$WF_STATE" advance "$pending" 0b --confirmed >/dev/null
  "$WF_STATE" advance "$pending" 1 --confirmed >/dev/null
  state="$("$WF_STATE" promote "$pending" --branch "$branch" --dest "$TEMP_DIR")"
  "$WF_STATE" advance "$state" 2 --confirmed >/dev/null
  expect "$state" '.stage' 2   # $(...) 不繼承 errexit，前置步驟失敗要在這裡顯式擋下
  echo "$state"
}

# 建立停在 STAGE 3 的 sequence state
new_stage3() {
  local branch="$1" plan_path="${2:-null}" level="${3:-strict}" state
  state="$(new_stage2 "$branch" "$plan_path" "$level")"
  "$WF_STATE" advance "$state" 3 --confirmed >/dev/null
  expect "$state" '.stage' 3
  echo "$state"
}

echo "=== AC-1: init 初值與 set 白名單／plan 字串保護 ==="
P1="$("$WF_STATE" init)"
"$WF_STATE" get "$P1" | jq -e 'has("plan_sha256") and .plan_sha256 == null' >/dev/null \
  || fail "init 未帶 plan_sha256: null"
must_fail "$WF_STATE" set "$P1" plan_sha256="$(printf '0%.0s' {1..64})"
"$WF_STATE" set "$P1" plan=123
expect "$P1" '.plan | type' string
expect "$P1" '.plan' 123
"$WF_STATE" set "$P1" plan=null
expect "$P1" '.plan' null
echo "PASS"

echo "=== AC-2: 進 STAGE 3 自動快照；plan: null 清空 ==="
PLAN2="$TEMP_DIR/plan2.md"
printf '# Plan 2 v1\n' > "$PLAN2"
F2="$(new_stage2 t/ac2 "$PLAN2")"
"$WF_STATE" advance "$F2" 3 --confirmed >/dev/null
expect "$F2" '.plan_sha256' "$(expected_sha "$PLAN2")"
# 退回前更新計畫，接著清除 plan=null 再進 3，確認舊 plan_sha256 被清空為 null
printf '# Plan 2 v2\n' > "$PLAN2"
"$WF_STATE" advance "$F2" 2 --reason "R1" >/dev/null
"$WF_STATE" set "$F2" plan=null
"$WF_STATE" advance "$F2" 3 --confirmed >/dev/null
expect "$F2" '.plan_sha256' null
echo "PASS"

echo "=== AC-3: 進 STAGE 3 缺檔／空字串 fail-closed，init 失敗不殘檔 ==="
F3m="$(new_stage2 t/ac3-missing "$TEMP_DIR/does-not-exist.md")"
must_fail "$WF_STATE" advance "$F3m" 3 --confirmed
has "不存在"
expect "$F3m" '.stage' 2

F3e="$(new_stage2 t/ac3-empty)"
"$WF_STATE" set "$F3e" plan=
must_fail "$WF_STATE" advance "$F3e" 3 --confirmed
has "空字串"
expect "$F3e" '.stage' 2

must_fail "$WF_STATE" init --mode jump --stage 3 --branch t/ac3-init-miss --set "plan=$TEMP_DIR/nope.md"
[ ! -e "$TEMP_DIR/t-ac3-init-miss.json" ] || fail "init 失敗殘留 state 檔"

must_fail "$WF_STATE" init --mode jump --stage 3 --branch t/ac3-init-empty --set plan=
[ ! -e "$TEMP_DIR/t-ac3-init-empty.json" ] || fail "init 空字串失敗殘留 state 檔"
echo "PASS"

echo "=== AC-4: 計畫未變更擋下（--confirmed 不可繞過）==="
PLAN4="$TEMP_DIR/plan4.md"
printf '# Plan 4 v1\n' > "$PLAN4"
F4="$(new_stage3 t/ac4 "$PLAN4")"
must_fail "$WF_STATE" advance "$F4" 2 --reason "R1"
has "未更新"
must_fail "$WF_STATE" advance "$F4" 2 --reason "R1" --confirmed
has "未更新"
has "--confirmed"
expect "$F4" '.stage' 3
expect "$F4" '.rework_history | length' 0
echo "PASS"

echo "=== AC-5: 原地修訂放行（stage-done 3 前後皆可）==="
PLAN5A="$TEMP_DIR/plan5a.md"
printf '# Plan 5a v1\n' > "$PLAN5A"
F5A="$(new_stage3 t/ac5-before "$PLAN5A")"
printf '\n## Rework #1\n- fix A\n' >> "$PLAN5A"
"$WF_STATE" stage-done "$F5A" 3 >/dev/null
"$WF_STATE" advance "$F5A" 2 --reason "R1" --confirmed >/dev/null
expect "$F5A" '.stage' 2
expect "$F5A" '.rework_history | length' 1

PLAN5B="$TEMP_DIR/plan5b.md"
printf '# Plan 5b v1\n' > "$PLAN5B"
F5B="$(new_stage3 t/ac5-after "$PLAN5B")"
"$WF_STATE" stage-done "$F5B" 3 >/dev/null
printf '\n## Rework #1\n- fix B\n' >> "$PLAN5B"
"$WF_STATE" advance "$F5B" 2 --reason "R1" --confirmed >/dev/null
expect "$F5B" '.stage' 2
expect "$F5B" '.rework_history | length' 1
echo "PASS"

echo "=== AC-6: 連續兩輪退回重算基準 ==="
PLAN6="$TEMP_DIR/plan6.md"
printf '# Plan 6 v1\n' > "$PLAN6"
F6="$(new_stage3 t/ac6 "$PLAN6" balanced)"
printf '# Plan 6 v2\n' > "$PLAN6"
H6_2="$(expected_sha "$PLAN6")"
"$WF_STATE" advance "$F6" 2 --reason "R1" >/dev/null
"$WF_STATE" advance "$F6" 3 >/dev/null
expect "$F6" '.plan_sha256' "$H6_2"
must_fail "$WF_STATE" advance "$F6" 2 --reason "R2"
has "未更新"
printf '# Plan 6 v3\n' > "$PLAN6"
"$WF_STATE" advance "$F6" 2 --reason "R2" >/dev/null
expect "$F6" '.stage' 2
expect "$F6" '.rework_history | length' 2
echo "PASS"

echo "=== AC-7: 換指新計畫檔（零修改複製擋下、實質新檔放行）==="
PLAN7="$TEMP_DIR/plan7-v1.md"
PLAN7_COPY="$TEMP_DIR/plan7-copy.md"
PLAN7_NEW="$TEMP_DIR/plan7-v2.md"
printf '# Plan 7 v1\n' > "$PLAN7"
F7="$(new_stage3 t/ac7 "$PLAN7" balanced)"
cp "$PLAN7" "$PLAN7_COPY"
"$WF_STATE" set "$F7" "plan=$PLAN7_COPY"
must_fail "$WF_STATE" advance "$F7" 2 --reason "R1"
has "未更新"
expect "$F7" '.stage' 3

printf '# Plan 7 v2 (updated)\n' > "$PLAN7_NEW"
"$WF_STATE" set "$F7" "plan=$PLAN7_NEW"
"$WF_STATE" advance "$F7" 2 --reason "R1" >/dev/null
expect "$F7" '.stage' 2
"$WF_STATE" advance "$F7" 3 >/dev/null
expect "$F7" '.plan_sha256' "$(expected_sha "$PLAN7_NEW")"
echo "PASS"

echo "=== AC-8: 缺檔／空檔／純空白檔／空字串拒絕 ==="
PLAN8="$TEMP_DIR/plan8.md"
printf '# Plan 8 v1\n' > "$PLAN8"
F8="$(new_stage3 t/ac8 "$PLAN8")"

: > "$PLAN8"
must_fail "$WF_STATE" advance "$F8" 2 --reason "R1" --confirmed
has "為空"
expect "$F8" '.stage' 3

printf '   \n\t \n' > "$PLAN8"
must_fail "$WF_STATE" advance "$F8" 2 --reason "R1" --confirmed
has "為空"
expect "$F8" '.stage' 3

rm -f "$PLAN8"
must_fail "$WF_STATE" advance "$F8" 2 --reason "R1" --confirmed
has "不存在"
expect "$F8" '.stage' 3

"$WF_STATE" set "$F8" plan=
must_fail "$WF_STATE" advance "$F8" 2 --reason "R1" --confirmed
has "空字串"
expect "$F8" '.stage' 3
echo "PASS"

echo "=== AC-9: plan == null 豁免（sequence 與 jump）==="
F9s="$(new_stage3 t/ac9-seq null)"
"$WF_STATE" advance "$F9s" 2 --reason "R1" >/dev/null
expect "$F9s" '.stage' 2

F9j="$("$WF_STATE" init --mode jump --stage 3 --branch t/ac9-jump)"
"$WF_STATE" advance "$F9j" 2 --reason "R1" >/dev/null
expect "$F9j" '.stage' 2
echo "PASS"

echo "=== AC-10: 退回上限與計畫閘門互動順序 ==="
PLAN10="$TEMP_DIR/plan10.md"
printf '# Plan 10 v1\n' > "$PLAN10"
F10="$(new_stage3 t/ac10 "$PLAN10" autonomous)"
for i in 1 2; do
  printf '# Plan 10 rework %s\n' "$i" >> "$PLAN10"
  "$WF_STATE" advance "$F10" 2 --reason "R$i" >/dev/null
  "$WF_STATE" advance "$F10" 3 >/dev/null
done
# 第 3 次未帶 --confirmed 且未改計畫：應先命中上限問人，而非先報計畫未更新
must_fail "$WF_STATE" advance "$F10" 2 --reason "R3"
has "上限"
has "R1"
has "R2"
expect "$F10" '.rework_history | length' 2
# 帶 --confirmed 但仍未改計畫：命中計畫更新硬閘門
must_fail "$WF_STATE" advance "$F10" 2 --reason "R3" --confirmed
has "未更新"
expect "$F10" '.rework_history | length' 2
# 修訂計畫後帶 --confirmed：放行
printf '# Plan 10 rework 3\n' >> "$PLAN10"
"$WF_STATE" advance "$F10" 2 --reason "R3" --confirmed >/dev/null
expect "$F10" '.rework_history | length' 3
echo "PASS"

echo "=== AC-11: 舊檔相容、STAGE 3 首次綁定、init --stage 3 快照、壞值校驗 ==="
PLAN11="$TEMP_DIR/plan11.md"
printf '# Plan 11 v1\n' > "$PLAN11"
F11old="$(new_stage3 t/ac11-old "$PLAN11")"
rewrite "$F11old" 'del(.plan_sha256)'
"$WF_STATE" get "$F11old" >/dev/null
"$WF_STATE" advance "$F11old" 2 --reason "R1" >/dev/null
expect "$F11old" '.stage' 2
"$WF_STATE" advance "$F11old" 3 >/dev/null
expect "$F11old" '.plan_sha256' "$(expected_sha "$PLAN11")"

F11late="$("$WF_STATE" init --mode jump --stage 3 --branch t/ac11-late)"
"$WF_STATE" set "$F11late" "plan=$PLAN11"
"$WF_STATE" advance "$F11late" 2 --reason "R1" >/dev/null
expect "$F11late" '.stage' 2

F11init="$("$WF_STATE" init --mode jump --stage 3 --branch t/ac11-init --set "plan=$PLAN11")"
expect "$F11init" '.plan_sha256' "$(expected_sha "$PLAN11")"
must_fail "$WF_STATE" advance "$F11init" 2 --reason "R1"
has "未更新"

F11bad1="$(new_stage3 t/ac11-badsha null)"
rewrite "$F11bad1" '.plan_sha256 = "not-a-sha"'
must_fail "$WF_STATE" get "$F11bad1"

F11bad_nl="$(new_stage3 t/ac11-badsha-nl null)"
rewrite "$F11bad_nl" ".plan_sha256 = \"bad\\n$(expected_sha "$PLAN11")\""
must_fail "$WF_STATE" get "$F11bad_nl"
rewrite "$F11bad_nl" ".plan_sha256 = \"$(expected_sha "$PLAN11")\\n\""
must_fail "$WF_STATE" get "$F11bad_nl"

F11bad2="$(new_stage3 t/ac11-badplan null)"
rewrite "$F11bad2" '.plan = 123'
must_fail "$WF_STATE" get "$F11bad2"
echo "PASS"

echo "=== AC-12: 跨工作目錄錨定（worktree state 不受主 repo 同名檔干擾）==="
WT_ROOT="$TEMP_DIR/wt-sim"
MAIN_ROOT="$TEMP_DIR/main-sim"
mkdir -p "$WT_ROOT/.claude/workflow-state" "$WT_ROOT/docs/plans" "$MAIN_ROOT/docs/plans"
printf '# Worktree plan v1\n' > "$WT_ROOT/docs/plans/p.md"
printf '# Main repo DIFFERENT copy\n' > "$MAIN_ROOT/docs/plans/p.md"
WT_SHA1="$(expected_sha "$WT_ROOT/docs/plans/p.md")"
(
  cd "$MAIN_ROOT"
  export WF_STATE_DIR="$WT_ROOT/.claude/workflow-state"
  WSTATE="$("$WF_STATE" init --mode jump --stage 3 --branch t/ac12 --set plan=docs/plans/p.md)"
  expect "$WSTATE" '.plan_sha256' "$WT_SHA1"
  # 即使 MAIN_ROOT 的同名檔內容不同，未修改 WT_ROOT 計畫仍必被拒
  must_fail "$WF_STATE" advance "$WSTATE" 2 --reason "R1"
  has "未更新"
  # 修改 WT_ROOT 計畫後，仍在 MAIN_ROOT 呼叫仍可精準放行
  printf '# Worktree plan v2\n' > "$WT_ROOT/docs/plans/p.md"
  "$WF_STATE" advance "$WSTATE" 2 --reason "R1" >/dev/null
  expect "$WSTATE" '.stage' 2
)
echo "PASS"

echo "=== AC-13: 跨平台 SHA-256 fallback 與缺工具報錯 ==="
make_bin_dir() {
  local dest="$1"; shift
  mkdir -p "$dest"
  local cmd p
  for cmd in bash env jq dirname mkdir mktemp mv rm cat date od tr grep find ${1:+"$@"}; do
    p="$(command -v "$cmd" 2>/dev/null || true)"
    if [ -n "$p" ]; then
      ln -sf "$p" "$dest/$cmd"
    fi
  done
}

PLAN13="$TEMP_DIR/plan13.md"
printf '# Plan 13 v1\n' > "$PLAN13"
SHA13="$(expected_sha "$PLAN13")"

if command -v shasum >/dev/null 2>&1; then
  BIN_SHASUM="$TEMP_DIR/bin-shasum-only"
  make_bin_dir "$BIN_SHASUM" shasum perl
  F13a="$(new_stage2 t/ac13-shasum "$PLAN13")"
  env PATH="$BIN_SHASUM" "$BASH_BIN" "$WF_STATE" advance "$F13a" 3 --confirmed >/dev/null
  expect "$F13a" '.plan_sha256' "$SHA13"
fi

BIN_NOSHA="$TEMP_DIR/bin-no-sha"
make_bin_dir "$BIN_NOSHA"
F13b="$(new_stage2 t/ac13-nosha "$PLAN13")"
must_fail env PATH="$BIN_NOSHA" "$BASH_BIN" "$WF_STATE" advance "$F13b" 3 --confirmed
has "sha256sum"
expect "$F13b" '.stage' 2

F13null="$(new_stage3 t/ac13-null null)"
env PATH="$BIN_NOSHA" "$BASH_BIN" "$WF_STATE" advance "$F13null" 2 --reason "R1" >/dev/null
expect "$F13null" '.stage' 2
echo "PASS"

echo "ALL TESTS PASSED!"
```

執行確認紅燈：

```bash
chmod +x .claude/hooks/tests/test_wf_state_rework_plan_gate.sh
bash .claude/hooks/tests/test_wf_state_rework_plan_gate.sh
```

**預期**：exit 1，stderr 出現 `FAIL: init 未帶 plan_sha256: null`。

#### 步驟 1.2（綠）：修改 `.claude/skills/gen-dev-workflow/scripts/wf-state.sh`（8 處）

**(a) 檔頭 guard 說明**（L8）改為：

```bash
#   4. STAGE 3：3→2 退回（所有模式）須附理由、達上限須 --confirmed、有 plan 時須先更新計畫；sequence 3→4 須有合法審查裁決
```

**(b) `usage()`**（L28–29 與 L35–39）：

```text
  wf-state.sh set <檔> k=v [k=v ...]      更新欄位（不可改 stage/awaiting_confirmation/rework_history/plan_sha256）
      review_verdict=PASS|CONCERNS|FAIL；review_concerns=<未結案項 markdown>（CONCERNS 必填）
```

```text
  wf-state.sh advance <檔> <next> [--confirmed] [--reason <s>]
      推進 stage。等待確認中且未帶 --confirmed → 拒絕；sequence 模式非法轉移 → 拒絕
      3→2 退回（所有模式）：--reason 必填並記入 rework_history；已退回 ≥2 次須 --confirmed；
        state.plan 非空時須先更新計畫檔（--confirmed 不可繞過）
      sequence 3→4：review_verdict 須為 PASS（無未結案項）或 CONCERNS（有未結案項）
      進入 stage 3（含 init --stage 3）一律清空 review_verdict / review_concerns，並快照 plan_sha256
```

**(c) `validate()`**（L68 之後、`awaiting_confirmation` 之前插入 2 行）：

```jq
    (.plan == null or (.plan | type == "string")) and
    (.plan_sha256 == null or (.plan_sha256 | type == "string" and test("\\A[0-9a-f]{64}\\z"))) and
```

**(d) `apply_sets()`**（L193–198 替換為）：

```bash
    # review_concerns 與 plan 一律存成字串（避免純數字如 42/123 被 jq_val 轉成 number）；null 仍代表清空
    if { [ "$k" = review_concerns ] || [ "$k" = plan ]; } && [ "$v" != null ]; then
      json="$(echo "$json" | jq --arg k "$k" --arg v "$v" '.[$k] = $v')"
    else
      json="$(echo "$json" | jq --arg k "$k" --argjson v "$(jq_val "$v")" '.[$k] = $v')"
    fi
```

（`plan_sha256` 不進 `case "$k"` 白名單，自然命中 `*) die`。）

**(e) 新增 4 個短函式**（插在 `apply_sets()` 之後、`check_rework()` 之前；每個函式皆 ≤ 18 行、縮排 ≤ 2 層）：

```bash
# resolve_plan_path <state-file> <plan>  解析計畫檔路徑（不呼叫 git）
# 絕對路徑原樣回傳；相對路徑若 state 檔位於 */.claude/workflow-state 則錨定其父目錄，否則錨定 $PWD
resolve_plan_path() {
  local state_file="$1" plan="$2" state_dir root
  [ -n "${plan//[[:space:]]/}" ] || die "state.plan 為空字串；請設為有效計畫檔路徑，或執行 wf-state.sh set <檔> plan=null 解除綁定"
  case "$plan" in
    /*) printf '%s\n' "$plan"; return 0 ;;
  esac
  state_dir="$(CDPATH='' cd -- "$(dirname "$state_file")" >/dev/null && pwd -P)" \
    || die "無法解析 state 檔所在目錄：${state_file}"
  case "$state_dir" in
    */.claude/workflow-state)
      root="${state_dir%/.claude/workflow-state}"
      printf '%s/%s\n' "$root" "$plan"
      ;;
    *)
      printf '%s/%s\n' "$PWD" "$plan"
      ;;
  esac
}

# sha256_file <路徑>  跨平台計算檔案 SHA-256（64 位小寫 hex）；走 stdin 避開檔名特殊字元
sha256_file() {
  local path="$1" out
  if command -v sha256sum >/dev/null 2>&1; then
    out="$(sha256sum < "$path")" || die "計算 SHA-256 失敗：${path}"
  elif command -v shasum >/dev/null 2>&1; then
    out="$(shasum -a 256 < "$path")" || die "計算 SHA-256 失敗：${path}"
  else
    die "需要 sha256sum 或 shasum 以校驗實作計畫變更（請安裝其中之一）"
  fi
  out="${out%%[[:space:]]*}"
  [[ "$out" =~ ^[0-9a-f]{64}$ ]] || die "計算 SHA-256 失敗（輸出異常）：${path}"
  printf '%s\n' "$out"
}

# hash_plan_file <state-file> <plan>  驗證計畫檔存在可讀，回傳 64 位小寫 SHA-256
hash_plan_file() {
  local plan_path
  plan_path="$(resolve_plan_path "$1" "$2")" || return 1
  if [ ! -f "$plan_path" ] || [ ! -r "$plan_path" ]; then
    die "state.plan 指向的計畫檔不存在或無法讀取：${plan_path}（目前工作目錄：${PWD}）"
  fi
  sha256_file "$plan_path"
}

# check_plan_updated <檔>  3→2 計畫更新硬閘門（--confirmed 不可繞過）
check_plan_updated() {
  local f="$1" plan plan_path baseline cur_sha
  jq -e '.plan != null' "$f" >/dev/null 2>&1 || return 0
  plan="$(jq -r '.plan' "$f")"
  plan_path="$(resolve_plan_path "$f" "$plan")"
  if [ ! -f "$plan_path" ] || [ ! -r "$plan_path" ]; then
    die "state.plan 指向的計畫檔不存在或無法讀取：${plan_path}（目前工作目錄：${PWD}）"
  fi
  grep -q '[^[:space:]]' "$plan_path" \
    || die "實作計畫檔內容為空：${plan_path}；退回前請寫入具體修訂計畫（--confirmed 不可覆寫）"
  baseline="$(jq -r '.plan_sha256 // ""' "$f")"
  [ -n "$baseline" ] || return 0
  cur_sha="$(sha256_file "$plan_path")"
  if [ "$cur_sha" = "$baseline" ]; then
    die "實作計畫檔自進入 STAGE 3 以來未更新：${plan}（--confirmed 不可覆寫）。請先原地修訂計畫檔記錄審查意見與修正任務，或新建計畫檔後執行 wf-state.sh set <檔> plan=<新路徑>，再重跑 advance <檔> 2 --reason \"<摘要>\""
  fi
}
```

**(f) `check_rework()`**（L203–211）：在上限檢核之後補呼叫 `check_plan_updated "$1"`：

```bash
# check_rework <檔> <reason> <confirmed>  3→2 退回前置檢查（所有模式）：理由必填；達上限視同暫停點；有 plan 時須先更新計畫
check_rework() {
  [ -n "${2//[[:space:]]/}" ] || die "STAGE 3→2 退回須附理由：advance <檔> 2 --reason \"<摘要>\""
  local n
  n="$(jq '.rework_history // [] | length' "$1")"
  if [ "$n" -ge "$REWORK_CAP" ] && [ "$3" != "true" ]; then
    die "已退回 ${n} 次（上限 ${REWORK_CAP}），本次退回視同暫停點。先向使用者展示以下歷史並取得決定：再修 → 帶 --confirmed 重跑；留案發布 → set review_verdict=CONCERNS review_concerns=\"<項目>\" 後 advance 4 --confirmed；放棄 → 依刪檔規則"$'\n'"$(jq -r '.rework_history[] | "  - \(.at)  \(.reason)"' "$1")"
  fi
  check_plan_updated "$1"
}
```

**(g) `init` 初值與 `--stage 3` 即時快照**（L260–266）：

```bash
      '{schema_version:$sv, workflow_id:$id, stage:$st, mode:$m, spec:null, plan:null,
        plan_sha256:null, branch:$br, issue:null, pr:null, completed_tasks:[], total_tasks:null,
        pause_level:$pl, interrupted_by:null, review_verdict:null, review_concerns:null,
        rework_history:[], awaiting_confirmation:false}')"
    [ ${#sets[@]} -gt 0 ] && json="$(apply_sets "$json" "${sets[@]}")"
    if [ "$stage" = "3" ] && printf '%s\n' "$json" | jq -e '.plan != null' >/dev/null 2>&1; then
      init_plan="$(printf '%s\n' "$json" | jq -r '.plan')"
      init_sha="$(hash_plan_file "$f" "$init_plan")"
      json="$(printf '%s\n' "$json" | jq --arg sha "$init_sha" '.plan_sha256 = $sha')"
    fi
    echo "$json" | atomic_write "$f"
```

**(h) `advance` 進 3 快照與寫入**（L397–402 替換為）：

```bash
    plan_sha=""
    if [ "$next" = "3" ] && jq -e '.plan != null' "$f" >/dev/null 2>&1; then
      plan_val="$(jq -r '.plan' "$f")"
      plan_sha="$(hash_plan_file "$f" "$plan_val")"
    fi
    jq --arg s "$next" --arg r "$reason" --argjson rw "$rework" \
       --arg at "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --arg psha "$plan_sha" '
      .stage = $s | .awaiting_confirmation = false | .interrupted_by = null
      | if $s == "3" then
          .review_verdict = null | .review_concerns = null
          | .plan_sha256 = (if $psha == "" then null else $psha end)
        else . end
      | if $rw then .rework_history = ((.rework_history // []) + [{reason: $r, at: $at}]) else . end
    ' "$f" | atomic_write "$f"
```

#### 步驟 1.3：T1 驗收與回歸

```bash
bash -n .claude/skills/gen-dev-workflow/scripts/wf-state.sh
bash -n .claude/hooks/tests/test_wf_state_rework_plan_gate.sh
bash .claude/hooks/tests/test_wf_state_rework_plan_gate.sh
bash .claude/hooks/tests/test_wf_state_rework_verdict.sh
bash .claude/hooks/tests/test_wf_state_done_reentry.sh
bash .claude/hooks/tests/test_wf_state_total_tasks.sh
git ls-files -s .claude/hooks/tests/test_wf_state_rework_plan_gate.sh   # git add 後確認 100755
BASE="$(git merge-base HEAD origin/main)"
{ git diff --name-only "$BASE" -- .claude/skills/gen-dev-workflow/scripts/wf-state.sh .claude/hooks/tests/; git ls-files --others --exclude-standard -- .claude/skills/gen-dev-workflow/scripts/wf-state.sh .claude/hooks/tests/; } | sort -u
```

**T1 驗收**：`bash -n` 皆過；4 支 `wf-state` 測試全 exit 0（含既有 3 支零修改全綠）；`test_wf_state_rework_plan_gate.sh` 檔案權限為 `100755`；4 個新函式皆 ≤ 2 層縮排且無 `local x="$(...)"` 寫法；`<base>` 比對輸出恰為本任務 2 檔，越界檢查依 §6 並行驗收規則。

---

### Task 2：workflow 流程文件同步 `[標準]`

**寫入**：
- `.claude/skills/gen-dev-workflow/SKILL.md`
- `.claude/skills/gen-dev-workflow/references/state-machine.md`
- `.claude/skills/gen-dev-workflow/references/command-cheatsheet.md`
- `.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md`

#### 步驟 2.1：`.claude/skills/gen-dev-workflow/SKILL.md`（3 處）

1. **編排流程圖 STAGE 3 區塊**（L143–146）替換為（每行內框寬度嚴格對齊 49 欄）：

```text
    │  ┌─ PASS / CONCERNS → advance 4            ─┐   │
    │  └─ FAIL / 使用者要求修正                   │   │
    │      → 有 plan 先修訂 docs/plans/（或 set   │   │
    │        plan=<新檔>），再 advance 2 --reason │   │
    │      → 再回 STAGE 3（清空裁決、重算雜湊）───┘   │
```

2. **暫停點規則表**（L242）「審查報告完成後」列改為：

```markdown
| 審查報告完成後 | 展示完整審查報告（含首行裁決；`rework_history` 非空時一併列出歷次退回的 `at` + `reason`），問「確認繼續發布嗎？或需要修正？」 | `PASS`／`CONCERNS` 且使用者確認 → STAGE 4；`FAIL` 或要求修正 → 有 `state.plan` 時先修訂計畫檔（或 `set plan=<新路徑>`），再 `advance 2 --reason` 退回 STAGE 2 |
```

3. **暫停粒度跨 level 例外**（L264）改為：

```markdown
> **唯一跨 level 的例外：STAGE 3 第 3 次起的退回。** `rework_history` 已有 2 筆時，`advance <檔> 2` 未帶 `--confirmed` 會被腳本拒絕——不看 `pause_level`，`balanced`／`autonomous` 也停。此上限在 sequence 由腳本完整強制；jump 下是軟約束（可被繞過，見 state-machine.md），主對話仍須照此停下。拒絕訊息列出歷次 `at` + `reason`，原樣展示給使用者，由使用者決定：再修（有 `state.plan` 時須先更新計畫檔，確認後帶 `--confirmed` 重跑）、改判 `CONCERNS` 並寫入 `review_concerns` 後推進 STAGE 4，或放棄。沒有其他覆寫旗標；`FAIL` 推進 STAGE 4 與計畫未更新皆不能靠 `--confirmed` 覆寫。
```

#### 步驟 2.2：`.claude/skills/gen-dev-workflow/references/state-machine.md`（4 處）

1. **guard 清單「STAGE 3 退回與裁決閘門」**（L24–29）改為：

```markdown
- **STAGE 3 退回與裁決閘門**（退回規則不分模式；3→4 閘門僅 sequence）：
  - `3→2` 退回（任何模式）須帶 `--reason "<摘要>"`（空白視同未帶），腳本把 `{reason, at}`（`at` 為 UTC ISO 8601）追加到 `rework_history`；`--reason` 用在其他轉移一律拒絕，避免誤以為理由已被記錄。
  - `rework_history` 已有 2 筆時，再退回視同暫停點：未帶 `--confirmed` 即拒絕，**不看 `pause_level`**，拒絕訊息列出歷次理由。`rework_history` 不可 `set`、永不重置。
  - **計畫更新硬閘門（`plan_sha256`）**：進入 STAGE 3（任何模式 `advance <檔> 3` 與 `init --stage 3`）時，若 `state.plan` 非空，腳本會驗證計畫檔存在可讀並快照其 SHA-256 至 `plan_sha256`（缺檔或空字串直接拒絕，防漏搬計畫檔讓閘門失效）；`plan` 為 `null` 則記 `null`。`3→2` 退回在 `state.plan` 非空時，強制驗證計畫檔存在可讀、含非空白內容，且雜湊異於進入 STAGE 3 時的 `plan_sha256`（原地修訂原檔，或新建含實質修訂之檔案後 `set plan=<新路徑>` 皆放行；零修改複製檔被拒；`--confirmed` 不可繞過）。`state.plan == null` 豁免；舊 state 檔缺 `plan_sha256` 或於 STAGE 3 才首次由 `null` 綁定 `plan` 時，驗證檔案存在非空即放行，下次進 3 自動補建基準。第 3 次起退回會先命中上限詢問使用者，確認「再修」後再檢核計畫更新。
  - **強制力範圍**：退回上限與計畫更新閘門只在 sequence 由腳本完整強制。jump 下是**軟約束**——jump 的 `stage-done` 可直接改 stage 標籤、且無轉移表可走 `3→4→2`，都繞得過 `3→2` 這條邊；jump 的價值是理由留痕、計畫同步與正常路徑上的提醒，不是防繞過。
  - sequence 的 `3→4` 須先 `set review_verdict`：放行 ⇔ `PASS` 且 `review_concerns` 為空，或 `CONCERNS` 且 `review_concerns` 非空；`null`、`FAIL`、矛盾組合一律拒絕，`--confirmed` 不可覆寫。jump 不強制（可 `init --stage 4` 直接進 4，閘門形同虛設），但主對話照常寫入裁決供 publisher 使用。
  - 任何模式 `advance <檔> 3` 都清空 `review_verdict`／`review_concerns`（裁決只屬於本輪審查），並依當前 `state.plan` 重算 `plan_sha256`；`rework_history` 不動。
```

2. **指令表**（L36 與 L43）改為：

```markdown
| 欄位更新（spec/plan/issue/pr…） | `wf-state.sh set <檔> k=v`（`stage`、`awaiting_confirmation`、`rework_history`、`plan_sha256` **改不了**，防繞過閘門與棘輪） |
```

```markdown
| STAGE 3 退回 STAGE 2 | 有 `state.plan` 時先修訂計畫檔（如於檔尾附加 `## Rework #N` 記錄審查修正項，或新建計畫檔後 `set plan=<新路徑>`），再執行 `wf-state.sh advance <檔> 2 --reason "<摘要>"`（`stage-done 3` 標了等待確認時須加 `--confirmed`；已退回 2 次後不論 `pause_level` 都須先取得使用者確認並加 `--confirmed`；未更新計畫即使帶 `--confirmed` 仍被拒） |
```

3. **sequence 模式 JSON 範例**（L122 `"plan": ...` 之後插入 1 行）：

```json
  "plan_sha256": null,
```

4. **欄位說明段**（L140–145 改為）：

```markdown
`plan_sha256` / `review_verdict` / `review_concerns` / `rework_history`（STAGE 3 專用；舊檔缺席等同 `null` / `null` / `null` / `[]`）：
- `plan_sha256`：進入本輪 STAGE 3 當下 `state.plan` 的 64 位小寫 SHA-256 雜湊，**僅**於 `advance … 3` 與 `init --stage 3` 寫入（不可 `set`）。`3→2` 退回時用來驗證計畫檔確已修訂；退回後不須為修訂計畫另建獨立 commit，可併入 STAGE 2 依 `gen-commit` 提交（SHA-256 比對對兩種時機皆相容）。修訂建議格式（非強制）：在原計畫檔尾附加 `## Rework #N（YYYY-MM-DD）` 記錄審查意見與修正項目。
- `review_verdict`：本輪審查裁決 `PASS` / `CONCERNS` / `FAIL`，主對話依 reviewer 報告首行 `REVIEW: <V>` 寫入。退回期間（stage 2）保留可見，重新 `advance 3` 才清空。
- `review_concerns`：未結案項 markdown（一行一項）。`CONCERNS` 必填、`PASS` 必空；保留至 STAGE 4 供 publisher 寫進 PR 描述。
- `rework_history`：`[{reason, at}]`，僅 `advance <檔> 2 --reason` 追加。續接 session 與 `/retro` 由此追溯退回次數與理由。
- `set review_concerns=<值>` 與 `set plan=<值>` 一律存成字串（純數字如 `42`、`123` 亦然），僅字面 `null` 代表清空。
```

#### 步驟 2.3：`.claude/skills/gen-dev-workflow/references/command-cheatsheet.md`（2 處）

1. **啟動完整流程 STAGE 3 `[若 FAIL]` 行**（L32）改為：

```text
    → [若 FAIL] 先修訂 docs/plans/ 計畫檔（如於檔尾附加 ## Rework #N，或新建計畫檔後執行 wf-state.sh set <檔> plan=<新路徑>），再 wf-state.sh advance <檔> 2 --reason "<摘要>" 退回 STAGE 2（等待確認中須加 --confirmed；未更新計畫即使帶 --confirmed 仍被拒）；微任務由主進程原地修改並跑測試，其餘任務才派發 Task("implementer", "修正以下問題：<reviewer 回報>")；第 3 次起退回須先取得使用者確認再修訂計畫（見 SKILL.md 暫停粒度）
```

2. **從既有 issue id 啟動 `[若 FAIL]` 行**（L52）改為：

```text
    → [若 FAIL] wf-state.sh advance <檔> 2 --reason "<摘要>" 退回 STAGE 2（本路徑 state.plan 為 null，豁免計畫更新閘門；等待確認中須加 --confirmed）；微任務由主進程原地修改並跑測試，其餘任務才派發 Task("implementer", "修正以下問題：<reviewer 回報>")；第 3 次起退回須使用者確認（見 SKILL.md 暫停粒度）
```

#### 步驟 2.4：`.claude/skills/gen-dev-workflow/references/delegation-and-parallel.md`（1 處）

第 185 行句末追加一句：

```markdown
具實作計畫（`state.plan` 非空）之流程退回前須先更新計畫檔，由 `wf-state.sh` 以內容雜湊強制把關（`--confirmed` 不可繞過，見 [`state-machine.md`](state-machine.md)）。
```

#### 步驟 2.5：T2 驗收

```bash
grep -c "plan_sha256" .claude/skills/gen-dev-workflow/references/state-machine.md
grep -c "計畫更新硬閘門" .claude/skills/gen-dev-workflow/references/state-machine.md
grep -c "修訂" .claude/skills/gen-dev-workflow/SKILL.md .claude/skills/gen-dev-workflow/references/command-cheatsheet.md
grep -c "更新計畫檔" .claude/skills/gen-dev-workflow/SKILL.md .claude/skills/gen-dev-workflow/references/delegation-and-parallel.md
grep -c "豁免計畫更新閘門" .claude/skills/gen-dev-workflow/references/command-cheatsheet.md
bash .claude/hooks/tests/test_retro_skill.sh
BASE="$(git merge-base HEAD origin/main)"
{ git diff --name-only "$BASE" -- .claude/skills/gen-dev-workflow/SKILL.md .claude/skills/gen-dev-workflow/references/; git ls-files --others --exclude-standard -- .claude/skills/gen-dev-workflow/SKILL.md .claude/skills/gen-dev-workflow/references/; } | sort -u
```

**T2 驗收**：上述 `grep -c` 皆 ≥ 1；`test_retro_skill.sh` exit 0（確認 `/retro` 引用未被誤刪）；`<base>` 比對輸出恰為本任務 4 檔；越界檢查依 §6 並行驗收規則；人工目視 `SKILL.md` STAGE 3 流程圖框線未錯位。

---

## 7. 整體驗收（STAGE 2 收尾，非獨立任務）

| AC | 覆蓋方式 |
|:---|:---|
| AC-1～AC-13 | `test_wf_state_rework_plan_gate.sh` 對應 `=== AC-N:` 區段 |
| AC-14 | 下方全部 9 支既有測試零修改 exit 0（基準：2026-12-09 於現有 repo 實跑 9 支全綠） |
| AC-15 | T2 `git diff` 與 `wf-state.sh` `usage()` 人工檢視確認一致 |

完整回歸命令（`.claude/hooks/tests/` 下全部測試）：

```bash
bash -n .claude/skills/gen-dev-workflow/scripts/wf-state.sh
bash -n .claude/hooks/tests/test_wf_state_rework_plan_gate.sh
bash .claude/hooks/tests/test_wf_state_rework_plan_gate.sh
bash .claude/hooks/tests/test_wf_state_rework_verdict.sh
bash .claude/hooks/tests/test_wf_state_done_reentry.sh
bash .claude/hooks/tests/test_wf_state_total_tasks.sh
bash .claude/hooks/tests/test_dangerous_bash.sh
bash .claude/hooks/tests/test_project_settings_hooks.sh
bash .claude/hooks/tests/test_retro_skill.sh
bash .claude/hooks/tests/test_wf_dev_log.sh
bash .claude/hooks/tests/test_worktree_freeze.sh
python3 .claude/hooks/tests/test_delegate_cwd_logic.py
```

---

## 8. 風險與已知限制

| # | 風險／限制 | 處置 |
|:-:|:---|:---|
| R1 | **本流程自身吃到新規則**：T1 落地後，本 feature 自身在 worktree 內從 STAGE 2 進入 STAGE 3 時，會立刻快照 `docs/plans/2026-12-09-rework-plan-update-gate.md` 的 `plan_sha256`；若 STAGE 3 審查退回，主對話必須先更新本計畫檔再 `advance 2` | 屬預期 dogfooding；STAGE 1 須照 `branch-worktree-rules.md` 確實把 spec 與 plan 複製進 worktree 並 commit，否則進 3 即被 D4 擋下 |
| R2 | 進行中、已停在 STAGE 3 的舊 state 檔無 `plan_sha256` | `validate()` 放行缺席鍵；`check_plan_updated` 驗證檔案存在非空即放行，下次 `advance 3` 自動建立基準（不破壞 userspace） |
| R3 | 同時欠缺 `sha256sum` 與 `shasum` 的極簡環境 | 僅於 `state.plan != null` 且進出 STAGE 3 才觸發 `die`，錯誤訊息明示安裝任一工具；`plan == null` 路徑完全不受影響（AC-13 驗證） |
| R4 | jump 模式下的軟約束邊界 | jump 可用 `stage-done` 改標籤或走 `3→4→2` 繞過 `3→2`；已在 `state-machine.md` 明載，與 #255 退回上限一致 |
| R5 | 信任模型（`set plan=null` 或無意義單字元修改） | 沿用 #255 §9 Q1：閘門防遺忘與漂移，不做 LLM 語意審核，也不在 `apply_sets` 加入 stage 相依特例（規格 D8、D9） |
| R6 | 測試 helper 在 `$(...)` 內執行，bash 3.2 不繼承 `errexit` | `new_stage2` / `new_stage3` 結尾均以 `expect "$state" '.stage' ...` 顯式擋下 |

---

## 9. 執行方式

1. **Subagent-driven（建議）**：STAGE 1 建立 Issue 與 worktree（記得依 `branch-worktree-rules.md` 搬入本規格與實作計畫並 commit）後，進入 STAGE 2 設定 `wf-state.sh set <檔> total_tasks=2`；T1、T2 寫入路徑完全不重疊，可**同批並行**派發 2 個 implementer（皆為 `[標準]` tier），各自交由 verifier 依該任務驗收指令與 §6 並行驗收規則完成兩階段驗收；兩任務皆 `PASS` 後，主對話跑 §7 全套 10 支回歸測試（1 支新 + 9 支既有）確認全綠，再推進 STAGE 3。
2. **序列執行（備選）**：先跑 T1 並驗收，再跑 T2 並驗收，最後跑 §7 回歸。
