import Endpoints
import Foundation

/// Answers `relative-redirect/N` with N redirects to `get`, and every other path with a 200.
/// It lets a test cover the redirect handling of the real transport without a network.
final class RedirectURLProtocol: URLProtocol, @unchecked Sendable {
    /// Foundation owns the URLProtocol lifecycle; the stub has no mutable instance state.
    static let baseURL = URL(string: "https://redirect.test/")!

    static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [Self.self]
        return URLSession(configuration: configuration, delegate: URLSessionDelegateHandler(), delegateQueue: nil)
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

        let components = url.pathComponents
        if components.count == 3, components[1] == "relative-redirect", let remaining = Int(components[2]) {
            let location = remaining > 1 ? "/relative-redirect/\(remaining - 1)" : "/get"
            let target = URL(string: location, relativeTo: url)!.absoluteURL
            let response = HTTPURLResponse(
                url: url,
                statusCode: 302,
                httpVersion: nil,
                headerFields: ["Location": location]
            )!
            var redirected = URLRequest(url: target)
            redirected.allHTTPHeaderFields = request.allHTTPHeaderFields
            client.urlProtocol(self, wasRedirectedTo: redirected, redirectResponse: response)
            return
        }

        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
        client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
