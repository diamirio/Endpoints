// Copyright © 2023 DIAMIR. All Rights Reserved.

import Endpoints
import Foundation

/// Answers requests from stubs, so tests and SwiftUI previews run without a server.
///
/// The mock answers at the HTTP level. The validators, the parser and the error classification
/// of the real `Client` still run. Put it last in the middleware array so that the middleware
/// before it see the same results as with a real network.
///
/// ````
/// let mock = MockMiddleware([
///     .call(GetUser.self, where: { $0.id == 42 }, respond: [.json(User(id: 42, name: "Ada"))]),
///     .request(.get, "me", respond: [.status(401), .json(me)]),   // first 401, then 200
///     .call(DeleteUser.self, respond: [.status(204)])
/// ])
/// let client = Client(baseURL: baseURL, middleware: [mock])
/// ````
public final class MockMiddleware: Middleware {
    /// What to do with a request that no stub matches.
    public enum Unmatched: Sendable {
        /// Throw `MockError.unstubbed`.
        case fail

        /// Call `next`, so the request reaches the middleware after the mock, or the network.
        case passThrough
    }

    private let storage: Storage
    private let onUnmatched: Unmatched

    public init(_ stubs: [MockStub] = [], onUnmatched: Unmatched = .fail) {
        self.storage = Storage(stubs: stubs)
        self.onUnmatched = onUnmatched
    }

    /// The requests that reached the mock, in order. This includes requests that no stub matched.
    public var requests: [URLRequest] {
        get async { await storage.requests }
    }

    /// Adds a stub in front of the others, so it answers first.
    public func override(_ stub: MockStub) async {
        await storage.override(stub)
    }

    /// Restores the stubs that the mock was created with, and forgets the recorded requests.
    public func reset() async {
        await storage.reset()
    }

    public func handle(
        _ request: URLRequest,
        context: RequestContext,
        next: Next
    ) async throws -> (Data, HTTPURLResponse) {
        guard let mock = await storage.answer(for: request, context: context) else {
            switch onUnmatched {
            case .fail: throw MockError.unstubbed(request)
            case .passThrough: return try await next(request)
            }
        }

        if mock.delay > 0 {
            try await Task.sleep(nanoseconds: UInt64(mock.delay * 1_000_000_000))
        }
        if let failure = mock.failure {
            throw failure
        }

        guard let response = HTTPURLResponse(
            url: request.url ?? URL(fileURLWithPath: "/"),
            statusCode: mock.status,
            httpVersion: "HTTP/1.1",
            headerFields: mock.headers
        ) else {
            throw MockError.invalidStatusCode(mock.status)
        }
        return (mock.body, response)
    }
}

private actor Storage {
    private struct Entry {
        let stub: MockStub
        var used = 0
    }

    private let initial: [MockStub]
    private var entries: [Entry]
    private(set) var requests: [URLRequest] = []

    init(stubs: [MockStub]) {
        self.initial = stubs
        self.entries = stubs.map { Entry(stub: $0) }
    }

    func override(_ stub: MockStub) {
        entries.insert(Entry(stub: stub), at: 0)
    }

    func reset() {
        entries = initial.map { Entry(stub: $0) }
        requests = []
    }

    func answer(for request: URLRequest, context: RequestContext) -> MockResponse? {
        requests.append(request)
        guard let index = entries.firstIndex(where: { $0.stub.matches(request, context) }) else {
            return nil
        }
        let used = entries[index].used
        entries[index].used += 1

        switch entries[index].stub.responder {
        case let .list(responses):
            return responses.isEmpty ? .status(200) : responses[min(used, responses.count - 1)]
        case let .compute(respond):
            return respond(request, context)
        }
    }
}
