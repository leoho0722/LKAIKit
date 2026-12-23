## Context

Kotlin 版（`kotlin/lkaikit`）目前只有 Anthropic。`add-android-library` 把它分成共同流程（`LKAIServerSentEventChatStreaming.makeStream`：請求檢查、送出、錯誤分類、切行、UTF-8 解碼與 SSE 解析）和供應商的部分（請求內容、事件對應、錯誤對應），供應商只提供四項：`engine`、`configureRequest`、`httpError`、`makeEventMapper`。所以新增供應商不必改共同流程的程式，要改的是兩件事：共用的規則現在寫在 Anthropic 的 spec，共同流程的測試也都透過 `LKAnthropicClient`。

**移植的來源**：Swift 版 `Sources/LKAIOpenAI`、`Sources/LKAIGemini` 與 `openai-provider`、`gemini-provider` 兩份 spec（Swift 版 `0.3.1`）。Swift 版的 Codex 只給 `lkai` 使用，不移植。

**查證結果（2026-12-23）**：

- Swift 版兩家的實際 API 測試各 3 個全部通過，API 的行為和 Swift 版的 spec 一致。
- 沒有使用真的金鑰的請求（空字串與錯誤的金鑰）：OpenAI 對空字串金鑰回 401 `invalid_api_key`；Gemini 對空字串金鑰回 403、Google 通用格式的 `ACCESS_DENIED`，對錯誤的金鑰回 400、Google 通用格式的 `API_KEY_INVALID`。三種都落在 spec 的規則內。
- OpenAI 的錯誤代碼文件多了 `api_key_spend_limit_exceeded`（HTTP 429，API 金鑰達到每月花費上限），Swift 版的清單沒有。`incomplete_details.reason` 的文件多了 `max_messages`、`steered`、`reasoning_deadline_exceeded`，都屬於「其他值」。
- Gemini 的 12 個攔截代碼、標準代碼與互動狀態都沒有變。

**既有決定**：`add-android-library` 的「單一模組 lkaikit，套件分 core 與 anthropic」「HTTP 層注入 Ktor 的 HttpClientEngine，每次收集建立並關閉自己的 HttpClient」「SSE 的切行與解析照 Swift 版移植」與 `04-add-gemini-provider` 的「文字只取 model_output 步驟的 text 片段，步驟類型依 step.start 的 index 記錄」「事件的巢狀欄位只在用得到時才解碼」都仍然有效，本 change 沿用。

## Goals / Non-Goals

**Goals:**

- Android 與 KMP 的 App 能以同一個 `LKAIChatClient` 介面使用 OpenAI 與 Gemini，換供應商只換 client。
- 共用的規則只在一處：spec 在 `kotlin-chat-client`，程式在共同流程，測試用假的供應商。之後再加供應商時，只寫那一家自己的 spec、程式與測試。
- 兩家的實作互不相依，可以平行進行、各自驗證。

**Non-Goals:**

- Codex、Swift 版 `LKAnthropicClient` 的拒答備援、工具呼叫、圖片與檔案輸入。
- 修改 Swift 版。和 Swift 版不同的四點寫進文件，由之後修改 Swift 版的 change 決定（見 proposal）。
- 讓 App 指定端點或 API 版本。
- 每家各發佈一個 artifact。三家共用一個 artifact，和 Swift 版的 `import LKAIKit` 相同；沒有用到的 client 由 R8 移除。
- 改變 `VERSION_NAME` 或手寫 `CHANGELOG.md`。版號與 Release Notes 由合併後的自動發版決定。

## Decisions

### 兩家供應商是同一個模組的兩個套件，合成一次發佈

`io.github.leoho0722.lkaikit.openai` 與 `io.github.leoho0722.lkaikit.gemini` 放在現有的 `lkaikit` 模組。沿用 `add-android-library` 的單一模組：供應商不帶任何額外的依賴，分成多個 artifact 只會讓取用端多寫座標、讓版本要彼此對齊。

