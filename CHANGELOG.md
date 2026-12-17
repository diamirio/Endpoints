# Release notes

## 5.0.0

- `Request` now encodes `+` in query values as `%2B` instead of sending a literal plus. Pass unescaped query values and update any URL snapshots or signatures that relied on the old encoding.
- Multipart field names and filenames now encode quotes, carriage returns, and line feeds.
- Responses with unknown charsets now fall back to UTF-8.
- `BasicAuthorization` and `URLSessionTaskResult` now conform to `Sendable`. `CodableString` conforms when its value is `Sendable`.
- `Session` invalidates the URL session it creates on release. Pass a caller-owned `URLSession` if it needs to outlive the wrapper. The initializer now takes `URLSession?` for `using:`. Existing calls that omit `using:` or pass a session are unchanged.
