// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// The `Authorization: Basic` header for a user and a password.
///
/// `header` is a `Parameters` dictionary that you can pass as the header of a `Request`.
public struct BasicAuthorization: Sendable {
    public let user: String
    public let password: String

    public init(user: String, password: String) {
        self.user = user
        self.password = password
    }

    public var key: String {
        "Authorization"
    }

    public var value: String {
        var value = "\(user):\(password)"
        let data = value.data(using: .utf8)!

        value = data.base64EncodedString(options: .endLineWithLineFeed)

        return "Basic \(value)"
    }

    public var header: Parameters {
        [key: value]
    }
}
