開始之前：`add-android-library` 要已經合併並封存（`kotlin-library` 的主 spec 由它建立），BuyLedger 也已確認 target 與 Kotlin 版本。實作前讀 `docs/releasing.md` 與 `kotlin/README.md` 的「開發規範」。

**變更紀錄（2026-12-22，非任務）**：開始實作之前，使用者決定發佈完全自動，不需要核准。依 design「發佈完全自動，合併到 main 就是同意發佈」、「整個 workflow 一次只執行一個」、「寫入之前先確認內容沒有過期，推送被拒絕時重試」與「接續發佈之後自動開始下一次執行」改寫 2.1、2.2、2.3、4.1、5.1 與 7.1–7.3；它們取代了「發佈由 GitHub Actions 執行，每次由 owner 核准」與「concurrency 只用在 prepare」兩個決定。沒有取消或新增任務，編號不變。7.3 原本的「owner 核准後發佈」改成合併之後的確認。

## 1. 共用的發版 script

- [x] 1.1 依決策「共用的發版邏輯移到 release-lib.sh」，把 `release.sh` 中兩版相同的部分（訊息與 AI 文字的保護、模式與供應商的解析、`ask_lkai` 與 fallback、回答的檢查、版號比較與找上一版、報告與收尾）移到 `release-lib.sh`，`release.sh` 改成載入它，Swift 版的輸出、退出碼與推送的內容完全不變。`test-script-style.sh` 比對版號格式的檔案清單跟著檔案的搬移更新。驗證：搬移前後各執行一次 `run-tests.sh`，既有的 185 個測試都通過，而且沒有修改 `test-release.sh` 任何一個預期結果；`/bin/bash` 3.2 也通過；`shellcheck -x -s bash` 沒有訊息。
  - 結果（2026-12-22）：搬移前後各以 `/bin/bash` 3.2.57 執行全部測試，都是 185 個通過、0 個失敗；`test-release.sh` 沒有任何修改；`shellcheck -x -s bash` 沒有訊息。執行的電腦只有這一個 bash，bash 4 以上由 CI 執行時才測得到（runner 的 `bash` 是哪一版以 CI 為準）。
  - 補充（2026-12-23）：在本機的暫時 clone 以真的 `lkai` 與真的 `gh` 試跑搬移後的 `release.sh`（dry run）。多一個改到 `Sources/` 的 commit 時計畫是 `version-bump`、`0.3.1` → `0.3.2`；沒有那種 commit 時是 `nothing-to-release`。兩次都以 0 結束，工作目錄與 tag 沒有改變。GitHub 上的 `release.yml` 沒有修改，不另外試跑。
- [x] 1.2 `package-version.sh` 能讀寫 `gradle.properties` 的 `VERSION_NAME`：剛好一行才算找到，註解不算，失敗時不修改檔案；`LKAIKitInfo.swift` 的規則不變。驗證：`test-package-version.sh` 對 kotlin-release-automation「Read and change the Kotlin version」範例表的每一列各有一個測試，先失敗再通過；原有的測試不修改。
  - 結果（2026-12-22）：範例表 5 列各一個測試，另加一個讀 repo 真正的 `kotlin/gradle.properties` 的測試；修改前 5 個失敗（「兩行」那一列修改前也會因為找不到宣告而通過），修改後 16 個全部通過，原有的 10 個測試沒有修改。
- [x] 1.3 [after: 1.1] 依決策「Release Notes 以 CHANGELOG 的條目為準」，新增 `changelog.sh get` 與 `changelog.sh add`，滿足 requirement「Kotlin release notes and changelog」中讀取與加入條目的部分：只認 `## <版號>` 整行、加在所有舊條目之前、其他行不變、已有同版號的條目時失敗。驗證：`test-changelog.sh` 涵蓋「Read an entry of the changelog」的範例表與「Add an entry to the changelog」，並以 repo 真正的 `kotlin/CHANGELOG.md` 讀出 `0.1.0` 的條目。
  - 結果（2026-12-22）：`test-changelog.sh` 15 個測試，`changelog.sh` 還不存在時全部失敗，實作後全部通過。spec 沒有寫的情況以測試固定：同版號有兩個條目、條目是空的、Release Notes 有「## 」開頭的行時都失敗，檔案不變。`changelog.sh` 載入 `release-lib.sh`，沒有自己的一份版號格式。
