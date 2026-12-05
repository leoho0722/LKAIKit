派工方式在 `/spectra-apply` 開始時決定；建置、測試、反向檢查、實際 API 測試、commit 與推送由主對話執行。

測試的做法：

- **新行為先寫測試**：`.spectra.yaml` 的 `tdd` 是 `true`。實作者同時交出測試與實作；主對話以反向檢查確認新測試在實作拿掉後會失敗（相當於先觀察到失敗），再確認加上實作後通過。
- **spec 標記**：為本 change 的情境寫或改的測試，上方加 `// spectra-scenario: <capability> / <情境>`，有範例時再加一行 ` / <範例>`，名稱照抄本 change 的 delta spec。
- **期望值的寫法**：沿用同一個測試檔既有的寫法（例如請求內容以 `LKAITestJSON` 解析後比對、錯誤以 `LKAIErrorTestSupport.Expectation` 比對、範例表寫成 `arguments:` 的陣列）。
- **既有的測試**：沒有給 effort 的請求內容不變，所以既有的請求測試不改斷言；只有 `LKAIChatInputTests` 的 `makeInput(_:)` 要跟著 `LKAIChatInput.init` 的新參數修改。
- **排版與說明**：依 ios-dev-kit；每行不超過 100 字元，以字元數計，JSON 測試資料與 `spectra-scenario` 標記行除外。

## 1. 共用請求的 effort（chat-client）

- [x] 1.1 依 design「effort 是 LKAIChatRequest 的選填欄位，型別是 LKAICore 的 @nonexhaustive enum LKAIEffort」與「等級是四家等級名稱的聯集，none 在 Swift 寫成 noReasoning」，完成 chat-client「Chat request content」：新增 `Sources/LKAICore/Chat/LKAIEffort.swift`（`@nonexhaustive public enum LKAIEffort: String, CaseIterable, Sendable`，七個 case 依序是 `noReasoning = "none"`、`minimal`、`low`、`medium`、`high`、`xhigh`、`max`；型別說明寫出支援的等級依供應商與模型而定、不支援時由服務以無效請求拒絕，以及 `noReasoning` 改名的原因）；`LKAIChatRequest` 新增 `public let effort: LKAIEffort?` 與 `init` 的 `effort: LKAIEffort? = nil`（排在 `maxOutputTokens` 之後），型別說明補上 effort 的 Note（沒給時不送、思考與推理的 token 算在輸出上限內），`validate()` 不檢查 effort。測試：新增 `Tests/LKAICoreTests/Chat/LKAIEffortTests.swift`，依「List the effort levels」的 effort levels 範例表檢查 `allCases` 的順序與 raw value；`Tests/LKAICoreTests/Chat/LKAIChatRequestTests.swift` 新增「Create a request without an effort level」（沒給 effort 時為 nil）與「Accept every effort level in an otherwise valid request」（七個等級各一列，`validate()` 不丟錯）。驗證：`swift test --filter LKAIEffortTests` 與 `swift test --filter LKAIChatRequestTests` 通過；`swift build` 成功，既有建立 `LKAIChatRequest` 的程式不必修改；把 `noReasoning` 的 raw value 改成其他字串時，`LKAIEffortTests` 失敗。

## 2. 四家 client 送出 effort

- [x] 2.1 [after: 1.1] 依 design「各家以窮舉的 switch 把等級對應成欄位值」「Anthropic 只送 output_config.effort，不送 thinking 設定」與「不支援的等級照原樣送出，由服務拒絕」，完成 anthropic-provider「Messages API request」：`LKAnthropicMessagesRequestBody` 新增 `outputConfig: OutputConfig?`（鍵 `output_config`，nil 時不出現），巢狀型別 `OutputConfig` 的 `effort` 以窮舉的 `switch` 由 `LKAIEffort` 對應成字串，不寫 `default`、不用 `rawValue`；型別說明的 Note 補上「不送 `thinking`」。測試：`Tests/LKAIAnthropicTests/LKAnthropicClientTests.swift` 依「Send the effort level in the output configuration」的 effort levels 範例表七列，檢查 `output_config` 的值、沒有 `thinking` 鍵、沒有 `anthropic-beta` 標頭，另加「Omit the output configuration without an effort level」；`Tests/LKAIAnthropicTests/LKAnthropicClientErrorTests.swift` 依「Report an effort level the API rejects」，以 design Context 實測的 400 內容回應，串流與非串流都丟出帶該訊息的 `.invalidRequest`，並確認送出的 `output_config` 是 `{"effort":"none"}`。驗證：`swift test --filter LKAIAnthropicTests` 通過；把 `switch` 的任一個 case 改成別的字串時，對應的那一列失敗。

  驗證紀錄（2026-12-05）：`swift test --filter LKAIAnthropicTests` 48 個測試通過；反向檢查四項都觀察到預期的失敗（`high` 改送 `hight` 只有那一列失敗；`noReasoning` 改送 `minimal` 時那一列與錯誤測試失敗；`outputConfig` 改成 nil、`CodingKeys` 改成 `outputConfig` 時七列與錯誤測試失敗）。
- [x] 2.2 [after: 1.1] 依 design「Responses API 的請求內容加上 reasoning.effort」與「各家以窮舉的 switch 把等級對應成欄位值」，完成 openai-provider「Responses API request」與 codex-provider「Codex Responses request」：`LKOpenAIResponsesRequestBody` 新增 `reasoning: Reasoning?`（鍵 `reasoning`，nil 時不出現），巢狀型別 `Reasoning` 只有 `effort`，以窮舉的 `switch` 對應；型別說明第一行 Note 改成「不放 `temperature`、`top_p`，`reasoning` 只放 `effort`」，指回反向義務的 Note 保留。`LKOpenAICodexClient` 不改程式：請求內容來自同一個 `encodedData(for:shouldStoreResponses:)`，錯誤對應（`httpError(statusCode:headers:body:)`）也已經把 OpenAI 格式的 400 交給 `LKOpenAIErrorBody` 轉成 `.invalidRequest`。測試：`Tests/LKAIOpenAITests/LKOpenAIClientTests.swift` 依「Send the effort level in the reasoning configuration」七列，另加「Omit the reasoning configuration without an effort level」；`Tests/LKAIOpenAITests/LKOpenAICodexClientTests.swift` 依 codex-provider「Send the effort level in the reasoning configuration」的四列（含 absent），並確認 `store` 是 JSON 布林 `false`（`LKAITestJSON.booleanField(_:in:)`）；`Tests/LKAIOpenAITests/LKOpenAICodexClientErrorTests.swift` 依 codex-provider「Report an effort level the API rejects」，以 design Context 實測的 400 內容回應，串流與非串流都丟出帶該訊息的 `.invalidRequest`，並確認送出的 `reasoning` 是 `{"effort":"minimal"}`；`Tests/LKAIOpenAITests/LKOpenAIClientErrorTests.swift` 依 openai-provider「Report an effort level the API rejects」，做法相同。`LKOpenAIClient` 的錯誤對應不改：openai-provider「Error mapping」已把 `code` 不是政策或額度代碼的 400 轉成帶 `error.message` 的 `.invalidRequest`。驗證：`swift test --filter LKAIOpenAITests` 通過，既有的 `LKOpenAIClient` 與 `LKOpenAICodexClient` 測試不改斷言；拿掉 `reasoning` 的編碼時，四個檔案的新測試都失敗。

  驗證紀錄（2026-12-05）：`swift test --filter LKAIOpenAITests` 41 個測試通過；反向檢查兩項都觀察到預期的失敗（拿掉 `reasoning` 的編碼時四個檔案的新測試失敗；`noReasoning` 改送其他字串時那一列與沒有等級的測試失敗）。
- [x] 2.3 [after: 1.1] 依 design「Gemini 的 effort 放在 generation_config.thinking_level」與「不支援的等級照原樣送出，由服務拒絕」，完成 gemini-provider「Interactions API request」：`LKGeminiInteractionsRequestBody.GenerationConfig` 新增 `thinkingLevel: String?`（`CodingKeys` 寫 raw value `thinking_level`，nil 時不出現），由 `LKAIEffort` 以窮舉的 `switch` 對應；型別說明的 Note 改成不送取樣參數與 `thinking_budget`、有 effort 時送 `thinking_level`。測試：`Tests/LKAIGeminiTests/LKGeminiClientTests.swift` 依「Send the effort level as the thinking level」七列與「Omit the thinking level without an effort level」；`Tests/LKAIGeminiTests/LKGeminiClientErrorTests.swift` 依「Report an effort level the API rejects」的 rejected effort levels 範例表兩列，串流與非串流都丟出帶該訊息的 `.invalidRequest`。驗證：`swift test --filter LKAIGeminiTests` 通過，既有的請求測試（`generation_config` 只有 `max_output_tokens`）不改斷言；把 `CodingKeys` 的 raw value 拿掉時，新測試失敗。

  驗證紀錄（2026-12-05）：`swift test --filter LKAIGeminiTests` 23 個測試通過；反向檢查三項都觀察到預期的失敗（`CodingKeys` 拿掉 raw value、`noReasoning` 改送 `minimal`、`effort` 傳 nil）。錯誤測試比任務多確認一項：送出的 `generation_config` 帶原樣的等級，和其他三家的錯誤測試一致。

