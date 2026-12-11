## Context

**起因**：#16、#17 合併後的兩次發版都失敗，`lkai` 的 stderr 是 Anthropic 的 `Your credit balance is too low to access the Anthropic API`：run 47612633745（2026-12-06）停在「判斷升級等級」，run 48060671264（2026-12-08）停在「撰寫 Release Notes」。後者的「發版」step 從開始到失敗約 1.3 秒（log 的時間戳記，含組 prompt），額度不足時 `lkai` 幾乎立刻失敗。

**目前的發版**（2026-12-08 讀取 `main` 的 `7555d1a`）：

- `release.sh` 在「解析供應商與模型」只決定一組供應商與模型（`02-add-release-automation`「供應商與模型：優先順序由 script 決定，只留一組預設值，驗證交給 lkai」：本次的值 → repository 的預設值 → `anthropic` / `claude-opus-5-5`，不檢查值，原樣交給 `lkai`）。
- 三個請求都經 `ask_lkai <prompt 檔> <輸出檔> [選項…]`：以 `lkai --provider --model --prompt-file --timeout 180` 送出，stderr 先收進 `<輸出檔>.err`，結束後經 `print_ai_text` 印到 stderr；回傳 `lkai` 的退出碼。呼叫端是「補建 Release」「判斷升級等級」「撰寫 Release Notes」，非 0 就以 `fail` 結束，訊息寫出供應商與模型。
- `lkai` 的退出碼（`add-cli-chat-command`「退出碼：0 完成、1 服務錯誤、2 沒有正常完成、64 輸入錯誤」）：額度不足、速率限制、服務過載、逾時是 1；缺少金鑰、不認得的供應商、Codex token 已到期或 5 分鐘內到期是 64；只有輸出被截斷（達到 `--max-output-tokens`）與超過模型的上下文上限是 2（`LKAIChatRunner` 的 `reportOutcome(for:)`）。拒答（`refused`）、請求被服務拒絕（`invalidRequest`，例如模型不存在）與金鑰無效是錯誤，和服務錯誤一樣是 1（cli-chat spec）。原本這裡寫「拒答是 2」，2026-12-09 審查時對照原始碼改正。
- `release.yml` 只傳入三家 API 金鑰的 secret；repository 只有 `LKAI_ANTHROPIC_API_KEY`（2026-12-08 `gh secret list`）。`run-tests.sh` 每個測試前已清掉所有 `LKAI_RELEASE_` 開頭的變數與 `LKAI_CODEX_ACCESS_TOKEN`。
- 成功的 run 中，「Setup lkai」約 65～94 秒，「發版」step 照原樣發佈（一個請求）約 21 秒、試跑升版（兩個請求）約 27 秒（run 47517006367、47516276663、48060671264 的步驟時間，實測）；job 的 `timeout-minutes` 是 30。

**naver-blog-image-downloader 的做法**（change `lkai-codex-fallback`，2026-12-05 封存）：`.github/lkai.json` 加上 `fallback`（供應商 `codex`，依主要模型查表得到 fallback 模型，`claude-opus-5-5` → `gpt-6.2-astra`）；共用函式 `run_lkai` 在主要供應商的退出碼不是 0、2 時，以同一個提示詞與選項改用 fallback 重送一次，記下實際作答的組合並發出 workflow warning。它的 run 47524313160 由 `codex / gpt-6.2-astra` 完成審查，確認 GitHub-hosted runner 呼叫 Codex 端點沒有被擋、`gpt-6.2-astra` 可用。

**使用者的決定**（2026-12-08）：

- fallback 用 Codex，比照 naver；推翻 `add-codex-provider`「本 repo 的發版流程不接 codex」，接受公開 repo 使用 ChatGPT 登入 token 的風險。
- fallback 的供應商與模型以 repository variables 設定，不用 `.github/lkai.json`。
- 走 Spectra 流程（本 change）。

**之後的決定**（2026-12-09）：本機試跑不等 Codex 額度恢復，改用 OpenAI（tasks 4.1）；第一輪驗證與審查的意見全部在本 change 修正（tasks 第 5 組）。

