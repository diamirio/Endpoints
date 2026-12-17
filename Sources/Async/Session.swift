// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation
import OSLog

public actor Session<CL: Client> {
    public let client: CL
    public let urlSession: URLSession
    public let debug: Bool

    private let ownsURLSession: Bool

    /// If you supply a `URLSession`, you manage its lifetime.
    /// Otherwise, `Session` creates and owns the `URLSession`.
    /// When `Session` deinitializes, it invalidates the `URLSession` it owns without canceling outstanding tasks.
    public init(
        with client: CL,
        using urlSession: URLSession? = nil,
        debug: Bool = false
    ) {
        self.client = client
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

    /// - Throws: `CancellationError` for task cancellation or `EndpointsError` for any other failure.
    @discardableResult
    public func dataTask<C: Call>(
        for call: C
    ) async throws -> (C.Parser.OutputType, HTTPURLResponse) {
        var classify: (any Error) -> EndpointsError.Reason = {
            .transport(URLError(.unknown, userInfo: [NSUnderlyingErrorKey: $0]))
        }
        var failedResponse: HTTPURLResponse?
        var failedData: Data?
        var encoded = false

        do {
            try Task.checkCancellation()
            let urlRequest = try await client.encode(call: call)
            encoded = true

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
            try await client.validate(response: response, data: data) // global validation

            classify = EndpointsError.Reason.parsing
            let value = try await client.parse(response: response, data: data, for: call)
            try Task.checkCancellation()
            return (value, response)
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
            case _ where !encoded:
                throw EndpointsError(reason: .encoding(error))
            case let status as StatusCodeError:
                throw EndpointsError(reason: .status(status), response: failedResponse, data: failedData)
            case let transport as URLError:
                throw EndpointsError(reason: .transport(transport), response: failedResponse, data: failedData)
            default:
                throw EndpointsError(reason: classify(error), response: failedResponse, data: failedData)
            }
        }
    }
}

public final class URLSessionDelegateHandler: NSObject, URLSessionTaskDelegate {
    public func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        let message = "\(response.url?.absoluteString ?? "") -> redirected to -> \(request.url?.absoluteString ?? "")"

        Logger.default.debug("\(message, privacy: .private)")

        completionHandler(request)
    }
}
