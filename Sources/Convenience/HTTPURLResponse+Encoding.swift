// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

public extension HTTPURLResponse {
    /// Returns the `textEncodingName`s corresponding `String.Encoding`
    /// or `utf8`, if this is not possible.
    var stringEncoding: String.Encoding {
        guard let textEncodingName else {
            return .utf8
        }

        let cfStringEncoding = CFStringConvertIANACharSetNameToEncoding(textEncodingName as CFString)
        guard cfStringEncoding != kCFStringEncodingInvalidId else {
            return .utf8
        }

        return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(cfStringEncoding))
    }
}
