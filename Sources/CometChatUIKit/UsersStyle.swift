import UIKit
import CometChatCore

/// The users list's style, in UIKit's currency.
///
/// **v5's `UsersStyle`, name for name** — all 50 properties — so a v5 app's styling code
/// compiles. Each is optional here and falls back to v5's default, resolved from the theme when
/// the screen draws, so a theme change still reaches whatever a style left alone. The six
/// `retryButton*` v5 declared and never read style the Retry this list shows (Android's).
/// `listItemSubTitle*` are carried for source compatibility and style nothing: the row has no
/// subtitle of its own — a `set(subtitle:)` view styles itself — which is v5's case too (V5S:137–145).
///
/// After them come the properties the Kotlin View toolkit's style has and v5's lacks, under the
/// Kotlin names.
@objc(CometChatUsersStyle)
public class UsersStyle: NSObject {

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
    /// The navigation bar's fill. v5 paints it in the list's background; left unset, v6 does the
    /// same **unless the bar is Liquid Glass**, when the system's material is kept. Set it to
    /// paint the bar on every path.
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
    /// The row separator's colour. The separator is hidden unless asked for (K:158).
    @objc public var tableViewSeparator: UIColor?
    @objc public var listItemTitleTextColor: UIColor?
    @objc public var listItemTitleFont: UIFont?
    /// Carried for v5 source compatibility; the row has no subtitle of its own to style.
    @objc public var listItemSubTitleTextColor: UIColor?
    @objc public var listItemSubTitleFont: UIFont?
    @objc public var listItemBackground: UIColor?
    @objc public var listItemBorderWidth: CGFloat = 0
    @objc public var listItemBorderColor: UIColor?
    @objc public var listItemCornerRadius: CGFloat = 0
    @objc public var listItemSelectionImageTint: UIColor?
    /// A selected row's fill — v5's `backgroundColor04` by default (V5S:162).
    @objc public var listItemSelectedBackground: UIColor?
    @objc public var listItemDeSelectedImageTint: UIColor?

    // MARK: v5 — section headers
    @objc public var headerTitleColor: UIColor?
    @objc public var headerTitleFont: UIFont?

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
    /// A fill behind the pinned letter. None unless set: the letter alone, as the system's own
    /// index lists (Contacts) draw it.
    @objc public var stickyTitleBackgroundColor: UIColor?
    @objc public var separatorHeight: CGFloat = 1
    @objc public var shimmerColor: UIColor?

    @objc public override init() { super.init() }

    /// A style with the same values. Every instance of the controller starts from a copy of
    /// `CometChatUsers.style`, so changing one screen's style does not change the default.
    @objc public func copied() -> UsersStyle {
        let copy = UsersStyle()
        var count: UInt32 = 0
        guard let properties = class_copyPropertyList(UsersStyle.self, &count) else { return copy }
        defer { free(properties) }
        for i in 0..<Int(count) {
            let name = String(cString: property_getName(properties[i]))
            copy.setValue(value(forKey: name), forKey: name)
        }
        return copy
    }
}
