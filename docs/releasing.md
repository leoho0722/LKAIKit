# 發版操作手冊

合併到 `main` 之後，GitHub Actions 的 release workflow（`.github/workflows/release.yml`）會判斷要不要發版、算出版號、請 AI 撰寫 Release Notes，並建立版號 commit、tag 與 GitHub Release。這份手冊整理怎麼觸發、試跑、切換供應商與模型、失敗時怎麼接手，以及需要知道的限制。

這裡講的是 Swift 版。Kotlin 版（`kotlin/`）由另一個 workflow（`.github/workflows/kotlin-release.yml`）自動發佈到 Maven Central，說明在 `kotlin/README.md` 的「發佈」。兩個流程共用的邏輯在 `.github/scripts/release/release-lib.sh`（呼叫 `lkai` 與 fallback、報告、AI 文字的保護、版本 tag 的判斷），由 `release.sh` 與 `kotlin-release.sh` 載入；供應商、模型與 fallback 的設定（3.5）兩版共用。

## 1. 怎麼使用這份手冊

- **什麼時候讀**：修改發版流程的 change 開始前；以及要手動觸發、試跑、切換供應商與模型，或發版失敗、發錯版的時候。
- **權威順序**：
  - 系統的行為以 `docs/spectra/specs/release-automation/spec.md` 為準（tag 與版號的關係見 `docs/spectra/specs/package-distribution/spec.md`）。這份手冊是操作方式；和 spec 不同時，修正這份手冊。
  - 封存的 design（`docs/spectra/changes/archive/`）只記錄當時的決定；和這份手冊不同時，以這份手冊為準。
- **什麼時候更新**：修改 release-automation spec、`.github/workflows/release.yml` 或 `.github/scripts/release/` 的 change，封存前都要檢查並更新這份手冊。
- **來源**：本手冊由 `02-add-release-automation` 建立；fallback 供應商（3.5）由 `add-release-fallback-provider` 加上；和 Kotlin 版共用的部分由 `automate-kotlin-release` 加上；Anthropic 改用 Workload Identity Federation（3.5）由 `release-workload-identity-federation` 加上。

## 2. 發版怎麼運作

- **觸發**：push 到 `main`，或手動的 `workflow_dispatch`（見 3.1）。
- **模式**：
  - 正式發版（release）：會建立 commit、tag 與 Release。push 觸發時一律是這個模式。
  - 試跑（dry run）：只印出計畫與 Release Notes，不修改檔案、不建立 commit 與 tag、不推送、不建立 Release。只有手動觸發並把 `dry_run` 設成 `true`，或在本機執行 script 時才是這個模式。
- **計畫**：`release.sh` 讀 `HEAD` 的 `LKAIKitInfo.version`（`Sources/LKAICore/LKAIKitInfo.swift`），再依 tag 決定下列三種之一：
  - 沒有可發佈的變更（`nothing-to-release`）：這個版號的 tag 已經存在，而且 tag 之後沒有新的 commit，或只有不發版的檔案（見 3.1）的變更。以 0 結束，不發版；手動觸發時也一樣。
  - 升版（`version-bump`）：這個版號的 tag 已經存在，tag 之後有會發版的檔案（見 3.1）的變更。AI 回答升級等級，script 算出新版號，修改 `LKAIKitInfo.version`，commit、打 tag、推送，再建立 Release。
  - 照原樣發佈（`release-as-is`）：這個版號還沒有 tag。不問 AI 升級等級，不建立 commit，直接在 `HEAD` 打這個版號的 tag、只推 tag，再建立 Release。第一次發版與人工指定版號都是這一種。
- **步驟**：報告的「失敗的步驟」就是下列名稱之一：

  | 順序 | 步驟 | 做什麼 |
  | --- | --- | --- |
  | 1 | 解析供應商與模型 | 依 3.5 的優先順序決定供應商與模型；也決定 fallback 的供應商與模型（兩個都沒有設定時不啟用，只設一個時失敗，和主要的完全相同時這次不使用，見 3.5）；會用到 `anthropic` 時，檢查換取 access token 的識別碼與權限都在 |
  | 2 | 讀取版號 | 讀 `HEAD` 的版號，列出版本 tag；版號格式不對、有比目前版號更大的 tag、列不出 tag、版本 tag 沒有指向 commit，或判斷祖先時 git 出錯時失敗 |
  | 3 | 檢查 Release | 目前版號的 tag 已存在時，以 `gh release list` 確認它有沒有 Release |
  | 4 | 補建 Release | 那個 tag 沒有 Release 時，撰寫它的 Release Notes 並建立（試跑只撰寫、不建立）；找不到補建的上一版（版本 tag 沒有指向 commit，或判斷祖先時 git 出錯）時也在這一步失敗 |
  | 5 | 判斷升級等級 | 升版時請 AI 回答 `major`、`minor` 或 `patch` |
  | 6 | 撰寫 Release Notes | 請 AI 撰寫這次的 Release Notes；試跑到這裡結束 |
  | 7 | 修改版號 | 升版時修改 `LKAIKitInfo.version` |
  | 8 | 重新建置 | 升版時重新建置 `lkai`，確認它印出的版號是新版號 |
  | 9 | 建立 commit 與 tag | 升版時 commit 版號檔並打 tag；照原樣發佈時只打 tag |
  | 10 | 推送 | 升版時以一次 atomic push 推 commit 與 tag；照原樣發佈時只推 tag |
  | 11 | 建立 Release | 以 `--verify-tag` 建立這個版號的 Release |

  所有可能失敗的檢查（AI 的回答、修改版號、重新建置）都在寫入 remote 之前。
- **AI 請求與費用**：照原樣發佈一次（Release Notes）；升版兩次（升級等級、Release Notes）；補建 Release 再多一次，所以補建加升版時最多三次。每次的輸入是 commit 標題、變更統計，加上 200,000 bytes 以內的程式碼 diff（只含 `Sources/`、`Package.swift`、`Package.resolved` 與 `action.yml` 的變更，範圍內沒有改這四個路徑時是空的；超過時省略 diff，並在 prompt 中說明）。啟用 fallback（見 3.5）時，每個請求都先送主要供應商；主要供應商沒有回答時改用 fallback 重送一次（規則見 3.5），所以每個請求最多多一次嘗試，補建加升版時最多六次嘗試。實際用量以供應商後台為準。
- **不會循環**：release workflow 以 `GITHUB_TOKEN` 推送版號 commit 與 tag，`GITHUB_TOKEN` 觸發的事件不會再開新的 workflow run，所以不會再觸發自己。

## 3. 一般操作

### 3.1 觸發

