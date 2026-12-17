// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// The app's side of token handling: where the token is stored and how a new one is fetched.
///
/// An actor is the usual implementation:
/// ````
/// actor SessionTokens: TokenProvider {
///     private var token: String?
///
///     func currentToken() async throws -> String? { token }
///
///     func refreshToken(replacing rejected: String?) async throws -> String {
///         let fresh = try await api.exchangeRefreshToken()
///         token = fresh
///         return fresh
///     }
/// }
/// ````
///
/// Errors that `refreshToken(replacing:)` throws reach the caller of `Client.send(_:)` as
/// `EndpointsError.Reason.middleware`, or as `.transport` for a `URLError`. Do not throw a
/// `StatusCodeError`, because the client reports that as `.status`, which looks like a server
/// response. Throw an error type of your own.
public protocol TokenProvider: Sendable {
    /// The token to attach now. Return `nil` when the user is signed out.
    func currentToken() async throws -> String?

    /// Fetches a new token and stores it, so that `currentToken()` returns it afterwards.
    ///
    /// It is called only while `currentToken()` returns the token that the server refused. Send
    /// the refresh request outside the client that uses `AuthMiddleware`, or mark its call
    /// `.noAuthentication`. Otherwise a rejected refresh waits for itself.
    ///
    /// - Parameter rejected: The token that the server refused.
    func refreshToken(replacing rejected: String?) async throws -> String
}
