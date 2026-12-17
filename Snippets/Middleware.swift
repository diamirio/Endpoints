// swiftformat:disable docComments

import Endpoints
import Foundation

// snippet.timing
struct Timing: Middleware {
    func handle(_ request: URLRequest, context _: RequestContext, next: Next) async throws -> (Data, HTTPURLResponse) {
        let start = Date()
        defer { print(request.url?.path ?? "", Date().timeIntervalSince(start)) }
        return try await next(request)
    }
}

let client = Client(
    baseURL: URL(string: "https://api.example.com/v1/")!,
    middleware: [DefaultHeadersMiddleware(["Accept": "application/json"]), Timing()]
)
// snippet.end

// snippet.inline
let tagged = InlineMiddleware { request, _, next in
    var request = request
    request.setValue("ios", forHTTPHeaderField: "X-Client")
    return try await next(request)
}

// snippet.end

// snippet.attributes
extension RequestAttribute {
    static let uncached = RequestAttribute("uncached")
}

struct GetFeed: Call {
    typealias Parser = StringParser

    var request: URLRequestEncodable { Request(.get, "feed") }
    var attributes: RequestAttributes { [.uncached] }
}

struct NoCache: Middleware {
    func handle(_ request: URLRequest, context: RequestContext, next: Next) async throws -> (Data, HTTPURLResponse) {
        var request = request
        if context.attributes.contains(.uncached) {
            request.cachePolicy = .reloadIgnoringLocalCacheData
        }
        return try await next(request)
    }
}

// snippet.end
