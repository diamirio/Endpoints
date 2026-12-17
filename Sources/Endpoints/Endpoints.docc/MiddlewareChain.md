# The middleware chain

Wrap the network call to change requests, read raw responses or answer without sending.

## The problem

Headers, tokens, logging and delays belong to every request, not to one call. Without a place for them, they end up in a subclass of the client, or are repeated in each call.

## The concept

A ``Middleware`` wraps the network call of a ``Client``. It sees the raw `URLRequest` and the raw `(Data, HTTPURLResponse)`, so a 401 is an ordinary response inside the chain. It can change the request, answer without sending, and call `next` more than once.

@Snippet(path: "Endpoints/Snippets/Middleware", slice: "timing")

- The first middleware in the array is the outermost.
- The client resolves a relative URL before the chain runs. It runs the validators and the parser after it. See <doc:Validation> and <doc:Parsers>.
- ``DefaultHeadersMiddleware`` sets headers that the request does not already carry. ``InlineMiddleware`` wraps a closure.

@Snippet(path: "Endpoints/Snippets/Middleware", slice: "inline")

### Errors from a middleware

The client classifies a thrown error once, at its boundary. A `URLError` becomes the reason `transport`. A ``StatusCodeError`` becomes `status`. An ``EndpointsError`` is kept, and cancellation is thrown unchanged. Any other error becomes `middleware`. See <doc:Errors>.

### Request attributes

A middleware sometimes needs to know something about the call. ``RequestContext`` has the call, which you can cast to the concrete type, and the ``RequestAttributes`` of the call. A call declares markers in ``Call/attributes``, and a middleware reads them.

@Snippet(path: "Endpoints/Snippets/Middleware", slice: "attributes")

## What it unlocks

Two middleware ship with Endpoints beyond headers: ``AuthMiddleware``, which <doc:TokenRefresh> explains, and ``LoggingMiddleware``, which <doc:LoggingAndRedaction> explains.
