# Quick start

Send a call and decode the response into a type.

## The end result

A ``Client`` sends a ``Call`` and returns a decoded value. This takes four steps and teaches no concept. Each step links to its explanation.

## Before you start

Add the package. Use `.package(url: "https://github.com/diamirio/Endpoints.git", from: "5.0.0")` in `Package.swift`, and add `Endpoints` to the target. Endpoints needs Swift 6.2.

## Steps

### Describe the response

A response model is `Decodable` and `Sendable`. ``JSONParser`` converts snake case keys, so `image_url` fills `imageUrl`. See <doc:Parsers>.

@Snippet(path: "Endpoints/Snippets/Basics", slice: "model")

### Describe the call

A ``Call`` holds a ``Request`` and names the parser. See <doc:Calls>.

@Snippet(path: "Endpoints/Snippets/Basics", slice: "call")

### Create a client

The base URL ends with a slash. See <doc:ClientsAndResponses> and <doc:BaseURLs>.

@Snippet(path: "Endpoints/Snippets/Basics", slice: "client")

### Send the call

``Client/send(_:)`` returns a ``Response``. See <doc:ClientsAndResponses>.

@Snippet(path: "Endpoints/Snippets/Basics", slice: "send")

## The complete result

@Snippet(path: "Endpoints/Snippets/QuickStart")

## Next

- <doc:Errors> covers what `send` throws.
- <doc:WhyEndpoints> explains what Endpoints replaces.
