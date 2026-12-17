# ``Endpoints``

Write a type-safe network layer for a Web API.

## Overview

A ``Call`` holds the request for one operation and the parser for its response. A ``Client`` sends calls. It runs the middleware you configure, validates the response and parses it, and returns a ``Response`` with the parsed value.

Everything that you pass to a client is `Sendable`, and the client is an actor, so any number of tasks can share it. Endpoints requires Swift 6.2 and iOS 14, macOS 11, tvOS 14, watchOS 7 or visionOS 1.

The documentation has four parts. The quick start gets code running. Learn explains each concept in the order to learn it. The guides each solve one task. The reference describes every public type. The `EndpointsTesting` module has its own documentation for tests and previews.

For an example project, see [Endpoints-Example](https://github.com/diamirio/Endpoints-Example).

## Topics

### Quick start

- <doc:QuickStart>

### Learn

- <doc:WhyEndpoints>
- <doc:Calls>
- <doc:ClientsAndResponses>
- <doc:BaseURLs>
- <doc:Parsers>
- <doc:Validation>
- <doc:Errors>
- <doc:MiddlewareChain>
- <doc:TokenRefresh>
- <doc:LoggingAndRedaction>

### Guides

- <doc:SendBodies>
- <doc:ReadErrorCode>
- <doc:ParseXML>
- <doc:ShareADecoder>
- <doc:RefreshTokens>
- <doc:LogRequests>
- <doc:MigratingTo5>

### Reference: sending calls

- ``Client``
- ``Response``
- ``Call``
- ``AnyCall``

### Reference: requests and bodies

- ``Request``
- ``HTTPMethod``
- ``Parameters``
- ``URLRequestEncodable``
- ``Body``
- ``JSONEncodedBody``
- ``FormEncodedBody``
- ``MultipartBody``
- ``MultipartBodyPart``

### Reference: parsing responses

- ``ResponseParser``
- ``HTTPResponseParser``
- ``DataParser``
- ``DefaultParser``
- ``JSONParser``
- ``StringParser``
- ``StringConvertibleParser``
- ``IntParser``
- ``DoubleParser``
- ``FloatParser``
- ``BoolParser``
- ``DataResponseParser``
- ``NoContentParser``
- ``DictionaryParser``

### Reference: validating responses

- ``ResponseValidator``
- ``StatusCodeValidator``

### Reference: errors

- ``EndpointsError``
- ``StatusCodeError``
- ``EndpointsParsingError``

### Reference: middleware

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
- ``AuthorizedRequest``
- ``LoggingMiddleware``

### Reference: other types

- ``CodableString``
- ``BasicAuthorization``
- ``URLSessionDelegateHandler``
- ``URLSessionTaskResult``
