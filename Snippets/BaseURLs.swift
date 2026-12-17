// swiftformat:disable docComments

import Endpoints
import Foundation

// snippet.droppedComponent
// The base URL has no trailing slash, so resolving "users" replaces "v1".
let broken = Client(baseURL: URL(string: "https://base.test/api/v1")!)
let users = AnyCall<StringParser>(Request(.get, "users"))
// Sent to https://base.test/api/users
// snippet.end

// snippet.trailingSlash
// End the base URL with a slash to keep every path component.
let fixed = Client(baseURL: URL(string: "https://base.test/api/v1/")!)
// "users" is sent to https://base.test/api/v1/users
// snippet.end

// snippet.leadingSlash
// A path with a leading slash replaces the whole path of the base URL.
let rooted = AnyCall<StringParser>(Request(.get, "/users"))
// Sent to https://base.test/users
// snippet.end
