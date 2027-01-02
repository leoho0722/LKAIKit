# LKAIKit

LKAIKit 是 Leo Ho 個人專案使用的 AI 服務套件，以一組和供應商無關的 Swift 對話介面整合 Anthropic Claude、OpenAI GPT 與 Google Gemini。App 只要依賴 `LKAICore` 的介面撰寫呼叫端，換供應商時只改建立 client 的那一行。

- **`LKAIKit` library**：給 iOS／macOS App 整合，`import LKAIKit` 一個模組就能使用 Anthropic、OpenAI、Gemini 三家。
- **`lkai` 命令列工具**：給 CI/CD 使用，送出一次對話請求，把回答印到 stdout，並以退出碼回報結果。
- **Setup lkai GitHub Action**：在 macOS runner 上建置 `lkai` 並加進 `PATH`。
- **Kotlin 版（`kotlin/`）**：給 Android 與 Kotlin Multiplatform 專案使用的 Kotlin 函式庫，Maven Central 的座標是 `io.github.leoho0722:lkaikit`，提供 Android、JVM、`iosArm64` 與 `iosSimulatorArm64`。同樣支援 Anthropic、OpenAI 與 Gemini 三家，版號與發佈和 Swift 版分開；需求、用法與和 Swift 版的差異見 [`kotlin/README.md`](kotlin/README.md)。

## 需求

- iOS 26.0+、macOS 26.0+
- Swift 6.2 以上的工具鏈（Swift 6 語言模式）
- 只支援 Apple 平台：網路層使用 Linux 沒有的 `URLSession.bytes(for:)`

## 支援的供應商

| 供應商 | Client | 使用的 API | `lkai --provider` | 金鑰的環境變數（`lkai` 與實際 API 測試） |
| --- | --- | --- | --- | --- |
| Anthropic | `LKAnthropicClient` | Messages API | `anthropic` | `LKAI_ANTHROPIC_API_KEY` |
| OpenAI | `LKOpenAIClient` | Responses API | `openai` | `LKAI_OPENAI_API_KEY` |
| Google Gemini | `LKGeminiClient` | Interactions API | `google` | `LKAI_GEMINI_API_KEY` |

三家都以 SSE 串流接收回答；端點都是固定的、不讓呼叫端指定。思考與推理的等級可以用 `LKAIChatRequest` 的 `effort` 指定，沒指定時使用模型的預設值；取樣參數一律使用 API 的預設值。

## 安裝

在 `Package.swift` 加入依賴：

```swift
dependencies: [
    .package(url: "https://github.com/leoho0722/LKAIKit.git", .upToNextMinor(from: "0.3.4")),
],
targets: [
    .target(name: "MyApp", dependencies: [
        .product(name: "LKAIKit", package: "LKAIKit"),
    ]),
]
```

也可以在 Xcode 的 File → Add Package Dependencies… 輸入同一個網址。

