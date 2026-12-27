## 1. 兩版的 client

- [x] 1.1 依 design「以建立方式區分憑證種類，不看憑證的開頭文字」「access token 被拒絕時沿用 invalidAPIKey」，讓 anthropic-provider 的 requirement「Access token authorization」與「Messages API request」成立：Swift 版可以用 `init(accessToken:urlSession:refusalFallback:)` 建立，送出 `Authorization: Bearer`、不送 `x-api-key`，描述與錯誤都沒有 access token。驗證：`LKAnthropicClientTests`、`LKAnthropicClientErrorTests` 與 `ExportsTests` 的新測試先失敗後通過；把種類的判斷改成「兩種都送 `x-api-key`」「兩個標頭都送」「依開頭文字判斷」時各有測試失敗；`git diff` 確認以 API 金鑰建立的既有測試沒有修改；`grep -rn 'unredactedValue' Sources | grep -v '///'` 的檔案清單不變。
- [x] 1.2 依 design「Kotlin 版以 companion 的 withAccessToken 建立」，讓 kotlin-anthropic-provider 的 requirement「Kotlin Anthropic access token authorization」與「Kotlin Messages API request」成立：`LKAnthropicClient.withAccessToken` 建立的 client 送出 `Authorization: Bearer`、不送 `x-api-key`，含有可見 ASCII 以外字元的 access token 不送出請求。驗證：`LKAnthropicClientRequestTest` 的新測試先失敗後通過，在 JVM、Android host 與 iOS 模擬器都執行；同樣三種改錯的方式各有測試失敗；既有測試沒有修改。

## 2. 文件與驗證

- [x] 2.1 [after: 1.1, 1.2]（文件描述完成後的行為）文件和行為一致：`README.md` 與 `kotlin/README.md` 說明以 access token 建立的方式、過期時的錯誤與不換新；`docs/adding-a-provider.md` 第 3 章加上同一家有兩種憑證時的規則，第 4 章的「端點與驗證」加上 access token 與查證日期，第 7 章依 design「Swift 版的轉址與字元檢查只查證，不在這個 change 改」更新兩列的查證結果與觸發條件；`AGENTS.md` 的測試注入寫明新的 init。驗證：內容審查；以 `grep` 確認沒有留下「沒有查證」的舊敘述。
- [x] 2.2 [after: 2.1]（檢查完整的改動）兩版的完整檢查通過：`swift test`、`bash .github/scripts/release/tests/run-tests.sh`、`LKAIKit` scheme 的 iOS 模擬器建置、`./gradlew check :lkaikit:compileKotlinIosArm64`、`spectra validate` 與 `spectra coverage`；由沒有參與實作的審查者審查完整 diff。驗證：上述指令的結果與每項審查意見的處理記在這個任務下。
  - 檢查結果（2026-12-26）：
    - `swift test`：333 項全部通過，其中 4 個是測試本身標記的已知問題，和這次無關。
    - `./gradlew check` 與 `:lkaikit:compileKotlinIosArm64`：456 項、0 失敗、14 項略過。
    - `LKAIKit` scheme 的 iOS 模擬器建置通過。
    - `run-tests.sh`：298 項全部通過。
    - `spectra validate` 通過；`spectra coverage` 的 25 項都有測試。
    - 沒有以真的 access token 呼叫服務，由使用這個版本的 App 在測試環境確認。
  - 第一輪審查（三位沒有參與實作的審查者，各由另一位查證）：
    - 必修，README 寫「放錯時服務會回報金鑰無效」：已修正。官方文件寫明 API 金鑰放進 `Authorization: Bearer` 也會被接受，兩份 README 改成分開說明。
    - 必修，第 7 章寫憑證含 LF 時服務回報金鑰無效：已修正，寫明 Gemini 是 `.permissionDenied`。
    - 必修，proposal 沒有列出新增的 `LKAnthropicCredentialKind.kt`：已補上。
    - 建議，`init(accessToken:urlSession:refusalFallback:)` 沒有測試：已新增 `makeURLRequest_以accessToken與URLSession建立_帶Bearer與備援設定`。
    - 建議，錯誤說明只提 API 金鑰：兩版的說明都加上 access token。
    - 建議，第 3 章與第 4 章漏掉的決定與標頭規定、效期的說明，以及文件、實測與推論的標示：都已補上。
    - 不採用，不帶標籤的 init 參照會有歧義：查證後不成立，依這個 repo 的規則，新增 public 宣告是相容的改動。
    - 留到封存時處理：更新 `anthropic-provider` 與 `kotlin-anthropic-provider` 兩份 spec 的 Purpose，現在只提 API 金鑰，delta spec 改不到。
  - 第二輪複查（另一位審查者）：
    - 必修，沒有權限的錯誤說明寫「換新憑證也不會成功」，對三家共用的型別不成立：已改成只針對 access token，並寫明 Gemini 沒帶金鑰時也是這一種。
    - 建議，互動登入的 token 過期時文件寫的是 401：已補進第 4 章。
  - 不在這個 change 處理：以 API 金鑰建立的 Swift 版 client，`URLSession` 跟隨轉址時會把 `x-api-key` 送到新的位置。已寫進 `docs/adding-a-provider.md` 第 7 章，需要另開 change。
  - 封存時的處理（2026-12-27）：
    - 兩份 spec 的 Purpose 都改成 API 金鑰或 access token。
    - 真的 access token：以這個 change 的 Swift 版，在 iOS 27.2 模擬器上的 App 產生兩次串流回答，都完整結束。Kotlin 版沒有以真的 access token 呼叫服務。
    - 合併 #28 之後，兩版都已自動發佈：Swift 版 `0.3.3`，Kotlin 版 `0.1.3`。
