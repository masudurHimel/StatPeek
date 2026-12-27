import Foundation
import UpdateProtocol

/// Asks the StatPeekUpdater helper for the latest release. This process has no
/// network access itself.
enum UpdateChecker {
    enum Result: Equatable {
        case upToDate
        case available(String)
        case failed(String)
    }

    static let releasesPage = URL(string: "https://github.com/masudurHimel/StatPeek/releases/latest")!
    static let currentVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"

    static func check() async -> Result {
        let connection = NSXPCConnection(serviceName: "app.statpeek.StatPeek.Updater")
        connection.remoteObjectInterface = NSXPCInterface(with: UpdateService.self)
        connection.resume()
        defer { connection.invalidate() }

        return await withCheckedContinuation { continuation in
            let service = connection.remoteObjectProxyWithErrorHandler { error in
                continuation.resume(returning: .failed(error.localizedDescription))
            } as! UpdateService
            service.latestTag { tag, problem in
                guard let tag else { return continuation.resume(returning: .failed(problem ?? "Unknown error")) }
                continuation.resume(returning: result(tag: tag, current: currentVersion))
            }
        }
    }

    static func result(tag: String, current: String) -> Result {
        guard let latest = numbers(tag) else { return .failed("The latest release has an unreadable version.") }
        return isNewer(tag, than: current)
            ? .available(latest.map(String.init).joined(separator: "."))
            : .upToDate
    }

    static func isNewer(_ tag: String, than current: String) -> Bool {
        guard var new = numbers(tag), var old = numbers(current) else { return false }
        while new.count < old.count { new.append(0) }
        while old.count < new.count { old.append(0) }
        return old.lexicographicallyPrecedes(new)
    }

    /// Automatic checks run at most once a day.
    static func isDue(last: Date?, now: Date) -> Bool {
        guard let last else { return true }
        return now.timeIntervalSince(last) >= 86_400
    }

    private static func numbers(_ version: String) -> [Int]? {
        let parts = version.drop { $0 == "v" }.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        let valid = parts.compactMap { $0 }
        return valid.count == parts.count ? valid : nil
    }
}
