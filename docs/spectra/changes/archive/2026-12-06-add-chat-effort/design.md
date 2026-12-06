## Context

`LKAIChatRequest` 只有模型、訊息、系統指示與輸出上限。四家 client 依各自 spec 刻意不送 effort：anthropic-provider 與 gemini-provider 的請求需求沒有列出 effort 欄位，openai-provider 寫明 SHALL NOT 送 `reasoning`，gemini-provider 寫明 SHALL NOT 送思考設定。來源是 `add-chat-abstraction-anthropic` 的 Non-Goal「思考深度與推理設定（Anthropic `output_config.effort`、OpenAI `reasoning.effort`、Gemini thinking 設定）。本 change 不提供設定，一律採用 API 預設值」，之後 `02-add-openai-provider`、`04-add-gemini-provider`、`add-codex-provider` 的 Non-Goals 都沿用它。這幾條都只是限制當時那個 change 的範圍，沒有寫理由否決，所以這次可以加上。`docs/adding-a-provider.md` 第 3 章把它寫成規則「不提供思考深度、推理設定與取樣參數」，這個 change 要一併修改那一條。

這個 change 修改 `LKAICore` 的共用公開型別。依 API 演進規則，這類修改要另開 change 修改 chat-client spec，這個 change 就是那個 change：它同時修改 chat-client、四家供應商與 cli-chat 的 spec。

查證（2026-12-05）：

| 項目 | Anthropic | OpenAI | Gemini `v1` | Codex |
| --- | --- | --- | --- | --- |
| 欄位 | `output_config.effort` | `reasoning.effort` | `generation_config.thinking_level` | `reasoning.effort` |
| 可用的值 | `low`、`medium`、`high`、`xhigh`、`max`（實測錯誤訊息列出的值） | 文件列出 `none`、`minimal`、`low`、`medium`、`high`、`xhigh`、`max`；`gpt-6-luna` 是 `minimal` 以外的六個（實測錯誤訊息列出的值，六個都實測接受） | `minimal`、`low`、`medium`、`high`、`xhigh`（實測錯誤訊息列出的值；文件只列前四個） | `gpt-6-luna`：`none`、`low`、`medium`、`high`、`xhigh`、`max`（實測錯誤訊息列出的值，六個都實測接受） |
| 預設值 | 多數模型 `high`，Claude Opus 5.5 與 Claude Haiku 5.5 是 `medium`（Claude API 參考資料） | `medium`（文件；`gpt-6-luna` 實測相同：不送 effort 時，回應的 `response.reasoning.effort` 是 `medium`） | 依模型，`gemini-3.5-flash-lite` 是 `minimal`（文件） | `gpt-6-luna` 是 `medium`（實測：不送 effort 時，回應的 `response.reasoning.effort` 是 `medium`） |
| 接受的實測 | `claude-haiku-5-5` 送 `low`：200，`end_turn`，15 個輸入、4 個輸出 token | `gpt-6-luna` 送 `none`、`low`、`medium`、`high`、`xhigh`、`max`：都是 200，`completed`，回應的 `response.reasoning.effort` 回傳送出的值 | `gemini-3.5-flash-lite` 送 `low`：200，`completed`，共 7 個 token | `gpt-6-luna` 送 `none`、`low`、`medium`、`high`、`xhigh`、`max`：都是 200，回應的 `response.reasoning.effort` 回傳送出的值 |
| 拒絕的實測 | `none`、`minimal`：400 `{"type":"error","error":{"type":"invalid_request_error","message":"output_config.effort: Input should be 'low', 'medium', 'high', 'xhigh' or 'max'"}}` | `minimal`：400，本文和 Codex 一欄的相同 | `none`：400 `{"error":{"message":"The value 'none' is not supported for 'generation_config.thinking_level'. Supported values: 'minimal', 'low', 'medium', 'high', 'xhigh'.","code":"invalid_request"}}`；`xhigh`：400 `{"error":{"message":"Thinking level THINKING_LEVEL_XHIGH is not supported for this model. Please retry with other thinking level.","code":"invalid_request"}}` | `minimal`：400 `{"error":{"code":"unsupported_value","message":"Unsupported value: 'minimal' is not supported with the 'gpt-6-luna' model. Supported values are: 'none', 'low', 'medium', 'high', 'xhigh', and 'max'.","param":"reasoning.effort","type":"invalid_request_error"}}` |