兩家放在同一個 change 與同一個 PR。它們共用同一批準備工作與文件修改，合成一次發佈，Maven Central 只多一個版本。替代方案是每家一個 change：準備工作要屬於其中一個，另一個得等它合併，而且要發佈兩次。

### 所有 client 共用的規則寫在 kotlin-chat-client

`kotlin-anthropic-provider` 裡有三項其實是共同流程的規則：HTTP 的收送方式（engine、`HttpClient` 的生命週期、不跟隨轉址、錯誤內容最多 65,536 位元組）、切行與 UTF-8 解碼、SSE 解析。它們移到 `kotlin-chat-client` 的「Kotlin HTTP exchange」與「Kotlin event stream decoding」，三家供應商的 spec 只引用。

替代方案是每家的 spec 各寫一份。那樣改一條共用規則要改三份 spec，漏改時彼此矛盾，而程式其實只有一份。

這份 spec 開頭的 Purpose 沒有提到新移入的兩項，而 delta spec 不能修改既有 spec 的 Purpose，所以封存之後直接在 `docs/spectra/specs/kotlin-chat-client/spec.md` 補上。

`kotlin-chat-client` 原本有七條 requirement 的情境以「an Anthropic client」與 Anthropic 的 JSON 描述，一併改成適用於任何 client；規則本身都不變，只有一句照程式修正：Anthropic 的 spec 寫 3xx 直接用預設分類，現有的程式其實和其他非 2xx 一樣，先交給供應商的規則，認不得才用預設分類，新的文字照程式寫（三家的規則都不會認得 3xx 的內容時，結果相同）。金鑰保護留在各家的 spec，因為標頭名稱不同，檢查的程式（`LKAIApiKey.headerValue()`）仍只有一份。

### 共同流程的測試使用假的供應商

`commonTest` 新增 `LKAIFakeChatClient`：以同一個 `makeStream` 驅動、格式最簡單的假供應商，只有測試看得到。它的事件是一行 JSON，能表示一段文字、結束（原因、用量、模型）、拒答與錯誤（代碼、訊息）；HTTP 400 的 JSON 錯誤內容分類成 `InvalidRequest`，其他交給預設分類。

共同流程的測試（請求檢查、取消、傳輸失敗、預設分類、不認得的錯誤、轉址、engine 重用、錯誤內容上限、行尾與分段）都改用它。這樣 Anthropic 的格式改變不會影響共同流程的測試，共同流程的測試也不會因為某一家的格式而測不到某條路徑。替代方案是每家各跑一次共同流程的測試：同一份程式測三次，失敗時分不出是誰的問題。

各家自己的測試只測自己的格式，並各保留一個「兩個 client 各用自己的 engine 與金鑰」的測試，因為它要看各家的標頭。

### 套件的依賴方向以 JVM 測試檢查

`LKAIPackageDependencyJvmTest` 讀 `src/*Main` 的每個 Kotlin 檔，確認共用套件的檔案沒有出現任何供應商套件的名稱、供應商套件的檔案沒有出現另一家的名稱；比對的是完整的套件名稱（例如 `io.github.leoho0722.lkaikit.openai`），所以說明文字提到供應商的名字不受影響。供應商套件的清單由資料夾得出，之後新增供應商時自動納入；讀不到任何檔案，或清單裡沒有已知的供應商時，測試也失敗，避免路徑改變後什麼都沒檢查卻通過。`src/*Main` 的檔案宣告成 `jvmTest` 的輸入，只改 iOS 或 Android 的檔案時測試也會重跑。

替代方案是分成多個 Gradle 模組，由編譯器保證；那樣要改變 artifact 的結構。另一個是加入 Konsist 之類的工具；為了一條規則多一個依賴，不值得。

### 兩個 client 照 LKAnthropicClient 的結構建立