## Goals / Non-Goals

**Goals:**

- 主要供應商沒有回答時，三個 AI 請求各自改用 fallback 重送一次，讓發版在 Anthropic 額度不足時仍能完成。
- fallback 的設定錯誤（只設了兩個變數中的一個）在送出任何 AI 請求之前就失敗。
- 從 log 的警告與報告看得出哪些請求改用了 fallback、用的是哪一組。
- 沒有設定 fallback 時，行為和現在完全相同。
- fallback 的解析、重送與不重送都有 bash 測試。

**Non-Goals:**

- 不在 `lkai` 裡加 fallback（例如 `--fallback-provider`）：見決策「fallback 在 ask_lkai 內完成，lkai 不改」。
- 不自動更新 Codex 的 token，也不在到期前提醒：`lkai` 只讀 access token、不更新（`add-codex-provider`「只讀 access token，不更新 token、不寫回」）；到期後 fallback 以退出碼 64 失敗，結果等同沒有 fallback。
- 不鏈接第三個供應商，fallback 只有一層。
- `workflow_dispatch` 不新增 fallback 的輸入：手動觸發也用 repository variables 的 fallback。
- 退出碼 2、升級等級的回答不合格、Release Notes 是空的都不重送：見決策「只在沒有收到回答時改用 fallback，每個請求最多重送一次」。
- Release Notes 的內容不加「由哪一家撰寫」的結尾（naver 有加）：GitHub Release 的內容給 App 的開發者看，本 repo 的 Release Notes 一直沒有這種結尾；實際作答的組合寫在報告（job summary）。
- 不新增 OpenAI 或 Gemini 的 secret，不改 setup action（`action.yml`），也不改其他 repo 的 CI。
- 不改 `--timeout 180`、`--max-output-tokens 8192`、diff 的上限與 job 的 `timeout-minutes`：見 Risks 的耗時估算。
- Claude 不讀取 `~/.codex/auth.json` 來設定 secret、也不代為設定 secret：access token 代表使用者的 ChatGPT 帳號，由使用者自己執行 Migration Plan 的指令。

## Decisions

### 發版在主要供應商失敗時改用 Codex 重送

**Supersedes**: add-codex-provider / 本 repo 的發版流程不接 codex

原決策的理由是 Codex 的 CI 文件要求 ChatGPT 登入不要用在公開或開源的 repo，而 LKAIKit 是公開 repo。使用者 2026-12-08 在三個選項中選擇 Codex：

- **Codex**（採用）：用使用者 ChatGPT 方案的額度，不另外計費；naver 已實測可用。代價是違反 Codex 對 CI 的使用規則、端點沒有公開文件可能被修改或封鎖、token 約 10 天要手動更新一次，並和使用者自己使用 Codex 共用額度。
- **OpenAI API 金鑰**：符合使用規則，但依用量計費，要新增 secret `LKAI_OPENAI_API_KEY`。不採用（使用者的選擇）。
- **Google Gemini**：同上，要新增 secret `LKAI_GEMINI_API_KEY`。不採用。

Codex 只在主要供應商失敗時才用到；secret 只傳給「發版」step，release workflow 只由 push 到 `main` 與有寫入權限的人手動觸發，fork 的 PR 不會執行它。

### fallback 的供應商與模型以兩個 repository variables 設定，release.sh 不內建預設值

`release.sh` 讀 `LKAI_RELEASE_FALLBACK_PROVIDER`、`LKAI_RELEASE_FALLBACK_MODEL`（workflow 從同名的 repository variables 原樣傳入），在「解析供應商與模型」決定：

| `LKAI_RELEASE_FALLBACK_PROVIDER` | `LKAI_RELEASE_FALLBACK_MODEL` | 結果 |
| --- | --- | --- |
| 空的或沒有設定 | 空的或沒有設定 | 不啟用 fallback，行為和現在相同 |
| 有值 | 有值，而且兩者合起來和主要的組合不同 | 啟用 fallback |
| 有值 | 有值，而且和主要的供應商與模型完全相同 | 這次不啟用，寫一行警告 |
| 只有其中一個有值 | | 在送出任何 AI 請求之前失敗，訊息寫出兩個變數的名稱 |