- [x] 1.4 依決策「AI 的等級依 Kotlin 版自己的公開介面判斷」，`make-prompt.sh --product kotlin` 產生 Kotlin 版的 prompt，並新增 `kotlin-bump-level.md` 與 `kotlin-release-notes.md` 兩份範本，滿足 requirement「Kotlin bump level and release notes prompts」中 prompt 內容的部分；分類標題用 `### `。不加 `--product` 時的輸出不變。驗證：`test-make-prompt.sh` 新增「Kotlin change data leaves out the Swift package」、diff 超過上限、上一版的 tag 是 `kmp-<版號>` 與範本列出全部升級條件的測試；原有的測試不修改。
  - 結果（2026-12-22）：`test-make-prompt.sh` 新增 9 個測試，修改前 8 個失敗（用法錯誤那一個在修改前也會失敗結束，所以通過），修改後全部通過；原有的測試沒有修改。範本第一行的標記與 Swift 版相同，測試用的假 `lkai` 不必修改。`<diff>` 的路徑清單在 `make-prompt.sh` 另有一份，由 2.1 的測試比對它和 `kotlin-release.sh` 的清單相同。

## 2. Kotlin 版的發版 script

- [x] 2.1 [after: 1.1, 1.2, 1.3, 1.4] 依決策「計畫由 VERSION_NAME、tag 與 Release 決定」與「只有組成函式庫的檔案會觸發 Kotlin 發版」，新增 `kotlin-release.sh prepare`，滿足 requirement「Kotlin release plan」、「Kotlin release-relevant files」與「Kotlin release preparation writes nothing」：選出計畫、需要時請 AI 判斷等級並撰寫 Release Notes、印出報告、寫入 `GITHUB_OUTPUT`，不改任何東西。驗證：`test-kotlin-release.sh` 對兩張範例表的每一列各有一個測試，加上「Changes remain after a resumed version」、「Publish the first Kotlin version without an AI request」、「A version chosen by hand has no changelog entry」、「The AI release notes contain a version heading」、「The provider fails and the fallback answers a Kotlin request」、「Prepare a version bump」、「Release notes try to define an output」、「A new main source set is covered」與 kotlin-library「A Kotlin tag whose publication is not complete」；每個測試先失敗再通過。
  - 結果（2026-12-22）：`test-kotlin-release.sh` 40 個測試，`kotlin-release.sh` 還不存在時全部失敗，實作後全部通過；兩張範例表的 18 列各一個測試。`paths` 與 script 的清單相同的檢查在 4.1（那時才有 workflow）；這裡先檢查 `make-prompt.sh` 的清單與 script 相同、清單中的每一條在 repo 都存在、每個 `*Main` 資料夾都在清單中。
  - 和 `test-release.sh` 共用的測試工具函式搬到 `helpers.sh`；`test-release.sh` 只刪除搬走的函式，沒有修改任何預期結果。
- [x] 2.2 [after: 2.1] 依決策「先推送版號 commit 與 tag，再上傳到 Maven Central」與「寫入之前先確認內容沒有過期，推送被拒絕時重試」，新增 `kotlin-release.sh publish` 中從檢查到推送（含重試）的部分，滿足 requirement「Checks before a Kotlin publication」由 script 負責的檢查，以及「Kotlin version commit, tag and publication」的第 1 到第 3 步；同時新增假的 `gradlew`。驗證：`test-kotlin-release.sh` 涵蓋「Refuse to publish before anything is written」範例表的每一列、「Unrelated commits after the preparation」、「Publish a Kotlin version as it is」、「The checks fail before the push」、「A Swift version commit reaches main while the checks run」與「The push cannot succeed」範例表的每一列。
  - 結果（2026-12-22）：`test-kotlin-release.sh` 新增 19 個測試，實作前全部失敗，實作後全部通過；整套 273 個測試通過，`shellcheck -x -s bash` 沒有訊息。
  - 除了 spec 列出的情況，另外以測試固定：`prepare` 的輸出沒有傳進來或不合格式時失敗；試發佈的結果沒有新版號的 POM（生效的版號和檔案不同）或沒有簽章時，在推送之前失敗；CHANGELOG 已經有同一個版號時還原檔案再失敗。
  - 推送被拒絕之後先查 tag 是否已經在 remote，再查內容是否過期：推送其實已經成功、只是連線在回應之前中斷時，訊息才會是「tag 已經存在，請重新開始一次執行」。
