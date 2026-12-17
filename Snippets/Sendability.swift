// swiftformat:disable docComments

import Endpoints
import Foundation

// This file is not embedded in an article. It fails to build when one of these public types loses
// its Sendable conformance, so a Swift 6 app can no longer keep it in a Sendable value.

struct Probe: Call {
    typealias Parser = JSONParser<[String]>

    var request: URLRequestEncodable { Request(.get, "probe") }
}

struct ProbeValidator: ResponseValidator {
    func validate(response _: HTTPURLResponse, data _: Data) async throws {}
}

struct ProbeMiddleware: Middleware {
    func handle(_ request: URLRequest, context _: RequestContext, next: Next) async throws -> (Data, HTTPURLResponse) {
        try await next(request)
    }
}

struct EverythingIsSendable: Sendable {
    let client: Client
    let call: Probe
    let anyCall: AnyCall<StringParser>
    let parser: JSONParser<[String]>
    let validator: ProbeValidator
    let middleware: ProbeMiddleware
    let error: EndpointsError
    let attributes: RequestAttributes
    let authorizer: TokenAuthorizer
    let response: Response<String>
}