- 延續 `02-add-release-automation`「供應商與模型：優先順序由 script 決定，只留一組預設值，驗證交給 lkai」：值原樣交給 `lkai`，不檢查供應商與模型；不認得的 fallback 供應商要等主要供應商失敗、改用 fallback 時，由 `lkai` 以 64 拒絕。
- 不內建預設值：「只留一組預設值」是那個決策的原則；內建 `codex` 的話，沒有設定 secret 的環境（例如本機試跑）每次主要供應商失敗都會多送一次必定失敗的請求。啟用與否由 repository 的設定明確決定。
- 只設一個就失敗：和主要的「沒有模型時，在送出請求前失敗」一致；默默不啟用的話，要等主要供應商失敗時才會發現設定少了一半。
- 和主要相同時不啟用、不失敗（naver 是失敗）：本 repo 的主要供應商可以由手動觸發的輸入指定，手動選了 `codex / gpt-6.2-astra` 是正常的用法，不該因此失敗；重送同一組沒有意義，所以這次不用 fallback，並寫警告讓人知道。
- 替代方案：
  - `.github/lkai.json`（naver 的做法）：使用者 2026-12-08 選擇 variables；改這個檔案會觸發發版（它不在不發版的檔案中），本 repo 也只有發版一種用途，不需要依用途或依主要模型查表。不採用。
  - `workflow_dispatch` 加 fallback 的輸入：手動觸發的需求是換主要供應商，fallback 沿用 repository 的設定即可。不採用（Non-Goals）。

### 只在沒有收到回答時改用 fallback，每個請求最多重送一次

- 主要供應商的 `lkai` 以 0、2 以外的退出碼結束，而且啟用了 fallback 時，才改用 fallback：1 涵蓋額度不足、速率限制、服務過載與逾時；64 涵蓋主要供應商的金鑰沒有設定（例如之後移除 Anthropic 的 secret）。真正的命令列錯誤在 fallback 也會以 64 失敗，只多花一次本機的檢查。
- 拒答、請求被服務拒絕與金鑰無效也是 1，同樣改用 fallback，這是明確的決定：換一家可能願意處理那段 diff，金鑰無效也只影響主要那一家；代價是多一個請求。所以警告只代表「主要供應商沒有回答」，不一定是額度或服務的問題，原因要看警告之前主要供應商的 stderr。
- 退出碼 2 不重送（和 naver 相同）：模型已經作答，只是輸出被截斷或超過上下文上限；`--max-output-tokens 8192` 的上限換一家通常一樣存在，重送讓費用加倍。這次執行照現在的規則失敗。
- 升級等級的回答不合格、Release Notes 是空的：`lkai` 以 0 結束，是回答內容的問題，不重送，照現在的規則失敗。改用 fallback 只依 `lkai` 的退出碼判斷。
- fallback 以同一個 prompt 檔與同樣的選項（`--timeout 180`，Release Notes 另加 `--max-output-tokens 8192`）送出一次；這個請求的結果就是 fallback 的退出碼與 stdout，不再嘗試其他供應商。
- 三個請求各自判斷，每個請求都先送主要供應商：主要供應商只是暫時失敗時，之後的請求仍用主要的；額度不足時 `lkai` 約 1 秒內就失敗（Context），多試一次的成本很低。替代方案「第一次失敗後，之後的請求都直接用 fallback」：短暫的錯誤會讓整次執行換成 fallback。不採用。

### fallback 在 ask_lkai 內完成，lkai 不改

