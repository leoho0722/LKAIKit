## Context

**起因**：`add-android-library` 把 Kotlin 版做成可以發佈到 Maven Central 的函式庫，但發佈由 owner 在自己的 Mac 手動進行。使用者在 2026-12-22 的決定：

- Kotlin 版也要自動化發版，而且不能影響 Swift 版號。
- Swift 版的 tag 維持 `x.y.z`，Kotlin 版用 `kmp-x.y.z`。

**限制**：

- BuyLedger 的派工寫明「提交、推送與發佈……各自取得使用者明確同意」。使用者在 2026-12-22 決定發佈完全自動：同意合併 PR，就是同意發佈那個 PR 帶來的版本。合併本身仍然每次都要使用者同意。
- Maven Central 的版本不能覆蓋也不能刪除。
- iOS 的 klib 只能在 macOS 編譯；CI 的 `xcode-27` runner 可以執行 Kotlin 版的全部測試（PR #19 實測整個 job 6 分 26 秒與 5 分 20 秒）。

**目前的狀態**（2026-12-22 讀取 `feat/add-android-library` 的 `ec17216`）：

- Swift 版的 `release.sh` 只處理一個產品。它包含模式、供應商與模型的解析、`ask_lkai`（含 fallback）、報告、AI 文字的保護、版號比較，以及 Swift 版自己的計畫與推送。185 個 bash 測試守著它的行為。
- `next-version.sh` 只看版號與等級，兩版可以共用：0.x 時 `major` 升 MINOR，其他升 PATCH。
- `kotlin/lkaikit/build.gradle.kts` 的 `checkReleaseState` 要求 `HEAD` 是 origin 上 `main` 最新的 commit，而且 `kmp-<版號>` tag 還不存在。
- repo 是公開的，`main` 沒有保護。`maven-central` environment 在 2026-12-22 建立：只允許 `main`、有四個 secret、沒有 required reviewer。
- Swift 版的 `release.yml` 用 workflow 層級的 concurrency group `release`；`release.sh` 的推送被拒絕時，以失敗結束，不重試。

**查證與實測**（2026-12-22）：

- GitHub Environments：公開 repo 在 Free 方案就能用 required reviewers。需要核准的 job 在核准之前拿不到 environment 的 secrets，等待超過 30 天自動失敗（GitHub 文件「Deployments and environments」「Actions limits」）。workflow 引用不存在的 environment 時，GitHub 會自動建立一個沒有保護規則、也沒有 secrets 的 environment。
- concurrency：同一個 group 預設只有一個執行中、一個等待中，新的等待者會取代舊的；`queue: max` 可以讓最多 100 個排隊（GitHub 文件「Concurrency」）。文件沒有寫明「等待核准的 job」算不算占住 concurrency group，網路上也找不到官方的說明，沒有實測。
- `GITHUB_TOKEN` 觸發的事件不會開新的執行，`workflow_dispatch` 與 `repository_dispatch` 例外（GitHub 文件「Triggering a workflow」）。
- vanniktech plugin 0.37.0 的原始碼：上傳在建置結束時、build service 的 `close()` 進行，任何 task 失敗就不上傳；一次建置的五個 publication 包成同一個 deployment，一起驗證、一起發佈。`validateDeployment` 是 `PUBLISHED` 時，等到 Central 回報已發佈才結束，預設最多等 60 分鐘。
- 以 Gradle 9.8.1 的暫時專案實測：build service 的 `close()` 丟出例外時，`./gradlew` 以 1 結束。所以上傳或驗證失敗時，script 看退出碼就知道。
- plugin 的文件說發佈到能下載需要 10 到 30 分鐘；本 repo 還沒有實際發佈過，沒有自己的數字。

## Goals / Non-Goals

**Goals:**

