import UIKit

/// Per-instance styling for the UIKit thread header — **v5's `ThreadedMessageHeaderStyle`**, its 13
/// fields under their v5 names (`ThreadedMessageHeaderStyle.swift:11-33` at master-v5), as a class so
/// Objective-C can use it. All 13 are applied, as v5 applied them (`setupStyle`).
///
/// Unset colours and fonts fall back to ``CometChatUIKitTheme`` when the style is applied — the
/// defaults are v5's tokens: `background3`, a filled `extendedPrimary100` bar, `bodyRegular` in
/// `textSecondary`, the bell `iconTintPrimary` / `iconTintHighlight`.
///
/// Two v5 types changed: `cornerRadius` and `bubbleContainerCornerRadius` were `CometChatCornerStyle?`,
/// which v6 does not have — they are radii. `borderWith` keeps v5's spelling.
@objc(ThreadedMessageHeaderStyle)
public class ThreadedMessageHeaderStyle: NSObject {
    // The strip — the View toolkit's backgroundColor / strokeColor / strokeWidth / cornerRadius.
    /// The strip's background. Default `background3`.
    @objc public var backgroundColor: UIColor?
    /// The strip's border colour. Default clear.
    @objc public var borderColor: UIColor?
    /// The strip's border width — v5's spelling. Default 0.
    @objc public var borderWith: CGFloat = 0
    /// The strip's corner radius. Default 0.
    @objc public var cornerRadius: CGFloat = 0
    // The bubble's scroll view — v5's, no Android counterpart.
    /// The bubble area's background. Default clear.
    @objc public var bubbleContainerBackgroundColor: UIColor?
    /// The bubble area's border colour. Default clear.
    @objc public var bubbleContainerBorderColor: UIColor?
    /// The bubble area's border width. Default 0.
    @objc public var bubbleContainerBorderWidth: CGFloat = 0
    /// The bubble area's corner radius. Default 0.
    @objc public var bubbleContainerCornerRadius: CGFloat = 0
    // The bar — the View toolkit's replyCount* fields.
    /// The reply-count bar's fill. Default `extendedPrimary100`.
    @objc public var dividerTintColor: UIColor?
    /// The reply count's colour. Default `textSecondary`.
    @objc public var countTextColor: UIColor?
    /// The reply count's font. Default `bodyRegular` (14).
    @objc public var countTextFont: UIFont?
    // The bell.
    /// The bell while the thread is not followed. Default `iconTintPrimary`.
    @objc public var subscriptionTintColor: UIColor?
    /// The bell while the thread is followed. Default `iconTintHighlight`.
    @objc public var subscriptionSelectedTintColor: UIColor?

    /// A style with every colour and font unset — each follows the theme.
    @objc public override init() { super.init() }

    /// A copy, so an instance style taken from the shared default can change without changing the
    /// default — v5's struct copied on assignment.
    @objc public func copyStyle() -> ThreadedMessageHeaderStyle {
        let c = ThreadedMessageHeaderStyle()
        c.backgroundColor = backgroundColor
        c.borderColor = borderColor
        c.borderWith = borderWith
        c.cornerRadius = cornerRadius
        c.bubbleContainerBackgroundColor = bubbleContainerBackgroundColor
        c.bubbleContainerBorderColor = bubbleContainerBorderColor
        c.bubbleContainerBorderWidth = bubbleContainerBorderWidth
        c.bubbleContainerCornerRadius = bubbleContainerCornerRadius
        c.dividerTintColor = dividerTintColor
        c.countTextColor = countTextColor
        c.countTextFont = countTextFont
        c.subscriptionTintColor = subscriptionTintColor
        c.subscriptionSelectedTintColor = subscriptionSelectedTintColor
        return c
    }
}
