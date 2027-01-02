<!-- SPECTRA:START v1.6.0 -->

# Spectra Instructions

This project uses Spectra for Spec-Driven Development(SDD). Specs live in `docs/spectra/specs/`, change proposals in `docs/spectra/changes/`.

## Use `$spectra-*` skills when:

- An explicitly requested Spectra decision needs structure → `$spectra-discuss`
- An explicitly requested Spectra decision needs more than one session → `$spectra-map`
- User explicitly requests a Spectra change proposal → `$spectra-propose`
- Continue tasks for an identified change → `$spectra-apply`
- Update requirements or plans for an identified change → `$spectra-ingest`
- Check implementation matches artifacts → `$spectra-verify`
- An identified change has implementation ready for code-quality review → `$spectra-review`
- Analyze artifact consistency before coding → `$spectra-analyze`
- A security audit of changed code is explicitly requested → `$spectra-audit`
- Check stale changes before resuming → `$spectra-drift`
- Systematic debugging is explicitly requested, or a failure persists after two focused attempts → `$spectra-debug`
- An identified change has every task done and verified → `$spectra-archive`
- Commit only files related to a specific change → `$spectra-commit`

Explicit skill invocation takes precedence. Apply existing authorization within its unchanged scope.

## Workflow

discuss? → propose → apply ⇄ ingest → verify / review → archive

- `discuss` is optional — skip if requirements are clear
- `map` takes the place of `discuss` when the open decisions need more than one session
- Requirements change mid-work? `ingest` → resume `apply`. When the user drafted the change in plan mode (`/plan`), that plan is the `ingest` source.

## Parked Changes

Changes can be parked（暫存）— temporarily moved out of `docs/spectra/changes/`. Parked changes won't appear in `spectra list` but can be found with `spectra list --parked`. To restore: `spectra unpark <name>`. The `$spectra-apply` and `$spectra-ingest` skills disclose parking and restore when the named operation is already explicitly requested; respect a known refusal, otherwise ask for missing authorization.

<!-- SPECTRA:END -->

# AGENTS.md

這份檔案給在這個 repo 工作的 coding agent 參考；Claude Code 經由 `CLAUDE.md` 匯入同一份內容。最上方的 Spectra 區塊由 Spectra 產生，不要手動修改。

## 專案說明

LKAIKit 是 Leo Ho 個人專案使用的 Swift Package，以一組和供應商無關的對話介面整合 Anthropic、OpenAI 與 Google Gemini；另有只給 `lkai` 使用的 Codex，App 用不到。使用 Swift 6（swift-tools-version 6.2），支援 iOS 26.0+ 與 macOS 26.0+。

- `LKAIKit` library：給 iOS App 整合，App 只要 `import LKAIKit`。
- `lkai` executable（`LKAIKitCLI` target）：給 CI/CD 使用；這個 repo 的發版流程用它請 AI 判斷升級等級、撰寫 Release Notes。`--provider` 認得 `anthropic`、`openai`、`google` 與 `codex`；`codex` 用 ChatGPT 方案的額度，只用在私有 repo 的 CI 與本 repo 發版的 fallback。
- Kotlin 版（`kotlin/`）：Kotlin Multiplatform 的 Gradle 專案，單一模組 `lkaikit`，給 Android 與 KMP 專案使用，有 Anthropic、OpenAI 與 Gemini 三家（沒有 Codex 與 `lkai`）。座標 `io.github.leoho0722:lkaikit`，版號只寫在 `kotlin/gradle.properties` 的 `VERSION_NAME`，與 Swift 版分開；取用端需要 Kotlin 2.5.0 以上與 JVM 17，target 有 Android（minSdk 31）、JVM、`iosArm64`、`iosSimulatorArm64`。工具的版本寫在 `kotlin/gradle/libs.versions.toml` 與 Gradle wrapper；取用、開發規範與發佈步驟見 `kotlin/README.md`。

只能在 macOS 上建置與測試：Swift 版的網路層依賴 Linux 沒有的 `URLSession.bytes(for:)`，Kotlin 版的 iOS target 要用 Xcode 編譯。

## 常用指令

```bash
swift build
swift test                                        # 沒有設定金鑰時，實際 API 測試顯示為略過
swift test --filter LKAIOpenAITests               # 只跑一個測試 target
swift test --filter LKOpenAIClientStreamTests     # 只跑一個 suite；也可以直接給測試函式的名稱
bash .github/scripts/release/tests/run-tests.sh   # 發版 script 的 bash 測試（一次跑全部）
```

