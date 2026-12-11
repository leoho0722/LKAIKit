## Why

#16、#17 合併後的兩次發版都因 Anthropic 額度不足（`Your credit balance is too low`）失敗：run 47612633745 停在「判斷升級等級」，run 48060671264 停在「撰寫 Release Notes」。發版只用一組供應商與模型，那一家失敗就整次失敗。naver-blog-image-downloader 在 2026-12-05 以 change `lkai-codex-fallback` 讓 CI 在 Anthropic 失敗時改用 Codex 重送，並以實際的 run 確認可用；使用者 2026-12-08 決定讓本 repo 的發版比照辦理，推翻 `add-codex-provider` 的決策「本 repo 的發版流程不接 codex」。

## What Changes

- `release.sh` 新增兩個環境變數 `LKAI_RELEASE_FALLBACK_PROVIDER`、`LKAI_RELEASE_FALLBACK_MODEL`，在「解析供應商與模型」這一步決定 fallback（主要供應商失敗時改用的供應商與模型）：
  - 兩個都有值時啟用 fallback；兩個都是空的或沒有設定時不啟用，行為和現在相同。
  - 只有其中一個有值時，在送出任何 AI 請求之前失敗，訊息寫出兩個變數的名稱。
  - fallback 的供應商與模型和主要的完全相同時，這次不使用 fallback，並寫一行警告。
  - 和主要的供應商與模型一樣，不檢查值，原樣交給 `lkai`。
- `release.sh` 的 `ask_lkai`：主要供應商的 `lkai` 以 0、2 以外的退出碼結束（沒有收到回答），而且啟用了 fallback 時，以同一個 prompt 與同樣的選項改用 fallback 重送一次，這個請求的結果就是 fallback 的結果。
  - 補建 Release、判斷升級等級、撰寫 Release Notes 三個請求各自判斷，每個請求都先送主要供應商。
  - 改用 fallback 時寫一行警告（GitHub Actions 中是 `::warning::`），寫出步驟、主要的組合與退出碼、fallback 的組合；兩次的 `lkai` stderr 都保留。
  - 退出碼 2（回答不完整）、升級等級的回答不合格、Release Notes 是空的，都不改用 fallback，和現在一樣失敗。
  - fallback 也失敗時，這次執行失敗，失敗訊息寫出兩組供應商與模型。
- 報告（stdout 與 job summary）在啟用 fallback 時多印「fallback 供應商」「fallback 模型」兩行；有請求改用 fallback 時，再印一行「改用 fallback 的請求」，列出那些步驟。
- `release.yml` 的「發版」step 以 env 傳入 repository variables `LKAI_RELEASE_FALLBACK_PROVIDER`、`LKAI_RELEASE_FALLBACK_MODEL` 與 repository secret `LKAI_CODEX_ACCESS_TOKEN`。
- 測試：假的 `lkai` 可以讓指定的供應商失敗；`test-release.sh` 新增 fallback 的解析、重送、不重送、報告、警告與憑證不外洩的測試。
- 文件：`docs/releasing.md` 寫明 fallback 的設定、token 的更新與失敗時的接手；`docs/adding-a-provider.md`、`README.md`、`AGENTS.md` 中「本 repo 的發版不使用 codex」的說明改成「發版以 codex 作為 fallback」。
- repository 設定（由使用者執行）：新增 secret `LKAI_CODEX_ACCESS_TOKEN`，以及 variables `LKAI_RELEASE_FALLBACK_PROVIDER=codex`、`LKAI_RELEASE_FALLBACK_MODEL=gpt-6.2-astra`。

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `release-automation`: 新增「Release fallback provider」（fallback 的解析、何時重送、警告與 stderr）；「Release provider and model selection」的 workflow 多傳兩個 variables 與 `LKAI_CODEX_ACCESS_TOKEN`；「Failed AI request」改成以最後一次嘗試的結果判斷；「Run report」多印 fallback 的設定與改用 fallback 的請求；「API keys stay in the environment」涵蓋 Codex 的 access token；「AI bump level answer」與「Release notes generation」寫明請求先送主要的供應商與模型、需要時改用 fallback，結果是那個請求的 stdout。

## Impact

- Affected specs: release-automation
- Affected code:
  - Modified:
    - .github/scripts/release/release.sh
    - .github/workflows/release.yml
    - .github/scripts/release/tests/fakes/lkai
    - .github/scripts/release/tests/fakes/fake-common.sh（只改檔頭的記錄檔清單）
    - .github/scripts/release/tests/test-release.sh
    - docs/releasing.md
    - docs/adding-a-provider.md
    - README.md
    - AGENTS.md
    - docs/spectra/config.yaml（只在 context 的「發版流程」那一句加上 `Package.swift` 的指標）
  - New: (none)
  - Removed: (none)
- 不變：`lkai` 與所有 Swift 原始碼、setup action（`action.yml`）、`ci.yml`、`.github/scripts/release/tests/run-tests.sh`（它已經清掉所有 `LKAI_RELEASE_` 開頭的變數與 `LKAI_CODEX_ACCESS_TOKEN`，新的兩個變數不必另外處理）。
- Systems：新增 repository secret `LKAI_CODEX_ACCESS_TOKEN`（Codex `auth.json` 的 `tokens.access_token`，約 10 天到期，由使用者定期更新）與兩個 repository variables；fallback 用使用者 ChatGPT 方案的 Codex 額度，呼叫的是沒有公開文件的端點，而且本 repo 是公開 repo。
- 發版：這個 change 改了 `.github/` 與 `docs/releasing.md`，合併後會觸發一次發版；Anthropic 仍沒有額度時，這次發版就會實際走 fallback。
