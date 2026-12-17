// swiftformat:disable docComments

import Endpoints
import Foundation

struct RandomImage: Decodable, Sendable {
    struct Payload: Decodable, Sendable {
        let imageUrl: URL
    }

    let data: Payload
}

struct GetRandomImage: Call {
    typealias Parser = JSONParser<RandomImage>

    var tag: String

    var request: URLRequestEncodable {
        Request(.get, "gifs/random", query: ["tag": tag])
    }
}

let client = Client(baseURL: URL(string: "https://api.giphy.com/v1/")!)
let result = try await client.send(GetRandomImage(tag: "cat"))

print(result.value.data.imageUrl)
