# `lkai`

執行的是 `swift build -c release --product lkai` 建出來、沒有改過的 `lkai`，和發版流程用的相同。

- **怎麼連到替身**：`lkai` 沒有可以換網址的選項，這是刻意的（`docs/SECURITY.md`）。檢查以 `DYLD_INSERT_LIBRARIES` 載入 `lkai-redirect/redirect.m`，把送往官方網址的請求改送到本機。它只在 `.build/verify/` 編譯，不屬於 `Package.swift` 的任何 target，不會進到發佈的產物。
- **檢查什麼**：
  - 每個情境以 `--stream` 與一次輸出各跑一次，比對結束碼、stdout 與 stderr 的全文；訊息從 String Catalog 讀出，改文案不用改檢查。
  - `--stream` 真的邊收邊印：替身等 `lkai` 印出第一段之後，才送第二段。
  - 中途按 Ctrl-C 時連線會中斷；`--timeout` 到了會放棄。
  - 輸出沒有假金鑰；金鑰只在該放的標頭；每次只送一個請求。
  - 版號、說明、輸入錯誤、提示詞檔案、輸出語言與 Anthropic 的 access token。
- **不檢查**：寫到 stdout 失敗的情形，由 `LKAICommandProcessTests` 涵蓋。

## 自己操作

改了選項或輸出時，直接執行你改的那個用法，看它印出什麼、替身收到什麼請求：

```bash
.claude/skills/verify/scripts/verify.sh try --provider openai --model truncated.1 --prompt 哈囉 --stream
```

- 模型名稱決定替身的回應，格式是 `<情境>.<任意文字>`，情境的名稱見 `scripts/scenarios.py` 的 `SCENARIOS`。
- 三家的環境變數已經填好假金鑰，不用給 `--apiKey`。

## 全部的情境都失敗，而且是 `Operation not permitted`

重導沒有生效，請求被擋在本機（沒有送到真的 API）。通常是 macOS 更新後 `URLSession` 改了內部的方法，依 `redirect.m` 的註解換成新的方法。
