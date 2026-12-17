// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// The result of a successful call.
///
/// A call succeeds when the request was sent, `Call.validate` and every
/// validator accepted the response, and the call's parser produced `value`.
///
/// `Response` has no raw body. The body is already parsed into `value`. Use
/// `DataResponseParser` to get the bytes as `value`.
public struct Response<Output> {
    /// The parsed body.
    public let value: Output

    /// The HTTP response, with status code, headers and URL.
    public let response: HTTPURLResponse

    public init(value: Output, response: HTTPURLResponse) {
        self.value = value
        self.response = response
    }

    /// The HTTP status code of `response`.
    public var statusCode: Int {
        response.statusCode
    }

    /// Returns the value of a response header. The name is case-insensitive.
    public func header(_ name: String) -> String? {
        response.value(forHTTPHeaderField: name)
    }
}

extension Response: Sendable where Output: Sendable {}
