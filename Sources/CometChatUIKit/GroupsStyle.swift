import UIKit
import CometChatCore

/// The groups list's style, in UIKit's currency.
///
/// **v5's `GroupsStyle`, name for name** — all 55 properties — so a v5 app's styling code
/// compiles. Each is optional here and falls back to v5's default, resolved from the theme
/// when the screen draws, so a theme change still reaches whatever a style left alone. The
/// nine v5 declared and never read (the six `retryButton*`, `tableViewSeparator`,
/// `listItemSelectedBackground`, `passwordGroupImageTintColor`) are applied.
///
/// After them come the properties the Kotlin View toolkit's style has and v5's lacks, under
/// the Kotlin names.
@objc(CometChatGroupsStyle)
public class GroupsStyle: NSObject {

    // MARK: v5 — selection images
    @objc public var listItemSelectedImage: UIImage?
    @objc public var listItemDeSelectedImage: UIImage?

    // MARK: v5 — search
    @objc public var searchIconTintColor: UIColor?
    @objc public var searchBarStyle: UISearchBar.Style = .default
    @objc public var searchTintColor: UIColor?
    @objc public var searchBarTintColor: UIColor?
    @objc public var searchBarPlaceholderTextColor: UIColor?
    @objc public var searchBarPlaceholderTextFont: UIFont?
    @objc public var searchBarTextColor: UIColor?
    @objc public var searchBarTextFont: UIFont?
    @objc public var searchBarBackgroundColor: UIColor?
    @objc public var searchBarCancelIconTintColor: UIColor?
    @objc public var searchBarCrossIconTintColor: UIColor?

    // MARK: v5 — container and bar
    @objc public var backgroundColor: UIColor?
    @objc public var borderWidth: CGFloat = 0
    @objc public var borderColor: UIColor?
    @objc public var cornerRadius: CGFloat = 0
    @objc public var titleColor: UIColor?
    @objc public var titleFont: UIFont?
    @objc public var largeTitleColor: UIColor?
    @objc public var largeTitleFont: UIFont?
    /// The navigation bar's fill. v5 paints it in the list's background; left unset, v6 does
    /// the same **unless the bar is Liquid Glass**, when the system's material is kept (groups
    /// plan D2). Set it to paint the bar on every path.
    @objc public var navigationBarTintColor: UIColor?
    @objc public var navigationBarItemsTintColor: UIColor?

    // MARK: v5 — state views
    @objc public var errorTitleTextFont: UIFont?
    @objc public var errorTitleTextColor: UIColor?
    @objc public var errorSubTitleFont: UIFont?
    @objc public var errorSubTitleTextColor: UIColor?
    @objc public var retryButtonTextColor: UIColor?
    @objc public var retryButtonTextFont: UIFont?
    @objc public var retryButtonBackgroundColor: UIColor?
    @objc public var retryButtonBorderColor: UIColor?
    @objc public var retryButtonBorderWidth: CGFloat = 0
    /// v5's default is 8 (`CometChatSpacing.Radius.r2`); a negative value means "unset".
    @objc public var retryButtonCornerRadius: CGFloat = -1
    @objc public var emptyTitleTextFont: UIFont?
    @objc public var emptyTitleTextColor: UIColor?
    @objc public var emptySubTitleFont: UIFont?
    @objc public var emptySubTitleTextColor: UIColor?

    // MARK: v5 — rows
    /// The row separator's colour. The separator is hidden unless asked for (ledger GR16).
    @objc public var tableViewSeparator: UIColor?
    @objc public var listItemTitleTextColor: UIColor?
    @objc public var listItemTitleFont: UIFont?
    @objc public var listItemSubTitleTextColor: UIColor?
    @objc public var listItemSubTitleFont: UIFont?
    @objc public var listItemBackground: UIColor?
    /// A selected row's fill. Unset draws none — v5 declared a colour and never drew it (D9).
    @objc public var listItemSelectedBackground: UIColor?
    @objc public var listItemBorderWidth: CGFloat = 0
    @objc public var listItemBorderColor: UIColor?
    @objc public var listItemCornerRadius: CGFloat = 0
    @objc public var listItemSelectionImageTint: UIColor?
    @objc public var listItemDeSelectedImageTint: UIColor?

    // MARK: v5 — the group-type badge
    @objc public var passwordGroupImageTintColor: UIColor?
    @objc public var passwordGroupImageBackgroundColor: UIColor?
    @objc public var privateGroupImageTintColor: UIColor?
    @objc public var privateGroupImageBackgroundColor: UIColor?
    @objc public var privateGroupIcon: UIImage?
    @objc public var protectedGroupIcon: UIImage?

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
    @objc public var avatarBackgroundColor: UIColor?
    @objc public var avatarTextColor: UIColor?
    @objc public var avatarTextFont: UIFont?
    @objc public var statusIndicatorBorderColor: UIColor?
    @objc public var shimmerColor: UIColor?

    @objc public override init() { super.init() }

    /// A style with the same values. Every instance of the controller starts from a copy of
    /// `CometChatGroups.style`, so changing one screen's style does not change the default.
    @objc public func copied() -> GroupsStyle {
        let copy = GroupsStyle()
        var count: UInt32 = 0
        guard let properties = class_copyPropertyList(GroupsStyle.self, &count) else { return copy }
        defer { free(properties) }
        for i in 0..<Int(count) {
            let name = String(cString: property_getName(properties[i]))
            copy.setValue(value(forKey: name), forKey: name)
        }
        return copy
    }
}