- 來源：Anthropic 依 Claude Code 內建的 Claude API 參考資料（快取日期 2026-11-03）：effort 是 GA，不需要 beta header，放在 `output_config` 裡、不是頂層；不送 `thinking` 時，Claude Opus 5.5 以 adaptive thinking 執行，Claude Opus 4.8／4.7 不思考；Claude Sonnet 4.5、Claude Haiku 4.5 送 effort 會出錯，Claude Opus 4.6 沒有 `xhigh`。OpenAI 依 Context7 收錄的 API reference（`developers.openai.com/api/reference/resources/responses/methods/create`）：「Not all reasoning models support every value」。Gemini 依 Context7 收錄的 thinking 頁與 Gemini 3.5 的變更說明：不建議在 Gemini 3.x 使用 `thinking_budget`，它和 `thinking_level` 同時送出時回 400。
- 實際請求：以 Keychain 的金鑰與 `~/.codex/auth.json` 的 access token 分三輪送出 25 次。第一輪 11 次，每家 2 到 3 次，查證腳本是 scratchpad 的 `effort-probe.sh`，其中 OpenAI 的 3 次因金鑰過期回 401 `expired_secret_key`；第二輪補測 Codex 6 次，剩下的五個等級各一次，加一次不送 effort 看預設值，查證腳本是 scratchpad 的 `codex-effort-probe.sh`；第三輪在 owner 更新 `lkai-openai-api-key` 之後實測 OpenAI 8 次，七個等級各一次，加一次不送 effort，`max_output_tokens` 256，查證腳本是 scratchpad 的 `openai-effort-probe.sh`。費用：Anthropic 1 次成功（15 個輸入、4 個輸出 token），Gemini 1 次成功（7 個 token），OpenAI 7 次成功（共 70 個輸入、97 個輸出 token，輸出含推理），Codex 8 次（7 次成功）用方案額度，其餘被拒絕的請求不產生 token。
- OpenAI 與 Codex 的結果相同：同一個模型 `gpt-6-luna` 接受 `none`、`low`、`medium`、`high`、`xhigh`、`max`，拒絕 `minimal`，預設 `medium`，拒絕時的本文也相同。OpenAI 的文件列出 `minimal`，`gpt-6-luna` 卻不接受，符合文件「Not all reasoning models support every value」的說法，也是決策「不支援的等級照原樣送出，由服務拒絕」的又一個例子。
- 四家的值名稱沒有衝突：同一個名稱在每一家都指同一個等級，四家合起來就是 OpenAI 的七個值。
- Swift 的兩項實測（scratchpad 的最小 package，Swift 6.4.2）：
  - `@nonexhaustive public enum` 有 `none` 這個 case 時，`effort: .none` 傳給 `LKAIEffort?` 參數只有警告「assuming you mean 'Optional<LKAIEffort>.none'」，值是 nil，`== .none` 的比較也是比 nil。
  - `LKAICore` 的 `String` raw value enum 在另一個 target（同一個 package）宣告遵循 swift-argument-parser 的 `ExpressibleByArgument`，自己的 target 沒有任何警告。`--effort bogus` 以退出碼 64 結束，錯誤訊息列出七個值；說明中顯示 `(values: none, minimal, low, medium, high, xhigh, max)`。

## Goals / Non-Goals

**Goals:**

- App 在每次請求以 `LKAIChatRequest.effort` 指定 effort，四家 client 送到各自的欄位；沒有指定時，請求內容和現在完全相同。
- `lkai` 以 `--effort` 指定 effort，讓 Codex 也用得到。
- 服務拒絕 App 選的等級時，App 收到的 `.invalidRequest` 帶著服務的原文訊息，看得出原因。

**Non-Goals:**

- 不提供 Anthropic 的 `thinking` 設定（`adaptive`、`display`、`between_tools`）、OpenAI 的 `reasoning.summary`、`reasoning.context`、`reasoning.mode`、Gemini 的 `thinking_budget`，也不提供逐則訊息的 effort（Anthropic 的 beta 功能）。
- 不提供 `temperature`、`top_p`、`top_k` 等取樣參數，維持 `docs/adding-a-provider.md` 第 3 章的規則。
- client 不維護各家接受的等級清單，送出前不拒絕任何等級，也不把等級換成相近的值。
- 不把服務實際使用的 effort（例如 Codex 回應的 `response.reasoning.effort`）放進結果。
- 不改發版流程：`release.sh` 呼叫 `lkai` 時不帶 `--effort`，`release.yml` 與 release-automation spec 不改。
- 不改 `LKAIKitInfo.version`：`0.2.0` 已有 tag，合併後由發版流程依 AI 判斷的升級等級升版。

