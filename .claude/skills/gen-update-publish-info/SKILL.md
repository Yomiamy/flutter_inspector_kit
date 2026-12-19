---
name: gen-update-publish-info
description: 當使用者要為已合入 main 的變更發布新版本、更新發版資訊或準備 release tag 時使用。觸發語如「更新版本資訊」、「bump 版號」、「調整版號為 vX.Y.Z 下 tag push」、「release vX.Y.Z」、「gen-update-publish-info vX.Y.Z」。
---

# Gen Update & Publish Info

依使用者指定的新版號，為**已合入 main 的變更**更新版本資訊並打 tag。範圍止於 push tag——**不執行 `flutter pub publish`**（互動認證且不可逆，留給使用者手動）。

## 觸發與輸入

- 輸入格式：`gen-update-publish-info <version>`，例如 `gen-update-publish-info v0.2.4` 或 `0.2.4`。
- 版號由**使用者明確指定**，skill 不自行猜測或從 commit 推導。未提供時，向使用者詢問目標版號。
- 記正規化後的版號：`$VERSION`（純語意版號，如 `0.2.4`）、`$TAG`（如 `v0.2.4`）。
- 記前一發布版本 tag：`$PREV_TAG`（由前置檢查取得，作為計算前後版本差異的基準）。
- 記當前日期：`$DATE`（`YYYYMM` 格式，如 `202607`），用 `date +%Y%m` 取得，作為 release 分支維度。

## 前置檢查（缺一不可）

```bash
git branch --show-current        # 確認所在分支
git status --short               # 工作區必須乾淨；有未 commit 變更先停下問使用者
gh pr view <PR> --json state,mergedAt   # 若變更來自某 PR，確認已 MERGED
git checkout main && git pull --ff-only origin main   # 同步最新 main
git fetch --tags origin          # 同步遠端 tags，失敗即中止
grep "^version:" pubspec.yaml    # 確認當前版號
TAGS=$(git tag -l 'v*')          # 先確認是否已有任何 v* tag（指令失敗即中止）
if [ -n "$TAGS" ]; then
  PREV_TAG=$(git describe --tags --abbrev=0 --match "v*")  # 有既有 v* tag 時直接執行，遇 shallow clone／歷史缺損等錯誤即中止
else
  PREV_TAG=""  # 首次發布尚無任何 v* tag
fi
```

- **變更必須已在 main 上**。若對應 PR 尚未合併，停下告知使用者，不在未合併狀態打 tag。
- 工作區不乾淨 → 停，不要把無關變更混進 release commit。
- 當 `$PREV_TAG` 非空時，須確認 `$PREV_TAG` 與 `pubspec.yaml` 當前版號一致（`v<當前版號>`）；若不一致，代表前一已合併的發布尚未完成打 tag 或存在重疊發版，先補打對應 tag 再啟動本次發布。
- 若 `$PREV_TAG` 為空（首次發布尚無 `v*` tag），改以 `git log --oneline` 與現有 `CHANGELOG.md` 作為對照基準。

## 流程

### 1. 建立 Release Issue（追蹤發布任務）

在建立 release 分支前，必須先在 GitHub 建立一個 Issue 來記錄本次更新任務。

#### 1.1 生成 Issue 描述內容
Issue 內容格式參考 `gen-gh-issue` 的五區段格式（用繁體中文撰寫，但保留必要的英文術語）：

```markdown
## 問題描述 (Problem)
需要發布新版本 $VERSION，將最近合併入 main 的核心變更打包，並更新版本號與說明文件。

## 根本原因（已驗證）(Root cause - verified)
目前的 `pubspec.yaml` 版本為 <舊版>，未包含最新變更，且 `README.md`、`README.zh-TW.md` 及 `CHANGELOG.md` 尚未同步最新 API 變動。

## 修復方案 (Fix)
- **A** `pubspec.yaml`：升級 `version` 至 `$VERSION`。
- **B** `lib/src/version.dart`：更新 `packageVersion` 為 `'$VERSION'`（確保 `FlutterInspector.version` 輸出正確版號）。
- **C** `README.md` & `README.zh-TW.md`：同步最新安裝版號，更新雙語用法說明（特別是 Dio 攔截器變更與新功能對齊），並評估是否需更新功能截圖。
- **D** `CHANGELOG.md`：新增 `$VERSION` 的 Added/Changed/Fixed 異動清單。
- **E** `website/src/`（若專案存在且前一版本至目前版本有官網可見變更）：同步更新雙語產品頁內容（必要時一併更新截圖素材與測試）。

## 排除範圍 (Out of scope)
- 執行 `flutter pub publish`（由使用者後續手動發布）。

## 驗證方式 (Verification)
- `flutter analyze` 確保專案無 warning/error。
- `flutter test` 確保所有單元與 Widget 測試全綠。
- 若本次有異動 `website/` 或 `doc/screenshots/`，執行 `(cd website && npm ci && npm run build && npm test)` 確保靜態網站建置與驗證全綠。
```

