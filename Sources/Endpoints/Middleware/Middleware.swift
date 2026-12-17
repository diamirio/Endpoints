// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

/// Sends a request on to the rest of the chain and returns the raw result.
public typealias Next = @Sendable (URLRequest) async throws -> (Data, HTTPURLResponse)

/// A step around the network call of a `Client`.
///
/// A middleware sees the raw HTTP result. A 401 is an ordinary
/// `(Data, HTTPURLResponse)` inside the chain, and a transport failure is a raw `URLError`.
/// `Client` classifies errors once, after the chain.
///
/// A middleware can change the request before it calls `next`, answer without calling
/// `next`, and call `next` more than once. A middleware that resends must not resend
/// after a cancellation. `EndpointsError.isCancellation(_:)` recognizes one.
///
/// ````
/// struct Timing: Middleware {
///     func handle(_ request: URLRequest, context: RequestContext, next: Next) async throws -> (Data, HTTPURLResponse)
/// {
///         let start = Date()
///         defer { print(request.url?.path ?? "", Date().timeIntervalSince(start)) }
///         return try await next(request)
///     }
/// }
/// ````
///
/// Errors a middleware throws reach the caller of `Client.send(_:)` like this:
/// - `CancellationError` is thrown unchanged.
/// - `URLError` becomes `EndpointsError.Reason.transport`.
/// - An `EndpointsError` is kept.
/// - A `StatusCodeError` becomes `EndpointsError.Reason.status`, so a middleware that throws one
///   looks like a server error to the caller. Throw your own error type for other failures.
/// - Any other error becomes `EndpointsError.Reason.middleware`.
///
/// An error thrown after `next` returned carries that response and its body.
public protocol Middleware: Sendable {
    func handle(
        _ request: URLRequest,
        context: RequestContext,
        next: Next
    ) async throws -> (Data, HTTPURLResponse)
}