## 3. lkai 的 --effort（cli-chat）

- [x] 3.1 [after: 1.1] 依 design「lkai 以 --effort 選項設定 effort，值由 swift-argument-parser 檢查」，完成 cli-chat「Effort option」與「Chat request construction」：`LKAICommand` 新增 `@Option var effort: LKAIEffort?`（說明是 `LKAICLIText.helpEffort`），在 `LKAICommand.swift` 宣告 `extension LKAIEffort: ExpressibleByArgument {}` 並寫說明；`execute(environment:makeClient:output:)` 把它傳給 `LKAIChatInput.init` 的新參數 `effort:`（排在 `maxOutputTokens` 之後、`timeout` 之前），`LKAIChatInput` 原樣放進請求，說明跟著改；`Sources/LKAIKitCLI/Resources/Localizable.xcstrings` 新增 `helpEffort` 的 en 與 zh-Hant（說明 effort 的用途、沒給時用模型的預設值、支援的等級依供應商與模型而定；不含 `LKAI_`）。測試：`Tests/LKAIKitCLITests/LKAICommandTests.swift` 依「Set the effort level from the option」的 effort values 範例表七列與「Leave the effort level absent without the option」，「Build the request from the options」補上沒有 effort 的斷言；`Tests/LKAIKitCLITests/LKAIChatInputTests.swift` 的 `makeInput(_:)` 與 `InputArguments` 加上 `effort`；`Tests/LKAIKitCLITests/LKAICommandProcessTests.swift` 依「Reject an unknown effort value」（退出碼 64、stderr 第一行以 `Error: ` 開頭並含 `bogus`、stdout 為空）與「List the effort values in the help」（stdout 含 `--effort` 與七個值、退出碼 0）。驗證：`swift test --filter LKAIKitCLITests` 通過，`LKAICLITextTests` 自動涵蓋新的 case；主對話對兩種語言的說明文字做內容審查；`git diff` 沒有動到 `.github/scripts/release/`。

  驗證紀錄（2026-12-05）：`swift test --filter LKAIKitCLITests` 110 個測試通過；反向檢查兩項都觀察到預期的失敗（`execute` 改傳 nil 並隱藏選項說明、`LKAIChatInput` 改傳 nil）。「Reject an unknown effort value」沒有做反向檢查：拒絕不認得的值是 swift-argument-parser 對 `ExpressibleByArgument` enum 的既有行為，要讓測試失敗得把選項改成接受任意字串，這時 process 測試會用假金鑰對 api.openai.com 送出真的請求。en 與 zh-Hant 的說明文字已由主對話審查。

## 4. 實際 API 測試

- [x] 4.1 [after: 2.1, 2.2, 2.3] 依 design「實際 API 測試每家多一個帶 effort 的請求」，在 `LKAnthropicClientLiveTests`、`LKOpenAIClientLiveTests`、`LKGeminiClientLiveTests`、`LKOpenAICodexClientLiveTests` 各加一個測試函式：以該 suite 既有的模型與 `effort: .low` 送出非串流請求，檢查以完成結束、文字去掉空白後不為空；啟用條件與逾時照同一個檔案既有的測試。驗證：沒有設定憑證變數時 `swift test --filter LiveTests` 的四個新函式都顯示為略過；主對話做內容審查。
- [x] 4.2 [after: 4.1] 主對話以 Keychain 的 `lkai-anthropic-api-key`、`lkai-openai-api-key`、`lkai-gemini-api-key` 與 `~/.codex/auth.json` 的 access token 執行 `LKAnthropicClientLiveTests`、`LKOpenAIClientLiveTests`、`LKGeminiClientLiveTests`、`LKOpenAICodexClientLiveTests`（執行方式見 `docs/adding-a-provider.md` 第 3 章「測試」那一節；執行前以 `security find-generic-password -s <service>` 確認項目存在，輸出以 `grep -F` 確認沒有金鑰）。驗證：四個 suite 的既有與新增測試全部通過，把指令與結果記在本任務下方。

  執行紀錄（2026-12-05）：先以 `security find-generic-password -s <service>`（不加 `-w`）確認三個 Keychain 項目存在、`~/.codex/auth.json` 可讀；金鑰與 token 放進 shell 變數，每個 suite 只帶自己的變數執行 `swift test --skip-build --filter <suite>`，四個 suite 依序是 `LKAnthropicClientLiveTests`、`LKOpenAIClientLiveTests`、`LKGeminiClientLiveTests`、`LKOpenAICodexClientLiveTests`，輸出存到 scratchpad，以 `grep -rlF` 確認沒有金鑰後 `unset`。結果：四個 suite 各 3 個測試全部通過（既有的串流與非串流，加上新的 `invoke_effort為low_結果以完成結束且文字不為空`），共 12 個；新函式在沒有憑證時顯示為略過。

變更紀錄（2026-12-05，apply 開始前）：原 4.3「owner 更新 Keychain 的 `lkai-openai-api-key`」已由 owner 完成（金鑰 164 個字元，`GET /v1/models` 回 200，design Context 的 OpenAI 實測就是用這把金鑰），從清單移除；原 4.4「主對話執行 `LKOpenAIClientLiveTests`」併入 4.2，原本「金鑰沒有更新時標『依文件』」的備案不再需要。

## 5. 文件

- [x] 5.1 [after: 2.1, 2.2, 2.3, 3.1] `docs/adding-a-provider.md` 依本 change 更新，讓下一家供應商知道要處理 effort：第 3 章「架構與命名」中「不提供思考深度、推理設定與取樣參數」那一條改寫成 effort 由 `LKAIChatRequest.effort` 指定、各家以窮舉的 `switch` 對應、不支援的等級照原樣送出，取樣參數仍用 API 的預設值；新增供應商要動的檔案與測試清單補上 effort 的對應與七列的請求測試；第 4 章對照表新增「effort」一列（四欄的欄位、可用的值、預設值、查證日期與方式，取自 design 的 Context），「取樣參數」一列 Codex 欄「也不送 `reasoning`」的文字改成有 effort 時送 `reasoning.effort`。驗證：主對話逐段對照 design 做內容審查；`grep -n '不提供思考深度' docs/adding-a-provider.md` 沒有結果。

  驗證紀錄（2026-12-05）：主對話逐段對照 design 審查 `git diff docs/adding-a-provider.md`：第 3 章「架構與命名」拆成端點、取樣參數與 effort 三條，Gemini 參考實作的檔案角色與「測試」補上 effort；第 4 章新增「effort」一列，「取樣參數」的 Codex 欄改成有 effort 時送 `reasoning.effort`；第 5 章新增五列被本 change 改寫的封存 design 段落（任務沒有列出，實作者打開封存檔案確認原文後加入）。表格的實測數字與 design Context 相符。審查時修正一句：原本寫四家實測的訊息都列出可用的值，但 Gemini 拒絕 `xhigh` 的訊息沒有列出。`grep -n '不提供思考深度'` 沒有結果。
- [x] 5.2 [after: 3.1] `README.md`：library 的範例加上 `effort:` 參數並說明七個等級、沒給時用模型的預設值、不支援時收到 `.invalidRequest`；`lkai` 的選項表新增 `--effort <level>`。驗證：主對話內容審查；README 列出的值與 `LKAIEffort` 的 raw value 一致。

  驗證紀錄（2026-12-05）：主對話審查 `git diff README.md`：範例加上 `effort: .high`、`@nonexhaustive` 清單加入 `LKAIEffort`、新增 effort 說明一條、選項表新增一列；「支援的供應商」原本寫思考深度一律用 API 預設值，和本 change 衝突，一併改寫。七個值與 raw value 依序相同。選項表寫 `--effort <effort>`，照 `lkai --help` 實際顯示的參數名，不是本任務與 design 用來說明的 `<level>`。

## 6. 整體檢查

