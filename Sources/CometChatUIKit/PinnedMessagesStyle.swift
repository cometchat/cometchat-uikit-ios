import UIKit
import CometChatCore

/// The pinned-messages screen's style, in UIKit's currency.
///
/// **v5's `PinnedMessagesStyle` names** (`Pinned Messages/PinnedMessagesStyle.swift` at master-v5,
/// "V5S") for what this screen draws; each is optional and falls back to v5's default, resolved from
/// the theme when the screen draws. Not carried: v5's three properties it documents as never
/// applied (`tableViewSeparator`, `previewTextColor`, `previewFont`), its large-title pair (the
/// title is inline) and its border and corner radius. Added: `bubbleDateTextColor` /
/// `bubbleDateFont` for the header's date, which v5 does not draw (plan D8). Android's Kotlin
/// screen has no style at all (ruling D1).
@objc(CometChatPinnedMessagesStyle)
public class PinnedMessagesStyle: NSObject {
    @objc public var backgroundColor: UIColor?                 // V5S:14 — background1
    @objc public var titleColor: UIColor?                      // V5S:26 — textPrimary
    @objc public var titleFont: UIFont?                        // V5S:29 — 17 bold
    @objc public var navigationBarTintColor: UIColor?          // V5S:38
    @objc public var navigationBarItemsTintColor: UIColor?     // V5S:41 — iconTintHighlight
    @objc public var errorTitleTextFont: UIFont?               // V5S:44 — heading3Bold
    @objc public var errorTitleTextColor: UIColor?             // V5S:47
    @objc public var errorSubTitleFont: UIFont?                // V5S:50 — bodyRegular
    @objc public var errorSubTitleTextColor: UIColor?          // V5S:53
    @objc public var retryButtonTextColor: UIColor?            // V5S:56
    @objc public var retryButtonTextFont: UIFont?              // V5S:59
    @objc public var retryButtonBackgroundColor: UIColor?      // V5S:62
    @objc public var retryButtonCornerRadius: CGFloat = 8       // V5S:71 — r2
    @objc public var emptyTitleTextFont: UIFont?               // V5S:74 — heading3Bold
    @objc public var emptyTitleTextColor: UIColor?             // V5S:77
    @objc public var emptySubTitleFont: UIFont?                // V5S:80 — bodyRegular
    @objc public var emptySubTitleTextColor: UIColor?          // V5S:83
    @objc public var bubbleHeaderTextColor: UIColor?           // V5S:91 — primary
    @objc public var bubbleHeaderFont: UIFont?                 // V5S:94 — caption1Medium
    @objc public var bubbleDateTextColor: UIColor?             // Kotlin header — textSecondary
    @objc public var bubbleDateFont: UIFont?                   // Kotlin header — caption1Regular
    @objc public var unpinIconTint: UIColor?                   // V5S:105 — white
    @objc public var unpinActionBackgroundColor: UIColor?      // V5S:108 — error

    public override init() { super.init() }

    /// A copy, so a screen's style can change without changing the class default.
    func makeCopy() -> PinnedMessagesStyle {
        let c = PinnedMessagesStyle()
        c.backgroundColor = backgroundColor; c.titleColor = titleColor; c.titleFont = titleFont
        c.navigationBarTintColor = navigationBarTintColor; c.navigationBarItemsTintColor = navigationBarItemsTintColor
        c.errorTitleTextFont = errorTitleTextFont; c.errorTitleTextColor = errorTitleTextColor
        c.errorSubTitleFont = errorSubTitleFont; c.errorSubTitleTextColor = errorSubTitleTextColor
        c.retryButtonTextColor = retryButtonTextColor; c.retryButtonTextFont = retryButtonTextFont
        c.retryButtonBackgroundColor = retryButtonBackgroundColor; c.retryButtonCornerRadius = retryButtonCornerRadius
        c.emptyTitleTextFont = emptyTitleTextFont; c.emptyTitleTextColor = emptyTitleTextColor
        c.emptySubTitleFont = emptySubTitleFont; c.emptySubTitleTextColor = emptySubTitleTextColor
        c.bubbleHeaderTextColor = bubbleHeaderTextColor; c.bubbleHeaderFont = bubbleHeaderFont
        c.bubbleDateTextColor = bubbleDateTextColor; c.bubbleDateFont = bubbleDateFont
        c.unpinIconTint = unpinIconTint; c.unpinActionBackgroundColor = unpinActionBackgroundColor
        return c
    }
}