- [x] 2.3 [after: 2.2] 完成 `kotlin-release.sh publish` 的上傳、接續、建立 Release 與開始下一次執行（依決策「接續發佈之後自動開始下一次執行」），滿足 requirement「Kotlin version commit, tag and publication」的第 4 到第 6 步、「Kotlin GitHub Release」（依決策「Kotlin 版的 GitHub Release 不標成 Latest」）與「Kotlin publishing credentials stay in the environment」由 script 負責的部分；新增假的 `curl`，並依 requirement「Release script test isolation」讓 `run-tests.sh` 在每個測試前清掉 `GITHUB_OUTPUT` 與 `ORG_GRADLE_PROJECT_*`。驗證：`test-kotlin-release.sh` 涵蓋「Publish a Kotlin version bump」、「Resume after a failed upload」、「Resume after a failed release creation」、「Maven Central cannot be queried」、「The Swift release stays the latest」與「Inspect the output of a publication」；`test-run-tests.sh` 涵蓋「Clear the provider credentials before each test」新增的變數。
  - 結果（2026-12-22）：`test-kotlin-release.sh` 新增 13 個測試、`test-run-tests.sh` 新增 1 個並擴充 2 個。實作前 11 個發佈的測試與 2 個清除變數的測試失敗；另外 2 個發佈的測試（不印憑證、無關的變更不開始下一次執行）在實作前也通過，因為那時還沒有上傳與下一次執行，實作後補上「Release 有建立」的斷言。整套 287 個測試通過，`shellcheck -x -s bash` 沒有訊息。
  - 另外在 `GITHUB_OUTPUT`、`LKAI_OPENAI_API_KEY`、`LKAI_CODEX_ACCESS_TOKEN`、`ORG_GRADLE_PROJECT_signingInMemoryKey` 都有值的 shell 執行一次，結果相同，`GITHUB_OUTPUT` 的檔案沒有產生。
  - 接續發佈在另一個 git worktree（暫存資料夾）取出 tag 的 commit，不切換目前的工作目錄，免得正在執行的 script 被 tag 那一版的內容取代。
  - 以真的 Maven Central 查證（2026-12-22）：`curl` 查詢還沒發佈的 `lkaikit-0.1.0.pom` 得到 404，查詢已發佈的 plugin POM 得到 200。

## 3. Gradle 的發佈檢查

