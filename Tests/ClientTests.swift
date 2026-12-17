@testable import Endpoints
import Foundation
import Testing

@Suite("Client Tests", .serialized)
struct ClientTests {
    let tester: ClientTester

    init() {
        self.tester = ClientTester(baseURL: URL(string: "https://httpbin.org/")!)
    }

    @Test func statusError() async throws {
        let client = makeErrorContractClient()
        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await client.send(AnyCall<DataResponseParser>(Request(.get, "404")))
        })
        guard case let .status(.unacceptable(code, reason)) = error.reason else {
            Issue.record("Expected a status failure, got \(error.reason)")
            return
        }
        #expect(code == 404)
        #expect(reason == nil)
        #expect(error.statusCode == 404)
        #expect(error.response?.statusCode == 404)
    }

    @Test func getData() async throws {
        let call = AnyCall<DataResponseParser>(Request(.get, "get"))
        let result = try await tester.performTest(call: call)
        #expect(result.statusCode == 200)
    }

    @MainActor
    @Test func getDataWithCancellation() async {
        let client = makeErrorContractClient()
        let url = ErrorContractURLProtocol.baseURL.appendingPathComponent("hold/\(UUID())").absoluteURL
        let task = Task {
            try await client.send(AnyCall<DataResponseParser>(url))
        }

        await ErrorContractURLProtocol.starts.wait(for: url)
        task.cancel()
        await #expect(throws: CancellationError.self) {
            try await task.value
        }
    }

    @MainActor
    @Test func getDataWithCancellationWhenTaskIsNotStarted() async {
        let client = makeErrorContractClient()
        let task = Task {
            try await client.send(AnyCall<DataResponseParser>(Request(.get, "200")))
        }

        task.cancel()
        await #expect(throws: CancellationError.self) {
            try await task.value
        }
    }

    private func makeErrorContractClient() -> Client {
        Client(baseURL: ErrorContractURLProtocol.baseURL, urlSession: ErrorContractURLProtocol.makeSession())
    }

    @Test func postRawString() async throws {
        let requestBody = "body"
        let call = AnyCall<DictionaryParser<String, Any>>(Request(
            .post,
            "post",
            header: ["Content-Type": "raw"],
            body: requestBody
        ))
        let body = try await tester.performTest(call: call).value

        let headers = try #require(body["headers"] as? [String: String])
        #expect(headers["Content-Type"] == "raw")
    }

    @Test func postString() async throws {
        let requestBody = "key=value"
        let call = AnyCall<DictionaryParser<String, Any>>(Request(.post, "post", body: requestBody))
        let body = try await tester.performTest(call: call).value

        let form = try #require(body["form"] as? [String: String])
        #expect(form["key"] == "value")
    }

    @Test func postFormEncodedBody() async throws {
        let params = ["key": "&=?value+*-:_.😀"]
        let requestBody = FormEncodedBody(parameters: params)
        let call = AnyCall<DictionaryParser<String, Any>>(Request(.post, "post", body: requestBody))
        let body = try await tester.performTest(call: call).value

        let form = try #require(body["form"] as? [String: String])
        #expect(form == params)

        let headers = try #require(body["headers"] as? [String: String])
        #expect(headers["Content-Type"] == "application/x-www-form-urlencoded")
    }

    @Test func postJSONBody() async throws {
        let params = ["key": "value"]
        let body = try JSONEncodedBody(jsonObject: params)
        let json = try await encodeJSONBody(body)
        #expect(json == params)
    }

    @Test func postJSONBodyEncodable() async throws {
        let params = ["key": "value"]
        let json = try await encodeJSONBody(JSONEncodedBody(encodable: params))
        #expect(json == params)
    }

    private func encodeJSONBody(_ body: JSONEncodedBody) async throws -> [String: String] {
        let request = Request(.post, "post", body: body).urlRequest

        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        let data = try #require(request.httpBody)
        return try JSONDecoder().decode([String: String].self, from: data)
    }

    @Test func getString() async throws {
        let c = AnyCall<StringParser>(Request(.get, "get", query: ["inputParam": "inputParamValue"]))
        let result = try await tester.performTest(call: c)
        #expect(result.statusCode == 200)
        let body = result.value
        #expect(body.contains("inputParamValue"))
    }

    @Test func getJSONDictionary() async throws {
        let c = AnyCall<DictionaryParser<String, Any>>(Request(.get, "get", query: ["inputParam": "inputParamValue"]))
        let body = try await tester.performTest(call: c).value

        let args = try #require(body["args"])
        let dictArgs = try #require(args as? [String: String])
        let param = try #require(dictArgs["inputParam"])

        #expect(param == "inputParamValue")
    }

    @Test func parseJSONArray() throws {
        let inputArray = ["one", "two", "three"]
        let arrayData = try JSONSerialization.data(withJSONObject: inputArray)

        let parsedObject = try AnyCall<JSONParser<[String]>>.Parser().parse(data: arrayData, encoding: .utf8)

        #expect(inputArray == parsedObject)
    }

    @Test func failStringParsing() throws {
        let input = "😜 test"
        let data = try #require(input.data(using: .utf8))

        #expect(throws: EndpointsParsingError.self) {
            _ = try StringParser().parse(data: data, encoding: .japaneseEUC)
        }
    }

    @Test func failJSONParsing() async {
        let c = AnyCall<DictionaryParser<String, Any>>(Request(.get, "xml"))

        let error = await #expect(throws: EndpointsError.self) {
            _ = try await tester.performTest(call: c)
        }

        if let cocoaError = error?.error as? CocoaError {
            #expect(cocoaError.isPropertyListError)
            #expect(cocoaError.code == CocoaError.Code.propertyListReadCorrupt)
        } else {
            Issue.record("Wrong error type thrown")
        }
    }

    @Test func typedRequest() async throws {
        let value = "value"
        let c = GetOutput(value: value)
        let body = try await tester.performTest(call: c).value

        let args = try #require(body["args"] as? [String: String], "Response body is not a dictionary")
        let param = try #require(args["param"])

        #expect(param == value)
    }

    @Test func basicAuth() async throws {
        let auth = BasicAuthorization(user: "a", password: "a")
        let c = AnyCall<DataResponseParser>(Request(.get, "basic-auth/a/a", header: auth.header))
        let result = try await tester.performTest(call: c)
        #expect(result.statusCode == 200)
    }

    @Test func basicAuthFail() async throws {
        let auth = BasicAuthorization(user: "a", password: "b")
        let c = AnyCall<DataResponseParser>(Request(.get, "basic-auth/a/a", header: auth.header))

        let error = await #expect(throws: EndpointsError.self) {
            _ = try await tester.performTest(call: c)
        }

        let response = try #require(error?.response)
        #expect(response.statusCode == 401)
    }

    @Test func simpleAbsoluteURLCall() async throws {
        let url = try #require(URL(string: "https://httpbin.org/get?q=a"))
        let c = AnyCall<DataResponseParser>(url)
        let result = try await tester.performTest(call: c)
        #expect(result.response.url == url)
    }

    @Test func simpleRelativeURLRequestCall() async throws {
        let url = try #require(URL(string: "get?q=a"))
        let c = AnyCall<DataResponseParser>(URLRequest(url: url))
        let result = try await tester.performTest(call: c)
        let expectedUrl = await URL(string: url.relativeString, relativeTo: tester.client.baseURL)?.absoluteURL
        #expect(result.response.url == expectedUrl)
    }

    @Test func redirect() async throws {
        let req = Request(.get, "relative-redirect/2", header: ["x": "y"])
        let c = AnyCall<DataResponseParser>(req)
        let result = try await tester.performTest(call: c)
        let expectedUrl = await URL(string: "get", relativeTo: tester.client.baseURL)?.absoluteURL
        #expect(result.response.url == expectedUrl)
    }

    @Test func noResponseBody() async throws {
        let c = AnyCall<DataResponseParser>(Request(.get, "status/200"))
        let result = try await tester.performTest(call: c)
        #expect(result.statusCode == 200)
    }

    /// Helper types
    struct TestError: LocalizedError {
        let error: Error?
        let response: HTTPURLResponse? = nil
        let errorDescription: String?

        init(errorDescription: String? = nil, error: Error? = nil) {
            self.errorDescription = errorDescription
            self.error = error
        }
    }

    struct GetOutput: Call {
        typealias Parser = DictionaryParser<String, Any>

        let value: String

        var request: URLRequestEncodable {
            Request(.get, "get", query: ["param": value])
        }
    }
}
