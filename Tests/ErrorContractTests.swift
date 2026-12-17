import Endpoints
import Foundation
import Testing

struct ErrorContractTests {
    private let client = Client(
        baseURL: ErrorContractURLProtocol.baseURL,
        urlSession: ErrorContractURLProtocol.makeSession()
    )

    @Test func statusFailureKeepsTheFailedBody() async throws {
        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await client.send(TestCall("404"))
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
            url: ErrorContractURLProtocol.baseURL,
            statusCode: 404,
            httpVersion: nil,
            headerFields: nil
        ))
        let error = try #require(await #expect(throws: StatusCodeError.self) {
            try await StatusCodeValidator().validate(response: response, data: Data())
        })
        guard case .unacceptable(404, nil) = error else {
            Issue.record("Expected an unacceptable 404, got \(error)")
            return
        }
    }

    @Test func failedBodyCanBeDecodedOrParsed() async throws {
        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await client.send(TestCall("400"))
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
            try await client.send(TestCall("empty"))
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
            try await client.send(TestCall(path))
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

    @Test func requestWithoutURLIsEncodingFailure() async throws {
        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await client.send(AnyCall<DataResponseParser>(MissingURLRequest()))
        })
        guard case let .encoding(underlying as URLError) = error.reason else {
            Issue.record("Expected an encoding failure, got \(error.reason)")
            return
        }
        #expect(underlying.code == .badURL)
        #expect(error.urlError == nil)
        #expect(error.response == nil)
        #expect(error.data == nil)
    }

    @Test func cancellationFromCallValidatorOrParserIsUnwrapped() async {
        let failure = CancellationError()
        await #expect(throws: CancellationError.self) {
            try await client.send(TestCall("200", validationError: failure))
        }
        await #expect(throws: CancellationError.self) {
            try await makeClient(validators: [ThrowingValidator(error: failure)]).send(TestCall("200"))
        }
        await #expect(throws: CancellationError.self) {
            try await client.send(TestCall("200", parseError: failure))
        }
    }

    @Test func cancellationAfterReceiving404DoesNotHideFailure() async throws {
        let testClient = makeClient(validators: [CancellingValidator(), StatusCodeValidator()])
        let task = Task { try await testClient.send(TestCall("404")) }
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
        let call = TestCall(
            "200",
            validationError: validating ? Failure.rejected : nil,
            parseError: validating ? nil : Failure.rejected
        )
        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await client.send(call)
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
            url: ErrorContractURLProtocol.baseURL,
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
            try await client.send(TestCall("200", parseError: existing))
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
            try await client.send(TestCall("non-http"))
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
        let failure = StatusCodeError.unacceptable(code: 418, reason: "custom")
        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await client.send(TestCall("200", parseError: failure))
        })
        guard case .status(.unacceptable(418, "custom")) = error.reason else {
            Issue.record("Expected the status failure from the parser, got \(error.reason)")
            return
        }
        #expect(error.response?.statusCode == 200)
    }

    private func makeClient(validators: [any ResponseValidator]) -> Client {
        Client(
            baseURL: ErrorContractURLProtocol.baseURL,
            validators: validators,
            urlSession: ErrorContractURLProtocol.makeSession()
        )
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

    private struct MissingURLRequest: URLRequestEncodable {
        var urlRequest: URLRequest {
            var request = URLRequest(url: ErrorContractURLProtocol.baseURL)
            request.url = nil
            return request
        }
    }

    private struct ThrowingValidator: ResponseValidator {
        let error: any Error

        func validate(response _: HTTPURLResponse, data _: Data) async throws {
            throw error
        }
    }

    private struct CancellingValidator: ResponseValidator {
        func validate(response _: HTTPURLResponse, data _: Data) async throws {
            withUnsafeCurrentTask { $0?.cancel() }
        }
    }

    /// Returns the body unchanged, or throws the error it was created with.
    private struct InjectedParser: HTTPResponseParser {
        let error: (any Error)?

        func parse(response _: HTTPURLResponse, data: Data) throws -> Data {
            if let error {
                throw error
            }
            return data
        }
    }

    private struct TestCall: Call {
        typealias Parser = InjectedParser

        let path: String
        let validationError: (any Error)?
        let parseError: (any Error)?

        init(_ path: String, validationError: (any Error)? = nil, parseError: (any Error)? = nil) {
            self.path = path
            self.validationError = validationError
            self.parseError = parseError
        }

        var request: URLRequestEncodable {
            Request(.get, path)
        }

        var parser: InjectedParser {
            InjectedParser(error: parseError)
        }

        func validate(response _: HTTPURLResponse, data _: Data) async throws {
            if let validationError {
                throw validationError
            }
        }
    }
}
