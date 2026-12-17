# Release notes

## 5.0.0

- Multipart field names and filenames now encode quotes, carriage returns, and line feeds.
- Responses with unknown charsets now fall back to UTF-8.
- `BasicAuthorization` and `URLSessionTaskResult` now conform to `Sendable`. `CodableString` conforms when its value is `Sendable`.
- `Session` invalidates the URL session it creates on release. Pass a caller-owned `URLSession` if it needs to outlive the wrapper. The initializer now takes `URLSession?` for `using:`. Existing calls that omit `using:` or pass a session are unchanged.
