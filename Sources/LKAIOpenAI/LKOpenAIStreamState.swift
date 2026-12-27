//
//  LKOpenAIStreamState.swift
//  LKAIOpenAI
//
//  Created by Leo Ho on 2026/11/22.
//

import LKAICore

/// 讀取一次串流期間累積的狀態：收到的拒答文字，`response.completed` 與 `response.incomplete` 時由它組出結束事件的內容或丟出錯誤
///
/// - Note: 只在 `LKAIOpenAI` 內使用；SSE 事件依序交給 `handle(_:)`，由它解碼並對應成要交出的對話事件
/// - Note: 串流中的 `error` 事件與 `response.failed` 依 `code` 與 `type` 分類成錯誤丟出，
///   分類規則見 `LKOpenAIErrorBody.Detail`
/// - Note: 建立時可以指定額外的無效請求代碼：`code` 在這個集合中的 `error` 事件與 `response.failed`
///   丟出帶代碼與說明的 `invalidRequest`，不在集合中的照上一條分類；預設為空集合，不指定時行為不變
/// - Note: `response.failed` 沒有 `response.error` 時視為沒有代碼，
///   依 chat-client 的共同規則由 `LKAIError.unrecognizedStreamError(code:message:)` 回報
/// - Note: 結束資訊只取自結束事件的 `response` 物件，其他事件不帶用量與模型
/// - Note: OpenAI 回報的輸入與輸出總數本來就包含快取與推理，所以直接使用，不再相加
/// - Note: 拒答文字是 `response.refusal.delta` 的 `delta` 依序串接的結果
/// - Note: delta 串接後為空時，不論是沒有 delta 或 delta 都是空字串，拒答文字改用 `response.refusal.done` 依序串接
/// - Note: 拒答文字不為空時，結束事件不論是 `response.completed` 或 `response.incomplete` 都丟出拒答錯誤，原因是拒答文字
/// - Note: OpenAI 不回報 context window 塞滿，生成途中塞滿時回報的原因是 `max_output_tokens`
/// - Note: 結束事件的結束原因因此不會是 `.contextWindowExceeded`
/// - Note: `LKOpenAIClient` 與 `LKOpenAICodexClient` 共用，修改前見 `docs/adding-a-provider.md` 第 3 章
///   「沿用那一家的實作」那一條的反向義務
struct LKOpenAIStreamState {

    // MARK: - Properties

    /// 依收到的順序串接的 `response.refusal.delta` 的 `delta`；還沒有收到，或收到的都是空字串時為空字串
    private var refusalDeltaText = ""

    /// 依收到的順序串接的 `response.refusal.done` 的 `refusal`；還沒有收到，或收到的都是空字串時為空字串
    private var refusalDoneText = ""

    /// 除了共用分類規則認得的代碼之外，也要回報無效請求的 `code`；沒有額外代碼時為空集合
    private let additionalInvalidRequestCodes: Set<String>

    // MARK: - Init

    /// 建立一個還沒有收到任何事件的狀態
    ///
    /// - Parameter additionalInvalidRequestCodes: 除了共用分類規則認得的代碼之外，
    ///   也要回報無效請求的 `code`；預設為空集合，分類與沒有這個參數時相同
    init(additionalInvalidRequestCodes: Set<String> = []) {
        self.additionalInvalidRequestCodes = additionalInvalidRequestCodes
    }
}

// MARK: - LKAIServerSentEventMapping

extension LKOpenAIStreamState: LKAIServerSentEventMapping {

