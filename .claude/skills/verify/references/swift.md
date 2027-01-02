# Swift 函式庫

`swift-consumer/` 是最小的使用者程式：只依賴 `LKAIKit` 這個 product、只 `import LKAIKit`，所以也會抓到「App 需要的東西沒有公開」。執行時複製到 `.build/verify/swift-consumer/` 再建置，引用目前工作區的套件。

- **怎麼連到替身**：在傳給 client 的 `URLSession` 安裝 `MockURLProtocol`，這是 App 也能用的公開做法。
- **檢查什麼**：每個情境比對 `scripts/scenarios.py` 中該情境的 `expect` 列出的欄位（文字、結束原因、錯誤種類與附帶的資料等；段數與用量只有部分情境列出），成功時另外比對回答的模型。和 Kotlin 版比對同一份預期結果，兩邊都符合就是一致。
- **取消**：收到第一段文字後取消，確認呼叫端停止、替身看到連線中斷。
- **遮蔽**：錯誤帶的文字，以及印出 client 與錯誤時，都沒有假金鑰。

公開 API 有新增或改名時，先改 `swift-consumer/Sources/LKAIKitConsumer/main.swift` 用到它，兩版都有的功能也要改 Kotlin 的使用者程式。在 macOS 執行，沒有開 iOS 模擬器。
