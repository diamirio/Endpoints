// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation

public extension URLRequestEncodable {
    /// The request as a cURL command. The values of `Authorization`, `Proxy-Authorization`, `Cookie`
    /// and `Set-Cookie` are replaced with `<redacted>`.
    var cURLRepresentation: String {
        cURLRepresentation(prettyPrinted: true)
    }

    /// The request as a cURL command.
    ///
    /// The body is included, so a body that carries credentials is printed as it is.
    ///
    /// - Parameters:
    ///   - prettyPrinted: Puts each option on its own line.
    ///   - bodyEncoding: The encoding that turns the body into text.
    ///   - redactedHeaders: The names of the headers whose values are replaced with `<redacted>`,
    ///     matched without regard to case. Pass an empty set to print the real values, for example
    ///     while debugging locally.
    func cURLRepresentation(
        prettyPrinted: Bool,
        bodyEncoding: String.Encoding = .utf8,
        redactedHeaders: Set<String> = LoggingMiddleware.defaultRedactedHeaders
    ) -> String {
        let redaction = HeaderRedaction(redactedHeaders)
        var curl = ["$ curl -i"]

        if let httpMethod = urlRequest.httpMethod {
            curl.append("-X \(httpMethod)")
        }

        urlRequest.allHTTPHeaderFields?.forEach {
            curl.append("-H \"\($0): \(redaction.value($1, for: $0))\"")
        }

        var body = "" // always add -d parameter, so curl appends Content-Length header
        if let bodyData = urlRequest.httpBody {
            if var bodyString = String(data: bodyData, encoding: bodyEncoding) {
                bodyString = bodyString.replacingOccurrences(of: "\\\"", with: "\\\\\"")
                bodyString = bodyString.replacingOccurrences(of: "\"", with: "\\\"")

                body = bodyString
            } else {
                body = "<binary data (\(bodyData)) not convertible to \(bodyEncoding)>"
            }
        }
        curl.append("-d \"\(body)\"")

        if let urlString = urlRequest.url?.absoluteString {
            curl.append("\"\(urlString)\"")
        } else {
            curl.append("\"no absolute url - \(String(describing: urlRequest.url))\"")
        }

        return curl.joined(separator: prettyPrinted ? " \\\n\t" : " ")
    }
}

extension URLSessionTaskResult: CustomDebugStringConvertible {
    public var debugDescription: String {
        guard let resp = httpResponse else {
            let msg = error?.localizedDescription ?? "<no error>"
            return "no response. error: \(msg)"
        }

        let redaction = HeaderRedaction(LoggingMiddleware.defaultRedactedHeaders)
        var description = "\(resp.statusCode)\n"

        resp.allHeaderFields.forEach {
            description.append("-\($0): \(redaction.value($1, for: $0))\n")
        }

        if let data, let string = String(data: data, encoding: resp.stringEncoding) {
            if string.isEmpty {
                description.append("<empty>")
            } else {
                description.append("\(string)")
            }
        } else {
            description.append("<no data>")
        }
        return description
    }
}

public extension HTTPURLResponse {
    /// The status code and the headers. The values of `Set-Cookie`, `Cookie`, `Authorization` and
    /// `Proxy-Authorization` are replaced with `<redacted>`.
    override var debugDescription: String {
        debugDescription(redactedHeaders: LoggingMiddleware.defaultRedactedHeaders)
    }

    /// The status code and the headers.
    ///
    /// - Parameter redactedHeaders: The names of the headers whose values are replaced with
    ///   `<redacted>`, matched without regard to case. Pass an empty set to print the real values.
    func debugDescription(redactedHeaders: Set<String>) -> String {
        let redaction = HeaderRedaction(redactedHeaders)
        var description = "\(statusCode)\n"

        allHeaderFields.forEach {
            description.append("-\($0): \(redaction.value($1, for: $0))\n")
        }

        return description
    }
}

public extension Data {
    func debugDescription(encoding: String.Encoding) -> String {
        var description = ""

        if let string = String(data: self, encoding: encoding) {
            if string.isEmpty {
                description.append("<empty>")
            } else {
                description.append("\(string)")
            }
        } else {
            description.append("<no data>")
        }

        return description
    }
}