每家五個角色，和 Anthropic 相同：公開的 client、internal 的 API（`LKOpenAIResponsesApi`、`LKGeminiInteractionsApi`，實作 `LKAIServerSentEventChatStreaming`）、錯誤內容、串流事件、事件對應狀態。Gemini 另有 `LKGeminiGoogleErrorBody`，因為它有第二種錯誤格式。角色與 Swift 版的檔案一一對應，對照時容易找。

- 建構子是 `(apiKey: String, engine: HttpClientEngine, shouldStoreResponses: Boolean = false)`。`shouldStoreResponses` 和 Swift 版同名、同預設值：預設不讓服務保存對話。
- `toString()` 是 `LKOpenAIClient(shouldStoreResponses=<值>)` 與 `LKGeminiClient(shouldStoreResponses=<值>)`，不含金鑰與 engine。
- effort 在各家的 API 類別以窮舉的 `when` 對應成欄位值，不共用一份對照。三家目前的名稱相同，但那是各家的格式；`LKAIEffort` 新增值時，每家都編譯失敗，每家都要決定送什麼。這和 Swift 版的規則相同。

### 兩家都需要的共用函式先加進共同的程式

兩家都有同一條規則：預設分類是 `InvalidRequest` 的狀態碼，要帶上服務的錯誤訊息。在 `LKAIDefaultHttpError` 新增 `invalidRequest(statusCode, developerMessage)`：以既有的 `from` 判斷，是 `InvalidRequest` 時回傳帶訊息的那一個，否則回傳 `null`。哪些狀態碼算無效請求因此只有一處；各家自己列狀態碼時，很容易只列到常見的 400 與 404。Swift 版的 `LKAIError.defaultInvalidRequest(httpStatusCode:message:)` 是同一個作法，它原本也是各家一份，後來才收成一份。

`LKAIJsonObjectReader` 同時加上 Gemini 需要的必填整數（`requiredInt`）與選填的物件陣列（`optionalObjectList`，任一項不是物件時是格式錯誤）。這三個都是新增，既有的函式與行為不變。Google 通用錯誤格式的最外層可以是陣列、`details` 要略過不合格的項目，規則和其他地方不同，只在 `LKGeminiGoogleErrorBody` 裡直接讀 JSON，不放進共用的讀法。

### 只讀取用得到的欄位

兩家的事件與錯誤內容，欄位只在決定結果需要時才讀：OpenAI 的 `model` 與 `usage` 只在 `response.completed`、`response.incomplete` 讀，`incomplete_details` 只在 `response.incomplete` 讀，`error` 只在 `response.failed` 讀；Gemini 的 `model` 與 `usage` 只在狀態是 `completed`、`incomplete` 時讀，`errors` 只在 `failed` 時讀；Google 通用格式只讀 `code`（判斷是不是這個格式）與 `details` 的 `reason`。

理由是讓服務回報的錯誤原因不被無關的欄位蓋掉：`response.failed` 的 `usage` 就算變成別的形狀，App 收到的仍是原本的錯誤。Swift 版的 Gemini 已經這樣處理 `errors` 與步驟內容，OpenAI 還沒有（`docs/adding-a-provider.md` 第 7 章記為待處理）。用得到的欄位先讀完再決定結果，型別不符時一律以格式錯誤失敗，即使串流已經交出拒答文字（和 Swift 版相同）。

### Kotlin 版直接認得 api_key_spend_limit_exceeded

把這個代碼放進 OpenAI 的額度代碼，分類成 `QuotaExceeded`。它的意思和現有的 `organization_spend_limit_exceeded`、`project_spend_limit_exceeded` 相同：達到花費上限，重試不會成功。當成 `RateLimited` 時 `isRetryable` 是 `true`，App 會一直重試。

本 change 不同時改 Swift 版：`LKOpenAIErrorBody` 由 Codex 共用，修改它還會觸發 Swift 版發版。差異寫進兩份文件（見 proposal）。

