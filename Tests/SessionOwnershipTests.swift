// Copyright © 2023 DIAMIR. All Rights Reserved.

import Endpoints
import Foundation
import Testing

struct SessionOwnershipTests {
    @Test
    func invalidatesOnlyOwnedTransport() async throws {
        let client = try DefaultClient(url: #require(URL(string: "https://example.test")))
        let callerDelegate = NSObjectSessionDelegate()
        let supplied = URLSession(configuration: .ephemeral, delegate: callerDelegate, delegateQueue: nil)
        defer { supplied.invalidateAndCancel() }

        let owned = try await releasedTransport { Session(with: client) }
        let injected = try await releasedTransport { Session(with: client, using: supplied) }
        #expect(injected === supplied)

        // Foundation clears the delegate asynchronously when invalidation finishes.
        for _ in 0 ..< 100 where owned.delegate != nil {
            try await Task.sleep(nanoseconds: 10_000_000)
        }

        #expect(owned.delegate == nil)
        #expect(supplied.delegate === callerDelegate)
    }

    private func releasedTransport(_ makeSession: () -> Session<DefaultClient>) async throws -> URLSession {
        var session: Session<DefaultClient>? = makeSession()
        let isReleased = { [weak session] in session == nil }
        let urlSession = await session?.urlSession
        let transport = try #require(urlSession)
        _ = try #require(transport.delegate)
        session = nil
        try #require(isReleased())
        return transport
    }
}

private final class NSObjectSessionDelegate: NSObject, URLSessionDelegate {}