#### 1.2 建立 Issue
執行以下指令建立 Issue 並取得分配的 `$ISSUE_ID`：
```bash
gh issue create --title "Release: Version $VERSION" --body "<上述生成的 Issue Body Markdown>"
```

### 2. 從 main 開 release 分支

分支命名固定格式 `release/$DATE/release-$VERSION`（中間以當前年月 `YYYYMM` 分類）：

```bash
git checkout -b release/$DATE/release-$VERSION main
```

> **禁止**直接在 main 上 commit 版號變更——一律走分支 + PR。

### 3. 更新版本資訊（四處 / 繁中文檔存在時為五處）

| 檔案 | 改什麼 |
|------|--------|
| `pubspec.yaml` | `version: <舊版>` → `version: $VERSION` |
| `lib/src/version.dart` | `const String packageVersion = '<舊版>';` → `const String packageVersion = '$VERSION';` |
| `README.md` | (a) 安裝範例 `flutter_inspector_kit: ^<舊版>` → `^$VERSION`（依實際 package 名）；(b) 把本次 release 影響「怎麼用」的新功能同步進對應章節（見步驟 4） |
| `README.zh-TW.md` | (a) 若專案存在此檔，安裝範例同步為 `^$VERSION`；(b) 全面以繁體中文同步與 `README.md` 對應的功能表格與用法章節 |
| `CHANGELOG.md` | 在最上方新增 `## $VERSION` 區塊（見步驟 6） |

> `website/src/` **刻意不寫入版本號**（`website/test/` 會攔截寫死的版本字串），僅依前後版本差異於步驟 5 同步產品內容。

### 4. 同步 README 與 README.zh-TW.md 的功能描述

版號改完後，檢查本次 release 是否有功能需要在 README 與 README.zh-TW.md 反映。**範圍：只同步會影響使用者「怎麼用」的改動**——新 API、新建構子參數、新 Usage 步驟、既有用法的行為變更。

```bash
if [ -n "$PREV_TAG" ]; then
  git log --oneline "$PREV_TAG..HEAD"   # 對照前一版本至今的 commits
else
  git log --oneline
fi
grep -n "^## \|^### " README.md         # 盤點 README 既有章節結構
```

> [!IMPORTANT]
> **繁中說明文件同步義務**：若專案包含 `README.zh-TW.md`，必須在更新 `README.md` 的同時，以對應的繁體中文語系同步更新 `README.zh-TW.md` 的功能清單與用法章節，保持雙語文檔內容 1:1 對齊，嚴禁繁中文檔落後於英文版。

#### 特別要求：多 Dio 實例接線說明
> [!IMPORTANT]
> 如果本次 Release 涉及網路攔截器（`FlutterInspectorDioInterceptor`）的用法變更，**在 `README.md` 與 `README.zh-TW.md` 中必須特別強調並示範「多個不同 Dio 實例」的接線情況**（例如 `authDio` 與 `publicDio`），說明如何傳入各自的 `sourceDio`，避免文檔只示範單一 Dio 實例而造成使用者誤解。

逐項判斷與落點：
- **新 API / 新參數**：在 README 對應的 Usage / Features 章節補上用法（程式碼範例 + 一句說明）。若 README 有頂部 Features 清單，也補一行。
- **既有用法的行為變更**：找到 README 描述舊行為的段落，**就地更新**，不要新增重複段落，也不要留下與現狀矛盾的舊描述。
- **移除的 API**：把 README 中引用該 API 的段落一併刪除或改寫，避免文件指向不存在的東西。
- **只是 bug fix / 視覺微調**：通常 README 無需改，跳過即可。

#### 功能截圖更新評估（暫停詢問開發者）

若專案包含 `doc/screenshots/` 或 README 截圖區塊（`README.md` 的 `## 📱 Screenshots`／`README.zh-TW.md` 的 `## 📱 螢幕截圖`），在完成功能文字同步後、進入步驟 5 之前，分析本次變更是否有適合更新或新增的功能截圖：

