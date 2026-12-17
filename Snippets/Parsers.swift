// swiftformat:disable docComments

import Endpoints
import Foundation

// snippet.hide
struct User: Decodable, Sendable {
    let id: Int
    let createdAt: Date
}

// snippet.show

// snippet.ownDecoder
struct GetUser: Call {
    typealias Parser = JSONParser<User>

    var request: URLRequestEncodable {
        Request(.get, "me")
    }

    var parser: Parser {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        decoder.keyDecodingStrategy = .useDefaultKeys
        return JSONParser(decoder: decoder)
    }
}

// snippet.end

// snippet.sharedDecoder
extension JSONDecoder {
    static let api: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .useDefaultKeys
        return decoder
    }()
}

protocol APICall: Call where Parser == JSONParser<Output> {
    associatedtype Output: Decodable & Sendable
}

extension APICall {
    var parser: JSONParser<Output> { JSONParser(decoder: .api) }
}

struct ListUsers: APICall {
    typealias Output = [User]

    var request: URLRequestEncodable { Request(.get, "users") }
}

// snippet.end

// snippet.headerParser
struct FileNameParser: HTTPResponseParser, DefaultParser {
    func parse(response: HTTPURLResponse, data: Data) throws -> String {
        response.suggestedFilename ?? "file"
    }
}

struct DownloadReport: Call {
    typealias Parser = FileNameParser

    var request: URLRequestEncodable { Request(.get, "report") }
}

// snippet.end

// snippet.noContent
struct DeleteUser: Call {
    typealias Parser = NoContentParser

    var id: Int

    var request: URLRequestEncodable { Request(.delete, "users/\(id)") }
}

// snippet.end

// snippet.xmlParser
struct XMLElementParser: ResponseParser {
    let element: String

    func parse(data: Data, encoding _: String.Encoding) throws -> [String] {
        let collector = ElementCollector(element: element)
        let parser = XMLParser(data: data)
        parser.delegate = collector
        guard parser.parse() else {
            throw parser.parserError ?? CocoaError(.fileReadCorruptFile)
        }
        return collector.values
    }
}

private final class ElementCollector: NSObject, XMLParserDelegate {
    let element: String
    var values: [String] = []
    private var current: String?

    init(element: String) {
        self.element = element
    }

    func parser(
        _: XMLParser,
        didStartElement name: String,
        namespaceURI _: String?,
        qualifiedName _: String?,
        attributes _: [String: String] = [:]
    ) {
        current = name == element ? "" : nil
    }

    func parser(_: XMLParser, foundCharacters string: String) {
        current?.append(string)
    }

    func parser(_: XMLParser, didEndElement name: String, namespaceURI _: String?, qualifiedName _: String?) {
        if name == element, let text = current {
            values.append(text)
        }
        current = nil
    }
}

struct ListTitles: Call {
    typealias Parser = XMLElementParser

    var request: URLRequestEncodable { Request(.get, "feed.xml") }

    // The call passes the element name, so the parser needs no empty initializer.
    var parser: Parser { XMLElementParser(element: "title") }
}

// snippet.end
