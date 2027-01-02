//
//  StubURLProtocol.swift
//  LKAIKitConsumer
//
//  Created by Leo Ho on 2027/1/3.
//

import Foundation

/// 把送往供應商官方網址的請求改送到本機的替身伺服器，由 App 也能使用的 `URLSessionConfiguration.protocolClasses` 安裝
final class StubURLProtocol: URLProtocol, @unchecked Sendable {

    // MARK: - Properties

    /// 替身伺服器的位置，例如 `http://127.0.0.1:12345`
    static let stubAddress = ProcessInfo.processInfo.environment["LKAI_VERIFY_STUB"] ?? ""

    /// 實際連到替身伺服器的 `URLSession`
    private var forwardingSession: URLSession?
}

// MARK: - URLProtocol

extension StubURLProtocol {

    /// 接手這個 `URLSession` 的每一個請求
    ///
    /// - Parameter request: 即將送出的請求
    /// - Returns: 一律為 `true`
    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    /// 不改寫請求；網址在開始載入時才換
    ///
    /// - Parameter request: 即將送出的請求
    /// - Returns: 傳入的請求本身
    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    /// 把網址換成替身伺服器再送出，原本的網址放在標頭，讓替身知道是哪一家供應商
    override func startLoading() {
        guard let url = request.url,
              let stub = URLComponents(string: Self.stubAddress),
              var target = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        target.scheme = stub.scheme
        target.host = stub.host
        target.port = stub.port
        var forwarded = request
        forwarded.url = target.url
        forwarded.setValue(url.absoluteString, forHTTPHeaderField: "X-Verify-Original-URL")
        // URLProtocol 收到的請求只有 httpBodyStream，改回 httpBody 才會帶 content-length
        if let stream = request.httpBodyStream {
            forwarded.httpBodyStream = nil
            forwarded.httpBody = Self.readAll(stream)
        }
        let session = URLSession(configuration: .ephemeral, delegate: self, delegateQueue: nil)
        forwardingSession = session
        session.dataTask(with: forwarded).resume()
    }

    /// 中斷和替身伺服器的連線；呼叫端取消或離開時由系統呼叫
    override func stopLoading() {
        forwardingSession?.invalidateAndCancel()
        forwardingSession = nil
    }
}

// MARK: - URLSessionDataDelegate

extension StubURLProtocol: URLSessionDataDelegate {

    /// 收到回應的狀態與標頭時，交給使用者程式的 `URLSession`
    ///
    /// - Parameters:
    ///   - session: 連到替身伺服器的 `URLSession`
    ///   - dataTask: 收到回應的傳輸
    ///   - response: 替身伺服器的回應
    /// - Returns: 一律繼續接收內容
    func urlSession(
        _ session: URLSession,
        dataTask: URLSessionDataTask,
        didReceive response: URLResponse
    ) async -> URLSession.ResponseDisposition {
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        return .allow
    }

    /// 收到一段內容時，立刻交給使用者程式的 `URLSession`
    ///
    /// - Parameters:
    ///   - session: 連到替身伺服器的 `URLSession`
    ///   - dataTask: 收到內容的傳輸
    ///   - data: 這一段內容
    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        client?.urlProtocol(self, didLoad: data)
    }

    /// 傳輸結束時，把成功或錯誤交給使用者程式的 `URLSession`
    ///
    /// - Parameters:
    ///   - session: 連到替身伺服器的 `URLSession`
    ///   - task: 結束的傳輸
    ///   - error: 失敗的原因；正常結束時為 nil
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: (any Error)?
    ) {
        if let error {
            client?.urlProtocol(self, didFailWithError: error)
        } else {
            client?.urlProtocolDidFinishLoading(self)
        }
        session.finishTasksAndInvalidate()
    }
}

// MARK: - Private Method

private extension StubURLProtocol {

    /// 讀完請求內容
    ///
    /// - Parameter stream: 請求內容的串流
    /// - Returns: 完整的請求內容
    static func readAll(_ stream: InputStream) -> Data {
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while true {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else {
                return data
            }
            data.append(contentsOf: buffer[0..<count])
        }
    }
}