### OpenAI 的 error 事件同時接受巢狀的格式

PR #25 的獨立審查指出，OpenAI 的 `error` 事件實際上有兩種格式：文件寫的平的格式（`code`、`message` 在最外層），以及把 `type`、`code`、`message` 放在 `error` 物件裡的巢狀格式。2026-12-23 查證：

- microsoft/FreeHand issue #764 與 vercel/ai issue #21360 各有實際收到的內容，前者是額度用完（`type` 是 `insufficient_quota`、`code` 是 `credit_balance_exhausted`），後者的 `code` 是 `null`。maccavelli/go-llmprovider-sdk issue #14 記錄了直接對 `https://api.openai.com/v1/responses` 收到的內容：HTTP 200 之後先送巢狀的 `error` 事件，再送 `response.failed`（用的是 ChatGPT 方案的 token，不是 API 金鑰）。
- Vercel 的 AI SDK 兩種格式都解析，註解寫明巢狀格式是 HTTP 200 之後實際收到的、和文件不同；官方 Codex CLI 解析的是巢狀格式。
- API reference 與 openai-python 的型別只有平的格式。

只讀平的格式時，巢狀格式的代碼是 `null`，依共用規則成為可重試的 500：額度用完時 App 一直重試，政策阻擋也不是 `Refused`。所以有 `error` 物件時讀它，沒有時讀最外層。巢狀物件的 `type` 是錯誤的類型，和 HTTP 錯誤的 `error.type` 相同，所以 `insufficient_quota` 也算額度用完；平的格式的 `type` 固定是 `error`，不讀。

同一次審查指出串流中的 `context_length_exceeded`。官方 Codex CLI 的測試有這個代碼的 `response.failed` 內容，API reference 沒有列。它和 HTTP 400 的同一種錯誤意思相同，所以放進 `InvalidRequest`，App 依這個種類縮短對話。

Swift 版有同樣的兩個問題，而且和 Codex 共用程式；本 change 不改 Swift 版，記在 `docs/adding-a-provider.md` 第 7 章。

### 實際 API 測試的金鑰依名稱規則判斷

`liveTestApiKey(name)` 由測試傳入環境變數的名稱，三個平台的實作不再寫死名稱。build script 以 `providers.environmentVariablesPrefixedBy` 取出 `LKAI_` 與 `SIMCTL_CHILD_LKAI_` 開頭的變數，其中有 `_API_KEY` 結尾、值不是空的，就讓所有測試 task 每次執行。之後新增供應商不必再改這兩處。`LKAI_CODEX_ACCESS_TOKEN` 不符合規則，正好不算：Kotlin 版沒有 Codex。

會分開寫 `LKAI_` 前綴而不是只看結尾，是為了不受使用者環境裡其他工具的 `*_API_KEY` 影響。

### 共用準備先完成，兩家在各自的 worktree 平行實作

共用準備（第 1 組任務）先在 `feat/kotlin-openai-gemini` 完成並提交，再從那裡建立 `.worktrees/kotlin-openai` 與 `.worktrees/kotlin-gemini`。共用的程式在第 1 組就準備好，所以兩邊只新增自己套件的檔案。文件由合併之後的第 4 組任務統一修改；`tasks.md` 的勾選與結果只在主要的工作目錄進行，兩個 worktree 都不改 `docs/`。這樣兩邊沒有共同修改的檔案，合併時不會衝突。

worktree 不含 git 忽略的 `kotlin/local.properties`（Android SDK 的位置），這台電腦也沒有設定 `ANDROID_HOME`，所以建立 worktree 之後要複製這個檔案，否則 Gradle 找不到 Android SDK。

### 兩版同步的規則涵蓋三家供應商

