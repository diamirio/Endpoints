// Copyright © 2023 DIAMIR. All Rights Reserved.

@testable import Endpoints
import Foundation
import Testing

struct MiddlewareTests {
    private let baseURL = ErrorContractURLProtocol.baseURL

    private func makeClient(
        _ middleware: [any Middleware],
        validators: [any ResponseValidator] = [StatusCodeValidator()]
    ) -> Client {
        Client(
            baseURL: baseURL,
            middleware: middleware,
            validators: validators,
            urlSession: ErrorContractURLProtocol.makeSession()
        )
    }

    private func call(_ path: String, attributes: RequestAttributes = []) -> AnyCall<DataResponseParser> {
        AnyCall(Request(.get, path), attributes: attributes)
    }

    // MARK: Order and control flow

    @Test func clientWithoutMiddlewareSendsDirectly() async throws {
        let client = makeClient([])

        let result = try await client.send(call("200"))

        #expect(await client.middleware.isEmpty)
        #expect(result.value == ErrorContractURLProtocol.body)
    }

    @Test func middlewareRunsInArrayOrderWithTheFirstOutermost() async throws {
        let log = EventLog()
        let client = makeClient([Tracing("a", log), Tracing("b", log), Tracing("c", log)])

        try await client.send(call("200"))

        #expect(await log.events == ["a>", "b>", "c>", "c<", "b<", "a<"])
    }

    @Test func middlewareCanAnswerWithoutCallingNext() async throws {
        let log = EventLog()
        let canned = try #require(HTTPURLResponse(url: baseURL, statusCode: 200, httpVersion: nil, headerFields: nil))
        let answering = InlineMiddleware { _, _, _ in (Data("canned".utf8), canned) }
        // The offline path fails with a transport error, so success proves the network was not reached.
        let client = makeClient([answering, Tracing("after", log)])

        let result = try await client.send(call("offline"))

        #expect(result.value == Data("canned".utf8))
        #expect(await log.events.isEmpty)
    }

    @Test func middlewareCanCallNextTwice() async throws {
        let log = EventLog()
        let twice = InlineMiddleware { request, _, next in
            _ = try await next(request)
            return try await next(request)
        }
        let client = makeClient([twice, Tracing("inner", log)])

        try await client.send(call("200"))

        #expect(await log.events == ["inner>", "inner<", "inner>", "inner<"])
    }

    @Test func attemptCountsHowOftenARequestEntersAMiddleware() async throws {
        let log = EventLog()
        let twice = InlineMiddleware { request, context, next in
            await log.record("outer attempt \(context.attempt)")
            _ = try await next(request)
            return try await next(request)
        }
        let inner = InlineMiddleware { request, context, next in
            await log.record("inner attempt \(context.attempt)")
            return try await next(request)
        }

        try await makeClient([twice, inner]).send(call("200"))

        #expect(await log.events == ["outer attempt 1", "inner attempt 1", "inner attempt 2"])
    }

    @Test func middlewareChangesTheRequestForTheOnesAfterIt() async throws {
        let seen = RequestLog()
        let adding = InlineMiddleware { request, _, next in
            var request = request
            request.setValue("yes", forHTTPHeaderField: "X-Added")
            return try await next(request)
        }
        let client = makeClient([adding, seen])

        try await client.send(call("200"))

        let request = try #require(await seen.requests.first)
        #expect(request.value(forHTTPHeaderField: "X-Added") == "yes")
        #expect(request.url == URL(string: "200", relativeTo: baseURL)?.absoluteURL)
    }

    // MARK: Context

    @Test func contextCallCastsToTheConcreteType() async throws {
        let seen = CallLog()
        let recording = InlineMiddleware { request, context, next in
            await seen.record(context.call as? ContextCall)
            return try await next(request)
        }

        try await makeClient([recording]).send(ContextCall(id: 7))

        #expect(await seen.calls == [ContextCall(id: 7)])
    }

    @Test func contextCarriesTheAttributesOfTheCall() async throws {
        let log = EventLog()
        let reading = InlineMiddleware { request, context, next in
            await log.record("marked \(context.attributes.contains(.testMarker))")
            return try await next(request)
        }
        let client = makeClient([reading])

        try await client.send(call("200", attributes: [.testMarker]))
        try await client.send(call("200"))

        #expect(await log.events == ["marked true", "marked false"])
    }

    // MARK: Errors