    /// 處理一則 SSE 事件：解碼成 OpenAI 的串流事件，更新狀態，並回傳要交出的對話事件
    ///
    /// - Parameter event: 剛解析出的 SSE 事件，事件種類以 `data` 裡的 `type` 為準，不看事件名稱
    /// - Returns: 有文字時為只含 `.textDelta` 的陣列；正常結束時為只含 `.finished` 的陣列；其餘為空陣列
    /// - Throws: `data` 解碼失敗丟 `invalidResponse`；
    ///   結束事件時拒答文字不為空，或 `response.incomplete` 的原因是 `content_filter` 丟 `refused`；
    ///   `response.incomplete` 的原因不認得或沒有原因丟 `invalidResponse`；
    ///   `error` 事件與 `response.failed` 的 `code` 在 `additionalInvalidRequestCodes` 中丟
    ///   帶代碼與說明的 `invalidRequest`，否則丟 `code` 與 `type` 對應的錯誤；
    ///   代碼不認得，或沒有代碼而且 `type` 也對應不到時，
    ///   丟 `LKAIError.unrecognizedStreamError(code:message:)` 的結果
    /// - Note: 拒答事件只累積文字，不交出事件；已交出的文字片段保留
    mutating func handle(_ event: LKAIServerSentEvent) throws(LKAIError) -> [LKAIChatStreamEvent] {
        switch try decode(event) {
        case .outputTextDelta(let text):
            return [.textDelta(text)]

        case .refusalDelta(let text):
            refusalDeltaText += text
            return []

        case .refusalDone(let text):
            refusalDoneText += text
            return []

        case .completed(let response):
            let completion = try makeCompletedCompletion(from: response)
            return [.finished(completion)]

        case .incomplete(let response):
            let completion = try makeIncompleteCompletion(from: response)
            return [.finished(completion)]

        case .failed(let response):
            throw makeStreamError(from: response.error)

        case .error(let detail):
            throw makeStreamError(from: detail)

        case .ignored:
            return []
        }
    }
}

// MARK: - Private Method

private extension LKOpenAIStreamState {

    /// 目前收到的拒答文字：`response.refusal.delta` 依序串接，串接後為空時改用 `response.refusal.done` 依序串接
    ///
    /// - Note: 沒有收到 delta，與 delta 都是空字串的情況相同，都改用 done，不區分兩者
    var refusalText: String {
        if refusalDeltaText.isEmpty {
            return refusalDoneText
        }
        return refusalDeltaText
    }

    /// 把 SSE 事件的 `data` 解碼成 OpenAI 的串流事件
    ///
    /// - Parameter event: 解析好的 SSE 事件
    /// - Returns: 解碼出的串流事件；不認得的類型是略過
    /// - Throws: `data` 不是合法的 JSON，或認得的類型欄位格式不符時丟出 `invalidResponse`
    func decode(_ event: LKAIServerSentEvent) throws(LKAIError) -> LKOpenAIStreamEvent {
        do {
            return try LKOpenAIStreamEvent(data: event.data)
        } catch {
            throw .invalidResponse(reason: "Malformed stream event: \(error)")
        }
    }

    /// 依 `response.completed` 的回應物件組出結束事件的內容，`handle(_:)` 收到 `response.completed` 時呼叫
    ///
    /// - Parameter response: `response.completed` 帶的回應物件
    /// - Returns: 結束原因為完成，帶著用量與實際回應的模型的結束資訊
    /// - Throws: 拒答文字不為空時丟出 `refused`，原因是拒答文字
    func makeCompletedCompletion(
        from response: LKOpenAIStreamEvent.Response
    ) throws(LKAIError) -> LKAIChatCompletion {
        try throwIfRefused()
        return makeCompletion(from: response, finishReason: .completed)
    }

    /// 檢查拒答文字，不為空時丟出拒答錯誤
    ///
    /// - Throws: 拒答文字不為空時丟出 `refused`，原因是拒答文字
    func throwIfRefused() throws(LKAIError) {
        let text = refusalText
        if !text.isEmpty {
            throw .refused(detail: text)
        }
    }

    /// 依回應物件組出結束事件的內容，`completed` 與 `incomplete` 共用
    ///
    /// - Parameters:
    ///   - response: 結束事件帶的回應物件
    ///   - finishReason: 結束原因，由呼叫端依事件種類決定
    /// - Returns: 帶著結束原因、用量與實際回應的模型的結束資訊
    func makeCompletion(
        from response: LKOpenAIStreamEvent.Response,
        finishReason: LKAIFinishReason
    ) -> LKAIChatCompletion {
        LKAIChatCompletion(
            finishReason: finishReason,
            usage: makeUsage(from: response.usage),
            respondingModel: response.model
        )
    }

