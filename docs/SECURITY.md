# 安全原則與威脅模型

這份文件說明 LKAIKit 要保護什麼、哪些來源不能信任、套件與 App 各負責什麼，以及哪些風險已經接受。設計、實作與審查碰到安全取捨時先看這裡；系統的行為以 `docs/spectra/specs/` 的 spec 為準，操作步驟以連結的文件為準。

repo 是公開的，這裡只寫原則，以及其他公開文件已經寫明的事。

## 發現新的弱點時

還沒公開的弱點，不要把細節寫進 repo、commit、issue 或 PR：

- **開發者與 AI 工具**：先私下告訴 repo 擁有者。
- **外部回報者**：開一則 issue，只寫「想回報安全問題」，不附細節，由擁有者提供私下聯絡的方式。

## 要保護什麼

- **AI 供應商的憑證**：App 與 `lkai` 傳入的 API 金鑰與 access token，以及發版用的那幾份。外洩會讓別人花擁有者的錢。發版用的 Anthropic 憑證不是長期金鑰，而是每次執行時換取的短期 access token；要保護的是「誰能換到它」。
- **對話內容**：可能含有使用者的資料，只送到 App 選的供應商。
- **發佈的內容**：Swift 版的 tag 與 Kotlin 版的 Maven Central 套件只來自 `main`。Maven Central 上的版本不能覆蓋也不能刪除。
- **發佈的憑證**：Maven Central 的 token、簽章金鑰，以及能寫入 repo 的 `GITHUB_TOKEN`。

## 套件與 App 各負責什麼

| 項目 | 套件負責 | App（或執行 `lkai` 的人）負責 |
| --- | --- | --- |
| 憑證的保存 | 只放在記憶體，不寫進任何檔案 | 從哪裡取得、存在哪裡、何時更換。把金鑰放進 App 套件（例如 `Info.plist`）會被取出 |
| 憑證的傳遞 | 只放在請求標頭，不放進網址；不檢查 access token 何時到期，也不換新 | 選對建立 client 的方式，access token 到期前換新並重新建立 client |
| 描述與錯誤 | client 的描述不含憑證；錯誤中供應商寫的文字若含完整的憑證，換成 `[REDACTED]` | 打碼或編碼過的片段認不出來，錯誤的細節也可能引用對話內容，寫進 log 或顯示前先評估 |
| 連線 | 端點固定是各家的官方網址，不提供自訂端點 | 傳入的 `URLSession` 或 Ktor engine 的逾時、log、重送與轉址設定。Ktor engine 的 log 可能印出憑證與對話 |
| 供應商端的保存 | OpenAI 與 Gemini 預設要求不保存回應；Anthropic 的 API 沒有這個參數 | 要不要開啟 `shouldStoreResponses`、哪些資料可以送出 |
| 模型的回答 | 原樣交出，不過濾也不遮蔽 | 當成不可信任的輸入，用在畫面、指令、網址或查詢之前自己檢查 |

依據：憑證與錯誤見 [chat-client spec](spectra/specs/chat-client/spec.md) 的「Credential redaction in errors」、各家 provider spec 的 secrecy 要求，以及 [adding-a-provider.md](adding-a-provider.md) 第 3 章；供應商端的保存見同一份的第 4 章；使用端的注意事項見 [README.md](../README.md) 的「使用方式」，與 [kotlin/README.md](../kotlin/README.md) 的「engine 的設定」和「使用方式」。

目前的請求只有文字訊息與系統指示，沒有附件，也沒有工具呼叫。加入其中任何一種之前，先在這裡寫明誰檢查檔案與工具的參數；支援自訂端點之前，先重新評估「已接受的風險」中以固定端點為前提的那一項。

## 不能信任的來源

新增或修改功能時，不可以繞過或放寬「現有保護」。

| 來源 | 現有保護 |
| --- | --- |
| 供應商的回應與錯誤文字 | 不認得的結束原因與無法解碼的資料以錯誤結束，不當成正常完成（不認得的事件類型會略過）；HTTP 錯誤回應的內容最多保留 64 KiB；錯誤文字先遮蔽憑證再交出 |
| 發版時的 AI 回答 | 升級等級只接受三個固定的字，版號由 script 計算；回答印到 log 時不會被當成 workflow command，也不能改寫 job 的其他輸出 |
| 送給 AI 的 commit 標題與 diff | prompt 標明它們是資料，不是指示。這只降低風險：上一列的檢查只限制升級等級的格式，等級選得對不對與 Release Notes 的內容都不檢查，所以進到 `main` 的內容要先審查 |
| PR 的程式碼 | PR 的 workflow 只有 `contents: read`，不引用任何 secret，checkout 不保存 token，也沒有 `id-token: write`；即使 fork 的 PR 自己加上這個權限，Anthropic 的規則也只接受 `main` |
| 第三方 action 與 Gradle wrapper | action 以完整的 commit SHA 固定，wrapper 驗證 checksum |
| 建置時執行的第三方程式 | 升級前由人審查，規則見 [kotlin/README.md](../kotlin/README.md) 的「開發規範」與 [releasing.md](releasing.md) 5.2 |