同步的義務現在寫在四處，每一處都列出「共同流程與 Anthropic」。改成 `kotlin/README.md`「開發規範」有一張對照表（Swift 的程式與 spec 對應 Kotlin 的 spec，涵蓋共同流程與三家供應商），`AGENTS.md`、`docs/adding-a-provider.md`、`docs/spectra/config.yaml` 只寫義務並指向那張表。之後新增供應商只改一處。

## Implementation Contract

**範圍內**：兩個 client、共用規則移到 `kotlin-chat-client`（行為不變）、共同流程測試改用假供應商、依賴方向的測試、實際 API 測試的金鑰規則、文件與說明。

**範圍外**：`Sources/`、`Package.swift`、`action.yml`、`.github/`、`VERSION_NAME`、`kotlin/CHANGELOG.md`；共同流程（`LKAIServerSentEventChatStreaming`、切行、UTF-8、SSE、預設分類）只新增上面的三個函式，既有的程式不修改，發現它有缺陷時停下來回報。

**App 看得到的介面**：

- `LKOpenAIClient(apiKey, engine, shouldStoreResponses = false)` 與 `LKGeminiClient(apiKey, engine, shouldStoreResponses = false)`，都實作 `LKAIChatClient`。沒有其他新的公開宣告。
- 請求、事件、用量與錯誤的對應，以 `kotlin-openai-provider`、`kotlin-gemini-provider` 兩份 spec 的表格為準。
- 失敗一律是 `LKAIException`。格式錯誤是 `InvalidResponse`，`reason` 是 `Malformed stream event: ` 加上哪個欄位不符合哪條規則，不含事件的內容。服務的錯誤訊息只放在 `InvalidRequest.developerMessage`、`InvalidResponse.reason`（不認得的錯誤代碼）；`message` 與 `toString()` 仍是固定的英文。
- 金鑰只在 `Authorization`（OpenAI）與 `x-goog-api-key`（Gemini）標頭，經過 `LKAIApiKey.headerValue()` 讀取。

**驗收**：

- `./gradlew check :lkaikit:compileKotlinIosArm64` 通過，三個 target 都執行到新的測試；兩份新 spec 的每個情境與範例表都有對應的測試或記錄排除的理由（`spectra coverage`）。
- 以真的金鑰在 JVM、Android host 與 iOS 模擬器各呼叫兩家 API：一般串流與 effort `LOW` 都以 `Finished` 結束，文字不是空的，用量不是 `null`。
- 以本機發佈的版本建置取用端的檢查專案：Android App（R8 開啟）與 KMP 模組（`iosArm64` 編譯、連結 `iosSimulatorArm64` 的 framework）都使用三個 client。
- 既有測試不改變預期值，只改變透過哪個 client 執行。`LKAnthropicClient` 的公開 API 與行為不變。

## Risks / Trade-offs

- [共用規則移動 spec 時漏掉或改寫了規則] → MODIFIED 的內容由 script 從現有 spec 逐字取代產生；審查時比對前後差異，除了移走的段落、泛化的情境與上面寫明的 3xx 那一句之外，不能有其他改變。
- [假的供應商和真的供應商走不同的路徑，測試通過但實際失敗] → 它和三家用同一個 `makeStream`，只有四個供應商項目不同；三家另有自己的 `MockEngine` 測試與實際 API 測試。
- [Gemini 的 `failed` 狀態、OpenAI 的拒答與多數串流錯誤代碼沒有實際觸發過] → 依官方文件與 Swift 版的 spec；不認得的情況落到共用規則，不會無聲成功。
- [兩版不同的地方讓使用者困惑] → 寫在 `kotlin/README.md`「和 Swift 版刻意不同的地方」，並在 `docs/adding-a-provider.md` 第 7 章寫明 Swift 版要處理的觸發條件。
- [合併就發佈到 Maven Central，不能撤回] → 合併前完成實際 API 測試、取用端檢查、獨立審查與 CI；PR 說明寫明會發佈。發現錯誤時再發一個 PATCH 版。
