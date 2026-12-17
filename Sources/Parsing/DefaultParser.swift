// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// An `HTTPResponseParser` that can be created without arguments.
///
/// A `Call` whose `Parser` conforms to `DefaultParser` gets a default
/// `parser` that creates the parser with `init()`. All built-in parsers
/// conform.
public protocol DefaultParser: HTTPResponseParser {
    /// Creates a parser with its default configuration.
    init()
}

extension DataResponseParser: DefaultParser {}
extension DictionaryParser: DefaultParser {}
extension JSONParser: DefaultParser {}
extension NoContentParser: DefaultParser {}
extension StringConvertibleParser: DefaultParser {}
extension StringParser: DefaultParser {}
