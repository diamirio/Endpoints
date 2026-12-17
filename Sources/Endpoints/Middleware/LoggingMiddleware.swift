// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation
import OSLog

/// Logs each request, and then its response or the error.
///
/// ````
/// let client = Client(baseURL: baseURL, middleware: [LoggingMiddleware(logBodies: true)])
/// ````
///
/// The request is logged as it reaches this middleware, and the response or the error as it comes
/// back, with the status, the duration and the size. The middleware rethrows every error unchanged.
///
/// - The values of `Authorization`, `Proxy-Authorization`, `Cookie` and `Set-Cookie` are replaced
///   with `<redacted>`. Pass `redactedHeaders: []` to print the real values.
/// - Bodies are logged only with `logBodies`, and are cut at `maxBodyLength` characters.
/// - Place it before `AuthMiddleware` to log the request without a token, or after it to log the
///   request that is sent, with the token redacted. After it, a retry is logged as a second request.
/// - The message is logged with `privacy: .private`. Redaction covers headers only. A URL or a body
///   can still hold personal data, and a body is printed with `logBodies`.
public struct LoggingMiddleware: Middleware {
    /// The headers whose values are replaced by default.
    public static let defaultRedactedHeaders: Set<String> = HeaderRedaction.defaultNames

    /// Receives each message. The public initializer writes to a `Logger`, and tests write to an array.
    typealias Sink = @Sendable (OSLogType, String) -> Void

    private let sink: Sink
    private let level: OSLogType
    private let logBodies: Bool
    private let maxBodyLength: Int
    private let redaction: HeaderRedaction

    /// - Parameters:
    ///   - logger: Where the messages go.
    ///   - level: The level of every message.
    ///   - logBodies: Logs the request body and the response body. The default is `false`.
    ///   - maxBodyLength: The number of characters of a body that are logged. A longer body is cut.
    ///   - redactedHeaders: The names of the headers whose values are replaced with `<redacted>`,
    ///     matched without regard to case. Pass an empty set to print the real values.
    public init(
        logger: Logger = Logger(subsystem: "io.diamir.Endpoints", category: "Endpoints"),
        level: OSLogType = .debug,
        logBodies: Bool = false,
        maxBodyLength: Int = 2000,
        redactedHeaders: Set<String> = LoggingMiddleware.defaultRedactedHeaders
    ) {
        self.init(
            sink: { level, message in logger.log(level: level, "\(message, privacy: .private)") },
            level: level,
            logBodies: logBodies,
            maxBodyLength: maxBodyLength,
            redactedHeaders: redactedHeaders
        )
    }

    init(
        sink: @escaping Sink,
        level: OSLogType = .debug,
        logBodies: Bool = false,
        maxBodyLength: Int = 2000,
        redactedHeaders: Set<String> = LoggingMiddleware.defaultRedactedHeaders
    ) {
        self.sink = sink
        self.level = level
        self.logBodies = logBodies
        self.maxBodyLength = maxBodyLength
        self.redaction = HeaderRedaction(redactedHeaders)
    }

    public func handle(
        _ request: URLRequest,
        context _: RequestContext,
        next: Next
    ) async throws -> (Data, HTTPURLResponse) {
        let start = DispatchTime.now().uptimeNanoseconds
        sink(level, describe(request))
        do {
            let (data, response) = try await next(request)
            sink(level, describe(response, to: request, data: data, since: start))
            return (data, response)
        } catch {
            sink(level, describe(error, for: request, since: start))
            throw error
        }
    }

    private func describe(_ request: URLRequest) -> String {
        var lines = ["--> \(summary(of: request))"]
        for (name, value) in (request.allHTTPHeaderFields ?? [:])
            .sorted(by: { $0.key.lowercased() < $1.key.lowercased() }) {
            lines.append("\(name): \(redaction.value(value, for: name))")
        }
        if logBodies, let body = request.httpBody, let text = bodyText(body, encoding: .utf8) {
            lines.append(text)
        }
        return lines.joined(separator: "\n")
    }

    private func describe(
        _ response: HTTPURLResponse,
        to request: URLRequest,
        data: Data,
        since start: UInt64
    ) -> String {
        var lines =
            [
                "<-- \(response.statusCode) \(summary(of: request)) (\(milliseconds(since: start)) ms, \(data.count) bytes)"
            ]
        let headers = response.allHeaderFields.map { (name: String(describing: $0.key), value: $0.value) }
        for header in headers.sorted(by: { $0.name.lowercased() < $1.name.lowercased() }) {
            lines.append("\(header.name): \(redaction.value(header.value, for: header.name))")
        }
        if logBodies, let text = bodyText(data, encoding: response.stringEncoding) {
            lines.append(text)
        }
        return lines.joined(separator: "\n")
    }

    private func describe(_ error: any Error, for request: URLRequest, since start: UInt64) -> String {
        let reason = switch error {
        case is CancellationError:
            "cancelled"
        case let error as URLError:
            "URLError \(error.code.rawValue) \(error.localizedDescription)"
        default:
            String(describing: error)
        }
        return "<-- failed \(summary(of: request)) (\(milliseconds(since: start)) ms): \(reason)"
    }

    private func summary(of request: URLRequest) -> String {
        "\(request.httpMethod ?? "GET") \(request.url?.absoluteString ?? "<no url>")"
    }

    private func milliseconds(since start: UInt64) -> Int {
        Int((DispatchTime.now().uptimeNanoseconds - start) / 1_000_000)
    }

    private func bodyText(_ data: Data, encoding: String.Encoding) -> String? {
        guard !data.isEmpty else { return nil }
        guard let text = String(data: data, encoding: encoding) else { return "<\(data.count) bytes>" }
        let limit = max(0, maxBodyLength)
        guard text.count > limit else { return text }
        return "\(text.prefix(limit))... truncated, \(data.count) bytes in total"
    }
}
