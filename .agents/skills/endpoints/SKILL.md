---
name: endpoints
description: Build a type-safe Web API layer with diamirio/Endpoints. Use for Calls, Clients, parsers, request bodies, validation, errors, client configuration, testing, or migration.
---

# Endpoints

Endpoints (Swift 6.2+, `Sendable` throughout, `async`/`await`) separates a Web-API layer into small value types. Use it by filling in the extension points below — do not wrap `Client` in another networking layer.

Source of truth is the installed package (`Sources/Endpoints/Core`, `Sources/Endpoints/Async`, `Sources/Endpoints/Parsing`, `Sources/Endpoints/Body`, `Sources/Endpoints/Error`, `Sources/Endpoints/Middleware`) and the [README](../../../README.md). Read those before assuming an API; this skill only summarizes how the pieces fit.

## References

Load only what the task needs:

- `references/client-patterns.md` — configuring a client: validators, error mapping, several backends, headers and tokens.
- `references/parsers-and-bodies.md` — custom `ResponseParser`s (headers, files, dates), body types, query/header rules.
- `references/testing.md` — testing Calls and Clients without network.
- `Migration/V4_0_0.md` — upgrading from 3.x.

## The pieces

| Type | Responsibility |
|---|---|
| `Call` | One endpoint: `request` (method, path, query, header, body), `Parser` and optionally a configured `parser`. |
| `HTTPResponseParser` | Turns the response into the call's output type. `ResponseParser` is the body-only variant. |
| `Client` | Actor configured by values: `baseURL`, `validators`, optional `urlSession`. `try await client.send(call)` → `Response`. Not generic; write no client type. |
| `Response<Output>` | `value` (the parsed body), `response` (`HTTPURLResponse`), `statusCode`, `header(_:)`. No raw body: use `DataResponseParser` to get the bytes. |
| `Middleware` | A step around the network call: `handle(_:context:next:)`. `DefaultHeadersMiddleware`, `InlineMiddleware`, `AuthMiddleware` and `LoggingMiddleware` are built in. |
| `ResponseValidator` | Checks a response and its body, and throws to reject it. `StatusCodeValidator` accepts 200..<300. |
| `Body` | Request payload plus its `Content-Type` header. |

Application code owns what Endpoints does not do: login, credential storage, the refresh request itself, sign-out, retries, caching.

## Minimal flow

```swift
struct GetUser: Call {
    typealias Parser = JSONParser<User>

    let id: Int

    var request: URLRequestEncodable {
        Request(.get, "users/\(id)")
    }
}

let client = Client(baseURL: URL(string: "https://api.example.com/v1/")!)
let result = try await client.send(GetUser(id: 1))
print(result.value, result.statusCode, result.header("ETag") ?? "")
```

- Relative paths are resolved against `baseURL`; absolute URLs in a `Request` are left as they are.
- `send(_:)` is `@discardableResult`.
- Logging is `middleware: [LoggingMiddleware()]`. It redacts `Authorization`, `Proxy-Authorization`, `Cookie` and `Set-Cookie` and logs bodies only with `logBodies`. There is no `debug:` parameter. Redaction covers headers only, so avoid `logBodies` for calls with secrets in the body.

## Rules for Calls

- One `struct` per operation, named after it. Properties must be `Sendable`.
- Declare `Parser` and `request`, plus `parser` when the parser needs configuration. Do not put base URLs or shared validation in a Call; that belongs to the Client.
- Use `Request(.post, "path", query: [...], header: [...], body: ...)`. `query` and `header` are `[String: String]`; a request header overrides a body header.
- `AnyCall<Parser>` is for one-off or dynamic requests; prefer a dedicated Call for anything reused.
- Override `validate(response:data:)` on a Call only for rules specific to that endpoint.

## Parsers

Built in: `JSONParser<T>`, `DictionaryParser`, `DataResponseParser`, `StringParser`, `NoContentParser`, `StringConvertibleParser` (`BoolParser`, `IntParser`, `DoubleParser`, `FloatParser`).

- `JSONParser()` decodes with `.iso8601` dates and `.convertFromSnakeCase`. Different strategy (fractional seconds, epoch, camelCase) → implement `var parser` on the Call and return `JSONParser(decoder:)`; for a whole API, refine `Call` once. Do not patch DTOs with custom `init(from:)` or String→Date helpers.
- The default `parser` is `Parser()` and exists only for parsers that conform to `DefaultParser`. All built-in parsers do.
- DTOs are plain `Decodable & Sendable` structs.
- A body-only parser conforms to `ResponseParser` and implements `parse(data:encoding:)`. A parser that needs headers conforms to `HTTPResponseParser` and implements only `parse(response:data:)`. `Call.Parser` is an `HTTPResponseParser`.
- Empty responses (204): use `NoContentParser`.

## Clients

- Create one `Client` per backend with `Client(baseURL:middleware:validators:urlSession:)`. Do not subclass or wrap it, and do not write a type that forwards to it.
- `validators` default to `[StatusCodeValidator()]`. Add API-wide rules as `ResponseValidator`s; list the one that needs to see a failing status before `StatusCodeValidator()`. `validators: []` accepts every response.
- Client-wide headers and tokens go in `middleware:`. Use `DefaultHeadersMiddleware` for static headers and `AuthMiddleware` with a `TokenProvider` for tokens. Per-request headers go in `Request(header:)`.
- The first middleware is the outermost. Only the network call is wrapped. A middleware sees a 401 as a response. Validators and the parser run after the chain.
- A middleware must not retry a cancellation: check `EndpointsError.isCancellation(_:)`.
- `Client` is an actor and `Sendable`: pass it to any task.

See `references/client-patterns.md` for validators and error mapping.

## Execution order and errors

`Client.send(_:)` runs:

- Resolve the URL, run the middleware chain with `URLSession` as its last step, then `call.validate`, each validator in array order, and `call.parser`. A failure skips the remaining stages.
- Catch `CancellationError` separately. For any other failure, switch on `EndpointsError.reason` and read `response` or `data` when needed. Use `decodeBody` or `parseBody(with:)` to read HTTP error bodies because validation runs before parsing.
- Handle errors at the API boundary and expose domain errors to features; do not make every view model pattern-match `EndpointsError`.

## Dos and don'ts

- Do keep one `Client` per backend and reuse it; `Client` is an actor and thread-safe.
- Don't claim Endpoints handles login, credential storage, sign-out, retries or caching. `AuthMiddleware` attaches a token and refreshes it once for requests that fail together, using a `TokenProvider` that the app writes.
- Don't use 3.x APIs (`AnyClient`, completion-handler `Session`) or the 4.x `Session`, `DefaultClient` and `dataTask(for:)`; use `Client` and `send(_:)`.
- Don't add a parallel `URLSession` layer for the same backend.

## Checklist: adding an endpoint

1. Create the DTO (`Decodable & Sendable`).
2. Create the `Call` with `Parser` and `request`.
3. If the response is not plain JSON, add or reuse a `ResponseParser`.
4. Run it through the app's existing `Client`; map errors at the API boundary.
5. Add a test with a fake response (`references/testing.md`).
