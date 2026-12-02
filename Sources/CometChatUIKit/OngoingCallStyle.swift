import UIKit
import CometChatCore

/// The call screen's own chrome — the little the Kit draws around the Calls SDK's view: the
/// connecting spinner and the failure line. v5's screen had no style; the properties are
/// Compose's `CometChatOngoingCallStyle` (CGS:26-30) under the UIKit toolkit's container names
/// (`borderWidth`, `borderColor`), plus the failure line's two, for the failure state Android
/// does not have (ledger CA40). Unset, the background is v5's — the theme's `background3`
/// (`backgroundColor03`) — and the spinner, which v5 did not have, the theme's `primary` (WS-07 OG-1).
@objc(CometChatOngoingCallStyle)
public class CometChatOngoingCallStyle: NSObject {
    /// Behind the call, the spinner and the failure line. Unset: the theme's `background3`.
    @objc public var backgroundColor: UIColor?
    @objc public var progressIndicatorColor: UIColor?
    @objc public var cornerRadius: CGFloat = 0
    @objc public var borderWidth: CGFloat = 0
    @objc public var borderColor: UIColor?
    @objc public var failureTextColor: UIColor?
    @objc public var failureTextFont: UIFont?

    @objc public override init() { super.init() }

    /// A style with the same values. Every screen starts from a copy of `CometChatOngoingCall.style`.
    @objc public func copied() -> CometChatOngoingCallStyle {
        let copy = CometChatOngoingCallStyle()
        copy.backgroundColor = backgroundColor; copy.progressIndicatorColor = progressIndicatorColor
        copy.cornerRadius = cornerRadius; copy.borderWidth = borderWidth; copy.borderColor = borderColor
        copy.failureTextColor = failureTextColor; copy.failureTextFont = failureTextFont
        return copy
    }
}