- **push 到 `main`**：這次 push 改到至少一個會發版的檔案時自動執行；只改了不發版的檔案時不執行。
  - 會發版的檔案（這份手冊只在這裡列出清單，其他章節引用這裡）是組成 Swift Package、`lkai` 與 setup action 的檔案：
    - `Sources/` 底下的檔案。
    - repo 根目錄的 `Package.swift`、`Package.resolved`、`action.yml`。
  - 其他檔案都是不發版的檔案，例如 `docs/`（包含這份手冊）、`.github/`、`Tests/`、`kotlin/`，以及根目錄的 `README.md`、`CLAUDE.md`、`AGENTS.md`。只改了它們的合併不發版，改動留在 `main`，下一次發版時才算進變更資料。
  - Kotlin 版（`kotlin/`）有自己的版號與發佈方式（見 `kotlin/README.md`），任何變更都不影響 Swift 版號。其他檔案觸發的發版也不把 Kotlin 版算進去：`make-prompt.sh` 給 AI 的 `<commits>` 不含只改 `kotlin/` 的 commit、`<stat>` 不含 `kotlin/` 的檔案（`<diff>` 本來就只有會發版的檔案），兩份範本也說明 Kotlin 版不屬於這次發版的公開介面，commit 標題裡描述 Kotlin 版的部分不影響升級等級、不寫進 Release Notes。
  - 會發版的檔案寫在 `release.yml` 的 `paths`（決定要不要開 runner）與 `release.sh` 的 `release_relevant_patterns`（決定要不要發版），兩份清單相同。手動觸發不經過 `paths`，但 `release.sh` 用同一份清單判斷，所以目前版號的 tag 之後只有不發版的檔案的變更時，手動觸發也以「沒有可發佈的變更」結束。要再加路徑時見 5.2。
  - 改了 `release.yml` 或發版 script 的合併也不發版，所以不會立刻執行到新的寫法；想先確認時以 `dry_run` 手動試跑。
- **手動（`workflow_dispatch`）**：用來在失敗之後重跑，或試跑。這個 workflow 合併進預設分支之後才能使用（GitHub 只在 workflow 檔案已經在預設分支上時才會收到這個事件）。一律從 `main` 觸發（預設就是）：job 取的都是 `main` 最新的 commit，而從其他分支觸發時，Anthropic 會拒絕換發 access token（見 3.5）。
  - GitHub 網頁：Actions → Release → Run workflow，填 `provider`、`model` 與 `dry_run`。
  - 命令列：

    ```bash
    # 重跑一次正式發版
    gh workflow run release.yml

    # 試跑
    gh workflow run release.yml -f dry_run=true

    # 本次改用其他供應商與模型（兩個都要給）；可以同時試跑
    gh workflow run release.yml -f provider=openai -f model=<模型> -f dry_run=true
    ```
- **排隊**：能發版的 run（push，以及不是試跑的手動觸發）一次只執行一個，新的 run 不取消執行中的 run；等待中的 run 會被更新的 run 取代，沒有關係，因為每個 run 都處理 job 開始時 `main` 最新的 commit。試跑用另一組排隊，不會取代等待中的正式 run。

### 3.2 版號怎麼決定

- 版號只有一個來源：`LKAIKitInfo.version`，格式 `MAJOR.MINOR.PATCH`，tag 與 Release 的標題都是同一個字串，沒有 `v` 前綴。
- 版本 tag 只有名稱符合 `MAJOR.MINOR.PATCH` 的 tag。Kotlin 版的 `kmp-<版號>` tag（見 `kotlin/README.md`）不是版本 tag：`release.sh` 找上一版與檢查有沒有更大的 tag 時都略過它，它的版號比較大也不會失敗。
- 升版時 AI 只回答 `major`、`minor` 或 `patch`（回答不是這三個字之一時，這次執行失敗，不會發出奇怪的版號）。`major` 指破壞公開介面的變更，`minor` 指向下相容的新增，`patch` 指其他變更；公開介面包含 `LKAIKit` library 的公開宣告、`lkai` 的命令列介面，以及 setup action 的輸入與輸出。
- 新版號由 script 計算：

  | 目前版號 | AI 的回答 | 新版號 |
  | --- | --- | --- |
  | `0.Y.Z` | `major` | `0.(Y+1).0` |
  | `0.Y.Z` | `minor` 或 `patch` | `0.Y.(Z+1)` |
  | `X.Y.Z`（`X` 至少是 1） | 照一般的 SemVer | 照一般的 SemVer |
- 1.0.0 代表公開介面穩定，由人決定：升版的計算永遠不會到 1.0.0，要發 1.0.0 時依 3.3 指定版號。
- 0.x 期間，`.upToNextMinor(from:)` 引用的 App 只會自動拿到不破壞的更新（`major` 升 MINOR，其他升 PATCH）。

### 3.3 指定版號

- 開一個 PR，把 `LKAIKitInfo.version` 改成想要的版號，條件是這個版號還沒有 tag，而且比所有版本 tag 都大。例如要發 `1.0.0`。
- 合併後，因為這個版號沒有 tag，計畫是照原樣發佈：不問 AI 升級等級、不建立 commit，直接在合併後的 `HEAD` 打這個 tag；AI 只撰寫 Release Notes，範圍是 `HEAD` 的祖先中最高的版本 tag 到 `HEAD`。
- 版號比現有的某個 tag 小時，這次執行會在「讀取版號」失敗，訊息寫出最高的 tag。版號和現有的 tag 相同時，視為那個版號已經發佈：tag 之後有會發版的檔案（見 3.1）的變更就升版，否則沒有可發佈的變更。
- `LKAIKitInfo.swift` 中宣告版號的那一行必須維持原本的寫法（`public static let version: String = "<版號>"`，整個檔案剛好一行）；寫法改變時 `release.sh` 會在「讀取版號」失敗，PR 的 CI 也會先失敗。

### 3.4 試跑（dry run）

試跑會印出計畫與 Release Notes，不改任何東西；但會送出 AI 請求，**會花費用**。

