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

    // MARK: - URLProtocol

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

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

    override func stopLoading() {
        forwardingSession?.invalidateAndCancel()
        forwardingSession = nil
    }
}

// MARK: - URLSessionDataDelegate

extension StubURLProtocol: URLSessionDataDelegate {

    func urlSession(
        _ session: URLSession,
        dataTask: URLSessionDataTask,
        didReceive response: URLResponse
    ) async -> URLSession.ResponseDisposition {
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        return .allow
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        client?.urlProtocol(self, didLoad: data)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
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
