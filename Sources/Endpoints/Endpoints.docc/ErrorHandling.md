# Error handling

Catch every failure of ``Client/send(_:)`` with one error type.

## Overview

``Client/send(_:)`` throws `CancellationError` when the task is cancelled. It throws ``EndpointsError`` for every other failure. `send` uses plain `throws`, so a `do` block still needs a final `catch` for the compiler.

``EndpointsError/reason`` classifies the failure. ``EndpointsError/response`` and ``EndpointsError/data`` hold the HTTP response and the body when they exist.

| Reason | Meaning |
|---|---|
| `encoding` | The request could not be built, for example a relative URL that cannot be resolved. |
| `transport` | `URLSession` failed. The case holds the `URLError`. |
| `invalidResponse` | The response was not an HTTP response. |
| `status` | The status code was not acceptable. The case holds a ``StatusCodeError``. |
| `validation` | A call validator or client validator threw. |
| `parsing` | The parser threw. |
| `middleware` | A middleware threw an error that is not one of the above. |

@Snippet(path: "Endpoints/Snippets/ErrorHandling", slice: "reasons")

## Read the body of a failed response

Validation runs before parsing, so the call's parser never sees an HTTP error. Read the body from the error. ``EndpointsError/decodeBody(_:using:)`` decodes it with the same ISO 8601 date and snake case key strategies as ``JSONParser``. ``EndpointsError/parseBody(with:)`` takes a configured parser. Both throw ``EndpointsParsingError`` when the body is missing or empty.

For a 400 response with the body `{"meta":{"error_code":"RATE_LIMITED"}}`:

@Snippet(path: "Endpoints/Snippets/ErrorHandling", slice: "errorBody")

@Snippet(path: "Endpoints/Snippets/ErrorHandling", slice: "errorCode")

## Cancellation

A cancelled task throws `CancellationError`, never wrapped. A `URLError` with the code `.cancelled` is recognized and thrown as `CancellationError` too. A middleware that retries must not retry a cancellation. ``EndpointsError/isCancellation(_:)`` recognizes one.