## Decisions

### effort 是 LKAIChatRequest 的選填欄位，型別是 LKAICore 的 @nonexhaustive enum LKAIEffort

- `LKAIChatRequest` 新增 `public let effort: LKAIEffort?`，`init` 在 `maxOutputTokens` 之後加上 `effort: LKAIEffort? = nil`。新參數有預設值，符合「公開 struct 新增欄位時 init 的新參數給預設值」（`add-chat-abstraction-anthropic`「公開 enum 標為 @nonexhaustive，公開 struct 新增欄位時 init 參數給預設值」）。
- 放在請求、不放在 client 的設定：支援哪些等級依模型而定，而模型是每次請求指定的；同一個 client 也可能依用途用不同的 effort。
- `LKAIEffort` 新增在 `Sources/LKAICore/Chat/LKAIEffort.swift`，標 `@nonexhaustive`：供應商一直在增加等級（`xhigh` 是 Claude Opus 4.7 加的，OpenAI 後來加了 `max`），日後新增 case 不破壞 App 的 `switch`。`LKAIKit` 以 `@_exported import LKAICore` 重新匯出，`Exports.swift` 不改。
- `validate()` 不檢查 effort：七個等級在型別上都合法，能不能用要看供應商與模型，見決策「不支援的等級照原樣送出，由服務拒絕」。
- 替代方案：
  - **開放的 struct（`LKAIEffort(rawValue:)` 加上靜態常數）**：App 可以直接送 LKAIKit 還沒列出的新等級，但拼錯的字串要送出後才會被拒絕，新增等級時編譯器也不會提醒每家 client。使用者 2026-12-05 選擇 enum。
  - **每家 client 各自的設定（比照 `LKAnthropicRefusalFallback`）**：effort 是四家共通的概念，App 換供應商時要改寫法；而且 client 層級的設定無法依每次請求的模型調整。不採用。

### 等級是四家等級名稱的聯集，none 在 Swift 寫成 noReasoning

`LKAIEffort` 是 `String` raw value 的 enum，遵循 `CaseIterable`、`Sendable`（raw value enum 本身就是 `Hashable`），case 依等級由低到高排列：

| case | raw value |
| --- | --- |
| `noReasoning` | `none` |
| `minimal` | `minimal` |
| `low` | `low` |
| `medium` | `medium` |
| `high` | `high` |
| `xhigh` | `xhigh` |
| `max` | `max` |

- 七個等級是四家可用值的聯集（Context 的查證表），名稱沿用供應商共同的寫法；raw value 就是等級的名稱，`lkai --effort` 的值也是它。
- `none` 的 case 改名 `noReasoning`：欄位是 `LKAIEffort?`，App 寫 `effort: .none` 時 Swift 會解成 `Optional.none`，也就是不送 effort、改用 API 的預設值，只有一個容易被忽略的警告（Context 的實測）。App 想關掉推理卻得到預設的 `medium`，而且不會出錯，所以不用 `none` 當 case 名稱。raw value 維持 `none`，`lkai` 與送出的值不受影響。
- 替代方案：拿掉 `none` 這個等級：只有 OpenAI 與 Codex 接受，但使用者選的是七個等級，而且 OpenAI 的推理模型需要它才能關掉推理。不採用。

### 各家以窮舉的 switch 把等級對應成欄位值

每家的請求內容型別各自以 `switch effort` 列出每個 case，回傳要送出的字串，不寫 `default`、不直接用 `rawValue`。目前四家的對應都和 raw value 相同（`noReasoning` 送 `none`，其餘送同名的值）。

- 新增等級時，四家的 `switch` 都會編譯失敗（同一個 package 內，`@nonexhaustive` enum 仍被當成可窮舉，見 `add-cli-chat-command`「同一個 package 的 @nonexhaustive enum 一律窮舉」，`docs/adding-a-provider.md` 第 3 章有引用），每家都要決定送什麼，不會無聲地照名稱送出。
- 供應商的欄位值屬於該供應商的格式，寫在各家的請求內容型別與 spec；`LKAIEffort` 的 raw value 是 LKAIKit 自己的名稱，兩者剛好相同，日後可以各自改變。
- 對應放在各家請求內容的巢狀型別：`LKAnthropicMessagesRequestBody.OutputConfig`、`LKOpenAIResponsesRequestBody.Reasoning`、`LKGeminiInteractionsRequestBody.GenerationConfig`（新增 `thinkingLevel`）。