- 合併改到 Kotlin 函式庫的 PR 之後，不需要任何人工步驟，就完成版號、CHANGELOG、發佈、tag 與 GitHub Release。
- 測試、簽章與 AI 回答的檢查都通過之前，不寫入 repo，也不碰 Maven Central。
- 任何一步失敗都能用「再執行一次」接續，不會留下要人工猜測的狀態。
- Kotlin 版的發版不改變 Swift 版的版號、tag、觸發條件與 Latest Release。
- 兩版共用的發版邏輯只有一份。

**Non-Goals:**

- 不發佈 snapshot 或預覽版。
- 不自動和 Swift 版對帳。「Swift 版改了共同流程或 Anthropic 時檢查 Kotlin 版」是每個 change 的義務（`AGENTS.md`、`docs/spectra/config.yaml`），合併之前的再次確認寫成 README 的合併前檢查，由 owner 執行一個 `git log` 指令。
- 不提供「先預覽、再發佈」的步驟：想先看等級與 Release Notes 時，合併之前在本機以 `LKAI_RELEASE_DRY_RUN=true` 執行 `kotlin-release.sh prepare`。
- 不處理 `main` 加上 branch protection 之後的推送，限制與 Swift 版相同（`docs/releasing.md` 5.1）。
- 不修改 Swift 版的 `release.yml`，也不讓 `release.sh` 在推送被拒絕時重試。
- 不改 `kotlin.yml`，也不加公開 API 的 binary 相容檢查。

## Decisions

### 發佈完全自動，合併到 main 就是同意發佈

**Supersedes**: automate-kotlin-release / 發佈由 GitHub Actions 執行，每次由 owner 核准

- 使用者在 2026-12-22 決定完全自動。改掉的只有「等 owner 核准」：`maven-central` environment 沒有 required reviewer，`publish` 在 `prepare` 之後直接執行。那個決定的其他部分照舊：由 GitHub Actions 發佈、分成兩個 job、兩種憑證分開、environment 只允許 `main`、environment 不存在時在寫入之前失敗。
- 不用等核准，仍然分成兩個 job：`prepare` 建置 `lkai`、把 repo 的內容送給 AI，看不到發佈的憑證；`publish` 執行 Gradle plugin，看不到 AI 的憑證。
- 失去的是「發佈前有人看過 AI 的等級與 Release Notes」。代替的做法：
  - PR 合併之前，`kotlin.yml` 已經跑過全部測試；`publish` 在推送之前再跑一次。
  - AI 的等級只能是 `patch`、`minor`、`major`，0.x 時最多升 MINOR；Release Notes 是空的或含有版號標題時拒絕。
  - 要自己決定版號或文字時，在 PR 先改好 `VERSION_NAME` 與 CHANGELOG，合併後照原樣發佈，不問 AI。
  - 發佈之後才發現 Release Notes 寫錯時，修改 GitHub Release 與 CHANGELOG 即可；版號或內容錯了，只能再發一版。
- 合併成為唯一的同意步驟，所以 `AGENTS.md` 與 `kotlin/README.md` 寫明：請 owner 同意合併時，要說明這次合併會不會發佈 Kotlin 版，以及發佈之後不能撤回。
- 之後要恢復核准時，在 environment 加上 required reviewers，`publish` 就會停下來等；那時要重新評估下面的 concurrency，因為等待核准的執行可能占住 group。

### 發佈由 GitHub Actions 執行，每次由 owner 核准

（已被上一個決定取代，原文保留作為紀錄。）

**Supersedes**: add-android-library / 發佈：com.vanniktech.maven.publish 發佈到 Maven Central，owner 在本機發佈

- 改掉的是「由 owner 在本機發佈」與「憑證只在 owner 的電腦」。那個決定的其他部分照舊：用 vanniktech plugin、五個 publication、POM、簽章的條件，以及上傳前一定先執行 `checkReleaseState` 與 `check`。
- `kotlin-release.yml` 有兩個 job：
  - `prepare`：權限只有 `contents: read`，有 AI 的憑證，沒有發佈的憑證。決定計畫、版號與 Release Notes，寫進 job summary。
  - `publish`：`environment: maven-central`，權限是 `contents: write`，有發佈的憑證，沒有 AI 的憑證。只在 `prepare` 說要發佈時執行，並等 owner 核准。