```bash
if [ -d doc/screenshots ]; then
  ls -1 doc/screenshots/
fi
if [ -n "$PREV_TAG" ]; then
  git diff --stat "$PREV_TAG..HEAD" -- lib/ doc/screenshots/
else
  git log --oneline
fi
```

依前後版本差異比對現有截圖清單（若 `doc/screenshots/` 中某張圖已於 `$PREV_TAG..HEAD` 的既有 commit 更新過，標註「已更新」避免重複詢問），將候選項目分類（僅挑具明顯視覺變化或代表性的功能，不為微小間距或純文案微調打擾開發者）：
- **建議替換既有截圖**：既有畫面有可見 UI 改版、新增關鍵元件／標記／區塊（標明既有檔名，如 `doc/screenshots/Screenshot_network_detail.png`）。
- **建議新增截圖**：本次新增獨立且具視覺代表性的功能、分頁或互動疊層（提出建議檔名 `Screenshot_<feature>.png` 與畫面重點）。
- **建議移除截圖**：對應功能或畫面已移除。
- **無適合更新項目**（僅純 API、非視覺行為、bug fix 或內部 refactor）：簡要說明「本次無須更新截圖」後直接跳過詢問，進入步驟 5。

**暫停點（僅當存在候選截圖時觸發）**：向開發者條列建議清單（對應檔名、類型「替換／新增／移除」、關聯功能與建議呈現重點），**詢問開發者本次要更新哪些截圖**（全選／挑選部分／本次略過）：
- 開發者選擇**略過** → 直接進入步驟 5。
- 開發者選擇**更新或移除** → 替換／新增時待開發者將新截圖放入 `doc/screenshots/` 並核對檔名；移除時刪除對應檔案（改名或移除時若涉及 `home`、`network`、`diagnostic-report`、`console`，於步驟 5 須同步更新 `website/scripts/prepare-assets.mjs`）：
  - **僅替換既有檔案**：README 圖片連結不變，直接進入步驟 5（由步驟 5 重新產生官網素材）。
  - **新增／改名／移除截圖**：同步更新 `README.md`（`## 📱 Screenshots`）與 `README.zh-TW.md`（`## 📱 螢幕截圖`，若存在）的 3 欄截圖表格（雙語標題 1:1 對齊，沿用 `<img width="200" src="https://github.com/Yomiamy/flutter_inspector_kit/blob/main/doc/screenshots/<檔名>?raw=true"/>` 連結格式），再進入步驟 5 同步至 `website/`。

### 5. 依版本差異同步 `website/src` 網頁內容

若專案存在 `website/src/`，依據前一版本（`$PREV_TAG`）與目前版本的差異，評估並同步雙語產品介紹頁內容。

#### 5.1 盤點前後版本差異

```bash
if [ -n "$PREV_TAG" ]; then
  git log --oneline "$PREV_TAG..HEAD"
  git diff --stat "$PREV_TAG" -- lib/ doc/screenshots/ README.md README.zh-TW.md
else
  git log --oneline
fi
git status --short -- doc/screenshots/  # 納入步驟 4 新放入的未追蹤截圖
```

> 使用 `git diff "$PREV_TAG"`（而非 `"$PREV_TAG..HEAD"`）搭配 `git status --short -- doc/screenshots/`，以同時納入步驟 4 剛在工作區完成的雙語 README 與截圖變更（含新加入的未追蹤 PNG）。針對有變動的關鍵檔案再以 `git diff "$PREV_TAG" -- <path>` 檢視具體差異。若尚無 `$PREV_TAG`，改檢視完整 `README.md` / `README.zh-TW.md` 與既有 `website/src/data/site.ts` 比對缺漏。

#### 5.2 判斷更新範圍與落點

產品頁的單一資料來源是 `website/src/data/site.ts`（`SITE_DATA.en`、`SITE_DATA['zh-tw']`、`INSTALL`、`SITE_META`、`SCREENSHOTS`）；除非需要調整版面結構或視覺配置，否則不需改動 `.astro` 元件或 `global.css`。

