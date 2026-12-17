// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// A type validating the status code of `HTTPURLResponse`.
public final class StatusCodeValidator: ResponseValidator {
    public init() {}

    /// Checks if an HTTP status code is acceptable
    /// - returns: `true` if `code` is between 200 and 299.
    public func isAcceptableStatus(code: Int) -> Bool {
        (200 ..< 300).contains(code)
    }

    /// - Throws: A bare `StatusCodeError.unacceptable` with `reason` set to `nil`.
    ///   `Client` classifies this as `EndpointsError.Reason.status`.
    public func validate(
        response: HTTPURLResponse,
        data _: Data
    ) async throws {
        if !isAcceptableStatus(code: response.statusCode) {
            throw StatusCodeError.unacceptable(code: response.statusCode, reason: nil)
        }
    }
}