### 不支援的等級照原樣送出，由服務拒絕

client 不維護「這家接受哪些等級」的清單：App 選的等級一律照原樣送出。服務不接受時回 HTTP 400，經各家既有的錯誤對應成為帶服務訊息的 `.invalidRequest`：Anthropic 的 `invalid_request_error` 帶 `error.message`；Gemini 的 400 `invalid_request` 帶 `message`；OpenAI 與 Codex 的 OpenAI 格式 400 帶 `error.message`。OpenAI 與 Codex 都已以 `minimal` 實測（Context 的拒絕實測），回同一個本文：`code` 是 `unsupported_value`，不是政策或額度代碼，openai-provider「Error mapping」把它轉成帶 `error.message` 的 `.invalidRequest`；Codex 經 codex-provider「Codex error mapping」交給同一套規則，本文和它範例表中 `max_output_tokens` 那一列同一種格式。兩家的錯誤對應都不必修改。

- 和現行做法一致：OpenAI 的輸出上限低於 16 時也照原樣送出，交給服務拒絕（openai-provider「Responses API request」）。
- 支援的等級不只依供應商，也依模型（`gemini-3.5-flash-lite` 不支援 `xhigh`，Claude Opus 4.6 沒有 `xhigh`，`gpt-6-luna` 不支援 `minimal`），client 的清單只能擋下其中一部分，模型層級的限制仍要交給服務。
- 文件會落後實際的 API：Gemini 的文件只列四個值，`v1` 的錯誤訊息卻把 `xhigh` 列為可用的值（沒有實測成功的模型：唯一一次送 `xhigh` 的 `gemini-3.5-flash-lite` 被拒絕）。依文件建的清單可能擋下合法的值。
- 服務的訊息多半寫出可用的值（Context 的拒絕實測），App 看得出原因；Gemini 拒絕 `xhigh` 時只說這個模型不支援，沒有列出可用的值。
- 代價：不支援的等級要多一次網路往返才會失敗；被拒絕的請求不產生 token。
- 替代方案：送出前在 client 拒絕這家不認得的等級（`makeURLRequest(for:)` 本來就能丟出 `LKAIError`）：理由同上，不採用。

### Anthropic 只送 output_config.effort，不送 thinking 設定

`LKAnthropicMessagesRequestBody` 新增 `outputConfig`，編碼成 `"output_config": {"effort": <等級>}`；`effort` 為 nil 時沒有 `output_config` 這個鍵。不送 `thinking`，也不加 `anthropic-beta` 標頭：effort 是 GA 功能。

- effort 控制的是思考深度與整體的 token 用量，不必另外開啟 thinking；要不要思考由模型的預設決定（Claude Opus 5.5 不送 `thinking` 時以 adaptive 執行）。`thinking` 的設定依模型差異很大（Claude Opus 5.5 不能關閉，Claude Sonnet 5.5 要用 `between_tools`），不在這個 change 的範圍。
- `output_config` 與拒答備援的 `fallbacks` 是不同的欄位，可以同時出現，編碼上互不影響；兩者同時使用沒有實測：服務切到備援模型時，若該模型不支援請求的等級會怎樣，沒有測過（`docs/adding-a-provider.md` 第 4 章「effort」一列）。

### Responses API 的請求內容加上 reasoning.effort

**Supersedes**: 02-add-openai-provider / 送出 Responses API 的請求內容

`LKOpenAIResponsesRequestBody` 是明寫 `CodingKeys` 的 `Encodable`：

- `model`、`max_output_tokens`、`stream: true`、`store`。
- `instructions`：只在請求有系統指示時才送。
- `input`：每則訊息一個 `{"role", "content"}`，角色對應 `user`、`assistant`，`content` 是純文字，依原順序。
- `reasoning`：只在請求有 effort 時才送，內容只有 `{"effort": <等級>}`。
- 不送 `temperature`、`top_p`，也不送 `reasoning` 的 `summary`、`context`、`mode`。

理由：原決策依當時的 Non-Goal 不送 `reasoning`；這次使用者要求提供 effort。`reasoning` 物件中只放 `effort`，其餘欄位維持 API 的預設值。

