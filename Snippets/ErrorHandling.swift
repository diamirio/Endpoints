// swiftformat:disable docComments

import Endpoints
import Foundation

// snippet.hide
struct GetMe: Call {
    typealias Parser = StringParser

    var request: URLRequestEncodable { Request(.get, "me") }
}

// snippet.show

// snippet.errorBody
struct APIErrorBody: Decodable, Sendable {
    struct Meta: Decodable, Sendable {
        let errorCode: String
    }

    let meta: Meta
}

// snippet.end

// snippet.errorCode
/// Returns the error code of a failed response, such as "RATE_LIMITED".
func errorCode(of call: GetMe, using client: Client) async -> String? {
    do {
        _ = try await client.send(call)
        return nil
    } catch is CancellationError {
        return nil
    } catch let error as EndpointsError {
        guard case .status = error.reason else {
            print("Request failed: \(error)")
            return nil
        }
        // The validator rejected the response before parsing, so the body is in the error.
        return try? error.decodeBody(APIErrorBody.self).meta.errorCode
    } catch {
        // Plain throws requires an exhaustive catch.
        print("Unexpected error: \(error)")
        return nil
    }
}

// snippet.end

// snippet.reasons
func describe(_ error: EndpointsError) -> String {
    switch error.reason {
    case let .encoding(underlying): "The request could not be built: \(underlying)"
    case let .transport(urlError): "The network failed: \(urlError.code)"
    case .invalidResponse: "The response was not HTTP"
    case let .status(status): "The server answered \(status)"
    case let .validation(underlying): "A validator rejected the response: \(underlying)"
    case let .parsing(underlying): "The body could not be parsed: \(underlying)"
    case let .middleware(underlying): "A middleware failed: \(underlying)"
    }
}

// snippet.end
