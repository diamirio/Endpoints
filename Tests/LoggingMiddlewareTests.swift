// Copyright © 2023 DIAMIR. All Rights Reserved.

@testable import Endpoints
import EndpointsTesting
import Foundation
import OSLog
import Testing

struct LoggingMiddlewareTests {
    private static let secret = "SECRET-TOKEN"

    // MARK: Redaction

    @Test func secretIsNotPrintedByAnyOutputByDefault() async throws {
        let log = LogCollector()
        let request = Request(.get, "me", header: [
            "Authorization": "Bearer \(Self.secret)",
            "Cookie": "session=\(Self.secret)",
            "Proxy-Authorization": "Basic \(Self.secret)"
        ])
        let server = makeServer(headers: ["Set-Cookie": "session=\(Self.secret)", "Content-Type": "text/plain"])
        let client = try makeClient([LoggingMiddleware(sink: log.sink), server])

        try await client.send(AnyCall<DataResponseParser>(request))

        let response = try makeResponse(headers: ["Set-Cookie": "session=\(Self.secret)"])
        let outputs = log.messages + [
            request.debugDescription,
            request.cURLRepresentation,
            request.cURLRepresentation(prettyPrinted: false),
            response.debugDescription,
            URLSessionTaskResult(response: response, data: Data()).debugDescription
        ]
        #expect(outputs.count == 7)
        for output in outputs {
            #expect(!output.contains(Self.secret))
        }
        #expect(request.debugDescription.contains("Authorization: <redacted>"))
        #expect(response.debugDescription.contains("Set-Cookie: <redacted>"))
        #expect(log.messages.joined().contains("Set-Cookie: <redacted>"))
    }

    @Test func headerNamesStayVisibleAndOtherHeadersArePrinted() async throws {
        let log = LogCollector()
        let request = Request(
            .get,
            "me",
            header: ["Authorization": "Bearer \(Self.secret)", "Accept": "application/json"]
        )
        let client = try makeClient([LoggingMiddleware(sink: log.sink), makeServer()])

        try await client.send(AnyCall<DataResponseParser>(request))

        let text = log.messages[0]
        #expect(text.contains("Authorization: <redacted>"))
        #expect(text.contains("Accept: application/json"))
    }

    @Test func matchingIgnoresTheCaseOfTheHeaderName() async throws {
        let log = LogCollector()
        let request = Request(.get, "me", header: [
            "authorization": "Bearer \(Self.secret)",
            "COOKIE": Self.secret,
            "proxy-authorization": Self.secret
        ])
        let server = makeServer(headers: ["set-cookie": Self.secret])
        let client = try makeClient([LoggingMiddleware(sink: log.sink), server])

        try await client.send(AnyCall<DataResponseParser>(request))

        #expect(!log.messages.joined().contains(Self.secret))
        #expect(!request.cURLRepresentation.contains(Self.secret))
    }

    @Test func emptyRedactedHeadersPrintTheRealValues() async throws {
        let log = LogCollector()
        let request = Request(.get, "me", header: ["Authorization": "Bearer \(Self.secret)"])
        let server = makeServer(headers: ["Set-Cookie": "session=\(Self.secret)"])
        let client = try makeClient([LoggingMiddleware(sink: log.sink, redactedHeaders: []), server])

        try await client.send(AnyCall<DataResponseParser>(request))

        #expect(log.messages[0].contains("Authorization: Bearer \(Self.secret)"))
        #expect(log.messages[1].contains("Set-Cookie: session=\(Self.secret)"))
        #expect(request.cURLRepresentation(prettyPrinted: false, redactedHeaders: []).contains(Self.secret))
        let response = try makeResponse(headers: ["Set-Cookie": Self.secret])
        #expect(response.debugDescription(redactedHeaders: []).contains(Self.secret))
    }

    @Test func customRedactedHeadersReplaceTheDefaults() async throws {
        let log = LogCollector()
        let request = Request(.get, "me", header: ["x-api-key": "KEY-123", "Authorization": "Bearer \(Self.secret)"])
        let client = try makeClient([LoggingMiddleware(sink: log.sink, redactedHeaders: ["X-Api-Key"]), makeServer()])

        try await client.send(AnyCall<DataResponseParser>(request))

        #expect(!log.messages[0].contains("KEY-123"))
        #expect(log.messages[0].contains("Authorization: Bearer \(Self.secret)"))
    }

    // MARK: Bodies

    @Test func bodiesAreNotLoggedByDefault() async throws {
        let log = LogCollector()
        let request = Request(.post, "me", body: Data("REQUEST-BODY".utf8))
        let client = try makeClient([LoggingMiddleware(sink: log.sink), makeServer(body: Data("RESPONSE-BODY".utf8))])

        try await client.send(AnyCall<DataResponseParser>(request))

        #expect(!log.messages.joined().contains("REQUEST-BODY"))
        #expect(!log.messages.joined().contains("RESPONSE-BODY"))
    }

