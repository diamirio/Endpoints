# Read an error code from a failed response

Read the error code that an API sends in the body of a 400 response.

## The end result

A function that returns `RATE_LIMITED` for a response with the body `{"meta":{"error_code":"RATE_LIMITED"}}`.

## Before you start

Read <doc:Validation>, which explains why the parser never sees a failed response, and <doc:Errors>, which explains the error and its body.

## Steps

### Describe the error body

@Snippet(path: "Endpoints/Snippets/ErrorHandling", slice: "errorBody")

### Catch the error and decode its body

Catch `CancellationError` first, then ``EndpointsError``. For the reason `status`, decode the body of the error.

@Snippet(path: "Endpoints/Snippets/ErrorHandling", slice: "errorCode")

## The complete result

The function in the last step is the complete result.
