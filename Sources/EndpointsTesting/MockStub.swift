// Copyright © 2023 DIAMIR. All Rights Reserved.

import Endpoints
import Foundation

/// A rule that tells `MockMiddleware` which requests it answers, and how.
///
/// A stub lists its responses. The middleware uses them in order, and the last one repeats.
/// A stub can also compute its response from the call.
public struct MockStub: Sendable {
    enum Responder: Sendable {
        case list([MockResponse])
        case compute(@Sendable (URLRequest, RequestContext) -> MockResponse)
    }

    let matches: @Sendable (URLRequest, RequestContext) -> Bool
    let responder: Responder

    /// Matches calls of type `C`, and optionally only those for which `predicate` is true.
    public static func call<C: Call>(
        _: C.Type,
        where predicate: (@Sendable (C) -> Bool)? = nil,
        respond responses: [MockResponse]
    ) -> MockStub {
        MockStub(matches: matcher(for: C.self, predicate), responder: .list(responses))
    }

    /// Matches calls of type `C`, and answers with a response that depends on the call.
    public static func call<C: Call>(
        _: C.Type,
        where predicate: (@Sendable (C) -> Bool)? = nil,
        respond: @escaping @Sendable (C) -> MockResponse
    ) -> MockStub {
        MockStub(
            matches: matcher(for: C.self, predicate),
            responder: .compute { _, context in
                // The matcher guarantees the cast.
                respond(context.call as! C)
            }
        )
    }

    /// Matches a method and a path. The request matches if its URL path ends with the given path,
    /// so `"me"` matches `https://api.example.com/v1/me` and does not match `/home`.
    public static func request(
        _ method: HTTPMethod,
        _ path: String,
        respond responses: [MockResponse]
    ) -> MockStub {
        MockStub(matches: matcher(method, path), responder: .list(responses))
    }

    /// Matches a method and a path, and answers with a response that depends on the request.
    public static func request(
        _ method: HTTPMethod,
        _ path: String,
        respond: @escaping @Sendable (URLRequest) -> MockResponse
    ) -> MockStub {
        MockStub(matches: matcher(method, path), responder: .compute { request, _ in respond(request) })
    }

    private static func matcher<C: Call>(
        for _: C.Type,
        _ predicate: (@Sendable (C) -> Bool)?
    ) -> @Sendable (URLRequest, RequestContext) -> Bool {
        { _, context in
            guard let call = context.call as? C else { return false }
            return predicate?(call) ?? true
        }
    }

    private static func matcher(
        _ method: HTTPMethod,
        _ path: String
    ) -> @Sendable (URLRequest, RequestContext) -> Bool {
        let wanted = segments(of: path)
        return { request, _ in
            guard (request.httpMethod ?? "GET") == method.rawValue, let url = request.url else { return false }
            return segments(of: url.path).suffix(wanted.count) == wanted[...]
        }
    }

    private static func segments(of path: String) -> [String] {
        path.split(separator: "/").map(String.init)
    }
}
