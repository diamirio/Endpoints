// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation
import OSLog

/// Sends `Call`s to one Web API and returns their parsed results.
///
/// A client is configured with values: the base URL, the middleware that wraps the
/// network call, the validators that check every response, and optionally a `URLSession`. It is an actor, so one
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
/// 2. Run the middleware chain. Its last step sends the request.
/// 3. Run `Call.validate`, then each validator in array order. The first one
///    that throws ends the call.
/// 4. Parse the body with `call.parser`.
///
/// Only the network step is wrapped. Validation and parsing run after the chain.
///
/// - seealso: `Call`, `Response`, `Middleware`, `ResponseValidator`, `EndpointsError`
public actor Client {
    /// The URL that relative request URLs are resolved against.
    public let baseURL: URL

    /// The middleware around the network call. The first element is the outermost.
    public let middleware: [any Middleware]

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
    ///   - middleware: Steps around the network call, in order. The first is the outermost.
    ///     The default is empty, and the request goes straight to the network.
    ///   - validators: Rules that every response must pass. The default accepts status codes 200 to 299.
    ///     Pass an empty array to accept every response.
    ///   - urlSession: The session that sends requests. If `nil`, the client creates one.
    ///   - debug: Logs the cURL command, the response and the body.
    ///     Never enable it for calls that carry secrets in release builds.
    public init(
        baseURL: URL,
        middleware: [any Middleware] = [],
        validators: [any ResponseValidator] = [StatusCodeValidator()],
        urlSession: URLSession? = nil,
        debug: Bool = false
    ) {
        self.baseURL = baseURL
        self.middleware = middleware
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
        var stage = Stage.encoding
        var failedResponse: HTTPURLResponse?
        var failedData: Data?
        let capture = NetworkCapture()

        do {
            try Task.checkCancellation()
            let urlRequest = try resolve(call.request.urlRequest)

            stage = .middleware
            let (data, response) = try await chain(for: call, capture: capture)(urlRequest)
            failedData = data
            failedResponse = response

            stage = .validation
            try await call.validate(response: response, data: data) // request-specific validation
            for validator in validators { // client-wide validation, stops at the first failure
                try await validator.validate(response: response, data: data)
            }

            stage = .parsing
            let value = try call.parser.parse(response: response, data: data)
            try Task.checkCancellation()
            return Response(value: value, response: response)
        } catch let cancellation as CancellationError {
            throw cancellation
        } catch {
            if Task.isCancelled, EndpointsError.isCancellation(error) {
                throw CancellationError()
            }

            let captured = await capture.snapshot()
            let response = failedResponse ?? captured.response
            let data = failedData ?? captured.data

            switch error {
            case let existing as EndpointsError:
                throw EndpointsError(
                    reason: existing.reason,
                    response: existing.response ?? response,
                    data: existing.data ?? data
                )
            case let status as StatusCodeError where stage != .middleware:
                throw EndpointsError(reason: .status(status), response: response, data: data)
            case let transport as URLError:
                throw EndpointsError(reason: .transport(transport), response: response, data: data)
            default:
                let reason: EndpointsError.Reason = switch stage {
                case .encoding: .encoding(error)
                case .middleware: .middleware(error)
                case .validation: .validation(error)
                case .parsing: .parsing(error)
                }
                throw EndpointsError(reason: reason, response: response, data: data)
            }
        }
    }

    /// Wraps the network step in the middleware, with the first middleware outermost.
    /// Without middleware, this is the network step.
    private func chain(for call: some Call, capture: NetworkCapture) -> Next {
        let urlSession = urlSession
        let debug = debug

        let network: Next = { request in
            try Task.checkCancellation()

            let data: Data
            let rawResponse: URLResponse
            do {
                (data, rawResponse) = try await urlSession.data(for: request)
            } catch let cancellation as CancellationError {
                throw cancellation
            } catch let error as URLError {
                throw error
            } catch {
                throw EndpointsError(reason: .transport(URLError(.unknown, userInfo: [NSUnderlyingErrorKey: error])))
            }

            guard let response = rawResponse as? HTTPURLResponse else {
                Logger.default.debug("no response.")
                await capture.record(response: nil, data: data)
                throw EndpointsError(reason: .invalidResponse, data: data)
            }
            await capture.record(response: response, data: data)

            if debug {
                var message = ""
                message += "\(request.cURLRepresentation)\n"
                message += "\(response.debugDescription)\n"
                message += "\(data.debugDescription(encoding: response.stringEncoding))"

                Logger.default.debug("\(message, privacy: .private)")
            }

            return (data, response)
        }

        let attempts = AttemptCounter(layers: middleware.count)
        var next = network
        for index in middleware.indices.reversed() {
            let layer = middleware[index]
            let downstream = next
            next = { request in
                let context = await RequestContext(call: call, attempt: attempts.enter(index))
                return try await layer.handle(request, context: context, next: downstream)
            }
        }
        return next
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

/// The step of `send(_:)` that was running, which decides how an unrecognized error is classified.
private enum Stage {
    case encoding, middleware, validation, parsing
}

/// Counts how many times a request has entered each middleware during one `send(_:)`.
private actor AttemptCounter {
    private var counts: [Int]

    init(layers: Int) {
        self.counts = Array(repeating: 0, count: layers)
    }

    func enter(_ layer: Int) -> Int {
        counts[layer] += 1
        return counts[layer]
    }
}

/// Keeps the last response that the network step received, so an error thrown by a
/// middleware after the network step still carries the response and body.
private actor NetworkCapture {
    private var response: HTTPURLResponse?
    private var data: Data?

    func record(response: HTTPURLResponse?, data: Data) {
        self.response = response
        self.data = data
    }

    func snapshot() -> (response: HTTPURLResponse?, data: Data?) {
        (response, data)
    }
}
