# Getting started

Send your first call and decode the response into a `Codable` type.

## Overview

A request needs three things: a ``Client`` that knows the base URL, a ``Call`` that describes the operation, and a model for the response.

### Describe the response

A model is a `Decodable` and `Sendable` type. ``JSONParser`` decodes with `.convertFromSnakeCase` and `.iso8601`, so a JSON key such as `image_url` fills a property named `imageUrl`. Do not add a `CodingKeys` case for it, because the decoder converts the key before it looks it up.

@Snippet(path: "Endpoints/Snippets/Basics", slice: "model")

### Describe the call

Make one ``Call`` type for each operation of the API. It names the parser and builds the ``Request``.

@Snippet(path: "Endpoints/Snippets/Basics", slice: "call")

For a one-off request, ``AnyCall`` takes the request directly.

@Snippet(path: "Endpoints/Snippets/Basics", slice: "anycall")

### Create a client

A client holds what all calls of an API share. You configure it with values and write no client type of your own. The base URL must end with a slash. See <doc:BaseURLsAndPaths>.

@Snippet(path: "Endpoints/Snippets/Basics", slice: "client")

### Send the call

``Client/send(_:)`` returns a ``Response``. It holds the parsed value, the `HTTPURLResponse`, the status code and a case-insensitive header lookup. It does not keep the raw body. Use ``DataResponseParser`` to get the bytes as the value.

@Snippet(path: "Endpoints/Snippets/Basics", slice: "send")

### Configure the client

The client takes middleware, validators and an optional `URLSession`. Validators default to ``StatusCodeValidator``. If you pass a `URLSession`, you manage its lifetime. Otherwise the client creates one and invalidates it when the client is released.

@Snippet(path: "Endpoints/Snippets/Basics", slice: "configured")

## Next steps

- <doc:CallsAndParsers> covers bodies, parsers and validation.
- <doc:ErrorHandling> covers what `send` throws.
- <doc:UsingMiddleware> covers headers, tokens and logging.