- 重送寫在 `release.sh` 的 `ask_lkai`，三個呼叫端不必各寫一次；呼叫端仍只看 `ask_lkai` 的退出碼。
- `ask_lkai` 依序：送主要供應商，stderr 收進 `<輸出檔>.err`、結束後經 `print_ai_text` 印出；需要重送時寫一行警告；送 fallback，stderr 收進另一個檔案（`<輸出檔>.fallback.err`）、結束後同樣印出。兩次都經 `pending_lkai_stderr` 記錄，被訊號中止時由 `finish` 補印，延續現在的做法。
- 改用 fallback 時，記下目前的步驟名稱（`current_step`），報告據此印出「改用 fallback 的請求」。
- 兩次都失敗時，呼叫端的失敗訊息寫出兩組供應商與模型，例如「lkai 的 Release Notes 請求失敗（供應商 anthropic，模型 claude-opus-5-5；fallback 供應商 codex，模型 gpt-6.2-astra 也失敗）」。沒有重送時訊息和現在相同。
- 替代方案：在 `lkai` 加上 fallback 的選項，讓本 repo 與其他 repo 共用。要改 `lkai` 的命令列介面（升 minor）、同時處理兩家的憑證，還要讓 `lkai` 回報實際作答的組合；naver 已在自己的 script 完成。目前只有兩個呼叫端，各自的 script 只有幾十行。不採用；之後有第三個呼叫端，或兩邊的規則開始分歧時，再評估收進 `lkai`。

### 改用 fallback 時寫警告，報告多印 fallback 的設定與改用 fallback 的請求

- 警告：以 `warning_line`（GitHub Actions 中是 `::warning::`）寫一行「<步驟>：主要供應商 <供應商> / <模型> 失敗（退出碼 <N>），改用 fallback <供應商> / <模型> 重送」，位置在主要供應商的 stderr 之後、送出 fallback 之前。和主要相同而不啟用時，在「解析供應商與模型」寫一行「fallback 的供應商與模型和主要的相同（<供應商> / <模型>），這次不使用 fallback」。
- 這兩種警告裡的值來自環境變數，不是 AI 的文字，符合「AI text in the job log」；值一律經 `printable` 把 CR、LF 換成可見的文字，不會多出一行 workflow command（和現在的失敗訊息相同）。
- 報告：啟用 fallback 時，在「模型」之後印「fallback 供應商：<值>」「fallback 模型：<值>」；有請求改用 fallback 時，再印「改用 fallback 的請求：<步驟>、<步驟>」（依發生順序，以「、」串接，步驟名稱是第 2 章步驟表中的名稱）。沒有啟用時三行都不印，報告和現在相同。job summary 是同一份報告。
- 不在 Release Notes 加結尾（Non-Goals）。

### release.yml 傳入 fallback 的 variables 與 LKAI_CODEX_ACCESS_TOKEN

「發版」step 的 `env` 加上三行，和現有的寫法一樣原樣傳入、不組合也不給預設值：

- `LKAI_RELEASE_FALLBACK_PROVIDER: ${{ vars.LKAI_RELEASE_FALLBACK_PROVIDER }}`
- `LKAI_RELEASE_FALLBACK_MODEL: ${{ vars.LKAI_RELEASE_FALLBACK_MODEL }}`
- `LKAI_CODEX_ACCESS_TOKEN: ${{ secrets.LKAI_CODEX_ACCESS_TOKEN }}`

`release.sh` 不讀 `LKAI_CODEX_ACCESS_TOKEN`，由 `lkai` 自己讀；「API keys stay in the environment」延伸到 access token。上方註解與 release-automation spec「Release provider and model selection」列出 secret 的那一句一起改。

### 假的 lkai 可以讓指定的供應商失敗

現在的假 `lkai` 依請求的種類（升級等級、Release Notes）決定回答與退出碼，同一種請求的主要與 fallback 兩次分不出來。新增三個只由測試設定的環境變數：

- `FAKE_LKAI_FAIL_PROVIDER`：`--provider` 等於這個值的請求，不印 stdout，以 `FAKE_LKAI_FAIL_EXIT` 結束。
- `FAKE_LKAI_FAIL_EXIT`：預設 1。
- `FAKE_LKAI_FAIL_STDERR`：這種請求寫到 stderr 的文字（加 LF），預設不寫。

