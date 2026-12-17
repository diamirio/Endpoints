// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// Sets headers that the request does not already carry.
///
/// A header on the request wins, and the comparison ignores case.
/// `Client` adds no headers of its own, so an API that does not use JSON is not sent
/// an `Accept: application/json` header unless you add one here.
///
/// ````
/// let client = Client(
///     baseURL: baseURL,
///     middleware: [DefaultHeadersMiddleware(["Accept": "application/json"])]
/// )
/// ````
public struct DefaultHeadersMiddleware: Middleware {
    public let headers: [String: String]

    public init(_ headers: [String: String]) {
        self.headers = headers
    }

    public func handle(
        _ request: URLRequest,
        context _: RequestContext,
        next: Next
    ) async throws -> (Data, HTTPURLResponse) {
        var request = request
        for (name, value) in headers where request.value(forHTTPHeaderField: name) == nil {
            request.setValue(value, forHTTPHeaderField: name)
        }
        return try await next(request)
    }
}
