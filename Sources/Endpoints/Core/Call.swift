// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// A type representing a call to a Web API endpoint.
///
/// Encapsulates the request that is sent to the server and the type that is
/// expected in the response.
///
/// A `Client` sends a `Call` with `send(_:)` and parses the server's response
/// with the call's `parser`.
///
/// Implement this protocol once for each operation of your Web API.
///
/// Adopts `ResponseValidator`, so you can override `validate` if
/// you want to validate the response for a specific `Call` type.
/// `Client` runs this method before the client's validators and before using
/// the call's `parser` to parse the response.
///
/// - seealso: `Client`, `Response`, `HTTPResponseParser`, `ResponseParser`, `DefaultParser`, `Request`
public protocol Call: ResponseValidator, Sendable {
    associatedtype Parser: HTTPResponseParser

    var request: URLRequestEncodable { get }

    /// The parser that turns the response into `Parser.OutputType`.
    ///
    /// If `Parser` conforms to `DefaultParser`, the default creates it with
    /// `Parser()`. Implement this property to use a configured parser, for
    /// example `JSONParser(decoder:)`.
    var parser: Parser { get }

    /// Markers that middleware can read from `RequestContext.attributes`.
    /// The default is empty.
    var attributes: RequestAttributes { get }
}

public extension Call where Parser: DefaultParser {
    /// Creates the parser with `Parser()`.
    var parser: Parser {
        Parser()
    }
}

public extension Call {
    /// No attributes.
    var attributes: RequestAttributes {
        []
    }

    /// No-Op. Override to perform call-specific validation
    func validate(
        response _: HTTPURLResponse,
        data _: Data
    ) async throws { /* no validation by default */ }
}
