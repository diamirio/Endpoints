// swiftformat:disable docComments

import Endpoints
import Foundation

// snippet.hide
enum TokenAPI {
    static func exchangeRefreshToken() async throws -> String { "token" }
}

func signOut() async {}

// snippet.show

// snippet.provider
actor SessionTokens: TokenProvider {
    private var token: String?

    func currentToken() async throws -> String? { token }

    func refreshToken(replacing _: String?) async throws -> String {
        let fresh = try await TokenAPI.exchangeRefreshToken() // a request outside this client
        token = fresh
        return fresh
    }
}

// snippet.end

// snippet.client
let tokens = SessionTokens()

let client = Client(
    baseURL: URL(string: "https://api.example.com/v1/")!,
    middleware: [AuthMiddleware(provider: tokens, onAuthenticationFailure: { _ in await signOut() })]
)
// snippet.end

// snippet.public
struct GetPublicConfig: Call {
    typealias Parser = StringParser

    var request: URLRequestEncodable { Request(.get, "config") }

    // The middleware sends this request without a token and never refreshes.
    var attributes: RequestAttributes { [.noAuthentication] }
}

// snippet.end

// snippet.authorizer
let authorizer = TokenAuthorizer(provider: tokens)
let authenticated = AuthMiddleware(authorizer: authorizer)
// snippet.end