- [x] 3.1 依決策「checkReleaseState 改成要求 tag 指向 HEAD」修改 `kotlin/lkaikit/build.gradle.kts`，滿足 requirement「Kotlin library publication to Maven Central」與「Kotlin library release tags」：tag 在 origin 上指向 `HEAD`、`HEAD` 在 origin 的 `main` 的歷史中才可以發佈，發佈的 task 等到 Central 回報已發佈才成功。驗證：在暫時的 repo（origin 是本機的 bare repo）對「Refuse to publish a state that cannot be released」範例表的每一列執行 `./gradlew :lkaikit:checkReleaseState`，結果逐列記在本任務下方；`publishToMavenCentral` 與 `publishAndReleaseToMavenCentral` 的 `--dry-run` 中，`checkReleaseState` 排在所有測試與上傳之前，`publishToMavenLocal` 不含它。
  - 結果（2026-12-22）：在暫時的 repo（origin 是本機的 bare repo）逐列執行 `./gradlew :lkaikit:checkReleaseState`。修改前，應該成功的兩列都失敗（舊的檢查要求 tag 不存在），修改後全部符合：
  
    | 狀態 | 結果 | 訊息 |
    | --- | --- | --- |
    | 乾淨，origin 的 tag 指向 `HEAD`，`HEAD` 等於 origin 的 `main` | 成功 | |
    | 乾淨，origin 的 tag 指向 `HEAD`，origin 的 `main` 有較新的 commit | 成功 | |
    | 有沒追蹤的檔案 | 失敗 | 工作目錄有沒有提交的修改或沒有追蹤的檔案 |
    | tag 指向 `HEAD`，但 `HEAD` 不在 origin 的 `main` 的歷史中 | 失敗 | HEAD 不在 origin 的 main 的歷史中 |
    | `VERSION_NAME` 是 `0.1` | 失敗 | 不是 MAJOR.MINOR.PATCH |
    | 命令列給 `-PVERSION_NAME=0.1.1` | 失敗 | 生效的 VERSION_NAME 不等於 gradle.properties 的 |
    | tag 只在本機 | 失敗 | origin 上沒有 tag kmp-0.1.0 |
    | 沒有 tag | 失敗 | origin 上沒有 tag kmp-0.1.0 |
    | origin 的 tag 指向別的 commit | 失敗 | 不是指向 HEAD |
    | （另加）annotated tag 指向 `HEAD` | 成功 | |
  
  - `--dry-run`：`publishToMavenCentral`、`publishAndReleaseToMavenCentral` 與 `publishAllPublicationsToMavenCentralRepository` 的 `checkReleaseState` 都排在三個測試 task、`check` 與所有上傳之前；`publishToMavenLocal` 不含它。
  - `DeploymentValidation.PUBLISHED`：看 plugin 0.37.0 的 bytecode 確認，`publishAndReleaseToMavenCentral` 依賴的 `enableAutomaticMavenCentralPublishing` 用的就是這個設定，會等到 Central 回報已發佈。實際的等待在 7.3 第一次發佈時才觀察得到。
  - 以一次性的 GPG 金鑰（ed25519，有密碼）實測推送前的試簽章：密碼正確時 28 個 `.asc`，`gpg --verify` 通過；密碼錯誤、沒有密碼、內容不是金鑰時 `publishToMavenLocal` 都以 1 結束，輸出沒有金鑰或密碼。建置資料夾留著上一次的簽章時，Gradle 會沿用而不重新簽章，所以只有乾淨的建置資料夾（runner 每次都是）測得出密碼錯誤。
  - spectra-exclude: kotlin-library / Refuse to publish a state that cannot be released / release states | Gradle build script 的檢查，repo 沒有測試 build script 的框架；以上表逐列執行的結果代替
  - spectra-exclude: kotlin-library / Publish locally without credentials | Gradle build script 的設定，由 6.1 實際執行 publishToMavenLocal 確認
  - spectra-exclude: kotlin-library / Resolve a published version | 要等 0.1.0 真的發佈到 Maven Central 才觀察得到，由 7.3 確認
  - spectra-exclude: kotlin-library / Inspect a Kotlin release tag | tag 要等第一次發佈才存在，由 7.3 確認；tag 指向的版號 commit 內容由 kotlin-release-automation / Publish a Kotlin version bump 的測試涵蓋

## 4. Workflow

- [x] 4.1 [after: 2.3, 3.1] 依決策「發佈完全自動，合併到 main 就是同意發佈」、「整個 workflow 一次只執行一個」與「憑證只出現在需要的 job」，新增 `.github/workflows/kotlin-release.yml`，滿足 requirement「Kotlin release workflow」：兩個 job、各自的權限與憑證、`maven-central` environment、`paths` 與手動輸入。驗證：`test-kotlin-release.sh` 讀出 workflow，涵蓋「The Kotlin workflow and script list the same patterns」與「Inspect the credentials of each job」，並確認 `publish` 的 environment 是 `maven-central`；`actionlint` 沒有訊息；主對話逐項對照 requirement 審閱。只有在 GitHub 上才觀察得到的「Nothing to publish skips the publish job」、「A dry run never reaches the publish job」、「A merge publishes without a manual step」與「A push by the Kotlin release workflow itself」在本任務下方記錄排除理由，合併之後在 7.2 與 7.3 觀察。
  - 結果（2026-12-22）：新增 6 個讀 workflow 的測試，檔案還不存在時 5 個失敗（另一個檢查 script 裡的 workflow 檔名，本來就正確），新增之後全部通過；整套 293 個測試通過，`actionlint` 沒有訊息。
  - 除了 spec 列出的情況，另外以測試固定：`prepare` 的五個輸出與 `publish` 的四個 `LKAI_RELEASE_*`、四個發佈憑證的名稱逐行對應（打錯 `publish` 這個輸出時，發佈的 job 只會被略過，看起來像沒有東西要發佈）。
  - `gh api` 查證（2026-12-22）：environment `maven-central` 只有 branch 限制這一條規則，沒有 required reviewer，所以不會停下來等核准。
  - spectra-exclude: kotlin-release-automation / Nothing to publish skips the publish job | job 要不要執行由 GitHub 判斷，本機觀察不到；`if` 條件與 `prepare` 的 `publish` 輸出各有測試，實際行為在 7.3 觀察
  - spectra-exclude: kotlin-release-automation / A dry run never reaches the publish job | 同上；`dry_run` 時 `publish` 輸出是 false 有測試。7.3 的試跑沒有可發佈的變更，只能觀察到 job 被略過；「有變更時試跑」要等下一次有變更時才觀察得到，不屬於任何任務
  - spectra-exclude: kotlin-release-automation / A merge publishes without a manual step | 是否等待核准由 GitHub environment 的設定決定，本機觀察不到；在 7.3 觀察
  - spectra-exclude: kotlin-release-automation / A push by the Kotlin release workflow itself | `GITHUB_TOKEN` 的推送不觸發 workflow 是 GitHub 的行為，本機觀察不到；7.3 觀察推送 tag 之後沒有新的執行，推送版號 commit 的情況要等第一次升版發佈，不屬於任何任務

