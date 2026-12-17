// Copyright © 2023 DIAMIR. All Rights Reserved.

import Endpoints
import EndpointsTesting
import Foundation
import Testing

struct AuthMiddlewareTests {
    // MARK: Attaching the token

    @Test func attachesTheCurrentToken() async throws {
        let tokens = TestTokens()
        let mock = makeServer(accepting: "Bearer t1")
        let client = try makeClient([AuthMiddleware(provider: tokens), mock])

        let result = try await client.send(makeCall())

        #expect(result.value == "ok")
        #expect(await authorizations(of: mock) == ["Bearer t1"])
        #expect(await tokens.refreshCount == 0)
    }

    @Test func usesTheConfiguredScheme() async throws {
        let mock = makeServer(accepting: "Token t1")
        let client = try makeClient([AuthMiddleware(provider: TestTokens(), scheme: "Token"), mock])

        try await client.send(makeCall())

        #expect(await authorizations(of: mock) == ["Token t1"])
    }

    @Test func replacesAnAuthorizationHeaderThatTheRequestHas() async throws {
        let mock = makeServer(accepting: "Bearer t1")
        let client = try makeClient([AuthMiddleware(provider: TestTokens()), mock])
        let call = AnyCall<StringParser>(Request(.get, "me", header: ["Authorization": "Basic abc"]))

        try await client.send(call)

        #expect(await authorizations(of: mock) == ["Bearer t1"])
    }