對 codex-provider 的影響（`docs/adding-a-provider.md` 第 3 章「沿用那一家的實作」的反向義務）：`LKOpenAICodexClient` 呼叫同一個 `encodedData(for:shouldStoreResponses:)`，所以有 effort 時同樣送 `reasoning.effort`。這是要的行為：2026-12-05 實測 Codex 端點的 `gpt-6-luna` 接受 `minimal` 以外的六個等級，拒絕 `minimal` 時回 OpenAI 格式的 400，現有的錯誤對應已把它轉成帶服務原文訊息的 `.invalidRequest`（Context 的查證表），請求內容與錯誤對應都不需要分歧的出口。`add-codex-provider` 的 Non-Goal「`reasoning` 等 Codex CLI 會送的欄位：不送」限制的是那個 change 的範圍，這次只送 `effort`，其餘 Codex CLI 會送的欄位（`include`、`prompt_cache_key`、`reasoning.summary`）仍然不送。完成前以 `LKOpenAICodexClientLiveTests` 確認。

### Gemini 的 effort 放在 generation_config.thinking_level

**Supersedes**: 04-add-gemini-provider / 以 Interactions API v1 實作，串流與非串流都送 stream: true

- 使用者已選定 Interactions API 的 `v1`（`docs/adding-a-provider.md` 第 7 章「Gemini 用 generateContent 還是 Interactions API；`candidatesTokenCount` 是否不含思考」那一列），請求與串流都已實測。非串流呼叫由 `LKAIChatClientProtocol` 的預設實作彙整串流，只有一條請求路徑，請求一律送 `stream: true`。
- 請求內容：
  - `input` 是步驟陣列：使用者的訊息是 `user_input`，助理的訊息是 `model_output`，`content` 是 `[{"type":"text","text":…}]`。
  - `system_instruction` 是純文字，只在有系統指示時送。
  - `generation_config` 放 `max_output_tokens`（照原樣送出），請求有 effort 時再放 `thinking_level`。
- 不送 `temperature`、`top_p`、`top_k`，也不送 `thinking_budget`：Gemini 3.x 的文件不再建議使用 `thinking_budget`，它和 `thinking_level` 同時送出時回 400。
- 理由：原決策寫「`generation_config` 只放 `max_output_tokens`」，這次加上 `thinking_level`；其餘照舊，在這裡重寫一次，讓這條決策完整。

### lkai 以 --effort 選項設定 effort，值由 swift-argument-parser 檢查

- `LKAICommand` 新增 `@Option var effort: LKAIEffort?`，說明文字是新的 `LKAICLIText.helpEffort`（en 與 zh-Hant），在 `LKAICommand.swift` 宣告 `extension LKAIEffort: ExpressibleByArgument {}`。`String` raw value 加上 `CaseIterable` 時，預設實作就提供轉換與說明中的 `(values: …)`，和 `LKAIChatProvider` 的做法相同；`LKAICommand.swift` 仍是唯一依賴 ArgumentParser 的檔案。
- 同一個 package 的另一個模組宣告這個遵循不會產生 retroactive 的警告（Context 的實測），不寫 `@retroactive`。
- 不認得的值由 swift-argument-parser 拒絕，退出碼 64，和不認得的 `--provider` 相同（cli-chat「Input validation failures」：「Values that swift-argument-parser itself rejects … SHALL also exit with status 64」）。所以它不是 `LKAIChatInput` 依序檢查的規則，「validation rules in order」那張表不加列，`LKAIChatInputError` 不加 case。
- `LKAIChatInput.init` 新增參數 `effort: LKAIEffort?`（排在 `maxOutputTokens` 之後、`timeout` 之前，沒有預設值），原樣放進請求。`--effort` 沒給時是 nil，請求的 effort 是 nil。
- `--effort` 單獨給時仍印出說明：判斷是不是要對話只看 `--provider`、`--model`、`--prompt`、`--prompt-file`（cli-chat「Help when no chat option is given」），不必修改。
- `release.sh` 的 `ask_lkai` 不帶 `--effort`：發版用模型的預設值，和現在相同。`docs/releasing.md` 5.2 依賴的選項與退出碼沒有改變。

### 實際 API 測試每家多一個帶 effort 的請求

四個實際 API 測試的 suite 各加一個測試函式，以既有的模型與 `effort: .low` 送出非串流請求，檢查以完成結束、文字不為空：`LKAnthropicClientLiveTests`（`claude-opus-5-5`）、`LKOpenAIClientLiveTests`（`gpt-6-luna`）、`LKGeminiClientLiveTests`（`gemini-3.5-flash-lite`）、`LKOpenAICodexClientLiveTests`（`gpt-6-luna`）。