- [x] 6.1 [after: 4.1, 5.1, 5.2] 清掉所有憑證變數執行完整 `swift test`（通過、0 個警告）、`bash .github/scripts/release/tests/run-tests.sh`（全部通過）、`spectra validate add-chat-effort` 與 `spectra coverage add-chat-effort`（沒有缺漏）；`git diff --stat main` 沒有動到 `Package.swift`、`Sources/LKAIKit/Exports.swift`、`.github/` 與 `action.yml`；`grep -rn 'effort.rawValue\|\.rawValue' Sources/LKAIAnthropic Sources/LKAIOpenAI Sources/LKAIGemini` 沒有用 raw value 組出欄位值的結果。驗證：把指令與結果記在本任務下方。

  執行紀錄（2026-12-05）：清掉四個憑證變數，以全新的建置資料夾執行 `swift build --build-tests --scratch-path <scratchpad>/clean-build`（0 個警告）與 `swift test --skip-build`（全部通過；實際 API 測試顯示為略過），之後只改了文件，`Sources/` 與 `Tests/` 沒有再變動。文件完成後重跑：`bash .github/scripts/release/tests/run-tests.sh` 144 個測試全部通過；`spectra validate add-chat-effort` 通過；`spectra coverage add-chat-effort` 44 個情境與範例都有測試標記，沒有缺漏；`git diff --stat main -- Package.swift Sources/LKAIKit/Exports.swift .github/ action.yml` 沒有輸出；`grep -rn` 找 `.rawValue` 在三個供應商 target 沒有結果。

## 7. 第一輪審查的修正

來源：2026-12-05 第一輪審查的四份報告（`/spectra-verify`、`/spectra-review`、opus-xhigh-reviewer、fable-arch-reviewer）沒有 Critical，合併重複後 12 項，主對話逐項對照程式與 design 核對屬實，使用者選全部修正。delta spec 不改：cli-chat 對 `--effort` 的說明文字只要求列出七個值。7.1 到 7.5 改的檔案互不重疊。

- [x] 7.1 Gemini 的拒絕測試一個測試只有一組 Given／When／Then，請求內容的說明補齊：`Tests/LKAIGeminiTests/LKGeminiClientErrorTests.swift` 的 `stream與invoke_服務拒絕的思考等級_照原樣送出並丟出帶服務原文的invalidRequest` 拿掉 `for mode in` 迴圈，改成 `@Test(.timeLimit(.minutes(1)), arguments: LKGeminiClientErrorTests.rejectedEffortCases, LKAIChatClientProtocolTestSupport.CallMode.allCases)`，函式收 `(testCase:mode:)`，斷言不再帶 `"Mode: \(mode)"`，「每種呼叫方式各用一個新的替身」的 Note 刪掉或改寫（ios-dev-kit file-templates「一個測試只允許一組 When / Then」；迴圈寫法在第一種呼叫方式失敗時不會跑第二種）。`Sources/LKAIGemini/LKGeminiInteractionsRequestBody.swift` 型別說明的第一個 Note 拿掉 `thinking_budget`（下一個 Note 已說明不送它的原因）；`GenerationConfig.init` 補上和 `LKOpenAIResponsesRequestBody.Reasoning.init` 相同意思的 Note：不用 `rawValue`、不寫 `default`，`LKAIEffort` 新增 case 時這裡會編譯失敗；對應的寫法不改（design「Gemini 的等級對應留在 GenerationConfig.init，不抽成巢狀型別」）。驗證：`swift test --filter LKAIGeminiTests` 通過，拒絕測試由 2 個 test case 變成 4 個；把 `noReasoning` 改送其他字串時，拒絕測試只有 `noReasoning` 的兩個組合失敗。

  驗證紀錄（2026-12-05）：`swift test` 全部通過，拒絕測試以 `(testCase:mode:)` 執行 4 個 test case。反向檢查把 `GenerationConfig.init` 的 `noReasoning` 改送 `"broken"`，`swift test --filter LKAIGeminiTests` 失敗的是拒絕測試的 `noReasoning` × `.stream` 與 `noReasoning` × `.invoke` 兩個組合，以及請求測試 `stream_指定思考等級的請求_generation_config等於範例表的值` 的 `noReasoning` 一列；還原後以 `cmp` 確認與改壞前相同。

- [x] 7.2 Anthropic 請求內容的說明與程式一致：`Sources/LKAIAnthropic/LKAnthropicMessagesRequestBody.swift` 型別說明的 Note「不放 `thinking`，也不加 `anthropic-beta` 標頭」改成只針對 effort（effort 是 GA 功能，不需要 `anthropic-beta` 標頭；不送 `thinking`）：開啟拒答備援時 `LKAnthropicClient` 的 `makeURLRequest(for:)` 會加 `anthropic-beta`，而且標頭由 client 設定、不是這個型別。`OutputConfig.init` 補上和 `Reasoning.init` 相同意思的 Note。驗證：`swift test --filter LKAIAnthropicTests` 通過；`git diff` 只有 `///` 行。

  驗證紀錄（2026-12-05）：`git diff` 只有 `///` 行；`swift test` 全部通過（含 `LKAIAnthropicTests`）。新的 Note 與 `LKAnthropicClient.makeURLRequest(for:)` 一致：`anthropic-beta` 只在開啟拒答備援時設定。

- [x] 7.3 `LKAICore` 的說明寫出跨供應商可用的等級：`Sources/LKAICore/Chat/LKAIEffort.swift` 型別說明中逐模型的可用值快照，改成原則（支援的等級依供應商與模型而定）、跨供應商可用的子集（2026-12-05 查證時，四家的清單都列為可用的只有 `low`、`medium`、`high`，其餘等級寫出哪些供應商列為可用，數據取自 design Risks 的第二條），並指向 `docs/adding-a-provider.md` 第 4 章「effort」一列；每個 case 的 `///` 不只是名稱的中文，比照 `LKAIChatProvider` 寫出 raw value（也就是送出的值與 `lkai --effort` 的值）與用途；`Sources/LKAICore/Chat/LKAIChatRequest.swift` 的型別摘要以字元計不到 100，併回一行。驗證：`swift test --filter LKAICoreTests` 通過；`git diff` 只有 `///` 行；每行不超過 100 字元。

  驗證紀錄（2026-12-05）：`git diff` 只有 `///` 行，每行不超過 100 字元；`swift test` 全部通過（含 `LKAICoreTests`）。審查時把子集的說法改精確：Gemini 錯誤訊息列出的值也含 `xhigh`，所以「四家的清單都列為可用的只有三個」不成立，改寫成「都列為可用、也沒有實測被拒絕的只有 `low`、`medium`、`high`」，其他等級寫出被誰拒絕（`none`：Anthropic 與 Gemini；`minimal`：Anthropic 與 `gpt-6-luna`；`xhigh`：`gemini-3.5-flash-lite`；Gemini 的錯誤訊息不含 `max`）。design Risks 第二條與 README 改成同一個說法。

- [x] 7.4 `lkai` 的說明提醒輸出上限，CLI 測試的小修正：`Sources/LKAIKitCLI/Resources/Localizable.xcstrings` 的 `cli.help.effort` 在 en 與 zh-Hant 都補一句「思考與推理用掉的 token 算在 `--max-output-tokens` 內」；`Tests/LKAIKitCLITests/LKAICommandProcessTests.swift` 中「Reject an unknown effort value」測試的摘要以字元計不到 100，併回一行；`Tests/LKAIKitCLITests/LKAIChatInputTests.swift` 的 `init_傳入effort_原樣放進請求` 也涵蓋 nil，上方補一行 `// spectra-scenario: cli-chat / Leave the effort level absent without the option`。驗證：`swift test --filter LKAIKitCLITests` 通過，包含 help 測試對 `(values: none, minimal, low, medium, high, xhigh, max)` 的斷言（說明變長後不能被折行切開）；主對話審查兩種語言的說明。

  驗證紀錄（2026-12-05）：`swift test` 全部通過，包含 `lkai_要求說明_列出effort選項與七個值且退出碼為0`（en 說明 204 字元，加上值清單仍在測試設定的寬度內，沒有被折行）。en 為了放下新句子，把「depend on the provider and model」改成「vary by provider and model」，三個既有的意思都在；zh-Hant 沿用 `cli.help.maxOutputTokens` 的「思考用的 token」與「會計入」。`cli.help.effort` 的 comment 欄同步補上這一項；`jq empty` 通過。