- 測試使用 Swift Testing，測試函式以中文命名（「受測對象_情境_預期結果」），`--filter` 可以直接給這個名稱。
- 實際 API 測試只在設定 `LKAI_ANTHROPIC_API_KEY`、`LKAI_OPENAI_API_KEY`、`LKAI_GEMINI_API_KEY` 或 `LKAI_CODEX_ACCESS_TOKEN` 時執行，會產生費用（codex 用的是方案額度，不另外計費）。前三家的金鑰存在 Keychain，service 名稱是 `lkai-anthropic-api-key`、`lkai-openai-api-key`、`lkai-gemini-api-key`：

  ```bash
  LKAI_GEMINI_API_KEY="$(security find-generic-password -s lkai-gemini-api-key -w)" swift test --filter LKGeminiClientLiveTests
  ```

- codex 的 access token 從發出起最多約 10 天就到期，不存 Keychain，從 Codex CLI 維持最新的 `~/.codex/auth.json` 讀取，模型是 `gpt-6-luna`：

  ```bash
  LKAI_CODEX_ACCESS_TOKEN="$(jq -r .tokens.access_token ~/.codex/auth.json)" swift test --filter LKOpenAICodexClientLiveTests
  ```

- 執行 `lkai`：兩個 `swift build` 都要加 `-c release`；`lkai` 執行時讀旁邊的 resource bundle，要留在建置資料夾執行。

  ```bash
  swift build -c release --product lkai
  "$(swift build -c release --product lkai --show-bin-path)/lkai" --provider anthropic -m <模型> -p "<提示詞>"
  ```

- iOS 模擬器建置：`.swiftpm/xcode/package.xcworkspace` 的 `LKAIKit` scheme。
- 改了 workflow 或 shell script 之後，執行 `actionlint` 與 `shellcheck -x -s bash`。
- Kotlin 版的指令在 `kotlin/` 執行（需要 JDK 17 以上、Android SDK 與 Xcode 27）：

  ```bash
  ./gradlew check                    # JVM、Android host 與 iOS 模擬器的測試；沒有金鑰時實際 API 測試不呼叫 API
  ./gradlew :lkaikit:jvmTest --tests 'io.github.leoho0722.lkaikit.anthropic.LKAnthropicClientStreamTest'
  ./gradlew :lkaikit:publishToMavenLocal   # 不需要憑證，也不簽章
  ```

- Kotlin 版的實際 API 測試：iOS 模擬器只收到 `SIMCTL_CHILD_` 開頭的環境變數，所以每一家的兩個變數都要設（以下以 Anthropic 為例，OpenAI 與 Gemini 換成 `LKAI_OPENAI_API_KEY`、`LKAI_GEMINI_API_KEY` 與各自的 Keychain service）；iOS 要先開機一台模擬器並加 `-Plkaikit.iosSimulatorDevice=booted`（KGP 預設的 `--standalone` 模式無法驗證 TLS 憑證，原因見 `kotlin/README.md`）。有金鑰時 build script 讓測試 task 每次都執行，不必加 `--rerun`：

  ```bash
  xcrun simctl boot <模擬器的 UDID>
  KEY="$(security find-generic-password -s lkai-anthropic-api-key -w)"
  LKAI_ANTHROPIC_API_KEY="$KEY" SIMCTL_CHILD_LKAI_ANTHROPIC_API_KEY="$KEY" ./gradlew -Plkaikit.iosSimulatorDevice=booted check
  xcrun simctl shutdown <模擬器的 UDID>
  ```

## 架構

```
LKAICore ← LKAIAnthropic / LKAIOpenAI / LKAIGemini ← LKAIKit（總成）← LKAIKitCLI（lkai）
LKAICore ← LKAITestSupport（測試共用，不屬於任何 product）
```

