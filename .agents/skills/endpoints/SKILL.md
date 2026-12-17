---
name: endpoints
description: Build a type-safe Web API layer with diamirio/Endpoints. Use for Calls, Clients, parsers, request bodies, Session, validation, errors, client authentication, testing, or migration.
---

# Endpoints

Endpoints (Swift 6.2+, `Sendable` throughout, `async`/`await`) separates a Web-API layer into small value types. Use it by filling in the extension points below — do not wrap `Session` in another networking layer.

Source of truth is the installed package (`Sources/Core`, `Sources/Async`, `Sources/Parsing`, `Sources/Body`, `Sources/Error`) and the [README](../../../README.md). Read those before assuming an API; this skill only summarizes how the pieces fit.

## References

Load only what the task needs:

- `references/client-patterns.md` — dedicated clients: auth headers, per-request credentials, error mapping, custom validation.
- `references/parsers-and-bodies.md` — custom `ResponseParser`s (headers, files, dates), body types, query/header rules.
- `references/testing.md` — testing Calls and Clients without network.
- `Migration/V4_0_0.md` — upgrading from 3.x.

## The pieces

| Type | Responsibility |
|---|---|
| `Call` | One endpoint: `request` (method, path, query, header, body), `Parser` and optionally a configured `parser`. |
| `HTTPResponseParser` | Turns the response into the call's output type. `ResponseParser` is the body-only variant. |
| `Client` | Everything common to the API: `encode` (base URL, auth), `validate`, `parse`. |
| `Session<CL: Client>` | Actor that runs a call: `try await session.dataTask(for: call)` → `(body, HTTPURLResponse)`. |
| `Body` | Request payload plus its `Content-Type` header. |

Application code owns what Endpoints does not do: login, token refresh, credential storage, retries, caching.

## Minimal flow

```swift
struct GetUser: Call {
    typealias Parser = JSONParser<User>

    let id: Int

    var request: URLRequestEncodable {
        Request(.get, "users/\(id)")
    }
}

let session = Session(with: DefaultClient(url: URL(string: "https://api.example.com/v1/")!))
let (user, response) = try await session.dataTask(for: GetUser(id: 1))
```

- Relative paths are resolved against the client's URL by `DefaultClient.encode`; absolute URLs in a `Request` are left as they are.
- `dataTask(for:)` is `@discardableResult`.
- `Session(with:debug: true)` logs cURL, response and body (privacy `.private`). Never enable it for calls carrying secrets in release builds.

## Rules for Calls

- One `struct` per operation, named after it. Properties must be `Sendable`.
- Declare `Parser` and `request`, plus `parser` when the parser needs configuration. Do not put base URLs, auth or shared headers in a Call; that belongs to the Client.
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

- Wrap a `DefaultClient` and delegate to it; add behavior around it.
- `encode(call:)` — add auth and API-wide headers after `DefaultClient.encode`.
- `validate` — call `DefaultClient.validate` first (status code must be 2xx), then add API-wide rules.
- `parse` — delegate, and optionally map backend error bodies to your own error.
- `Client` must be `Sendable`: use structs with `Sendable` stored properties.

See `references/client-patterns.md` for auth and error-mapping patterns.

## Execution order and errors

`Session.dataTask(for:)` runs:

- `client.encode(call:)`, then `URLSession`, then `call.validate`, `client.validate`, and `client.parse`. A failure skips the remaining stages.
- Catch `CancellationError` separately. For any other failure, switch on `EndpointsError.reason` and read `response` or `data` when needed. Use `decodeBody` or `parseBody(with:)` to read HTTP error bodies because validation runs before parsing.
- Handle errors at the API boundary and expose domain errors to features; do not make every view model pattern-match `EndpointsError`.

## Dos and don'ts

- Do keep one `Session` per `Client` and reuse it; `Session` is an actor and thread-safe.
- Do resolve credentials per request in `encode`; do not mutate shared auth state on a long-lived Client.
- Don't claim Endpoints handles token refresh, 401 logout, retries or caching — it does not.
- Don't use 3.x APIs (`AnyClient`, completion-handler `Session`); in 4.x use `DefaultClient` and `async` calls.
- Don't add a parallel `URLSession` layer for the same backend.

## Checklist: adding an endpoint

1. Create the DTO (`Decodable & Sendable`).
2. Create the `Call` with `Parser` and `request`.
3. If the response is not plain JSON, add or reuse a `ResponseParser`.
4. Run it through the app's existing `Session`; map errors at the API boundary.
5. Add a test with a fake response (`references/testing.md`).
