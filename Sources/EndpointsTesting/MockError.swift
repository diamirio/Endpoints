// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// An error that `MockMiddleware` throws.
public enum MockError: LocalizedError, CustomStringConvertible, Sendable {
    /// No stub matches the request.
    case unstubbed(URLRequest)

    /// `MockResponse.fixture` could not find the file.
    case fixtureNotFound(String)

    /// The status code is not valid for an `HTTPURLResponse`.
    case invalidStatusCode(Int)

    public var description: String {
        switch self {
        case let .unstubbed(request):
            let headers = (request.allHTTPHeaderFields ?? [:])
                .sorted { $0.key < $1.key }
                .map { "\($0.key): \($0.value)" }
                .joined(separator: ", ")
            return "No stub matches \(request.httpMethod ?? "GET") \(request.url?.absoluteString ?? "(no URL)")"
                + (headers.isEmpty ? "." : " with headers [\(headers)].")
        case let .fixtureNotFound(name):
            return "The fixture \(name) was not found in the bundle."
        case let .invalidStatusCode(status):
            return "\(status) is not a valid status code."
        }
    }

    public var errorDescription: String? {
        description
    }
}