- [x] 7.5 手冊、README 與 AGENTS.md 跟上 effort 的實際情形：
  - `docs/adding-a-provider.md`：第 3 章「`LKAIEffort` 增減 case 時」那一條補齊要手動更新的地方：`LKAIChatInputTests` 的 `init_傳入effort_原樣放進請求`（新增 case 時不會失敗，只會少測一列）、`LKAICommandProcessTests` help 測試的 `(values: …)` 字面值（新增 case 時會失敗）、`LKAIEffort.swift` 型別說明的可用等級、chat-client「Chat request content」與 cli-chat「Effort option」requirement 內文和「List the effort values in the help」寫出的七個值、手冊自己第 3 章的「七個等級」與第 4 章的「effort」一列；並寫明新 case 經 `CaseIterable` 自動成為 `--effort` 的值、`lkai` 沒有編譯期提醒，編譯器只提醒三個供應商 target 的 `switch`，`LKAIEffortTests` 與 help 測試會失敗、其餘不會失敗。第 3 章「不支援的等級照原樣送出」那一條中「`v1` 實際接受 `xhigh`」改成「`v1` 的錯誤訊息把 `xhigh` 列為可用的值，沒有實測成功的模型」。第 4 章「effort」一列的 Anthropic 欄註明與 `fallbacks` 併用沒有實測。第 7 章依該表格式加兩列（出處 `add-chat-effort`，狀態「留給之後」）：服務拒絕 effort 時 App 無法以程式判斷、effort 以外的思考設定要放請求還是 client，內容與觸發條件取自 design 的 Open Questions。
  - `README.md`：effort 說明那一條寫出跨供應商可用的 `low`、`medium`、`high`（附查證日期）；選項表 `--effort` 一列補上思考與推理的 token 算在 `--max-output-tokens` 內、等級高時可能先用完上限而以退出碼 2 結束。
  - `AGENTS.md` 架構段「`lkai`」那一條：「`lkai` 對 `LKAICore` 的 enum 刻意列出每個 case」改成明列 `LKAIError`、`LKAIFinishReason`、`LKAIChatStreamEvent`，並加一句：`LKAIEffort` 增減 case 時，編譯失敗的是三個供應商 target 的 `switch`，`lkai` 的 `--effort` 會自動多一個值。
  - 驗證：主對話逐段對照 design 審查；`grep -n '實際接受' docs/adding-a-provider.md` 沒有和 `xhigh` 有關的結果；README 與手冊列出的等級和 `LKAIEffort` 的 raw value 一致。

  驗證紀錄（2026-12-05）：主對話逐段對照 design 審查三份文件；`grep -n '實際接受' docs/adding-a-provider.md` 沒有結果；README 與手冊列出的等級和 `LKAIEffort` 的 raw value 一致；第 7 章新增的兩列欄數與表頭相同。第 3 章的分類以 `grep` 確認：`LKAIEffort.allCases` 只有 `LKAIEffortTests` 使用，`Sources/LKAIKitCLI/` 沒有對 `LKAIEffort` 的 `switch`。README 的跨供應商子集改成和 `LKAIEffort` 說明同一個說法。

- [x] 7.6 [after: 7.1, 7.2, 7.3] 主對話以反向檢查確認「新增等級時每家的 `switch` 都會編譯失敗」：暫時在 `LKAIEffort` 加一個 case，分別執行 `swift build --target LKAIAnthropic`、`swift build --target LKAIOpenAI`、`swift build --target LKAIGemini`，預期各在自己的請求內容型別出現一個 switch 不窮舉的編譯錯誤（Gemini 是對 `LKAIEffort?` 的 `switch`），`swift build --target LKAICore` 成功；以 `grep` 確認 `Sources/LKAIKitCLI/` 沒有對 `LKAIEffort` 的 `switch`。還原後以 `cmp` 確認與原檔相同，再執行 `swift build` 成功。驗證：把每個 target 的錯誤所在與還原結果記在本任務下方。

  驗證紀錄（2026-12-05）：在 `LKAIEffort` 的 `max` 後面暫時加上 `case probe`，逐一建置：`swift build --target LKAICore` 成功；`LKAIAnthropic` 失敗，唯一的錯誤是 `LKAnthropicMessagesRequestBody.swift` 的 `OutputConfig.init` 中 `switch must be exhaustive`（提示 `add missing case: '.probe'`）；`LKAIOpenAI` 失敗，唯一的錯誤在 `LKOpenAIResponsesRequestBody.swift` 的 `Reasoning.init`（`.probe`）；`LKAIGemini` 失敗，唯一的錯誤在 `LKGeminiInteractionsRequestBody.swift` 的 `GenerationConfig.init`（`.some(.probe)`，對 `LKAIEffort?` 的 `switch`）。`grep` 確認 `Sources/LKAIKitCLI/` 沒有對 `LKAIEffort` 的 `switch`，只有 `extension LKAIEffort: ExpressibleByArgument`。還原後以 `cmp` 確認與改動前相同，`git diff` 沒有差異，`swift build` 成功。

- [x] 7.7 [after: 7.4, 7.5, 7.6] 整體檢查與第二輪審查：清掉所有憑證變數，以全新的建置資料夾執行 `swift build --build-tests` 與 `swift test`（通過、0 個警告）；`bash .github/scripts/release/tests/run-tests.sh` 全部通過；`spectra validate add-chat-effort` 通過，`spectra coverage add-chat-effort` 沒有缺漏。之後同時執行 `/spectra-review add-chat-effort`，並交給 opus-xhigh-reviewer 與 fable-arch-reviewer 審第二輪；有問題時依同樣的流程新增修正任務，全部修完才封存。驗證：把指令與結果、第二輪審查的結論記在本任務下方。

  執行紀錄（2026-12-05）：清掉四個憑證變數，以全新的建置資料夾執行 `swift build --build-tests --scratch-path <scratchpad>/clean-build-77`（0 個警告）與 `swift test --skip-build`（7 個測試執行共 315 個測試全部通過，其中 4 個是既有的 known issue；實際 API 測試顯示為略過）；`bash .github/scripts/release/tests/run-tests.sh` 144 個全部通過；`spectra validate add-chat-effort` 通過；`spectra coverage add-chat-effort` 是 annotated 44、missing 0。第二輪審查：`/spectra-review`、opus-xhigh-reviewer 與 fable-arch-reviewer 同時執行，三份都沒有 Critical，合併重複後的修正列在第 8 節。

## 8. 第二輪審查的修正

來源：2026-12-05 第二輪審查的三份報告（`/spectra-review`、opus-xhigh-reviewer、fable-arch-reviewer），都沒有 Critical。合併重複後共 15 項，主對話逐項對照程式、測試與 design 核對屬實，依使用者「全部修正」的決定處理。delta spec 不改。design 已在這次 ingest 更新：Risks 第二條改成「其中四家都實測接受的只有 `low`」並寫明子集的來源；`output_config` 與 `fallbacks` 併用、`low` 為何是四個模型都接受的等級，這兩句只寫查證過的部分；Open Questions 第一項補上兩個觸發條件的差異與遷移代價，並新增第三項「服務不拒絕不支援的等級，或等級名稱由模型自訂」。8.1 到 8.4 改的檔案互不重疊。

- [x] 8.1 `LKAIEffort` 的說明不把 raw value 當成各家送出的值：`Sources/LKAICore/Chat/LKAIEffort.swift` 七個 case 的 `///` 只寫 raw value 與在七個等級中的位置，不寫「送出的值」，也不提 `lkai`（`LKAICore` 的公開說明不提下游）。型別說明寫一次：各家實際送出的值由各家請求內容型別的對應決定，2026-12-05 時都等於 raw value（design「各家以窮舉的 switch 把等級對應成欄位值」：兩者只是剛好相同，日後可以各自改變）。型別說明的「四家都實際送過的只有 `low`」改成「其中四家都實測接受的只有 `low`」：`none` 也送過四家，Anthropic 與 Gemini 拒絕。驗證：`git diff` 只有 `///` 行；每行不超過 100 字元；`grep -n 'lkai\|送出的值' Sources/LKAICore/Chat/LKAIEffort.swift` 只剩型別說明中「實際送出的值」那一句；`swift test --filter LKAICoreTests` 通過。

  驗證紀錄（2026-12-05）：`git diff` 只有 `///` 行；每行不超過 100 字元；`grep -n 'lkai\|送出的值' Sources/LKAICore/Chat/LKAIEffort.swift` 只剩型別說明中「各家實際送出的值由各家請求內容型別的對應決定」那一句；`swift test` 全部通過（含 `LKAICoreTests`）。