- owner 核准時看得到同一頁的摘要：計畫、上一版、新版號、升級等級與 Release Notes 全文。
- 發佈的憑證只放在 environment secrets。environment 被刪掉或打錯名稱時，GitHub 自動建立的那一個沒有 secrets，`publish` 會在寫入任何東西之前因為缺少憑證而失敗，不會變成沒有核准的發佈。
- environment 另外限制只有 `main` 能使用，其他分支上改過的 workflow 拿不到憑證。
- 考慮過的替代方案：
  - 自動開一個「發版 PR」（改版號與 CHANGELOG），合併就發佈：好處是版號與 CHANGELOG 可以直接在 PR 上修改，也不必直接推 `main`。缺點是和 Swift 版的做法不同，兩版要維護兩種流程；`GITHUB_TOKEN` 開的 PR 不會觸發 CI，要另外準備 token。否決。`main` 之後加上 branch protection 時再評估。
  - 推送 `kmp-*` tag 就發佈：版號、CHANGELOG 與 tag 仍要人工準備，不符合「自動化發版」。否決。

### 先推送版號 commit 與 tag，再上傳到 Maven Central

- 順序是：跑測試與試簽章 → 建立版號 commit 與 `kmp-<版號>` tag、一次 atomic push → 上傳並等到 Central 回報已發佈 → 建立 GitHub Release。
- 「有 tag、沒有 GitHub Release」就是還沒完成的發佈。下一次執行看到這個狀態時，計畫是接續（`resume`）：從 tag 的 commit 上傳（已經在 Maven Central 上時略過），再建立 Release。這和 Swift 版「tag 沒有 Release 時先補建」是同一個想法。
- 理由：
  - tag 固定了要發佈的 commit。失敗之後又合併了別的變更，接續發佈的仍然是當初那個版本的內容。
  - 先上傳再打 tag 的話，兩步之間失敗時 repo 沒有任何記號，下一次執行只能靠查 Maven Central 推測；剛發佈的版本又要等一段時間才查得到。
- 推送之前先跑 `./gradlew check :lkaikit:publishToMavenLocal`（發佈到暫時的資料夾）。它執行全部測試、編譯四個 target，並以真的金鑰簽章一次，所以測試失敗、金鑰或密碼錯誤都在推送 tag 之前發現。推送之後會失敗的只剩 Central 的 token、網路與 Central 自己的驗證。
- 真的發不出去的版號（例如 Central 的驗證一直不過）：到 Central Portal 確認這個版號沒有發佈、也沒有還在發佈中的 deployment 之後，owner 刪除那個 tag，以 PR 修正，下一次執行就照原樣發佈同一個版號。
- 只有 `resume` 可以因為 Maven Central 已經有這個版號而略過上傳：它發佈的就是當初那個 tag 的 commit。`version-bump` 與 `release-as-is` 在推送之前先查，已經有時失敗，請 owner 換一個版號。否則 owner 太早刪除 tag 再修正時（上一次的上傳其實會成功，只是當時還查不到），新的 tag 與 Release 會指向修正後的內容，Maven Central 上卻是修正前的，而且執行的結果是成功。這是 `/spectra-review` 找到的問題，2026-12-23 修正。

### checkReleaseState 改成要求 tag 指向 HEAD

