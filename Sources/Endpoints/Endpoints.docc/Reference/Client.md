# ``Client``

## Overview

Learn: <doc:ClientsAndResponses>.

The client resolves paths as <doc:BaseURLs> describes. ``Client/send(_:)`` throws `CancellationError` for a cancelled task and ``EndpointsError`` for every other failure. See <doc:Errors>.

@Snippet(path: "Endpoints/Snippets/Basics", slice: "client")
