// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

public extension HTTPURLResponse {
    /// Returns the response charset's encoding, or UTF-8 if it is missing or unknown.
    var stringEncoding: String.Encoding {
        let charset = textEncodingName.map { CFStringConvertIANACharSetNameToEncoding($0 as CFString) }
        guard let charset, charset != kCFStringEncodingInvalidId else {
            return .utf8
        }

        return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(charset))
    }
}
