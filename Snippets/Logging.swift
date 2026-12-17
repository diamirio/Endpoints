// swiftformat:disable docComments

import Endpoints
import Foundation
import OSLog

// snippet.basic
let client = Client(
    baseURL: URL(string: "https://api.example.com/v1/")!,
    middleware: [LoggingMiddleware(logBodies: true)]
)
// snippet.end

// snippet.configured
let logging = LoggingMiddleware(
    logger: Logger(subsystem: "com.example.app", category: "network"),
    level: .info,
    redactedHeaders: LoggingMiddleware.defaultRedactedHeaders.union(["x-api-key"])
)
// snippet.end

// snippet.curl
let request = Request(.get, url: URL(string: "https://api.example.com/v1/me")!, header: ["Authorization": "Bearer abc"])
let command = request.cURLRepresentation(prettyPrinted: false, redactedHeaders: [])
// snippet.end
