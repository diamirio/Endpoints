// Copyright © 2023 DIAMIR. All Rights Reserved.

@testable import Endpoints
import Foundation
import Testing

struct ClientSendTests {
    private let baseURL = ErrorContractURLProtocol.baseURL

    private func makeClient(validators: [any ResponseValidator] = [StatusCodeValidator()]) -> Client {
        Client(baseURL: baseURL, validators: validators, urlSession: ErrorContractURLProtocol.makeSession())
    }

    // MARK: Response

    @Test func responseExposesValueStatusCodeAndHeaders() async throws {
        let result = try await makeClient().send(AnyCall<DataResponseParser>(Request(.get, "headers")))

        #expect(result.value == ErrorContractURLProtocol.body)
        #expect(result.statusCode == 200)
        #expect(result.response.statusCode == 200)
        #expect(result.header("ETag") == "\"v1\"")
        #expect(result.header("etag") == "\"v1\"")
        #expect(result.header("Missing") == nil)
    }

    @Test func responseOfNonSendableOutputCompiles() async throws {
        let result: Response<[String: Any]> = try await makeClient()
            .send(AnyCall<DictionaryParser<String, Any>>(Request(.get, "200")))

        #expect(result.value["meta"] != nil)
    }

    // MARK: Validators

    @Test func callValidatesBeforeValidatorsAndValidatorsRunInOrder() async throws {
        let log = CallLog()
        let client = makeClient(validators: [
            RecordingValidator(name: "first", log: log),
            RecordingValidator(name: "second", log: log),
            RecordingValidator(name: "third", log: log)
        ])

        try await client.send(RecordingCall(log: log))

        #expect(await log.entries == ["call", "first", "second", "third"])
    }

    @Test func throwingValidatorStopsTheLaterOnes() async throws {
        let log = CallLog()
        let client = makeClient(validators: [
            RecordingValidator(name: "first", log: log),
            RecordingValidator(name: "second", log: log, error: Rejected.second),
            RecordingValidator(name: "third", log: log)
        ])

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await client.send(RecordingCall(log: log))
        })

        #expect(await log.entries == ["call", "first", "second"])
        guard case .validation = error.reason else {
            Issue.record("Expected a validation failure, got \(error.reason)")
            return
        }
        #expect(error.error(as: Rejected.self) == .second)
    }

    @Test func throwingCallValidationSkipsTheValidators() async {
        let log = CallLog()
        let client = makeClient(validators: [RecordingValidator(name: "first", log: log)])

        await #expect(throws: EndpointsError.self) {
            try await client.send(RecordingCall(log: log, error: Rejected.call))
        }

        #expect(await log.entries == ["call"])
    }

    @Test func validatorReadingTheBodyRejectsA200() async throws {
        let client = makeClient(validators: [StatusCodeValidator(), FaultValidator()])

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await client.send(AnyCall<DataResponseParser>(Request(.get, "fault")))
        })

        guard case .validation = error.reason else {
            Issue.record("Expected a validation failure, got \(error.reason)")
            return
        }
        #expect(error.error(as: Rejected.self) == .fault)
        #expect(error.statusCode == 200)
        #expect(error.data == ErrorContractURLProtocol.faultBody)
    }

    @Test func emptyValidatorsAcceptAnyStatus() async throws {
        let result = try await makeClient(validators: []).send(AnyCall<DataResponseParser>(Request(.get, "404")))

        #expect(result.statusCode == 404)
    }

    @Test func defaultValidatorsRejectAnUnacceptableStatus() async throws {
        let client = Client(baseURL: baseURL, urlSession: ErrorContractURLProtocol.makeSession())

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await client.send(AnyCall<DataResponseParser>(Request(.get, "404")))
        })

        guard case .status = error.reason else {
            Issue.record("Expected a status failure, got \(error.reason)")
            return
        }
    }

    // MARK: URL resolution

    @Test func relativeURLResolvesAgainstTheBaseURL() async throws {
        let result = try await makeClient().send(AnyCall<DataResponseParser>(Request(.get, "200")))

        #expect(result.response.url == URL(string: "200", relativeTo: baseURL)?.absoluteURL)
    }

    @Test func absoluteURLIsNotChanged() async throws {
        let url = try #require(URL(string: "https://other.test/200"))

        let result = try await makeClient().send(AnyCall<DataResponseParser>(url))

        #expect(result.response.url == url)
    }

    @Test func resolverKeepsAbsoluteURLsAndResolvesRelativeOnes() throws {
        let client = makeClient()
        let absolute = try #require(URL(string: "https://other.test/a?q=1"))
        let relative = try #require(URL(string: "a/b?q=1"))

        #expect(try client.resolve(URLRequest(url: absolute)).url == absolute)
        #expect(try client.resolve(URLRequest(url: relative)).url == URL(string: "a/b?q=1", relativeTo: baseURL))
    }

    // MARK: Concurrency

    @Test func severalTasksShareOneClient() async throws {
        let client = makeClient()

        let statuses = try await withThrowingTaskGroup(of: Int.self) { group in
            for _ in 0 ..< 20 {
                group.addTask {
                    try await client.send(AnyCall<DataResponseParser>(Request(.get, "200"))).statusCode
                }
            }
            return try await group.reduce(into: []) { $0.append($1) }
        }

        #expect(statuses == Array(repeating: 200, count: 20))
    }
}

// MARK: - Helpers

private enum Rejected: Error {
    case call
    case second
    case fault
}

private actor CallLog {
    private(set) var entries: [String] = []

    func record(_ entry: String) {
        entries.append(entry)
    }
}

private struct RecordingValidator: ResponseValidator {
    let name: String
    let log: CallLog
    var error: (any Error)?

    func validate(response _: HTTPURLResponse, data _: Data) async throws {
        await log.record(name)
        if let error {
            throw error
        }
    }
}

private struct RecordingCall: Call {
    typealias Parser = DataResponseParser

    let log: CallLog
    var error: (any Error)?

    var request: URLRequestEncodable {
        Request(.get, "200")
    }

    func validate(response _: HTTPURLResponse, data _: Data) async throws {
        await log.record("call")
        if let error {
            throw error
        }
    }
}

private struct FaultValidator: ResponseValidator {
    func validate(response _: HTTPURLResponse, data: Data) async throws {
        if String(decoding: data, as: UTF8.self).contains("<Fault>") {
            throw Rejected.fault
        }
    }
}
