# Validation

Reject a response before it is parsed.

## The problem

A status code does not say whether a response is usable. A server can answer 200 with an error in the body, or answer 503 during maintenance. Parsing such a response either fails with a decoding error or produces a wrong value.

## The concept

A validator is a ``ResponseValidator``. It receives the response and the body, and throws if it rejects them. Validation runs before parsing. ``ResponseValidator/validate(response:data:)`` of the call runs first, then each validator of the client in array order. The first one that throws ends the call.

@Snippet(path: "Endpoints/Snippets/Validation", slice: "callValidation")

A validator for all calls of a client goes into the `validators` of the ``Client``. The default is ``StatusCodeValidator``, which accepts status codes 200 to 299. Put a validator that looks for a specific status before it, so it sees the response first. Pass `validators: []` to accept every response.

@Snippet(path: "Endpoints/Snippets/Validation", slice: "clientValidation")

A ``StatusCodeError`` thrown by a validator becomes the reason `status`. Any other error becomes the reason `validation`. See <doc:Errors>.

## What it unlocks

Validation runs before parsing, so the parser of a call never sees an HTTP error. The body of a failed response is on the error. See <doc:Errors>.
