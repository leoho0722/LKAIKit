//
//  ConsumerResult.swift
//  LKAIKitConsumer
//
//  Created by Leo Ho on 2027/1/3.
//

/// 一個情境交出的結果，以一行 JSON 寫到標準輸出；欄位和 Kotlin 版的使用者程式相同
struct ConsumerResult: Encodable {

    // MARK: - Properties

    /// 情境的供應商，照輸入原樣寫回
    let provider: String

    /// 情境的憑證種類，照輸入原樣寫回
    let credential: String

    /// 情境的模型名稱，照輸入原樣寫回
    let model: String

    /// 情境的呼叫方式，照輸入原樣寫回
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

    /// 原封不動再送一次是否可能成功；沒有錯誤時為 nil
    var isRetryable: Bool?

    /// 輸入、輸出、快取與推理的 token 數
    var usage: [Int?]?

    /// 實際回答的模型
    var respondingModel: String?

    /// 取消之後等多久才結束，單位為毫秒
    var cancelMilliseconds: Int?

    /// 印出 client、錯誤與結果時，是否出現憑證
    var hasLeakedKey = false

    // MARK: - Init

    /// 建立還沒有任何結果的紀錄
    ///
    /// - Parameter consumerCase: 要執行的情境
    init(_ consumerCase: ConsumerCase) {
        provider = consumerCase.provider
        credential = consumerCase.credential
        model = consumerCase.model
        operation = consumerCase.operation
    }
}