- [x] 8.2 每個等級都該成立的測試不再寫死等級清單：`Tests/LKAICoreTests/Chat/LKAIChatRequestTests.swift` 的 `validate_帶任一effort等級的合法請求_不丟錯` 改用 `LKAIEffort.allCases` 當引數，`Tests/LKAIKitCLITests/LKAIChatInputTests.swift` 的 `init_傳入effort_原樣放進請求` 改成 nil 加上 `LKAIEffort.allCases`。這兩個測試的預期值不經過各家的對應，不違反手冊「預期值不用 `rawValue` 或受測程式的對應產生」；repo 已有前例：`LKAICLITextTests`、`LKAIChatProviderTests`、`LKAICommandTests` 都用 `allCases` 當引數。依各家對應寫出預期值的範例表維持字面值，但要自己檢查是否涵蓋每個等級：`Tests/LKAIAnthropicTests/LKAnthropicClientTests.swift`、`Tests/LKAIOpenAITests/LKOpenAIClientTests.swift`、`Tests/LKAIGeminiTests/LKGeminiClientTests.swift` 的 effort 請求測試，以及 `Tests/LKAIKitCLITests/LKAICommandTests.swift` 的 `execute_指定effort選項_請求的effort等級是對應的等級`，範例表目前寫在 `@Test(arguments: [...])` 裡。要做的是：
  - 把這幾個範例表抽成 type 的 `static let`，存取層級比照同檔既有的範例表。
  - 每個檔案各加一個測試，斷言範例表的等級集合等於 `Set(LKAIEffort.allCases)`；測試名稱依「受測對象_情境_預期結果」，標記沿用該範例表測試的 `// spectra-scenario:`。
  - `Tests/LKAIOpenAITests/LKOpenAICodexClientTests.swift` 的範例表依 codex-provider spec 刻意只有四列，不加。

  驗證：
  - `swift test` 通過，新增的涵蓋測試共 4 個。
  - 新增 case 時，4 個涵蓋測試失敗，兩個改用 `allCases` 的測試自動多一列。這部分的反向檢查在 8.5 做。

  驗證紀錄（2026-12-05）：`swift test` 全部通過，測試數由 315 變成 319，新增的是四個 `effortCases_對照LKAIEffort的每個等級_範例表涵蓋全部等級`；`validate_帶任一effort等級的合法請求_不丟錯` 跑 7 個 test case，`init_傳入effort_原樣放進請求` 跑 8 個。範例表抽成 `private static let effortCases`，比照 `LKGeminiClientErrorTests.rejectedEffortCases`。審查時把涵蓋測試的斷言訊息改成英文（和 repo 既有的 `"Actual error: \(error)"` 一致），並把超過 100 字元的 `#expect` 拆成多行。新增 case 時的反向檢查在 8.5。

- [x] 8.3 CLI、Anthropic 與 Codex 實際 API 測試的說明跟上現況，只改 `///` 行：
  - `Tests/LKAIOpenAITests/LKOpenAICodexClientLiveTests.swift` 型別說明的「每次執行送出 2 個請求」改成 3 個：`invoke` 與 `stream` 各一個，加上 `effort: .low` 的 `invoke`。
  - `Tests/LKAIKitCLITests/LKAICommandTestSupport.swift` 的 `helpColumns` 說明改成：最長的一行是 `--effort` 的英文說明，2026-12-05 以 `COLUMNS=300` 實測為 285 字元，寬度維持 300。
  - `Sources/LKAIKitCLI/LKAICLIText.swift` 的 `helpEffort` 說明比照鄰近的 case，照抄 String Catalog comment 的必寫項目，補上思考用的 token 會計入 `--max-output-tokens`。
  - `Sources/LKAIKitCLI/LKAICommand.swift` 中 `extension LKAIEffort: ExpressibleByArgument` 的摘要合併後不到 100 字元，併回一行。
  - `Sources/LKAIAnthropic/LKAnthropicClient.swift` 的型別說明加一行 Note：請求有 effort 時只送 `output_config.effort`、不送 `thinking`。依 Claude API 參考資料，Claude Opus 4.8／4.7 不送 `thinking` 時不思考，所以 effort 不會讓它們思考；這一點沒有實測。供應商專屬的語意放在供應商 target，不放 `LKAICore`。

  驗證：`git diff` 只有 `///` 行；每行不超過 100 字元；`swift test` 通過。

  驗證紀錄（2026-12-05）：`git diff` 的增刪只有 `///` 行；每行不超過 100 字元，`LKAICommand.swift` 併回的摘要是 98 字元；`swift test` 全部通過。285 字元是主對話 2026-12-05 以 `COLUMNS=300` 執行 release 版 `lkai --help` 量到的最長一行。

- [x] 8.4 手冊、README 與 AGENTS.md 的同步義務與清單跟上現況：
  - `docs/adding-a-provider.md` 第 3 章：
    - 「新增供應商要動的既有檔案」那一條的「effort 不需要再動既有的檔案」改寫：程式不必動，但要重新核對以下說明：
      - `LKAIEffort.swift` 型別說明的跨供應商子集
      - README 中跨供應商子集那一句
      - `AGENTS.md` 與第 3 章 effort 清單中「三個供應商 target」的說法
    - effort 那一條登記反向義務，比照 Codex 共用型別的寫法：第 4 章「effort」一列的可用值或欄數改變時，重新導出跨供應商子集，同步 `LKAIEffort.swift` 與 README。
    - 新增供應商的完成前檢查加上 `grep -rnE 'Anthropic|OpenAI|Gemini|Codex' Sources/LKAICore`，逐一確認仍成立。目前有 12 處，`LKAIFinishReason.swift` 的「目前只有 Anthropic」也是這一類。
    - effort 那一條的完成前檢查加上 `grep -rn 'rawValue' Sources/LKAIAnthropic Sources/LKAIOpenAI Sources/LKAIGemini | grep -v '///'`，預期沒有結果。
  - 第 3 章「`LKAIEffort` 增減 case 時」的清單：
    - 改成以新增 case 為主，補一句移除時的差別：寫死清單的測試會因為引用已刪除的 case 而編譯失敗。
    - 分類依 8.2 之後的測試更新：
      - 測試會失敗：`LKAIEffortTests`、help 測試的 `(values: …)` 字面值，以及 8.2 的 4 個涵蓋測試。
      - 自動涵蓋新等級：`LKAIChatRequestTests`、`LKAIChatInputTests`。
      - 不會失敗、要自己記得：Codex 的四列範例表、spec，以及文件。文件項寫成「`LKAIEffort.swift` 型別與 case 的說明」，因為 case 說明寫了相鄰的等級。
  - 第 3 章「共用型別與 API 演進」列 `LKAIError`、`LKAIFinishReason`、`LKAIChatStreamEvent` 的那一條，加一句指向 effort 的清單。
  - Codex access token 不存 Keychain 那一條的「`LKOpenAICodexClientLiveTests` 每次執行送 2 個請求」改成 3 個。
  - 第 7 章：
    - 「服務拒絕 effort 時，App 無法以程式判斷」那一列補上兩句，內容同 design Open Questions 第一項：兩個觸發條件導向不同的解法，以及遷移代價。
    - 依表格格式新增一列，出處 `add-chat-effort`，狀態「留給之後」，內容與觸發條件取自 design Open Questions 第三項「服務不拒絕不支援的等級，或等級名稱由模型自訂」，並註明依據只有 Ollama 的文件、沒有實測。
    - 「Codex 檔案沒有 `public` 與 `unredactedValue` 的允許位置只靠完成前的 grep」那一列的候選加上 `rawValue` 的 grep。
  - `README.md` effort 那一條的「`.noReasoning`（送出 `none`）」改成 raw value 的說法。
  - `AGENTS.md` 架構段「`lkai`」那一條的「`--effort` 會自動多一個值」改成「多或少一個值」。

  驗證：
  - 主對話逐段對照 design 與程式審查。
  - `grep -n 'effort 不需要再動既有的檔案\|送 2 個請求' docs/adding-a-provider.md` 沒有結果。
  - 第 7 章每列的欄數和表頭相同。
  - 清單的分類和 8.2 完成後的實際測試一致：打開測試確認。

  驗證紀錄（2026-12-05）：主對話逐段對照 design 與程式審查三份文件；`grep -n 'effort 不需要再動既有的檔案\|送 2 個請求' docs/adding-a-provider.md` 沒有結果；第 7 章 49 列的欄數都相同；清單的分類已打開 8.2 之後的測試確認（四個涵蓋測試、兩個改用 `allCases` 的測試、Codex 的四列範例表）；`rawValue` 的 grep 沒有結果，`LKAICore` 點名供應商的 grep 是 12 處。新供應商的 grep 放在第 3 章「新增供應商要動的既有檔案」那一條，因為手冊沒有一般性的完成前清單。

