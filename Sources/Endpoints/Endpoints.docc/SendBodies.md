# Send JSON, form and multipart bodies

Send a request with a body.

## The end result

A call that sends a JSON body, a form body or a multipart body.

## Before you start

Read <doc:Calls>, which explains calls, requests and bodies.

## Steps

### Send JSON

``JSONEncodedBody`` throws if the value cannot be encoded, so the call encodes it in its own throwing `init`.

@Snippet(path: "Endpoints/Snippets/Requests", slice: "jsonBody")

### Send a form

@Snippet(path: "Endpoints/Snippets/Requests", slice: "formBody")

### Send files

@Snippet(path: "Endpoints/Snippets/Requests", slice: "multipart")

## The complete result

The call in the first step is the complete result. Create it with `try CreateUser(user:)` and send it with ``Client/send(_:)``.