| 差異類型 | `website/src` 更新動作 |
|----------|------------------------|
| **使用者可見的新功能／能力**（新分頁、新擷取來源、新操作功能） | 同步補入 `SITE_DATA.en` 與 `SITE_DATA['zh-tw']` 對應的 `sections`（`lead` / `points`）；若影響核心定位，同步檢查 `seo.description` 與 `hero.lead`。 |
| **新增 opt-in 能力或預設遮罩項** | 核對並更新 `SITE_DATA.{en,'zh-tw'}.pledges.items` 中對應的承諾說明。 |
| **既有功能行為變更或移除** | 就地改寫或移除 `SITE_DATA` 兩語系的過時敘述，不留下與新版矛盾的描述。 |
| **初始化／安裝流程或 Android setup 標題變更** | 同步更新 `INSTALL.addCommand`、`INSTALL.initSnippet`、`SITE_DATA.{en,'zh-tw'}.install`；若英文 `README.md` 對應錨點標題改名，一併更新 `SITE_META.androidSetupUrl`。 |
| **`doc/screenshots/` 截圖異動** | 若僅替換既有截圖內容，執行 `(cd website && npm ci && npm run prepare:assets)` 更新 `website/public/` 與 `website/assets-source.json`；若新增、改名或刪除截圖，須同步更新 `SCREENSHOTS`、兩語系 `SITE_DATA` 引用與 `alt`，並調整 `website/test/site-data.test.mjs` 的截圖數量斷言後再跑 `prepare:assets`。另注意 `home`、`network`、`diagnostic-report`、`console` 四張截圖被 `website/scripts/prepare-assets.mjs` 直接引用（用於推導輸出路徑與合成 `og-card.png`），若移除或改名其中任一張須同步更新該腳本。 |
| **純 bug fix／內部 refactor／僅版號 bump** | 產品頁不需變動，直接跳過此步驟。 |

#### 5.3 官網不變式與驗證（違反將導致 CI 失敗）

更新 `website/src/` 時必須遵守 `website/test/` 強制把關的所有規則：
- **雙語結構 1:1 對齊**：`SITE_DATA.en` 與 `SITE_DATA['zh-tw']` 的 key、陣列長度與 `id` 必須完全一致。
- **嚴禁寫死版本號**：`SITE_DATA`、`INSTALL` 與 `.astro` 不可出現 `\d+\.\d+\.\d+` 或 `flutter_inspector_kit: ^x.y.z`。
- **嚴禁 Markdown 反引號**：`SITE_DATA` 文案字串不可包含 `` ` ``。
- **連結與截圖完整**：所有外部連結須為 `https://`；`SCREENSHOTS` 每張圖在兩語系各引用一次且具備非空 `alt`。
- **維持精簡產品敘事**：只反映產品層級的能力與最小初始化，不把完整 API 文件搬上官網（細節仍由 README 與 pub.dev 承接）。

只要本次有異動 `website/` 或 `doc/screenshots/`，**必須在本機驗證通過**後才可進入後續提交：

```bash
(cd website && npm ci && npm run build && npm test)
```

### 6. 撰寫 CHANGELOG 區塊

分析 release 涵蓋的 commits，**只收錄使用者可見的改動**，依類別分組（沿用既有 CHANGELOG 的英文 + `### Added/Changed/Fixed` 慣例）：

- **Added**：新功能、新 API。
- **Changed**：既有行為調整。
- **Fixed**：bug 修正。
- **排除純內部 refactor**（如重構 private helper 簽名）——使用者不可見，不寫進 CHANGELOG。

### 7. 使用 gen-pr 規範產出 PR 描述並關聯 Issue

#### 7.1 生成 PR 描述草稿
PR 描述格式必須嚴格遵循 `gen-pr` skill 的規範，以繁體中文撰寫，包含連結至剛才建立的 Release Issue，並 wrapped 於 fenced `md` code block 中：

```markdown
### Summary
[#$ISSUE_ID](https://github.com/Yomiamy/flutter_inspector_kit/issues/$ISSUE_ID) Release: Version $VERSION

**[修正問題]**
發布新版 `$VERSION`，整合最近合併入 `main` 的變更，並同步更新 `pubspec.yaml`、雙語說明文件、官網內容（如有變更）與變更日誌。

**[修正方式]**
1. **`pubspec.yaml`**：更新版本號為 `$VERSION`。
2. **`lib/src/version.dart`**：更新 `packageVersion` 為 `'$VERSION'`。
3. **`README.md`**：更新安裝版號為 `^$VERSION`，新增相關功能用法說明與多 Dio 實例接線示範（如有截圖異動則補述 `doc/screenshots/` 與 Screenshots 區塊更新）。
4. **`README.zh-TW.md`**：同步更新安裝版號至 `^$VERSION`，並以繁體中文完整對齊最新章節、功能說明與截圖表（若專案存在）。
5. **`website/src/`**：依前一版本（`$PREV_TAG`，首次發布則對照現有文件）至 `$VERSION` 的差異同步雙語產品頁內容（若無官網可見變更則改為註明無須異動；若有截圖更新則補述 `website/public/`、`website/assets-source.json` 及必要時的 `website/test/site-data.test.mjs`）。
6. **`CHANGELOG.md`**：新增 `$VERSION` 的版本日誌，分類記錄各項 Added/Changed/Fixed 異動。
```

