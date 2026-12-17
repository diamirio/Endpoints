// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

public extension HTTPURLResponse {
    /// Returns UTF-8 if the response has no charset or the charset is unknown.
    var stringEncoding: String.Encoding {
        let charset = textEncodingName.map { CFStringConvertIANACharSetNameToEncoding($0 as CFString) }
        guard let charset, charset != kCFStringEncodingInvalidId else {
            return .utf8
        }

        return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(charset))
    }
}
