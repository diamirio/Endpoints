# Logging and redaction

Log requests and responses without writing a credential to the log.

## The problem

A log line that prints a request prints its `Authorization` header, and the log may be exported with a crash report. The `cURL` form of a request, which people paste into chats, has the same problem.

## The concept

``LoggingMiddleware`` logs each request, and then the response status, the duration and the size, or the error. It rethrows every error unchanged.

@Snippet(path: "Endpoints/Snippets/Logging", slice: "basic")

- The values of `Authorization`, `Proxy-Authorization`, `Cookie` and `Set-Cookie` are replaced with `<redacted>`. Header names are matched without regard to case. The cURL description and the response description of Endpoints redact the same headers.
- Pass your own set to redact other headers, such as `X-Api-Key`, or an empty set to print the real values while you debug locally.
- Bodies are logged only with `logBodies`, and are cut at `maxBodyLength` characters.
- Redaction covers headers. A URL, a query string or a body can still hold personal data. The messages are logged with `privacy: .private`.
- Place the middleware before ``AuthMiddleware`` to log the request without a token. After it, the log shows the request that is sent, and a retry as a second request. See <doc:MiddlewareChain>.

To configure the logger and the redacted headers, see <doc:LogRequests>.
