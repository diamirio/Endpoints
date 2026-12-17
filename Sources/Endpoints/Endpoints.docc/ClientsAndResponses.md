# Clients and responses

Send calls with one configured client and read the result.

## The problem

Every call of an API shares a base URL, validation rules, headers and a `URLSession`. Projects wrote a client type for each API to hold them, and forwarded the rest of the methods by hand.

## The concept

A ``Client`` holds what all calls of an API share. You configure it with values and write no client type of your own. A client has a base URL, the middleware that wraps the network call (see <doc:MiddlewareChain>), the validators that check every response (see <doc:Validation>), and an optional `URLSession`.

@Snippet(path: "Endpoints/Snippets/Basics", slice: "configured")

- The validators default to ``StatusCodeValidator``.
- If you pass a `URLSession`, you manage its lifetime. Otherwise the client creates one and invalidates it when the client is released.
- ``Client`` is an actor, so one instance can be shared by any number of tasks.

``Client/send(_:)`` sends a ``Call`` and returns a ``Response``.

@Snippet(path: "Endpoints/Snippets/Basics", slice: "send")

A ``Response`` holds the parsed `value`, the `HTTPURLResponse`, the status code and a case-insensitive header lookup. It does not keep the raw body. Use ``DataResponseParser`` to get the bytes as the value.

## What it unlocks

``Client/send(_:)`` resolves the path against the base URL. See <doc:BaseURLs>. It then runs the middleware, the validators and the parser, which the next pages explain.