    @Test func withoutATokenTheRequestGoesOutUntouchedAndNeverRefreshes() async throws {
        let tokens = TestTokens(token: nil)
        let mock = makeServer(accepting: "Bearer t2")
        let client = try makeClient([AuthMiddleware(provider: tokens), mock])

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await client.send(makeCall())
        })

        #expect(error.statusCode == 401)
        #expect(await authorizations(of: mock) == [nil])
        #expect(await tokens.refreshCount == 0)
    }

    @Test func callMarkedNoAuthenticationGoesOutUntouchedAndNeverRefreshes() async throws {
        let tokens = TestTokens()
        let mock = makeServer(accepting: "Bearer t2")
        let client = try makeClient([AuthMiddleware(provider: tokens), mock])

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await client.send(makeCall(attributes: [.noAuthentication]))
        })

        #expect(error.statusCode == 401)
        #expect(await authorizations(of: mock) == [nil])
        #expect(await tokens.refreshCount == 0)
    }

    // MARK: Refreshing

    @Test func rejectedRequestRefreshesAndRetriesOnceWithTheNewToken() async throws {
        let tokens = TestTokens()
        let mock = makeServer(accepting: "Bearer t2")
        let client = try makeClient([AuthMiddleware(provider: tokens), mock])

        let result = try await client.send(makeCall())

        #expect(result.value == "ok")
        #expect(await authorizations(of: mock) == ["Bearer t1", "Bearer t2"])
        #expect(await tokens.rejectedTokens == ["t1"])
    }

    @Test func secondRejectionIsReturnedAsAStatusAfterExactlyTwoSends() async throws {
        let tokens = TestTokens()
        let mock = makeServer(accepting: "Bearer never")
        let client = try makeClient([AuthMiddleware(provider: tokens), mock])

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await client.send(makeCall())
        })

        guard case .status(.unacceptable(401, nil)) = error.reason else {
            Issue.record("Expected a status failure, got \(error.reason)")
            return
        }
        #expect(await mock.requests.count == 2)
        #expect(await tokens.refreshCount == 1)
    }

    @Test func requestRejectedAfterAnotherRefreshRetriesWithTheCurrentTokenWithoutRefreshing() async throws {
        let tokens = TestTokens()
        let mock = makeServer(accepting: "Bearer t2")
        // Another request refreshes while this one is on its way.
        let refreshedElsewhere = InlineMiddleware { request, _, next in
            await tokens.set("t2")
            return try await next(request)
        }
        let client = try makeClient([AuthMiddleware(provider: tokens), refreshedElsewhere, mock])

        let result = try await client.send(makeCall())

        #expect(result.value == "ok")
        #expect(await authorizations(of: mock) == ["Bearer t1", "Bearer t2"])
        #expect(await tokens.refreshCount == 0)
    }

    @Test func status403DoesNotRefreshByDefault() async throws {
        let tokens = TestTokens()
        let mock = makeServer(accepting: "Bearer t2", rejecting: 403)
        let client = try makeClient([AuthMiddleware(provider: tokens), mock])

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await client.send(makeCall())
        })

        #expect(error.statusCode == 403)
        #expect(await tokens.refreshCount == 0)
    }

    @Test func customShouldRefreshCanAccept403() async throws {
        let tokens = TestTokens()
        let mock = makeServer(accepting: "Bearer t2", rejecting: 403)
        let middleware = AuthMiddleware(provider: tokens, shouldRefresh: { [401, 403].contains($0.statusCode) })
        let client = try makeClient([middleware, mock])

        let result = try await client.send(makeCall())

        #expect(result.value == "ok")
        #expect(await tokens.refreshCount == 1)
    }

    // MARK: Signed out

    @Test func requestRejectedAfterTheUserSignedOutIsReturnedAsAStatusWithoutRefreshing() async throws {
        let tokens = TestTokens()
        let failures = ErrorLog()
        let mock = makeServer(accepting: "Bearer t2")
        // The user signs out while this request is on its way.
        let signedOut = InlineMiddleware { request, _, next in
            await tokens.set(nil)
            return try await next(request)
        }
        let middleware = AuthMiddleware(provider: tokens, onAuthenticationFailure: { await failures.record($0) })
        let client = try makeClient([middleware, signedOut, mock])

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await client.send(makeCall())
        })

        #expect(error.statusCode == 401)
        #expect(await mock.requests.count == 1)
        #expect(await tokens.refreshCount == 0)
        #expect(await failures.errors.isEmpty)
    }

    @Test func rejectionAfterAFailedRefreshAndSignOutDoesNotRefreshOrReportAgain() async throws {
        let tokens = TestTokens(failure: RefreshFailure.expired)
        let failures = ErrorLog()
        let authorizer = TokenAuthorizer(
            provider: tokens,
            onAuthenticationFailure: { error in
                await failures.record(error)
                await tokens.set(nil)
            }
        )
        let client = try makeClient([AuthMiddleware(authorizer: authorizer), makeServer(accepting: "Bearer t2")])
        let url = try #require(URL(string: "https://api.example.com/file"))
        let early = try await authorizer.authorize(URLRequest(url: url))

        await #expect(throws: EndpointsError.self) { try await client.send(makeCall()) }
        let retry = try await authorizer.refresh(after: early)

        #expect(retry == nil)
        #expect(await tokens.refreshCount == 1)
        #expect(await failures.errors.count == 1)
    }

    @Test func authorizerDoesNotRefreshARequestThatHadNoToken() async throws {
        let tokens = TestTokens(token: nil)
        let authorizer = TokenAuthorizer(provider: tokens)
        let url = try #require(URL(string: "https://api.example.com/file"))

        let first = try await authorizer.authorize(URLRequest(url: url))
        let retry = try await authorizer.refresh(after: first)

        #expect(first.token == nil)
        #expect(retry == nil)
        #expect(await tokens.refreshCount == 0)
    }

    // MARK: Single flight

    @Test func twentyConcurrentRejectionsShareOneRefresh() async throws {
        let tokens = TestTokens(gated: true)
        let rejections = Counter()
        let failures = ErrorLog()
        let mock = makeServer(accepting: "Bearer t2", rejections: rejections)
        let middleware = AuthMiddleware(provider: tokens, onAuthenticationFailure: { await failures.record($0) })
        let client = try makeClient([middleware, mock])

        let values = try await withThrowingTaskGroup(of: String.self) { group in
            for _ in 0 ..< 20 {
                group.addTask { try await client.send(makeCall()).value }
            }
            // The refresh stays closed until every request has been rejected.
            try await waitUntil("all requests to be rejected") { rejections.value == 20 }
            try await Task.sleep(nanoseconds: 50_000_000)
            await tokens.openGate()
            var values: [String] = []
            for try await value in group {
                values.append(value)
            }
            return values
        }

        #expect(values == Array(repeating: "ok", count: 20))
        #expect(await tokens.refreshCount == 1)
        #expect(await tokens.rejectedTokens == ["t1"])
        #expect(await mock.requests.count == 40)
        #expect(await failures.errors.isEmpty)
    }

    @Test func failedRefreshFailsEveryWaitingRequestAndReportsOnce() async throws {
        let tokens = TestTokens(failure: RefreshFailure.expired, gated: true)
        let rejections = Counter()
        let failures = ErrorLog()
        let mock = makeServer(accepting: "Bearer t2", rejections: rejections)
        let middleware = AuthMiddleware(provider: tokens, onAuthenticationFailure: { await failures.record($0) })
        let client = try makeClient([middleware, mock])

        let errors = await withTaskGroup(of: EndpointsError?.self) { group in
            for _ in 0 ..< 20 {
                group.addTask {
                    do {
                        try await client.send(makeCall())
                        return nil
                    } catch {
                        return error as? EndpointsError
                    }
                }
            }
            try? await waitUntil("all requests to be rejected") { rejections.value == 20 }
            try? await Task.sleep(nanoseconds: 50_000_000)
            await tokens.openGate()
            var errors: [EndpointsError?] = []
            for await error in group {
                errors.append(error)
            }
            return errors
        }

        #expect(errors.count == 20)
        for error in errors {
            guard case .middleware? = error?.reason else {
                Issue.record("Expected a middleware failure, got \(String(describing: error?.reason))")
                continue
            }
            #expect(error?.error(as: RefreshFailure.self) == .expired)
        }
        #expect(await failures.errors.count == 1)
        #expect(await failures.errors.first as? RefreshFailure == .expired)
        #expect(await tokens.refreshCount == 1)
    }

    @Test func refreshThatThrowsAURLErrorIsATransportFailure() async throws {
        let tokens = TestTokens(failure: URLError(.notConnectedToInternet))
        let client = try makeClient([AuthMiddleware(provider: tokens), makeServer(accepting: "Bearer t2")])

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await client.send(makeCall())
        })

        #expect(error.urlError?.code == .notConnectedToInternet)
    }

    @Test func cancellingOneWaitingRequestLeavesTheRefreshAndTheOthersRunning() async throws {
        let tokens = TestTokens(gated: true)
        let rejections = Counter()
        let mock = makeServer(accepting: "Bearer t2", rejections: rejections)
        let client = try makeClient([AuthMiddleware(provider: tokens), mock])

        let requests = (0 ..< 3).map { _ in Task { try await client.send(makeCall()).value } }
        try await waitUntil("all requests to be rejected") { rejections.value == 3 }
        try await Task.sleep(nanoseconds: 50_000_000)
        requests[0].cancel()
        await tokens.openGate()

        await #expect(throws: CancellationError.self) { try await requests[0].value }
        #expect(try await requests[1].value == "ok")
        #expect(try await requests[2].value == "ok")
        #expect(await tokens.refreshCount == 1)
    }

    @Test func cancellingTheRequestThatStartedTheRefreshDoesNotCancelTheRefresh() async throws {
        let tokens = TestTokens(gated: true)
        let rejections = Counter()
        let mock = makeServer(accepting: "Bearer t2", rejections: rejections)
        let client = try makeClient([AuthMiddleware(provider: tokens), mock])

        let starter = Task { try await client.send(makeCall()).value }
        try await waitUntil("the refresh to start") { await tokens.refreshCount == 1 }
        starter.cancel()
        let joiner = Task { try await client.send(makeCall()).value }
        try await waitUntil("the second request to be rejected") { rejections.value == 2 }
        try await Task.sleep(nanoseconds: 50_000_000)
        await tokens.openGate()

        await #expect(throws: CancellationError.self) { try await starter.value }
        #expect(try await joiner.value == "ok")
        #expect(await tokens.refreshCount == 1)
    }

    // MARK: TokenAuthorizer

    @Test func authorizerSharesOneRefreshAcrossConcurrentCallers() async throws {
        let tokens = TestTokens(gated: true)
        let authorizer = TokenAuthorizer(provider: tokens)
        let first = try await authorizer
            .authorize(URLRequest(url: #require(URL(string: "https://api.example.com/file"))))

        let headers = try await withThrowingTaskGroup(of: String?.self) { group in
            for _ in 0 ..< 20 {
                group.addTask {
                    try await authorizer.refresh(after: first)?.request.value(forHTTPHeaderField: "Authorization")
                }
            }
            try await waitUntil("the refresh to start") { await tokens.refreshCount == 1 }
            try await Task.sleep(nanoseconds: 50_000_000)
            await tokens.openGate()
            var headers: [String?] = []
            for try await header in group {
                headers.append(header)
            }
            return headers
        }

        #expect(first.token == "t1")
        #expect(headers == Array(repeating: "Bearer t2", count: 20))
        #expect(await tokens.refreshCount == 1)
    }

    @Test func requestBuiltByHandUsesTheRefreshOfTheMiddleware() async throws {
        let tokens = TestTokens()
        let authorizer = TokenAuthorizer(provider: tokens)
        let client = try makeClient([AuthMiddleware(authorizer: authorizer), makeServer(accepting: "Bearer t2")])
        let url = try #require(URL(string: "https://api.example.com/file"))
        let download = try await authorizer.authorize(URLRequest(url: url))

        try await client.send(makeCall())
        let retry = try await authorizer.refresh(after: download)

        #expect(retry?.request.value(forHTTPHeaderField: "Authorization") == "Bearer t2")
        #expect(await tokens.refreshCount == 1)
    }

    @Test func authorizerSendsOnceMoreAfterARefresh() async throws {
        let tokens = TestTokens()
        let authorizer = TokenAuthorizer(provider: tokens)
        let url = try #require(URL(string: "https://api.example.com/me"))

        let (data, response) = try await authorizer.send(URLRequest(url: url), using: { request in
            let response = HTTPURLResponse(
                url: url,
                statusCode: request.value(forHTTPHeaderField: "Authorization") == "Bearer t2" ? 200 : 401,
                httpVersion: nil,
                headerFields: nil
            )
            return try (Data(), #require(response))
        })

        #expect(data.isEmpty)
        #expect(response.statusCode == 200)
        #expect(await tokens.refreshCount == 1)
    }
}

// MARK: - Helpers

private enum RefreshFailure: Error, Equatable {
    case expired
}

private struct TimedOut: Error {}

private func makeClient(_ middleware: [any Middleware]) throws -> Client {
    try Client(
        baseURL: #require(URL(string: "https://api.example.com/v1/")),
        middleware: middleware,
        validators: [StatusCodeValidator()]
    )
}

private func makeCall(attributes: RequestAttributes = []) -> AnyCall<StringParser> {
    AnyCall(Request(.get, "me"), attributes: attributes)
}

/// Answers `rejecting` to every request whose `Authorization` header is not `header`.
/// The answer depends on the request, because a response list is not stable under concurrency.
private func makeServer(
    accepting header: String,
    rejecting status: Int = 401,
    rejections: Counter = Counter()
) -> MockMiddleware {
    MockMiddleware([
        .request(.get, "me", respond: { request in
            guard request.value(forHTTPHeaderField: "Authorization") == header else {
                rejections.increment()
                return .status(status)
            }
            return .text("ok")
        })
    ])
}

private func authorizations(of mock: MockMiddleware) async -> [String?] {
    await mock.requests.map { $0.value(forHTTPHeaderField: "Authorization") }
}

private func waitUntil(_ description: String, _ condition: @Sendable () async -> Bool) async throws {
    for _ in 0 ..< 5000 {
        if await condition() {
            return
        }
        try await Task.sleep(nanoseconds: 1_000_000)
    }
    Issue.record("Timed out waiting for \(description)")
    throw TimedOut()
}

/// A counter that stub closures can increment, because those closures are synchronous.
/// `@unchecked Sendable` is safe here: the lock guards the only mutable state.
private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    var value: Int {
        lock.withLock { count }
    }

    func increment() {
        lock.withLock { count += 1 }
    }
}

private actor ErrorLog {
    private(set) var errors: [any Error] = []

    func record(_ error: any Error) {
        errors.append(error)
    }
}

/// A token store with a refresh that can be held closed until the test opens the gate.
private actor TestTokens: TokenProvider {
    private var token: String?
    private let failure: (any Error)?
    private var gateIsOpen: Bool
    private var waiting: [CheckedContinuation<Void, Never>] = []
    private(set) var refreshCount = 0
    private(set) var rejectedTokens: [String?] = []

    init(token: String? = "t1", failure: (any Error)? = nil, gated: Bool = false) {
        self.token = token
        self.failure = failure
        self.gateIsOpen = !gated
    }

    func currentToken() -> String? {
        token
    }

    func set(_ token: String?) {
        self.token = token
    }

    func refreshToken(replacing rejected: String?) async throws -> String {
        refreshCount += 1
        rejectedTokens.append(rejected)
        if !gateIsOpen {
            await withCheckedContinuation { waiting.append($0) }
        }
        if let failure {
            throw failure
        }
        let fresh = "t\(refreshCount + 1)"
        token = fresh
        return fresh
    }

    func openGate() {
        gateIsOpen = true
        for continuation in waiting {
            continuation.resume()
        }
        waiting = []
    }
}
