# Calls and requests

Describe one operation of a Web API as a type.

## The problem

When a request is built where it is sent, the path, the query, the body and the type of the response are spread across the app. A typo in a path compiles, and the compiler cannot tell which response type belongs to which request.

## The concept

A ``Call`` is a `Sendable` type that holds the request of one operation and names the parser for its response. See <doc:Parsers> for parsers. A ``Call`` returns a ``Request`` from ``Call/request``.

@Snippet(path: "Endpoints/Snippets/Basics", slice: "call")

A ``Request`` has a ``HTTPMethod``, a path, an optional query, optional headers and an optional ``Body``. A path is relative to the base URL of the client. See <doc:BaseURLs>. For a one-off request, ``AnyCall`` takes a request and a parser directly.

@Snippet(path: "Endpoints/Snippets/Basics", slice: "anycall")

### Bodies

``JSONEncodedBody`` encodes a value as JSON. Its initializers throw if the value cannot be encoded, and ``Call/request`` does not throw. A call therefore encodes the body in its own throwing `init`. ``FormEncodedBody`` sends `application/x-www-form-urlencoded` and percent-encodes every character that is not alphanumeric or one of `*-._`. ``MultipartBody`` sends files and fields, and escapes names and filenames.

Each body sets its own `Content-Type`, and a header on the ``Request`` wins over it. To send each kind, see <doc:SendBodies>.

## What it unlocks

A ``Client`` sends a ``Call``. See <doc:ClientsAndResponses>.