- [x] 8.5 [after: 8.1, 8.2, 8.3, 8.4] 整體檢查與第三輪審查：
  - 反向檢查：暫時在 `LKAIEffort` 加一個 case。
    - 預期 `swift build --target LKAIAnthropic`、`LKAIOpenAI`、`LKAIGemini` 各有一個 switch 不窮舉的編譯錯誤，`swift build --target LKAICore` 成功。
    - 再暫時把三個供應商的 `switch` 補上這個 case，執行 `swift test`：預期 8.2 的 4 個涵蓋測試失敗，`LKAIChatRequestTests` 與 `LKAIChatInputTests` 的那兩個測試多一列並通過。
    - 還原後以 `cmp` 確認與原檔相同。
  - 整體檢查：清掉所有憑證變數，以全新的建置資料夾執行 `swift build --build-tests` 與 `swift test`，通過且 0 個警告；`bash .github/scripts/release/tests/run-tests.sh` 全部通過；`spectra validate add-chat-effort` 通過；`spectra coverage add-chat-effort` 沒有缺漏。
  - 第三輪審查：之後同時執行 `/spectra-review add-chat-effort`，並交給 opus-xhigh-reviewer 與 fable-arch-reviewer。有問題時依同樣的流程新增修正任務，全部修完才封存。

  驗證：把指令與結果、第三輪審查的結論記在本任務下方。

  執行紀錄（2026-12-05 到 2026-12-06）：反向檢查在 `LKAIEffort` 暫時加上 `case probe`：`swift build --target LKAICore` 成功，`LKAIAnthropic`、`LKAIOpenAI`、`LKAIGemini` 各只有一個 `switch must be exhaustive`（Gemini 提示 `.some(.probe)`）；再暫時把三家的 `switch` 補上這個 case，`swift test` 失敗的剛好是 `LKAIEffortTests` 的 `allCases_依宣告順序_與範例表的case和rawValue一致`、help 測試 `lkai_要求說明_列出effort選項與七個值且退出碼為0` 與四個 `effortCases_對照LKAIEffort的每個等級_範例表涵蓋全部等級`，`validate_帶任一effort等級的合法請求_不丟錯` 與 `init_傳入effort_原樣放進請求` 各多一列（8 個與 9 個 test case）並通過；四個檔案還原後以 `cmp` 確認相同，`git diff` 沒有差異。整體檢查：清掉四個憑證變數，以全新的建置資料夾 `swift build --build-tests`（0 個警告）與 `swift test --skip-build`（319 個測試全部通過，其中 4 個是既有的 known issue）；release tests 144 個全部通過；`spectra validate` 通過；`spectra coverage` 是 annotated 44、missing 0。第三輪審查：`/spectra-review` 沒有發現；opus-xhigh-reviewer 1 項 Warning、1 項 Suggestion，fable-arch-reviewer 3 項 Suggestion，都沒有 Critical、都只涉及文件，合併後的修正列在第 9 節。

## 9. 第三輪審查的修正

來源：2026-12-06 第三輪審查的三份報告。`/spectra-review` 沒有發現問題；opus-xhigh-reviewer 有 1 項 Warning、1 項 Suggestion；fable-arch-reviewer 有 3 項 Suggestion。三份都沒有 Critical，程式與測試也沒有問題，要改的全是文件的文字。主對話已逐項打開手冊與 README 核對，確認屬實，依使用者「全部修正」的決定處理。delta spec 不改。design 已在這次 ingest 更新：Open Questions 第三項的觸發條件加上「重新查證既有供應商」。

- [x] 9.1 手冊與 README 讓下一家供應商也照著做涵蓋測試，並把各個義務的入口接起來。以下各點都在 `docs/adding-a-provider.md`，最後一點在 `README.md`：
  - 第 3 章「測試」的「請求測試」那一條：寫明有自己請求內容型別的供應商，七列的範例表寫成 `private static let effortCases`，另加一個涵蓋測試，斷言範例表的等級集合等於 `Set(LKAIEffort.allCases)`，比照 `LKGeminiClientTests` 的 `effortCases_對照LKAIEffort的每個等級_範例表涵蓋全部等級`。沿用另一家請求內容、spec 刻意不涵蓋每個等級的供應商（Codex 的四列）不加。
  - 第 3 章 Gemini 參考實作的檔案清單：`LKGeminiClientTests.swift` 的角色補上涵蓋測試。
  - 第 3 章「新增供應商要動的既有檔案」，effort 要重新核對的說明：加上 effort 清單「測試會失敗」那一項列出的涵蓋測試檔，新供應商加了自己的涵蓋測試後要補進去。
  - 同一條 `LKAICore` 點名供應商的 grep：補上「把新供應商的名稱加進樣式」，比照 `rawValue` 那個 grep 的「把新 target 的目錄加進 grep」。
  - 第 4 章「effort」一列或第 4 章的前言：加一句「這一列的可用值或欄數改變時，見第 3 章 effort 那一條的反向義務」。重新查證既有供應商時，改的是這一列，不會經過「新增供應商要動的既有檔案」。
  - 第 3 章「不支援的等級照原樣送出」那一條，結尾「以實際請求確認它拒絕等級的回應」之後補一句：服務不拒絕不支援的等級，或等級名稱由模型自訂時，不在 client 擋下或換值，見第 7 章「服務不拒絕不支援的等級，或等級名稱由模型自訂」那一列。
  - 第 7 章那一列的觸發條件，「下一家核對……時」改成「新增供應商，或重新查證既有供應商的『effort』一列時」，和 design Open Questions 第三項一致。
  - `README.md` effort 那一條：跨供應商子集那一句之後補上「其中各家都實測接受的只有 `.low`」，和 `LKAIEffort.swift` 型別說明一致。

  驗證：
  - 主對話逐段對照 design 與程式審查。
  - `grep -n '涵蓋測試' docs/adding-a-provider.md` 在「測試」一節、Gemini 檔案清單、「新增供應商要動的既有檔案」與 effort 清單都有結果。
  - 第 7 章每列的欄數和表頭相同。

  驗證紀錄（2026-12-06）：sonnet-xhigh-implementer 實作，主對話以 word diff 逐點對照本任務的八點、design 與程式，八點都已寫入且正確。`grep -n '涵蓋測試' docs/adding-a-provider.md` 在第 54、56 行（effort 清單）、第 73 行（Gemini 檔案清單）、第 84 行（新增供應商要動的既有檔案）與第 173 行（「測試」一節）有結果；`下一家核對` 沒有結果。第 7 章 49 列都是 5 個 `|`，第 4 章 31 列都是 6 個 `|`，和各自的表頭相同。
- [x] 9.2 [after: 9.1] 整體檢查與第四輪審查：
  - 整體檢查：`swift test` 通過；`spectra validate add-chat-effort` 通過；`spectra coverage add-chat-effort` 沒有缺漏。
  - 第四輪審查：同時執行 `/spectra-review add-chat-effort`，並交給 opus-xhigh-reviewer 與 fable-arch-reviewer，範圍是第 9 節的改動，以及它和整份手冊、design 是否一致。有問題時依同樣的流程新增修正任務，全部修完才封存。

  驗證：把指令與結果、第四輪審查的結論記在本任務下方。

  執行紀錄（2026-12-06）：整體檢查：清掉四個憑證變數執行 `swift test`，退出碼 0，319 個測試全部通過（其中 4 個是既有的 known issue），實際 API 測試略過；release tests 144 個全部通過；`spectra validate add-chat-effort` 通過；`spectra coverage add-chat-effort` 是 annotated 44、missing 0。第四輪審查：`/spectra-review` 沒有發現；opus-xhigh-reviewer 3 項 Suggestion，fable-arch-reviewer 2 項 Suggestion（其中一項含 design 的三句），都沒有 Critical 與 Warning、都只涉及文件；主對話逐項打開原文核對，全部屬實，合併後的修正列在第 10 節。

## 10. 第四輪審查的修正

來源：2026-12-06 第四輪審查的三份報告。`/spectra-review` 沒有發現問題；opus-xhigh-reviewer 有 3 項 Suggestion；fable-arch-reviewer 有 2 項 Suggestion，另有 2 點觀察與 1 個附帶提醒。三份都沒有 Critical 與 Warning，程式與測試也沒有問題，要改的全是文件的文字。主對話已逐項打開手冊、design、spec 與測試核對，確認屬實，依使用者「全部修正」的決定處理，觀察與附帶提醒也一併處理。delta spec 不改。design 已在這次 ingest 更新四處：