#### 7.2 暫停與發布
1. **暫停點**：展示 PR 描述草稿，詢問使用者是否確認。
2. **建立 PR**：使用者確認後，先確認 `git status --short` 僅含本次預期變更（若有異動官網或截圖，僅 stage 本次實際異動的檔案：所有異動的 `website/src/` 檔案〔含 `site.ts` 及必要時改動的 `.astro` / `global.css`〕、重新產生的 `website/public/` 與 `website/assets-source.json`、必要時更新的 `website/test/site-data.test.mjs` 與 `website/scripts/prepare-assets.mjs`，以及若於本發版分支直接更新截圖來源時的 `doc/screenshots/`），再執行以下指令將分支推送到 remote 並建立 PR：
   ```bash
   git add pubspec.yaml lib/src/version.dart README.md CHANGELOG.md \
     $([ -f README.zh-TW.md ] && echo README.zh-TW.md)
   # 若步驟 5 有異動官網或截圖，補加所有本次實際修改的檔案（例如 website/src/ 下異動的 site.ts / .astro / global.css，以及必要時的 website/public/ website/assets-source.json website/test/site-data.test.mjs website/scripts/prepare-assets.mjs doc/screenshots/）
   git commit -m "chore(release): bump version to $VERSION"
   git push -u origin release/$DATE/release-$VERSION
   gh pr create --base main --head release/$DATE/release-$VERSION --title "chore(release): bump version to $VERSION" --body "<上述生成的 PR Body Markdown>"
   ```
   > 若 PR 包含 `website/**` 或 `doc/screenshots/**` 變更，建立 PR 時會先觸發 `.github/workflows/website.yml` 執行建置與驗證；合併進 `main` 後僅在已設定 repo secret `FIREBASE_SERVICE_ACCOUNT_JSON` 時才會自動部署至 Firebase Hosting，若未設定則會跳過部署並於 GitHub Step Summary 提示（不會報錯，發版後須留意是否實際部署）。
3. **暫停點**：展示 PR 連結，問使用者要自行 review 合併，還是要 skill 幫忙 `gh pr merge`。

### 8. 合併後才打 tag（順序不可顛倒）

PR 合併進 main 後：

```bash
git checkout main && git pull --ff-only origin main
grep "^version:" pubspec.yaml     # 驗證 main 上版號 = $VERSION
git tag -a $TAG -m "Release $TAG" <merge-commit-sha>
git push origin $TAG
git ls-remote --tags origin $TAG  # 驗證 tag 已上 remote
```

- tag 打在**合併後的 merge commit** 上，不是 release 分支的 commit。
- 用 annotated tag（`-a`），tag message 簡述本次 release重點。

## 完成後

報告：PR 連結、tag、main 版號驗證結果。**主動提醒**使用者：打 tag **不等於**發布到 pub.dev；若需發布套件需另外手動跑 `flutter pub publish`（可先 `--dry-run` 驗證）。

## Quick Reference

| 步驟 | 關鍵動作 | 守則 |
|------|---------|------|
| 建立 Issue | 以 `gen-gh-issue` 五區段格式用 `gh issue create` 建立 release 追蹤 issue | 必先有 issue 記錄任務 |
| 開分支 | `release/$DATE/release-$VERSION` from main | 不在 main 直接工作 |
| 改版號與雙語文檔 | pubspec / lib/src/version.dart / README / README.zh-TW.md / CHANGELOG | 確保繁中文檔不落後，與英文版同步 |
| 多 Dio 示範 | 在 README 特別強調多個不同 Dio 實例的攔截器配置 | 確保文檔能對應真實的多 Dio 情境 |
| 評估功能截圖 | 對照 `$PREV_TAG..HEAD` 分析是否需替換／新增 `README.md` 功能截圖，有候選時暫停詢問開發者 | 雙語截圖表 1:1 對齊；更新後於步驟 5 同步至 `website/` |
| 同步官網 | 依 `$PREV_TAG` 差異同步 `website/src/data/site.ts`（雙語）並於 subshell 跑 `npm ci && npm run build && npm test` | 不寫死版本號、不用反引號、兩語系 1:1 結構一致 |
| PR | 用 `gen-pr` 格式（Summary / 修正問題 / 修正方式）建 PR 且關聯 Issue | 確保 PR 的雙向關聯 |
| tag | 合併後打在 merge commit、push | **先合併才打 tag** |
