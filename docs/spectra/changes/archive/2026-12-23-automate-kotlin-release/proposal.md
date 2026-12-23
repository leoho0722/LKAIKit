## Why

Kotlin 版目前只能由 owner 在自己的 Mac 手動發佈，升版號、寫 CHANGELOG、上傳、打 tag 都是人工步驟。使用者在 2026-12-22 要求 Kotlin 版也要自動化發版，而且不能影響 Swift 版號。第一版 `0.1.0` 還沒有發佈，BuyLedger 的 Android 版在等它，所以由這套流程發佈。

## What Changes

- 新增 `.github/workflows/kotlin-release.yml`：push 到 `main` 而且改到組成 Kotlin 函式庫的檔案時執行，也可以手動觸發或試跑。
  - 第一個 job「準備」只讀不寫：判斷要不要發版、請 AI 判斷升級等級與撰寫 Release Notes，把版號與 Release Notes 寫進這次執行的摘要。
  - 第二個 job「發佈」在「準備」判斷要發佈時自動接著執行：跑測試、推送版號 commit 與 `kmp-<版號>` tag、發佈到 Maven Central、建立 GitHub Release。
- 完全自動，不需要核准：合併改到 Kotlin 函式庫的 PR，就是同意發佈（使用者 2026-12-22 決定，取代原本規劃的「每次由 owner 核准」）。
- Maven Central 的 token 與簽章金鑰放在 `maven-central` 這個 environment 的 secrets，只有 `main` 上的「發佈」讀得到；AI 的金鑰只給「準備」。
- 新增 `.github/scripts/release/kotlin-release.sh`（`prepare` 與 `publish` 兩個子指令）與 `changelog.sh`；`release.sh` 中兩版都要用的部分（送出 AI 請求與 fallback、報告、版號比較）移到共用的 `release-lib.sh`，Swift 版的行為不變。
- `package-version.sh` 多認得 `gradle.properties` 的 `VERSION_NAME`；`make-prompt.sh` 可以產生 Kotlin 版的 prompt，並新增兩份 Kotlin 版的範本。
- `kotlin/CHANGELOG.md` 的條目改由流程寫入；人工指定版號時由 PR 寫好。
- **BREAKING**（只影響發佈的人）：`checkReleaseState` 改成要求 `kmp-<版號>` tag 已經在 origin 而且指向 `HEAD`。原本是要求 tag 還不存在。發佈的順序因此改成先推送版號 commit 與 tag，再上傳。
- 以這套流程發佈 `0.1.0`，確認 Maven Central 上能取用，再回覆 BuyLedger。這兩件事從 `add-android-library` 移過來。
- Swift 版的觸發條件、版號、tag 與 Release 都不變。

## Capabilities

### New Capabilities

- `kotlin-release-automation`：合併到 `main` 之後，Kotlin 版怎麼決定要不要發版、怎麼算版號、怎麼自動發佈到 Maven Central 並留下 tag 與 GitHub Release，以及失敗之後怎麼接續。

### Modified Capabilities

- `kotlin-library`：「Kotlin library publication to Maven Central」的發佈前檢查改成要求 tag 已存在並指向 `HEAD`；「Kotlin library release tags」說明 tag 在上傳之前建立，以及什麼時候才算發佈完成。
- `release-automation`：「Release script test isolation」加入 Kotlin 版 script 用到的假指令與要清除的憑證變數。

## Impact

- Affected specs: `kotlin-release-automation`（新增）、`kotlin-library`、`release-automation`
- Affected code:
  - New:
    - .github/workflows/kotlin-release.yml
    - .github/scripts/release/kotlin-release.sh
    - .github/scripts/release/release-lib.sh
    - .github/scripts/release/changelog.sh
    - .github/scripts/release/prompts/kotlin-bump-level.md
    - .github/scripts/release/prompts/kotlin-release-notes.md
    - .github/scripts/release/tests/test-kotlin-release.sh
    - .github/scripts/release/tests/test-changelog.sh
    - .github/scripts/release/tests/fakes/curl
    - .github/scripts/release/tests/fakes/gradlew
  - Modified:
    - .github/scripts/release/release.sh
    - .github/scripts/release/package-version.sh
    - .github/scripts/release/make-prompt.sh
    - .github/scripts/release/tests/run-tests.sh
    - .github/scripts/release/tests/helpers.sh
    - .github/scripts/release/tests/fakes/fake-common.sh
    - .github/scripts/release/tests/fakes/gh
    - .github/scripts/release/tests/test-release.sh
    - .github/scripts/release/tests/test-package-version.sh
    - .github/scripts/release/tests/test-make-prompt.sh
    - .github/scripts/release/tests/test-run-tests.sh
    - .github/scripts/release/tests/test-script-style.sh
    - kotlin/lkaikit/build.gradle.kts
    - kotlin/README.md
    - kotlin/CHANGELOG.md
    - .github/workflows/ci.yml
    - docs/releasing.md
    - docs/adding-a-provider.md
    - AGENTS.md
    - README.md
    - docs/spectra/config.yaml
  - Removed: 無
- 前置條件：`add-android-library` 已經合併並封存（`kotlin-library` 的主 spec 由它建立），而且 BuyLedger 已經確認 target 與 Kotlin 版本符合需求。
- GitHub 設定：`maven-central` environment、只允許 `main` 的限制與四個 environment secret，2026-12-22 已經設定好。沒有 required reviewer。
- 外部服務：Maven Central（Central Portal）。