    @Test func bodiesAreLoggedWhenRequestedAndCutAtTheLimit() async throws {
        let log = LogCollector()
        let request = Request(.post, "me", body: Data("0123456789ABCDEFGHIJ".utf8))
        let server = makeServer(body: Data("abcdefghij0123456789".utf8))
        let client = try makeClient([LoggingMiddleware(sink: log.sink, logBodies: true, maxBodyLength: 10), server])

        try await client.send(AnyCall<DataResponseParser>(request))

        #expect(log.messages[0].contains("0123456789..."))
        #expect(!log.messages[0].contains("ABCDEF"))
        #expect(log.messages[0].contains("truncated, 20 bytes in total"))
        #expect(log.messages[1].contains("abcdefghij..."))
        #expect(!log.messages[1].contains("0123456789"))
    }

    @Test func bodyUnderTheLimitIsLoggedInFull() async throws {
        let log = LogCollector()
        let client = try makeClient([
            LoggingMiddleware(sink: log.sink, logBodies: true),
            makeServer(body: Data("short".utf8))
        ])

        try await client.send(AnyCall<DataResponseParser>(Request(.get, "me")))

        #expect(log.messages[1].hasSuffix("short"))
        #expect(!log.messages[1].contains("truncated"))
    }

    @Test func responseBodyIsDecodedWithTheEncodingOfTheResponse() async throws {
        let log = LogCollector()
        let latin1 = try #require("café".data(using: .isoLatin1))
        let server = makeServer(headers: ["Content-Type": "text/plain; charset=iso-8859-1"], body: latin1)
        let client = try makeClient([LoggingMiddleware(sink: log.sink, logBodies: true), server])

        try await client.send(AnyCall<DataResponseParser>(Request(.get, "me")))

        #expect(log.messages[1].hasSuffix("café"))
    }

    @Test func bodyThatIsNotTextIsLoggedAsItsSize() async throws {
        let log = LogCollector()
        let binary = Data([0xFF, 0xFE, 0xFD, 0xFC])
        let client = try makeClient([LoggingMiddleware(sink: log.sink, logBodies: true), makeServer(body: binary)])

        try await client.send(AnyCall<DataResponseParser>(Request(.post, "me", body: binary)))

        #expect(log.messages[0].hasSuffix("<4 bytes>"))
        #expect(log.messages[1].hasSuffix("<4 bytes>"))
    }

    // MARK: Output

    @Test func successLogsTheRequestThenTheStatusDurationAndSize() async throws {
        let log = LogCollector()
        let client = try makeClient([LoggingMiddleware(sink: log.sink), makeServer(body: Data("ok".utf8))])

        try await client.send(AnyCall<DataResponseParser>(Request(.get, "me")))

        #expect(log.messages.count == 2)
        #expect(log.messages[0].hasPrefix("--> GET https://api.example.com/v1/me"))
        let response = log.messages[1]
        #expect(response.hasPrefix("<-- 200 GET https://api.example.com/v1/me ("))
        #expect(response.contains(" ms, 2 bytes)"))
    }

    @Test func messagesUseTheConfiguredLevel() async throws {
        let log = LogCollector()
        let client = try makeClient([LoggingMiddleware(sink: log.sink, level: .info), makeServer()])

        try await client.send(AnyCall<DataResponseParser>(Request(.get, "me")))

        #expect(log.levels == [.info, .info])
    }

