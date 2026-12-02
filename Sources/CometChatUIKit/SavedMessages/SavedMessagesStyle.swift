import UIKit
import CometChatCore

/// The Saved Messages screen's style, in UIKit's currency — **v5's `SavedMessagesStyle`, name
/// for name** (all 40 fields, V5S `:12-132`), plus v5's `dateStyle` / `avatarStyle` folded in as
/// four fields and the house's shimmer pair (savedmessages/CometChatUIKit.md §7).
///
/// Each colour and font is optional and falls back to v5's default, resolved from
/// `CometChatUIKitTheme` when the screen draws. **46 members: 32 live, 14 inert** — the inert
/// ones are v5-declared and unread there too, carried so a v5 app's styling code compiles:
/// `largeTitleColor` / `largeTitleFont` (large titles are off), the six `retryButton*` (no retry
/// — Android ships none, SM-SV8), `tableViewSeparator` (no separators) and the five
/// selection fields (no selection). v5's three `CometChatCornerStyle` fields are `CGFloat` here.
@objc(SavedMessagesStyle)
public class SavedMessagesStyle: NSObject {

    // MARK: v5 — selection (inert: the screen has no selection mode)
    @objc public var listItemSelectedImage: UIImage?
    @objc public var listItemDeSelectedImage: UIImage?

    // MARK: v5 — container
    /// Default `background1`.
    @objc public var backgroundColor: UIColor?
    @objc public var borderWidth: CGFloat = 0
    @objc public var borderColor: UIColor?
    @objc public var cornerRadius: CGFloat = 0

    // MARK: v5 — navigation bar (the fallback path; on Liquid Glass the bar is the system's)
    /// Default `textPrimary`.
    @objc public var titleColor: UIColor?
    /// Default 17 bold (`heading4Bold`).
    @objc public var titleFont: UIFont?
    /// Inert — `prefersLargeTitles = false` (V5SM `:117`).
    @objc public var largeTitleColor: UIColor?
    /// Inert — as above.
    @objc public var largeTitleFont: UIFont?
    /// The bar's fill on the fallback path.
    @objc public var navigationBarTintColor: UIColor?
    /// The chevron. Default `iconTintPrimary` (v5 `iconColorPrimary`).
    @objc public var navigationBarItemsTintColor: UIColor?

    // MARK: v5 — error state
    @objc public var errorTitleTextFont: UIFont?
    @objc public var errorTitleTextColor: UIColor?
    @objc public var errorSubTitleFont: UIFont?
    @objc public var errorSubTitleTextColor: UIColor?
    /// Inert ×6 — the error view has no retry (SM-SV8); v5 hid it too.
    @objc public var retryButtonTextColor: UIColor?
    @objc public var retryButtonTextFont: UIFont?
    @objc public var retryButtonBackgroundColor: UIColor?
    @objc public var retryButtonBorderColor: UIColor?
    @objc public var retryButtonBorderWidth: CGFloat = 0
    @objc public var retryButtonCornerRadius: CGFloat = 8

    // MARK: v5 — empty state
    @objc public var emptyTitleTextFont: UIFont?
    @objc public var emptyTitleTextColor: UIColor?
    @objc public var emptySubTitleFont: UIFont?
    @objc public var emptySubTitleTextColor: UIColor?

    // MARK: v5 — list
    /// Inert — `separatorStyle = .none` (V5SM `:99`; v5 "Not applied visibly").
    @objc public var tableViewSeparator: UIColor?
    /// Default `textPrimary`.
    @objc public var listItemTitleTextColor: UIColor?
    /// Default `heading4Medium`.
    @objc public var listItemTitleFont: UIFont?
    /// Default `textSecondary` — the prefix and the text.
    @objc public var listItemSubTitleTextColor: UIColor?
    /// Default `bodyRegular`; the prefix is its bold.
    @objc public var listItemSubTitleFont: UIFont?
    /// Default clear.
    @objc public var listItemBackground: UIColor?
    @objc public var listItemBorderWidth: CGFloat = 0
    @objc public var listItemBorderColor: UIColor?
    @objc public var listItemCornerRadius: CGFloat = 0
    /// Inert ×3 — no selection.
    @objc public var listItemSelectionImageTint: UIColor?
    @objc public var listItemSelectedBackground: UIColor?
    @objc public var listItemDeSelectedImageTint: UIColor?

    // MARK: v5 — row details
    /// Default `iconTintSecondary`.
    @objc public var messageTypeImageTint: UIColor?
    /// The trailing swipe's fill. Default `error`.
    @objc public var unsaveActionBackgroundColor: UIColor?

    // MARK: v5's `dateStyle` / `avatarStyle`, folded in
    /// Default `textSecondary`.
    @objc public var dateColor: UIColor?
    /// Default `caption1Regular`.
    @objc public var dateFont: UIFont?
    /// Default `extendedPrimary500`, v5's `AvatarStyle`.
    @objc public var avatarBackgroundColor: UIColor?
    /// Default `white`.
    @objc public var avatarTextColor: UIColor?
    /// Default `heading2Bold`.
    @objc public var avatarTextFont: UIFont?

    // MARK: The shimmer — the house's pair
    /// Default `background3`.
    @objc public var shimmerColor1: UIColor?
    /// Default `background4`.
    @objc public var shimmerColor2: UIColor?

    @objc public override init() {}

    /// An independent copy — what each new screen takes from the static default.
    @objc public func copied() -> SavedMessagesStyle {
        let copy = SavedMessagesStyle()
        var count: UInt32 = 0
        guard let properties = class_copyPropertyList(SavedMessagesStyle.self, &count) else { return copy }
        defer { free(properties) }
        for i in 0..<Int(count) {
            let name = String(cString: property_getName(properties[i]))
            copy.setValue(value(forKey: name), forKey: name)
        }
        return copy
    }
}
