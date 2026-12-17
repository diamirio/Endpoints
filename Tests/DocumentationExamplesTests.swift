// Copyright © 2023 DIAMIR. All Rights Reserved.

import Endpoints
import EndpointsTesting
import Foundation
import Testing

/// Checks the behavior that the documentation describes. The snippets in `Snippets/` are only
/// compiled, so these tests run the same cases.
struct DocumentationExamplesTests {
    // MARK: Error handling article

    private struct APIErrorBody: Decodable {
        struct Meta: Decodable {
            let errorCode: String
        }

        let meta: Meta
    }

    @Test func errorCodeOfAFailedResponseIsReadFromTheError() async throws {
        let body = #"{"meta":{"error_code":"RATE_LIMITED"}}"#
        let mock = MockMiddleware([.request(.get, "me", respond: [.json(body, status: 400)])])
        let client = try Client(baseURL: #require(URL(string: "https://api.example.com/v1/")), middleware: [mock])

        let error = try #require(await #expect(throws: EndpointsError.self) {
            try await client.send(AnyCall<StringParser>(Request(.get, "me")))
        })

        guard case .status = error.reason else {
            Issue.record("Expected .status, got \(error.reason)")
            return
        }
        #expect(error.statusCode == 400)
        #expect(error.data == Data(body.utf8))
        #expect(try error.decodeBody(APIErrorBody.self).meta.errorCode == "RATE_LIMITED")
    }

    // MARK: Base URL article

    private func sentURL(baseURL: String, path: String) async throws -> String {
        let mock = MockMiddleware([.request(.get, "users", respond: [.status(200)])])
        let client = try Client(baseURL: #require(URL(string: baseURL)), middleware: [mock])

        try await client.send(AnyCall<DataResponseParser>(Request(.get, path)))

        return try #require(await mock.requests.first?.url?.absoluteString)
    }

    @Test func baseURLWithoutTrailingSlashLosesItsLastComponent() async throws {
        #expect(try await sentURL(baseURL: "https://base.test/api/v1", path: "users") == "https://base.test/api/users")
    }

    @Test func baseURLWithTrailingSlashKeepsEveryComponent() async throws {
        #expect(try await sentURL(baseURL: "https://base.test/api/v1/", path: "users") ==
            "https://base.test/api/v1/users")
    }

    @Test func pathWithLeadingSlashReplacesThePathOfTheBaseURL() async throws {
        #expect(try await sentURL(baseURL: "https://base.test/api/v1/", path: "/users") == "https://base.test/users")
    }
}
