# Using middleware

Wrap the network call to add headers and tokens, log requests, or answer without sending.

## Overview

A ``Middleware`` wraps the network call of a ``Client``. It sees the raw `URLRequest` and the raw `(Data, HTTPURLResponse)`, so a 401 is an ordinary response inside the chain. It can change the request, answer without sending, and call `next` more than once.

@Snippet(path: "Endpoints/Snippets/Middleware", slice: "timing")

- The first middleware in the array is the outermost.
- The client resolves a relative URL before the chain runs. It runs ``ResponseValidator/validate(response:data:)``, the validators and the parser after it.
- ``DefaultHeadersMiddleware`` sets headers that the request does not already carry. ``InlineMiddleware`` wraps a closure.

@Snippet(path: "Endpoints/Snippets/Middleware", slice: "inline")

### Errors from a middleware

The client classifies a thrown error once, at its boundary. A `URLError` becomes ``EndpointsError/Reason/transport(_:)``. A ``StatusCodeError`` becomes `.status`. An ``EndpointsError`` is kept, and cancellation is thrown unchanged. Any other error becomes `.middleware`.

### Request attributes

``RequestContext`` has the `call`, which you can cast to the concrete type, and the call's ``RequestAttributes``. A call declares markers with `attributes`, and a middleware reads them.

@Snippet(path: "Endpoints/Snippets/Middleware", slice: "attributes")

## Authentication

``AuthMiddleware`` adds a token to each request and refreshes it when the server rejects it. You provide a ``TokenProvider``, which stores the token and fetches a new one. An actor is the usual choice.

@Snippet(path: "Endpoints/Snippets/Authentication", slice: "provider")

@Snippet(path: "Endpoints/Snippets/Authentication", slice: "client")

- The middleware sets `Authorization: Bearer <token>` from ``TokenProvider/currentToken()`` and replaces a value that the request already has. Pass `scheme:` for another scheme.
- A response that satisfies `shouldRefresh` makes the middleware refresh the token and send the request once more. The default is status 401, and 403 does not refresh. A second rejection is returned as a response, so the validators report it as `.status`.
- Refreshes are single flight. Requests that fail at the same time wait for one refresh. A request that was rejected with an older token than the current one retries with the current token and does not refresh. Cancelling one waiting request does not cancel the refresh.
- If the refresh throws, every waiting request fails with that error as `.middleware`, or as `.transport` for a `URLError`. `onAuthenticationFailure` runs once for the refresh with the raw error. Do not throw ``StatusCodeError`` from ``TokenProvider/refreshToken(replacing:)``, because the client reports it as `.status`.
- Without a token, a request goes out without the header and is never refreshed.
- Send the refresh request outside this client, or mark its call `[.noAuthentication]`. A rejected refresh that goes through ``AuthMiddleware`` waits for itself.

A call marks a public endpoint with `[.noAuthentication]`.

@Snippet(path: "Endpoints/Snippets/Authentication", slice: "public")

A request that you build yourself, such as a file download, can use the same refresh through a ``TokenAuthorizer``.

@Snippet(path: "Endpoints/Snippets/Authentication", slice: "authorizer")

## Logging

``LoggingMiddleware`` logs each request, and then the response status, the duration and the size, or the error. It rethrows every error unchanged.

@Snippet(path: "Endpoints/Snippets/Logging", slice: "basic")

- The values of `Authorization`, `Proxy-Authorization`, `Cookie` and `Set-Cookie` are replaced with `<redacted>`. Header names are matched without regard to case. Pass your own set to redact other headers, such as `X-Api-Key`, or an empty set to print the real values while you debug locally.
- Bodies are logged only with `logBodies`, and are cut at `maxBodyLength` characters.
- Redaction covers headers. A URL, a query string or a body can still hold personal data. The messages are logged with `privacy: .private`.
- Place the middleware before ``AuthMiddleware`` to log the request without a token. After it, the log shows the request that is sent, and a retry as a second request.

@Snippet(path: "Endpoints/Snippets/Logging", slice: "configured")

The cURL description of a request redacts the same headers.

@Snippet(path: "Endpoints/Snippets/Logging", slice: "curl")
