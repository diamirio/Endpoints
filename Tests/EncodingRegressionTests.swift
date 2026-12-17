// Copyright © 2023 DIAMIR. All Rights Reserved.

import Endpoints
import Foundation
import Testing

struct EncodingRegressionTests {
    @Test(arguments: [
        ("c++ 1+1", "c%2B%2B%201%2B1"),
        ("a+b&c=d%2B", "a%2Bb%26c%3Dd%252B")
    ])
    func queryValueEncoding(value: String, encoded: String) async throws {
        let request = Request(.get, "search", query: ["q": value])
        let base = try #require(URL(string: "https://example.test/api/index"))
        let client = DefaultClient(url: base)
        let resolved = try await client.encode(call: AnyCall<DataResponseParser>(request))

        #expect(request.url.relativeString == "search?q=\(encoded)")
        #expect(resolved.url?.absoluteString == "https://example.test/api/search?q=\(encoded)")
    }

    @Test(arguments: [
        ("field\";\r\nname", "file\"\r\n.txt", "field%22;%0D%0Aname", "file%22%0D%0A.txt"),
        ("café", "résumé.txt", "café", "résumé.txt")
    ])
    func multipartDisposition(name: String, filename: String, encodedName: String, encodedFilename: String) {
        let part = MultipartBody.Part(name: name, data: Data("body".utf8), filename: filename)
        let body = MultipartBody(parts: [part], boundary: "B")

        #expect(String(decoding: body.requestData, as: UTF8.self) ==
            "--B\r\nContent-Disposition: form-data; name=\"\(encodedName)\"; filename=\"\(encodedFilename)\"\r\n\r\nbody\r\n--B--")
    }

    @Test(arguments: [
        ("foo-bar", String.Encoding.utf8, Data("café".utf8)),
        ("iso-8859-1", String.Encoding.isoLatin1, Data([0x63, 0x61, 0x66, 0xE9])),
        ("utf-16", String.Encoding.utf16, Data([0xFE, 0xFF, 0, 0x63, 0, 0x61, 0, 0x66, 0, 0xE9]))
    ])
    func responseCharset(charset: String, encoding: String.Encoding, data: Data) throws {
        let url = try #require(URL(string: "https://example.test"))
        let response = try #require(HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: nil,
            headerFields: ["Content-Type": "text/plain; charset=\(charset)"]
        ))

        #expect(response.textEncodingName == charset)
        #expect(response.stringEncoding == encoding)
        #expect(try StringParser().parse(response: response, data: data) == "café")
    }
}
