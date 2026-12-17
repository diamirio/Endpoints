# Why Endpoints

A network layer for a Web API repeats the same work in every project. Endpoints does that work once.

## The problem

Every project that talks to a Web API writes the same parts again:

- URLs are built from strings, and one wrong slash changes the destination.
- A response is decoded at each call site, so a wrong date format fails far from where it was chosen.
- Status codes are checked by hand, and the error body of a failed request is lost.
- Errors arrive in several shapes, so callers write several `catch` clauses.
- Tokens, headers and logging are added by subclassing a client, and a log can leak a credential.
- Tests need a server, or a custom `URLProtocol`.

## What Endpoints gives you

- One type for each operation: a ``Call`` holds the request and the parser. See <doc:Calls>.
- One configured client for the whole API: ``Client``. It is an actor and takes values, so you write no client type. See <doc:ClientsAndResponses>.
- One error type: ``EndpointsError``, with a reason. Cancellation is the only other error. See <doc:Errors>.
- Middleware that wraps the network call for headers, tokens and logging. See <doc:MiddlewareChain>.
- Stubs that answer at the HTTP level, so tests and previews run without a network. They come in the `EndpointsTesting` module, which has its own documentation.

Everything you pass to a client is `Sendable`, so a client can be shared by any number of tasks in Swift 6 mode.

## Where to start

Start with <doc:QuickStart>. To learn the concepts in order, continue with <doc:Calls>.