- **GitHub 上**：以 3.1 的 `dry_run` 輸入執行。結果在這次 run 的 job summary 與 log。
- **本機**：
  - 前置條件：
    - `PATH` 上有 `lkai`。例如先建置，再把 `--show-bin-path` 的資料夾加進 `PATH`。
    - 設定所選供應商的金鑰環境變數，例如 `LKAI_ANTHROPIC_API_KEY`（名稱見 [README.md](../README.md) 的「支援的供應商」）。本機不換取 access token，所以 Anthropic 也用 API 金鑰。不要把金鑰寫在命令列引數或檔案裡。
    - `gh` 已登入（`gh auth status`）。版號已經有 tag 時，script 會執行 `gh release list`；沒有登入時，會在「檢查 Release」失敗。
    - 在 repo 的根目錄執行。
  - 本機看的是目前的 `HEAD` 與本機的 tag，不是 GitHub 上的狀態。執行前先切到最新的 `main` 並取回 tag（`git fetch --tags`）。工作目錄中還沒有 commit 的修改不會被讀到，也不會被改。
  - 指令：

    ```bash
    swift build -c release --product lkai
    export PATH="$(swift build -c release --product lkai --show-bin-path):$PATH"
    gh auth status
    bash .github/scripts/release/release.sh
    ```

    不設定 `LKAI_RELEASE_DRY_RUN`（或設成 `true`）就是試跑。要指定本次的供應商與模型時，另外設定 `LKAI_RELEASE_PROVIDER` 與 `LKAI_RELEASE_MODEL`。
  - 本機把 `LKAI_RELEASE_DRY_RUN` 設成 `false` 會被拒絕：正式發版只在 GitHub Actions 中執行。其他不認得的值（例如 `TRUE`、`1`）也會被拒絕，訊息寫出那個值。
  - **試跑 fallback**：另外設定環境變數 `LKAI_RELEASE_FALLBACK_PROVIDER` 與 `LKAI_RELEASE_FALLBACK_MODEL`（兩個都要設定，規則見 3.5），並設定 fallback 供應商的憑證。不要把金鑰寫在命令列引數或檔案裡。fallback 只在主要供應商沒有回答時才會用到，所以要看到 fallback 的行為，要讓主要供應商失敗，例如不設定它的金鑰（`lkai` 以 64 拒絕）：

    ```bash
    # 主要的 anthropic 因為沒有金鑰而失敗，每個請求都改用 openai 重送一次
    unset LKAI_ANTHROPIC_API_KEY
    export LKAI_RELEASE_FALLBACK_PROVIDER=openai
    export LKAI_RELEASE_FALLBACK_MODEL=gpt-6-luna
    export LKAI_OPENAI_API_KEY="$(security find-generic-password -s lkai-openai-api-key -w)"
    bash .github/scripts/release/release.sh
    ```

    改用 fallback 的請求會花 fallback 供應商的費用；報告的「改用 fallback 的請求」列出改用 fallback 的步驟（見 3.6）。試跑結束後關掉那個 shell，免得金鑰留在環境變數裡。

### 3.5 切換供應商與模型

- **選擇的優先順序**（由 `release.sh` 決定）：
  - 供應商：本次的輸入 → repository 的預設值 → `anthropic`。
  - 模型：本次指定了供應商時，只看本次的模型；否則本次的模型 → repository 的預設模型 → 兩個預設值都沒有設定時用 `claude-opus-5-5`。
  - 找不到模型時，在送出請求之前失敗（步驟「解析供應商與模型」），訊息寫出 `LKAI_RELEASE_MODEL` 與 `LKAI_RELEASE_DEFAULT_MODEL`。所以只設定預設供應商、沒有設定預設模型時會失敗；手動觸發時指定了 `provider`，也一定要同時指定 `model`。
  - script 不檢查供應商的值，也不檢查金鑰，原樣交給 `lkai`（例外是在 GitHub Actions 中用到 `anthropic` 時，先檢查換取 access token 的設定，見下面的「Anthropic 的憑證」）；不認得的供應商或缺少金鑰時，`lkai` 在送出請求前就拒絕，這次執行失敗，還沒有改任何東西。啟用 fallback 時，這樣的請求改用 fallback 重送，兩次都失敗才算失敗（見下面的「fallback」）。
- **改 repository 的預設值**（push 觸發的正式發版用這組）：

  ```bash
  gh variable set LKAI_RELEASE_DEFAULT_PROVIDER --body openai
  gh variable set LKAI_RELEASE_DEFAULT_MODEL --body <模型>

  # 改回預設（anthropic 與 claude-opus-5-5）
  gh variable delete LKAI_RELEASE_DEFAULT_PROVIDER
  gh variable delete LKAI_RELEASE_DEFAULT_MODEL
  ```
- **供應商與憑證**：`--provider` 的值要是 `lkai` 認得的值。每個供應商在 workflow 中用到的 repository secret（環境變數同名）：

  | `--provider` 的值 | repository secret | 內容 |
  | --- | --- | --- |
  | `anthropic` | `ANTHROPIC_FEDERATION_RULE_ID`、`ANTHROPIC_ORGANIZATION_ID` | 換取短期 access token 的識別碼，不是金鑰 |
  | `openai` | `LKAI_OPENAI_API_KEY` | API 金鑰 |
  | `google` | `LKAI_GEMINI_API_KEY` | API 金鑰 |

  用到的供應商要先有對應的 secret，secret 與 variables 都由 owner 自己設定。`gh secret set` 從標準輸入讀值，不要把值放在命令列引數：

  ```bash
  # 互動式輸入，不會顯示
  gh secret set LKAI_OPENAI_API_KEY
  # 或從剪貼簿（macOS）
  pbpaste | gh secret set LKAI_OPENAI_API_KEY
  ```
