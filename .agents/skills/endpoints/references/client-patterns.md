# Client patterns

The documentation at https://diamirio.github.io/Endpoints/documentation/endpoints/ has the full guides. Its examples are compiled in `Snippets/`.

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
- End the base URL with a slash. Relative paths resolve with standard URL rules, so `https://base.test/api/v1` plus `users` gives `https://base.test/api/users`, and a path with a leading slash replaces the whole base path.

## Headers and tokens

Client-wide headers and tokens go in middleware. `Request(header:)` sets per-request headers.

```swift
actor SessionTokens: TokenProvider {
    private var token: String?

    func currentToken() async throws -> String? { token }

    func refreshToken(replacing rejected: String?) async throws -> String {
        let fresh = try await api.exchangeRefreshToken()   // your own request, not sent through this client
        token = fresh
        return fresh
    }
}

let client = Client(
    baseURL: URL(string: "https://api.example.com/v1/")!,
    middleware: [
        DefaultHeadersMiddleware(["Accept": "application/json"]),
        AuthMiddleware(provider: tokens, onAuthenticationFailure: { _ in await signOut() })
    ]
)
```

- The first middleware is the outermost. Only the network call is wrapped.
- A middleware sees the raw response. A 401 arrives as a response, not as an error.
- A `URLError` becomes `.transport` and a `StatusCodeError` becomes `.status`. Any other error a middleware throws becomes `.middleware`, so give your errors a type your API boundary recognizes, and do not throw `StatusCodeError` for a failure that is not an HTTP status.
- A middleware that resends must not resend after a cancellation. Check `EndpointsError.isCancellation(_:)`.
- `context.call` is the call. Cast it to the concrete type to read its properties. A call can mark itself with `var attributes: RequestAttributes`, and a middleware reads `context.attributes`.

- `AuthMiddleware` sets `Authorization: Bearer <token>`, sends a request once more after a 401 with a refreshed token, and returns a second 401 as a response that becomes `.status`. Do not write this loop yourself.
- Refreshes are single flight: concurrent 401 responses wait for one `refreshToken(replacing:)`. `onAuthenticationFailure` runs once per failed refresh, so sign the user out there and not per request.
- Mark a call to a public endpoint with `var attributes: RequestAttributes { [.noAuthentication] }`. It carries no token and never refreshes.
- Throw your own error type from `refreshToken(replacing:)`. A `StatusCodeError` would look like a server status.
- Send the refresh request outside this client, or mark its call `.noAuthentication`, and do the same for any request that `onAuthenticationFailure` awaits. Otherwise a rejected refresh waits for itself.
- A request that is rejected after sign-out, so `currentToken()` is `nil`, does not refresh and is not reported again.
- A request outside the chain, such as a download, shares the refresh through `TokenAuthorizer`: create one, pass it to `AuthMiddleware(authorizer:)`, and use `authorize(_:)` and `refresh(after:)` for the hand-built request. `refresh(after:)` returns `nil` when the user is signed out.
- Resolve the credential per request. Keep it in the request that the middleware passes on, not in a shared header dictionary.
- `LoggingMiddleware` replaces the values of `Authorization`, `Proxy-Authorization`, `Cookie` and `Set-Cookie` with `<redacted>`, in the same way as `cURLRepresentation` and `debugDescription`. Put it after `AuthMiddleware` to log the request that is sent. Passing `redactedHeaders: []` prints the real values, so do not ship that.
- Never log tokens, and do not turn on `logBodies` for a body that carries credentials. Redaction covers headers only.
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

To read the error body at the call site instead, use `EndpointsError.decodeBody(_:using:)` or `parseBody(with:)`. They read `EndpointsError.data` and throw `EndpointsParsingError.missingData` when the body is empty.

## Custom status handling

`StatusCodeValidator` accepts 200..<300. For other rules (maintenance 503, expected 404), add a validator to the client (API-wide) or implement `validate` in the Call (endpoint-specific, runs first). Pass `validators: []` to accept every status.

## Several backends

One `Client` per backend and base URL. Share the underlying `URLSession` by passing it as `urlSession:` if the connection pool should be shared. A `URLSession` you pass is yours to invalidate. A `Client` invalidates only the `URLSession` it created.