- 因為順序改了，條件跟著改：`kmp-<版號>` tag 在 origin 上存在、指向 `HEAD`，而且 `HEAD` 在 origin 的 `main` 的歷史中。工作目錄乾淨、版號格式、生效的版號等於檔案的版號，三項不變。
- 不再要求 `HEAD` 是 `main` 最新的 commit：接續發佈時，`main` 可能已經有別的 commit。
- 「同一個版號只發佈一次」改由兩處保證：script 先查 Maven Central（`resume` 在上傳之前查，其他計畫在推送之前查），Central 自己也不接受已經存在的版本。
- `publishToMavenCentral(validateDeployment = DeploymentValidation.PUBLISHED)`：等到真的發佈才算成功。plugin 的預設只等到驗證通過。
- 手動發佈仍然可行，作為 GitHub Actions 不能用時的備案：順序同樣是先推 tag 再上傳。

### 計畫由 VERSION_NAME、tag 與 Release 決定

依序判斷（目前版號是 `main` 上 `kotlin/gradle.properties` 的 `VERSION_NAME`）：

| 狀態 | 計畫 |
| --- | --- |
| 有比目前版號更大的 `kmp-` tag | 失敗 |
| `kmp-<目前版號>` 存在、沒有 GitHub Release | `resume`：接續發佈那個 tag |
| `kmp-<目前版號>` 存在、有 Release、之後沒有會發版的檔案變更 | `nothing-to-release` |
| `kmp-<目前版號>` 存在、有 Release、之後有會發版的檔案變更 | `version-bump`：AI 判斷等級、撰寫 Release Notes |
| `kmp-<目前版號>` 不存在 | `release-as-is`：發佈目前的版號，不問 AI |

- 第一次執行時 `VERSION_NAME` 是 `0.1.0`、沒有任何 tag，所以是 `release-as-is`，發佈 `0.1.0`。
- 要自己指定版號時，在 PR 改 `VERSION_NAME` 並寫好 CHANGELOG 的條目，合併後就是 `release-as-is`。
- 上一版沒有發佈完成（有 tag、沒有 Release）就指定更大的版號時，照常發佈新的版號，並在報告的備註寫明上一版可能沒有發佈完成、之後不會再自動接續。不失敗，是因為放棄發不出去的版號、直接換下一個，也是正常的做法。

### 接續發佈之後自動開始下一次執行

- `resume` 只完成舊的那一版。那個 tag 之後還有會發版的變更時，`publish` 在建立 Release 之後以 `gh workflow run kotlin-release.yml --ref main` 開始新的執行，由它發佈下一版。
- 理由：沒有人在等著核准，只在報告寫一行提醒的話，那些變更會一直沒有發佈，也沒有人知道。
- 不會循環：接續之後那個 tag 已經有 Release，下一次執行的計畫不會再是 `resume`。
- 代價是 `publish` 的 `GITHUB_TOKEN` 多一個 `actions: write` 權限。
- 考慮過的替代方案：在同一次執行裡連續發佈兩版。`prepare` 要替兩個版本準備 Release Notes，`publish` 要處理兩份計畫，每一種失敗的狀態都要多考慮一次。否決。

### 只有組成函式庫的檔案會觸發 Kotlin 發版

- 會發 Kotlin 版的檔案：`kotlin/lkaikit/src/` 的 `commonMain`、`androidMain`、`iosMain`、`jvmMain` 四個資料夾，與 `kotlin/lkaikit/build.gradle.kts`、`kotlin/build.gradle.kts`、`kotlin/settings.gradle.kts`、`kotlin/gradle.properties`、`kotlin/gradle/libs.versions.toml`。
- 測試、`kotlin/README.md`、`kotlin/CHANGELOG.md` 與 Gradle wrapper 不觸發。做法與 Swift 版相同（`add-android-library`「Swift 版只在產品的檔案變更時發版」）：workflow 的 `paths` 與 script 的清單相同，由測試比對。
- 資料夾逐一列出、不寫 `*Main`：`docs/releasing.md` 5.2 只確認過「完整路徑」與「`<資料夾>/**`」兩種寫法在 GitHub 與 git 的意思相同。測試另外檢查 repo 裡每一個 `*Main` 資料夾都在清單中，之後新增 source set 時不會漏掉。
- 只升級測試用的依賴也會改到 `libs.versions.toml` 而觸發，會多發一個內容幾乎相同的 PATCH。接受這個結果：依檔案內容再分辨一次，規則會比多一個版本更難維護。

