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

    @discardableResult
    public func dataTask<C: Call>(
        for call: C
    ) async throws -> (C.Parser.OutputType, HTTPURLResponse) {
        let urlRequest = try await client.encode(call: call)

        let (data, response) = try await urlSession.data(for: urlRequest)

        guard let response = response as? HTTPURLResponse else {
            Logger.default.debug("no response.")
            throw EndpointsError(
                error: EndpointsParsingError.invalidData(
                    description: "Response was not a valid HTTPURLResponse"
                ),
                response: nil
            )
        }

        if debug {
            var message = ""
            message += "\(urlRequest.cURLRepresentation)\n"
            message += "\(response.debugDescription)\n"
            message += "\(data.debugDescription(encoding: response.stringEncoding))"

            Logger.default.debug("\(message, privacy: .private)")
        }

        do {
            try await call.validate(response: response, data: data) // request-specific validation
            try await client.validate(response: response, data: data) // global validation

            let value = try await client.parse(response: response, data: data, for: call)
            return (value, response)
        } catch {
            throw EndpointsError(error: error, response: response)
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