## 5. 文件

- [x] 5.1 [after: 4.1] 說明文件與新的流程一致：`kotlin/README.md` 的「發佈」改寫成一次性準備（含建立 environment 與四個 secret 的步驟）、平常的發版（合併就是同意發佈，發佈之後不能撤回）與合併前檢查（這次合併會不會發佈、在本機試跑 `prepare`、和 Swift 版對帳的 `git log` 指令）、指定版號、失敗時怎麼接續、手動發佈的備案，並在「開發規範」加上升級發佈 plugin 要特別審查；`kotlin/CHANGELOG.md` 的開頭、根目錄 `README.md`、`AGENTS.md`、`docs/spectra/config.yaml` 與 `docs/releasing.md`（共用的 script、重送規則仍是一份、100 個 Release 的限制、兩個流程同時推 `main` 時的處理）中說明由 owner 在本機發佈的句子都更新；`AGENTS.md` 另外寫明請 owner 同意合併時要說明會不會發佈 Kotlin 版。驗證：`grep` 這些檔案找不到舊的說法；主對話逐段對照 spec 與程式審閱；文中可以在本機執行的指令實際執行一次。
  - 結果（2026-12-22）：`grep` 找不到「由 owner 在本機發佈」、「發佈（owner）」與「repo 與 CI 都沒有」這類舊的說法。文中可以在本機執行的指令實際執行過：列出 PR 改到的會發版的檔案、對帳的 `git log`、`gh secret list`（只讀名稱：environment 有四個發佈的 secret，repository secrets 沒有它們）與本機試跑 `prepare`；手動發佈與刪除 tag 的指令沒有執行。
  - 任務沒有列出、一併更新的檔案：`docs/adding-a-provider.md`（函式搬到 `release-lib.sh`；新增供應商時 `kotlin-release.yml` 也要加 secret）、`ci.yml` 與 `run-tests.sh` 中列出清除變數的註解。

## 6. 整體驗證