### Release Notes 以 CHANGELOG 的條目為準

- `version-bump` 時，AI 撰寫的 Release Notes 由流程加進 `kotlin/CHANGELOG.md`，和版號在同一個 commit；GitHub Release 用同一份文字。
- `release-as-is` 與 `resume` 直接用 CHANGELOG 中那個版號的條目，不問 AI。`0.1.0` 的條目已經寫好；接續發佈時，文字和當初準備的相同。
- `release-as-is` 找不到條目時失敗，訊息說明要在 PR 補上。
- 條目從 `## <版號>` 那一行之後開始，到下一個 `## ` 開頭的行或檔案結尾為止。所以 Release Notes 的分類標題用 `### `；AI 的回答裡有 `## ` 開頭的行時拒絕，在寫入任何東西之前失敗。
- 這延續 `add-android-library` 的約定（0.x 期間以 `kotlin/CHANGELOG.md` 記錄每一版、標明破壞性變更），只是條目改由流程寫。

### AI 的等級依 Kotlin 版自己的公開介面判斷

- `make-prompt.sh` 加上 `--product kotlin`（不加時是 Swift 版，既有的呼叫不變）：commit 清單與變更統計只看 `kotlin/`，diff 只含會發 Kotlin 版的檔案，上一版的 tag 是 `kmp-<版號>`。
- 兩份新範本說明 Kotlin 版的公開介面與升級規則：破壞公開 API、`LKAIFinishReason` 或 `LKAIEffort` 新增值、提高取用端的最低需求（Kotlin、Ktor 的 major 版、JVM、`minSdk`）或移除 target，都回答 `major`；向下相容的新增回答 `minor`；其他回答 `patch`。`next-version.sh` 在 0.x 時把 `major` 換算成升 MINOR，其他升 PATCH，和 `kotlin/README.md` 的規則一致。
- 目前從頭到尾的 diff 是 97,714 bytes（2026-12-22 實測），在 200,000 bytes 的上限以內。
- 發佈 `1.0.0` 時要重新檢視這兩份範本：1.0 之後 enum 新增值算 `major` 或 `minor`，現在的規則沒有定義。

### 共用的發版邏輯移到 release-lib.sh

- `release.sh` 與 `kotlin-release.sh` 都載入 `release-lib.sh`。移過去的是兩版相同的部分：訊息與 AI 文字的保護、模式與供應商的解析、`ask_lkai` 與 fallback、升級等級與 Release Notes 的回答檢查、版號比較與找上一版、報告與結束時的收尾。
- 留在各自 script 的是產品不同的部分：版號檔、tag 前綴、會發版的檔案、計畫、推送與發佈。
- 先搬移、不改行為：既有的 185 個測試在搬移前後都要通過，之後才加 Kotlin 版。
- 重送規則仍只有一份，所以不是 `docs/releasing.md` 5.2 所說的「第三個呼叫端」；手冊把這一點寫清楚。
- 考慮過的替代方案：
  - 在 `release.sh` 加產品參數：Swift 版一次做完，Kotlin 版分成兩個 job 而且多了上傳與接續，每一步都要分支，Swift 版的流程會變得難讀。否決。
  - 複製一份 `ask_lkai`：重送規則會有三份（另一份在 naver-blog-image-downloader）。否決。

### 寫入之前先確認內容沒有過期，推送被拒絕時重試

