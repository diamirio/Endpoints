// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// A `ResponseParser` that decodes a JSON response body into `T`.
///
/// `JSONParser()` uses a `JSONDecoder` with these settings:
/// - `dateDecodingStrategy = .iso8601`
/// - `keyDecodingStrategy = .convertFromSnakeCase`
///
/// Use `JSONParser(decoder:)` to decode with other settings.
public struct JSONParser<T: Decodable>: ResponseParser {
    public typealias OutputType = T

    /// The decoder used by `parse(data:encoding:)`.
    public let jsonDecoder: JSONDecoder

    /// Creates a parser with `.iso8601` dates and `.convertFromSnakeCase` keys.
    public init() {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        self.init(decoder: decoder)
    }

    /// Creates a parser that decodes with `decoder`.
    ///
    /// The parser keeps a reference to `decoder` and does not copy it.
    /// Do not change the decoder's settings after passing it in.
    public init(decoder: JSONDecoder) {
        self.jsonDecoder = decoder
    }

    public func parse(data: Data, encoding _: String.Encoding) throws -> OutputType {
        try jsonDecoder.decode(OutputType.self, from: data)
    }
}
