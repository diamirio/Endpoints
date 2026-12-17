// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// A middleware written as a closure, for one-off behavior such as a delay in a SwiftUI preview.
public struct InlineMiddleware: Middleware {
    public typealias Handler = @Sendable (URLRequest, RequestContext, Next) async throws -> (Data, HTTPURLResponse)

    private let handler: Handler

    public init(_ handler: @escaping Handler) {
        self.handler = handler
    }

    public func handle(
        _ request: URLRequest,
        context: RequestContext,
        next: Next
    ) async throws -> (Data, HTTPURLResponse) {
        try await handler(request, context, next)
    }
}
