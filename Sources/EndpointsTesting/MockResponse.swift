// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// An HTTP answer that `MockMiddleware` returns: a status, headers and bytes, or a failure.
///
/// The answer is returned at the HTTP level, so the real validators and parser run on it.
public struct MockResponse: Sendable {
    public var status: Int
    public var headers: [String: String]
    public var body: Data

    /// If set, the middleware throws this error instead of returning a response.
    public var failure: (any Error)?

    /// Seconds to wait before answering.
    public var delay: TimeInterval

    public init(
        status: Int = 200,
        headers: [String: String] = [:],
        body: Data = Data(),
        failure: (any Error)? = nil,
        delay: TimeInterval = 0
    ) {
        self.status = status
        self.headers = headers
        self.body = body
        self.failure = failure
        self.delay = delay
    }

    /// Encodes `value` as JSON. Dates use ISO 8601, so `JSONParser()` decodes the result.
    public static func json(_ value: some Encodable, status: Int = 200) -> MockResponse {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        do {
            return try MockResponse(status: status, headers: jsonHeaders, body: encoder.encode(value))
        } catch {
            return failure(error)
        }
    }

    /// Sends the string as it is. It must already be JSON.
    public static func json(_ rawString: String, status: Int = 200) -> MockResponse {
        MockResponse(status: status, headers: jsonHeaders, body: Data(rawString.utf8))
    }

    /// Reads a file from `bundle`. `name` includes the extension, for example `"User.json"`.
    public static func fixture(_ name: String, in bundle: Bundle = .main, status: Int = 200) -> MockResponse {
        guard let url = bundle.url(forResource: name, withExtension: nil),
              let data = try? Data(contentsOf: url)
        else {
            return failure(MockError.fixtureNotFound(name))
        }
        let contentType = url.pathExtension == "json" ? "application/json; charset=utf-8" : "application/octet-stream"
        return MockResponse(status: status, headers: ["Content-Type": contentType], body: data)
    }

    /// An answer without a body, for example `.status(204)`.
    public static func status(_ status: Int, headers: [String: String] = [:]) -> MockResponse {
        MockResponse(status: status, headers: headers)
    }

    public static func text(
        _ string: String,
        contentType: String = "text/plain; charset=utf-8",
        status: Int = 200
    ) -> MockResponse {
        MockResponse(status: status, headers: ["Content-Type": contentType], body: Data(string.utf8))
    }

    /// Bytes with a content type, for formats such as XML: `.data(xml, contentType: "application/xml; charset=utf-8")`.
    public static func data(_ data: Data, contentType: String, status: Int = 200) -> MockResponse {
        MockResponse(status: status, headers: ["Content-Type": contentType], body: data)
    }

    /// Throws `error` from the middleware, for example `URLError(.notConnectedToInternet)`.
    public static func failure(_ error: any Error) -> MockResponse {
        MockResponse(failure: error)
    }

    /// Waits `seconds` before answering.
    public func delayed(by seconds: TimeInterval) -> MockResponse {
        var copy = self
        copy.delay = seconds
        return copy
    }

    private static let jsonHeaders = ["Content-Type": "application/json; charset=utf-8"]
}
