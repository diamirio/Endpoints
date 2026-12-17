@testable import Endpoints
import EndpointsTesting
import Foundation
import Testing

@Suite("Client Tests")
struct ClientTests {
    private let baseURL = URL(string: "https://api.example.com/")!

    private func makeClient(_ stubs: [MockStub]) -> (client: Client, mock: MockMiddleware) {
        let mock = MockMiddleware(stubs)
        return (Client(baseURL: baseURL, middleware: [mock]), mock)
    }

    private func queryItems(of request: URLRequest) throws -> [String: String] {
        let url = try #require(request.url)
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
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
        let (client, mock) = makeClient([.request(.get, "get", respond: [.text("data")])])

        let result = try await client.send(AnyCall<DataResponseParser>(Request(.get, "get")))

        #expect(result.statusCode == 200)
        #expect(result.value == Data("data".utf8))
        #expect(try await #require(mock.requests.first).url?.absoluteString == "https://api.example.com/get")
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
        let (client, mock) = makeClient([.request(.post, "post", respond: [.status(200)])])
        let call = AnyCall<DataResponseParser>(Request(.post, "post", header: ["Content-Type": "raw"], body: "body"))

        try await client.send(call)

        let sent = try #require(await mock.requests.first)
        #expect(sent.value(forHTTPHeaderField: "Content-Type") == "raw")
        #expect(sent.httpBody == Data("body".utf8))
    }

    @Test func postString() async throws {
        let (client, mock) = makeClient([.request(.post, "post", respond: [.status(200)])])
        let call = AnyCall<DataResponseParser>(Request(.post, "post", body: "key=value"))

        try await client.send(call)

        let sent = try #require(await mock.requests.first)
        #expect(sent.httpBody == Data("key=value".utf8))
    }

    @Test func postFormEncodedBody() async throws {
        let params = ["key": "&=?value+*-:_.😀"]
        let (client, mock) = makeClient([.request(.post, "post", respond: [.status(200)])])
        let call = AnyCall<DataResponseParser>(Request(.post, "post", body: FormEncodedBody(parameters: params)))

        try await client.send(call)

        let sent = try #require(await mock.requests.first)
        #expect(sent.value(forHTTPHeaderField: "Content-Type") == "application/x-www-form-urlencoded")
        let body = try String(decoding: #require(sent.httpBody), as: UTF8.self)
        #expect(body == "key=%26%3D%3Fvalue%2B*-%3A_.%F0%9F%98%80")
        // Decode the way a server does, to prove the value survives the round trip.
        var components = URLComponents()
        components.percentEncodedQuery = body
        #expect(components.queryItems == [URLQueryItem(name: "key", value: "&=?value+*-:_.😀")])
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
        let (client, mock) = makeClient([
            .request(.get, "get") { request in
                .text(request.url?.query ?? "")
            }
        ])
        let c = AnyCall<StringParser>(Request(.get, "get", query: ["inputParam": "inputParamValue"]))

        let result = try await client.send(c)

        #expect(result.statusCode == 200)
        #expect(result.value.contains("inputParamValue"))
        #expect(try await queryItems(of: #require(mock.requests.first)) == ["inputParam": "inputParamValue"])
    }

    @Test func getJSONDictionary() async throws {
        let (client, mock) = makeClient([
            .request(.get, "get", respond: [.json(["args": ["inputParam": "inputParamValue"]])])
        ])
        let c = AnyCall<DictionaryParser<String, Any>>(Request(.get, "get", query: ["inputParam": "inputParamValue"]))

        let body = try await client.send(c).value

        let args = try #require(body["args"])
        let dictArgs = try #require(args as? [String: String])
        #expect(dictArgs["inputParam"] == "inputParamValue")
        #expect(try await queryItems(of: #require(mock.requests.first)) == ["inputParam": "inputParamValue"])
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
        let xml = #"<?xml version='1.0' encoding='us-ascii'?><slideshow title="Sample"/>"#
        let (client, _) = makeClient([
            .request(.get, "xml", respond: [.text(xml, contentType: "application/xml")])
        ])
        let c = AnyCall<DictionaryParser<String, Any>>(Request(.get, "xml"))

        let error = await #expect(throws: EndpointsError.self) {
            _ = try await client.send(c)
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
        let (client, mock) = makeClient([
            .call(GetOutput.self, respond: { .json(["args": ["param": $0.value]]) })
        ])

        let body = try await client.send(GetOutput(value: value)).value

        let args = try #require(body["args"] as? [String: String], "Response body is not a dictionary")
        #expect(args["param"] == value)
        #expect(try await queryItems(of: #require(mock.requests.first)) == ["param": value])
    }

    @Test func basicAuth() async throws {
        let auth = BasicAuthorization(user: "a", password: "a")
        let (client, mock) = makeClient([basicAuthStub(user: "a", password: "a")])
        let c = AnyCall<DataResponseParser>(Request(.get, "basic-auth/a/a", header: auth.header))

        let result = try await client.send(c)

        #expect(result.statusCode == 200)
        #expect(try await #require(mock.requests.first).value(forHTTPHeaderField: "Authorization") == "Basic YTph")
    }

    @Test func basicAuthFail() async throws {
        let auth = BasicAuthorization(user: "a", password: "b")
        let (client, _) = makeClient([basicAuthStub(user: "a", password: "a")])
        let c = AnyCall<DataResponseParser>(Request(.get, "basic-auth/a/a", header: auth.header))

        let error = await #expect(throws: EndpointsError.self) {
            _ = try await client.send(c)
        }

        let response = try #require(error?.response)
        #expect(response.statusCode == 401)
    }

