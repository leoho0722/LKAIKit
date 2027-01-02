## Context

- `LKAnthropicClient(accessToken:urlSession:)` 已經存在（`add-anthropic-access-token`），`lkai` 只讀 `LKAI_ANTHROPIC_API_KEY`。把 access token 放進 `x-api-key` 時服務不接受。
- 用到 Anthropic 的 job 有兩個：`release.yml` 的 `release`，以及 `kotlin-release.yml` 的 `prepare`。兩個都沒有 `environment`，都在 `main` 執行，所以 OIDC token 的 `sub` 相同，一條 federation rule 就夠。這個 repo 的 `sub` 是含 owner 與 repo ID 的格式（2027-01-02 查證）。
- Anthropic 的官方文件（2027-01-02 查閱 Workload Identity Federation、WIF reference、Use WIF with GitHub Actions）：
  - `POST /v1/oauth/token`，必要欄位是 `grant_type`、`assertion`、`federation_rule_id`、`organization_id`。規則只啟用一個 workspace 時不必送 `workspace_id`，`service_account_id` 一律可以不送。
  - 帶 `jti` 的 GitHub token 只能換一次，重送同一個會以 `jti_reused` 拒絕。
  - access token 的壽命是規則的 `token_lifetime_seconds` 與 GitHub token 剩餘時間的兩倍，取較小的。GitHub token 約 5 分鐘到期，所以最長約 600 秒。
  - 換發被拒絕時一律是 401 與固定的訊息，原因只在 Claude Console 的 authentication history。請求格式不對是 400，訊息直接寫出問題，不會留下紀錄。
  - `subject_prefix` 沒有以 `*` 結尾時是完全比對。沒有限定 `ref` 時，fork 的 PR 觸發的執行也可能符合。
- 沒有查到「串流途中 access token 到期」的行為。下面的做法不依賴它的答案，除非單一請求超過 600 秒。
- `GITHUB_TOKEN` 的 log 遮蔽不涵蓋自己換來的 token，要以 `::add-mask::` 登記。
- `jq` 在 `/usr/bin/jq`，是 macOS 內建的（2027-01-02 在 macOS 27.3 確認）。

## Goals / Non-Goals

**Goals:**

- 發版不需要任何長效的 Anthropic 金鑰。
- 憑證用錯、缺少或換發失敗時，在寫入 remote 之前停下，訊息寫出下一步要看哪裡。
- 本機的用法不變。

**Non-Goals:**

- `lkai` 不自己換發 access token，也不檢查它何時到期。
- 不改 OpenAI 與 Gemini 的憑證。
- 不改 library 的公開介面，也不改 Kotlin 版的程式。
- 不建立、讀取或修改 GitHub 的 secret，也不登入 Claude Console：由 owner 做。

## Decisions

### lkai 以獨立的環境變數讀取 Anthropic 的 access token

**Supersedes**: add-anthropic-access-token / `lkai` 不支援 Anthropic 的 access token：CI 使用 API 金鑰，沒有需求。

名稱是 `LKAI_ANTHROPIC_ACCESS_TOKEN`，和先前 Codex 的 `LKAI_CODEX_ACCESS_TOKEN` 同一種寫法。憑證的種類由變數決定，不看開頭文字（延續 `add-anthropic-access-token`「以建立方式區分憑證種類，不看憑證的開頭文字」）。

- 只有 Anthropic 有這個變數，其他供應商不讀它。
- 兩個變數都有值時拒絕，退出碼 64：選哪一個都可能是錯的，而且錯的那個要到收到服務的錯誤、或看到帳單才會發現。
- `--apiKey` 有值時照舊優先：那是這一次明確指定的憑證。沒有 `--accessToken` 選項：命令列引數會留在程序清單。
- `lkai` 內以 enum `LKAIChatCredential` 保存種類與值，`LKAIChatProvider.makeClient` 依它選擇建立的方式。

### access token 被拒絕時，lkai 用自己的說明

`LKAIError.invalidAPIKey` 不分憑證的種類，`LKAICore` 的說明只寫 API 金鑰。以 access token 執行時照樣印它，會讓人去找 repo 已經不存放的金鑰，所以 `lkai` 在這種情況改印自己的字串，說明要重新取得 access token。不改 `LKAICore` 的文字：App 也會看到它，而且錯誤本身不知道憑證的種類。

### 換發由發版 script 做，不放進 lkai

換發只有發版需要，而且一半是 GitHub Actions 的細節。放在 `release-lib.sh`，兩版的發版共用一份，以假的 `curl` 就能測試每一種失敗；放進 `lkai` 要多一個端點、兩種 token 與 GitHub 的環境變數，都會變成公開的命令列介面。

替代方案是獨立的 workflow step：它要把 token 寫進 `GITHUB_ENV` 或 step 的輸出才能傳下去，token 會落到檔案，也沒辦法每個請求各換一次。

### 每次執行 lkai 之前各換一次

一次發版最多三個請求，每個最多兩次嘗試。`--timeout 180` 是多久沒有資料的上限，不是總時間，所以兩個請求合計可能超過 600 秒，一個 token 不保證撐得過。每次嘗試之前取得新的 GitHub token 再換，兩種 token 都不重複使用：

- 送出請求時，access token 幾乎還有完整的壽命。
- 不會遇到 `jti_reused`。換發的 `POST` 也不重試：第一次可能已經用掉那個 token。取得 GitHub token 的 `GET` 可以重試。
- 代價是每次多兩個很短的請求。

