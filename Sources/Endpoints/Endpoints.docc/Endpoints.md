# ``Endpoints``

Write a type-safe network layer for a Web API.

## Overview

A ``Call`` holds the request for one operation and the parser for its response. A ``Client`` sends calls. It runs the middleware you configure, validates the response and parses it, and returns a ``Response`` with the parsed value.

Every type that you pass to a client is `Sendable`, and the client is an actor, so any number of tasks can share it. Endpoints requires Swift 6.2 and iOS 14, macOS 11, tvOS 14, watchOS 7 or visionOS 1.

For an example project, see [Endpoints-Example](https://github.com/diamirio/Endpoints-Example).

## Topics

### Essentials

- <doc:GettingStarted>
- <doc:CallsAndParsers>
- <doc:BaseURLsAndPaths>
- <doc:ErrorHandling>

### Adding behavior

- <doc:UsingMiddleware>
- <doc:MigratingTo5>

### Sending calls

- ``Client``
- ``Response``
- ``Call``
- ``AnyCall``

### Requests and bodies

- ``Request``
- ``HTTPMethod``
- ``URLRequestEncodable``
- ``Body``
- ``JSONEncodedBody``
- ``FormEncodedBody``
- ``MultipartBody``

### Parsing responses

- ``ResponseParser``
- ``HTTPResponseParser``
- ``DataParser``
- ``DefaultParser``
- ``JSONParser``
- ``StringParser``
- ``StringConvertibleParser``
- ``DataResponseParser``
- ``NoContentParser``
- ``DictionaryParser``

### Validating responses

- ``ResponseValidator``
- ``StatusCodeValidator``

### Errors

- ``EndpointsError``
- ``StatusCodeError``
- ``EndpointsParsingError``

### Middleware

- ``Middleware``
- ``Next``
- ``RequestContext``
- ``RequestAttribute``
- ``RequestAttributes``
- ``DefaultHeadersMiddleware``
- ``InlineMiddleware``
- ``AuthMiddleware``
- ``TokenProvider``
- ``TokenAuthorizer``
- ``LoggingMiddleware``

### Other

- ``CodableString``
- ``BasicAuthorization``
