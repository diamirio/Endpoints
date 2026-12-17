// Copyright © 2023 DIAMIR. All Rights Reserved.

import Endpoints
import EndpointsTesting
import Foundation
import Testing

struct DefaultHeadersMiddlewareTests {
    private func send(_ request: Request, defaults: [String: String]) async throws -> URLRequest {
        let mock = MockMiddleware([.request(.get, "items", respond: [.status(200)])])
        let client = Client(
            baseURL: URL(string: "https://api.example.com/v1/")!,
            middleware: [DefaultHeadersMiddleware(defaults), mock]
        )

        try await client.send(AnyCall<DataResponseParser>(request))

        return try #require(await mock.requests.first)
    }

    @Test func setsAHeaderThatTheRequestLacks() async throws {
        let sent = try await send(Request(.get, "items"), defaults: ["Accept": "application/json"])

        #expect(sent.value(forHTTPHeaderField: "Accept") == "application/json")
    }

    @Test func keepsAHeaderThatTheRequestAlreadyHasIgnoringCase() async throws {
        let request = Request(.get, "items", header: ["accept": "application/xml"])

        let sent = try await send(request, defaults: ["Accept": "application/json"])

        #expect(sent.value(forHTTPHeaderField: "Accept") == "application/xml")
    }

    @Test func clientAddsNoHeadersOfItsOwn() async throws {
        let sent = try await send(Request(.get, "items"), defaults: [:])

        #expect(sent.value(forHTTPHeaderField: "Accept") == nil)
    }
}

struct InlineMiddlewareTests {
    @Test func runsTheClosureAroundTheNextStep() async throws {
        let mock = MockMiddleware([.request(.get, "items", respond: [.text("ok")])])
        let inline = InlineMiddleware { request, context, next in
            var request = request
            request.setValue("attempt \(context.attempt)", forHTTPHeaderField: "X-Attempt")
            let (data, response) = try await next(request)
            return (data + Data("!".utf8), response)
        }
        let client = try Client(baseURL: #require(URL(string: "https://api.example.com/")), middleware: [inline, mock])

        let result = try await client.send(AnyCall<DataResponseParser>(Request(.get, "items")))

        #expect(result.value == Data("ok!".utf8))
        #expect(await mock.requests.first?.value(forHTTPHeaderField: "X-Attempt") == "attempt 1")
    }
}
