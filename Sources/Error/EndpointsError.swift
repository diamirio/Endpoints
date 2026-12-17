// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// A failed session call. Task cancellation is thrown separately as `CancellationError`.
public struct EndpointsError: LocalizedError, Sendable {
    /// The kind of failure and its underlying error, when available.
    public enum Reason: Sendable {
        case encoding(any Error)
        case transport(URLError)
        case invalidResponse
        case status(StatusCodeError)
        case validation(any Error)
        case parsing(any Error)
        case middleware(any Error)
    }

    public let reason: Reason
    public let response: HTTPURLResponse?

    /// The failed response body, when available. Retaining this error extends the
    /// lifetime of the body already buffered by the session.
    public let data: Data?

    public init(reason: Reason, response: HTTPURLResponse? = nil, data: Data? = nil) {
        self.reason = reason
        self.response = response
        self.data = data
    }

    /// The HTTP response status code, or the underlying status error's code if no response is available.
    public var statusCode: Int? {
        if let response {
            return response.statusCode
        }
        if case let .status(.unacceptable(code, _)) = reason {
            return code
        }
        return nil
    }

    public var urlError: URLError? {
        guard case let .transport(error) = reason else { return nil }
        return error
    }

    /// The underlying error, or a parsing error for a non-HTTP response.
    public var error: any Error {
        switch reason {
        case let .encoding(error), let .validation(error), let .parsing(error), let .middleware(error):
            error
        case let .transport(error):
            error
        case let .status(error):
            error
        case .invalidResponse:
            EndpointsParsingError.invalidData(description: "Response was not a valid HTTPURLResponse")
        }
    }

    public func error<E: Error>(as type: E.Type) -> E? {
        error as? E
    }

    /// Decodes the body with ISO 8601 dates and snake case keys by default.
    /// - Throws: `EndpointsParsingError.missingData` if the body is absent or empty, or a decoding error.
    public func decodeBody<T: Decodable>(
        _ type: T.Type = T.self,
        using decoder: JSONDecoder = JSONParser<T>().jsonDecoder
    ) throws -> T {
        guard let data, !data.isEmpty else { throw EndpointsParsingError.missingData }
        return try decoder.decode(type, from: data)
    }

    /// Parses the body with the supplied parser. If no HTTP response exists, uses UTF-8.
    /// - Throws: `EndpointsParsingError.missingData` if the body is absent or empty, or the parser's error.
    public func parseBody<P: ResponseParser>(with parser: P) throws -> P.OutputType {
        guard let data, !data.isEmpty else { throw EndpointsParsingError.missingData }
        if let response {
            return try parser.parse(response: response, data: data)
        }
        return try parser.parse(data: data, encoding: .utf8)
    }

    /// Recognizes `CancellationError` and `URLError(.cancelled)`.
    /// A session only treats the latter as task cancellation if the task was cancelled.
    public static func isCancellation(_ error: any Error) -> Bool {
        error is CancellationError || (error as? URLError)?.code == .cancelled
    }

    public var errorDescription: String? {
        error.localizedDescription
    }
}
