// swiftformat:disable docComments

import Endpoints
import EndpointsTesting
import Foundation

// snippet.hide
struct User: Codable, Sendable {
    let id: Int
    let name: String
}

struct GetUser: Call {
    typealias Parser = JSONParser<User>

    var id: Int

    var request: URLRequestEncodable { Request(.get, "users/\(id)") }
}

struct DeleteUser: Call {
    typealias Parser = NoContentParser

    var id: Int

    var request: URLRequestEncodable { Request(.delete, "users/\(id)") }
}

// snippet.show

// snippet.mock
let mock = MockMiddleware([
    .call(GetUser.self, where: { $0.id == 42 }, respond: [.json(User(id: 42, name: "Ada"))]),
    .request(.get, "me", respond: [.status(401), .json(User(id: 1, name: "Me"))]), // 401 first, then 200
    .call(DeleteUser.self, respond: [.status(204)])
])

let client = Client(baseURL: URL(string: "https://api.example.com/v1/")!, middleware: [mock])
// snippet.end

// snippet.assert
let sent = await mock.requests
await mock.override(.call(GetUser.self, respond: [.failure(URLError(.notConnectedToInternet))]))
await mock.reset()
// snippet.end