其他供應商的請求照現在的規則回答；引數照現在的方式記錄（`lkai-<種類>-<n>.args`），測試以 `--provider` 的值分辨每次嘗試。要讓 fallback 也失敗時，沿用現有的 `FAKE_LKAI_BUMP_EXIT`、`FAKE_LKAI_NOTES_EXIT`。

之後的補充（2026-12-09 第二輪審查）：現有的 `FAKE_LKAI_SIGNAL_PARENT` 在每個請求都送訊號，啟用 fallback 時訊號總是在主要那一次到達，測不到「訊號在 fallback 那一次到達」。新增 `FAKE_LKAI_SIGNAL_PROVIDER`：設定時只有 `--provider` 等於它的請求才送訊號，沒有設定時和現在相同（tasks 6.1）。假的 `lkai` 仍只以 `--provider` 與請求種類分辨嘗試；行為要依「供應商加模型」或「第幾個請求」而不同時（例如同一家供應商、不同模型的 fallback 要能主要失敗而 fallback 回答，或要寫「補建加升版共六次嘗試」的測試），改成比對 `--provider` 加 `--model`、讓斷言接受起始序號，不在現在的兩層優先順序（先 `FAKE_LKAI_FAIL_*`、再依種類）上再疊第三層。這個觸發條件也寫在假的 `lkai` 檔頭。

## Implementation Contract

**行為**

- 沒有設定 fallback：和現在完全相同，報告沒有 fallback 的三行。
- 只設定兩個 fallback 變數中的一個：在「解析供應商與模型」失敗，訊息寫出 `LKAI_RELEASE_FALLBACK_PROVIDER` 與 `LKAI_RELEASE_FALLBACK_MODEL`，沒有送出任何 AI 請求；報告的「失敗的步驟」是「解析供應商與模型」。
- fallback 和主要的組合相同：寫一行警告，這次不使用 fallback，報告沒有 fallback 的三行。
- 啟用 fallback，主要供應商成功（0）：只送一次，結果和現在相同；報告有「fallback 供應商」「fallback 模型」，沒有「改用 fallback 的請求」。
- 啟用 fallback，主要供應商以 0、2 以外的退出碼結束：印出主要的 stderr（包在 stop-commands 之間）、寫警告、以同一個 prompt 檔與選項送 fallback、印出 fallback 的 stderr；這個請求的結果是 fallback 的結果。fallback 成功時照常往下走；失敗時這次執行失敗，訊息寫出兩組供應商與模型。
- 啟用 fallback，主要供應商以 2 結束：不送 fallback，照現在失敗。
- dry run 與正式發版的 fallback 行為相同。

**介面**

- 環境變數：`LKAI_RELEASE_FALLBACK_PROVIDER`、`LKAI_RELEASE_FALLBACK_MODEL`（`release.sh` 讀）；`LKAI_CODEX_ACCESS_TOKEN`（`lkai` 讀，`release.sh` 不讀、不印、不放進引數）。
- `release.sh` 檔頭的環境變數清單與流程第 1 步的說明加上 fallback；報告的各行加上「fallback 供應商」「fallback 模型」「改用 fallback 的請求」。
- `ask_lkai <prompt 檔> <輸出檔> [選項…]`：簽名不變，回傳最後一次嘗試的退出碼；改用 fallback 時另寫 `<輸出檔>.fallback.err`。
- `release.yml` 的「發版」step：`env` 加上上述三行；上方的註解說明 fallback 的 variables 與 Codex 的 token。
- 假的 `lkai`：新增 `FAKE_LKAI_FAIL_PROVIDER`、`FAKE_LKAI_FAIL_EXIT`、`FAKE_LKAI_FAIL_STDERR`，以及只讓一種請求失敗的 `FAKE_LKAI_FAIL_KIND`（tasks 5.3）、只讓一個供應商的請求送訊號的 `FAKE_LKAI_SIGNAL_PROVIDER`（tasks 6.1）；每次請求另外記錄引數的個數（tasks 5.4，`fake-common.sh` 的記錄檔清單跟著加）。檔頭的環境變數清單跟著加。

