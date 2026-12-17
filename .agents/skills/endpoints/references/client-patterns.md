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

Client-wide headers and tokens are added by middleware, which arrives with the next change of 5.0.0. Until then, `Request(header:)` sets per-request headers.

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