- **Anthropic 的憑證：Workload Identity Federation**：GitHub Actions 中不存 Anthropic 的 API 金鑰。每次以 `anthropic` 執行 `lkai` 之前，`release-lib.sh` 向 GitHub 取得這個 job 的 OIDC token，換成 Anthropic 的短期 access token，以 `LKAI_ANTHROPIC_ACCESS_TOKEN` 只交給那一次 `lkai`。兩版的發版共用同一條規則與同樣的兩個 secret。
  - **為什麼每次各換一次**：access token 最長 600 秒，而且不超過 GitHub token 剩餘時間（約 5 分鐘）的兩倍；`--timeout 180` 是閒置逾時、不是總時間，所以一個 token 不保證撐得過全部的請求。GitHub token 只能換一次，所以每次都重新取得，換發也不重試。
  - **設定**（owner 在 Claude Console 的 [Workload identity](https://platform.claude.com/keys/workload-identity) 做一次；欄位的說明見官方文件 [Use WIF with GitHub Actions](https://platform.claude.com/docs/en/manage-claude/wif-providers/github-actions)）：
    1. 建立 issuer：URL 是 `https://token.actions.githubusercontent.com`，金鑰以 discovery 取得。
    2. 建立 service account，只加進發版用的那一個 workspace。
    3. 建立 federation rule：

       | 欄位 | 值 |
       | --- | --- |
       | audience | `https://api.anthropic.com` |
       | subject | 下面指令印出的完整字串，結尾不加 `*` |
       | scope | `workspace:developer` |
       | 壽命 | 600 秒 |
       | workspace | 只啟用一個。啟用多個時換發要另外送 workspace 的識別碼，script 沒有送，會被拒絕 |

       ```bash
       gh api repos/leoho0722/LKAIKit --jq '"repo:\(.owner.login)@\(.owner.id)/\(.name)@\(.id):ref:refs/heads/main"'
       ```

    4. 設定兩個 secret，值在規則與組織的頁面上：

       ```bash
       gh secret set ANTHROPIC_FEDERATION_RULE_ID   # <規則的識別碼，fdrl_ 開頭>
       gh secret set ANTHROPIC_ORGANIZATION_ID      # <組織的識別碼，UUID>
       ```

  - **規則一定要限定這個 repo 的 `main`**：repo 是公開的，只寫 repo 而不限分支時，fork 的 PR 觸發的執行也可能符合規則、換到 token。所以 subject 要完全比對，不可以為了測試放寬成其他分支。代價是換發只有在 `main` 上才測得到：改了換發的程式之後，合併後以 `dry_run` 手動觸發確認。
  - **識別碼不寫進公開的地方**：規則、組織與 service account 的識別碼不寫進檔案、commit、issue 或 PR，只以 secret 引用。
  - **換發失敗時不改用 fallback**：多半是設定錯誤，改用 fallback 會讓它一直沒有人發現。失敗時 `main` 與 tag 都沒有改變，處理方式見 4.1。換到 token 之後 `lkai` 的失敗照 fallback 的規則。
- **fallback：主要供應商沒有回答時改用另一組重送**：啟用之後，三個 AI 請求（補建 Release 的 Release Notes、判斷升級等級、撰寫 Release Notes）在主要供應商沒有回答時，各自改用 fallback 重送一次，讓發版在主要供應商額度不足、被限速或服務異常時仍能完成。fallback 由兩個 repository variables 設定，沒有內建的預設值；沒有設定時不啟用，行為和沒有這個功能時相同。
  - **設定與停用**（`release.yml` 把兩個 variables 原樣傳給 `release.sh`；`workflow_dispatch` 沒有 fallback 的輸入，手動觸發也用這兩個 variables）：

    ```bash
    # 設定（另外要有 fallback 供應商的 repository secret，例如 LKAI_OPENAI_API_KEY）
    gh variable set LKAI_RELEASE_FALLBACK_PROVIDER --body openai
    gh variable set LKAI_RELEASE_FALLBACK_MODEL --body gpt-6-luna

    # 停用，不必改程式
    gh variable delete LKAI_RELEASE_FALLBACK_PROVIDER
    gh variable delete LKAI_RELEASE_FALLBACK_MODEL
    ```

    兩個 variables 要一起設定、一起刪除，只有一個有值時發版會失敗（見下面的「解析」）。本 repo 目前有沒有啟用、用哪一組，以 `gh variable list` 為準，文件不另外記錄。
  - **解析**（步驟「解析供應商與模型」，在送出任何 AI 請求之前）：

    | `LKAI_RELEASE_FALLBACK_PROVIDER` | `LKAI_RELEASE_FALLBACK_MODEL` | 結果 |
    | --- | --- | --- |
    | 沒有設定或空字串 | 沒有設定或空字串 | 不啟用，行為和沒有這個功能時相同 |
    | 有值 | 有值，和主要的供應商與模型不完全相同 | 啟用（供應商相同、模型不同時也啟用） |
    | 有值 | 有值，和主要的供應商與模型完全相同 | 這次不使用 fallback（重送同一組沒有意義），寫一行警告，不失敗；報告沒有 fallback 的行 |
    | 只有其中一個有值 | | 在送出任何 AI 請求之前失敗，訊息是「fallback 的設定不完整：LKAI_RELEASE_FALLBACK_PROVIDER 與 LKAI_RELEASE_FALLBACK_MODEL 要兩個都設定，或兩個都不設定」，失敗的步驟是「解析供應商與模型」 |

    值不檢查，原樣交給 `lkai`。不認得的 fallback 供應商，在主要供應商成功時不會被發現；要等主要供應商失敗、改用 fallback 時，才由 `lkai` 以 64 拒絕。
  - **什麼時候重送**：每個請求都先送主要供應商，即使前面的請求已經改用過 fallback。主要的 `lkai` 以 0、2 以外的退出碼結束，而且啟用了 fallback 時，`release.sh` 先印出主要的 `lkai` 的 stderr，再寫一行警告（見 3.6），再以同一個 prompt 與同樣的選項改用 fallback 送一次。第二次的結果就是這個請求的結果，不再試第三次。dry run 與正式發版相同。退出碼的意義：
    - 0：成功，只送一次。
    - 1：服務錯誤，包含額度不足、速率限制、服務過載與逾時，以及拒答、請求被服務拒絕（例如模型不存在）與金鑰無效：重送。拒答、請求被拒絕與金鑰無效也改用 fallback，是明確的決定：換一家可能願意處理那段 diff，金鑰無效也只影響主要的那一家；代價是多一個請求。
    - 64：輸入錯誤，例如主要供應商的金鑰沒有設定（GitHub Actions 中的 `anthropic` 除外，缺少換發的設定時在第一步就失敗）：重送。真正的命令列錯誤在 fallback 也會以 64 失敗，只多花一次本機的檢查。
    - 2：模型已經作答，只是結束原因不是 completed：不重送，照原規則失敗。目前是這兩種：輸出被截斷（達到 `--max-output-tokens`）與超過模型的上下文上限（cli-chat：結束原因不是 completed 都是 2；`LKAIFinishReason` 增加 case 時範圍跟著變，見 5.2）。
  - **警告的意思**：警告只代表「主要供應商沒有回答」，不一定是額度或服務的問題；原因要看警告之前主要供應商的 stderr。
  - **不重送的情況**：退出碼 2（目前是輸出被截斷、超過上下文上限）；`lkai` 以 0 結束，但升級等級的回答不是 `major`、`minor`、`patch`，或 Release Notes 是空的（回答內容的問題，換一家通常也一樣）；在 GitHub Actions 中換取 Anthropic 的 access token 失敗（`lkai` 還沒執行）。這些都照 4.1 的規則失敗，報告沒有改用 fallback 的那一步。
- **新增一家供應商**：`lkai` 要先支援它（見 `docs/adding-a-provider.md`）。發版這邊要改的有五處：`release.yml` 的 `env` 加上這家的 secret、`kotlin-release.yml` 的 `prepare` job 加上同一行（測試是 `test-kotlin-release.sh`）、release-automation spec 中列出 secret 的那一句、`.github/scripts/release/tests/test-release.sh` 的 `test_release_workflow_maps_the_fallback_variables_and_the_credentials` 與 `test_release_workflow_passes_the_credentials_only_to_the_release_step`（前者逐一斷言「發版」step 的 secret 對應，後者確認每個憑證只傳給那個 step，都要加上新的名稱），以及 GitHub 上的 repository secret；不論要當主要供應商或 fallback 用，都需要這五處。不打算用在本 repo 的發版時可以不改這五處，但要在供應商表註明這家沒有接上本 repo 的發版、沒有對應的 repository secret。
- 供應商與模型的變數（`LKAI_RELEASE_PROVIDER`、`LKAI_RELEASE_MODEL`、`LKAI_RELEASE_DEFAULT_PROVIDER`、`LKAI_RELEASE_DEFAULT_MODEL`，以及 fallback 的 `LKAI_RELEASE_FALLBACK_PROVIDER`、`LKAI_RELEASE_FALLBACK_MODEL`）都原樣傳進 `release.sh`，workflow 不組合也不給預設值。

### 3.6 看報告

模式選定之後，每次執行（沒有可發佈的變更、試跑、發佈成功、失敗）都會印出一份報告，並附加到這次 run 的 job summary（Actions 的 run 頁面）。每一行是「名稱：值」（job summary 中每行前面多一個「- 」成為清單），不知道的行不印：

| 行 | 內容 |
| --- | --- |
| 模式 | `release` 或 `dry-run` |
| 供應商、模型 | 主要的供應商與模型；實際作答的請求看「改用 fallback 的請求」（那些請求用的是 fallback 的組合） |
| fallback 供應商、fallback 模型 | 啟用 fallback 時才印，失敗的報告也會印；沒有設定，或和主要的相同而這次不使用（見 3.5）時不印 |
| 改用 fallback 的請求 | 有請求改用 fallback 時才印：那些請求的步驟（第 2 章步驟表的名稱），依發生順序以「、」串接，例如「判斷升級等級、撰寫 Release Notes」或「補建 Release」。請求改用 fallback 之後即使 fallback 也失敗，也會列出 |
| 計畫 | `nothing-to-release`、`version-bump` 或 `release-as-is` |
| 升級等級 | 升版時 AI 回答的 `major`、`minor` 或 `patch` |
| 上一版、新版號 | 照原樣發佈而且沒有上一版時，上一版寫「（無）」；沒有可發佈的變更時兩行都不印 |
| 補建的 Release | 這次補建（試跑時是「將會補建」）的 Release 的 tag |
| 失敗的步驟 | 失敗時才有，名稱見第 2 章的步驟表 |

- 沒有可發佈的變更時，各行之後有一行「沒有可發佈的變更。」。
- 以 0 結束的報告，在各行之後依序接「補建的 Release Notes（<tag>）：」與補建的文字（有補建時），以及「Release Notes：」與這次的 Release Notes（有的話）。失敗的報告沒有 Release Notes。
- job log 中，AI 的文字（Release Notes、被拒絕的回答，以及 `lkai` 的 stderr）前後各有一行 `::stop-commands::<token>` 與 `::<token>::`：這是為了讓 GitHub 不去執行文字裡可能出現的 workflow command，不是錯誤。job summary 不加這兩行。`lkai` 的 stderr 整段都包起來（模型拒答時，裡面有模型寫的拒答文字），所以缺少金鑰、逾時這類一般的錯誤旁邊也會看到這兩行；`lkai` 的訊息不會成為 annotation，而且要等 `lkai` 結束才印出。失敗的原因看 `release.sh` 自己寫的 `::error::` 那一行與報告的「失敗的步驟」。本機執行時照原樣印出，不加這兩行。
- fallback 的警告有兩種，都是 `release.sh` 自己寫的一行（寫到 stderr，不影響退出碼）。在 GitHub Actions 中以 `::warning::` 開頭，成為 run 頁面上的 annotation；本機以 `Warning: ` 開頭。值裡的 CR、LF 顯示成 `<CR>`、`<LF>`，所以警告只有一行：
  - 改用 fallback 重送：`<步驟>：主要供應商 <供應商> / <模型> 失敗（退出碼 <N>），改用 fallback <供應商> / <模型> 重送`，每個改用 fallback 的請求一行。位置在主要的 `lkai` 的 stderr 之後、fallback 的 `lkai` 的 stderr（有的話）之前，在 stop-commands 區塊之外（放在區塊裡的話，GitHub 不會把它當成 annotation）；主要的 `lkai` stderr 包在一組標記之間。`lkai` 成功時不寫 stderr，所以 fallback 成功時，警告之後通常沒有另一段 stderr，也沒有第二組標記；只有 fallback 有 stderr 時（失敗，或輸出被截斷），才接在警告之後、包在另一組標記之間。
  - 和主要的相同：`fallback 的供應商與模型和主要的相同（<供應商> / <模型>），這次不使用 fallback`。在步驟「解析供應商與模型」寫出，這次執行沒有 fallback，報告沒有 fallback 的行。
- 模式還沒選定就失敗時（例如 `LKAI_RELEASE_DRY_RUN` 的值不認得）沒有報告，只有錯誤訊息。

## 4. 失敗與回退

### 4.1 各種失敗時怎麼接手

先看 job summary 的「失敗的步驟」與 log 中的錯誤訊息（`::error::` 開頭），再依下表處理。

| 失敗的步驟 | repo 的狀態 | 接手的方式 |
| --- | --- | --- |
| 解析供應商與模型、讀取版號、檢查 Release、判斷升級等級、撰寫 Release Notes、修改版號、重新建置、建立 commit 與 tag（這次沒有補建時） | 沒有任何改變 | 修正原因（例如補上金鑰、改正版號）後以 `workflow_dispatch` 重跑，或等下一次會觸發的合併（見 3.1） |
| 補建 Release 成功之後，上一列的任一步失敗 | 多了補建的 Release，其他沒有改變 | 同上；下一次執行不會再補建 |
| 補建 Release | 沒有任何改變（那個 tag 還是沒有 Release） | 下一次執行會再試一次；一直失敗時見 4.2 |
| 推送 | remote 沒有任何改變（補建的 Release 除外）：atomic push 讓 commit 與 tag 一起成功或一起失敗，被拒絕通常是 `main` 在執行期間有新的 commit，例如另一次合併，或 Kotlin 版的發版推送了版號 commit | 下一個等待中的 run 會處理最新的 `main`；中間的 push 只改了不發版的檔案（見 3.1，包含 Kotlin 版的版號 commit）、沒有等待中的 run 時，以 `workflow_dispatch` 重跑 |
| 建立 Release | 升版時 remote 多了版號 commit 與 tag，照原樣發佈時多了 tag；沒有 Release。SwiftPM 只看 tag，App 不受影響 | 下一次執行會先補建這個 Release；一直失敗時見 4.2 |

- 除了最後一列，失敗時 remote 的 `main` 與 tag 都沒有動，重跑是安全的；最後一列重跑時，會先補建那個 Release，再照常判斷之後的計畫。
- AI 請求失敗（最後一次嘗試的 `lkai` 以非 0 結束，包含逾時、輸出被截斷、不認得的供應商、缺少金鑰）、AI 的升級等級回答不是三個字之一，或 Release Notes 是空的，都算這一步失敗，stderr 會保留每一次嘗試的 `lkai` 的訊息（在 GitHub Actions 中包在標記之間，見 3.6）。
- **換取 Anthropic 的 access token 失敗**（只在 GitHub Actions 中發生）：這次執行停在換發失敗的那個 AI 請求，那次的 `lkai` 沒有執行，也不改用 fallback。repo 的狀態同上表：`main` 與 tag 都沒有改變，先前已經補建的 Release 會保留。依訊息處理，再以 `workflow_dispatch` 從 `main` 重跑：

  | 訊息 | 處理 |
  | --- | --- |
  | 缺少環境變數（步驟「解析供應商與模型」） | 訊息列出缺少的名稱。`ANTHROPIC_*` 依 3.5 設定 secret；`ACTIONS_ID_TOKEN_REQUEST_*` 表示 job 沒有 `id-token: write` |
  | 識別碼的格式不對（步驟「解析供應商與模型」） | 重新設定那個 secret，不要多貼空白、換行或引號 |
  | 無法取得 GitHub 的 OIDC token | 先確認 job 的權限；沒有問題時是 GitHub 暫時故障，直接重跑 |
  | 401 | 回應不寫原因，要到 Claude Console 的 [authentication history](https://platform.claude.com/keys/workload-identity?tab=history) 查。常見的是從 `main` 以外的分支觸發、repo 改名或轉移後 subject 不同，規則或 service account 被停用，或 service account 不在那個 workspace。那裡沒有紀錄時，檢查兩個識別碼是不是填錯 |
  | 其他狀態碼 | 回應印在訊息後面：400 直接寫出請求的哪裡不對，不會留下紀錄；429 或 5xx 稍後重跑 |
  | 無法連上 | 重跑 |

  換發成功、`lkai` 卻失敗時，照一般的 AI 請求失敗處理，啟用 fallback 時會重送。和憑證有關的有兩種訊息：`You don't have permission to use this service.` 要檢查規則的 scope 是不是 `workspace:developer`；`The AI service did not accept the access token.` 是 token 過期或被撤銷，重跑會換新的。
- **fallback 也失敗**：啟用 fallback 時，主要供應商沒有回答的請求會改用 fallback 重送一次（規則見 3.5）；兩次都失敗時，這次執行失敗，repo 的狀態和沒有 fallback 時的 AI 請求失敗相同（上表：判斷升級等級、撰寫 Release Notes 失敗時是第一列，補建 Release 成功之後是第二列；補建 Release 的請求失敗時是第三列）。
  - **怎麼看**：
    - `::error::` 那一行寫出兩組，例如「lkai 的升級等級請求失敗（供應商 anthropic，模型 claude-opus-5-5；fallback 供應商 openai，模型 gpt-6-luna 也失敗）」。
    - stderr 有兩段 `lkai` 的訊息，各自包在標記之間：第一段是主要供應商的，第二段是 fallback 的，兩段中間是改用 fallback 的 `::warning::` 那一行（見 3.6）。
    - job summary 的「改用 fallback 的請求」列出已經改用 fallback 的步驟，包含這個失敗的請求。
  - **接手**：依兩段 stderr 分別處理；兩邊中任何一邊恢復，重跑通常就會成功。處理之後以 `workflow_dispatch` 重跑（失敗都在寫入 remote 之前，重跑是安全的）：
    - 主要供應商的原因（例如額度不足、金鑰沒有設定）：補額度或設定金鑰。
    - fallback 的原因（例如金鑰沒有設定、額度用完、模型不可用）：設定金鑰或補額度；或把 fallback 的模型改成可用的（`LKAI_RELEASE_FALLBACK_MODEL`）；不需要 fallback 時依 3.5 刪除兩個 variables。
    - fallback 的輸出被截斷或超過上下文上限（退出碼 2）：和主要供應商的退出碼 2 一樣，見 5.2。
- **不重送的失敗**：3.5 的「不重送的情況」（輸出被截斷或超過上下文上限、升級等級的回答不合格、Release Notes 是空的），即使啟用了 fallback 也不重送，照上面的規則失敗：log 沒有改用 fallback 的警告，報告的「改用 fallback 的請求」沒有那一步，stderr 只有主要供應商那一次的訊息。處理方式和沒有 fallback 時相同（例如輸出被截斷時調整 `--max-output-tokens`，見 5.2）。
- **fallback 的設定只設了一個**：這次執行在「解析供應商與模型」失敗，沒有送出任何 AI 請求，訊息寫出 `LKAI_RELEASE_FALLBACK_PROVIDER` 與 `LKAI_RELEASE_FALLBACK_MODEL`。把另一個變數補上，或兩個都刪除（3.5），再以 `workflow_dispatch` 重跑。
- 版本 tag 沒有指向 commit（例如指向 tree），或列不出 tag（`git tag --list` 失敗）時，在「讀取版號」失敗；補建 Release 時找上一版遇到這種 tag，失敗的步驟是「補建 Release」。修正那個 tag 後重跑。
- 被拒絕的升級等級回答最多印出前 200 bytes；在 GitHub Actions 中，它包在 `::stop-commands::<token>` 與 `::<token>::` 之間。

### 4.2 補建 Release 一直失敗

某個 tag 沒有 Release，而補建一直失敗（例如 AI 拒絕處理那段 diff）時，之後每次執行都會停在「補建 Release」，不會發新版。啟用 fallback 時，AI 拒絕處理那段 diff 會先改用 fallback 再試一次（拒答也以 1 結束，規則見 3.5），兩邊都拒絕才會一直失敗。由 owner 手動為那個 tag 建立 Release 即可解除：

```bash
gh release create <tag> --verify-tag --title <tag> --notes "<說明>"
```

舊的 tag 少了 Release 時也手動建立：「檢查 Release」只檢查目前版號的 tag，而且只看最近 100 個 Release，不會補建更舊的。

### 4.3 發錯時怎麼退

例如 AI 判斷的升級等級不對，或發出了不該發的版號。

**要先擋住 release workflow，再刪 tag。** 刪掉 tag 之後，到修正版號的 PR 合併之前，`main` 上的版號仍是發錯的那一個，而且已經沒有 tag。這段期間只要有任何會觸發 release workflow 的合併（或手動觸發），就會照原樣把那個錯誤的版號再發一次。

1. 先停用 release workflow（見 4.4）：

   ```bash
   gh workflow disable release.yml
   ```

   停用只擋住之後的觸發，不保證已經在排隊或執行中的 run 會被取消。先用 `gh run list --workflow release.yml` 確認沒有這樣的 run；有的話，等它結束，或以 `gh run cancel <run id>` 取消，再繼續。

   不想停用時，也可以確認修正版號的 PR 就是下一個合併：PR 已經通過檢查、隨時可以合併，沒有別的 PR 會排在它前面，也沒有排隊中的 run，刪掉 tag 之後馬上合併它。這個做法只要中間出一點差錯，就會再發一次錯的版號，所以建議停用。
2. 刪除 Release 與 tag，再改版號：tag 還在時，比它小的版號會在「讀取版號」被擋下。

   ```bash
   gh release delete <tag> --cleanup-tag
   ```

   `--cleanup-tag` 會一併刪除 remote 的 tag。`gh release delete` 預設會詢問確認；加 `--yes` 可略過。
3. 開 PR，把 `LKAIKitInfo.version` 改成正確的版號（見 3.3；要比刪除之後最高的 tag 大），確認檢查都通過後合併。版號 commit 已經在 `main` 上，不需要 revert。
4. PR 合併之後，恢復 release workflow，並以 `workflow_dispatch` 觸發一次：

   ```bash
   gh workflow enable release.yml
   gh workflow run release.yml
   ```

   停用期間的合併不會觸發 release workflow，恢復時也不會補跑，所以要手動觸發一次。這次執行看到的版號是修正後的那一個，它沒有 tag，所以照原樣發佈。想先確認時，加 `-f dry_run=true` 試跑，再正式觸發。
5. 本機的舊 tag 要自己刪：`git tag -d <tag>`（或 `git fetch --prune --prune-tags`）。
6. 已經用 SwiftPM 解析過那個 tag 的 App，要重新解析套件版本（例如在 Xcode 執行 Reset Package Caches），否則仍會留著舊的解析結果。

只是 Release Notes 寫得不好、版號沒有錯時，不必退版，也不必停用 workflow，直接修改那個 Release 的內容：`gh release edit <tag> --notes-file <檔案>`。

### 4.4 停用與恢復

```bash
gh workflow disable release.yml
gh workflow enable release.yml
```

- 停用之後，push 不會再觸發它，所以停用期間合併的變更不會發版；恢復時不會補跑停用期間錯過的 push。恢復之後，以 `workflow_dispatch` 觸發一次，或等下一次會觸發的合併（見 3.1），都會處理 `main` 最新的 commit（每個 run 都處理最新的 `main`，停用期間合併的變更也包含在內）。
- 停用只擋住之後的觸發，不保證已經在排隊或執行中的 run 會被取消。停用之後用 `gh run list --workflow release.yml` 確認；有的話等它結束，或以 `gh run cancel <run id>` 取消。
- 發錯版要退版時，一定要先停用，見 4.3。

## 5. 需要知道的限制

### 5.1 `main` 加上 branch protection 之後

`main` 加上 branch protection 或 required status check 之後，`GITHUB_TOKEN` 直接推上 `main` 的版號 commit 會被拒絕：它沒有 CI 的結果。GitHub 的文件沒有寫明能不能讓 `GITHUB_TOKEN` 例外，這個 repo 也沒有實測過。處理方式：

1. 加保護之前，先在 sandbox repo 實測 `GITHUB_TOKEN` 能不能例外。
2. 不行時，改用 GitHub App 的 installation token 或 PAT，並把對應的對象加進 bypass。bypass 能加哪些對象以實測時 GitHub 提供的為準（官方 API 的描述目前列出 App、角色、team、deploy key 與使用者）：用 App 的 token 時加那個 App，用 PAT 時加 PAT 的擁有者或他的角色。
3. 不論哪一種，都要在 `release.yml` 的 checkout 以 `token:` 傳入，`git push` 才會用到它。
4. 改用這類 token 之後，版號 commit 的 push 會再觸發一次 release workflow，它會以「沒有可發佈的變更」結束。
5. `kotlin-release.yml` 也直接推上 `main`，同樣要處理；它的版號 commit 改到 `kotlin/gradle.properties`，改用其他 token 之後也會再觸發自己一次，並以沒有可發佈的變更結束。
6. 改用其他 token 是對 `release.yml` 與 `kotlin-release.yml` 的修改，要另開 change：同時更新 release-automation「Release workflow trigger」中只描述 `GITHUB_TOKEN` 的情境「A push by the release workflow itself」，並補上「以其他 token 推送時會再觸發一次，並以沒有可發佈的變更結束」的情境。

### 5.2 其他限制

- 以 `GITHUB_TOKEN` 建立的 Release 不會觸發其他 workflow。
- 新增組成 Swift Package、`lkai` 或 setup action 的檔案，而且不在會發版的檔案（見 3.1）之內時（例如 `Sources/` 以外的 plugin 資料夾），要加進清單，否則只改它的合併不會發版。一起修改：
  - spec：release-automation「Release-neutral files」的定義，以及它的兩張範例表（「changed files and whether the workflow runs」與「changed file and plan」）。
  - `release.yml` 的 `paths` 與 `release.sh` 的 `release_relevant_patterns`：兩處寫成同樣的清單，順序也相同。只有兩種形狀可以照抄：檔案的完整路徑（不以 `/` 開頭或結尾，不含 `//` 與 `.`、`..` 的路徑片段，也不含 `*`、`?`、`+`、`[`、`]`、`!`），以及以 `/**` 結尾的資料夾。資料夾一律寫成 `<資料夾>/**`：git 把資料夾名稱（例如 `Tests`）或以 `/` 結尾的路徑當成整個資料夾，GitHub 的 pattern 只比對名稱相同的檔案。其他形狀在 GitHub 與 git 的語意不同或沒有查證（例如 GitHub 的 `?` 是「前一個字元出現零或一次」，git 的 `?` 是任意一個字元），要另外換算 `release.sh` 的寫法，並擴充 `test-release.sh` 讀取 `paths` 的規則。
  - 這份手冊 3.1 的清單，以及 `make-prompt.sh` 的 `<diff>` 範圍（目前和會發版的檔案相同）。
  - `test-release.sh` 會讀出兩份清單直接比對，並確認內容就是目前的四條；只改了其中一處時測試會失敗。兩份清單中不放註解與空行，寫成同一行的清單（`paths: [...]`）或測試認不得的寫法時，測試也會失敗。
- 只有屬於另一個獨立發佈的產品的路徑（目前只有 `kotlin/`），才加進 `make-prompt.sh` 的 `change_pathspec` 排除，並在兩份 `prompts/*.md` 說明它不屬於這次發版；release-automation「Change data in prompts」與 `test-make-prompt.sh` 跟著改。文件、測試與 CI 這類不發版的檔案仍留在 AI 看到的變更資料中。
- 「檢查 Release」只看目前版號的 tag，而且只看最近 100 個 Release。Kotlin 版的 `kmp-<版號>` Release 也算在這 100 個之內：兩次 Swift 發版之間發佈了超過 100 個 Kotlin 版時，才會誤以為目前的 Swift 版號沒有 Release。反過來，Kotlin 版的檢查也一樣。建立 Release 失敗後，下一次會觸發的合併（見 3.1）剛好是人工指定版號的 PR（照原樣發佈）時，舊 tag 的 Release 不會再被補建，由 owner 手動建立（4.2）。
- 同一次執行最多建立兩個 Release：補建的那一個，以及這次發佈的版號。
- `release.sh` 依賴 `lkai` 的介面：它以 `lkai --provider <供應商> --model <模型> --prompt-file <檔案> --timeout 180` 送出請求（Release Notes 另加 `--max-output-tokens 8192`），並只看退出碼判斷成敗：0 是成功，其他都是失敗；另外啟用 fallback 時，退出碼 0、2 以外（1 是服務錯誤，包含拒答、請求被服務拒絕與金鑰無效；64 是輸入錯誤）的請求會改用 fallback 重送，2（目前是輸出被截斷與超過上下文上限；cli-chat：結束原因不是 completed 都是 2）不重送（規則見 3.5）。`lkai` 改了這些選項，或改了退出碼的意義（包括 `LKAIFinishReason` 增減 case：退出碼 2 的範圍跟著變）時，要一起檢查 `release-lib.sh` 的 `ask_lkai`、`run_lkai_attempt`、`ask_bump_level` 與 `ask_release_notes`：重送的判斷在 `ask_lkai`，選項在 `run_lkai_attempt` 與 `ask_release_notes`，兩版的發版都經過它們。bash 測試用的是假的 `lkai`，抓不到這種改變，要到下一次發版才會失敗；失敗時還沒有改任何東西（4.1 的第一列，或需要補建 Release 時的「補建 Release」那一列）。
- `--timeout 180`、`--max-output-tokens 8192` 與 diff 的上限 200,000 bytes 都是估計值，輸入比 `lkai` 的實際 API 測試大很多。逾時（`lkai` 以 1 結束）時，啟用 fallback 會改用 fallback（規則見 3.5），沒有啟用或 fallback 也失敗時這次執行失敗；輸出被截斷（以 2 結束）時不改用 fallback，這次執行失敗。兩種情況都不會發出不完整的 Release Notes。調整的地方：`--timeout` 在 `release-lib.sh` 的 `run_lkai_attempt`（主要供應商與 fallback 的每一次嘗試用同一個值），`--max-output-tokens` 在 `release-lib.sh` 的 `ask_release_notes`（撰寫與補建都經過它，Kotlin 版也是），diff 的上限是 `make-prompt.sh` 的預設值（讀 `LKAI_RELEASE_DIFF_LIMIT`，預設 200000；測試以它改小）。
- 啟用 fallback 時，最壞的耗時是估計值，不是實測：主要供應商連線後一直沒有資料，每次嘗試都等滿 `--timeout 180` 的閒置逾時（它是閒置逾時，不是總時間上限），三個請求 × 兩次 × 180 秒 = 18 分鐘，加上 Setup lkai 約 1.5 分鐘（實測：run 47517006367、47516276663、48060671264 的步驟時間約 65～94 秒）與升版時的重新建置，仍在 `timeout-minutes: 30` 之內，所以沒有調整。以 `anthropic` 送出的每次嘗試另外多兩個換取 access token 的請求，正常時各只要幾秒（估計，發版的 log 可以確認）。額度不足時主要供應商幾乎立刻失敗（實測：run 48060671264 的「發版」step 從開始到失敗約 1.3 秒，含組 prompt），多試一次 fallback 只多一次 fallback 的時間；fallback 一個請求要多久沒有在本 repo 量過。改了 `--timeout` 或 `timeout-minutes` 時，重新檢查這個估計。
- 延後處理的事項：`add-release-fallback-provider` 決定現在不做，各自的觸發條件成立時再評估。處理其中一件（或判斷不再需要）時，把 `docs/adding-a-provider.md` 第 7 章對應的那一列改成已解決。
  - **AI 憑證在最後一個 AI 請求之後仍在環境中**：Anthropic 不在這一項之內，它的 access token 只在執行 `lkai` 的期間匯出，取得 GitHub token 用的變數也不交給子行程。OpenAI 與 Gemini 的 API 金鑰以環境變數傳進「發版」step，三個 AI 請求結束之後，子行程（`git`、`gh`、重新建置時的 `swift build`）仍看得到。現在不清掉：
    - `lkai` 本身就在有憑證的環境執行，而同一批子行程也看得到有寫入權限的 `GH_TOKEN`，只清 AI 憑證減少的風險有限。這一句不能單獨當理由：`GH_TOKEN`（`github.token`）在 job 結束時就失效，API 金鑰長期有效，兩者不等價，所以到時的評估不只看這一句。
    - 要在最後一個 AI 請求之後清掉，有兩個候選做法（見下面的「到時的做法」），各有代價：做法（a）會讓 `release.sh` 知道憑證變數的命名樣式，和 `release.sh` 不維護供應商清單、原樣把供應商與金鑰交給 `lkai` 的做法衝突（見 3.5 與 `docs/adding-a-provider.md` 第 3 章）；做法（b）不需要供應商清單，但會連同 `LKAI_RELEASE_*` 一起清掉，也沒有實測。
    - **觸發條件**：
      - 依賴（包括升級既有的依賴與間接依賴）讓 `lkai` 的建置用到 build tool plugin 或 macro（`swift build` 會執行第三方程式），算觸發。這種程式在 Setup lkai step 也會執行，而 job 有 `id-token: write`，它可以自己向 GitHub 取得 token、換成 Anthropic 的 access token；下面的兩個候選做法都擋不住這一點，要改成在沒有這個權限的 job 建置。
      - 一般的 library 依賴不是這一條的觸發條件：它的程式連結進 `lkai`，在 AI 請求期間就在有憑證的行程裡執行，事後清除擋不住；那時要評估的是信不信任這個依賴本身。
      - 依賴的 `Package.swift` 在重新建置時也由 SwiftPM 編譯執行（macOS 上在 sandbox 內），它讀不讀得到環境變數，本 repo 沒有實測。
      - 在「發版」step 內、最後一個 AI 請求之前或之間新增會執行第三方程式的步驟：兩個候選做法都擋不住（那時憑證還在環境中），要另外評估。
      - 在最後一個 AI 請求之後新增會執行第三方程式的步驟，算觸發。
    - **到時的做法**：在最後一個 AI 請求之後清掉憑證。有兩個候選做法，到時再評估，現在不決定：
      - （a）比照 `.github/scripts/release/tests/run-tests.sh` 的 `clear_test_environment`：以樣式 `LKAI_<名稱>_API_KEY` 比對 `env` 列出的名稱再 `unset`。`LKAIChatProviderTests` 的 `apiKeyEnvironmentName_各供應商_符合命名樣式` 保證每家的名稱都符合；之後有名稱例外的供應商時，`release.sh` 也要加上那個名稱（同步的地方見 `docs/adding-a-provider.md` 第 3 章「供應商讀取憑證的環境變數」那一條）。
      - （b）在最後一個 AI 請求之後，清掉所有 `LKAI_` 開頭的環境變數：不需要供應商清單，新增供應商不必修改 `release.sh`。它也會清掉 `LKAI_RELEASE_*`：`release.sh` 在第一個步驟「解析供應商與模型」結束前就把它們讀進 shell 變數，`make-prompt.sh` 讀的 `LKAI_RELEASE_DIFF_LIMIT` 只在組 prompt 時用到，都在 AI 請求之前，所以目前不受影響；到時要再確認最後一個 AI 請求之後的步驟不讀這些環境變數。這是由程式與測試推論的做法，沒有實測。
  - **重送規則在兩個 repo 各寫一份**：重送規則在本 repo 的 `ask_lkai`（在 `release-lib.sh`，Swift 版與 Kotlin 版的發版共用這一份，不算兩個呼叫端）與 naver-blog-image-downloader 的 `run_lkai`（`.github/scripts/lkai-helpers.sh`；change `lkai-codex-fallback`，2026-12-05 封存）各寫一份，兩份都只有幾十行。
    - **基準**（判斷「分歧」的對照，出處是 `add-release-fallback-provider` 的 design）：
      - 目前兩邊相同的核心規則：退出碼 0、2 以外才重送；只重送一次；重送用同一個 prompt 與選項；每個請求先送主要。
      - 核心規則以外的差異不算分歧（例如設定來源、fallback 和主要相同時的處理）。
    - **觸發條件**：核心規則其中一項在任一邊改變，或出現第三個呼叫端。修改本 repo `ask_lkai` 的重送條件就是這種時機。
    - **到時的做法**：評估把重送規則收進 `lkai`；收進去時，bash 測試的假 `lkai`（`.github/scripts/release/tests/fakes/lkai` 的 `FAKE_LKAI_FAIL_*`）與重送的測試搬到 Swift 那一側。
