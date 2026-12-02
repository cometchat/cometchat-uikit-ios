import UIKit
import CometChatCore

/// The group-members list's style, in UIKit's currency.
///
/// **v5's `GroupMembersStyle`, name for name** — all 43 properties — so a v5 app's styling
/// code compiles. Each is optional here and falls back to v5's default, resolved from the
/// theme when the screen draws. The ones v5 declared and never read are applied where this
/// screen has something to apply them to (the six `retryButton*`, `tableViewSeparator`,
/// `listItemSelectedBackground`); seven have nothing on this screen and stay inert, for
/// source compatibility — `listItemSubTitle*`, `messageTypeImageTint` and the four
/// group-type colours.
///
/// After them come the properties the Kotlin View toolkit's style has and v5's lacks, under
/// the Kotlin names. The scope chip's colours are not among them: both references hard-code
/// the chip from the theme, and so does this toolkit (override `configureTailView`).
@objc(CometChatGroupMembersStyle)
public class GroupMembersStyle: NSObject {

    // MARK: v5 — Retry
    @objc public var retryButtonTextColor: UIColor?
    @objc public var retryButtonTextFont: UIFont?
    @objc public var retryButtonBackgroundColor: UIColor?
    @objc public var retryButtonBorderColor: UIColor?
    @objc public var retryButtonBorderWidth: CGFloat = 0
    /// v5's default is 8; a negative value means "unset".
    @objc public var retryButtonCornerRadius: CGFloat = -1

    // MARK: v5 — selection
    /// A selected row's fill. Unset draws none — v5 declared a colour and never drew it (D9).
    @objc public var listItemSelectedBackground: UIColor?
    @objc public var listItemDeSelectedImageTint: UIColor?
    @objc public var listItemSelectionImageTint: UIColor?
    @objc public var listItemSelectedImage: UIImage?
    @objc public var listItemDeSelectedImage: UIImage?

    // MARK: v5 — container and bar
    @objc public var backgroundColor: UIColor?
    @objc public var borderWidth: CGFloat = 0
    @objc public var borderColor: UIColor?
    @objc public var cornerRadius: CGFloat = 0
    @objc public var titleFont: UIFont?
    @objc public var largeTitleFont: UIFont?
    @objc public var titleColor: UIColor?
    @objc public var largeTitleColor: UIColor?
    /// The navigation bar's fill. v5 paints it in the list's background; left unset, v6 does
    /// the same **unless the bar is Liquid Glass**, when the system's material is kept (plan
    /// D2). Set it to paint the bar on every path.
    @objc public var navigationBarTintColor: UIColor?
    @objc public var navigationBarItemsTintColor: UIColor?

    // MARK: v5 — state views
    @objc public var errorTitleTextFont: UIFont?
    @objc public var errorTitleTextColor: UIColor?
    @objc public var errorSubTitleFont: UIFont?
    @objc public var errorSubTitleTextColor: UIColor?
    @objc public var emptyTitleTextFont: UIFont?
    @objc public var emptyTitleTextColor: UIColor?
    @objc public var emptySubTitleFont: UIFont?
    @objc public var emptySubTitleTextColor: UIColor?

    // MARK: v5 — rows
    /// The row separator's colour. The separator is hidden unless asked for.
    @objc public var tableViewSeparator: UIColor?
    @objc public var listItemTitleTextColor: UIColor?
    @objc public var listItemTitleFont: UIFont?
    /// Inert: this row has no subtitle of its own. Kept so v5 styling code compiles.
    @objc public var listItemSubTitleTextColor: UIColor?
    @objc public var listItemSubTitleFont: UIFont?
    @objc public var listItemBackground: UIColor?
    @objc public var listItemBorderWidth: CGFloat = 0
    @objc public var listItemBorderColor: UIColor?
    @objc public var listItemCornerRadius: CGFloat = 0
    /// Inert on this screen, as in v5.
    @objc public var messageTypeImageTint: UIColor?
    @objc public var passwordGroupImageTintColor: UIColor?
    @objc public var passwordGroupImageBackgroundColor: UIColor?
    @objc public var privateGroupImageTintColor: UIColor?
    @objc public var privateGroupImageBackgroundColor: UIColor?

    // MARK: Kotlin View toolkit — what its style has and v5's lacks
    @objc public var backIcon: UIImage?
    @objc public var backIconTint: UIColor?
    @objc public var discardSelectionIcon: UIImage?
    @objc public var discardSelectionIconTint: UIColor?
    @objc public var submitSelectionIcon: UIImage?
    @objc public var submitSelectionIconTint: UIColor?
    /// The number selected, beside the discard icon — v5's `Heading4.bold` / `textPrimary` unless set.
    @objc public var selectionCountTextColor: UIColor?
    @objc public var selectionCountTextFont: UIFont?
    @objc public var separatorHeight: CGFloat = 1
    @objc public var searchBarStyle: UISearchBar.Style = .default
    @objc public var searchBarBackgroundColor: UIColor?
    @objc public var searchBarTextColor: UIColor?
    @objc public var searchBarTextFont: UIFont?
    @objc public var searchBarPlaceholderTextColor: UIColor?
    @objc public var searchIconTintColor: UIColor?
    @objc public var avatarBackgroundColor: UIColor?
    @objc public var avatarTextColor: UIColor?
    @objc public var avatarTextFont: UIFont?
    /// The presence dot.
    @objc public var statusIndicatorColor: UIColor?
    @objc public var statusIndicatorBorderColor: UIColor?
    @objc public var shimmerColor: UIColor?

    @objc public override init() { super.init() }

    /// A style with the same values. Every instance of the controller starts from a copy of
    /// `CometChatGroupMembers.style`, so changing one screen's style does not change the default.
    @objc public func copied() -> GroupMembersStyle {
        let copy = GroupMembersStyle()
        var count: UInt32 = 0
        guard let properties = class_copyPropertyList(GroupMembersStyle.self, &count) else { return copy }
        defer { free(properties) }
        for i in 0..<Int(count) {
            let name = String(cString: property_getName(properties[i]))
            copy.setValue(value(forKey: name), forKey: name)
        }
        return copy
    }
}