- 供應商 target 只依賴 `LKAICore`，彼此不互相依賴。`LKAIKit` 只有 `Exports.swift`，以 `@_exported import` 重新匯出所有 library target。library 這一側不依賴外部套件，`swift-argument-parser` 只有 `LKAICommand.swift` 匯入。
- **對話的共同流程**：App 只面對 `LKAIChatClientProtocol`。`stream(_:)` 依序交出 `.textDelta`，最後交出一次 `.finished`；`invoke(_:)` 是把串流彙整起來的預設實作。供應商的 client 遵循 `LKAIServerSentEventChatStreaming`，只提供 `httpClient`、`credential`、`makeURLRequest(for:)`、`httpError(statusCode:headers:body:)`、`makeEventMapper()` 五項，`stream(_:)` 只寫 `makeStream(for: request)` 一行。請求驗證、送出、錯誤分類、SSE 解析與遮蔽錯誤文字中的憑證（以 `credential` 比對）都在 `LKAICore` 的 `makeStream(for:)`；每條串流的事件狀態與結束判斷，由供應商的 mapper（遵循 `LKAIServerSentEventMapping`）持有。
- **Codex**：`LKOpenAICodexClient` 放在 `LKAIOpenAI`、不是新 target，型別與成員最高只到 `package`，所以 `lkai` 用得到，`import LKAIKit` 的 App 看不到（沒有改 `Exports.swift`）。請求內容、串流事件與 OpenAI 格式的錯誤內容和 `LKOpenAIClient` 共用四個型別：`LKOpenAIResponsesRequestBody`、`LKOpenAIStreamEvent`、`LKOpenAIStreamState` 與 `LKOpenAIErrorBody`。client 只用 access token；`lkai` 從 `--apiKey` 或 `LKAI_CODEX_ACCESS_TOKEN` 取得，不讀 `auth.json`、不更新 token，並在送出前拒絕已到期或 5 分鐘內到期的 token。
- 整個 package 只有 `LKAIChatStream.init(producing:)` 建立 `Task`，供應商不可以自己建立。錯誤一律以 typed throws 丟出 `LKAIError`。
- 測試以各家 client 的 `package init(apiKey:httpClient:…)`（Codex 與 Anthropic 的 access token 是 `init(accessToken:httpClient:…)`）注入 `LKAITestSupport` 的 `LKAIMockHTTPClient`，不連網。
- 金鑰一律以 `LKAIAPIKey` 保存，不用 `String`；能讀原始值 `unredactedValue` 的位置有限定，見 `docs/adding-a-provider.md` 第 3 章。
- **`lkai`**：`LKAICommand.run()` 是唯一讀環境變數、建立 `URLSession` 與標準輸出入的地方，其餘流程在 `execute(environment:makeClient:output:)`，測試從參數注入替身。`lkai` 對 `LKAICore` 的 `LKAIError`、`LKAIFinishReason`、`LKAIChatStreamEvent` 三個 enum 刻意列出每個 case、不寫 `@unknown default`，在這三個 enum 增減 case 時它會編譯失敗；`LKAIEffort` 增減 case 時，編譯失敗的是三個供應商 target 的 `switch`，`lkai` 的 `--effort` 會自動多或少一個值。
- **Kotlin 版**：`kotlin/lkaikit` 的程式全部在 `commonMain`，平台的 source set 只有「哪些例外算連線失敗」的 `actual`。套件 `io.github.leoho0722.lkaikit` 放與供應商無關的型別與共同流程，`.anthropic`、`.openai`、`.gemini` 三個子套件各放一家供應商，彼此不互相依賴（由 `LKAIPackageDependencyJvmTest` 檢查）。共同流程（請求檢查、送出、錯誤分類、SSE 切行與解析、遮蔽錯誤文字中的金鑰）是 internal 的 `LKAIServerSentEventChatStreaming.makeStream`，對應 Swift 的同名 protocol；`stream` 回傳冷的 `Flow`（`channelFlow`），取消時 `CancellationException` 原樣傳遞。App 注入 Ktor 的 `HttpClientEngine`，每次收集建立並關閉自己的 `HttpClient`，不關閉 engine；測試注入 `MockEngine`，不連網。錯誤是單一的 `LKAIException`，之後可能新增種類的型別是建構子為 `internal` 的抽象類別、不用 `sealed`。
- **CI**：每個 PR 在 `xcode-27` runner 上試跑本 repo 的 setup action（`action.yml`），再執行 `swift test` 與發版 script 的測試；`kotlin.yml` 另外在同一種 runner 以 JDK 17 執行 Kotlin 版的 `./gradlew check :lkaikit:compileKotlinIosArm64`（`check` 不編譯只能在實機執行的 `iosArm64`）。兩個 workflow 都不提供任何真實金鑰。
- **發版**：push 到 `main` 時，`release.yml` 執行 `.github/scripts/release/release.sh`，依 `LKAIKitInfo.version`（`Sources/LKAICore/LKAIKitInfo.swift`，版號的唯一來源）與 tag 決定要不要發版。只有改到組成產品的檔案（`Sources/`、`Package.swift`、`Package.resolved`、`action.yml`）時才發版，其他檔案都不發版，規則見 `docs/releasing.md` 3.1。主要供應商沒有回答時，改用 repository variables 設定的 fallback 重送一次（規則見 `docs/releasing.md` 3.5）；本 repo 的 fallback 是 codex，token 是 secret `LKAI_CODEX_ACCESS_TOKEN`。Kotlin 版不經過這個流程，任何變更都不影響 Swift 版號（`release.sh` 只把名稱是 `MAJOR.MINOR.PATCH` 的 tag 當成版本 tag）。
- **Kotlin 版的發版**：合併改到 Kotlin 函式庫的檔案（清單是 `kotlin-release.yml` 的 `paths`）時，`kotlin-release.yml` 執行 `.github/scripts/release/kotlin-release.sh`，**不需要核准就發佈到 Maven Central，不能撤回**，並建立 `kmp-<版號>` tag 與 GitHub Release。請 owner 同意合併 PR 時，一定要寫明這次合併會不會發佈 Kotlin 版。發佈的憑證只在 GitHub 的 environment `maven-central`。兩版共用的發版邏輯在 `release-lib.sh`，說明見 `kotlin/README.md` 的「發佈」。

