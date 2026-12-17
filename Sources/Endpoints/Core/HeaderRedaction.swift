// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// Replaces the values of sensitive headers in debug output. Header names are matched without regard to case.
struct HeaderRedaction: Sendable {
    static let placeholder = "<redacted>"

    static let defaultNames: Set<String> = ["Authorization", "Proxy-Authorization", "Cookie", "Set-Cookie"]

    private let names: Set<String>

    init(_ names: Set<String>) {
        self.names = Set(names.map { $0.lowercased() })
    }

    /// The value to print for a header.
    func value(_ value: String, for name: String) -> String {
        names.contains(name.lowercased()) ? Self.placeholder : value
    }

    /// The value to print for a header of an `HTTPURLResponse`, whose keys and values are untyped.
    func value(_ value: Any, for name: AnyHashable) -> String {
        self.value(String(describing: value), for: String(describing: name))
    }
}
