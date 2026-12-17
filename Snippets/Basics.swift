// swiftformat:disable docComments

import Endpoints
import Foundation

// snippet.model
struct RandomImage: Decodable, Sendable {
    struct Payload: Decodable, Sendable {
        // The decoder converts "image_url" to "imageUrl", so no CodingKeys are needed.
        let imageUrl: URL
    }

    let data: Payload
}

// snippet.end

// snippet.call
struct GetRandomImage: Call {
    typealias Parser = JSONParser<RandomImage>

    var tag: String

    var request: URLRequestEncodable {
        Request(.get, "gifs/random", query: ["tag": tag])
    }
}

// snippet.end

// snippet.client
let client = Client(baseURL: URL(string: "https://api.giphy.com/v1/")!)

// snippet.end

// snippet.send
let result = try await client.send(GetRandomImage(tag: "cat"))

print(result.value.data.imageUrl, result.statusCode, result.header("ETag") ?? "no ETag")
// snippet.end

// snippet.anycall
let call = AnyCall<StringParser>(Request(.get, "gifs/random", query: ["tag": "cat"]))
// snippet.end

// snippet.configured
let configured = Client(
    baseURL: URL(string: "https://api.giphy.com/v1/")!,
    middleware: [DefaultHeadersMiddleware(["Accept": "application/json"])],
    validators: [StatusCodeValidator()]
)
// snippet.end