**失敗模式**

- Codex 的 token 沒有設定、已到期或 5 分鐘內到期：fallback 以 64 失敗，stderr 有 `lkai` 的訊息（到期時含到期時間），這次執行失敗，結果等同沒有 fallback。
- Codex 額度用完、端點被封鎖、模型不可用：fallback 以 1 失敗，同上。
- 不認得的 fallback 供應商：主要供應商成功時不會發現；主要失敗、改用 fallback 時 `lkai` 以 64 拒絕，這次執行失敗。
- 所有失敗都在寫入 remote 之前（三個請求都在「修改版號」之前），repo 的狀態和現在的「Failed AI request」相同。

**驗收**

- `bash .github/scripts/release/tests/run-tests.sh` 全部通過，新增的測試涵蓋：fallback 的解析表（兩個都沒有、兩個都有、只有一個、和主要相同）、主要以 1、64 與其他 0、2 以外的退出碼（例如 70，tasks 6.2）失敗時改用 fallback 並成功發版、主要以 2 結束時不重送、fallback 也失敗時執行失敗且訊息寫出兩組、每個請求各自先送主要、補建 Release 的請求也會改用 fallback、警告的位置與內容、報告與 job summary 的三行、`LKAI_CODEX_ACCESS_TOKEN` 不出現在引數與任何輸出中、值含 LF 的 fallback 設定在警告與報告中只佔一行而且交給 `lkai` 時仍是一個引數、主要與 fallback 的供應商與模型含 LF 時警告、報告與兩組都失敗的失敗訊息都只佔一行（tasks 6.2、7.1）、訊號在 fallback 那一次嘗試期間到達時補印 fallback 的 stderr 而且報告與 job summary 寫出改用 fallback 的請求與失敗的步驟（tasks 6.2、7.1）、前一個請求改用 fallback 而下一個請求的主要供應商以 2 結束（失敗訊息只寫主要的一組）、`release.yml` 的「發版」step 在 push 與手動觸發時傳入的值（四個 secret 都檢查，Codex 的 secret 只出現在這個 step）。
- macOS 內建的 `/bin/bash`（3.2）執行 `run-tests.sh` 也通過；`actionlint` 與 `shellcheck -x -s bash` 沒有錯誤。
- 本機試跑（真的 `lkai`，會產生 OpenAI API 的費用）：不設定 `LKAI_ANTHROPIC_API_KEY`，讓主要的 `anthropic / claude-opus-5-5` 以 64 失敗，fallback 設為 `openai / gpt-6-luna`，`LKAI_OPENAI_API_KEY` 取自 Keychain 的 `lkai-openai-api-key`；`release.sh` 以 0 結束，警告出現兩次（升級等級、Release Notes），報告的「改用 fallback 的請求」列出這兩步，Release Notes 不是空的，輸出不含金鑰。原本 fallback 設為 `codex / gpt-6.2-astra`，2026-12-08 第一次試跑時 Codex 額度用完；使用者 2026-12-09 決定不等額度恢復，改用 OpenAI。重送、警告與報告的流程和供應商無關，所以 OpenAI 驗證得到；Codex 與 `gpt-6.2-astra` 在本 repo 的 runner 上能不能呼叫、能不能回答，改由合併後第一次改用 fallback 的發版確認（Migration Plan 第 2 步；合併時 Anthropic 仍沒有額度的話就是合併那次）。合併那次的 prompt `<diff>` 是空的（見 Risks 中處理 diff 的那一條），那次確認不到處理不是空的 `<diff>`。
- 合併後第一次發版（Migration Plan）：job summary 的「改用 fallback 的請求」與實際情況相符，Release 已建立。

**範圍**