- `low` 是四個模型都接受的等級：Anthropic 的錯誤訊息列出 `low` 到 `max`（實測用 `claude-haiku-5-5`，`low` 實測接受）；`gemini-3.5-flash-lite` 的錯誤訊息列出 `minimal` 到 `xhigh`，實測接受 `low`、拒絕 `xhigh`；`gpt-6-luna` 在 OpenAI 與 Codex 都實測接受 `minimal` 以外的六個等級，`low` 在其中。Anthropic 與 Gemini 實測接受的只有 `low`。
- 只測非串流：請求內容和串流相同（兩者都送 `stream: true`），多一個串流測試只是多一次費用。
- 執行方式依 `docs/adding-a-provider.md` 第 3 章「測試」那一節，主對話以 Keychain 的金鑰與 `auth.json` 的 access token 執行。

### Gemini 的等級對應留在 GenerationConfig.init，不抽成巢狀型別

Anthropic 與 OpenAI 的欄位值是物件（`output_config`、`reasoning`），對應寫在收 `LKAIEffort` 的巢狀型別 `init(_:)`，外層以 `request.effort.map { … }` 處理沒有等級的情形。Gemini 的 `thinking_level` 是既有 `generation_config` 裡的一個字串，對應寫在 `GenerationConfig.init(maxOutputTokens:effort:)`，直接對 `LKAIEffort?` 做 `switch`：`case nil` 加上七個 `case .<等級>?`。

- 對 Optional 的 `switch` 同樣要列出每個 case，`LKAIEffort` 新增 case 時一樣編譯失敗；以 tasks 7.6 的反向檢查實際確認。
- 替代方案：抽出收非 Optional `LKAIEffort` 的巢狀 helper，外層改用 `effort.map`，讓三家同形（第一輪審查 fable 的建議）。不採用：多出的型別或函式只為了形式一致，送出的 JSON 與編譯期提醒都沒有差別。
- 三家的對應都附上同一段說明：不用 `rawValue`、不寫 `default`，新增 case 時這裡會編譯失敗。三家目前送出的值都等於 raw value，改成 `rawValue` 時測試仍會通過，這個不變量只靠說明與手冊保護。

## Implementation Contract

**行為**

- App 建立 `LKAIChatRequest` 時沒給 `effort`：四家送出的請求內容和這個 change 之前完全相同，既有的請求測試不改斷言、全部通過。
- App 給了 `effort`：

  | client | 送出的 JSON |
  | --- | --- |
  | `LKAnthropicClient` | 頂層 `"output_config": {"effort": <值>}` |
  | `LKOpenAIClient` | 頂層 `"reasoning": {"effort": <值>}` |
  | `LKOpenAICodexClient` | 頂層 `"reasoning": {"effort": <值>}` |
  | `LKGeminiClient` | `"generation_config": {"max_output_tokens": <上限>, "thinking_level": <值>}` |

  `<值>` 依 `LKAIEffort` 的 case：`noReasoning` 是 `"none"`，其餘是和 case 同名的字串。四家都不額外送 `thinking`、`thinking_budget`、`reasoning.summary` 或任何 beta 標頭。
- 服務拒絕某個等級時，App 收到 `.invalidRequest(message:)`，訊息是服務的原文；例如 Anthropic 收到 `none` 時，訊息是 `output_config.effort: Input should be 'low', 'medium', 'high', 'xhigh' or 'max'`。
- `lkai --effort <level>`：`<level>` 是 `none`、`minimal`、`low`、`medium`、`high`、`xhigh`、`max` 之一，請求的 effort 是對應的 case；沒給時是 nil。其他值以退出碼 64 結束，stderr 第一行以 `Error: ` 開頭並含那個值，stdout 沒有輸出，不送出請求。`lkai --help` 列出 `--effort <effort>` 與 `(values: none, minimal, low, medium, high, xhigh, max)`。

**介面**