- [x] 6.1 [after: 5.1] 所有檢查通過，而且 AI 的部分以真的模型試過：`run-tests.sh` 在目前的 bash 與 `/bin/bash` 3.2 全部通過；`actionlint` 與 `shellcheck -x -s bash` 沒有訊息；`kotlin/` 的 `./gradlew check :lkaikit:compileKotlinIosArm64` 通過。另外在暫時的 clone 建立 `kmp-0.1.0` tag 與一個改到公開 API 的 commit，以真的 `lkai` 試跑 `kotlin-release.sh prepare`，等級是 `major`、Release Notes 的格式合格；再以 repo 目前的狀態試跑一次，計畫是 `release-as-is` 的 `0.1.0` 而且沒有呼叫 AI。結果與執行時間記在本任務下方。
  - 結果（2026-12-22）：
    - `run-tests.sh` 以 `/bin/bash` 3.2.57 執行，293 個測試全部通過（分成六組同時執行）。這台電腦只有這一個 bash，bash 4 以上由 CI 的 runner 執行時才測得到。
    - `actionlint` 與 `shellcheck -x -s bash` 沒有訊息；`kotlin/` 的 `./gradlew check :lkaikit:compileKotlinIosArm64 :lkaikit:publishToMavenLocal` 在沒有任何憑證時通過，本機的 Maven 資料夾有五個 artifact。
    - 以真的 `lkai`（`claude-opus-5-6`）在暫時的 clone 試跑 `prepare`，每個 clone 另有一個標題寫著 Swift 版破壞性變更的 commit，三次的等級與 Release Notes 都沒有把它算進去：
  
      | 變更 | 等級 | 新版號 | 時間 |
      | --- | --- | --- | --- |
      | `LKAIChatClient.invoke` 改名 | `major` | `0.2.0` | 6 秒 |
      | 新增公開常數 | `minor` | `0.1.1` | 16 秒 |
      | 只改 Gradle 的記憶體上限 | `patch` | `0.1.1` | 12 秒 |
  
      三次的 Release Notes 分類標題都是 `### `，格式合格。這三次以替身回答「`kmp-0.1.0` 有 Release」，其餘都是真的。
    - 以 repo 目前的狀態試跑：計畫是 `release-as-is`、版號 `0.1.0`，沒有呼叫 AI，1 秒。
    - 另外在暫時的 clone 演練 `publish` 的 `version-bump`（真的 git、真的 Gradle、一次性的簽章金鑰；`gh` 與 `curl` 是替身，不連 Maven Central）：17 秒完成測試、試簽章與推送，版號 commit 只改兩個檔案，author 是 `github-actions[bot]`，tag 指向它，工作目錄保持乾淨，輸出沒有任何憑證。`main` 再前進之後，從 tag 取出的 worktree 通過 `checkReleaseState`，`main` 最新的 commit 被拒絕。真正上傳到 Maven Central 還沒有執行過，由 7.3 確認。
    - 在 `GITHUB_ACTIONS=true`、`GITHUB_STEP_SUMMARY` 指向一個檔案時再執行一次：同樣 293 個通過，那個檔案沒有改變，輸出沒有以 `::` 開頭的行。
  - spectra-exclude: release-automation / Run the tests inside GitHub Actions | 觀察的對象是測試的執行程式自己，不能由它執行的測試觀察；以上一條的實際執行確認，CI 每次也在這個環境執行
  - spectra-exclude: kotlin-library / Refuse to publish a state that cannot be released | 同 3.1 的說明：以暫時的 repo 逐列實際執行代替
- [x] 6.2 [after: 6.1] 修正 `/spectra-review` 找到的問題，依決策「先推送版號 commit 與 tag，再上傳到 Maven Central」與「計畫由 VERSION_NAME、tag 與 Release 決定」：`version-bump` 與 `release-as-is` 的版號已經在 Maven Central 上、或查詢的回答不明時，`publish` 在推送之前失敗，只有 `resume` 可以略過上傳；`release-as-is` 的上一版沒有 Release 時，`prepare` 的報告寫出備註。`kotlin/README.md` 說明這兩種情況怎麼處理。驗證：`test-kotlin-release.sh` 涵蓋「Refuse to publish before anything is written」範例表新增的兩列、「A version published before its tag was deleted is not reused」與「A version chosen by hand passes over an unfinished one」，先失敗再通過；`run-tests.sh`、`actionlint`、`shellcheck -x -s bash` 全部通過。
  - 結果（2026-12-23）：`test-kotlin-release.sh` 新增 4 個測試、修改 1 個（升版改成在推送之前查詢 Maven Central），修改程式之前 5 個都失敗，之後全部通過；整套 297 個測試以 `/bin/bash` 3.2.57 通過，`actionlint` 與 `shellcheck -x -s bash` 沒有訊息。
  - 修改之前，「照原樣發佈、版號已經在 Maven Central 上」的測試以 0 結束，證實會把舊的內容當成發佈成功。
  - 同一次審查的兩個小地方也一併修正：`kotlin-release-notes.md` 的說明改成和程式相同（只有 `## ` 開頭的行會失敗）；五個新的 `.sh` 檔案加上執行權限，和同資料夾的其他 script 相同。
  - 複審（2026-12-23）：沒有 Critical，1 個 Warning 與 4 個 Suggestion 都處理了。Warning 是「太早刪除 tag 重打」還剩一條路，以上傳失敗的訊息、README 的步驟與 design 的風險說明處理，沒有加程式的檢查。另外修正查詢上一版 Release 失敗時報告的失敗步驟、README 中本機 tag 的處理與 script 開頭的說明，並補強 3 個測試、新增 1 個。整套 298 個測試通過，`actionlint` 與 `shellcheck -x -s bash` 沒有訊息；`kotlin/` 的 `check`、`compileKotlinIosArm64` 與 `publishToMavenLocal` 在 2026-12-23 重新執行一次，也都通過。

