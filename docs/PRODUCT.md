# 產品原則

這份文件說明 LKAIKit 為誰而做、取捨時什麼優先，以及什麼不收進套件。要不要加功能、供應商或平台時先看這裡。和 spec、手冊（`adding-a-provider.md`、`releasing.md`、`kotlin/README.md`）或 SECURITY.md 不同時，以它們為準，並修正這份文件；公開 API 怎麼設計見 [DESIGN.md](DESIGN.md)，安全的取捨見 [SECURITY.md](SECURITY.md)。

## 給誰用、解決什麼問題

LKAIKit 給 Leo Ho 個人專案的開發使用：

- **iOS、macOS App**：Swift 版的 library。
- **Android 與 Kotlin Multiplatform 專案**：Kotlin 版。
- **CI/CD**：`lkai` 命令列工具，不給 App 使用。

沒有它時，每個 App 都要自己寫各家的請求、串流解析與錯誤分類，換供應商時再改一次。有了它，App 只面對一組對話介面，換供應商時只改建立 client 的地方與模型名稱。

目前支援 Anthropic、OpenAI 與 Google Gemini；專案定位是整合多家供應商，不限於這三家，新增的條件見「什麼值得加」。共用的介面一開始就對照三家 API 的實際格式設計，因為只照一家設計，接下一家時就得改動公開型別、影響所有 App。

依據：[config.yaml](spectra/config.yaml) 的專案定位與使用方式、[add-chat-abstraction-anthropic](spectra/changes/archive/2026-11-22-add-chat-abstraction-anthropic/design.md)「共用型別依三家 API 的實際格式設計」。

## 取捨的順序

兩個做法都合理時，選符合左邊的那一個：

| 優先 | 讓步 | 已經這樣決定的例子 |
| --- | --- | --- |
| 換供應商時 App 不必改寫 | 完整提供單一供應商的功能 | 不為一家的格式修改共用型別；只有一家有的設定放在那家的 client |
| App 能預期時間、費用與由誰回答 | 套件自動幫忙處理 | 不自動重試；拒答備援預設關閉，因為它可能換模型並改變費率 |
| 少保存使用者的對話 | 沿用供應商的預設值 | OpenAI 與 Gemini 預設要求不保存回應，App 可以自己開啟 |
| 讓服務決定模型支不支援 | 套件先擋下或換成相近的值 | 不支援的 effort 照原樣送出，App 收到服務的說明 |

依據：add-chat-abstraction-anthropic 的「錯誤以 LKAIError 統一分類並標示可否重試」與「Anthropic 的拒答備援由 App 在建立 client 時選擇開啟」、[add-openai-provider](spectra/changes/archive/2026-11-22-02-add-openai-provider/design.md)「回應保存由 App 在建立 client 時選擇，預設不保存」、[add-chat-effort](spectra/changes/archive/2026-12-06-add-chat-effort/design.md)「不支援的等級照原樣送出，由服務拒絕」。

## 套件與 App 的界線

**套件負責把一次對話正確地送出與收回，App 負責決定什麼時候送、送給誰、失敗後怎麼辦。** 憑證、連線、資料保存與模型回答各由誰負責，見 [SECURITY.md](SECURITY.md) 的「套件與 App 各負責什麼」。

以下刻意不收進套件：

- **挑選供應商，或失敗時改用另一家**：App 自己建立 client。現在的 App 一次只用一家；要做時先改 package-distribution spec 的依賴方向。
- **自動重試**：套件只用 `isRetryable` 告訴 App 重試有沒有可能成功。
- **取得、保存與換新憑證**：App 傳入憑證，過期前自己換新。
- **自訂端點**：只連到各家的官方網址。
- **取樣參數**（`temperature` 等）：一律用 API 的預設值，因為 Anthropic 新版 API 會拒絕它們。
- **精確計費**：token 用量只供觀察與粗估。

附件、工具呼叫與結構化輸出是還沒做，不是決定不做。它們會改變共用的對話介面，要另開 change 修改 chat-client spec；附件與工具呼叫還要先在 SECURITY.md 寫明誰檢查檔案與參數。

依據：add-chat-abstraction-anthropic 的 Non-Goals 與「跨供應商組裝邏輯暫不提供」、[adding-a-provider.md](adding-a-provider.md) 第 3 章、[add-anthropic-access-token](spectra/changes/archive/2026-12-27-add-anthropic-access-token/design.md)。

## 什麼值得加

新功能要同時符合：

1. **不影響沒有用到它的 App**：它們的請求內容與費用都不變。例如沒有指定 effort 時，不送任何 effort 設定。
2. **行為查證過**：先看官方文件，文件沒寫清楚就實測。文件和實際回應不同時，以實際回應為準。
3. **兩版都想過**：Swift 與 Kotlin 版一起做，或在 proposal 寫明另一版為什麼不跟。

只有一家供應商有的功能，以及新的 library product、平台或組裝層，等到有專案要用時才加：之後再加不會破壞既有的 App，太早公開就成了要維護的承諾。

新的供應商要三項都成立才加：使用者自己的專案要用、有公開文件的官方 API、憑證不必經常手動更新。缺少任何一項就不加，即使它是主流的供應商。

依據：[config.yaml](spectra/config.yaml) 的 design 規則、[adding-a-provider.md](adding-a-provider.md) 第 2、3 章、[kotlin/README.md](../kotlin/README.md) 的「和 Swift 版同步」、[add-swift-package-foundation](spectra/changes/archive/2026-11-21-add-swift-package-foundation/design.md)「對外只提供 LKAIKit 一個 library product」、[add-android-library](spectra/changes/archive/2026-12-22-add-android-library/design.md) 的 Non-Goals。供應商的條件，以及只有一家有的功能何時加，是使用者 2027-01-02 的決定。
