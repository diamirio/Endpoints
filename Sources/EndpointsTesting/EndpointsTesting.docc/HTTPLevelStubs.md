# HTTP-level stubs

Answer requests without a server, and keep the real client in the test.

## The problem

A test that needs a server is slow and fails when the network does. A stub of the whole client replaces the code under test: the validators, the parser and the error mapping that you want to test never run.

## The concept

``MockMiddleware`` is a middleware that answers at the HTTP level. It returns a status, headers and bytes, so the validators, the parser and the error classification of the real client run on them. Put it last in the middleware array, so that the middleware before it see the same results as with a real network.

@Snippet(path: "Endpoints/Snippets/Testing", slice: "mock")

- A ``MockStub`` matches a call type with an optional predicate, or a method and a path. A path matches the end of the URL path.
- A stub lists its responses. They are used in order, and the last one repeats.
- A ``MockResponse`` is JSON or text, bytes of any format with ``MockResponse/data(_:contentType:status:)``, a fixture file with ``MockResponse/fixture(_:in:status:)``, a bare status with ``MockResponse/status(_:headers:)``, or a failure with ``MockResponse/failure(_:)``. ``MockResponse/delayed(by:)`` adds a delay.
- A request that no stub matches throws ``MockError``. Use ``MockMiddleware/Unmatched/passThrough`` to send it on instead.

``MockMiddleware/requests`` returns the requests in order. ``MockMiddleware/override(_:)`` adds a stub that answers first, and ``MockMiddleware/reset()`` restores the initial stubs.

@Snippet(path: "Endpoints/Snippets/Testing", slice: "assert")

To use it in a test or a preview, see <doc:TestWithoutNetwork>.
