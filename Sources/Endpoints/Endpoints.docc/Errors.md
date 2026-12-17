# Errors

Handle every failure of a call with one error type.

## The problem

In earlier versions a failure reached the caller as a `URLError`, an error from the client, a nested error, or a session error, and cancellation arrived as `URLError(.cancelled)`. Callers needed several `catch` shapes, and they could not read an error code from a failed response.

## The concept

``Client/send(_:)`` throws `CancellationError` when the task is cancelled. It throws ``EndpointsError`` for every other failure. `send` uses plain `throws`, so a `do` block still needs a final `catch` for the compiler.

``EndpointsError`` has a reason. ``EndpointsError/response`` and ``EndpointsError/data`` hold the HTTP response and the body when they exist.

| Reason | Meaning |
|---|---|
| `encoding` | The request could not be built, for example a relative URL that cannot be resolved. |
| `transport` | `URLSession` failed. The case holds the `URLError`. |
| `invalidResponse` | The response was not an HTTP response. |
| `status` | The status code was not acceptable. The case holds a ``StatusCodeError``. |
| `validation` | A validator of the call or the client threw. |
| `parsing` | The parser threw. |
| `middleware` | A middleware threw an error that is not one of the above. |

@Snippet(path: "Endpoints/Snippets/ErrorHandling", slice: "reasons")

Validation runs before parsing, so the parser of the call never sees an HTTP error. Read the body from the error instead. ``EndpointsError/decodeBody(_:using:)`` decodes it with the same ISO 8601 date and snake case key strategies as ``JSONParser``. ``EndpointsError/parseBody(with:)`` takes a configured parser. Both throw ``EndpointsParsingError`` when the body is missing or empty. To read an error code, see <doc:ReadErrorCode>.

### Cancellation

A cancelled task throws `CancellationError`, never wrapped. A `URLError` with the code `.cancelled` is thrown as `CancellationError` too. A middleware that retries must not retry a cancellation. ``EndpointsError/isCancellation(_:)`` recognizes one.
