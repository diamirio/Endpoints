# Calls, requests and parsers

Build requests with bodies, choose a parser, and validate responses.

## Overview

A ``Call`` returns a ``Request`` and names a ``ResponseParser``. Calls are `Sendable`, so use structs with `Sendable` properties.

## Request bodies

A ``Request`` takes an optional ``Body``. ``JSONEncodedBody`` has two throwing initializers, `init(jsonObject:)` and `init(encodable:)`. Because ``Call/request`` does not throw, a call encodes the body in its own throwing `init`.

@Snippet(path: "Endpoints/Snippets/Requests", slice: "jsonBody")

``FormEncodedBody`` sends `application/x-www-form-urlencoded` and percent-encodes every character that is not alphanumeric or one of `*-._`.

@Snippet(path: "Endpoints/Snippets/Requests", slice: "formBody")

``MultipartBody`` sends files and fields. Names and filenames are escaped.

@Snippet(path: "Endpoints/Snippets/Requests", slice: "multipart")

## Parsers

``JSONParser`` is the usual choice. Pass your own `JSONDecoder` for other date or key strategies. A call returns the configured parser from ``Call/parser``.

@Snippet(path: "Endpoints/Snippets/Parsers", slice: "ownDecoder")

To use one decoder for a whole API, refine ``Call`` once.

@Snippet(path: "Endpoints/Snippets/Parsers", slice: "sharedDecoder")

The built-in parsers are ``JSONParser``, ``StringParser``, ``StringConvertibleParser``, ``DataResponseParser`` and ``NoContentParser``. Use ``NoContentParser`` for a response without a body, such as a delete.

@Snippet(path: "Endpoints/Snippets/Parsers", slice: "noContent")

## Custom parsers

A parser that only needs the body conforms to ``ResponseParser`` and implements `parse(data:encoding:)`. A parser that needs the status code or headers conforms to ``HTTPResponseParser`` and implements `parse(response:data:)`.

@Snippet(path: "Endpoints/Snippets/Parsers", slice: "headerParser")

If a parser conforms to ``DefaultParser``, which requires `init()`, the call creates it with `Parser()`. A parser with required state does not need an empty `init()`. The call returns a configured instance from ``Call/parser``. This parser reads XML with Foundation's `XMLParser`:

@Snippet(path: "Endpoints/Snippets/Parsers", slice: "xmlParser")

## Validation

Validation runs before parsing. ``ResponseValidator/validate(response:data:)`` runs first, then each validator of the client in array order. The first one that throws ends the call. Both receive the response and the body, so a validator can reject a status 200 because of what the body says.

@Snippet(path: "Endpoints/Snippets/Validation", slice: "callValidation")

A validator for all calls of a client goes into ``Client``'s `validators`. Put a validator that looks for a specific status before ``StatusCodeValidator``, so it sees the response first. Pass `validators: []` to accept every response.

@Snippet(path: "Endpoints/Snippets/Validation", slice: "clientValidation")
