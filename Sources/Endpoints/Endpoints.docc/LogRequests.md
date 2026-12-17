# Log requests without leaking credentials

Log every request and response, and keep credentials out of the log.

## The end result

A client that logs to your own `Logger`, redacts one more header, and prints a cURL command for a request.

## Before you start

Read <doc:LoggingAndRedaction>, which explains what is redacted and what is not.

## Steps

### Add the middleware

@Snippet(path: "Endpoints/Snippets/Logging", slice: "basic")

### Choose the logger and the redacted headers

@Snippet(path: "Endpoints/Snippets/Logging", slice: "configured")

### Print a cURL command

@Snippet(path: "Endpoints/Snippets/Logging", slice: "curl")

## The complete result

The middleware in the second step is the complete result. Pass it in the `middleware` array of the ``Client``.
