// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// A parser that turns an HTTP response and its body into `OutputType`.
///
/// Implement one of the two parse methods:
/// - `parse(data:encoding:)` if the body is enough. The default
///   `parse(response:data:)` calls it with `response.stringEncoding`.
/// - `parse(response:data:)` if the parser needs the status code or headers.
///   Declare `OutputType` with a `typealias`, because Swift cannot infer it
///   from this method. The default `parse(data:encoding:)` then throws
///   `EndpointsParsingError.invalidData`, because the parser cannot work
///   without the response.
public protocol ResponseParser: DataParser {
    func parse(response: HTTPURLResponse, data: Data) throws -> OutputType
}

public extension ResponseParser {
    /// Uses `DataParser.parse(data:encoding)` to parse the response using
    /// 'response.stringEncoding'.
    func parse(response: HTTPURLResponse, data: Data) throws -> OutputType {
        try parse(data: data, encoding: response.stringEncoding)
    }

    /// Throws `EndpointsParsingError.invalidData`. A parser that implements
    /// `parse(response:data:)` needs the response and cannot parse data alone.
    func parse(data _: Data, encoding _: String.Encoding) throws -> OutputType {
        throw EndpointsParsingError.invalidData(
            description: "\(Self.self) needs the HTTP response to parse data."
        )
    }
}