    /// 把回應物件的用量組成統一口徑的用量
    ///
    /// - Parameter usage: 回應物件的 `usage`；為 null 或沒有這個欄位時為 nil
    /// - Returns: 輸入、輸出總數照原值，快取與推理的細項沒有回報時為 nil；`usage` 為 nil，或缺少輸入或輸出總數時為 nil
    func makeUsage(from usage: LKOpenAIStreamEvent.Usage?) -> LKAIUsage? {
        guard let usage,
              let inputTokens = usage.inputTokens,
              let outputTokens = usage.outputTokens else {
            return nil
        }
        return LKAIUsage(
            inputTokens: inputTokens,
            outputTokens: outputTokens,
            cachedInputTokens: usage.inputTokensDetails?.cachedTokens,
            reasoningOutputTokens: usage.outputTokensDetails?.reasoningTokens
        )
    }

    /// 依 `response.incomplete` 的回應物件組出結束事件的內容，`handle(_:)` 收到 `response.incomplete` 時呼叫
    ///
    /// - Parameter response: `response.incomplete` 帶的回應物件
    /// - Returns: 結束原因為輸出上限，帶著用量與實際回應的模型的結束資訊
    /// - Throws: 拒答文字不為空時丟出 `refused`，原因是拒答文字；其餘錯誤見 `makeFinishReason(fromIncompleteReason:)`
    func makeIncompleteCompletion(
        from response: LKOpenAIStreamEvent.Response
    ) throws(LKAIError) -> LKAIChatCompletion {
        try throwIfRefused()
        let finishReason = try makeFinishReason(
            fromIncompleteReason: response.incompleteDetails?.reason
        )
        return makeCompletion(from: response, finishReason: finishReason)
    }

    /// 把 `incomplete_details.reason` 對應成結束原因
    ///
    /// - Parameter reason: `incomplete_details.reason`；沒有 `incomplete_details` 或沒有原因時為 nil
    /// - Returns: `max_output_tokens` 對應輸出上限
    /// - Throws: `content_filter` 丟 `refused`，原因是固定字串 `content_filter`；其他值或沒有原因丟 `invalidResponse`
    /// - Note: 生成途中塞滿 context window 時 OpenAI 也回報 `max_output_tokens`，所以不會有 context window 的結束原因
    func makeFinishReason(
        fromIncompleteReason reason: String?
    ) throws(LKAIError) -> LKAIFinishReason {
        guard let reason else {
            throw .invalidResponse(reason: "The response was incomplete without a reason")
        }
        switch reason {
        case "max_output_tokens":
            return .maxOutputTokens

        case "content_filter":
            throw .refused(detail: "content_filter")

        default:
            throw .invalidResponse(reason: "Unexpected incomplete reason: \(reason)")
        }
    }

    /// 把 `error` 事件或 `response.failed` 的錯誤內容對應成要丟出的錯誤，`handle(_:)` 收到這兩種事件時呼叫
    ///
    /// - Parameter detail: `error` 事件的內容，或 `response.failed` 的 `response.error`；沒有時為 nil
    /// - Returns: `code` 在 `additionalInvalidRequestCodes` 中為帶代碼與說明的 `invalidRequest`；
    ///   否則為 `LKOpenAIErrorBody.Detail.streamError`；沒有 `detail` 時視為沒有代碼，
    ///   為 `LKAIError.unrecognizedStreamError(code:message:)` 的結果
    /// - Note: 額外的代碼先判斷；它們和共用規則的代碼不重疊時，判斷的先後沒有差別
    func makeStreamError(from detail: LKOpenAIErrorBody.Detail?) -> LKAIError {
        guard let detail else {
            return .unrecognizedStreamError(code: nil, message: nil)
        }
        if let code = detail.code, additionalInvalidRequestCodes.contains(code) {
            return .invalidRequest(message: detail.message(labeledWith: code))
        }
        return detail.streamError
    }
}
