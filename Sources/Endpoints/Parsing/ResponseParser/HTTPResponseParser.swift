// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// A parser that turns an HTTP response and its body into `OutputType`.
///
/// This is the parser type a `Call` uses. Conform to it directly if the
/// parser needs the status code or headers. Conform to `ResponseParser`
/// instead if the body is enough.
public protocol HTTPResponseParser: Sendable {
    /// The type that can be produced by `self`.
    associatedtype OutputType: Sendable

    /// Converts a response and its body to `OutputType`.
    func parse(response: HTTPURLResponse, data: Data) throws -> OutputType
}
