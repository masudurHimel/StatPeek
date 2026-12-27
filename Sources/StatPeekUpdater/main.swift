import Foundation
import UpdateProtocol

/// The only network code in StatPeek: one request to the project's release page
/// on GitHub, in its own sandboxed process. It reads where the page redirects
/// to and stops there, so nothing is downloaded.
final class Updater: NSObject, UpdateService, NSXPCListenerDelegate, URLSessionTaskDelegate {
    private static let latestRelease = URL(string: "https://github.com/masudurHimel/StatPeek/releases/latest")!

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        connection.exportedInterface = NSXPCInterface(with: UpdateService.self)
        connection.exportedObject = self
        connection.resume()
        return true
    }

    func latestTag(reply: @escaping (String?, String?) -> Void) {
        // Ephemeral: no cookies or cache are kept.
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForResource = 15
        configuration.httpAdditionalHeaders = ["User-Agent": "StatPeek"]
        let session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
        var request = URLRequest(url: Self.latestRelease)
        request.httpMethod = "HEAD"
        session.dataTask(with: request) { _, response, error in
            if let error { return reply(nil, error.localizedDescription) }
            guard let response = response as? HTTPURLResponse else { return reply(nil, "GitHub did not answer.") }
            if let tag = ReleaseLink.tag(from: response.value(forHTTPHeaderField: "Location")) { return reply(tag, nil) }
            let hasNoRelease = response.statusCode == 404 || (300..<400).contains(response.statusCode)
            reply(nil, hasNoRelease
                ? "No release has been published yet."
                : "GitHub gave an unexpected answer (status \(response.statusCode)).")
        }.resume()
        session.finishTasksAndInvalidate()
    }

    /// Never follow the redirect. Its address is the whole answer.
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

let updater = Updater()
let listener = NSXPCListener.service()
listener.delegate = updater
listener.resume()
