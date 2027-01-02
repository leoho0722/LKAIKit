//
//  main.swift
//  LKAIKitConsumer
//
//  Created by Leo Ho on 2027/1/3.
//

import Foundation
import LKAIKit

/// 依供應商建立 client；`scenarios.py` 加了供應商而這裡沒有加時，它的每個情境都會失敗
///
/// - Parameters:
///   - consumerCase: 要執行的情境
///   - session: 已經改送到替身伺服器的 `URLSession`
/// - Returns: 對應的 client；這裡還沒有的供應商為 nil
func makeClient(
    for consumerCase: ConsumerCase,
    session: URLSession
) -> (any LKAIChatClientProtocol)? {
    switch (consumerCase.provider, consumerCase.credential) {
    case ("anthropic", "apiKey"):
        LKAnthropicClient(apiKey: consumerCase.key, urlSession: session)

    case ("anthropic", "accessToken"):
        LKAnthropicClient(accessToken: consumerCase.key, urlSession: session)

    case ("openai", "apiKey"):
        LKOpenAIClient(apiKey: consumerCase.key, urlSession: session)

    case ("gemini", "apiKey"):
        LKGeminiClient(apiKey: consumerCase.key, urlSession: session)

    default:
        nil
    }
}

/// 把錯誤的種類與附帶的資料寫進結果，並檢查印出錯誤時有沒有憑證
///
/// - Parameters:
///   - error: 對話失敗的錯誤
///   - key: 這個情境使用的假憑證
///   - result: 要寫入的結果
func record(_ error: LKAIError, key: String, in result: inout ConsumerResult) {
    result.retryable = error.isRetryable
    let printed = "\(error) \(String(reflecting: error)) \(error.localizedDescription)"
    result.leaksKey = result.leaksKey || printed.contains(key)
    switch error {
    case .invalidAPIKey:
        result.error = "invalidApiKey"

    case .permissionDenied:
        result.error = "permissionDenied"

    case .rateLimited(let retryAfter):
        result.error = "rateLimited"
        result.retryAfter = retryAfter.map { Int($0.components.seconds) }

    case .quotaExceeded:
        result.error = "quotaExceeded"

    case .serviceUnavailable(let statusCode, let retryAfter):
        result.error = "serviceUnavailable"
        result.status = statusCode
        result.retryAfter = retryAfter.map { Int($0.components.seconds) }

    case .invalidRequest(let message):
        result.error = "invalidRequest"
        result.detail = message

    case .refused(let detail):
        result.error = "refused"
        result.detail = detail

    case .cancelled:
        result.error = "cancelled"

    case .transport:
        result.error = "transport"

    case .invalidResponse(let reason):
        result.error = "invalidResponse"
        result.detail = reason

    @unknown default:
        result.error = "unknown"
    }
}

/// 把結束原因與用量寫進結果
///
/// - Parameters:
///   - completion: 回答結束時的資料
///   - result: 要寫入的結果
func record(_ completion: LKAIChatCompletion, in result: inout ConsumerResult) {
    switch completion.finishReason {
    case .completed:
        result.finish = "completed"

    case .maxOutputTokens:
        result.finish = "maxOutputTokens"

    case .contextWindowExceeded:
        result.finish = "contextWindowExceeded"

    @unknown default:
        result.finish = "unknown"
    }
    result.usage = completion.usage.map {
        [$0.inputTokens, $0.outputTokens, $0.cachedInputTokens, $0.reasoningOutputTokens]
    }
    result.respondingModel = completion.respondingModel
}

/// 讀完串流，把收到的事件寫進結果
///
/// - Parameters:
///   - stream: 要讀取的串流
///   - key: 這個情境使用的假憑證
///   - initial: 還沒有結果的紀錄
///   - onFirstDelta: 收到第一段文字時執行一次
/// - Returns: 讀完之後的結果
func consume(
    _ stream: LKAIChatStream,
    key: String,
    startingWith initial: ConsumerResult,
    onFirstDelta: @Sendable () -> Void = {}
) async -> ConsumerResult {
    var result = initial
    do throws(LKAIError) {
        for try await event in stream {
            switch event {
            case .textDelta(let text):
                result.text += text
                result.deltas += 1
                if result.deltas == 1 {
                    onFirstDelta()
                }

            case .finished(let completion):
                record(completion, in: &result)

            @unknown default:
                result.error = "unknownEvent"
            }
        }
    } catch {
        record(error, key: key, in: &result)
    }
    return result
}

/// 執行一個情境
///
/// - Parameters:
///   - consumerCase: 要執行的情境
///   - session: 已經改送到替身伺服器的 `URLSession`
/// - Returns: 使用者程式看到的結果
func run(_ consumerCase: ConsumerCase, session: URLSession) async -> ConsumerResult {
    var result = ConsumerResult(consumerCase)
    guard let client = makeClient(for: consumerCase, session: session) else {
        result.error = "unsupportedByConsumer"
        return result
    }
    let request = LKAIChatRequest(
        model: consumerCase.model,
        messages: [LKAIMessage(role: .user, text: "哈囉")],
        systemPrompt: "請以正體中文回答",
        maxOutputTokens: 64
    )
    switch consumerCase.operation {
    case "invoke":
        do throws(LKAIError) {
            let response = try await client.invoke(request)
            result.text = response.text
            record(response.completion, in: &result)
        } catch {
            record(error, key: consumerCase.key, in: &result)
        }

    case "cancel":
        let (firstDelta, continuation) = AsyncStream<Void>.makeStream()
        let initial = result
        let task = Task {
            let consumed = await consume(
                client.stream(request),
                key: consumerCase.key,
                startingWith: initial
            ) {
                continuation.finish()
            }
            continuation.finish()
            return consumed
        }
        for await _ in firstDelta {}
        let clock = ContinuousClock()
        let start = clock.now
        task.cancel()
        result = await task.value
        // 迭代的 task 被取消時，串流以 cancelled 結束或直接結束迭代；兩種都算停止，這裡統一記成 cancelled
        if result.finish == nil && result.error == nil {
            result.error = "cancelled"
        }
        result.cancelMilliseconds = Int((clock.now - start) / .milliseconds(1))

    default:
        result = await consume(
            client.stream(request),
            key: consumerCase.key,
            startingWith: result
        )
    }
    let printed = "\(client) \(String(reflecting: client)) \(result)"
    result.leaksKey = result.leaksKey || printed.contains(consumerCase.key)
    return result
}

let configuration = URLSessionConfiguration.ephemeral
configuration.protocolClasses = [StubURLProtocol.self]
let session = URLSession(configuration: configuration)
let decoder = JSONDecoder()
let encoder = JSONEncoder()
while let line = readLine() {
    let consumerCase = try decoder.decode(ConsumerCase.self, from: Data(line.utf8))
    let result = await run(consumerCase, session: session)
    FileHandle.standardOutput.write(try encoder.encode(result) + Data("\n".utf8))
}
