//
//  ConsumerCase.swift
//  LKAIKitConsumer
//
//  Created by Leo Ho on 2027/1/3.
//

/// 從標準輸入讀到的一個情境；替身伺服器以模型名稱決定要回應什麼
struct ConsumerCase: Decodable {

    // MARK: - Properties

    /// 供應商，值和 Swift 的 target 名稱去掉 `LKAI` 後的小寫相同，例如 `anthropic`
    let provider: String

    /// 憑證的種類，`apiKey` 或 `accessToken`
    let credential: String

    /// 明顯是假的憑證
    let key: String

    /// 模型名稱，同時是情境的名稱
    let model: String

    /// 呼叫方式：`stream`、`invoke`，或收到第一段文字就取消的 `cancel`
    let operation: String
}
