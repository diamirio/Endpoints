// swiftformat:disable docComments

import Endpoints
import Foundation

// snippet.hide
struct NewUser: Encodable, Sendable {
    let name: String
}

struct User: Decodable, Sendable {
    let id: Int
}

// snippet.show

// snippet.jsonBody
struct CreateUser: Call {
    typealias Parser = JSONParser<User>

    private let body: JSONEncodedBody

    // `JSONEncodedBody` throws if the value cannot be encoded, so the call encodes it in `init`.
    init(user: NewUser) throws {
        self.body = try JSONEncodedBody(encodable: user)
    }

    var request: URLRequestEncodable {
        Request(.post, "users", body: body)
    }
}

// snippet.end

// snippet.formBody
let login = Request(.post, "login", body: FormEncodedBody(parameters: ["username": "john", "password": "secret"]))
// snippet.end

// snippet.multipart
let upload = Request(.post, "upload", body: MultipartBody(parts: [
    MultipartBody.Part(name: "avatar", data: Data(), filename: "profile.jpg", mimeType: "image/jpeg"),
    MultipartBody.Part(name: "name", data: Data("John Doe".utf8))
]))
// snippet.end
