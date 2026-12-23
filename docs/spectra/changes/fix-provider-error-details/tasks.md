## 1. Swift 版

- [x] 1.1 依 design「遮蔽金鑰放在共同流程，供應商只提供自己的憑證」，讓 chat-client 的 requirement「Credential redaction in errors」成立：`LKAIAPIKey` 提供 `redactingKey(in:)`，`LKAIServerSentEventChatStreaming` 要求 `credential`，`makeStream(for:)` 交出的錯誤都先遮蔽，四個 client（Anthropic、OpenAI、Codex、Gemini）各自提供自己的憑證；`LKAIChatRunner` 改用 `redactingKey(in:)`，`lkai` 的輸出不變。驗證：`LKAIServerSentEventChatStreamingTests` 與 `LKAIAPIKeyTests` 的新測試先失敗後通過，Anthropic、OpenAI、Codex 的錯誤測試各有一個「Every provider client redacts its own credential」的案例（Gemini 的在 1.3），`LKAIKitCLITests` 既有的遮蔽測試不改就通過，`grep -rn 'unredactedValue' Sources | grep -v '///'` 不再列出 `LKAIChatRunner.swift`。
  - 結果（2026-12-23）：紅燈：共同流程 3 列、`LKAIAPIKeyTests` 2 列、Anthropic 與 Codex 各 1 個案例失敗，都是文字沒有遮蔽；實作後通過，`LKAIKitCLITests` 的 111 個測試沒有改就通過。
  - 結果（2026-12-23）：OpenAI 的「Every provider client redacts its own credential」案例用的是巢狀的 `error` 事件，要等 1.2 才讀得到，所以和 1.2 一起通過。
  - 結果（2026-12-23）：`grep -rn 'unredactedValue' Sources | grep -v '///'` 不再列出 `LKAIChatRunner.swift`；`LKAIAPIKeyTests` 多一列：金鑰後面緊接著組合用字元時也要遮蔽。
- [x] 1.2 [after: 1.1] 依 design「error 事件有 error 物件時只讀它，沒有時讀最外層」與「type 是 insufficient_quota 一律算額度用完」，讓 openai-provider 的 requirement「Error mapping」與 codex-provider 的 requirement「Codex error mapping」「Access token secrecy」成立：巢狀的 `error` 事件、`api_key_spend_limit_exceeded`、串流中的 `context_length_exceeded` 與 `response.error` 的 `type` 都得到 spec 範例表的錯誤。驗證：`LKOpenAIClientErrorTests` 與 `LKOpenAICodexClientErrorTests` 先加上範例表的新列並確認失敗，修正後通過。
  - 結果（2026-12-23）：紅燈：`LKOpenAIClientErrorTests` 與 `LKOpenAICodexClientErrorTests` 的新列共 19 個失敗，其中巢狀的額度用完與政策性阻擋都被回報成可重試的 500；實作後 `LKAIOpenAITests` 47 個測試通過。
- [x] 1.3 [after: 1.1] 依 design「Gemini 的 Google 通用格式保留 message」，讓 gemini-provider 的 requirement「Error mapping」成立：Google 通用格式的 400 帶 `error.message`，`API_KEY_INVALID` 仍是金鑰無效，訊息中的金鑰已遮蔽。驗證：`LKGeminiClientErrorTests` 先改成新的範例表並確認失敗，修正後通過。
  - 結果（2026-12-23）：紅燈：3 列範例與 1 個遮蔽案例失敗；實作後 `LKAIGeminiTests` 26 個測試通過。Swift 版七個測試 target 共 326 個測試通過。

## 2. Kotlin 版

- [x] 2.1 [after: 1.1] 依 design「遮蔽金鑰放在共同流程，供應商只提供自己的憑證」，讓 kotlin-chat-client 的 requirement「Kotlin credential redaction in errors」成立：`LKAIApiKey.redactIn`、共同流程的遮蔽，以及三個 client 提供自己的金鑰。驗證：新的 `LKAICredentialRedactionTest` 先失敗後通過，在 JVM、Android host 與 iOS 模擬器都執行。
  - 結果（2026-12-23）：紅燈：`LKAICredentialRedactionTest` 的兩個測試在 JVM 都失敗；實作後在 JVM、Android host 與 iOS 模擬器都通過。
  - 結果（2026-12-23）：遮蔽寫成 `LKAIServerSentEventChatStreaming.kt` 中的 private 函式 `redact`，不是 design 原本寫的 internal 擴充函式，因為只有共同流程用到；design 的介面已經改成實際的寫法。