- Implementation Contract 的驗收把 `LKOpenAICodexClientTests` 拿出來，改成依 codex-provider spec 的四列，和 spec、測試、2.2 與手冊第 3 章一致。
- 決策「不支援的等級照原樣送出，由服務拒絕」的理由改成「服務的訊息多半寫出可用的值」，並寫明 Gemini 拒絕 `xhigh` 時沒有列出，和 Risks 一致。
- Gemini 選定 Interactions API `v1` 的括號，從手冊第 6 章（現在已清空）改指第 7 章「Gemini 用 generateContent 還是 Interactions API；`candidatesTokenCount` 是否不含思考」那一列。
- Open Questions 第三項補上「沒有 effort 欄位的新供應商屬於同一類」，觸發條件加上「或新供應商沒有 effort 欄位」。

- [x] 10.1 手冊讓重新查證既有供應商時也走得到第 7 章，並讓「新增供應商要動的既有檔案」管到 effort 清單的每一項。以下各點都在 `docs/adding-a-provider.md`，`README.md` 不改：
  - 第 4 章「effort」一列第一格的註記：在「這一列的可用值或欄數改變時，見第 3 章 effort 那一條的反向義務」之後補一句：查證時發現服務不拒絕不支援的等級、等級名稱由模型自訂，或新供應商沒有 effort 欄位，先看第 7 章「服務不拒絕不支援的等級，或等級名稱由模型自訂」那一列。重新查證既有供應商時，這一格是唯一的入口。
  - 第 3 章 effort 那一條的反向義務（「跨供應商可用的子集是從第 4 章『effort』一列導出的摘要」那一條）：
    - 補一句：導出規則以「不支援的等級會被服務以 400 拒絕」為前提；某家不再以 400 拒絕不支援的等級（改成無聲換值或忽略）時，不能因此把那個等級算成「沒有實測被拒絕」而放進子集，先看第 7 章同一列。
    - 要同步的地方，除了 `LKAIEffort.swift` 的型別說明與 `README.md`，補上本條括號裡的現值（2026-12-05 的子集）。
  - 第 3 章「新增供應商要動的既有檔案」的 effort 重新核對清單：
    - 「四處」改成「五處」，補一項：effort 清單「不會失敗、要自己記得」那一項。新供應商的 spec 有 effort 範例表時，把它算進那一項「四家供應商 spec 的 effort 範例表」的說法，家數跟著改；沿用另一家請求內容、spec 只寫部分列的供應商（像 Codex），把它的測試檔比照 `LKOpenAICodexClientTests` 補進那一項。
    - 涵蓋測試檔那一項拿掉括號裡重複的四個測試檔名，只指向「測試會失敗」那一項的清單，避免下一家補檔名時兩處不一致。
  - 第 7 章「服務不拒絕不支援的等級，或等級名稱由模型自訂」那一列：項目名稱不改（第 3 章與第 4 章以這個名稱指向它）；內容補一句「沒有 effort 欄位的新供應商屬於同一類：它送不出 App 選的等級，App 的等級同樣被無聲忽略」，觸發條件補上「或新供應商沒有 effort 欄位」，和 design Open Questions 第三項一致。

  驗證：
  - 主對話逐段對照 design 與手冊審查。
  - 第 4 章「effort」一列的註記與第 3 章的反向義務，都有指向第 7 章那一列的句子，引用的項目名稱和第 7 章一字不差。
  - 「新增供應商要動的既有檔案」的 effort 重新核對清單寫「五處」，底下剛好五項。
  - 第 7 章每列都是 5 個 `|`，第 4 章每列都是 6 個 `|`，和各自的表頭相同。

  驗證紀錄（2026-12-06）：sonnet-xhigh-implementer 實作，只改 `docs/adding-a-provider.md`。主對話以字元層級的 diff 逐點對照本任務的四點與 design Open Questions 第三項，四點都已寫入且正確，沒有動到其他段落。`grep -n '服務不拒絕不支援的等級，或等級名稱由模型自訂'` 在第 3 章「不支援的等級照原樣送出」那一條、反向義務、第 4 章「effort」一列與第 7 章那一列各有一筆，名稱一字不差；「新增供應商要動的既有檔案」的 effort 重新核對清單寫「五處」，底下剛好五項；第 5 項引用的「四家供應商 spec 的 effort 範例表」和 effort 清單的原文相同。第 7 章 49 列都是 5 個 `|`，第 4 章 31 列都是 6 個 `|`。
- [x] 10.2 [after: 10.1] 整體檢查與第五輪審查：
  - 整體檢查：`swift test` 通過；`spectra validate add-chat-effort` 通過；`spectra coverage add-chat-effort` 沒有缺漏。
  - 第五輪審查：同時執行 `/spectra-review add-chat-effort`，並交給 opus-xhigh-reviewer 與 fable-arch-reviewer，範圍是第 10 節的改動（包括這次 ingest 對 design 的四處修改），以及它和整份手冊、design 是否一致。有問題時依同樣的流程新增修正任務，全部修完才封存。

  驗證：把指令與結果、第五輪審查的結論記在本任務下方。

  執行紀錄（2026-12-06）：整體檢查：清掉四個憑證變數執行 `swift test`，退出碼 0，319 個測試全部通過（其中 4 個是既有的 known issue），實際 API 測試略過；release tests 144 個全部通過；`spectra validate add-chat-effort` 通過；`spectra coverage add-chat-effort` 是 annotated 44、missing 0。第五輪審查：`/spectra-review` 沒有發現；opus-xhigh-reviewer 2 項 Suggestion，fable-arch-reviewer 2 項 Suggestion 與 1 則附註，都沒有 Critical 與 Warning、都只涉及文件，兩份的第一項是同一句。主對話逐項打開原文核對：fable 附註說 proposal 的影響清單也只列手冊第 3、4 章與 `README.md`，這點不成立（proposal 列了第 3、4、5、7 章與 `AGENTS.md`），只有 design 的「範圍內」漏列；其餘屬實，合併後的修正列在第 11 節。

## 11. 第五輪審查的修正

來源：2026-12-06 第五輪審查的三份報告。`/spectra-review` 沒有發現問題；opus-xhigh-reviewer 有 2 項 Suggestion；fable-arch-reviewer 有 2 項 Suggestion 與 1 則附註。三份都沒有 Critical 與 Warning，程式與測試也沒有問題，要改的全是文件的文字。兩份的第一項是同一句：第 10 節把「新供應商沒有 effort 欄位」補進第 4 章、第 7 章與 design，第 3 章指向第 7 章的那一句沒有跟上。主對話已逐項打開原文核對；fable 附註中「proposal 的影響清單也漏列」不成立，其餘屬實，依使用者「全部修正」的決定處理。delta spec 不改。design 已在這次 ingest 更新一處：Implementation Contract 的「範圍內」補上 `LKAnthropicClient` 的說明、手冊第 5 章與第 7 章、`AGENTS.md`，和 proposal 的影響清單一致。

- [x] 11.1 手冊第 3 章 effort 那一條的觸發條件與同步範圍，和第 4 章、第 7 章一致。以下各點都在 `docs/adding-a-provider.md`，`README.md` 不改：
  - 「不支援的等級照原樣送出」那一條的結尾：條件改成和第 4 章「effort」一列的註記同一組、同一順序：「服務不拒絕不支援的等級、等級名稱由模型自訂，或新供應商沒有 effort 欄位時」；後半寫明不在 client 擋下、換值或自行略過，先看第 7 章「服務不拒絕不支援的等級，或等級名稱由模型自訂」那一列。項目名稱不改。
  - 「每家的請求內容型別以窮舉的 `switch` 把 `LKAIEffort` 對應成自己的欄位值」那一條的「新增供應商時，在自己的請求內容型別照這個做法對應」之後補一句：新供應商沒有 effort 欄位時，不自己做一個對應或略過，先看第 7 章同一列。
  - 反向義務（「跨供應商可用的子集是從第 4 章『effort』一列導出的摘要」那一條）：
    - 「某家不再以 400 拒絕不支援的等級」改成「某家不以 400 拒絕不支援的等級」，涵蓋本來就不拒絕的新供應商，用語和第 7 章的項目名稱一致。
    - 前提句補半句：新供應商沒有 effort 欄位時，子集怎麼算同樣先看那一列。
    - 導出規則那一句與括號裡的現值，兩個「四家都實測接受」改成「各家都實測接受」，和同一句前半的「各家都列為可用」以及 `README.md` 一致；`LKAIEffort.swift` 型別說明的「四家」前面點名了四家，不改。
  - 「新增供應商要動的既有檔案」的 effort 重新核對清單第 5 項：條件從「沿用另一家請求內容、spec 只寫部分列的供應商（像 Codex）」改成「沿用另一家請求內容、測試的 effort 範例表沒有涵蓋測試的供應商（像 Codex，不論 spec 寫了幾列）」：該不該補進「不會失敗、要自己記得」，看範例表有沒有涵蓋測試，不看 spec 的列數。

  驗證：
  - 主對話逐段對照 design 與手冊審查。
  - `grep -n '新供應商沒有 effort 欄位' docs/adding-a-provider.md` 在第 3 章「不支援的等級照原樣送出」那一條、窮舉 `switch` 那一條、反向義務、第 4 章「effort」一列與第 7 章那一列都有結果。
  - `grep -n '不再以 400' docs/adding-a-provider.md` 沒有結果；反向義務那一條沒有「四家都實測接受」。
  - 第 7 章每列都是 5 個 `|`，第 4 章每列都是 6 個 `|`，和各自的表頭相同。

  驗證紀錄（2026-12-06）：sonnet-xhigh-implementer 實作，只改 `docs/adding-a-provider.md`。主對話以字元層級的 diff 逐點對照本任務的四點，都已寫入且正確，沒有動到其他段落；反向義務的前提句寫成「某家不以 400 拒絕不支援的等級（改成無聲換值或忽略），或新供應商沒有 effort 欄位時，不能因此把那家沒被拒絕或根本送不出的等級算成『沒有實測被拒絕』而放進子集」，兩種情形都導向第 7 章那一列。`grep -n '新供應商沒有 effort 欄位'` 在窮舉 `switch` 那一條、「不支援的等級照原樣送出」那一條、反向義務、第 4 章「effort」一列與第 7 章那一列都有結果；`不再以 400` 沒有結果，反向義務那一條沒有「四家」；第 7 章 49 列都是 5 個 `|`，第 4 章 31 列都是 6 個 `|`。