- `prepare` 記下它看到的 commit。`publish` 取 `main` 最新的 commit，確認從那個 commit 到現在，會發 Kotlin 版的檔案沒有任何變更，而且 tag 還不存在；不符合時在寫入任何東西之前失敗。造成過期的那次合併自己會觸發一次執行，它排在後面，會一起發佈這些變更。
- 其他檔案（例如 Swift 版的程式或版號 commit）有變更時照常發佈。
- 一個 PR 同時改到兩版時，兩個發版流程會一起開始。Swift 版整個執行實測只要 1 到 2 分鐘（最近 4 次成功的執行是 59 到 109 秒），通常在 Kotlin 版的 `prepare` 還沒結束時就推送完了；但是它也可能排在別的執行後面，在 Kotlin 版跑測試時才推送，Kotlin 版的推送就會被拒絕。這種情況沒有人會手動重跑，所以 `publish` 自己重試：重新取得 `main`，再做一次同樣的檢查，通過時在新的 `main` 上重做版號 commit 與 tag 再推送，最多推送三次。
- 重試時不重跑測試：會發版的檔案都沒有變，要發佈的內容和測過的相同；上傳的 task 之前還會再跑一次 `check`。
- 推送被拒絕、但是 `main` 沒有移動時（例如之後加上了 branch protection），重試沒有用，立刻失敗。
- 反過來，Kotlin 版的推送可能讓正在執行的 Swift 發版被拒絕。只有在 Swift 版執行的那 1 到 2 分鐘之內，Kotlin 版剛好推送時才會發生。發生時 Swift 版沒有寫入任何東西，重新執行即可，版號不會錯。寫進手冊，不修改 `release.sh`。

### 整個 workflow 一次只執行一個

**Supersedes**: automate-kotlin-release / concurrency 只用在 prepare

- 沒有等待核准的執行之後，做法和 Swift 版相同：workflow 層級的 concurrency group `kotlin-release`，新的執行排隊，不取消執行中的；試跑用另一組 `kotlin-release-dry-run`。
- 排隊的執行開始時，前一次已經結束，`prepare` 直接看得到它留下的 tag 與 Release，不會有兩次執行準備同一個版號。等待中的執行被更新的取代也不會漏掉變更：每次執行都處理 `main` 最新的 commit。
- 不和 Swift 版的 `release` group 共用：預設只能有一個等待中的執行，另一版的執行會把它取代而取消，那次合併就漏發了。改用 `queue: max` 不會漏，但要修改 Swift 版的 `release.yml`，而且 Swift 的發版要等 Kotlin 建置完。否決。

### concurrency 只用在 prepare

（已被上一個決定取代，原文保留作為紀錄。）

- `prepare` 用 job 層級的 concurrency group `kotlin-release-prepare`，新的執行取消還在進行的 `prepare`：它不寫入任何東西，而且新的執行一定涵蓋舊的變更。試跑用另一組，不會取消正式的執行。
- `publish` 不設 concurrency：GitHub 文件沒有寫明等待核准的 job 算不算占住 group。算的話，沒有處理的舊執行會讓新的執行排不進來，最長 30 天。安全由上一個決定的檢查與 atomic push 保證，不靠 concurrency。
- 不和 Swift 版的 `release` group 共用：等待核准時可能擋住 Swift 的發版。

### 憑證只出現在需要的 job

- 四個 environment secret：`MAVEN_CENTRAL_USERNAME`、`MAVEN_CENTRAL_PASSWORD`、`SIGNING_IN_MEMORY_KEY`、`SIGNING_IN_MEMORY_KEY_PASSWORD`，以 `env` 對應到 plugin 讀的 `ORG_GRADLE_PROJECT_*`。
- `publish` 一開始先確認前三個都有值，少了任何一個就失敗，訊息只寫變數名稱。金鑰沒有密碼時，第四個可以不設。
- script 不把憑證放進指令的引數，也不印出來；bash 測試的 `run-tests.sh` 在每個測試前清掉這些變數。
- `publish` 執行的 Gradle plugin 看得到簽章金鑰、Central 的 token 與可以寫入 repo 的 `GITHUB_TOKEN`。它們的版本固定在 version catalog，Gradle wrapper 由 `setup-gradle` 驗證 checksum，而且只在 `main` 執行。合併之後不再有人確認，所以升級這些 plugin 的 PR 在合併之前要特別審查，寫進 README 的「開發規範」。

