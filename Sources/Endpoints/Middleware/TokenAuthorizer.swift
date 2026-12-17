// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// A request together with the token that was set on it.
public struct AuthorizedRequest: Sendable {
    /// The request with its `Authorization` header set. Without a token it is the request as given.
    public let request: URLRequest

    /// The token on the request, or `nil` when the user was signed out.
    public let token: String?

    public init(request: URLRequest, token: String?) {
        self.request = request
        self.token = token
    }
}

/// Attaches a token to requests and refreshes it once when the server rejects it.
///
/// `AuthMiddleware` wraps this type. Use it directly for a request that you build yourself, such
/// as a file download, and share one instance with the middleware so that both use the same
/// refresh:
/// ````
/// let first = try await authorizer.authorize(request)
/// var response = try await perform(first.request)   // your own code, for example a download
/// if first.token != nil,
///    authorizer.shouldRefresh(after: response),
///    let second = try await authorizer.refresh(after: first)
/// {
///     response = try await perform(second.request)
/// }
/// ````
///
/// Do not send the refresh request through a client that uses the same authorizer unless the call
/// has `.noAuthentication`. A refresh that is rejected would wait for itself. The same holds for a
/// request that `onAuthenticationFailure` awaits.
///
/// Refreshes are single flight. While one refresh runs, every request that needs one waits for it
/// and no second refresh starts. A request that was rejected with an older token than the current
/// one does not refresh, it retries with the current token.
public struct TokenAuthorizer: Sendable {
    /// Decides whether a response means that the token has to be refreshed.
    public typealias ShouldRefresh = @Sendable (HTTPURLResponse) -> Bool

    /// Runs once for a refresh that throws.
    public typealias FailureHandler = @Sendable (any Error) async -> Void

    /// The text before the token in the `Authorization` header.
    public let scheme: String

    private let provider: any TokenProvider
    private let shouldRefresh: ShouldRefresh
    private let refresher: Refresher

    /// - Parameters:
    ///   - provider: Where the token is stored and fetched.
    ///   - scheme: The text before the token in the `Authorization` header.
    ///   - shouldRefresh: Whether a response means that the token has to be refreshed. The default
    ///     is status 401. Status 403 does not refresh unless you add it.
    ///   - onAuthenticationFailure: Runs once for each refresh that throws, with the error that
    ///     `refreshToken(replacing:)` threw, however many requests wait for that refresh. Use it to
    ///     sign the user out.
    public init(
        provider: some TokenProvider,
        scheme: String = "Bearer",
        shouldRefresh: @escaping ShouldRefresh = { $0.statusCode == 401 },
        onAuthenticationFailure: @escaping FailureHandler = { _ in }
    ) {
        self.provider = provider
        self.scheme = scheme
        self.shouldRefresh = shouldRefresh
        self.refresher = Refresher(provider: provider, onFailure: onAuthenticationFailure)
    }

    /// Sets `Authorization: <scheme> <token>` from `currentToken()`, replacing a value that the
    /// request already has. Without a token the request is returned as given.
    public func authorize(_ request: URLRequest) async throws -> AuthorizedRequest {
        guard let token = try await provider.currentToken() else {
            return AuthorizedRequest(request: request, token: nil)
        }
        return authorized(request, with: token)
    }

    /// Whether the response means that the token has to be refreshed.
    public func shouldRefresh(after response: HTTPURLResponse) -> Bool {
        shouldRefresh(response)
    }

    /// Refreshes the token that the server rejected and returns the request with the new token.
    ///
    /// - When another request has already replaced the rejected token, this returns the request
    ///   with the current token and does not call `refreshToken(replacing:)`.
    /// - Concurrent calls share one refresh. Cancelling one caller does not cancel the refresh for
    ///   the others.
    /// - It returns `nil` and does not call `refreshToken(replacing:)` when the request had no
    ///   token or when `currentToken()` returns `nil` now, because the user is signed out. Do not
    ///   send the request again then.
    public func refresh(after rejected: AuthorizedRequest) async throws -> AuthorizedRequest? {
        guard let rejectedToken = rejected.token,
              let token = try await refresher.refresh(replacing: rejectedToken)
        else {
            return nil
        }
        return authorized(rejected.request, with: token)
    }

    /// Sends the request with a token and sends it once more with a new token when the response
    /// satisfies `shouldRefresh`.
    ///
    /// A request without a token is sent as given and never refreshes. When the user has signed out
    /// by the time the response arrives, the first response is returned. The response to the second
    /// send is returned as it is.
    public func send(_ request: URLRequest, using next: Next) async throws -> (Data, HTTPURLResponse) {
        let first = try await authorize(request)
        let result = try await next(first.request)
        guard first.token != nil, shouldRefresh(result.1),
              let second = try await refresh(after: first) else { return result }
        try Task.checkCancellation()
        return try await next(second.request)
    }

    private func authorized(_ request: URLRequest, with token: String) -> AuthorizedRequest {
        var request = request
        request.setValue("\(scheme) \(token)", forHTTPHeaderField: "Authorization")
        return AuthorizedRequest(request: request, token: token)
    }
}

/// Holds the refresh that is running. The state is only touched on the actor.
private actor Refresher {
    private let provider: any TokenProvider
    private let onFailure: TokenAuthorizer.FailureHandler
    private var running: (id: Int, task: Task<String?, any Error>)?
    private var nextID = 0

    init(provider: any TokenProvider, onFailure: @escaping TokenAuthorizer.FailureHandler) {
        self.provider = provider
        self.onFailure = onFailure
    }

    /// Returns the token to retry with, or `nil` when the user is signed out.
    func refresh(replacing rejected: String) async throws -> String? {
        // The task is stored before any suspension point, so a second caller that enters while this
        // one waits finds it and does not start another refresh.
        let task = running?.task ?? start(replacing: rejected)
        // The task is unstructured. Cancelling this caller does not cancel it.
        return try await task.value
    }

    private func start(replacing rejected: String) -> Task<String?, any Error> {
        nextID += 1
        let id = nextID
        let task = Task { [provider, onFailure] in
            let result: Result<String?, any Error>
            do {
                result = try await .success(Self.token(replacing: rejected, using: provider))
            } catch {
                result = .failure(error)
            }
            if case let .failure(error) = result, !(error is CancellationError) {
                await onFailure(error)
            }
            self.finish(id)
            return try result.get()
        }
        running = (id, task)
        return task
    }

    private func finish(_ id: Int) {
        if running?.id == id {
            running = nil
        }
    }

    /// Another request may have refreshed already. Then the stored token differs from the rejected one.
    /// No stored token means that the user is signed out, so nothing is refreshed.
    private static func token(replacing rejected: String, using provider: any TokenProvider) async throws -> String? {
        guard let stored = try await provider.currentToken() else {
            return nil
        }
        if stored != rejected {
            return stored
        }
        return try await provider.refreshToken(replacing: rejected)
    }
}
