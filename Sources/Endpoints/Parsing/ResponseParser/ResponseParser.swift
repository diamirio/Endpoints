// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// An `HTTPResponseParser` that only needs the response body.
///
/// Implement `parse(data:encoding:)`. The default `parse(response:data:)`
/// calls it with `response.stringEncoding`.
public protocol ResponseParser: DataParser, HTTPResponseParser {}

public extension ResponseParser {
    /// Uses `DataParser.parse(data:encoding)` to parse the response using
    /// 'response.stringEncoding'.
    func parse(response: HTTPURLResponse, data: Data) throws -> OutputType {
        try parse(data: data, encoding: response.stringEncoding)
    }
}
