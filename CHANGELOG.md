# Release notes

## 5.0.0

- Multipart field names and filenames now encode quotes, carriage returns, and line feeds.
- Responses with unknown charsets now fall back to UTF-8.
- `BasicAuthorization` and `URLSessionTaskResult` now conform to `Sendable`. `CodableString` conforms when its value is `Sendable`.
- `Client` is one actor configured by values: `Client(baseURL:middleware:validators:urlSession:)`. It replaces `Session`, the `Client` protocol and `DefaultClient`. `send(_:)` replaces `dataTask(for:)` and returns a `Response` with `value`, `response`, `statusCode` and `header(_:)`.
- `Client` takes `middleware:`, steps that wrap the network call. A `Middleware` sees the raw request and the raw HTTP response, and can change the request, answer without sending, or send more than once. `DefaultHeadersMiddleware` and `InlineMiddleware` are built in. `Call` has an `attributes` property with an empty default.
- `LoggingMiddleware` logs the request, and then the status, duration and size of the response or the error. The `debug:` parameter and the `debug` property of `Client` are removed, so use `middleware: [LoggingMiddleware()]`. Bodies are logged only with `logBodies`.
- `cURLRepresentation`, `debugDescription` and the response description replace the values of `Authorization`, `Proxy-Authorization`, `Cookie` and `Set-Cookie` with `<redacted>`. `cURLRepresentation(prettyPrinted:bodyEncoding:redactedHeaders:)` and `HTTPURLResponse.debugDescription(redactedHeaders:)` take the names to redact, and an empty set prints the real values.
- `AuthMiddleware` adds a token and refreshes it with a single flight refresh, so requests that fail together share one refresh. `TokenProvider` is the protocol that your token store implements. `TokenAuthorizer` holds the same logic for requests that you build yourself, and `RequestAttribute.noAuthentication` marks a call that goes out without a token.
- The new `EndpointsTesting` library product has `MockMiddleware`, which answers requests from stubs without a network.
- `ResponseValidator.validate` and `Call.validate` take a non-optional `HTTPURLResponse` and `Data`.
- `Client` invalidates the URL session it creates on release. Pass a caller-owned `URLSession` if it needs to outlive the client.
- The documentation is a DocC catalog with articles and compile-checked snippets. The README links to it. Documentation is built with `ENDPOINTS_DOCS=1`, which adds the `swift-docc-plugin` dependency, so apps that depend on Endpoints do not fetch it.
