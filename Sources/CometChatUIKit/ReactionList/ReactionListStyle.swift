import UIKit

/// Per-instance styling for the UIKit reaction list, in UIKit's own currency.
///
/// **v5's `ReactionListStyle`** — its 17 fields under their v5 names
/// (`ReactionList/ReactionListStyle.swift:13-30` @ 0ae93423b) — plus `tailViewTextColor`
/// (Compose has it), `separatorColor` and `separatorHeight` (v5 hardcoded the strip's line). A
/// class rather than v5's struct, so Objective-C can use it. Unset values follow
/// ``CometChatUIKitTheme`` when the style is applied; the defaults are v5's tokens.
@objc(ReactionListStyle)
@MainActor
public class ReactionListStyle: NSObject {
    /// The content view. Default `background1`.
    @objc public var backgroundColor: UIColor?
    /// Rounds the content view when greater than 0 — never the sheet, whose radius is the
    /// system's (RL-V1). Default 0. v5's `CometChatCornerStyle?` as a number.
    @objc public var cornerRadius: CGFloat = 0
    /// The content view's border. Default 0.
    @objc public var borderWidth: CGFloat = 0
    /// Default `strokeLight` (v5's `borderColorLight`).
    @objc public var borderColor: UIColor?
    /// The name, or "You". Default `bodyMedium`.
    @objc public var titleTextFont: UIFont?
    /// Default `textPrimary`.
    @objc public var titleTextColor: UIColor?
    /// "Tap to remove". Default `caption1Regular`.
    @objc public var subTitleTextFont: UIFont?
    /// Default `textSecondary`.
    @objc public var subTitleTextColor: UIColor?
    /// The emoji at the trailing edge. Default `heading2Regular`.
    @objc public var tailViewTextFont: UIFont?
    /// Default `textPrimary`. New — Compose's `tailViewTextColor`.
    @objc public var tailViewTextColor: UIColor?
    /// A tab's label. Default `bodyMedium`.
    @objc public var reactionTabTextFont: UIFont?
    /// An inactive tab's label. Default `textSecondary`.
    @objc public var reactionTabTextColor: UIColor?
    /// The active tab's label. Default `textHighlight`.
    @objc public var reactionActiveTabTextColor: UIColor?
    /// A tab's background. Default clear.
    @objc public var reactionTabBackgroundColor: UIColor?
    /// The 3 pt bar under the active tab. Default `primary`.
    @objc public var reactionTabActiveIndicatorColor: UIColor?
    /// The line under the strip. Default `strokeDefault`. New.
    @objc public var separatorColor: UIColor?
    /// The line under the strip. Default 1. New.
    @objc public var separatorHeight: CGFloat = 1
    /// The error text. Default `textSecondary`.
    @objc public var errorTextColor: UIColor?
    /// Default `bodyRegular`.
    @objc public var errorTextFont: UIFont?
    /// **Not applied**, as v5 ships it: the rows read ``CometChatReactionList/avatarStyle``.
    /// Kept for source compatibility.
    @objc public var avatarStyle: AvatarStyle?

    /// A style with every colour and font unset — each follows the theme.
    @objc public override init() { super.init() }

    /// An independent copy, so an instance style taken from the shared default can change
    /// without changing the default — v5's struct copied on assignment.
    @objc public func copyStyle() -> ReactionListStyle {
        let c = ReactionListStyle()
        c.backgroundColor = backgroundColor; c.cornerRadius = cornerRadius
        c.borderWidth = borderWidth; c.borderColor = borderColor
        c.titleTextFont = titleTextFont; c.titleTextColor = titleTextColor
        c.subTitleTextFont = subTitleTextFont; c.subTitleTextColor = subTitleTextColor
        c.tailViewTextFont = tailViewTextFont; c.tailViewTextColor = tailViewTextColor
        c.reactionTabTextFont = reactionTabTextFont; c.reactionTabTextColor = reactionTabTextColor
        c.reactionActiveTabTextColor = reactionActiveTabTextColor
        c.reactionTabBackgroundColor = reactionTabBackgroundColor
        c.reactionTabActiveIndicatorColor = reactionTabActiveIndicatorColor
        c.separatorColor = separatorColor; c.separatorHeight = separatorHeight
        c.errorTextColor = errorTextColor; c.errorTextFont = errorTextFont
        c.avatarStyle = avatarStyle
        return c
    }
}

/// The row's half of the style, for ``CometChatReactionList/set(listItemStyle:)`` — Android's
/// `CometChatReactionListItemStyle` under v5's setter. v5's argument type, `ListItemStyle`, is not
/// in v6 UIKit. When set, it wins over ``ReactionListStyle``'s row fields, as v5's
/// `listItem.style = listItemStyle` did.
@objc(ReactionListItemStyle)
@MainActor
public class ReactionListItemStyle: NSObject {
    /// Carried, not applied — neither Android toolkit draws it (RL15).
    @objc public var backgroundColor: UIColor?
    @objc public var titleTextColor: UIColor?
    @objc public var titleTextFont: UIFont?
    @objc public var subtitleTextColor: UIColor?
    @objc public var subtitleTextFont: UIFont?
    @objc public var tailViewTextColor: UIColor?
    @objc public var tailViewTextFont: UIFont?
    /// The opt-in separator between rows (`hideSeparator = false`). Default `strokeLight`.
    @objc public var separatorColor: UIColor?
    /// Default 1.
    @objc public var separatorHeight: CGFloat = 1

    @objc public override init() { super.init() }
}
