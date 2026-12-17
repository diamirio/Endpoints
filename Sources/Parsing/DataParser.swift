// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// A type that can convert a `Data` object into a specified `OutputType`.
///
/// A `DataParser` is a value, so it can hold configuration such as a decoder
/// or an element name. Conform to `DefaultParser` as well if the parser can be
/// created without arguments.
public protocol DataParser: Sendable {
    /// The type that can be produced by `self`.
    associatedtype OutputType: Sendable

    /// Converts a `Data` object with a specified encoding to `OutputType`.
    ///
    /// - throws: `ParsingError` if `data` is not in the expected format.
    func parse(data: Data, encoding: String.Encoding) throws -> OutputType
}
