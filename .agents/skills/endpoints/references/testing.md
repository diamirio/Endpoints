# Testing

Use Swift Testing. In an app project, follow the project's test conventions (or the `ios-tests` skill if it is available); this reference only covers how to drive Endpoints. When working on Endpoints itself, follow the style of this repo's `Tests/` (`ClientTests`, `RequestTests`, `MultipartTests`, `Tests/Utils/ClientTester.swift`, `FakeHTTPURLResponse`).

## Without network

- **Request encoding**: assert on `call.request.urlRequest` (`url`, `httpMethod`, `allHTTPHeaderFields`, `httpBody`). A relative path keeps its relative URL until the client resolves it against `baseURL`.
- **Parsing**: call `call.parser.parse(response:data:)` with a fake `HTTPURLResponse` and fixture `Data`.
- **Validation**: call `validator.validate(response:data:)` or `call.validate(response:data:)` with a fake `HTTPURLResponse` and fixture `Data`.
- **End to end**: pass a `URLSession` with a `URLProtocol` stub to `Client(baseURL:urlSession:)`.

```swift
let config = URLSessionConfiguration.ephemeral
config.protocolClasses = [StubURLProtocol.self]   // your stub
let client = Client(baseURL: baseURL, urlSession: URLSession(configuration: config))
let result = try await client.send(GetUser(id: 1))
```

## Example

```swift
import Endpoints
import Foundation
import Testing
@testable import MyApp

struct GetUserTests {
    @Test("Encodes a GET to the user path")
    func encodesRequest() {
        // Given
        let sut = GetUser(id: 1)

        // When
        let request = sut.request.urlRequest

        // Then
        #expect(request.url?.relativeString == "users/1")
        #expect(request.httpMethod == "GET")
    }

    @Test("Parses the user from the response body")
    func parsesUser() throws {
        // Given
        let sut = GetUser(id: 1)
        let response = HTTPURLResponse(url: URL(string: "https://api.example.com/v1/users/1")!, statusCode: 200, httpVersion: nil, headerFields: nil)!
        let data = Data(#"{"id": 1, "name": "Ann"}"#.utf8)

        // When
        let user = try sut.parser.parse(response: response, data: data)

        // Then
        #expect(user == User(id: 1, name: "Ann"))
    }
}
```

## What to cover

- Error mapping: assert `.status` on `EndpointsError.reason` for non-2xx responses, and assert the resulting domain error when mapping at your API boundary.
- Parsers: date formats, empty body with `NoContentParser`, missing headers.
