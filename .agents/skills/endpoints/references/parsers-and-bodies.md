# Parsers and bodies

## Configured JSON parser

`JSONParser()` is `.iso8601` + `.convertFromSnakeCase`. For anything else, return a configured parser from the Call's `parser`:

```swift
struct GetEvents: Call {
    typealias Parser = JSONParser<[Event]>

    var request: URLRequestEncodable {
        Request(.get, "events")
    }

    var parser: Parser {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        decoder.keyDecodingStrategy = .useDefaultKeys
        return JSONParser(decoder: decoder)
    }
}
```

For one decoder across an API, refine `Call` once (`protocol APICall: Call where Parser == JSONParser<Output>`) and implement `parser` in an extension. Do not repeat the decoder in every Call.

`Client.send(_:)` parses with `call.parser`. The default `parser` is `Parser()` and exists only when `Parser` conforms to `DefaultParser`. A parser with required state (an element name, a date format) conforms without an `init()`, and the Call returns a configured instance from `parser`.

For ISO dates with fractional seconds, use `.custom` with `ISO8601DateFormatter` options; `.iso8601` does not parse them.

## Parser that needs response headers (file download)

Conform to `HTTPResponseParser` and implement only `parse(response:data:)`. `ResponseParser` is for parsers that only need the body.

```swift
struct FileParser: HTTPResponseParser, DefaultParser {
    func parse(response: HTTPURLResponse, data: Data) throws -> DownloadedFile {
        DownloadedFile(name: response.suggestedFilename ?? "file", mimeType: response.mimeType, data: data)
    }
}
```

`DownloadedFile` must be `Sendable`.

## Bodies

| Body | Use | Content-Type |
|---|---|---|
| `JSONEncodedBody(encodable:)` | `Encodable` model | `application/json` |
| `JSONEncodedBody(jsonObject:)` | dictionary / array | `application/json` |
| `FormEncodedBody(parameters:)` | login-style forms | `application/x-www-form-urlencoded` |
| `MultipartBody(parts:)` | uploads | `multipart/form-data; boundary=…` |
| `Data`, `String` | raw payload | none — set the header yourself |

- Both `JSONEncodedBody` inits `throw`; the `Call.request` getter is non-throwing, so encode in the Call's initializer or build the body with a custom `Body` type.
- `Encodable.toJSON()` uses a plain `JSONEncoder()`; override `static var jsonEncoder` on a type if it needs other strategies.
- A custom `Body` implements `requestData` and optionally `header`:

```swift
struct ExportBody: Body {
    let format: String

    var header: Parameters? { ["Content-Type": "application/json"] }
    var requestData: Data { (try? JSONEncoder().encode(["format": format])) ?? Data() }
}
```

## Query and headers

- `Request(.get, "path", query: ["a": "b"])` percent-encodes query items via `URLComponents`. Dictionary order is not stable; do not rely on parameter order.
- Per-request headers go in `header:`. Client-wide headers need middleware, which arrives with the next change of 5.0.0.
