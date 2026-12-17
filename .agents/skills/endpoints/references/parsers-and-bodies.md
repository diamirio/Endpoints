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

For one decoder across an API, refine `Call` once (`protocol APICall: Call where Parser == JSONParser<Output>`) and implement `parser` in an extension. Do not write a custom `Client` for this.

`Client.parse` uses `call.parser`. The default `parser` is `Parser()` and exists only when `Parser` conforms to `DefaultParser`. A parser with required state (an element name, a date format) conforms to `ResponseParser` without an `init()`, and the Call returns a configured instance from `parser`.

For ISO dates with fractional seconds, use `.custom` with `ISO8601DateFormatter` options; `.iso8601` does not parse them.

## Parser that needs response headers (file download)

Implement only `parse(response:data:)`. Declare `OutputType`, because Swift cannot infer it from this method. The default `parse(data:encoding:)` throws `EndpointsParsingError.invalidData`.

```swift
struct FileParser: DefaultParser {
    typealias OutputType = DownloadedFile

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
- Per-request headers go in `header:`. Common headers belong in `Client.encode`.