## 規則

完整的規則寫在 `docs/spectra/config.yaml` 的 `context`，以下是改任何程式都會用到的部分：

- **命名**：模組是 `LKAI<名稱>`；非供應商 target 的頂層型別是 `LKAI<名稱>`，供應商 target 的是 `LK<供應商><名稱>`（例如 `LKOpenAIClient`）；型別不可以和任何模組同名。
- **不可以**：在 public 層級擴充本 package 以外的型別；宣告 public 或 package 層級的頂層函式；在 `LKAICore` 以外讓外部型別遵循本 package 的 public protocol。
- **API 演進**：預期會新增 case 的公開 enum 標 `@nonexhaustive`；公開 struct 新增欄位時，`public init` 的新參數給預設值；`0.1.0` 已經發佈，之後要替公開 enum 的 case 加資料時改用 struct。供應商的 change 不可以為了自己的格式修改 `LKAICore` 的共用公開型別。
- **Swift 寫法**：依 ios-dev-kit skill 的規範。
- **換行字元的用語**：註解、測試名稱與文件指特定的換行字元時寫 CR、LF、CRLF，不寫「回車」，也不用「換行」代表 LF；泛指一行結束或任何換行字元時（例如「去掉前後的空白與換行」）寫「換行」。
- **測試**：每個測試上方依 spec 加 `// spectra-scenario: <capability> / <情境>`。
- **shell 與 workflow**：寫法的限制（相容 bash 3.2 等）寫在每支 script 開頭的註解，`test-script-style.sh` 會檢查其中一部分；workflow 的第三方 action 以完整的 commit SHA 固定，`${{ }}` 先以 `env` 傳入再使用。
- **Spectra 文件**：proposal、design、tasks 以正體中文撰寫；spec 的 Scenario 依序用 `- **GIVEN**`、`- **WHEN**`、`- **THEN**`，額外的條件或結果用 `- **AND**`。

## 改之前先讀

