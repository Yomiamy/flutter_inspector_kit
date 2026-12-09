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
