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
/// You can implement this protocol to create a type-safe interface to your
/// Web API:
/// ````
/// struct Login: Call {
///     typealias Parser = DictionaryParser<String, Any> //you can use any ResponseParser
///
///     var user: String
///     var pwd: String
///
///     var request: URLRequestEncodable {
///         return Request(.post, "login", body: JSONEncodedBody(["user": user, "pwd": pwd]))
///     }
/// }
///
/// let login = Login(user: "user", pwd: "pwd")
/// ````
///
/// Alternatively, you can dynamically create `Call`s using `AnyCall`:
/// ````
/// let loginData = ["user": user, "pwd": pwd]
/// let login = AnyCall<DictionaryParser<String, Any>>(Request(.post, "login", body: JSONEncodedBody(loginData)))
/// ````
///
/// To configure the parser, implement `parser`:
/// ````
/// struct GetImage: Call {
///     typealias Parser = JSONParser<Image>
///
///     var request: URLRequestEncodable {
///         Request(.get, "image")
///     }
///
///     var parser: Parser {
///         let decoder = JSONDecoder()
///         decoder.keyDecodingStrategy = .useDefaultKeys
///         return JSONParser(decoder: decoder)
///     }
/// }
/// ````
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