### 換發失敗就停下，不改用 fallback

換發失敗多半是設定錯誤（規則、secret、權限），改用 fallback 會讓發版成功而沒有人發現設定壞了。缺少識別碼也一樣，在「解析供應商與模型」就失敗。換到 token 之後 `lkai` 的失敗照原來的規則，會改用 fallback。

代價是 Anthropic 的 token 端點暫時故障時也不改用 fallback；什麼都還沒改，重跑即可。

主要或 fallback 的供應商是 `anthropic` 時才需要識別碼，所以改用其他供應商發版時不受影響。

### 只在 GitHub Actions 中換發

以 `GITHUB_ACTIONS` 是 `true` 判斷，和正式發版的條件相同。本機試跑沒有 OIDC token，仍由 `lkai` 讀 `LKAI_ANTHROPIC_API_KEY`。

### token 只經過管線與環境變數

- `curl` 的 `Authorization` 標頭與請求內容從 stdin 傳入，不放引數。以 `printf`（shell 內建）接管線，不用 here-string：bash 3.2 的 here-string 會寫暫存檔。
- 回應只放在 shell 變數。先檢查格式再以 `::add-mask::` 登記：值只有 token 該有的字元時，登記的那一行才不會變成別的指令。
- access token 只在執行 `lkai` 的期間匯出。GitHub 的請求用 token 讀進 shell 變數後就取消匯出，`git`、`gh` 與重新建置的 `swift build` 都看不到，不能再換。
- 這只縮小範圍：同一個 job 的其他 step（例如建置 `lkai`）仍能向 GitHub 要 OIDC token，寫進 `docs/SECURITY.md`。

### 規則限定這個 repo 的 main

owner 已在 2027-01-02 設定好規則與兩個 secret，文件照這個現況寫：`subject_prefix` 是完整的 `sub`（含數字 ID，只限 `main`，不以 `*` 結尾），scope 是 `workspace:developer`，壽命 600 秒，只啟用一個 workspace，不限觸發的事件，所以 push 與手動觸發都能用。`sub` 已經包含 repo 與分支，不必再加其他條件。只寫 repo 而不限分支時，fork 的 PR 也可能換到 token。公開文件不寫組織、規則與 service account 的識別碼；`sub` 以 `gh api` 組出。

## Implementation Contract

- **`lkai`**：
  - `--provider anthropic` 而且只有 `LKAI_ANTHROPIC_ACCESS_TOKEN` 有值時，請求帶 `Authorization: Bearer <值>`，不帶 `x-api-key`。
  - 兩個變數都有值而沒有 `--apiKey` 時，退出碼 64，第一行是 `Error: ` 並含兩個變數的名稱，不含值。
  - 都沒有值時，訊息含 `--apiKey` 與兩個變數的名稱。
- **發版 script**：`GITHUB_ACTIONS` 是 `true` 而且用到 `anthropic` 時，讀 `ANTHROPIC_FEDERATION_RULE_ID`、`ANTHROPIC_ORGANIZATION_ID`、`ACTIONS_ID_TOKEN_REQUEST_URL`、`ACTIONS_ID_TOKEN_REQUEST_TOKEN`。缺少時在「解析供應商與模型」失敗並列出全部缺少的名稱。
- **換發的錯誤**：401 的訊息提到 authentication history；其他狀態碼寫出狀態碼與回應的內容（以 AI 文字的方式保護）；連不上、回應沒有 token 時各有自己的訊息。都以 1 結束，不執行 `lkai`，不改用 fallback。
- **workflow**：兩個 job 有 `id-token: write`；整個 `.github/workflows/` 沒有 `LKAI_ANTHROPIC_API_KEY`，也沒有其他 job 有 `id-token`。
- **驗收**：`swift test`、`run-tests.sh`、`actionlint`、`shellcheck -x -s bash` 通過；以 API 金鑰執行一次 Anthropic 的實際 API 測試，確認本機的用法不變。真正的換發只能在 `main` 上執行，合併後由 owner 以 `dry_run` 確認。
- **範圍外**：GitHub 與 Claude Console 的設定、合併與發版。

## Risks / Trade-offs

- [真正的換發在合併前測不到] → 格式依官方文件，以假的 `curl` 檢查送出的內容；失敗時什麼都還沒改。不為了測試放寬規則的分支。
- [secret 缺少或填錯] → 發版在送出請求前失敗，訊息寫出名稱；設定後以 `workflow_dispatch` 重跑。
- [從 `main` 以外的分支手動觸發] → `sub` 不符，換發失敗。文件寫明要從 `main` 觸發。
- [單一請求超過 600 秒] → 沒有查到服務是否中斷進行中的串流。現有的請求遠小於它（估計，實際時間看發版的 log）；中斷時 `lkai` 以 1 結束，照原規則處理。
- [任何在 `main` 執行、有 `id-token: write` 的 job 都能換到 token] → 測試限定只有兩個 job 有這個權限。

## Migration Plan

1. 合併前，owner 在 Claude Console 建立 issuer、service account 與規則，設定兩個 repository secret（已完成）。
2. 合併。Swift 版自動發版，這就是第一次真正的換發。
3. 發版成功後刪除 secret `LKAI_ANTHROPIC_API_KEY`，並在 Claude Console 撤銷那把金鑰（本機的實際 API 測試用同一把時除外）。

退回：還原這個 PR，並重新設定 `LKAI_ANTHROPIC_API_KEY`。