- [x] 11.2 [after: 11.1] 整體檢查與第六輪審查：
  - 整體檢查：`swift test` 通過；`spectra validate add-chat-effort` 通過；`spectra coverage add-chat-effort` 沒有缺漏。
  - 第六輪審查：同時執行 `/spectra-review add-chat-effort`，並交給 opus-xhigh-reviewer 與 fable-arch-reviewer，範圍是第 11 節的改動（包括這次 ingest 對 design 的修改），以及它和整份手冊、design 是否一致。有問題時依同樣的流程新增修正任務，全部修完才封存。

  驗證：把指令與結果、第六輪審查的結論記在本任務下方。

  執行紀錄（2026-12-06）：整體檢查：清掉四個憑證變數執行 `swift test`，退出碼 0，319 個測試全部通過（其中 4 個是既有的 known issue），實際 API 測試略過；release tests 144 個全部通過；`spectra validate add-chat-effort` 通過；`spectra coverage add-chat-effort` 是 annotated 44、missing 0。第六輪審查：`/spectra-review` 沒有發現；fable-arch-reviewer 沒有發現問題，五種情境的路徑都通，只有 1 則附註；opus-xhigh-reviewer 2 項 Suggestion，其中一項和 fable 的附註相同。都沒有 Critical 與 Warning、都只涉及文件。主對話逐項打開原文核對，屬實：本節開頭說 design「範圍內」補上的項目「和 proposal 的影響清單一致」，但 proposal 的 Modified 沒有列 `LKAnthropicClient.swift` 與 `LKAICommandTestSupport.swift`（兩者都在 8.3 改了說明）；反向義務叫讀者到第 7 章看子集怎麼算，第 7 章那一列與 design Open Questions 第三項「到時一起決定」的事項卻沒有子集。fable 認為後者的結構可以接受，依使用者「全部修正」的決定照樣處理。合併後的修正列在第 12 節。

## 12. 第六輪審查的修正

來源：2026-12-06 第六輪審查的三份報告。`/spectra-review` 與 fable-arch-reviewer 都沒有發現問題，fable 有 1 則附註；opus-xhigh-reviewer 有 2 項 Suggestion，其中一項和 fable 的附註相同。三份都沒有 Critical 與 Warning，程式與測試也沒有問題，要改的全是文件的文字。主對話已逐項打開原文核對，確認屬實，依使用者「全部修正」的決定處理。delta spec 不改。proposal 與 design 已在這次 ingest 更新：

- proposal 的 Impact「Modified」補上 `Sources/LKAIAnthropic/LKAnthropicClient.swift`（型別說明）與 `Tests/LKAIKitCLITests/LKAICommandTestSupport.swift`（`helpColumns` 的說明），兩者都在 8.3 改過。第 11 節開頭「和 proposal 的影響清單一致」那一句，經這次補上才成立。
- design「範圍內」改成「三個請求內容型別、`LKAnthropicClient` 的說明」，避免讀成請求內容型別只改了說明；README 改成「範例、說明與選項表」，和 proposal 同義。
- design Open Questions 第三項「到時一起決定」的事項補上第四件：跨供應商的子集怎麼導出（這家算不算進「各家」），以及 `LKAIEffort.swift` 型別說明與 `README.md` 中子集的那一句怎麼寫。手冊第 3 章的反向義務把「子集怎麼算」交給第 7 章那一列，那一列和 design 卻沒有列出子集。

- [x] 12.1 手冊第 7 章「服務不拒絕不支援的等級，或等級名稱由模型自訂」那一列「到時一起決定」的事項補上子集，和 design Open Questions 第三項一字一致：在「`LKAIEffort` 是否還夠用」之後接「，以及跨供應商的子集怎麼導出（這家算不算進「各家」）、`LKAIEffort.swift` 型別說明與 `README.md` 中子集的那一句怎麼寫」。只改 `docs/adding-a-provider.md` 的這一格，項目名稱與其他欄不改。

  驗證：
  - 主對話對照 design Open Questions 第三項審查。
  - `grep -c '跨供應商的子集怎麼導出' docs/adding-a-provider.md` 是 1，`docs/spectra/changes/add-chat-effort/design.md` 也是 1，兩處「到時一起決定」之後的文字相同。
  - 第 7 章每列都是 5 個 `|`，和表頭相同。

  驗證紀錄（2026-12-06）：haiku-max-implementer 實作，只改 `docs/adding-a-provider.md` 第 7 章那一格。主對話以字元層級的 diff 確認只在「`LKAIEffort` 是否還夠用」之後加上指定的文字；`grep -c '跨供應商的子集怎麼導出'` 在手冊與 design 都是 1，兩處「到時一起決定」之後的文字（去掉表格格尾的空白）相同；第 7 章 49 列都是 5 個 `|`。
- [x] 12.2 [after: 12.1] 整體檢查與第七輪審查：
  - 整體檢查：`swift test` 通過；`spectra validate add-chat-effort` 通過；`spectra coverage add-chat-effort` 沒有缺漏。
  - 第七輪審查：同時執行 `/spectra-review add-chat-effort`，並交給 opus-xhigh-reviewer 與 fable-arch-reviewer，範圍是第 12 節的改動（包括這次 ingest 對 proposal 與 design 的修改），以及它和整份手冊、proposal、design 是否一致。有問題時依同樣的流程新增修正任務，全部修完才封存。

  驗證：把指令與結果、第七輪審查的結論記在本任務下方。

  執行紀錄（2026-12-06）：整體檢查：清掉四個憑證變數執行 `swift test`，退出碼 0，319 個測試全部通過（其中 4 個是既有的 known issue），實際 API 測試略過；release tests 144 個全部通過；`spectra validate add-chat-effort` 通過；`spectra coverage add-chat-effort` 是 annotated 44、missing 0。第七輪審查：`/spectra-review`、opus-xhigh-reviewer 與 fable-arch-reviewer 都沒有發現問題（Critical、Warning、Suggestion 都是 0）。opus 逐檔確認 proposal 的 Impact 和 `git diff main...HEAD` 相同、第 7 章那一格和 design Open Questions 第三項一字一致；fable 確認第 3 章三處、反向義務與第 4 章註記交給第 7 章那一列的事，那一列都有對應的待決事項。不需要再新增修正任務。

  封存前的補充（2026-12-06）：`/spectra-verify add-chat-effort` 沒有發現問題（7 條需求都有實作，44 個情境與範例都有測試）。它指出四家實際 API 測試的紀錄（4.2）早於 `879859d`，所以以 Keychain 的三把金鑰與 `~/.codex/auth.json` 的 access token 重跑 `LKAnthropicClientLiveTests`、`LKOpenAIClientLiveTests`、`LKGeminiClientLiveTests` 與 `LKOpenAICodexClientLiveTests`：退出碼 0，12 個測試全部通過，其中四個 `invoke_effort為low_結果以完成結束且文字不為空` 各一個；輸出中沒有出現任何金鑰。
