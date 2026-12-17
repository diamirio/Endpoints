# Migrating to 5.0

Move from Endpoints 4.x to 5.0.

## The end result

Code that builds against Endpoints 5.0 with the new client, the new error type and instance parsers.

## Before you start

5.0 breaks source compatibility in one release, so an app migrates once. Read <doc:ClientsAndResponses>, <doc:Parsers> and <doc:Errors> for the concepts that changed. The guides for older versions stay in the repository: [4.x](https://github.com/diamirio/Endpoints/blob/develop/Migration/V4_0_0.md), [3.x](https://github.com/diamirio/Endpoints/blob/develop/Migration/V3_0_0.md) and [2.x](https://github.com/diamirio/Endpoints/blob/develop/Migration/V2_0_0.md).

The minimum platforms are now iOS 14, macOS 11, tvOS 14 and watchOS 7.

## Steps

### Replace Session and the Client protocol

``Client`` is one actor that replaces `Session`, the old client protocol and `DefaultClient`. A client is configured with values, so you write no client type of your own.

| Before | After |
|---|---|
| `Session(with: DefaultClient(url: url))` | `Client(baseURL: url)` |
| `Session<MyClient>` | ``Client`` |
| `try await session.dataTask(for: call)` | `try await client.send(call)` |
| The result tuple | ``Response`` with ``Response/value``, ``Response/response``, ``Response/statusCode`` and ``Response/header(_:)`` |
| `Client.encode` override for headers and tokens | ``Middleware`` such as ``DefaultHeadersMiddleware`` and ``AuthMiddleware`` |
| `Client.validate` override | `validators:` of the client and ``ResponseValidator/validate(response:data:)`` |
| `Client.parse` override | The call's parser, or a middleware |
| `Client(debug:)` | ``LoggingMiddleware`` |

``Response`` has no raw body. Use ``DataResponseParser`` to get the bytes as the value. ``ResponseValidator/validate(response:data:)`` takes a non-optional `HTTPURLResponse` and `Data`. The client validates with ``ResponseValidator/validate(response:data:)`` first and then each validator in array order.

@Snippet(path: "Endpoints/Snippets/Migration", slice: "client")

@Snippet(path: "Endpoints/Snippets/Migration", slice: "send")

A relative URL that cannot be resolved is now `EndpointsError.Reason.encoding`. It used to become `.transport`. See <doc:BaseURLs> for the resolution rules.

### Catch one error type

``Client/send(_:)`` throws `CancellationError` for a cancelled task and ``EndpointsError`` for everything else. Construct errors with ``EndpointsError/init(reason:response:data:)``. Read a failed response with ``EndpointsError/decodeBody(_:using:)`` or ``EndpointsError/parseBody(with:)``. Use `reason`, `urlError` or `statusCode` instead of catching `URLError` and the removed `EndpointsSessionError`. When you call ``StatusCodeValidator`` directly, catch ``StatusCodeError``.

@Snippet(path: "Endpoints/Snippets/Migration", slice: "catch")

### Parsers are instances

The client parses with the instance on ``Call/parser``, so a call can configure or share a parser.

| Before | After |
|---|---|
| A custom parser type to change one decoder setting | ``JSONParser`` with `init(decoder:)` |
| An empty `init()` on a parser with required state | Return a configured parser from ``Call/parser`` |
| ``DataParser`` requires `init()` | Conform to ``DefaultParser`` to keep the automatic `Parser()` |
| A body-only method that only threw, for a parser that reads headers | Implement `parse(response:data:)` of ``HTTPResponseParser`` only |
| `C.Parser()` in generic code | `call.parser`, or constrain `C.Parser` to ``DefaultParser`` |

### Other changes

- ``Client`` creates a `URLSession` when you pass none, and invalidates it when the client is released. A session you pass is not touched.
- Multipart names and filenames are escaped, and a response with an unknown charset is decoded as UTF-8.
- ``CodableString``, ``BasicAuthorization`` and ``URLSessionTaskResult`` are `Sendable`.
- A middleware wraps the network call. See <doc:MiddlewareChain>.

## The complete result

The client and the call of the first step are the complete result. Every call site that used `dataTask(for:)` uses ``Client/send(_:)`` instead.
