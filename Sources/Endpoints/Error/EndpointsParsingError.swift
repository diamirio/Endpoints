// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// Describes an error that occurs during parsing `Data`.
public enum EndpointsParsingError: LocalizedError {
    /// `Data` is missing.
    ///
    /// Thrown by `EndpointsError.decodeBody` and `parseBody(with:)` when the failed body is absent or empty.
    case missingData

    /// `Data` is in an invalid format.
    ///
    /// Thrown by `DataParser` implementations.
    case invalidData(description: String)

    public var errorDescription: String? {
        switch self {
        case .missingData:
            "no data"
        case let .invalidData(desc):
            desc
        }
    }
}