- 範圍內：`release.sh` 的 fallback 解析、`ask_lkai` 的重送、警告、失敗訊息與報告；`release.yml` 的 env 與註解；假的 `lkai` 與 `test-release.sh`；`docs/releasing.md`、`docs/adding-a-provider.md`、`README.md`、`AGENTS.md` 的說明；release-automation spec。
- 範圍外：Non-Goals 所列各項；`lkai` 與所有 Swift 原始碼；`run-tests.sh`（現有的清除規則已涵蓋新的變數）；`ci.yml`；setup action；prompt 的內容。

## Risks / Trade-offs

- [公開 repo 使用 ChatGPT 登入的 token，違反 Codex 對 CI 的要求，OpenAI 可能修改或封鎖端點] → 使用者 2026-12-08 已知並接受；被封鎖時 fallback 失敗，結果等同沒有 fallback。
- [token 代表使用者的 ChatGPT 帳號，範圍比 API 金鑰大] → 只傳給「發版」step；release workflow 不由 PR 觸發；GitHub 在 log 中遮蔽 secret 的值。`release.sh` 的子行程（`git`、`gh`、重新建置時的 `swift build`）和現在的 Anthropic 金鑰一樣看得到這個環境變數。最後一個 AI 請求之後已經用不到任何 AI 憑證，但要在那之後清掉，`release.sh` 就得知道憑證的變數名稱，和「`release.sh` 不維護供應商清單」衝突，所以現在不改；`Package.swift` 加入 build plugin 或 macro 依賴，或 AI 請求之後新增會執行第三方程式的步驟時，再評估以名稱的樣式清掉（比照 `run-tests.sh` 的 `clear_test_environment`）。
- [token 最多約 10 天到期] → 到期前 5 分鐘起 `lkai` 以 64 拒絕，stderr 寫出到期時間；`docs/releasing.md` 寫明更新指令。到期期間主要供應商失敗的話，發版照現在失敗，更新 token 後以 `workflow_dispatch` 重跑。主要供應商長期正常時用不到 fallback，真的需要的那天 token 多半已經過期，所以實際的流程是「發版失敗 → 更新 secret → 手動重跑」，不是自動接手；`docs/releasing.md` 3.5 寫明這個預期。
- [和使用者自己使用 Codex 共用方案額度] → 額度用完時 fallback 以 1 失敗；只有主要失敗時才會用到。Anthropic 的額度補足之前，每次發版都會改用 Codex，每次都有警告；這段期間的打算由使用者決定：補足 Anthropic 的額度，或依 `docs/releasing.md` 3.5 把 codex 設成主要供應商。
- [`gpt-6.2-astra` 能不能處理最大 200,000 bytes 的 diff 沒有驗證] → 200,000 bytes 的 diff 估計約 5 萬到 7 萬個 token（估計，依英文與程式碼平均每個 token 3～4 bytes 推算，沒有實測）；本機試跑改用 OpenAI 之後沒有驗證這一項。合併後的第一次發版也驗證不到：prompt 的 `<diff>` 只放 `Sources/`、`Package.swift`、`Package.resolved` 與 `action.yml` 的變更（`make-prompt.sh`；release-automation「Change data in prompts」），這個 change 一個都沒改，而前一個 tag `0.3.0` 就是合併前的 `HEAD`，所以那次的 `<diff>` 是空的（2026-12-10 實測：合併前的 `HEAD` 就是 `0.3.0`，`git diff 0.3.0 -- Sources Package.swift Package.resolved action.yml | wc -c` 比較工作樹是 0，`git status --short -- Sources Package.swift Package.resolved action.yml` 沒有輸出；tasks 4.1 記的「約 131 KB」是整個工作樹的 diff，不是 prompt 的 `<diff>`）。這一項留給之後第一次 `<diff>` 不是空的、而且改用 fallback 的發版，記下結果與耗時（`docs/releasing.md` 6.1、`docs/adding-a-provider.md` 第 7 章）；超過上限時服務回報錯誤，fallback 失敗，發版不改任何東西，改 `LKAI_RELEASE_FALLBACK_MODEL` 後重跑即可。
- [改用 fallback 時耗時增加] → 額度不足這種情況主要供應商約 1 秒內失敗（Context），只多一次 fallback 的時間；Codex 一個請求的耗時沒有在本 repo 量過（估計和 Anthropic 的 20 秒左右同一個數量級），以第一次改用 Codex 的 run 的步驟時間確認（本機試跑改用 OpenAI，量不到 Codex 的耗時）；第一次改用 fallback 的就是合併那次時，`<diff>` 是空的，量到的是小輸入的耗時，所以記耗時時註明那次 `<diff>` 是不是空的，`<diff>` 大的時候的耗時留到上一條的那次發版。最壞情況是主要供應商連線後一直沒有資料，每次嘗試等滿 `--timeout 180` 的閒置逾時：三個請求 × 兩次 × 180 秒 = 18 分鐘（估計，`--timeout` 是閒置逾時，不是總時間上限），加上 Setup lkai 約 1.5 分鐘與重新建置，仍在 `timeout-minutes: 30` 之內，所以不調整。
- [主要與 fallback 的規則在 naver 與本 repo 各寫一份] → 兩份都只有幾十行；規則分歧或出現第三個呼叫端時，再評估收進 `lkai`（決策「fallback 在 ask_lkai 內完成，lkai 不改」）。這個觸發條件與子行程看得到 token 的觸發條件，也寫進 `docs/releasing.md` 5.2 與 `docs/adding-a-provider.md` 第 7 章（tasks 6.4、6.5）：這份 design 封存後權威最低，之後改 `release.sh` 的人只讀手冊。

