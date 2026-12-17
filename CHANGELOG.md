# Release notes

## 5.0.0

- Multipart field names and filenames now encode quotes, carriage returns, and line feeds.
- Responses with unknown charsets now fall back to UTF-8.
- `BasicAuthorization` and `URLSessionTaskResult` now conform to `Sendable`. `CodableString` conforms when its value is `Sendable`.
- `Client` is one actor configured by values: `Client(baseURL:validators:urlSession:debug:)`. It replaces `Session`, the `Client` protocol and `DefaultClient`. `send(_:)` replaces `dataTask(for:)` and returns a `Response` with `value`, `response`, `statusCode` and `header(_:)`.
- `ResponseValidator.validate` and `Call.validate` take a non-optional `HTTPURLResponse` and `Data`.
- `Client` invalidates the URL session it creates on release. Pass a caller-owned `URLSession` if it needs to outlive the client.
