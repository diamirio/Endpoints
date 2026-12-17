# ``Middleware``

## Overview

Learn: <doc:MiddlewareChain>.

A middleware that resends a request must not resend after a cancellation. ``EndpointsError/isCancellation(_:)`` recognizes one.

@Snippet(path: "Endpoints/Snippets/Middleware", slice: "timing")
