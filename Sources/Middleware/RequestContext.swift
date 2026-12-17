// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// What a middleware knows about the call that it handles.
public struct RequestContext: Sendable {
    /// The call that `Client.send(_:)` sends. Cast it to the concrete type to read its properties.
    public let call: any Call

    /// The attributes of the call.
    public let attributes: RequestAttributes

    public init(call: any Call) {
        self.init(call: call, attributes: call.attributes)
    }

    public init(call: any Call, attributes: RequestAttributes) {
        self.call = call
        self.attributes = attributes
    }
}

/// A marker that a call carries for middleware to read, for example "send this call without a token".
///
/// Declare markers as static members:
/// ````
/// extension RequestAttribute {
///     static let skipsToken = RequestAttribute("skipsToken")
/// }
/// ````
public struct RequestAttribute: Hashable, Sendable {
    public let name: String

    public init(_ name: String) {
        self.name = name
    }
}

/// The markers of a call. Write them as an array literal: `[.skipsToken]`.
public struct RequestAttributes: Sendable, Equatable, ExpressibleByArrayLiteral {
    private let attributes: Set<RequestAttribute>

    public init(arrayLiteral elements: RequestAttribute...) {
        self.attributes = Set(elements)
    }

    public init(_ attributes: some Sequence<RequestAttribute>) {
        self.attributes = Set(attributes)
    }

    public var isEmpty: Bool {
        attributes.isEmpty
    }

    public func contains(_ attribute: RequestAttribute) -> Bool {
        attributes.contains(attribute)
    }
}
