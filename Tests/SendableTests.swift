// Copyright © 2023 DIAMIR. All Rights Reserved.

import Endpoints
import Foundation
import Testing

struct SendableTests {
    private struct CallValues: Sendable {
        let id: CodableString<Int>
        let authorization: BasicAuthorization
        let result: URLSessionTaskResult
    }

    @Test
    func parsesCodableStringAsSendableOutput() throws {
        let data = Data(#""42""#.utf8)
        let id = try JSONParser<CodableString<Int>>().parse(data: data, encoding: .utf8)
        let values = CallValues(
            id: id,
            authorization: BasicAuthorization(user: "test", password: ""),
            result: URLSessionTaskResult(data: data)
        )

        #expect(values.id.value == 42)
    }
}
