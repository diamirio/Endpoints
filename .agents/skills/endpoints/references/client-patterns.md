# Client patterns

A `Client` is configured by values. Write no client type of your own and do not forward to another client.

## Configuring a client

```swift
let client = Client(
    baseURL: URL(string: "https://api.example.com/v1/")!,
    validators: [ApiErrorValidator(), StatusCodeValidator()]
)
```

- `Call.validate` runs first, then each validator in array order. The first one that throws ends the call.
- A validator receives a non-optional `HTTPURLResponse` and `Data`. It can reject a 200 because of the body.
- `Client` is an actor. Share one instance per backend.

## Headers and tokens

Client-wide headers and tokens go in middleware. `Request(header:)` sets per-request headers.

```swift
struct TokenMiddleware: Middleware {
    let tokens: any TokenProvider   // your type, must be Sendable; refresh logic lives here, not in Endpoints

    func handle(_ request: URLRequest, context: RequestContext, next: Next) async throws -> (Data, HTTPURLResponse) {
        var request = request
        let token = try await tokens.validToken()
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return try await next(request)
    }
}

let client = Client(
    baseURL: URL(string: "https://api.example.com/v1/")!,
    middleware: [DefaultHeadersMiddleware(["Accept": "application/json"]), TokenMiddleware(tokens: tokens)]
)
```

- The first middleware is the outermost. Only the network call is wrapped.
- A middleware sees the raw response. A 401 arrives as a response, not as an error.
- A `URLError` becomes `.transport` and a `StatusCodeError` becomes `.status`. Any other error a middleware throws becomes `.middleware`, so give your errors a type your API boundary recognizes, and do not throw `StatusCodeError` for a failure that is not an HTTP status.
- A middleware that resends must not resend after a cancellation. Check `EndpointsError.isCancellation(_:)`.
- `context.call` is the call. Cast it to the concrete type to read its properties. A call can mark itself with `var attributes: RequestAttributes`, and a middleware reads `context.attributes`.

- Resolve the credential per request. Keep it in the request that the middleware passes on, not in a shared header dictionary.
- Never log tokens. `Client(debug: true)` logs the full cURL including `Authorization`.
- `BasicAuthorization(user:password:).header` gives a ready `Authorization` header for Basic auth.

## Mapping backend errors

Non-2xx responses fail in the validators, before parsing. To map the error body of a failed request, put a validator before `StatusCodeValidator()`:

```swift
struct ApiErrorValidator: ResponseValidator {
    func validate(response: HTTPURLResponse, data: Data) async throws {
        guard !(200 ..< 300).contains(response.statusCode),
              let body = try? JSONDecoder().decode(ApiErrorBody.self, from: data)
        else { return }
        throw StatusCodeError.unacceptable(code: response.statusCode, reason: body.message)
    }
}
```

The client classifies `StatusCodeError` as `EndpointsError.Reason.status`. Any other error from a validator becomes `.validation`.

## Custom status handling

`StatusCodeValidator` accepts 200..<300. For other rules (maintenance 503, expected 404), add a validator to the client (API-wide) or implement `validate` in the Call (endpoint-specific, runs first). Pass `validators: []` to accept every status.

## Several backends

One `Client` per backend and base URL. Share the underlying `URLSession` by passing it as `urlSession:` if the connection pool should be shared. A `URLSession` you pass is yours to invalidate. A `Client` invalidates only the `URLSession` it created.
