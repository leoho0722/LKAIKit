# 公開 API 的設計原則

LKAIKit 沒有畫面，這份文件寫的是 App 開發者看得到的介面怎麼設計。新增或修改兩版的公開 API 時先看這裡。和 spec、手冊（`adding-a-provider.md`、`releasing.md`、`kotlin/README.md`）或 SECURITY.md 不同時，以它們為準，並修正這份文件；要不要做某個功能見 [PRODUCT.md](PRODUCT.md)，新增供應商的細節見 [adding-a-provider.md](adding-a-provider.md)，Kotlin 的寫法見 [kotlin/README.md](../kotlin/README.md) 的「開發規範」。

## 兩版：意義相同，寫法照各自的語言

- **要相同的**：送給供應商的請求、事件的順序、錯誤的種類與能不能重試、用量的算法。
- **照語言慣例的**：名稱的寫法、取消的傳遞方式、串流的型別。例如取消時，Swift 的串流沒有錯誤就結束、`invoke` 丟出 `cancelled`，Kotlin 一律原樣傳遞 `CancellationException`；Swift 呼叫 `stream(_:)` 就送出請求，Kotlin 收集時才送出。
- **衝突時**：語言慣例優先於兩版寫法一致，但不能因此讓同一個服務錯誤在兩版有不同的意義。刻意不同的地方記在 kotlin/README.md 的「和 Swift 版刻意不同的地方」，那裡和 proposal 都沒有寫明的差異就是缺陷。

依據：[add-android-library](spectra/changes/archive/2026-12-22-add-android-library/design.md) 的 Goals 與「串流是冷的 Flow，取消照 Kotlin 慣例傳遞」、[REVIEW.md](../REVIEW.md) 的「兩版行為不同」。

## 命名：看名稱就知道屬於誰

共用的型別以 `LKAI` 開頭，供應商的型別以 `LK<供應商>` 開頭。App 只用一個 `import LKAIKit`，所有供應商的名稱都在同一個空間，撞名要到 App 使用時才會編譯失敗，所以不為了名稱簡短而省略前綴。完整規則見 [config.yaml](spectra/config.yaml) 的命名規則。

依據：[add-swift-package-foundation](spectra/changes/archive/2026-11-21-add-swift-package-foundation/design.md)「非供應商型別以 LKAI 開頭，供應商型別以 LK 加供應商名開頭」。

## 設定放在哪裡

- **各家都有的概念，而且每次請求可能不同**：放進共用的請求。各家都允許省略時是選填，沒給就不送，例如 `effort`；有一家必填時就是必填，套件不藏預設值，例如 `maxOutputTokens`。
- **只有部分供應商有的設定**：放在那家 client 的建立方式。會改變費用、模型或資料保存的，預設關閉。例如拒答備援與回應保存。
- **用錯會出事的選擇，讓呼叫端明白寫出來**：API 金鑰與 access token 用不同的建立方式，不從內容猜，因為供應商改格式時會無聲送錯。

依據：[add-chat-effort](spectra/changes/archive/2026-12-06-add-chat-effort/design.md)「effort 是 LKAIChatRequest 的選填欄位」、[add-chat-abstraction-anthropic](spectra/changes/archive/2026-11-22-add-chat-abstraction-anthropic/design.md)「共用型別依三家 API 的實際格式設計」與「Anthropic 的拒答備援由 App 在建立 client 時選擇開啟」、[add-anthropic-access-token](spectra/changes/archive/2026-12-27-add-anthropic-access-token/design.md)「以建立方式區分憑證種類，不看憑證的開頭文字」。

## 錯誤：依 App 接下來該做什麼分類

- **種類代表處理方式**：暫時被限速和額度用完是兩種錯誤，因為前者稍後再試可能成功，後者要等額度恢復或處理帳務。
- **只有一家能以代碼或欄位辨識時，不新增共用的種類**：沿用現有種類並帶上服務的說明。靠比對說明文字分類，服務改字就會失效。
- **說明和細節分開**：錯誤的說明是固定的文字；服務的原文放在欄位，因為它可能引用對話內容，由 App 決定要不要記錄或顯示。

依據：add-chat-abstraction-anthropic 的「錯誤以 LKAIError 統一分類並標示可否重試」與「錯誤說明以 String Catalog 提供英文與正體中文」、[adding-a-provider.md](adding-a-provider.md) 第 7 章中輸入超過 context window 與服務拒絕 effort 的兩項。

## 串流：只有確定完成才算完成

- **串流是基礎**：供應商只實作串流，一次取得完整回答的 `invoke` 由串流彙整。這樣解析只寫一份，也比較不會逾時。
- **正常完成時剛好交出一次結束事件**：不認得的事件略過，讓供應商可以新增事件；不認得的結束原因與提早中斷則以錯誤結束，不當成完整的回答。
- **連線的設定屬於 App**：逾時由 App 傳入的 `URLSession` 或 Ktor engine 決定，套件不另外設定。

依據：[chat-client spec](spectra/specs/chat-client/spec.md)、[kotlin-chat-client spec](spectra/specs/kotlin-chat-client/spec.md)，以及 add-chat-abstraction-anthropic 的「同時提供串流與非串流呼叫，非串流預設由串流彙整」。

## 相依套件：不讓 App 承擔不必要的依賴

- **Swift 版的 library 不依賴任何外部套件**，系統框架做得到的自己寫。只有 `lkai` 使用 swift-argument-parser。
- **Kotlin 版只用 JetBrains 官方的基礎函式庫**，補上標準函式庫沒有的 coroutine、串流 HTTP 與 JSON。Ktor engine 由 App 選擇，套件不帶。
- **衝突時**：寧可在套件裡多寫一點程式，也不為了寫得短而增加執行期依賴或編譯器 plugin。

依據：[package-distribution spec](spectra/specs/package-distribution/spec.md)「Library free of external package dependencies」、[kotlin-library spec](spectra/specs/kotlin-library/spec.md)「Kotlin library runtime dependencies」、add-android-library 的「依賴範圍」與「JSON 以 kotlinx-serialization-json 的 JsonElement 組出與解析，不用編譯器 plugin」。

## 破壞性變更：先留餘地，真的要改就從版號看得出來

- **公開之前先想之後怎麼加**：預期會增加的種類，一開始就讓 App 必須處理未知的值；新欄位一律有預設值。Kotlin 的固定值集合（`LKAIFinishReason`、`LKAIEffort`）是例外：照慣例用 `enum class`，新增值時升 MINOR。各語言的寫法見 config.yaml 的「API 演進規則」與 kotlin/README.md 的「開發規範」。
- **共用型別的修改自成一個 change**：不夾在新增供應商的 change 裡，因為它影響每一個 App。
- **0.x 期間，破壞性變更升 MINOR，其他升 PATCH**，App 才能只自動取得不破壞的更新。Kotlin 版提高取用端的最低需求也算破壞。
- **`1.0.0` 之前直接改，不留過渡期**：Release Notes 寫明 App 要怎麼改。
- **`1.0.0` 之後先標示棄用，下一個 MAJOR 才移除**：App 有時間在升級 MAJOR 之前改完。
- **`1.0.0` 代表公開介面穩定，由人決定**，不由發版流程自動升上去。

依據：[config.yaml](spectra/config.yaml) 的 API 演進規則、[add-release-automation](spectra/changes/archive/2026-11-24-02-add-release-automation/design.md)「1.0.0 之前 major 只升 MINOR、minor 與 patch 升 PATCH」、[kotlin/README.md](../kotlin/README.md) 的「自動發佈怎麼運作」。過渡期的規則是使用者 2027-01-02 的決定。
