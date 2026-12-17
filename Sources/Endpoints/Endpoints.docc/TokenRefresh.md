# Token refresh

Add a token to requests and refresh it once when it expires.

## The problem

When a token expires, every request that is in flight fails with 401 at the same time. If each of them refreshes the token, the server receives many refresh requests, and all but the first fail because the refresh token is used up.

## The concept

``AuthMiddleware`` adds a token to each request and refreshes it when the server rejects it. The refresh is single flight: requests that fail at the same time wait for one refresh. You provide a ``TokenProvider``, which stores the token and fetches a new one. An actor is the usual choice.

@Snippet(path: "Endpoints/Snippets/Authentication", slice: "provider")

@Snippet(path: "Endpoints/Snippets/Authentication", slice: "client")

- The middleware sets `Authorization: Bearer <token>` from ``TokenProvider/currentToken()`` and replaces a value that the request already has. Pass `scheme:` for another scheme.
- A response that satisfies `shouldRefresh` makes the middleware refresh the token and send the request once more. The default is status 401. 403 does not refresh. A second rejection is returned as a response, so the validators report it as the reason `status`.
- A request that was rejected with an older token than the current one retries with the current token and does not refresh. Cancelling one waiting request does not cancel the refresh.
- If the refresh throws, every waiting request fails with that error as the reason `middleware`, or as `transport` for a `URLError`. `onAuthenticationFailure` runs once for the refresh with the raw error. Do not throw ``StatusCodeError`` from ``TokenProvider/refreshToken(replacing:)``, because the client reports it as `status`.
- Without a token, a request goes out without the header and is never refreshed. A request that is rejected after the user signed out is returned as a response and does not refresh.
- A call marks a public endpoint with the attribute `noAuthentication`, which sends it without a token.

@Snippet(path: "Endpoints/Snippets/Authentication", slice: "public")

- Send the refresh request outside the client that uses ``AuthMiddleware``, or mark its call with `noAuthentication`. A rejected refresh that goes through the middleware waits for itself.

A request that you build yourself, such as a file download, can use the same refresh through a ``TokenAuthorizer``.

@Snippet(path: "Endpoints/Snippets/Authentication", slice: "authorizer")

To set this up step by step, see <doc:RefreshTokens>.
