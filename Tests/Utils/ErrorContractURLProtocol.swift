import Foundation

final class ErrorContractURLProtocol: URLProtocol, @unchecked Sendable {
    // Foundation owns the URLProtocol lifecycle; the stub has no mutable instance state,
    // and the actor protects the request-start notifications.
    static let baseURL = URL(string: "https://error-contract.test/")!
    static let body = Data(#"{"meta":{"error_code":"RATE_LIMITED","retry_at":"2026-01-02T03:04:05Z"}}"#.utf8)
    static let faultBody = Data("<Envelope><Fault><faultstring>Rejected</faultstring></Fault></Envelope>".utf8)
    static let starts = RequestStarts()
    static let loads = LoadCounter()

    static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [Self.self]
        return URLSession(configuration: configuration)
    }

    override class func canInit(with _: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let url = request.url, let client else {
            return
        }

        switch url.pathComponents.dropFirst().first {
        case "hold":
            Self.loads.increment(url)
            Task { await Self.starts.signal(url) }
            return
        case "cancelled":
            client.urlProtocol(self, didFailWithError: URLError(.cancelled))
            return
        case "offline":
            client.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        default:
            break
        }

        let response: URLResponse
        if url.path == "/non-http" {
            response = URLResponse(
                url: url,
                mimeType: "application/json",
                expectedContentLength: Self.body.count,
                textEncodingName: "utf-8"
            )
        } else {
            let status = url.path == "/empty" ? 400 : Int(url.lastPathComponent) ?? 200
            let headers = url.path == "/headers" ? ["ETag": "\"v1\""] : nil
            response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: headers)!
        }
        client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        if url.path != "/empty" {
            client.urlProtocol(self, didLoad: url.path == "/fault" ? Self.faultBody : Self.body)
        }
        client.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    actor RequestStarts {
        private var started = Set<URL>()
        private var waiters: [URL: CheckedContinuation<Void, Never>] = [:]

        func signal(_ url: URL) {
            if let waiter = waiters.removeValue(forKey: url) {
                waiter.resume()
            } else {
                started.insert(url)
            }
        }

        func wait(for url: URL) async {
            if started.remove(url) == nil {
                await withCheckedContinuation { waiters[url] = $0 }
            }
        }
    }
}

/// Counts how often a request for a URL started loading. The lock protects the dictionary.
final class LoadCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var counts: [URL: Int] = [:]

    func increment(_ url: URL) {
        lock.withLock { counts[url, default: 0] += 1 }
    }

    func count(for url: URL) -> Int {
        lock.withLock { counts[url, default: 0] }
    }
}
