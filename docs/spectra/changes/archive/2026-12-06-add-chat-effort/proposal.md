## Why

App 透過 LKAIKit 呼叫 AI 時沒辦法指定 effort（思考深度與推理設定），只能用各家 API 的預設值：`LKAIChatRequest` 沒有這個欄位，四家 client 也都刻意不送（`add-chat-abstraction-anthropic` 等 change 的 Non-Goals 只是把它排除在當時的範圍外）。預設值依模型而不同（例如 Claude Opus 5.5 預設 `medium`、多數 Claude 模型是 `high`、OpenAI 是 `medium`），App 要依用途在品質、速度與費用之間取捨時沒有辦法調整；`lkai` 也一樣，而 Codex 只能透過 `lkai` 使用。

## What Changes

- `LKAICore` 新增公開型別 `LKAIEffort`（`@nonexhaustive` enum，`String` raw value），七個等級：`noReasoning`（raw value `none`）、`minimal`、`low`、`medium`、`high`、`xhigh`、`max`，是四家可用等級的聯集。
- `LKAIChatRequest` 新增選填欄位 `effort: LKAIEffort?`，`init` 的新參數預設 nil；nil 時任何一家都不送 effort 相關的欄位，行為與現在相同。共同的請求檢查（`validate()`）不檢查 effort。
- 四家 client 把 effort 原樣送到各自的欄位，以窮舉的 `switch` 對應成等級的名稱：
  - `LKAnthropicClient`：`output_config.effort`；不送 `thinking` 設定。
  - `LKOpenAIClient`：`reasoning.effort`。
  - `LKGeminiClient`：`generation_config.thinking_level`。
  - `LKOpenAICodexClient`：沿用 `LKOpenAIResponsesRequestBody`，同樣是 `reasoning.effort`。
- 某家或某個模型不支援的等級照原樣送出，由服務以 HTTP 400 拒絕，經各家既有的錯誤對應成為帶訊息的無效請求（`.invalidRequest`），和 OpenAI 的輸出上限低於 16 時的做法相同。
- `lkai` 新增選項 `--effort <level>`：選填，沒給時不送；值是七個等級的 raw value，不認得的值由 swift-argument-parser 拒絕，退出碼 64。說明文字有英文與正體中文兩種。`release.sh` 與發版流程不改。
- 對 codex-provider 的影響（`docs/adding-a-provider.md` 第 3 章「沿用那一家的實作」的反向義務）：`LKOpenAIResponsesRequestBody` 是 OpenAI 與 Codex 共用的請求內容，加上 `reasoning` 之後，Codex 的請求在 `effort` 不是 nil 時也帶 `reasoning.effort`；nil 時與現在相同。2026-12-05 已對 Codex 端點的 `gpt-6-luna` 實測七個等級：`minimal` 以外的六個都被接受；`minimal` 回 OpenAI 格式的 HTTP 400，Codex 現有的錯誤對應已把它轉成帶服務原文訊息的 `.invalidRequest`，不必修改。完成前以 `LKOpenAICodexClientLiveTests` 重新確認。
- 相容性：`LKAIChatRequest.init` 的新參數有預設值，既有的呼叫端不必修改；`LKAIEffort` 標 `@nonexhaustive`，日後新增等級不破壞 App 的 `switch`。沒有破壞性變更。

## Capabilities

### New Capabilities

（無）

### Modified Capabilities

- `chat-client`：請求內容多一個選填的 effort 等級，列出七個等級；共同的請求檢查不因 effort 拒絕請求。
- `anthropic-provider`：Messages API 的請求在有 effort 時帶 `output_config.effort`；不支援的等級照原樣送出，由 API 拒絕。
- `openai-provider`：Responses API 的請求在有 effort 時帶 `reasoning.effort`，取代原本「不送 `reasoning`」的規則；不支援的等級照原樣送出，由 API 拒絕。
- `gemini-provider`：Interactions API 的請求在有 effort 時於 `generation_config` 帶 `thinking_level`，取代原本「不送思考設定」的規則。
- `codex-provider`：Codex 的請求沿用 OpenAI 的請求內容，所以有 effort 時同樣帶 `reasoning.effort`；新增情境確認這一點，並以實測的 400 確認服務拒絕某個等級時回報帶原文訊息的無效請求。
- `cli-chat`：新增 `--effort` 選項，請求依它設定 effort；不認得的值以退出碼 64 拒絕。