## 7. Owner 的設定、同意與第一次發佈

- [x] 7.1 owner 完成一次性準備：Central Portal 帳號與 `io.github.leoho0722` 命名空間、user token、GPG 金鑰並上傳公鑰，以及 GitHub 的 `maven-central` environment（只允許 `main`、四個 environment secret、沒有 required reviewer）。驗證：以 `gh api` 讀出 environment 的保護規則與 secret 的名稱（不讀值），與 `kotlin/README.md` 的清單相同，而且這四個名稱不在 repository secrets；簽章金鑰的公鑰可以從 Central 支援的 keyserver 查到；owner 確認命名空間在 Central Portal 顯示為已驗證。
  - 已確認（2026-12-23）：environment 只有 branch 限制這一條規則、四個 secret 的名稱正確，repository secrets 沒有它們；這台電腦上唯一一把 GPG 私鑰的公鑰，在 `keyserver.ubuntu.com` 與 `keys.openpgp.org` 都查得到。
  - 其餘兩項由 owner 在合併之前確認（2026-12-23）：命名空間已驗證、environment 的簽章金鑰就是這一把。`0.1.0` 發佈成功，下載的三個檔案都能以這把金鑰的公鑰驗證簽章，結果一致。
- [x] 7.2 [after: 6.2, 7.1] owner 同意後 commit、推送並開 PR，兩個 check 通過後，由 owner 同意才合併；請求同意時先說明合併會立刻把 `0.1.0` 發佈到 Maven Central，不能撤回。驗證：合併後 `Kotlin Release` 自動執行，摘要的計畫是 `release-as-is`、版號是 `0.1.0`，`publish` 沒有停下來等待；沒有新的 `release.yml` 執行；`LKAIKitInfo.version` 與 Swift 版的 tag 不變。
  - 結果（2026-12-23）：PR #23 的 CI 與 Kotlin 兩個 check 都通過（6 分 12 秒、4 分 54 秒），owner 同意後合併成 `b5a94e9`。合併後只有 `Kotlin Release` 執行（run 51204146340），計畫是 `release-as-is`、版號 `0.1.0`，沒有呼叫 AI；`publish` 在 `prepare` 結束 6 秒後開始，沒有等待核准。沒有新的 `release.yml` 執行，`LKAIKitInfo.version` 仍是 `0.3.1`，Swift 版的五個 tag 不變。
  - runner 的 `bash` 是 3.2.57，和開發的電腦相同，所以 bash 4 以上還沒有測過。
  - log 沒有憑證的內容，八處憑證都顯示成 `***`。
- [x] 7.3 [after: 7.2] 確認 `0.1.0` 發佈完成而且能取用；`publish` 失敗時依 `kotlin/README.md` 的步驟接續。驗證：`kmp-0.1.0` tag 與同名的 GitHub Release 存在，Latest 仍是 Swift 版；推送 tag 之後沒有新的 workflow 執行；發佈完成後以 `dry_run` 手動觸發一次，計畫是 `nothing-to-release`，`publish` 被略過；`git show kmp-0.1.0:kotlin/gradle.properties` 有 `VERSION_NAME=0.1.0`；只有 `google()` 與 `mavenCentral()` 的暫時 Android 與 KMP 專案可以解析並編譯（kotlin-library「Resolve a published version」）。`publish` 的執行時間與發佈到能下載的時間記在本任務下方。
  - 結果（2026-12-23）：
    - `prepare` 1 分 3 秒，`publish` 12 分 53 秒：推送前的測試與試簽章 5 分 20 秒，上傳並等到 Central 回報已發佈 7 分 3 秒。上傳完成後 6 分 8 秒，五個 artifact 在 `repo1.maven.org` 都查得到；Central 在 6 分 56 秒時回報已發佈。
    - `kmp-0.1.0` tag 指向 `b5a94e9`，`VERSION_NAME=0.1.0`；同名的 Release 內容就是 CHANGELOG 的條目，Latest 仍是 `0.3.1`；推送 tag 之後沒有新的 workflow 執行。
    - 只有 `google()` 與 `mavenCentral()`、沒有憑證的暫時專案可以解析並建置：minSdk 31、開啟 R8 的 Android App，以及 KMP 模組的 `iosArm64` 編譯與 `iosSimulatorArm64` framework，共 51 秒。
    - 發佈完成後以 `dry_run` 手動觸發一次（run 51207061239）：計畫是 `nothing-to-release`，`publish` 被略過，tag 與 Release 沒有改變。