### Kotlin 版的 GitHub Release 不標成 Latest

- Release 的 tag 與標題都是 `kmp-<版號>`，以 `gh release create --verify-tag --latest=false` 建立，repo 首頁的 Latest 維持 Swift 版。
- `release.sh` 以最近 100 個 Release 判斷目前的 Swift 版號有沒有 Release。Kotlin 版的 Release 也算在這 100 個之內：要在兩次 Swift 發版之間發佈超過 100 個 Kotlin 版才會受影響，寫進手冊的限制，不修改 `release.sh`。

## Implementation Contract

**Behavior**

- 合併改到「會發 Kotlin 版的檔案」的 PR 後，`Kotlin Release` workflow 執行。沒有可發佈的變更時以成功結束，`publish` 被略過。
- 有要發佈的版號時，`publish` 接著執行，不停下來等任何人；摘要有計畫、版號與 Release Notes。
- `publish` 成功之後，origin 的 `main` 多一個 `chore(kotlin): 版本號更新為 <版號>` commit（只有 `version-bump` 才有，只改 `kotlin/gradle.properties` 與 `kotlin/CHANGELOG.md`）、`kmp-<版號>` tag、Maven Central 上的版本，與同名的 GitHub Release。
- 接續發佈之後還有沒發佈的變更時，會多一次由 workflow 自己開始的執行。

**Interface**

- `bash .github/scripts/release/kotlin-release.sh prepare`：讀 `LKAI_RELEASE_DRY_RUN` 與供應商、模型、fallback 的 `LKAI_RELEASE_*`（意義與 `release.sh` 相同）。`GITHUB_OUTPUT` 有設定時寫入 `publish`（`true` 或 `false`）、`plan`、`version`、`commit`、`notes`。
- `bash .github/scripts/release/kotlin-release.sh publish`：只能在 GitHub Actions 執行。讀 `LKAI_RELEASE_PLAN`、`LKAI_RELEASE_VERSION`、`LKAI_RELEASE_COMMIT`、`LKAI_RELEASE_NOTES`、四個 `ORG_GRADLE_PROJECT_*` 與 `GH_TOKEN`。
- `package-version.sh get|set <檔案> [<版號>]`：檔名是 `gradle.properties` 時讀寫唯一一行 `VERSION_NAME=<版號>`，其他檔案照原本的規則。
- `changelog.sh get <檔案> <版號>` 印出條目；`changelog.sh add <檔案> <版號> <Release Notes 檔>` 把條目加在最上面的版號之前。
- `make-prompt.sh --product kotlin <bump-level|release-notes> <上一版> <target-ref> [<版號>]`。
- workflow 的手動輸入與 Swift 版相同：`provider`、`model`、`dry_run`。

**Failure modes**

| 失敗的時間 | repo 與 Maven Central 的狀態 | 接手 |
| --- | --- | --- |
| `prepare` 失敗 | 沒有改變 | 修正原因後手動執行，或等下一次觸發 |
| `publish` 在推送之前失敗（缺憑證、內容過期、版號已經在 Maven Central 上、測試或簽章失敗、重試之後推送仍被拒絕） | 沒有改變 | 修正後重新執行 workflow |
| 推送之後、上傳失敗 | 有版號 commit 與 tag，沒有 Release | 修正後手動執行，計畫是 `resume` |
| 上傳成功、建立 Release 失敗 | 只缺 Release | 手動執行，`resume` 略過上傳、只建立 Release |
| 接續發佈完成、開始下一次執行失敗 | 舊的那一版已經完成 | 手動執行，計畫是 `version-bump` |

- 推送之後重新執行同一個 `publish`（Re-run failed jobs）會因為 tag 已經存在而失敗，訊息請 owner 改成執行新的 workflow。
- 每個失敗都寫出失敗的步驟，並以非 0 結束。

**Acceptance criteria**

