// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

extension RequestAttribute {
    /// Marks a call that goes out without a token and never refreshes one, for example a call to a
    /// public endpoint. Return it from `Call.attributes`: `[.noAuthentication]`.
    public static let noAuthentication = RequestAttribute("noAuthentication")
}

/// Adds a token to each request and refreshes it once when the server rejects it.
///
/// ````
/// let client = Client(
///     baseURL: baseURL,
///     middleware: [AuthMiddleware(provider: tokens, onAuthenticationFailure: { _ in await signOut() })]
/// )
/// ````
///
/// - A call with `.noAuthentication` in its `attributes` goes out untouched.
/// - The middleware sets `Authorization: <scheme> <token>` from `currentToken()`. Without a token
///   the request goes out without the header and is never refreshed.
/// - When the response satisfies `shouldRefresh`, the middleware refreshes the token and sends the
///   request once more. A second rejection is returned as a response, so the client's validators
///   report it as `.status`. There is no further retry.
/// - Refreshes are single flight. Requests that fail at the same time wait for one refresh.
/// - A request that is rejected after the user signed out, so `currentToken()` returns `nil`, is
///   returned as a response and does not refresh.
///
/// The refresh request and any request that `onAuthenticationFailure` awaits must not go through
/// this middleware without `.noAuthentication`. A rejected refresh would wait for itself.
///
/// Put it before other middleware that should see the retry, and before `MockMiddleware` in tests.
/// For requests outside the chain, share the `TokenAuthorizer` with `init(authorizer:)`.
public struct AuthMiddleware: Middleware {
    /// The type that holds the token logic. Use it for requests that you build yourself.
    public let authorizer: TokenAuthorizer

    /// Creates the middleware around an authorizer that other code can share.
    public init(authorizer: TokenAuthorizer) {
        self.authorizer = authorizer
    }

    /// Creates the middleware and its own authorizer. See `TokenAuthorizer.init` for the parameters.
    public init(
        provider: some TokenProvider,
        scheme: String = "Bearer",
        shouldRefresh: @escaping TokenAuthorizer.ShouldRefresh = { $0.statusCode == 401 },
        onAuthenticationFailure: @escaping TokenAuthorizer.FailureHandler = { _ in }
    ) {
        self.init(
            authorizer: TokenAuthorizer(
                provider: provider,
                scheme: scheme,
                shouldRefresh: shouldRefresh,
                onAuthenticationFailure: onAuthenticationFailure
            )
        )
    }

    public func handle(
        _ request: URLRequest,
        context: RequestContext,
        next: Next
    ) async throws -> (Data, HTTPURLResponse) {
        if context.attributes.contains(.noAuthentication) {
            return try await next(request)
        }
        return try await authorizer.send(request, using: next)
    }
}