    @Test func urlErrorIsLoggedWithItsCodeAndRethrownUnchanged() async throws {
        let log = LogCollector()
        let mock = MockMiddleware([.request(.get, "me", respond: [.failure(URLError(.notConnectedToInternet))])])
        let client = try makeClient([LoggingMiddleware(sink: log.sink), mock])

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await client.send(AnyCall<DataResponseParser>(Request(.get, "me")))
        })

        #expect(error.urlError?.code == .notConnectedToInternet)
        #expect(log.messages.count == 2)
        #expect(log.messages[1].hasPrefix("<-- failed GET https://api.example.com/v1/me ("))
        #expect(log.messages[1].contains("URLError \(URLError.Code.notConnectedToInternet.rawValue)"))
    }

    @Test func otherErrorsAreLoggedAndStayMiddlewareFailures() async throws {
        let log = LogCollector()
        let failing = InlineMiddleware { _, _, _ in throw SampleFailure.broken }
        let client = try makeClient([LoggingMiddleware(sink: log.sink), failing])

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await client.send(AnyCall<DataResponseParser>(Request(.get, "me")))
        })

        #expect(error.error(as: SampleFailure.self) == .broken)
        #expect(log.messages[1].contains("broken"))
    }

    @Test func cancellationIsLoggedAndThrownUnchanged() async throws {
        let log = LogCollector()
        let cancelling = InlineMiddleware { _, _, _ in throw CancellationError() }
        let client = try makeClient([LoggingMiddleware(sink: log.sink), cancelling])

        await #expect(throws: CancellationError.self) {
            try await client.send(AnyCall<DataResponseParser>(Request(.get, "me")))
        }

        #expect(log.messages[1].contains("cancelled"))
    }

    @Test func rejectedResponseIsLoggedAsAResponseNotAnError() async throws {
        let log = LogCollector()
        let client = try makeClient([LoggingMiddleware(sink: log.sink), makeServer(status: 401)])

        await #expect(throws: EndpointsError.self) {
            try await client.send(AnyCall<DataResponseParser>(Request(.get, "me")))
        }

        #expect(log.messages[1].hasPrefix("<-- 401 GET"))
    }

    @Test func publicInitializerWritesToALogger() async throws {
        let client = try makeClient([
            LoggingMiddleware(logger: Logger(subsystem: "test", category: "test")),
            makeServer()
        ])

        let result = try await client.send(AnyCall<DataResponseParser>(Request(.get, "me")))

        #expect(result.statusCode == 200)
    }

    // MARK: Placement

    @Test func loggingAboveAuthMiddlewareLogsTheRequestWithoutAToken() async throws {
        let log = LogCollector()
        let tokens = Tokens()
        let server = makeServer(requiring: "Bearer t2")
        let client = try makeClient([LoggingMiddleware(sink: log.sink), AuthMiddleware(provider: tokens), server])

        try await client.send(AnyCall<DataResponseParser>(Request(.get, "me")))

        #expect(log.messages.count == 2)
        #expect(!log.messages[0].contains("Authorization"))
        #expect(log.messages[1].hasPrefix("<-- 200"))
    }

    @Test func loggingBelowAuthMiddlewareLogsTheTokenRedactedAndTheRetry() async throws {
        let log = LogCollector()
        let tokens = Tokens()
        let server = makeServer(requiring: "Bearer t2")
        let client = try makeClient([AuthMiddleware(provider: tokens), LoggingMiddleware(sink: log.sink), server])

        try await client.send(AnyCall<DataResponseParser>(Request(.get, "me")))

        #expect(log.messages.count == 4)
        #expect(log.messages[0].contains("Authorization: <redacted>"))
        #expect(log.messages[1].hasPrefix("<-- 401"))
        #expect(log.messages[2].contains("Authorization: <redacted>"))
        #expect(log.messages[3].hasPrefix("<-- 200"))
        #expect(!log.messages.joined().contains("t1"))
        #expect(!log.messages.joined().contains("t2"))
    }
}

// MARK: - Helpers

private enum SampleFailure: Error, Equatable {
    case broken
}

private func makeResponse(headers: [String: String]) throws -> HTTPURLResponse {
    let url = try #require(URL(string: "https://api.example.com/"))
    return try #require(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: headers))
}

private func makeClient(_ middleware: [any Middleware]) throws -> Client {
    try Client(
        baseURL: #require(URL(string: "https://api.example.com/v1/")),
        middleware: middleware,
        validators: [StatusCodeValidator()]
    )
}

/// Answers every request with the given response.
private func makeServer(status: Int = 200, headers: [String: String] = [:], body: Data = Data()) -> InlineMiddleware {
    InlineMiddleware { request, _, _ in
        let response = HTTPURLResponse(
            url: request.url ?? URL(fileURLWithPath: "/"),
            statusCode: status,
            httpVersion: "HTTP/1.1",
            headerFields: headers
        )
        return try (body, #require(response))
    }
}

/// Answers 200 for a request with the given `Authorization` header and 401 for all others.
private func makeServer(requiring header: String) -> MockMiddleware {
    MockMiddleware([
        .request(.get, "me", respond: { request in
            request.value(forHTTPHeaderField: "Authorization") == header ? .text("ok") : .status(401)
        })
    ])
}

private actor Tokens: TokenProvider {
    private var token: String? = "t1"

    func currentToken() -> String? {
        token
    }

    func refreshToken(replacing _: String?) -> String {
        token = "t2"
        return "t2"
    }
}

/// Collects log messages. `@unchecked Sendable` is safe here: the lock guards the only mutable state.
private final class LogCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var entries: [(level: OSLogType, message: String)] = []

    var messages: [String] {
        lock.withLock { entries.map(\.message) }
    }

    var levels: [OSLogType] {
        lock.withLock { entries.map(\.level) }
    }

    var sink: LoggingMiddleware.Sink {
        { [self] level, message in
            lock.withLock { entries.append((level, message)) }
        }
    }
}