依據：[release-automation](spectra/specs/release-automation/spec.md)、[kotlin-release-automation](spectra/specs/kotlin-release-automation/spec.md) 與 [continuous-integration](spectra/specs/continuous-integration/spec.md) 的 spec，以及 `.github/workflows/` 各檔開頭的註解。

## `lkai` 與 Setup lkai action

- **憑證的來源**：`lkai` 只讀 `--apiKey` 或所選供應商的環境變數。CI 用環境變數，不要把憑證寫在命令列引數。Anthropic 的 API 金鑰與 access token 各有一個環境變數，同時有值時拒絕執行，不會無聲用錯。
- **輸出**：stderr 的錯誤細節會遮蔽使用中的憑證；stdout 是模型的回答，原樣輸出。
- **action 的來源**：`lkai` 從 `uses:` 指定的那個 ref 的原始碼建置，不下載現成的執行檔，也不使用呼叫端 repo 的程式碼。tag 與分支可以被改指向其他 commit，呼叫端要固定內容時用完整的 commit SHA。
- **action 不接收憑證**：它沒有輸入。憑證只在之後執行 `lkai` 的 step 以 `env` 傳入。

依據：[cli-chat](spectra/specs/cli-chat/spec.md) 與 [lkai-setup-action](spectra/specs/lkai-setup-action/spec.md) 的 spec、[README.md](../README.md) 的「GitHub Action：Setup lkai」。

## 發佈流程

- **合併就是同意發佈**：兩版都在合併到 `main` 之後自動判斷要不要發佈，之後沒有人再確認。所以會觸發發佈的 PR、發版的 workflow 與 script，要當成發佈權限的變更來審查。
- **Anthropic 不用長期金鑰**：兩版都以 GitHub 的 OIDC token 換取最長 600 秒的 access token，每次執行 `lkai` 之前換一次，只交給那一次 `lkai`。它的權限和那個 workspace 的 API 金鑰相同，差別是外洩後很快失效，也沒有可以偷的長期 secret。
  - **能換到的是誰**：在這個 repo 的 `main` 執行、而且 job 有 `id-token: write` 的任何程式，包括同一個 job 中「發版」以外的 step（例如建置 `lkai`）。所以只有 `release.yml` 的 `release` 與 `kotlin-release.yml` 的 `prepare` 有這個權限，由發版 script 的測試檢查；要再加一個 job，或在這兩個 job 加入執行第三方程式的步驟時，當成交出憑證來審查。
  - **規則一定要限定 `main`**：只寫 repo 而不限分支時，fork 的 PR 觸發的執行也可能符合規則、換到 token。不可以為了測試放寬。規則由 owner 在 Claude Console 設定，repo 中沒有東西能檢查它，做法見 [releasing.md](releasing.md) 3.5。
  - **識別碼**：規則與組織的識別碼不是金鑰，只有它們換不到 token；repo 是公開的，所以仍以 secret 保存，不寫進檔案或 PR。
- **Swift 版**：AI 的憑證與能寫入 repo 的 token 在同一個 job，AI 的憑證只傳給「發版」step。
- **Kotlin 版**：分成兩個 job，`prepare` 只有 AI 的憑證、不能寫入 repo，`publish` 只有發佈的憑證。發佈的憑證放在只有 `main` 能用的 environment `maven-central`，不可以改放 repository secrets。
- **script 不寫出憑證的值**：不放進命令列引數，不寫進檔案、log、job summary、prompt 或 Release Notes。換來的 token 先登記成 GitHub 的遮蔽字串再使用，以 stdin 與環境變數傳遞。

依據：[releasing.md](releasing.md) 與 [kotlin/README.md](../kotlin/README.md) 的「發佈」。

## 已接受的風險

以下是 repo 擁有者明確接受的。前提沒有改變時，不必為它們增加防護，審查時也不用再提；變更會讓影響變大，或前提不再成立時，才重新討論。

- **Swift 版不限制異常大型回應佔用的記憶體**（2026-11-22）：前提是端點固定為官方 API。依據是封存的 [add-chat-abstraction-anthropic](spectra/changes/archive/2026-11-22-add-chat-abstraction-anthropic/design.md) 的 Risks。
- **Kotlin 版發佈前沒有人工核准**（2026-12-22）：錯誤的內容可能直接進到 Maven Central，只能再發一版修正。依據是封存的 [automate-kotlin-release](spectra/changes/archive/2026-12-23-automate-kotlin-release/design.md) 的 Risks。

## 已知但還沒處理的風險

只收錄其他公開文件已經寫明的項目。它們不是接受，只是延後；相關的變更不可以讓範圍變大，觸發條件成立時要處理。

- **Swift 版會跟隨轉址**，和 Kotlin 版不同：見 [adding-a-provider.md](adding-a-provider.md) 第 7 章「Swift 版要不要也不跟隨轉址」。
- **發版的 OpenAI 與 Gemini 金鑰在最後一個 AI 請求之後仍在環境中**，以及建置 `lkai` 的 step 也能換取 Anthropic 的 access token：見 [releasing.md](releasing.md) 5.2 的「延後處理的事項」。

## 什麼時候更新

- 新增供應商、憑證、外部服務、自訂端點、附件或工具呼叫，或改變發佈的權限時，同一個 PR 更新這份文件。
- 新增「已接受的風險」要先經 repo 擁有者明確同意，並附上日期與依據；不可以只因為文件提過就自行加入。
