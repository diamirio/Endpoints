// Copyright © 2023 DIAMIR. All Rights Reserved.

import Endpoints
import EndpointsTesting
import Foundation
import Testing

struct MockMiddlewareTests {
    private let baseURL = URL(string: "https://api.example.com/v1/")!

    private func makeClient(
        _ middleware: [any Middleware],
        validators: [any ResponseValidator] = [StatusCodeValidator()]
    ) -> Client {
        Client(baseURL: baseURL, middleware: middleware, validators: validators)
    }

    // MARK: Answering

    @Test func stubbedJSONGetRunsThroughTheClientAndRecordsTheSentHeaders() async throws {
        let mock = MockMiddleware([
            .call(GetUser.self, where: { $0.id == 42 }, respond: [.json(User(id: 42, name: "Ada", joined: joined))])
        ])
        let client = makeClient([DefaultHeadersMiddleware(["Accept": "application/json"]), mock])

        let result = try await client.send(GetUser(id: 42))

        #expect(result.value == User(id: 42, name: "Ada", joined: joined))
        #expect(result.statusCode == 200)
        let sent = try #require(await mock.requests.first)
        #expect(sent.url?.absoluteString == "https://api.example.com/v1/users/42")
        #expect(sent.value(forHTTPHeaderField: "Accept") == "application/json")
    }

    @Test func rawJSONStringIsSentAsWritten() async throws {
        let raw = #"{"id": 1}"#
        let mock = MockMiddleware([.request(.get, "raw", respond: [.json(raw)])])

        let result = try await makeClient([mock]).send(AnyCall<DataResponseParser>(Request(.get, "raw")))

        #expect(result.value == Data(raw.utf8))
        #expect(result.header("Content-Type") == "application/json; charset=utf-8")
    }

    @Test func textAndDataAnswerFormatsOtherThanJSON() async throws {
        let xml = "<root><name>Ada</name></root>"
        let mock = MockMiddleware([
            .request(.get, "text", respond: [.text(xml, contentType: "application/xml; charset=utf-8")]),
            .request(.get, "data", respond: [.data(Data(xml.utf8), contentType: "application/xml; charset=utf-8")])
        ])
        let client = makeClient([mock])

        for path in ["text", "data"] {
            let result = try await client.send(AnyCall<XMLNameParser>(Request(.get, path)))
            #expect(result.value == "Ada")
        }
    }

    @Test func noContentParserPassesAgainstA204() async throws {
        let mock = MockMiddleware([.call(DeleteUser.self, respond: [.status(204)])])

        let result = try await makeClient([mock]).send(DeleteUser())

        #expect(result.statusCode == 204)
    }

    @Test func responseDependingOnTheCall() async throws {
        let mock = MockMiddleware([
            .call(GetUser.self) { .json(User(id: $0.id, name: "User \($0.id)", joined: joined)) }
        ])
        let client = makeClient([mock])

        #expect(try await client.send(GetUser(id: 3)).value.name == "User 3")
        #expect(try await client.send(GetUser(id: 4)).value.name == "User 4")
    }

    @Test func fixtureAnswersWithTheFileContents() async throws {
        let mock = MockMiddleware([.request(.get, "person", respond: [.fixture("Person.json", in: .module)])])

        let result = try await makeClient([mock]).send(AnyCall<JSONParser<Person>>(Request(.get, "person")))

        #expect(result.value.name == "TailoredApps")
    }

