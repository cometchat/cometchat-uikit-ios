import Foundation

/// The one rule that decides whether a chrome surface is Liquid Glass.
///
/// Glass only where real Liquid Glass exists: the `.glass` render path, on iOS 26
/// or later, with Reduce Transparency off. Everything else — the `.fallback` path,
/// Reduce Transparency, and every iOS 18–25 device — gets the opaque look, which
/// is v5's. That is the master plan's "designed opaque fallback on 18–25".
///
/// It lives in Core, beside `RenderPath`, because three places must agree and one
/// of them cannot import `CometChatUI`: the SwiftUI glass modifier, a resolved
/// style's `chromeBackgroundIsMaterial`, and the UIKit toolkit's header bar. The
/// iOS-version check is here and nowhere else.
public enum GlassRendering {
    /// Whether a surface drawn on `renderPath` is Liquid Glass: `true` only for `.glass`,
    /// with Reduce Transparency off, on iOS 26 or later.
    public static func isMaterial(renderPath: RenderPath, reduceTransparency: Bool) -> Bool {
        guard renderPath == .glass, !reduceTransparency else { return false }
        if #available(iOS 26.0, *) { return true }
        return false
    }
}
