# Add a token and refresh it when it expires

Send a token with every request and refresh it once when the server rejects it.

## The end result

A client that adds `Authorization: Bearer <token>`, refreshes an expired token once for all requests that fail together, and signs the user out when the refresh fails.

## Before you start

Read <doc:MiddlewareChain>, which explains middleware, and <doc:TokenRefresh>, which explains the rules of the refresh.

## Steps

### Store the token

Write an actor that conforms to ``TokenProvider``. Fetch the new token with a request that does not go through this client.

@Snippet(path: "Endpoints/Snippets/Authentication", slice: "provider")

### Add the middleware

@Snippet(path: "Endpoints/Snippets/Authentication", slice: "client")

### Mark public calls

A public call sends no token and never refreshes.

@Snippet(path: "Endpoints/Snippets/Authentication", slice: "public")

### Share the refresh with a hand-built request

@Snippet(path: "Endpoints/Snippets/Authentication", slice: "authorizer")

## The complete result

The client in the second step is the complete result.
