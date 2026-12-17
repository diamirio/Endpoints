// Copyright © 2023 DIAMIR. All Rights Reserved.

import Endpoints
import Foundation
import Testing

struct ParserInstanceTests {
    private func parse<C: Call>(
        _ call: C,
        response: HTTPURLResponse = FakeHTTPURLResponse(),
        data: Data
    ) throws -> C.Parser.OutputType {
        try call.parser.parse(response: response, data: data)
    }

    @Test
    func `Call without parser uses the default JSONParser`() throws {
        let data = Data(#"["a", "b"]"#.utf8)

        let output = try parse(StringsCall(), data: data)

        #expect(output == ["a", "b"])
    }

    @Test
    func `Call with JSONParser(decoder:) decodes with the given decoder`() throws {
        let output = try parse(ImageCall(), data: imageData)

        #expect(output == Image(image_url: "https://example.com/a.png"))
    }

    @Test
    func `Default JSONParser converts snake case and cannot decode image_url`() {
        let error = #expect(throws: DecodingError.self) {
            try parse(DefaultImageCall(), data: imageData)
        }

        guard case let .keyNotFound(key, _) = error else {
            Issue.record("Expected keyNotFound, got \(String(describing: error))")
            return
        }
        #expect(key.stringValue == "image_url")
    }

    @Test
    func `Call refinement shares one decoder`() throws {
        let output = try parse(APIImageCall(), data: imageData)

        #expect(output == Image(image_url: "https://example.com/a.png"))
    }

    @Test
    func `Parser with required state conforms without init()`() throws {
        let data = Data("<root><name>Endpoints</name></root>".utf8)

        let output = try parse(ElementCall(element: "name"), data: data)

        #expect(output == "Endpoints")
    }

    @Test
    func `AnyCall uses the parser it was created with`() throws {
        let call = AnyCall(Request(.get, "element"), parser: ElementParser(element: "name"))
        let data = Data("<root><name>Endpoints</name></root>".utf8)

        let output = try parse(call, data: data)

        #expect(output == "Endpoints")
    }

    @Test
    func `Parser that needs headers implements only parse(response:data:)`() throws {
        let response = FakeHTTPURLResponse(header: ["Content-Disposition": "attachment; filename=\"report.pdf\""])
        let data = Data("pdf".utf8)

        let output = try parse(DownloadCall(), response: response, data: data)

        #expect(output == DownloadedFile(name: "report.pdf", data: data))
    }

    private var imageData: Data {
        Data(#"{"image_url": "https://example.com/a.png"}"#.utf8)
    }
}

// MARK: - Models

private struct Image: Decodable, Equatable {
    let image_url: String
}

private struct DownloadedFile: Equatable {
    let name: String
    let data: Data
}

// MARK: - Parsers

private struct ElementParser: ResponseParser {
    let element: String

    func parse(data: Data, encoding: String.Encoding) throws -> String {
        guard let string = String(data: data, encoding: encoding),
              let start = string.range(of: "<\(element)>"),
              let end = string.range(of: "</\(element)>", range: start.upperBound ..< string.endIndex)
        else {
            throw EndpointsParsingError.invalidData(description: "Missing element \(element)")
        }
        return String(string[start.upperBound ..< end.lowerBound])
    }
}

private struct FileNameParser: DefaultParser {
    func parse(response: HTTPURLResponse, data: Data) throws -> DownloadedFile {
        let disposition = response.value(forHTTPHeaderField: "Content-Disposition") ?? ""
        let name = disposition.components(separatedBy: "filename=").last?
            .trimmingCharacters(in: CharacterSet(charactersIn: "\"")) ?? ""
        return DownloadedFile(name: name, data: data)
    }
}

// MARK: - Calls

private struct StringsCall: Call {
    typealias Parser = JSONParser<[String]>

    var request: URLRequestEncodable {
        Request(.get, "strings")
    }
}

private struct ImageCall: Call {
    typealias Parser = JSONParser<Image>

    var request: URLRequestEncodable {
        Request(.get, "image")
    }

    var parser: Parser {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .useDefaultKeys
        return JSONParser(decoder: decoder)
    }
}

private struct DefaultImageCall: Call {
    typealias Parser = JSONParser<Image>

    var request: URLRequestEncodable {
        Request(.get, "image")
    }
}

private extension JSONDecoder {
    static let api: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .useDefaultKeys
        return decoder
    }()
}

private protocol APICall: Call where Parser == JSONParser<Output> {
    associatedtype Output: Decodable & Sendable
}

private extension APICall {
    var parser: JSONParser<Output> {
        JSONParser(decoder: .api)
    }
}

private struct APIImageCall: APICall {
    typealias Output = Image

    var request: URLRequestEncodable {
        Request(.get, "image")
    }
}

private struct ElementCall: Call {
    let element: String

    var request: URLRequestEncodable {
        Request(.get, "element")
    }

    var parser: ElementParser {
        ElementParser(element: element)
    }
}

private struct DownloadCall: Call {
    typealias Parser = FileNameParser

    var request: URLRequestEncodable {
        Request(.get, "download")
    }
}
