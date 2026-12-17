// swiftformat:disable docComments

import Endpoints
import Foundation

// snippet.hide
struct MaintenanceError: Error {}
struct MissingHeader: Error {}
struct Settings: Decodable, Sendable {}

// snippet.show

// snippet.callValidation
struct GetSettings: Call {
    typealias Parser = JSONParser<Settings>

    var request: URLRequestEncodable { Request(.get, "settings") }

    // Runs before the validators of the client and before the parser.
    func validate(response: HTTPURLResponse, data _: Data) async throws {
        guard response.value(forHTTPHeaderField: "X-Custom-Header") != nil else {
            throw MissingHeader()
        }
    }
}

// snippet.end

// snippet.clientValidation
struct MaintenanceValidator: ResponseValidator {
    func validate(response: HTTPURLResponse, data _: Data) async throws {
        if response.statusCode == 503 {
            throw MaintenanceError()
        }
    }
}

let client = Client(
    baseURL: URL(string: "https://api.example.com/v1/")!,
    validators: [MaintenanceValidator(), StatusCodeValidator()]
)
// snippet.end
