<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://github.com/diamirio/AsyncReactor/assets/19715246/56eef378-e63e-4732-8710-040d3440afbb">
  <img alt="DIAMIR Logo" src="https://github.com/diamirio/AsyncReactor/assets/19715246/8424fef3-5aeb-4e15-af36-55f1f3fc37b0">
</picture>

# Endpoints

[![Swift Package Manager compatible](https://img.shields.io/badge/Swift%20Package%20Manager-compatible-brightgreen.svg)](https://github.com/apple/swift-package-manager)

Endpoints makes it easy to write a type-safe network abstraction layer for any Web-API.

It requires Swift 6.2+, makes heavy use of generics and protocols (with protocol extensions). It also encourages a clean separation of concerns and the use of value types (i.e. structs). Built for modern Swift concurrency with async/await and actor support.

**Key Features:**
- **Type-safe API**: Strongly typed requests and responses
- **Swift 6.2+**: Full support for Swift's strict concurrency model
- **Actor-based Client**: Thread-safe networking with `Client` as an actor
- **Middleware**: Wrap the network call to add headers, answer from stubs or write your own steps
- **Token refresh**: `AuthMiddleware` adds a token and refreshes it once for all requests that fail together
- **Sendable conformance**: All core protocols require `Sendable` conformance for safe concurrent access
- **Async/await**: Native async/await support throughout the API
- **Flexible parsing**: Multiple built-in response parsers with support for custom parsers
- **JSON Codable**: First-class support for `Codable` types

## Requirements

* Swift 6.2+
* iOS 14+
* tvOS 14+
* macOS 11+
* watchOS 7+
* visionOS 1+

## Installation

**Swift Package Manager:**

```swift
.package(url: "https://github.com/diamirio/Endpoints.git", .upToNextMajor(from: "4.0.0"))
```

## Usage

### Basics

Here's how to load a random image from Giphy.

```swift
// A client sends the calls of one Web-API. It is an actor that wraps `URLSession`, so any number of tasks can share it.
let client = Client(baseURL: URL(string: "https://api.giphy.com/v1/")!)

// A call encapsulates the request that is sent to the server and the type that is expected in the response.
let call = AnyCall<DataResponseParser>(Request(.get, "gifs/random", query: ["tag": "cat", "api_key": "dc6zaTOxFJmzC"]))

// Send the call - returns a `Response` with the parsed value, the HTTPURLResponse, the status code and headers
let result = try await client.send(call)

print(result.value, result.statusCode, result.header("ETag") ?? "no ETag")
```

`result.value` is the parsed body. `Response` has no raw body. Use `DataResponseParser` to get the bytes as `value`.

### Response Parsing

A call is supposed to know exactly what response to expect from its request. It delegates the parsing of the response to a `ResponseParser`.

Some built-in types already adopt the `ResponseParser` protocol (using protocol extensions), so you can for example turn any response into a JSON array or dictionary:

```swift
// Replace `DataResponseParser` with any `ResponseParser` implementation
let call = AnyCall<DictionaryParser<String, Any>>(Request(.get, "gifs/random", query: ["tag": "cat", "api_key": "dc6zaTOxFJmzC"]))

...

// result.value is now a JSON dictionary 🎉
let result = try await client.send(call)
````

```swift
let call = AnyCall<JSONParser<GiphyGif>>(Request(.get, "gifs/random", query: ["tag": "cat", "api_key": "dc6zaTOxFJmzC"]))

...

// result.value is now a `GiphyGif` 🎉
let result = try await client.send(call)
```

#### Provided `ResponseParser`s

Look up the documentation in the code for further explanations of the types.

* `DataResponseParser`
* `DictionaryParser`
* `JSONParser`
* `NoContentParser`
* `StringConvertibleParser`
* `StringParser`

#### JSON Codable Integration

`Endpoints` has built-in JSON Codable support.

##### Decoding

The `ResponseParser` responsible for handling decodable types is the `JSONParser`.

The default `JSONParser` comes pre-configured with:
- `dateDecodingStrategy = .iso8601`
- `keyDecodingStrategy = .convertFromSnakeCase`

```swift
// Decode a type using the default decoder (with iso8601 dates and snake_case conversion)
struct GiphyCall: Call {
    typealias Parser = JSONParser<GiphyGif>

    var request: URLRequestEncodable {
        Request(.get, "gifs/random", query: ["tag": "cat"])
    }
}

// If you need different decoder settings, pass your own decoder
struct EpochGiphyCall: Call {
    typealias Parser = JSONParser<GiphyGif>

    var request: URLRequestEncodable {
        Request(.get, "gifs/random", query: ["tag": "cat"])
    }

    var parser: Parser {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        decoder.keyDecodingStrategy = .useDefaultKeys
        return JSONParser(decoder: decoder)
    }
}
```

To use one decoder for a whole API, refine `Call` once:

```swift
extension JSONDecoder {
    static let api: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .useDefaultKeys
        return decoder
    }()
}

protocol APICall: Call where Parser == JSONParser<Output> {
    associatedtype Output: Decodable & Sendable
}

extension APICall {
    var parser: JSONParser<Output> { JSONParser(decoder: .api) }
}
```

##### Custom parsers

A `Call` gets its parser from `parser`. If the parser conforms to `DefaultParser`, which requires `init()`, the default creates it with `Parser()`. All built-in parsers conform. A parser with required state, such as an element name, does not need an empty `init()`; the call returns a configured instance from `parser`.

A parser that only needs the body conforms to `ResponseParser` and implements `parse(data:encoding:)`. A parser that needs the status code or headers conforms to `HTTPResponseParser` and implements `parse(response:data:)`:

```swift
struct FileNameParser: HTTPResponseParser, DefaultParser {
    func parse(response: HTTPURLResponse, data: Data) throws -> String {
        response.suggestedFilename ?? "file"
    }
}
```

##### Encoding

Every encodable is able to provide a `JSONEncoder()` to encode itself via the `toJSON()` method.

### Dedicated Calls

`AnyCall` is the default implementation of the `Call` protocol, which you can use as-is. But if you want to make your networking layer really type-safe you'll want to create a dedicated `Call` type for each operation of your Web-API.

**Note:** All `Call` types must conform to `Sendable` for Swift 6.2+ concurrency safety. Use value types (structs) with sendable properties:

```swift
struct GetRandomImage: Call {
    typealias Parser = DictionaryParser<String, Any>

    var tag: String

    var request: URLRequestEncodable {
        return Request(.get, "gifs/random", query: [ "tag": tag, "api_key": "dc6zaTOxFJmzC" ])
    }
}

// `GetRandomImage` is much safer and easier to use than `AnyCall`
let call = GetRandomImage(tag: "cat")
```

### Configuring a Client

A client holds what is common for all calls of a Web-API. You configure it with values and write no client type of your own:

```swift
let client = Client(
    baseURL: URL(string: "https://api.giphy.com/v1/")!,
    validators: [MaintenanceValidator(), StatusCodeValidator()]
)
```

- `baseURL` resolves the relative URL of every `Request`. Absolute URLs are left as they are.
- `validators` check every response, after `Call.validate`. The default is `[StatusCodeValidator()]`.
- `urlSession` is optional. If you pass one, you manage its lifetime. Otherwise the client creates and owns a `URLSession` and invalidates it when the client is released.

`Client` is not generic, so a property of type `Client` is all a holder needs.

- `middleware` wraps the network call. Client-wide headers and tokens belong there. Per-request headers go in `Request(header:)`.

### Dedicated Response Types

You usually want your networking layer to provide a dedicated response type for every supported call. In our example this could look like this:

**Note:** Response types must conform to `Sendable` for Swift 6.2+ concurrency safety:

```swift
struct RandomImage: Decodable, Sendable {
    struct Data: Decodable, Sendable {
        let url: URL

        private enum CodingKeys: String, CodingKey {
            case url = "image_url"
        }
    }

    let data: Data
}

struct GetRandomImage: Call {
    typealias Parser = JSONParser<RandomImage>

    var tag: String

    var request: URLRequestEncodable {
        Request(.get, "gifs/random", query: ["tag": tag])
    }
}
```

### Type-Safety

With all the parts in place, users of your networking layer can now perform type-safe requests and get a type-safe response with a few lines of code:

```swift
let client = Client(baseURL: URL(string: "https://api.giphy.com/v1/")!)
let call = GetRandomImage(tag: "cat")

let result = try await client.send(call)
print("image url: \(result.value.data.url)")
```

## Example

Example implementation can be found [here](https://github.com/diamirio/Endpoints-Example).

## AI Agent Skill

The repo ships an agent skill that explains how to use Endpoints (Calls, Clients, parsers, error handling): [`.agents/skills/endpoints`](.agents/skills/endpoints/SKILL.md). Link or copy it into your project's skills directory to let coding agents write Endpoints code consistently.

## Migration Guides

If you're upgrading from a previous version, please refer to the migration guides:

- [Migrating from 3.x to 4.x](Migration/V4_0_0.md) - Swift 6.2+ strict concurrency, `AnyClient` → `DefaultClient`, and more
- [Migrating from 2.x to 3.x](Migration/V3_0_0.md) - Native async/await APIs
- [Migrating from 1.x to 2.x](Migration/V2_0_0.md)

## Advanced Features

### Logging

`LoggingMiddleware` logs each request, and then the response status, the duration and the size, or the error:

```swift
let client = Client(baseURL: baseURL, middleware: [LoggingMiddleware(logBodies: true)])
```

- The values of `Authorization`, `Proxy-Authorization`, `Cookie` and `Set-Cookie` are replaced with `<redacted>`, and header names are matched without regard to case. `cURLRepresentation`, `debugDescription` and the response description do the same. Pass `redactedHeaders: []` to print the real values while you debug locally. Pass your own set to redact other headers, such as `X-Api-Key`.
- Bodies are logged only with `logBodies`, and are cut at `maxBodyLength` characters. A response body is decoded with the encoding of the response.
- Redaction covers headers. A URL, a query string or a body can still hold personal data, and `cURLRepresentation` includes the body. The messages are logged with `privacy: .private`.
- Place the middleware before `AuthMiddleware` to log the request without a token. After it, the log shows the request that is sent, with the token redacted, and a retry as a second request.
- Pass `level:` and `logger:` to choose where and at which level the messages go. The middleware rethrows every error unchanged.

### Middleware

A middleware wraps the network call. It sees the raw `URLRequest` and the raw `(Data, HTTPURLResponse)`, so a 401 is an ordinary response inside the chain. It can change the request, answer without sending, and call `next` more than once.

```swift
struct Timing: Middleware {
    func handle(_ request: URLRequest, context: RequestContext, next: Next) async throws -> (Data, HTTPURLResponse) {
        let start = Date()
        defer { print(request.url?.path ?? "", Date().timeIntervalSince(start)) }
        return try await next(request)
    }
}

let client = Client(
    baseURL: URL(string: "https://api.example.com/v1/")!,
    middleware: [DefaultHeadersMiddleware(["Accept": "application/json"]), Timing()]
)
```

- The first middleware in the array is the outermost.
- The client resolves a relative URL before the chain runs, and runs `Call.validate`, the validators and the parser after it.
- `DefaultHeadersMiddleware` sets headers that the request does not already carry. `InlineMiddleware` wraps a closure.
- `RequestContext` has the `call` (cast it to the concrete type) and the call's `attributes`. A call declares markers with `var attributes: RequestAttributes`.
- A `URLError` becomes `EndpointsError.Reason.transport`, a `StatusCodeError` becomes `.status`, cancellation is thrown unchanged, and any other error a middleware throws becomes `.middleware`. A middleware that retries must not retry a cancellation. `EndpointsError.isCancellation(_:)` recognizes one.

### Authentication

`AuthMiddleware` adds a token to each request and refreshes it when the server rejects it. You provide a `TokenProvider`, which stores the token and fetches a new one. An actor is the usual choice.

```swift
actor SessionTokens: TokenProvider {
    private var token: String?

    func currentToken() async throws -> String? { token }

    func refreshToken(replacing rejected: String?) async throws -> String {
        let fresh = try await api.exchangeRefreshToken()   // your own request
        token = fresh
        return fresh
    }
}

let client = Client(
    baseURL: URL(string: "https://api.example.com/v1/")!,
    middleware: [AuthMiddleware(provider: tokens, onAuthenticationFailure: { _ in await signOut() })]
)
```

- The middleware sets `Authorization: Bearer <token>` from `currentToken()` and replaces a value that the request already has. Pass `scheme:` for another scheme.
- A response that satisfies `shouldRefresh` makes the middleware refresh the token and send the request once more. The default is status 401, and 403 does not refresh. A second rejection is returned as a response, so the validators report it as `.status`. There is no further retry.
- Refreshes are single flight. Requests that fail at the same time wait for one refresh. A request that was rejected with an older token than the current one retries with the current token and does not refresh. Cancelling one waiting request does not cancel the refresh.
- If the refresh throws, every waiting request fails with that error as `.middleware`, or as `.transport` for a `URLError`. `onAuthenticationFailure` runs once for the refresh with the raw error. Do not throw `StatusCodeError` from `refreshToken(replacing:)`, because the client reports it as `.status`.
- Without a token, a request goes out without the header and is never refreshed. A request that is rejected after the user signed out, so `currentToken()` returns `nil`, is returned as a response and does not refresh. A call with `attributes` of `[.noAuthentication]` goes out untouched, for a public endpoint.
- Send the refresh request outside this client, or mark its call `[.noAuthentication]`. A rejected refresh that goes through `AuthMiddleware` waits for itself. The same holds for a request that `onAuthenticationFailure` awaits.
- A request that you build yourself, such as a file download, can use the same refresh. Create a `TokenAuthorizer`, pass it to `AuthMiddleware(authorizer:)`, and call `authorize(_:)`, `shouldRefresh(after:)` and `refresh(after:)` on it. `refresh(after:)` returns `nil` when the user is signed out.

### Testing without a network

`EndpointsTesting` is a separate library product, so production targets do not link it. `MockMiddleware` answers requests from stubs at the HTTP level, so the real validators and parser still run:

```swift
import EndpointsTesting

let mock = MockMiddleware([
    .call(GetUser.self, where: { $0.id == 42 }, respond: [.json(User(id: 42, name: "Ada"))]),
    .request(.get, "me", respond: [.status(401), .json(me)]),  // 401 first, then 200
    .call(DeleteUser.self, respond: [.status(204)])
])
let client = Client(baseURL: URL(string: "https://api.example.com/v1/")!, middleware: [mock])
```

- A stub matches a call type with an optional predicate, or a method and a path. A path matches the end of the URL path.
- A stub lists its responses. They are used in order, and the last one repeats.
- `MockResponse` has `.json`, `.text`, `.data(_:contentType:)`, `.fixture(_:in:)`, `.status`, `.failure` and `.delayed(by:)`.
- A request that no stub matches throws `MockError.unstubbed`. Use `onUnmatched: .passThrough` to send it on.
- `await mock.requests` returns the requests in order. `await mock.override(_:)` adds a stub that answers first, and `await mock.reset()` restores the initial stubs.

### Request Body Encoding

Endpoints supports multiple body encoding strategies:

```swift
// JSON encoded body
let jsonBody = try JSONEncodedBody(encodable: myModel)
let request = Request(.post, "users", body: jsonBody)

// Form-urlencoded body
let formBody = FormEncodedBody(parameters: ["username": "john", "password": "secret"])
let request = Request(.post, "login", body: formBody)

// Multipart form data (for file uploads)
let multipartBody = MultipartBody(parts: [
    MultipartBody.Part(name: "avatar", data: imageData, filename: "profile.jpg", mimeType: "image/jpeg"),
    MultipartBody.Part(name: "name", data: "John Doe".data(using: .utf8)!)
])
let request = Request(.post, "upload", body: multipartBody)
```

### Custom Validation

`Call` and `Client` both validate responses. `Call.validate` runs first, then each validator of the client in array order. The first one that throws ends the call. Both receive the response and the body, so a validator can reject a response with status 200 because of what the body says.

```swift
struct MyCall: Call {
    typealias Parser = JSONParser<MyResponse>

    var request: URLRequestEncodable {
        Request(.get, "data")
    }

    // Custom validation for this specific call
    func validate(response: HTTPURLResponse, data: Data) async throws {
        // Require a specific header for this call
        guard response.value(forHTTPHeaderField: "X-Custom-Header") != nil else {
            throw MyError.missingHeader
        }
    }
}

// Custom validation for all calls of a client
struct MaintenanceValidator: ResponseValidator {
    func validate(response: HTTPURLResponse, data: Data) async throws {
        if response.statusCode == 503 {
            throw MaintenanceError()
        }
    }
}

let client = Client(
    baseURL: URL(string: "https://api.example.com")!,
    validators: [MaintenanceValidator(), StatusCodeValidator()]
)
```

`MaintenanceValidator` comes first so that it sees a 503 before `StatusCodeValidator()` rejects it. Pass `validators: []` to accept every response.

### Error Handling

`Client.send(_:)` throws `CancellationError` for task cancellation and `EndpointsError` for any other failure. `EndpointsError.reason` classifies the failure, and `response` and `data` hold the HTTP response and body when available. Validation runs before parsing, so read an HTTP error body from the error rather than from the call's parser.

```swift
struct APIErrorBody: Decodable {
    struct Meta: Decodable {
        let errorCode: String
    }

    let meta: Meta
}

do {
    let result = try await client.send(call)
    // Handle success
} catch is CancellationError {
    // The operation was cancelled.
} catch let error as EndpointsError {
    if case let .status(.unacceptable(code, _)) = error.reason,
       let body = try? error.decodeBody(APIErrorBody.self) {
        print("HTTP \(code): \(body.meta.errorCode)")
    } else {
        print("Request failed: \(error)")
    }
} catch {
    // Plain throws still requires an exhaustive catch.
    print("Unexpected error: \(error)")
}
```

`decodeBody` uses the same ISO 8601 date and snake case key strategies as `JSONParser` by default. Use `parseBody(with:)` to pass a configured response parser. Both throw `EndpointsParsingError.missingData` when the body is absent or empty.

## Contributing

Code style is checked with SwiftFormat, pinned in `mise.toml` and `mise.lock`. Run `mise install`, then `swiftformat . --lint` from the repository root to run the same check as CI.