    @Test func missingFixtureFailsAsAMiddlewareError() async throws {
        let mock = MockMiddleware([.request(.get, "person", respond: [.fixture("Missing.json", in: .module)])])

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await makeClient([mock]).send(AnyCall<DataResponseParser>(Request(.get, "person")))
        })

        guard case .middleware = error.reason,
              case .fixtureNotFound("Missing.json")? = error.error(as: MockError.self) else {
            Issue.record("Expected a missing fixture, got \(error.reason)")
            return
        }
    }

    @Test func failureResponseBecomesATransportError() async throws {
        let mock = MockMiddleware([.request(.get, "x", respond: [.failure(URLError(.notConnectedToInternet))])])

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await makeClient([mock]).send(AnyCall<DataResponseParser>(Request(.get, "x")))
        })

        #expect(error.urlError?.code == .notConnectedToInternet)
    }

    @Test func validatorsAndErrorMappingStillRunOnTheAnswer() async throws {
        let mock = MockMiddleware([.request(.get, "x", respond: [.json(#"{"error": "gone"}"#, status: 404)])])

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await makeClient([mock]).send(AnyCall<DataResponseParser>(Request(.get, "x")))
        })

        guard case .status(.unacceptable(404, nil)) = error.reason else {
            Issue.record("Expected a status failure, got \(error.reason)")
            return
        }
        #expect(error.data == Data(#"{"error": "gone"}"#.utf8))
    }

    // MARK: Response lists

    @Test func responsesAreUsedInOrderAndTheLastOneRepeats() async throws {
        let mock = MockMiddleware([.request(.get, "me", respond: [.status(401), .json(#"{"ok": true}"#)])])
        let client = makeClient([mock])
        let call = AnyCall<DataResponseParser>(Request(.get, "me"))

        let first = try #require(await #expect(throws: EndpointsError.self) { try await client.send(call) })
        guard case .status(.unacceptable(401, nil)) = first.reason else {
            Issue.record("Expected a 401 first, got \(first.reason)")
            return
        }
        #expect(try await client.send(call).statusCode == 200)
        #expect(try await client.send(call).statusCode == 200)
        #expect(await mock.requests.count == 3)
    }

    // MARK: Matching

    @Test func pathMatchesTrailingComponentsOnly() async throws {
        let mock = MockMiddleware([.request(.get, "me", respond: [.status(200)])])
        let client = makeClient([mock])

        try await client.send(AnyCall<DataResponseParser>(Request(.get, "me")))
        try await client.send(AnyCall<DataResponseParser>(Request(.get, "/other/me")))
        for path in ["home", "me/profile"] {
            let error = try #require(await #expect(throws: EndpointsError.self) {
                try await client.send(AnyCall<DataResponseParser>(Request(.get, path)))
            })
            guard case .unstubbed? = error.error(as: MockError.self) else {
                Issue.record("Expected \(path) to be unstubbed, got \(error.reason)")
                return
            }
        }
    }

    @Test func methodMustMatch() async {
        let mock = MockMiddleware([.request(.get, "me", respond: [.status(200)])])

        await #expect(throws: EndpointsError.self) {
            try await makeClient([mock]).send(AnyCall<DataResponseParser>(Request(.post, "me")))
        }
    }

    // MARK: Unmatched, override and reset

    @Test func unmatchedRequestFailsWithAnExplanation() async throws {
        let mock = MockMiddleware([])
        let client = makeClient([DefaultHeadersMiddleware(["X-Test": "1"]), mock])

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await client.send(AnyCall<DataResponseParser>(Request(.get, "nothing")))
        })

        guard case .middleware = error.reason, case let .unstubbed(request)? = error.error(as: MockError.self) else {
            Issue.record("Expected an unstubbed request, got \(error.reason)")
            return
        }
        #expect(request.url?.path == "/v1/nothing")
        let description = String(describing: MockError.unstubbed(request))
        #expect(description.contains("GET https://api.example.com/v1/nothing"))
        #expect(description.contains("X-Test: 1"))
        #expect(await mock.requests.count == 1)
    }

    @Test func passThroughSendsUnmatchedRequestsOn() async throws {
        let mock = MockMiddleware([], onUnmatched: .passThrough)
        let canned = InlineMiddleware { request, _, _ in
            (
                Data("later".utf8),
                HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            )
        }

        let result = try await makeClient([mock, canned]).send(AnyCall<DataResponseParser>(Request(.get, "x")))

        #expect(result.value == Data("later".utf8))
        #expect(await mock.requests.count == 1)
    }

    @Test func overrideAnswersFirstAndResetRestoresTheInitialStubs() async throws {
        let mock = MockMiddleware([.request(.get, "me", respond: [.text("initial")])])
        let client = makeClient([mock])
        let call = AnyCall<StringParser>(Request(.get, "me"))

        #expect(try await client.send(call).value == "initial")

        await mock.override(.request(.get, "me", respond: [.text("overridden")]))
        #expect(try await client.send(call).value == "overridden")

        await mock.reset()
        #expect(await mock.requests.isEmpty)
        #expect(try await client.send(call).value == "initial")
    }

    // MARK: Delay

    @Test func delayedResponseStillAnswers() async throws {
        let mock = MockMiddleware([.request(.get, "slow", respond: [MockResponse.text("late").delayed(by: 0.05)])])

        let result = try await makeClient([mock]).send(AnyCall<StringParser>(Request(.get, "slow")))

        #expect(result.value == "late")
    }

    @Test func cancellingDuringTheDelayThrowsCancellationError() async {
        let mock = MockMiddleware([.request(.get, "slow", respond: [MockResponse.text("late").delayed(by: 30)])])
        let client = makeClient([mock])
        let task = Task { try await client.send(AnyCall<StringParser>(Request(.get, "slow"))) }

        while await mock.requests.isEmpty {
            await Task.yield()
        }
        task.cancel()

        await #expect(throws: CancellationError.self) { try await task.value }
    }
}

// MARK: - Fixtures

private let joined = Date(timeIntervalSince1970: 1_767_323_045)

private struct User: Codable, Equatable, Sendable {
    let id: Int
    let name: String
    let joined: Date
}

private struct Person: Decodable, Sendable {
    let name: String
}

private struct GetUser: Call {
    typealias Parser = JSONParser<User>

    let id: Int

    var request: URLRequestEncodable {
        Request(.get, "users/\(id)")
    }
}

private struct DeleteUser: Call {
    typealias Parser = NoContentParser

    var request: URLRequestEncodable {
        Request(.delete, "users/1")
    }
}

private struct XMLNameParser: ResponseParser, DefaultParser {
    func parse(data: Data, encoding: String.Encoding) throws -> String {
        guard let xml = String(data: data, encoding: encoding),
              let start = xml.range(of: "<name>"),
              let end = xml.range(of: "</name>")
        else {
            throw EndpointsParsingError.invalidData(description: "No name element")
        }
        return String(xml[start.upperBound ..< end.lowerBound])
    }
}