- [x] 2.2 [after: 2.1, 1.2, 1.3] 讓 kotlin-openai-provider 的 requirement「Kotlin OpenAI error mapping」與 kotlin-gemini-provider 的 requirement「Kotlin Gemini error mapping」成立：`response.error` 的 `type` 是 `insufficient_quota` 時為 `QuotaExceeded`，Google 通用格式的 400 帶 `developerMessage`。驗證：`LKOpenAIClientErrorTest` 與 `LKGeminiClientErrorTest` 先加上新列並確認失敗，修正後在三個 target 通過。
  - 結果（2026-12-23）：紅燈：OpenAI 的 `response.failed` 與 Gemini 的 HTTP 錯誤各一個測試失敗；實作後 `./gradlew check :lkaikit:compileKotlinIosArm64` 通過：JVM 148 個（略過 7 個）、Android host 147 個（略過 7 個）、iOS 模擬器 146 個，略過的都是實際 API 測試。
  - 結果（2026-12-23）：原本單獨檢查 `response.error` 的 `type` 不是字串的測試併入範例表，因為 spec 的範例表現在有這一列。

## 3. 文件與驗證

- [x] 3.1 [after: 2.2] 文件和完成後的行為一致：`docs/adding-a-provider.md` 第 3 章寫明第五個要求、遮蔽的位置與 `unredactedValue` 的允許清單，第 4 章「錯誤格式」與相關的列寫兩版現在的行為，第 5 章記下被改寫的舊決定，第 7 章把處理完的四列標成已解決；`kotlin/README.md` 移除三條已經不存在的差異、更新「用不到的欄位」與移植基準的說明；`AGENTS.md` 的共同流程寫明第五個要求。驗證：內容審查，並以 `grep` 確認沒有留下「四個要求」「Swift 版只讀平的格式」之類的舊敘述。
  - 結果（2026-12-23）：`grep` 確認 `docs/adding-a-provider.md`、`kotlin/README.md`、`AGENTS.md` 與兩版程式都沒有「四個要求」「只讀平的格式」「Swift 版還不認得」；`redactAPIKey` 只剩第 5 章記錄舊決定的地方提到舊的做法。
  - 結果（2026-12-23）：`kotlin/README.md` 另外寫明服務的文字放在哪些欄位、其中的金鑰已經遮蔽。
- [x] 3.2 [after: 3.1] 兩版的完整檢查通過：`swift test`、`bash .github/scripts/release/tests/run-tests.sh`、iOS 模擬器建置、`./gradlew check :lkaikit:compileKotlinIosArm64`；以 Keychain 的三把金鑰與 Codex 的 access token 重跑兩版的實際 API 測試；`spectra validate` 與 `spectra coverage` 沒有缺漏。驗證：上述指令的結果記在這個任務下，並以 script 確認輸出與報告不含任何金鑰。
  - 結果（2026-12-23）：Swift 七個測試 target 共 326 個測試通過（其中 4 個 known issue 是測試刻意驗證的失敗）；設定 Anthropic、OpenAI、Gemini 三把金鑰與 Codex 的 access token 後重跑，實際 API 測試（含 `LKAICommandLiveTests`）全部通過。發版 script 的測試 298 個全部通過，`LKAIKit` scheme 的 iOS 模擬器建置成功。
  - 結果（2026-12-23）：`./gradlew check :lkaikit:compileKotlinIosArm64` 通過（JVM 148、Android host 147、iOS 模擬器 146，沒有失敗也沒有略過）；以三把金鑰重跑，每個 target 的 7 個實際 API 測試都有執行並通過。
  - 結果（2026-12-23）：`spectra validate` 通過；`spectra coverage` 有 37 個情境與範例標了測試，沒有缺漏。以 script 在兩版的測試輸出、Gradle 的報告、`.gradle` 與 `build` 搜尋金鑰，沒有找到。

## 4. 審查後的修正