- `run-tests.sh` 在目前的 bash 與 `/bin/bash` 3.2 都全部通過，其中 `release.sh` 原有的測試不修改預期結果。
- `kotlin-release-automation` 的每個情境都有測試，或在 tasks 記錄為什麼不能用測試觀察。
- 對每個發佈到 Central 的 task 執行 `--dry-run`，`checkReleaseState` 排在所有測試與上傳之前。
- 實際發佈 `0.1.0` 之後，只有 `google()` 與 `mavenCentral()` 的暫時專案可以解析並編譯。

**Scope boundaries**

- 範圍內：上面列出的 workflow、script、範本、測試、`checkReleaseState`、說明文件，以及 `0.1.0` 的發佈與回覆 BuyLedger。
- 範圍外：Swift 版的 `release.yml`、Kotlin 函式庫的公開 API 與行為、`kotlin.yml`、OpenAI 與 Gemini（issue #20、#21）。

## Risks / Trade-offs

- [流程直接推 `main`，和 Swift 版的發版同時進行時，後推的一方會被拒絕] → Kotlin 版自己重試；Swift 版沒有寫入任何東西，重新執行即可，版號不會錯。寫進兩份說明。
- [沒有人在發佈前看過，錯誤的內容直接進到 Maven Central，不能刪除] → 使用者知道並接受。合併之前的 CI、`publish` 推送前的測試與試簽章、AI 回答的檢查擋下能自動判斷的錯誤；其他的錯誤發佈修正版。
- [推送之後才發現 Central 的 token 失效] → 計畫變成 `resume`，更新 secret 後手動執行一次。
- [上傳成功但等待逾時，下一次查 Maven Central 還查不到] → `resume` 會再上傳一次，依 Central「已發佈的版本不能修改」的規定會被拒絕，這次執行失敗；稍後再執行一次，查得到之後只建立 Release。Central 拒絕重複版本時的實際訊息沒有實測，第一次遇到時記進 README。
- [owner 沒有先到 Central Portal 確認就刪除 tag 重打，而舊的上傳還在發佈中、查不到] → 推送之前的檢查會通過，上傳被 Central 拒絕；這時再執行一次，`resume` 查得到版號而略過上傳，新的 tag 與 Release 就指向 Maven Central 上沒有的內容。上傳失敗的訊息與 README 寫明這時不要重新執行，改用更大的版號。考慮過把 commit 寫進 POM、由 `resume` 比對：要人工步驟做錯，又剛好在發佈中的那段時間才會發生，先不做；真的發生過再加。
- [AI 判錯等級] → 0.x 時最壞是破壞性變更只升 PATCH，或小修正升了 MINOR。CHANGELOG 補上說明，需要時再發一版。能事先判斷等級的 PR，直接在 PR 指定版號。
- [environment 沒有設好就合併] → 沒有 secrets，`publish` 在寫入之前失敗；設定好之後手動執行一次。
- [搬移 `release.sh` 的共用部分時改到 Swift 版的行為] → 搬移是獨立的任務，以既有的 185 個測試確認，再以 `dry_run` 試跑一次 Swift 的 workflow。

## Migration Plan

1. `add-android-library` 合併並封存，BuyLedger 確認需求（它的 7.1、7.2）。
2. 實作本 change，開 PR。
3. 合併之前，確認 Central Portal 的命名空間、token、GPG 金鑰（公鑰已上傳到 keyserver）與 `maven-central` environment 都準備好。
4. owner 同意後合併。合併改到 `kotlin/lkaikit/build.gradle.kts`，所以 workflow 立刻執行，以 `release-as-is` 發佈 `0.1.0`。請 owner 同意合併時要先說明這一點。
5. 確認 `0.1.0` 能取用之後回覆 BuyLedger。

**退回**：停用時在 GitHub 停用 `Kotlin Release` workflow，手動發佈的步驟仍在 `kotlin/README.md`。已經發佈的版本不能撤回，只能發佈修正版。
