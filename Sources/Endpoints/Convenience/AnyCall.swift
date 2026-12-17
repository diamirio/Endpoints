// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

public struct AnyCall<Parser: HTTPResponseParser>: Call {
    public typealias Parser = Parser

    public typealias ValidationBlock = @Sendable (HTTPURLResponse, Data) throws -> Void

    public var request: URLRequestEncodable

    public var parser: Parser

    public var validate: ValidationBlock?

    public var attributes: RequestAttributes

    public init(
        _ request: URLRequestEncodable,
        parser: Parser,
        validate: ValidationBlock? = nil,
        attributes: RequestAttributes = []
    ) {
        self.request = request
        self.parser = parser
        self.validate = validate
        self.attributes = attributes
    }

    public func validate(
        response: HTTPURLResponse,
        data: Data
    ) throws {
        try validate?(response, data)
    }
}

public extension AnyCall where Parser: DefaultParser {
    init(
        _ request: URLRequestEncodable,
        validate: ValidationBlock? = nil,
        attributes: RequestAttributes = []
    ) {
        self.init(request, parser: Parser(), validate: validate, attributes: attributes)
    }
}
