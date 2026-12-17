// Copyright © 2023 DIAMIR. All Rights Reserved.

import Endpoints
import Foundation
import Testing

struct ClientOwnershipTests {
    @Test
    func invalidatesOnlyOwnedTransport() async throws {
        let baseURL = try #require(URL(string: "https://example.test"))
        let callerDelegate = NSObjectSessionDelegate()
        let supplied = URLSession(configuration: .ephemeral, delegate: callerDelegate, delegateQueue: nil)
        defer { supplied.invalidateAndCancel() }

        let owned = try await releasedTransport { Client(baseURL: baseURL) }
        let injected = try await releasedTransport { Client(baseURL: baseURL, urlSession: supplied) }
        #expect(injected === supplied)

        // Foundation clears the delegate asynchronously when invalidation finishes.
        for _ in 0 ..< 100 where owned.delegate != nil {
            try await Task.sleep(nanoseconds: 10_000_000)
        }

        #expect(owned.delegate == nil)
        #expect(supplied.delegate === callerDelegate)
    }

    private func releasedTransport(_ makeClient: () -> Client) async throws -> URLSession {
        var client: Client? = makeClient()
        let isReleased = { [weak client] in client == nil }
        let urlSession = await client?.urlSession
        let transport = try #require(urlSession)
        _ = try #require(transport.delegate)
        client = nil
        try #require(isReleased())
        return transport
    }
}

private final class NSObjectSessionDelegate: NSObject, URLSessionDelegate {}