    /// Answers 200 for the credentials and 401 for any other `Authorization` header.
    private func basicAuthStub(user: String, password: String) -> MockStub {
        let expected = BasicAuthorization(user: user, password: password).value
        return .request(.get, "basic-auth/\(user)/\(password)") { request in
            request.value(forHTTPHeaderField: "Authorization") == expected ? .status(200) : .status(401)
        }
    }

    @Test func simpleAbsoluteURLCall() async throws {
        let url = try #require(URL(string: "https://elsewhere.example.org/get?q=a"))
        let (client, mock) = makeClient([.request(.get, "get", respond: [.status(200)])])

        let result = try await client.send(AnyCall<DataResponseParser>(url))

        #expect(result.response.url == url)
        #expect(try await #require(mock.requests.first).url == url)
    }

    @Test func simpleRelativeURLRequestCall() async throws {
        let url = try #require(URL(string: "get?q=a"))
        let (client, _) = makeClient([.request(.get, "get", respond: [.status(200)])])

        let result = try await client.send(AnyCall<DataResponseParser>(URLRequest(url: url)))

        let expectedUrl = URL(string: "get?q=a", relativeTo: baseURL)?.absoluteURL
        #expect(result.response.url?.absoluteURL == expectedUrl)
        #expect(expectedUrl?.absoluteString == "https://api.example.com/get?q=a")
    }

    /// Redirects are a transport behavior, so this test sends through `URLSession` with a `URLProtocol` stub.
    @Test func redirect() async throws {
        let client = Client(baseURL: RedirectURLProtocol.baseURL, urlSession: RedirectURLProtocol.makeSession())
        let req = Request(.get, "relative-redirect/2", header: ["x": "y"])

        let result = try await client.send(AnyCall<DataResponseParser>(req))

        let expectedUrl = URL(string: "get", relativeTo: RedirectURLProtocol.baseURL)?.absoluteURL
        #expect(result.statusCode == 200)
        #expect(result.response.url == expectedUrl)
    }

    @Test func noResponseBody() async throws {
        let (client, _) = makeClient([.request(.get, "status/200", respond: [.status(200)])])

        let result = try await client.send(AnyCall<DataResponseParser>(Request(.get, "status/200")))

        #expect(result.statusCode == 200)
        #expect(result.value.isEmpty)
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
