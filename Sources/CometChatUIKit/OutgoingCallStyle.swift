import UIKit
import CometChatCore

/// The outgoing-call screen's style, in UIKit's currency.
///
/// **v5's `OutgoingCallStyle`, name for name** — all 14 properties (V5OCS) — under the Groups
/// precedent's class name (surface.md §3.2). Each is optional here and falls back to v5's
/// default, resolved from the theme when the screen draws. The avatar's look is the screen's
/// `avatarStyle`, as on v5.
@objc(CometChatOutgoingCallStyle)
public class OutgoingCallStyle: NSObject {
    @objc public var backgroundColor: UIColor?
    @objc public var borderColor: UIColor?
    @objc public var borderWidth: CGFloat = 0
    @objc public var cornerRadius: CGFloat = 0
    /// The callee's name. v5's default is Heading1 bold — 24 pt.
    @objc public var nameTextColor: UIColor?
    @objc public var nameTextFont: UIFont?
    /// The status line — "Calling…", "Ringing…", "No answer".
    @objc public var callTextColor: UIColor?
    @objc public var callTextFont: UIFont?
    /// The end button.
    @objc public var declineButtonBackgroundColor: UIColor?
    @objc public var declineButtonIconTint: UIColor?
    @objc public var declineButtonIcon: UIImage?
    /// The end button's corner radius; negative means "round" — v5's 27 on a 54-pt button.
    @objc public var declineButtonCornerRadius: CGFloat = -1
    @objc public var declineButtonBorderWidth: CGFloat = 0
    @objc public var declineButtonBorderColor: UIColor?

    @objc public override init() { super.init() }

    /// A style with the same values. Every screen starts from a copy of `CometChatOutgoingCall.style`.
    @objc public func copied() -> OutgoingCallStyle {
        let copy = OutgoingCallStyle()
        var count: UInt32 = 0
        guard let properties = class_copyPropertyList(OutgoingCallStyle.self, &count) else { return copy }
        defer { free(properties) }
        for i in 0..<Int(count) {
            let name = String(cString: property_getName(properties[i]))
            copy.setValue(value(forKey: name), forKey: name)
        }
        return copy
    }
}