- `LKAICore`：`@nonexhaustive public enum LKAIEffort: String, CaseIterable, Sendable`，七個 case 與 raw value 見決策「等級是四家等級名稱的聯集，none 在 Swift 寫成 noReasoning」。
- `LKAICore`：`LKAIChatRequest` 的 `public let effort: LKAIEffort?` 與 `public init(model:messages:systemPrompt:maxOutputTokens:effort:)`，`effort` 預設 nil。`Equatable` 一併比較 `effort`。
- 供應商的請求內容型別（皆為 internal）：`LKAnthropicMessagesRequestBody` 加 `outputConfig: OutputConfig?`；`LKOpenAIResponsesRequestBody` 加 `reasoning: Reasoning?`；`LKGeminiInteractionsRequestBody.GenerationConfig` 加 `thinkingLevel: String?`。nil 一律不出現在 JSON（synthesized `Encodable` 對 Optional 用 `encodeIfPresent`，和現有的 `system`、`instructions` 相同）。
- `LKAIKitCLI`：`LKAICommand.effort: LKAIEffort?`；`LKAIChatInput.init(provider:model:prompt:promptFile:apiKey:maxOutputTokens:effort:timeout:environment:)`；`LKAICLIText.helpEffort`，String Catalog 兩種語言都有值、不含 `LKAI_`。

**驗收**

- `swift test --filter LKAIEffortTests`：`allCases` 依序是七個 case，raw value 依序是 `none`、`minimal`、`low`、`medium`、`high`、`xhigh`、`max`。
- `swift test --filter LKAIChatRequestTests`：`effort` 預設 nil；帶任何等級的合法請求都通過 `validate()`。
- `LKAnthropicClientTests`、`LKOpenAIClientTests`、`LKGeminiClientTests`：七個等級各一列，送出的 JSON 帶預期的欄位與值；`effort` 為 nil 時沒有該欄位。
- `LKOpenAICodexClientTests`：依 codex-provider spec 的四列（`noReasoning`、`low`、`max` 與沒有等級），送出的 JSON 帶預期的 `reasoning`，沒有等級時沒有該欄位，並確認 `store` 是 JSON 布林 `false`。
- `LKAnthropicClientErrorTests`、`LKOpenAIClientErrorTests`、`LKGeminiClientErrorTests`、`LKOpenAICodexClientErrorTests`：以 Context 實測的 400 內容回應時，丟出帶該訊息的 `.invalidRequest`。
- `LKAICommandTests`：`--effort high` 交給 `makeClient` 的請求 effort 是 `.high`，沒給時是 nil；七個值各一列。`LKAICommandProcessTests`：`--effort bogus` 以退出碼 64 結束，stderr 第一行含 `bogus`；`--help` 的輸出含 `--effort`。
- 清掉所有憑證變數的完整 `swift test` 通過，0 個警告；`spectra validate add-chat-effort` 通過。
- 四個實際 API 測試的新函式以 Keychain 的金鑰與 `auth.json` 的 access token 執行通過。

**範圍**

- 範圍內：`LKAICore` 的 `LKAIEffort` 與 `LKAIChatRequest`、三個請求內容型別、`LKAnthropicClient` 的說明、`lkai` 的 `--effort`、對應的測試、`docs/adding-a-provider.md` 第 3 章的規則、第 4 章的對照表、第 5 章被改寫的封存 design 段落與第 7 章的待決事項、`README.md` 的範例、說明與選項表、`AGENTS.md` 架構段「`lkai`」那一條。
- 範圍外：Goals / Non-Goals 列出的項目；`LKAIChatResponse`、`LKAIUsage` 與串流事件的對應都不改；`Package.swift`、`Exports.swift`、workflow、發版 script 與 `action.yml` 都不改。

## Risks / Trade-offs

- [App 選了不支援的等級，要多一次網路往返才知道] → 服務的訊息多半列出可用的值（Gemini 拒絕 `xhigh` 時沒有列出）；`LKAIEffort` 的說明寫明支援依供應商與模型而定、跨供應商可用的等級，並指向 `docs/adding-a-provider.md` 第 4 章「effort」一列的各家可用值。
- [同一個請求換供應商或模型時可能變成無效請求] → 2026-12-05 查證時，四家都列為可用、也沒有實測被拒絕的只有 `low`、`medium`、`high`，其中四家都實測接受的只有 `low`；其他等級都有供應商或模型不接受：`none` 被 Anthropic 與 Gemini 拒絕，`minimal` 被 Anthropic 與 `gpt-6-luna`（OpenAI 與 Codex）拒絕，`xhigh` 被 `gemini-3.5-flash-lite` 拒絕，Gemini 的錯誤訊息列出的值不含 `max`。`LKAIEffort` 的說明與 README 寫出這個跨供應商的子集，App 要在換供應商時保留等級，就選這三個之一。這個子集是從 `docs/adding-a-provider.md` 第 4 章「effort」一列導出的摘要，新增供應商或重新查證時要重新導出，同步的地方記在手冊第 3 章。服務拒絕時 App 只收到一般的 `.invalidRequest`，程式分不出是 effort 被拒絕，見 Open Questions。
- [Swift 的 case 名稱 `noReasoning` 和送出的 `none` 不同，讀程式的人要多對照一次] → `LKAIEffort` 與 case 的說明寫出 raw value 與改名的原因。
- [較高的 effort 會用掉更多輸出 token，可能先撞到 `maxOutputTokens`] → 照現有的規則回報 `.maxOutputTokens`；`LKAIChatRequest.effort` 的說明提醒思考與推理的 token 算在輸出上限內。
- [供應商日後改名或移除某個等級] → 各家的 `switch` 是那一家欄位值的唯一來源，只改那一家的對應與 spec，不動 `LKAIEffort`。