    @Test func middlewareSeesA401AsAResponseNotAsAnError() async throws {
        let statuses = EventLog()
        let observing = InlineMiddleware { request, _, next in
            let (data, response) = try await next(request)
            await statuses.record("\(response.statusCode)")
            return (data, response)
        }

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await makeClient([observing]).send(call("401"))
        })

        #expect(await statuses.events == ["401"])
        guard case .status(.unacceptable(401, nil)) = error.reason else {
            Issue.record("Expected a status failure, got \(error.reason)")
            return
        }
    }

    @Test func urlErrorFromTheNetworkReachesTheMiddlewareUnchanged() async throws {
        let seen = EventLog()
        let observing = InlineMiddleware { request, _, next in
            do {
                return try await next(request)
            } catch let error as URLError {
                await seen.record("URLError \(error.code.rawValue)")
                throw error
            }
        }

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await makeClient([observing]).send(call("offline"))
        })

        #expect(await seen.events == ["URLError \(URLError.Code.notConnectedToInternet.rawValue)"])
        guard case let .transport(underlying) = error.reason else {
            Issue.record("Expected a transport failure, got \(error.reason)")
            return
        }
        #expect(underlying.code == .notConnectedToInternet)
    }

    @Test func otherErrorsFromAMiddlewareAreMiddlewareFailures() async throws {
        let failing = InlineMiddleware { _, _, _ in throw Failure.rejected }

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await makeClient([failing]).send(call("200"))
        })

        guard case .middleware = error.reason else {
            Issue.record("Expected a middleware failure, got \(error.reason)")
            return
        }
        #expect(error.error(as: Failure.self) == .rejected)
        #expect(error.response == nil)
        #expect(error.data == nil)
    }

    @Test func statusCodeErrorFromAMiddlewareIsAStatusFailure() async throws {
        let failing = InlineMiddleware { _, _, _ in throw StatusCodeError.unacceptable(code: 418, reason: nil) }

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await makeClient([failing]).send(call("200"))
        })

        guard case .status(.unacceptable(418, nil)) = error.reason else {
            Issue.record("Expected a status failure, got \(error.reason)")
            return
        }
        #expect(error.statusCode == 418)
        #expect(error.response == nil)
    }

    @Test func errorThrownAfterTheNetworkStillCarriesTheResponse() async throws {
        let failing = InlineMiddleware { request, _, next in
            _ = try await next(request)
            throw Failure.rejected
        }

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await makeClient([failing]).send(call("200"))
        })

        #expect(error.response?.statusCode == 200)
        #expect(error.data == ErrorContractURLProtocol.body)
    }

    @Test func endpointsErrorFromAMiddlewareKeepsItsReason() async throws {
        let failing = InlineMiddleware { _, _, _ in throw EndpointsError(reason: .validation(Failure.rejected)) }

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await makeClient([failing]).send(call("200"))
        })

        guard case .validation = error.reason else {
            Issue.record("Expected the validation reason, got \(error.reason)")
            return
        }
    }

    @Test func cancellationFromAMiddlewareIsUnwrapped() async {
        let failing = InlineMiddleware { _, _, _ in throw CancellationError() }

        await #expect(throws: CancellationError.self) {
            try await makeClient([failing]).send(call("200"))
        }
    }

    @Test func validatorsStillRunAfterTheChain() async throws {
        let answering = InlineMiddleware { _, _, _ in
            (
                Data(),
                HTTPURLResponse(
                    url: ErrorContractURLProtocol.baseURL,
                    statusCode: 404,
                    httpVersion: nil,
                    headerFields: nil
                )!
            )
        }

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await makeClient([answering]).send(call("200"))
        })

        guard case .status(.unacceptable(404, nil)) = error.reason else {
            Issue.record("Expected a status failure, got \(error.reason)")
            return
        }
        #expect(error.response?.statusCode == 404)
    }

    // MARK: Cancellation

    @MainActor
    @Test func aCancelledRequestIsNotSentAgainByAMiddleware() async throws {
        let url = ErrorContractURLProtocol.baseURL.appendingPathComponent("hold/\(UUID())").absoluteURL
        // A retry loop that does not look at the error.
        let retrying = InlineMiddleware { request, _, next in
            do {
                return try await next(request)
            } catch {
                return try await next(request)
            }
        }
        let client = makeClient([retrying])
        let task = Task { try await client.send(AnyCall<DataResponseParser>(url)) }

        await ErrorContractURLProtocol.starts.wait(for: url)
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }

        try await Task.sleep(nanoseconds: 100_000_000)
        #expect(ErrorContractURLProtocol.loads.count(for: url) == 1)
    }
}

// MARK: - Helpers

private enum Failure: Error {
    case rejected
}

extension RequestAttribute {
    fileprivate static let testMarker = RequestAttribute("testMarker")
}

private struct ContextCall: Call, Equatable {
    typealias Parser = DataResponseParser

    let id: Int

    var request: URLRequestEncodable {
        Request(.get, "200", query: ["id": "\(id)"])
    }
}

private actor EventLog {
    private(set) var events: [String] = []

    func record(_ event: String) {
        events.append(event)
    }
}

private actor CallLog {
    private(set) var calls: [ContextCall] = []

    func record(_ call: ContextCall?) {
        if let call {
            calls.append(call)
        }
    }
}

private final class RequestLog: Middleware, Sendable {
    private let storage = Storage()

    private actor Storage {
        var requests: [URLRequest] = []

        func append(_ request: URLRequest) {
            requests.append(request)
        }
    }

    var requests: [URLRequest] {
        get async { await storage.requests }
    }

    func handle(_ request: URLRequest, context _: RequestContext, next: Next) async throws -> (Data, HTTPURLResponse) {
        await storage.append(request)
        return try await next(request)
    }
}

private struct Tracing: Middleware {
    let name: String
    let log: EventLog

    init(_ name: String, _ log: EventLog) {
        self.name = name
        self.log = log
    }

    func handle(_ request: URLRequest, context _: RequestContext, next: Next) async throws -> (Data, HTTPURLResponse) {
        await log.record("\(name)>")
        let result = try await next(request)
        await log.record("\(name)<")
        return result
    }
}
