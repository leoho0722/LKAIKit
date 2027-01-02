//
//  ConsumerCase.swift
//  LKAIKitConsumer
//
//  Created by Leo Ho on 2027/1/3.
//

/// 從標準輸入讀到的一個情境；替身伺服器以模型名稱決定要回應什麼
struct ConsumerCase: Decodable {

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

/// 一個情境交出的結果，以一行 JSON 寫到標準輸出；欄位和 Kotlin 版的使用者程式相同
struct ConsumerResult: Encodable {

    let provider: String
    let credential: String
    let model: String
    let operation: String

    /// 收到的文字，依序接起來
    var text = ""

    /// 收到幾段文字
    var deltas = 0

    /// 結束原因
    var finish: String?

    /// 錯誤的種類
    var error: String?

    /// 錯誤帶的技術文字
    var detail: String?

    /// 供應商要求等待的秒數
    var retryAfter: Int?

    /// 錯誤帶的 HTTP 狀態碼
    var status: Int?

    /// 原封不動再送一次是否可能成功
    var retryable: Bool?

    /// 輸入、輸出、快取與推理的 token 數
    var usage: [Int?]?

    /// 實際回答的模型
    var respondingModel: String?

    /// 取消之後等多久才結束，單位為毫秒
    var cancelMilliseconds: Int?

    /// 印出 client、錯誤與結果時，有沒有出現憑證
    var leaksKey = false

    // MARK: - Init

    init(_ consumerCase: ConsumerCase) {
        provider = consumerCase.provider
        credential = consumerCase.credential
        model = consumerCase.model
        operation = consumerCase.operation
    }
}
