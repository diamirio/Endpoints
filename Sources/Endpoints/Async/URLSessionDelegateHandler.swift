// Copyright © 2023 DIAMIR. All Rights Reserved.

import Foundation
import OSLog

/// The delegate of the `URLSession` that a `Client` creates when you pass none.
///
/// It follows every redirect and logs it with `privacy: .private`.
public final class URLSessionDelegateHandler: NSObject, URLSessionTaskDelegate {
    public func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        let message = "\(response.url?.absoluteString ?? "") -> redirected to -> \(request.url?.absoluteString ?? "")"

        Logger.default.debug("\(message, privacy: .private)")

        completionHandler(request)
    }
}
