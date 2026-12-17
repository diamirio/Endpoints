# ``EndpointsTesting``

Test code that sends calls, and build previews, without a network.

## Overview

`EndpointsTesting` is a separate library product, so production targets do not link it. ``MockMiddleware`` answers requests from stubs at the HTTP level, so the real validators and parser of the client still run.

@Snippet(path: "Endpoints/Snippets/Testing", slice: "mock")

- A stub matches a call type with an optional predicate, or a method and a path. A path matches the end of the URL path.
- A stub lists its responses. They are used in order, and the last one repeats.
- ``MockResponse`` has `json`, `text`, `data(_:contentType:status:)`, `fixture(_:in:status:)`, `status`, `failure` and `delayed(by:)`. Use `data` for formats such as XML.
- A request that no stub matches throws ``MockError``. Use ``MockMiddleware/Unmatched/passThrough`` to send it on instead.

## Inspect and change stubs

``MockMiddleware/requests`` returns the requests in order. ``MockMiddleware/override(_:)`` adds a stub that answers first, and ``MockMiddleware/reset()`` restores the initial stubs.

@Snippet(path: "Endpoints/Snippets/Testing", slice: "assert")

## Topics

- ``MockMiddleware``
- ``MockStub``
- ``MockResponse``
- ``MockError``
