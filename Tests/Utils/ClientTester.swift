// Copyright © 2023 DIAMIR. All Rights Reserved.

import Endpoints
import Foundation
import Testing

/// Helper struct for running API calls within tests.
struct ClientTester: Sendable {
    let client: Client

    init(baseURL: URL) {
        self.client = Client(baseURL: baseURL)
    }

    func performTest<C: Call>(
        call: C
    ) async throws -> Response<C.Parser.OutputType> {
        try await client.send(call)
    }
}