## Impact

- Affected specs: `chat-client`、`anthropic-provider`、`openai-provider`、`gemini-provider`、`codex-provider`、`cli-chat`
- Affected code:
  - New:
    - `Sources/LKAICore/Chat/LKAIEffort.swift`
    - `Tests/LKAICoreTests/Chat/LKAIEffortTests.swift`
  - Modified:
    - `Sources/LKAICore/Chat/LKAIChatRequest.swift`
    - `Sources/LKAIAnthropic/LKAnthropicMessagesRequestBody.swift`
    - `Sources/LKAIAnthropic/LKAnthropicClient.swift`（型別說明：effort 只送 `output_config.effort`、不送 `thinking`）
    - `Sources/LKAIOpenAI/LKOpenAIResponsesRequestBody.swift`
    - `Sources/LKAIGemini/LKGeminiInteractionsRequestBody.swift`
    - `Sources/LKAIKitCLI/LKAICommand.swift`
    - `Sources/LKAIKitCLI/LKAIChatInput.swift`
    - `Sources/LKAIKitCLI/LKAICLIText.swift`
    - `Sources/LKAIKitCLI/Resources/Localizable.xcstrings`
    - `Tests/LKAICoreTests/Chat/LKAIChatRequestTests.swift`
    - `Tests/LKAIAnthropicTests/LKAnthropicClientTests.swift`、`Tests/LKAIAnthropicTests/LKAnthropicClientErrorTests.swift`、`Tests/LKAIAnthropicTests/LKAnthropicClientLiveTests.swift`
    - `Tests/LKAIOpenAITests/LKOpenAIClientTests.swift`、`Tests/LKAIOpenAITests/LKOpenAIClientErrorTests.swift`、`Tests/LKAIOpenAITests/LKOpenAIClientLiveTests.swift`
    - `Tests/LKAIOpenAITests/LKOpenAICodexClientTests.swift`、`Tests/LKAIOpenAITests/LKOpenAICodexClientErrorTests.swift`、`Tests/LKAIOpenAITests/LKOpenAICodexClientLiveTests.swift`
    - `Tests/LKAIGeminiTests/LKGeminiClientTests.swift`、`Tests/LKAIGeminiTests/LKGeminiClientErrorTests.swift`、`Tests/LKAIGeminiTests/LKGeminiClientLiveTests.swift`
    - `Tests/LKAIKitCLITests/LKAIChatInputTests.swift`、`Tests/LKAIKitCLITests/LKAICommandTests.swift`、`Tests/LKAIKitCLITests/LKAICommandProcessTests.swift`、`Tests/LKAIKitCLITests/LKAICommandTestSupport.swift`（`helpColumns` 的說明）
    - `docs/adding-a-provider.md`（第 3 章的規則、第 4 章的供應商對照表、第 5 章被改寫的封存 design 段落、第 7 章的待決事項）
    - `README.md`（library 的範例與說明、`lkai` 的選項表）
    - `AGENTS.md`（架構段 `lkai` 那一條：哪些 enum 在 `lkai` 窮舉，`LKAIEffort` 增減 case 時編譯失敗的位置）
  - Removed: none
- 不受影響：`Package.swift`、`Sources/LKAIKit/Exports.swift`（`LKAIEffort` 在 `LKAICore`，已經由 `@_exported import` 重新匯出）、`.github/workflows/`、`.github/scripts/release/`、`action.yml`。
- 費用：規劃時的實際請求見 design 的 Context；完成前的實際 API 測試每家多送一個請求。