- [x] 7.4 [after: 7.3] owner 同意後，以 Orca mail 回覆 BuyLedger 的「遷移到 KMP」對話：Maven 座標與版本、公開 API 摘要、target、minSdk 31、Kotlin 2.5.0 以上、engine 的選擇與 OkHttp 讀取逾時的建議，並說明還沒有在 Android 實機上執行過。驗證：orca 指令回報送出成功，送出的內容記在本任務下方，不含收件對話的 ID。
  - 結果（2026-12-23）：owner 同意後以 `orca agent send` 寄到「遷移到 KMP」對話，orca 回報 `accepted`，排在對話目前的工作之後。送出的內容：
  
    > LKAIKit 的 Android 可用版本已經發佈到 Maven Central，可以接入了。
    >
    > 座標：io.github.leoho0722:lkaikit:0.1.0
    > - 只要 google() 與 mavenCentral()，不需要憑證。common 與 Android 模組都寫這一個座標，Gradle 會依 target 選平台的 artifact。
    > - 另外要自己加 Ktor engine（版本請和 Ktor 3.6.3 一致）：Android 用 io.ktor:ktor-client-okhttp:3.6.3，iOS 用 io.ktor:ktor-client-darwin:3.6.3。
    >
    > 需求
    > - Kotlin 2.5.0 以上、JVM 17。
    > - target：Android（minSdk 31、以 compileSdk 37 建置）、JVM、iosArm64、iosSimulatorArm64。沒有 iosX64。
    >
    > 公開 API（套件 io.github.leoho0722.lkaikit，Anthropic 在 .anthropic）
    > - LKAnthropicClient(apiKey: String, engine: HttpClientEngine)：實作 LKAIChatClient。金鑰與 HTTP engine 都由 App 傳入，沒有單例；engine 由 App 擁有並關閉。
    > - LKAIChatClient.stream(request): Flow<LKAIChatStreamEvent>：冷的 Flow，每次 collect 送出一次請求。依序交出 TextDelta(text)，最後交出一次 Finished(completion)。
    > - LKAIChatClient.invoke(request): LKAIChatResponse（suspend）：等整段回答，回傳 text 與 completion。
    > - LKAIChatRequest(model, messages, systemPrompt = null, maxOutputTokens, effort = null)。
    > - 錯誤只有一種型別 LKAIException，種類有 InvalidApiKey、PermissionDenied、RateLimited(retryAfter)、QuotaExceeded、ServiceUnavailable(statusCode, retryAfter)、InvalidRequest、Refused、Transport、InvalidResponse；isRetryable 表示原樣重送有沒有機會成功。之後可能新增種類，when 請寫 else。
    > - 取消收集時 HTTP 請求跟著中斷，CancellationException 原樣傳遞，不會包成 LKAIException。
    >
    > 接入時要注意
    > - OkHttp engine 預設的讀取逾時只有 10 秒，模型思考較久時會失敗。建議：OkHttp.create { config { readTimeout(60, TimeUnit.SECONDS) } }
    > - 金鑰與請求網址不會出現在 LKAIException 的 message 與 toString()。但 Transport 的 cause 是 engine 原本的例外，文字可能含端點網址，所以 log 只記 message，不要把整個例外交給 Log.e。
    > - 不要替 engine 加上會記錄標頭的 logging interceptor，它會印出 x-api-key。
    >
    > 驗證狀態
    > - 已確認：從 Maven Central 下載後，minSdk 31、開啟 R8 的 Android App 與 KMP 模組都能建置；JVM、Android host 與 iOS 模擬器都以真的 Anthropic API 測試過。
    > - 還沒確認：沒有在 Android 實機或模擬器上執行過。接入後如果在實機上遇到問題，請回報。
    >
    > 使用範例與完整說明：https://github.com/leoho0722/LKAIKit/blob/main/kotlin/README.md
    > 之後的版本會在 LKAIKit 合併 Kotlin 版的變更後自動發佈，版本紀錄在同一個資料夾的 CHANGELOG.md。目前只有 Anthropic，OpenAI 與 Gemini 在 roadmap（issue #20、#21）。
