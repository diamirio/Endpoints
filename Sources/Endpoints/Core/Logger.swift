// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation
import OSLog

extension Logger {
    static var `default`: Logger {
        Logger(subsystem: "io.diamir.Endpoints", category: "EndpointsSession")
    }
}
