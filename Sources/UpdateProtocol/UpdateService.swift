import Foundation

/// The only channel between StatPeek and its network helper. It takes no
/// arguments, so the app has no way to hand the helper anything to send.
@objc(StatPeekUpdateService)
public protocol UpdateService {
    func latestTag(reply: @escaping (_ tag: String?, _ problem: String?) -> Void)
}
