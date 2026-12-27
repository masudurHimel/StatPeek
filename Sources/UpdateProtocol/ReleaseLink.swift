import Foundation

public enum ReleaseLink {
    /// GitHub answers "/releases/latest" with a redirect to the newest
    /// release's page. Reads "v1.2.0" from ".../releases/tag/v1.2.0", or gives
    /// nil when the redirect does not lead to a release.
    public static func tag(from redirect: String?) -> String? {
        guard let redirect, let url = URL(string: redirect) else { return nil }
        let parts = url.pathComponents
        guard parts.count >= 3, parts[parts.count - 3] == "releases", parts[parts.count - 2] == "tag" else { return nil }
        return parts.last
    }
}
