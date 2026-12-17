// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation
import OSLog

/// Sends `Call`s to one Web API and returns their parsed results.
///
/// A client is configured with values: the base URL, the validators that check
/// every response, and optionally a `URLSession`. It is an actor, so one
/// instance can be shared by any number of tasks.
///
/// ````
/// let client = Client(baseURL: URL(string: "https://api.example.com/v1/")!)
/// let result = try await client.send(GetUser(id: 42))
/// print(result.value, result.statusCode, result.header("ETag") ?? "")
/// ````
///
/// `send(_:)` runs these steps:
/// 1. Take `call.request.urlRequest` and resolve a relative URL against `baseURL`.
/// 2. Send the request.
/// 3. Run `Call.validate`, then each validator in array order. The first one
///    that throws ends the call.
/// 4. Parse the body with `call.parser`.
///
/// - seealso: `Call`, `Response`, `ResponseValidator`, `EndpointsError`
public actor Client {
    /// The URL that relative request URLs are resolved against.
    public let baseURL: URL

    /// The validators that run after `Call.validate`, in array order.
    public let validators: [any ResponseValidator]

    public let urlSession: URLSession
    public let debug: Bool

    private let ownsURLSession: Bool

    /// If you supply a `URLSession`, you manage its lifetime.
    /// Otherwise, `Client` creates and owns the `URLSession`.
    /// When `Client` deinitializes, it invalidates the `URLSession` it owns without canceling outstanding tasks.
    ///
    /// - Parameters:
    ///   - baseURL: The URL that relative request URLs are resolved against.
    ///   - validators: Rules that every response must pass. The default accepts status codes 200 to 299.
    ///     Pass an empty array to accept every response.
    ///   - urlSession: The session that sends requests. If `nil`, the client creates one.
    ///   - debug: Logs the cURL command, the response and the body.
    ///     Never enable it for calls that carry secrets in release builds.
    public init(
        baseURL: URL,
        validators: [any ResponseValidator] = [StatusCodeValidator()],
        urlSession: URLSession? = nil,
        debug: Bool = false
    ) {
        self.baseURL = baseURL
        self.validators = validators
        self.urlSession = urlSession ?? URLSession(
            configuration: .default,
            delegate: URLSessionDelegateHandler(),
            delegateQueue: nil
        )
        self.ownsURLSession = urlSession == nil
        self.debug = debug
    }

    deinit {
        if ownsURLSession {
            urlSession.finishTasksAndInvalidate()
        }
    }

    /// Sends a call and returns its parsed result.
    ///
    /// The result is `sending`, so a call whose output is not `Sendable`, such as
    /// `DictionaryParser<String, Any>`, can still be awaited from any context.
    ///
    /// - Throws: `CancellationError` for task cancellation or `EndpointsError` for any other failure.
    @discardableResult
    public func send<C: Call>(
        _ call: C
    ) async throws -> sending Response<C.Parser.OutputType> {
        var classify: (any Error) -> EndpointsError.Reason = {
            .transport(URLError(.unknown, userInfo: [NSUnderlyingErrorKey: $0]))
        }
        var failedResponse: HTTPURLResponse?
        var failedData: Data?

        do {
            try Task.checkCancellation()
            let urlRequest = try resolve(call.request.urlRequest)

            let (data, rawResponse) = try await urlSession.data(for: urlRequest)
            failedData = data

            guard let response = rawResponse as? HTTPURLResponse else {
                Logger.default.debug("no response.")
                throw EndpointsError(reason: .invalidResponse)
            }
            failedResponse = response

            if debug {
                var message = ""
                message += "\(urlRequest.cURLRepresentation)\n"
                message += "\(response.debugDescription)\n"
                message += "\(data.debugDescription(encoding: response.stringEncoding))"

                Logger.default.debug("\(message, privacy: .private)")
            }

            classify = EndpointsError.Reason.validation
            try await call.validate(response: response, data: data) // request-specific validation
            for validator in validators { // client-wide validation, stops at the first failure
                try await validator.validate(response: response, data: data)
            }

            classify = EndpointsError.Reason.parsing
            let value = try call.parser.parse(response: response, data: data)
            try Task.checkCancellation()
            return Response(value: value, response: response)
        } catch let cancellation as CancellationError {
            throw cancellation
        } catch {
            if Task.isCancelled, EndpointsError.isCancellation(error) {
                throw CancellationError()
            }

            switch error {
            case let existing as EndpointsError:
                throw EndpointsError(
                    reason: existing.reason,
                    response: existing.response ?? failedResponse,
                    data: existing.data ?? failedData
                )
            case let status as StatusCodeError:
                throw EndpointsError(reason: .status(status), response: failedResponse, data: failedData)
            case let transport as URLError:
                throw EndpointsError(reason: .transport(transport), response: failedResponse, data: failedData)
            default:
                throw EndpointsError(reason: classify(error), response: failedResponse, data: failedData)
            }
        }
    }

    /// Resolves a relative URL against `baseURL`. Absolute URLs are left as they are.
    /// Internal so tests can inspect the request that `send(_:)` sends.
    ///
    /// - Throws: `EndpointsError` with reason `.encoding` if the request has no URL
    ///   or the relative URL cannot be resolved.
    nonisolated func resolve(_ request: URLRequest) throws -> URLRequest {
        var request = request

        guard let requestURL = request.url else {
            throw EndpointsError(reason: .encoding(URLError(.badURL)))
        }

        if requestURL.isRelative {
            guard let resolved = URL(string: requestURL.relativeString, relativeTo: baseURL) else {
                throw EndpointsError(reason: .encoding(URLError(.badURL)))
            }
            request.url = resolved
        }

        return request
    }
}
