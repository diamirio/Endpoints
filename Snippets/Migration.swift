// swiftformat:disable docComments

import Endpoints
import Foundation

// snippet.hide
struct User: Decodable, Sendable {
    let id: Int
}

struct GetUser: Call {
    typealias Parser = JSONParser<User>

    var request: URLRequestEncodable { Request(.get, "me") }
}

struct SessionTokens: TokenProvider {
    func currentToken() async throws -> String? { nil }
    func refreshToken(replacing _: String?) async throws -> String { "" }
}

// snippet.show

// snippet.client
// Before: Session(with: DefaultClient(url: url)) and a Client subclass that overrides encode.
let client = Client(
    baseURL: URL(string: "https://api.example.com/v1/")!,
    middleware: [
        DefaultHeadersMiddleware(["Accept": "application/json"]),
        AuthMiddleware(provider: SessionTokens())
    ]
)

// snippet.end

// snippet.send
// Before: let (value, response) = try await session.dataTask(for: call)
let result = try await client.send(GetUser())
print(result.value.id, result.response.statusCode)
// snippet.end

// snippet.catch
do {
    _ = try await client.send(GetUser())
} catch is CancellationError {
    // Before: URLError(.cancelled), wrapped in EndpointsError
} catch let error as EndpointsError {
    // Before: URLError, EndpointsError, a nested EndpointsError or EndpointsSessionError
    print(error.reason, error.statusCode ?? 0)
} catch {
    print(error)
}

// snippet.end