範例的版號換成[最新的 Release](https://github.com/leoho0722/LKAIKit/releases/latest)，沒有 `v` 前綴。0.x 期間，破壞公開介面的變更升 MINOR，其他變更升 PATCH，所以用 `.upToNextMinor(from:)` 只會自動拿到不破壞的更新。

## 使用方式

```swift
import Foundation
import LKAIKit

// 依設定建立具體的 client，存成 any LKAIChatClientProtocol 使用；換供應商時只改這一行
let client: any LKAIChatClientProtocol = LKAnthropicClient(
    apiKey: apiKey,
    urlSession: .shared
)

let request = LKAIChatRequest(
    model: "claude-opus-5-5",
    messages: [LKAIMessage(role: .user, text: "用一句話介紹 Swift Concurrency")],
    systemPrompt: "請以正體中文回答",
    maxOutputTokens: 1024,
    effort: .high
)

// 等整段回答完成
do {
    let response = try await client.invoke(request)
    print(response.text)
    print(response.completion.finishReason, response.completion.usage as Any)
} catch {
    // invoke 以 typed throws 丟出 LKAIError
    print(error)
}

// 邊收邊顯示
do {
    for try await event in client.stream(request) {
        switch event {
        case .textDelta(let text):
            print(text, terminator: "")

        case .finished(let completion):
            print("\n結束原因：\(completion.finishReason)")

        @unknown default:
            break
        }
    }
} catch {
    print(error)
}
```

- `LKAIError`、`LKAIEffort`、`LKAIFinishReason` 與 `LKAIChatStreamEvent` 是 `@nonexhaustive` enum，之後可能新增 case，`switch` 要寫 `@unknown default`。
- `effort` 是選填的思考與推理等級，七個值是 `.noReasoning`（raw value 是 `none`）、`.minimal`、`.low`、`.medium`、`.high`、`.xhigh`、`.max`。沒給時使用模型的預設值；思考與推理的 token 算在 `maxOutputTokens` 內；支援的等級依供應商與模型而定，不支援時收到帶服務原文的 `LKAIError.invalidRequest`。依 2026-12-05 的查證，各家都列為可用、也沒有實測被拒絕的只有 `.low`、`.medium`、`.high`，其中各家都實測接受的只有 `.low`；要在換供應商時保留等級，就選這三個之一。
- 釋放串流才會取消底層請求；只用 `break` 離開迴圈而仍持有串流時，請求會繼續進行並計費。
- 逾時與連線設定由傳入的 `URLSession` 決定。
- 供應商專屬的設定在建立 client 時傳入，預設值都是關閉：
  - `LKAnthropicClient(apiKey:urlSession:refusalFallback:)`、`LKAnthropicClient(accessToken:urlSession:refusalFallback:)`：拒答時的備援設定。
  - `LKOpenAIClient(apiKey:urlSession:shouldStoreResponses:)`、`LKGeminiClient(apiKey:urlSession:shouldStoreResponses:)`：是否讓供應商保存回應。
- Anthropic 也可以用 access token（以 Workload Identity Federation 換到的短效 token）建立：`LKAnthropicClient(accessToken: accessToken, urlSession: .shared)`。
  - 放在 `Authorization: Bearer`，不是 `x-api-key`。憑證的種類由使用哪一個 init 決定，不從內容判斷，放錯時 client 不會提醒：access token 傳給 `apiKey` 的 init 時服務不接受；API 金鑰傳給 `accessToken` 的 init 時，依官方文件服務仍會接受，長效金鑰可能因此留在 App 裡沒有人發現。
  - client 不換新 token，也不檢查到期時間：過期前由 App 換新並重新建立 client。服務不接受 token（例如過期、被撤銷或打錯）時是 `LKAIError.invalidAPIKey`，換新後可能成功；`LKAIError.permissionDenied` 是沒有權限，換新也不會成功。
- API 金鑰與 access token 不會出現在 client 的 `description`、`debugDescription`、`dump(_:)` 與回報的錯誤裡；錯誤中服務寫的文字若含有完整的憑證，會換成 `[REDACTED]`。服務自己打碼或編碼過的片段認不出來，訊息也可能引用請求的內容，記錄或顯示前請先評估。
- 寫測試替身時，只要實作 `stream(_:)`（可以用 `LKAIChatStream(_:)` 包一個 `AsyncThrowingStream`），`invoke(_:)` 使用預設實作。

## `lkai` 命令列工具

```bash
swift build -c release --product lkai
LKAI="$(swift build -c release --product lkai --show-bin-path)/lkai"

export LKAI_ANTHROPIC_API_KEY=...   # 依 --provider 讀取對應的環境變數，也可以用 --apiKey
"$LKAI" --provider anthropic --model claude-opus-5-5 --prompt "Hello"
"$LKAI" --provider openai --model <模型> --prompt-file prompt.md --stream
"$LKAI" --version
```

`lkai` 執行時要讀建置資料夾裡、它旁邊的 resource bundle，請直接從建置資料夾執行，不要把執行檔單獨複製到別處。

| 選項 | 說明 |
| --- | --- |
| `--provider <provider>` | `anthropic`、`openai` 或 `google` |
| `-m`、`--model <model>` | 模型識別碼 |
| `-p`、`--prompt <prompt>` | 提示詞；以 `-` 開頭的文字請改用 `--prompt=<text>` 或 `--prompt-file` |
| `-f`、`--prompt-file <path>` | 從 `.txt` 或 `.md` 檔讀取提示詞（UTF-8）；和 `--prompt` 二選一 |
| `--apiKey <key>` | API 金鑰；沒給時讀所選供應商的環境變數。Anthropic 的 access token 只能用環境變數 `LKAI_ANTHROPIC_ACCESS_TOKEN`，和 `LKAI_ANTHROPIC_API_KEY` 同時有值時以退出碼 64 結束 |
| `--max-output-tokens <n>` | 回答最多使用的 token 數，預設 4096 |
| `--effort <effort>` | 思考與推理的等級，`none`、`minimal`、`low`、`medium`、`high`、`xhigh` 或 `max`；沒給時使用模型的預設值；支援的等級依供應商與模型而定，服務不接受時以退出碼 1 結束；思考與推理的 token 算在 `--max-output-tokens` 內，等級高時可能先用完上限而以退出碼 2 結束 |
| `--timeout <seconds>` | 多久沒有收到任何資料就放棄，預設 60 秒 |
| `--stream` | 邊收邊印出回答 |
| `--output-language <language>` | `lkai` 自己的訊息使用的語言：`en-US`（預設）或 `zh-TW`；不影響回答的語言 |
| `-v`、`--version` | 印出版本號 |

回答寫到 stdout，其他訊息寫到 stderr。退出碼：

| 退出碼 | 意義 |
| --- | --- |
| 0 | 成功 |
| 1 | 服務回報錯誤、逾時、回應無法解讀，或寫出回答失敗 |
| 2 | 回答不完整，例如達到輸出上限 |
| 64 | 命令列的輸入不合法 |

## GitHub Action：Setup lkai

在 macOS runner 上，從 action 自己的原始碼建置 `lkai`，加進後續 step 的 `PATH`：

```yaml
jobs:
  ask:
    runs-on: xcode-27   # 需要 macOS 26 以上、Swift 6.2 以上的 runner
    steps:
      - uses: leoho0722/LKAIKit@<ref>
        id: lkai
      - run: lkai --provider anthropic --model claude-opus-5-5 --prompt "Hello"
        env:
          LKAI_ANTHROPIC_API_KEY: ${{ secrets.LKAI_ANTHROPIC_API_KEY }}
```

- 不想在 GitHub 存長期金鑰時，以 [Workload Identity Federation](https://platform.claude.com/docs/en/manage-claude/wif-providers/github-actions) 換到 Anthropic 的短期 access token，改以 `LKAI_ANTHROPIC_ACCESS_TOKEN` 傳入。換發由呼叫端的 workflow 做，`lkai` 不換新也不檢查何時到期。
- 建置的是 `<ref>` 那個版本的程式碼，不是呼叫端 repo 的程式碼。
- 輸出：`path`（`lkai` 執行檔的絕對路徑）、`version`（`lkai -v` 印出的版號）。
- 不是 macOS runner 時，在建置之前就失敗。

## 開發

```bash
swift build                                       # 建置
swift test                                        # 單元測試
swift test --filter LKAIOpenAITests               # 只跑一個測試 target 或 suite
bash .github/scripts/release/tests/run-tests.sh   # 發版 script 的測試
```

- 實際呼叫 API 的測試只在設定對應的金鑰環境變數時執行，會產生費用；沒有設定時顯示為略過。CI 不提供任何金鑰。
- 開發流程採用 Spectra 的 Spec-Driven Development：系統的行為以 `docs/spectra/specs/` 的 spec 為準，每次變更都在 `docs/spectra/changes/` 提案，完成後封存到 `docs/spectra/changes/archive/`。
- 給 coding agent 的說明在 `AGENTS.md`，`CLAUDE.md` 匯入同一份內容。

## 發版

合併到 `main` 之後，release workflow 會自動判斷要不要發版：版號的唯一來源是 `LKAIKitInfo.version`，由 `lkai` 請 AI 判斷升級等級並撰寫 Release Notes，再由 script 算出新版號、建立 commit、tag 與 GitHub Release。只有改到 `Sources/`、`Package.swift`、`Package.resolved` 或 `action.yml` 的合併才會發版（見 `docs/releasing.md` 3.1）。主要供應商沒有回答（額度不足、被限速、服務異常等）時，請求可以改用 repository variables 設定的 fallback 供應商與模型重送一次；設定見 [`docs/releasing.md`](docs/releasing.md) 3.5。觸發、試跑、切換供應商與模型、失敗時怎麼接手，見 [`docs/releasing.md`](docs/releasing.md)。

Kotlin 版不經過這個流程：它的版號寫在 `kotlin/gradle.properties`，合併改到 Kotlin 函式庫的 PR 之後，由另一個 workflow（`.github/workflows/kotlin-release.yml`）自動發佈到 Maven Central，並建立 `kmp-<版號>` tag 與 GitHub Release，任何變更都不影響 Swift 版號；說明見 [`kotlin/README.md`](kotlin/README.md) 的「發佈」。

## 文件

- [`docs/adding-a-provider.md`](docs/adding-a-provider.md)：新增供應商時要讀的清單，包含必須遵守的規則與供應商對照表。
- [`docs/releasing.md`](docs/releasing.md)：發版操作手冊。
- [`docs/PRODUCT.md`](docs/PRODUCT.md)：產品原則，給誰用、取捨的順序與不收進套件的功能。
- [`docs/DESIGN.md`](docs/DESIGN.md)：公開 API 的設計原則。
- [`docs/SECURITY.md`](docs/SECURITY.md)：安全原則與威脅模型。
- [`kotlin/README.md`](kotlin/README.md)：Kotlin 版的取用方式、開發與發佈。
- [`docs/spectra/specs/`](docs/spectra/specs/)：各項功能的 spec。

## 授權

[MIT License](LICENSE)