- 修改或審查憑證、端點、送給供應商的內容、模型輸出的處理、`lkai`、`action.yml`、CI 或發版流程：先讀 `docs/SECURITY.md`（要保護什麼、不能信任的來源、已接受的風險），它的「什麼時候更新」成立時在同一個 PR 更新它。
- 新增供應商，或修改 chat-client spec、任一供應商 spec、`LKAICore` 的共同流程、`lkai`：開始前讀 `docs/adding-a-provider.md`，封存前把新的查證結果與決定更新回去。
- 修改 chat-client 或任一供應商的 spec，或 `Sources/LKAICore` 共同流程、任一供應商 target 的行為（不改 spec 的修正也算）：依 `kotlin/README.md`「開發規範」中「和 Swift 版同步」的對照表，檢查 Kotlin 版對應的 spec 與程式要不要跟著改（表中沒有的不用，例如 Codex）。反過來，修改 Kotlin 版的行為或查到某一家 API 的新事實時，檢查 Swift 版的 spec 與 `docs/adding-a-provider.md` 第 4 章那一家的欄位。Kotlin 版是 Swift 版的移植，兩版各以自己的 spec 為準，一邊改了另一邊不會自動跟著改；決定不跟時在 proposal 寫明。
- 修改 `kotlin/`：開始前讀 `kotlin/README.md` 的「開發規範」與「延後處理的事項」（有幾項的觸發條件在 `kotlin/` 以外，例如 Swift 版新增結束原因）；改了 Gradle、AGP、Kotlin 或依賴的版本時，確認 `kotlin/README.md` 的需求與安裝兩節；升級 Gradle plugin 或 wrapper 時依「開發規範」特別審查，發佈時它們在有簽章金鑰的 job 中執行。
- 修改 `LKAIOpenAI` 中與 Codex 共用的四個型別（`LKOpenAIResponsesRequestBody`、`LKOpenAIStreamEvent`、`LKOpenAIStreamState`、`LKOpenAIErrorBody`）：開始前讀 `docs/adding-a-provider.md` 第 3 章「沿用那一家的實作」那一條的反向義務，Codex 沒有自己的一份，它們一改，Codex 的行為跟著改。
- 修改 release-automation spec、`release.yml` 或 `.github/scripts/release/`：開始前讀 `docs/releasing.md`，封存前更新它。修改 kotlin-release-automation spec、`kotlin-release.yml`、`kotlin-release.sh` 或共用的 `release-lib.sh` 時，另外讀 `kotlin/README.md` 的「發佈」並更新它。
- 在 `Package.swift` 或 `Package.resolved` 加入或升級外部依賴、build tool plugin 或 macro：開始前讀 `docs/releasing.md` 5.2 的「延後處理的事項」，那裡說明哪些情況算觸發（依賴讓 `lkai` 的建置用到 build tool plugin 或 macro 算；一般的 library 依賴不算，要評估的是信不信任它）。發版的 `swift build` 在有 AI 憑證與 `GH_TOKEN` 的「發版」step 執行，這類依賴的第三方程式會看得到它們。
- 權威順序：spec（`docs/spectra/specs/`）優先於 `docs/adding-a-provider.md`、`docs/releasing.md` 與 `kotlin/README.md`，它們優先於 `docs/SECURITY.md`（已接受的風險以它為準），再優先於封存的 design（`docs/spectra/changes/archive/`）。

## 程式碼審查

根目錄的 `REVIEW.md` 是 Claude Code `/code-review` 的審查指示，讀的是 `origin/main` 上的版本，所以修改要合併並 `git fetch` 之後才生效。對話要從這個 repo 或它的 worktree 開始才會自動套用；從其他資料夾開始的對話，先執行 `git show origin/main:REVIEW.md` 讀出內容，再依它審查。

- **每次開 PR 都要審查**：開完 PR 就執行一次 `/code-review <等級>`，只改文件的 PR 也一樣，合併前必須跑完。等級依 PR 內容決定，符合多項時取最高的，並在回報時寫明選了哪一級與理由：
  - `low`：只改措辭、排版或註解，不改變規則、指令與數值。
  - `medium`：改到規則、spec 或操作步驟的文件、測試，或單一型別內影響範圍小的修正。
  - `high`：新功能、行為或公開 API 變更、錯誤分類、依賴升級，或同時影響兩個以上供應商、Swift 與 Kotlin 兩版的改動。
  - `xhigh`：發版的 workflow、script 與 `action.yml`、CI 的權限與 secret、憑證的保存、送出與遮蔽，以及串流的取消與並行。
  - `max` 與 `ultra` 只在使用者指定時使用。
- **要修的意見**：Important、程式風格，以及指出文件寫錯事實的意見，都要在合併前處理好。
- **需要再審一輪時只審新的差異**：例如 `/code-review <等級> <上次審查的 commit>..HEAD`，等級依新的差異決定。修正改到規則、指令、數值或程式行為時要再審一輪，只改措辭或排版時不必。同一個 PR 審滿三輪還有要修的意見時，停下來向使用者回報，先檢討做法再繼續。
