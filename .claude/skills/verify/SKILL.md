---
name: verify
description: 在本機把 LKAIKit 真的跑起來驗證：以替身伺服器回應 Anthropic、OpenAI、Gemini 的串流格式，執行 lkai，以及從套件引用 Swift 版與 Kotlin 版的最小使用者程式，確認文字、結束原因、錯誤種類、金鑰遮蔽與取消。Use when 改了 Sources/、Package.swift 或 kotlin/ 的函式庫程式，在回報完成或開 PR 前要確認使用者看到的結果；或使用者要求「實際跑跑看」「驗證 lkai」「兩版行為一致嗎」時。只改文件、測試或 CI 時不用。
---

# 實際執行 LKAIKit 來驗證

單元測試注入替身、不連網；這個 skill 從外面使用產品：真的執行 `lkai`、真的從套件引用函式庫、真的走 HTTP，看使用者會看到什麼。它不取代 `swift test` 與 `./gradlew check`。

## 什麼時候用

- **用**：改了 `Sources/`（`LKAITestSupport` 除外）、`Package.swift`、`Package.resolved`，或 `kotlin/` 中組成函式庫的檔案。
- **不用**：只改文件、測試、CI 或發版 script。

## 執行

在 repo 的任何位置執行，不用先啟動任何東西，重跑也安全：

```bash
.claude/skills/verify/scripts/verify.sh          # 依這個分支相對於 origin/main 的改動，自己選要跑的部分
.claude/skills/verify/scripts/verify.sh swift    # 指定部分：lkai、swift、kotlin，可以給多個；all 是全部
```

| 部分 | 驗證什麼 | 細節（需要時才讀） |
| --- | --- | --- |
| `lkai` | 命令列工具的輸出、錯誤訊息與結束碼 | [references/lkai.md](references/lkai.md) |
| `swift` | Swift 函式庫的使用者程式 | [references/swift.md](references/swift.md) |
| `kotlin` | Kotlin 版的使用者程式（JVM） | [references/kotlin.md](references/kotlin.md) |

- **時間**：檢查本身每個部分約 2 到 6 秒。慢的是建置：全部從頭建置約 2 分鐘（2027-01-03 實測），第一次下載依賴或電腦忙的時候更久，所以放在背景執行；之後只重建改到的部分。建置依序進行，不要自己同時開好幾個。
- **結束碼**：0 是全部符合，1 是有不符合的項目（逐項列出預期與實際），2 是沒有辦法執行。
- **判斷**：改動的行為不在現有情境時，只跑出 0 不算驗證過。在 `scripts/scenarios.py` 加情境，或用 `verify.sh try` 執行你改的那個用法（見 lkai.md）。輸出中的「未驗證」是從原始碼找到、但沒有情境走到的項目。

## 界線

- 不用任何真的金鑰，也不讀 Keychain：憑證都是 `fake-` 開頭的字串。
- 不連真的 API：檢查在只能連到本機的 `sandbox-exec` 中執行，啟動時先確認對外連線真的被擋下，沒有擋下就不執行。不要為了讓檢查通過而拿掉它。
- 實際呼叫 API 的測試是另一件事，規則見 `AGENTS.md` 的「常用指令」。

## 證據與回報

證據寫在 `.build/verify/evidence/<部分>/`（git 忽略，每次執行會覆蓋）：`summary.txt` 是結果，`requests.jsonl` 是替身伺服器收到的請求，`transcript.txt`（`lkai`）是每次執行的引數、結束碼、stdout 與 stderr，`results.jsonl`（`swift`、`kotlin`）是每個情境交出的結果。

回報時寫明：跑了哪些部分、符合與不符合的數量、和這次改動有關的一兩段實際輸出，以及「未驗證」的項目。

- 結束碼 1：先看是改動造成的，還是預期要跟著改（規則以 `docs/spectra/specs/` 為準）。和這次改動無關的問題，只回報重現方式與輸出，不順手修。
- 結束碼 2：照實說「沒有驗證」與原因，不要改用單元測試的結果代替。常見原因：缺少 uv、Xcode 或 Android SDK；在已經有 sandbox 的環境中執行（`sandbox-exec` 不能巢狀）；另一個 verify 正在執行。

這個 skill 沒有涵蓋：真的 API 的格式有沒有改變、iOS 與 Android 裝置上的行為、轉址，以及 Setup lkai action。

## 收尾

替身伺服器與程式隨腳本結束，沒有留在背景的東西。用完刪除建置的輸出（約 300 MB）；要貼進回報的證據先讀出來。`kotlin/` 底下另有 Gradle 平常的建置輸出（git 忽略），和 `./gradlew check` 共用，不會刪除：

```bash
.claude/skills/verify/scripts/verify.sh clean
```

## 新增供應商或情境

- **情境**：在 `scripts/scenarios.py` 的 `SCENARIOS` 加一筆，三個部分都會跑到。
- **供應商**：在 `scripts/scenarios.py` 的 `PROVIDERS` 與各情境的回應加上它的格式，再到兩個使用者程式的 `makeClient` 各加一行。`PROVIDERS` 還沒有它時，檢查把它列為「未驗證」；`PROVIDERS` 有而 `makeClient` 沒有時，它的每個情境都會失敗。
- 改了檢查之後，故意改壞一處產品程式，確認檢查會失敗，再還原。