- [x] 4.1 [after: 3.2] 依獨立審查的意見，讓下列行為成立：兩版的 OpenAI 串流錯誤沒有代碼、`type` 是 `invalid_request_error` 時是帶訊息的無效請求（design「沒有代碼、type 是 invalid_request_error 時是無效請求」）；Swift 版的憑證前後有空白或換行時仍會遮蔽，只有空白的憑證不改動文字（chat-client「Credential redaction in errors」）；Swift 的測試在 `credit_balance_exhausted` 從代碼清單消失時會失敗；文件與 proposal 的敘述和行為一致。驗證：`LKOpenAIClientErrorTests`、`LKAIAPIKeyTests`、`LKAIServerSentEventChatStreamingTests` 與 Kotlin 的 `LKOpenAIClientErrorTest` 先加上新列並確認失敗，修正後兩版的完整測試通過；`spectra validate` 與 `spectra coverage` 沒有缺漏。
  - 結果（2026-12-23）：獨立審查沒有 Critical，有 1 個 Warning 與 6 個 Suggestion。紅燈：Swift 的 `LKOpenAIClientErrorTests` 2 列、`LKAIAPIKeyTests` 1 列、`LKAIServerSentEventChatStreamingTests` 3 列，Kotlin 的 `LKOpenAIClientErrorTest` 2 個測試失敗；修正後都通過。把 `credit_balance_exhausted` 從 Swift 的代碼清單刪掉時，新增的那一列失敗（刪除後已還原）。
  - 結果（2026-12-23）：有兩點只寫進文件、不改程式：Codex 的串流不以 `type` 判斷方案用量（沿用 `fix-codex-review-findings` 的範圍），以及 `subscription_sharing_usage_limit_exceeded`（只在以 ChatGPT 方案的 token 呼叫時出現）；理由寫在 design 的 Non-Goals。
  - 結果（2026-12-23）：設定四個憑證後重跑 Swift 七個測試 target，共 326 個測試；Gemini 有一個實際 API 測試因為服務回 503（`retry-after` 30 秒）失敗，等待後重跑，`LKAIGeminiTests` 26 個測試全部通過，其他 target 一次通過，輸出不含金鑰。`./gradlew check :lkaikit:compileKotlinIosArm64` 通過（JVM 148、Android host 147、iOS 模擬器 146），這次沒有設定金鑰，前兩者各略過 7 個實際 API 測試。iOS 模擬器建置成功；`spectra validate` 通過，`spectra coverage` 37 個都有測試。
- [x] 4.2 [after: 4.1] 依 PR 審查的意見：Kotlin 版的金鑰只有空白時，請求檢查的錯誤說明不變（kotlin-chat-client「Kotlin credential redaction in errors」）；`LKOpenAIStreamState.handle(_:)` 的註解和分類規則一致；`LKAIAPIKeyTests` 的遮蔽測試標上 spec 情境；design 更正「Kotlin 版在送出前就拒絕這種金鑰，不需要」。驗證：`LKAICredentialRedactionTest` 的新測試先失敗後通過，兩版的測試通過，`spectra validate` 與 `spectra coverage` 沒有缺漏。
  - 結果（2026-12-23）：PR 的審查有 5 項意見，沒有必須在合併前修正的問題。紅燈：新測試得到 `messages[REDACTED]must[REDACTED]not[REDACTED]be[REDACTED]empty`；`redactIn` 改用 `isBlank()` 後通過。註解、測試標記與 design 都已更正。
  - 結果（2026-12-23）：另外 2 項維持現狀，理由已寫在 design：Codex 的串流不以 `type` 判斷方案用量；`response.failed` 的 `type` 不是字串時，Swift 版是格式錯誤、Kotlin 版略過它。
  - 結果（2026-12-23）：Swift 七個測試 target 共 326 個測試通過（這次沒有設定金鑰）。Kotlin 的 `./gradlew check :lkaikit:compileKotlinIosArm64` 通過；設定三把金鑰後重跑 `check`，JVM 149、Android host 148、iOS 模擬器 147 個測試全部通過、沒有略過，每個 target 的 7 個實際 API 測試都有執行，輸出與報告不含金鑰。`spectra validate` 通過，`spectra coverage` 38 個都有測試。