## Open Questions

- 服務拒絕 effort 時，App 無法以程式判斷：拒絕時 App 收到的是一般的 `.invalidRequest(message:)`，和其他無效請求是同一個 case，只能讀訊息文字。現在不加專屬的 `LKAIError` case：只有 OpenAI 與 Codex 的錯誤本文有 `param: reasoning.effort`，Anthropic 與 Gemini 只有訊息文字，判斷要比對文字，服務改字就會失效。觸發條件：App 需要在被拒絕時自動降級，或向使用者提示可用的等級。兩個觸發條件導向不同的解法：自動降級要的是可辨識的錯誤；提示可用的等級要的是清單，會重開決策「不支援的等級照原樣送出，由服務拒絕」中 client 不維護清單的部分。遷移也有代價：依 API 演進規則，`.invalidRequest(message:)` 不能加 associated value，只能新增 case，同一種失敗改報新的 case，對已經比對 `.invalidRequest` 的 App 是行為變更。記在 `docs/adding-a-provider.md` 第 7 章。
- effort 以外的思考設定之後放在哪裡：不送 `thinking` 時，Claude Opus 4.8／4.7 不思考（Context，依 Claude API 參考資料），effort 在這些模型上只影響 token 用量。要讓它們思考需要 `thinking` 設定，而兩個位置都有代價：放 client（比照 `LKAnthropicRefusalFallback`）會撞上「依模型而定」，也就是 effort 放在請求、不放 client 的理由；放 `LKAIChatRequest` 是為單一供應商的格式修改共用公開型別（API 演進規則）。觸發條件：App 要讓這類模型思考。記在 `docs/adding-a-provider.md` 第 7 章。
- 服務不拒絕不支援的等級，或等級名稱由模型自訂：決策「不支援的等級照原樣送出，由服務拒絕」假設服務會以 400 拒絕。2026-12-05 以 Context7 查 Ollama 官方文件（`docs/capabilities/thinking.mdx`、`docs/api/anthropic-compatibility.mdx`、`docs/api/openai-compatibility.mdx`，只有文件、沒有實測）：`think` 可以是 boolean 或字串，字串值由模型自訂、以 `/api/show` 查詢；模型以 metadata 解析等級時，不支援的名稱改用模型的預設值，不拒絕；沒有 metadata 的模型，Anthropic 相容端點把 `xhigh` 對應成 `high`，OpenAI 相容端點把 `minimal` 對應成 `low`、`xhigh` 對應成 `max`。這類供應商照原樣送出時，App 設的等級會被無聲忽略，收不到 `.invalidRequest`；要在 client 擋下又違反 chat-client 的「A chat client SHALL NOT reject a request because of its effort level」；模型自訂的名稱也放不進固定 case 的 enum。沒有 effort 欄位的新供應商屬於同一類：它送不出 App 選的等級，App 的等級同樣被無聲忽略。觸發條件：新增供應商，或重新查證既有供應商在 `docs/adding-a-provider.md` 第 4 章「effort」一列的值時，發現服務不拒絕不支援的等級、等級名稱由模型自訂，或新供應商沒有 effort 欄位；到時一起決定 chat-client 的 SHALL NOT 要不要加條件、對應不到的等級怎麼處理、`LKAIEffort` 是否還夠用，以及跨供應商的子集怎麼導出（這家算不算進「各家」）、`LKAIEffort.swift` 型別說明與 `README.md` 中子集的那一句怎麼寫。記在 `docs/adding-a-provider.md` 第 7 章。
