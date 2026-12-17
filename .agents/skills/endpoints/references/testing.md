# Testing

Use Swift Testing. In an app project, follow the project's test conventions (or the `ios-tests` skill if it is available); this reference only covers how to drive Endpoints. When working on Endpoints itself, follow the style of this repo's `Tests/` (`ClientTests`, `RequestTests`, `MultipartTests`, `MockMiddlewareTests`). The documentation tests in `DocumentationExamplesTests` show the base URL and error body cases that the articles describe.

## Without network

- **Request encoding**: assert on `call.request.urlRequest` (`url`, `httpMethod`, `allHTTPHeaderFields`, `httpBody`). A relative path keeps its relative URL until the client resolves it against `baseURL`.
- **Parsing**: call `call.parser.parse(response:data:)` with a fake `HTTPURLResponse` and fixture `Data`.
- **Validation**: call `validator.validate(response:data:)` or `call.validate(response:data:)` with a fake `HTTPURLResponse` and fixture `Data`.
- **End to end**: use `MockMiddleware` from the `EndpointsTesting` product. It answers at the HTTP level, so the real validators and parser run.

```swift
import EndpointsTesting

let mock = MockMiddleware([
    .call(GetUser.self, where: { $0.id == 1 }, respond: [.json(User(id: 1, name: "Ann"))]),
    .request(.get, "me", respond: [.status(401), .json(me)])   // 401 first, then 200
])
let client = Client(baseURL: URL(string: "https://api.example.com/v1/")!, middleware: [mock])
let result = try await client.send(GetUser(id: 1))
let sent = await mock.requests   // assert on headers and URL of the sent requests
```

- Add `EndpointsTesting` to test targets and SwiftUI preview code only. A production target links only `Endpoints`.
- An unmatched request throws `MockError.unstubbed`. `await mock.override(_:)` adds a stub that answers first, and `await mock.reset()` restores the initial stubs.
- Put the mock last in the `middleware:` array, so the middleware before it run as they do with a real network.
- To test your own `Middleware`, put it before a `MockMiddleware`.
- To test `AuthMiddleware` or a retry, answer by header with `.request(.get, "me") { request in ... }`, for example 401 unless `Authorization` is `Bearer new`. A response list gives only the first of several concurrent requests its 401.
- For a `URLProtocol` stub, pass a `URLSession` to `Client(baseURL:urlSession:)`.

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
