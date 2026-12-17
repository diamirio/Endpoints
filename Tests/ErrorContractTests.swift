import Endpoints
import Foundation
import Testing

struct ErrorContractTests {
    private let client = DefaultClient(url: ErrorContractURLProtocol.baseURL)

    @Test func delegatedStatusFailure() async throws {
        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await session(HookClient(base: client)).dataTask(for: TestCall("404"))
        })
        guard case let .status(.unacceptable(code, reason)) = error.reason else {
            Issue.record("Expected a status failure, got \(error.reason)")
            return
        }
        #expect(code == 404)
        #expect(reason == nil)
        #expect(error.statusCode == 404)
        #expect(error.error is StatusCodeError)
        #expect(error.data == ErrorContractURLProtocol.body)
    }

    @Test func validatorThrowsBareStatusCodeError() async throws {
        let response = try #require(HTTPURLResponse(
            url: client.url,
            statusCode: 404,
            httpVersion: nil,
            headerFields: nil
        ))
        let error = try #require(await #expect(throws: StatusCodeError.self) {
            try await client.statusCodeValidator.validate(response: response, data: nil)
        })
        guard case .unacceptable(404, nil) = error else {
            Issue.record("Expected an unacceptable 404, got \(error)")
            return
        }
    }

    @Test func failedBodyCanBeDecodedOrParsed() async throws {
        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await session(client).dataTask(for: TestCall("400"))
        })
        let decoded: Fault = try error.decodeBody()
        let parsed = try error.parseBody(with: JSONParser<Fault>())
        #expect(decoded.meta.errorCode == "RATE_LIMITED")
        #expect(decoded.meta.retryAt == Date(timeIntervalSince1970: 1_767_323_045))
        #expect(parsed == decoded)
        #expect(try error.parseBody(with: StatusParser()) == 400)
    }

    @Test(arguments: [nil, Data()])
    func missingBody(data: Data?) {
        let error = EndpointsError(reason: .validation(Failure.rejected), data: data)
        #expect {
            try error.decodeBody(Fault.self)
        } throws: {
            Self.isMissingData($0)
        }
        #expect {
            try error.parseBody(with: JSONParser<Fault>())
        } throws: {
            Self.isMissingData($0)
        }
    }

    @Test func emptyHTTPBodyIsMissing() async throws {
        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await session(client).dataTask(for: TestCall("empty"))
        })
        #expect {
            try error.decodeBody(Fault.self)
        } throws: {
            Self.isMissingData($0)
        }
    }

    @Test(arguments: [("offline", URLError.Code.notConnectedToInternet), ("cancelled", .cancelled)])
    func transportFailure(path: String, expected: URLError.Code) async throws {
        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await session(client).dataTask(for: TestCall(path))
        })
        guard case let .transport(underlying) = error.reason else {
            Issue.record("Expected a transport failure, got \(error.reason)")
            return
        }
        #expect(underlying.code == expected)
        #expect(error.urlError?.code == expected)
        #expect(error.response == nil)
        #expect(error.data == nil)
    }

    @Test func encodingFailure() async throws {
        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await session(HookClient(base: client, encodeError: Failure.rejected)).dataTask(for: TestCall("200"))
        })
        guard case let .encoding(underlying as Failure) = error.reason else {
            Issue.record("Expected an encoding failure, got \(error.reason)")
            return
        }
        #expect(underlying == .rejected)
        #expect(error.response == nil)
        #expect(error.data == nil)
    }

    @Test func urlErrorFromEncodeIsEncodingFailure() async throws {
        let failure = URLError(.badURL)
        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await session(HookClient(base: client, encodeError: failure)).dataTask(for: TestCall("200"))
        })
        guard case let .encoding(underlying as URLError) = error.reason else {
            Issue.record("Expected an encoding failure, got \(error.reason)")
            return
        }
        #expect(underlying.code == .badURL)
        #expect(error.urlError == nil)
        #expect(error.response == nil)
    }

    @Test func cancellationFromCallOrClientIsUnwrapped() async {
        let failure = CancellationError()
        await #expect(throws: CancellationError.self) {
            try await session(client).dataTask(for: TestCall("200", validationError: failure))
        }
        await #expect(throws: CancellationError.self) {
            try await session(HookClient(base: client, validation: { throw failure })).dataTask(for: TestCall("200"))
        }
        await #expect(throws: CancellationError.self) {
            try await session(HookClient(base: client, parseError: failure)).dataTask(for: TestCall("200"))
        }
    }

    @Test func cancellationAfterReceiving404DoesNotHideFailure() async throws {
        let testClient = HookClient(base: client) {
            withUnsafeCurrentTask { $0?.cancel() }
        }
        let task = Task { try await session(testClient).dataTask(for: TestCall("404")) }
        let error = try #require(await #expect(throws: EndpointsError.self) { try await task.value })
        #expect(task.isCancelled)
        guard case .status(.unacceptable(404, nil)) = error.reason else {
            Issue.record("Expected a 404 failure, got \(error.reason)")
            return
        }
    }

    @Test func cancellationDetection() {
        #expect(EndpointsError.isCancellation(CancellationError()))
        #expect(EndpointsError.isCancellation(URLError(.cancelled)))
        #expect(!EndpointsError.isCancellation(URLError(.notConnectedToInternet)))
        #expect(!EndpointsError.isCancellation(Failure.rejected))
    }

    @Test(arguments: [true, false])
    func responseContextSurvivesValidationAndParsingErrors(validating: Bool) async throws {
        let call = TestCall("200", validationError: validating ? Failure.rejected : nil)
        let testClient = HookClient(base: client, parseError: validating ? nil : Failure.rejected)
        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await session(testClient).dataTask(for: call)
        })
        switch (validating, error.reason) {
        case (true, .validation), (false, .parsing):
            break
        default:
            Issue.record("Unexpected reason \(error.reason)")
        }
        #expect(error.error(as: Failure.self) == .rejected)
        #expect(error.response?.statusCode == 200)
        #expect(error.data == ErrorContractURLProtocol.body)
    }

    @Test(arguments: [true, false])
    func existingErrorKeepsItsReasonAndSuppliedContext(supplyResponse: Bool) async throws {
        let response = try #require(HTTPURLResponse(
            url: client.url,
            statusCode: 202,
            httpVersion: nil,
            headerFields: nil
        ))
        let data = Data("custom".utf8)
        let existing = EndpointsError(
            reason: .middleware(Failure.rejected),
            response: supplyResponse ? response : nil,
            data: supplyResponse ? nil : data
        )
        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await session(HookClient(base: client, parseError: existing)).dataTask(for: TestCall("200"))
        })
        guard case .middleware = error.reason else {
            Issue.record("Expected the existing middleware reason, got \(error.reason)")
            return
        }
        #expect(error.error(as: Failure.self) == .rejected)
        #expect(error.response?.statusCode == (supplyResponse ? 202 : 200))
        #expect(error.data == (supplyResponse ? ErrorContractURLProtocol.body : data))
    }

    @Test func nonHTTPResponseKeepsTheBody() async throws {
        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await session(client).dataTask(for: TestCall("non-http"))
        })
        guard case .invalidResponse = error.reason else {
            Issue.record("Expected an invalid response, got \(error.reason)")
            return
        }
        let underlying = try #require(error.error(as: EndpointsParsingError.self))
        guard case .invalidData(description: "Response was not a valid HTTPURLResponse") = underlying else {
            Issue.record("Unexpected underlying error \(underlying)")
            return
        }
        #expect(error.response == nil)
        #expect(error.data == ErrorContractURLProtocol.body)
        #expect(try error.parseBody(with: JSONParser<Fault>()).meta.errorCode == "RATE_LIMITED")
    }

    @Test func statusErrorFromParserIsNotClassifiedAsParsing() async throws {
        let testClient = HookClient(base: client, parseError: StatusCodeError.unacceptable(code: 418, reason: "custom"))
        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await session(testClient).dataTask(for: TestCall("200"))
        })
        guard case .status(.unacceptable(418, "custom")) = error.reason else {
            Issue.record("Expected the status failure from the parser, got \(error.reason)")
            return
        }
        #expect(error.response?.statusCode == 200)
    }

    private func session<C: Client>(_ client: C) -> Session<C> {
        Session(with: client, using: ErrorContractURLProtocol.makeSession())
    }

    private static func isMissingData(_ error: any Error) -> Bool {
        guard case .missingData = error as? EndpointsParsingError else { return false }
        return true
    }

    private enum Failure: Error {
        case rejected
    }

    private struct Fault: Decodable, Equatable, Sendable {
        struct Meta: Decodable, Equatable, Sendable {
            let errorCode: String
            let retryAt: Date
        }

        let meta: Meta
    }

    private struct StatusParser: ResponseParser {
        func parse(response: HTTPURLResponse, data _: Data) throws -> Int {
            response.statusCode
        }

        func parse(data _: Data, encoding _: String.Encoding) throws -> Int {
            throw Failure.rejected
        }
    }

    private struct TestCall: Call {
        typealias Parser = DataResponseParser

        let path: String
        let validationError: (any Error)?

        init(_ path: String, validationError: (any Error)? = nil) {
            self.path = path
            self.validationError = validationError
        }

        var request: URLRequestEncodable {
            Request(.get, path)
        }

        func validate(response _: HTTPURLResponse?, data _: Data?) async throws {
            if let validationError {
                throw validationError
            }
        }
    }

    private struct HookClient: Client {
        let base: DefaultClient
        var encodeError: (any Error)?
        var parseError: (any Error)?
        var validation: (@Sendable () throws -> Void)?

        func encode(call: some Call) async throws -> URLRequest {
            if let encodeError {
                throw encodeError
            }
            return try await base.encode(call: call)
        }

        func validate(response: HTTPURLResponse?, data: Data?) async throws {
            try validation?()
            try await base.validate(response: response, data: data)
        }

        func parse<C: Call>(response: HTTPURLResponse?, data: Data?, for call: C) async throws -> C.Parser.OutputType {
            if let parseError {
                throw parseError
            }
            return try await base.parse(response: response, data: data, for: call)
        }
    }
}