## Migration Plan

1. 合併前，使用者在登入 Codex 的電腦執行 `codex` 讓它更新 `~/.codex/auth.json`，再到 LKAIKit 的資料夾設定 secret 與 variables：

   ```bash
   jq -r .tokens.access_token ~/.codex/auth.json | gh secret set LKAI_CODEX_ACCESS_TOKEN
   gh variable set LKAI_RELEASE_FALLBACK_PROVIDER --body codex
   gh variable set LKAI_RELEASE_FALLBACK_MODEL --body gpt-6.2-astra
   ```

   合併前的 `release.sh` 不讀這三個值，先設定沒有影響。token 從發出起最多約 10 天就到期，審查期間拉長時，合併當天先在登入 Codex 的電腦執行 `codex`，再重跑上面的 `gh secret set`。
2. 合併：這個 change 改了 `.github/` 與 `docs/releasing.md`，push 到 `main` 會觸發發版，計畫是升版（`0.3.0` 已有 tag 與 Release）。Anthropic 仍沒有額度時，判斷升級等級與撰寫 Release Notes 都會改用 Codex；確認 job summary 的「改用 fallback 的請求」列出這兩步、log 有兩行警告、新版號的 Release 已建立。本機試跑改用 OpenAI（tasks 4.1），這次發版是 Codex 與 `gpt-6.2-astra` 在本 repo 的 runner 上的第一次實際呼叫；prompt 的 `<diff>` 是空的（只有 commit 標題與變更統計），處理不是空的 `<diff>` 留給之後（Risks）；那時 Codex 額度仍用完的話，發版以 1 失敗、不改任何東西，額度恢復後以手動觸發重跑。確認的項目與確認後要更新的文件列在 `docs/releasing.md` 第 6 章。想在正式發版前先看 Codex 的升級等級與 Release Notes 時（可選）：合併前 `gh workflow disable release.yml`，合併後 `gh workflow enable release.yml`，先以 `gh workflow run release.yml -f dry_run=true` 試跑，再以 `gh workflow run release.yml` 正式發版；代價是多兩個 Codex 請求與幾個手動步驟。
3. 回復：刪除兩個 variables（`gh variable delete LKAI_RELEASE_FALLBACK_PROVIDER`、`gh variable delete LKAI_RELEASE_FALLBACK_MODEL`）就回到只用主要供應商，不必還原程式；不再需要時另外刪除 secret。
