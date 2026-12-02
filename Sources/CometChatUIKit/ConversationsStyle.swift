import UIKit

/// Per-instance styling, in UIKit's own currency.
///
/// Matches **v5's `ConversationsStyle`** shape — `UIColor`/`UIFont`/`CGFloat` —
/// because its audience is migrating from v5 (master §5.6). Unset properties fall
/// back to the theme at render time, the same sparse-override model the SwiftUI
/// side uses.
@objc(CometChatConversationsStyle)
public class ConversationsStyle: NSObject {

    @objc public var backgroundColor: UIColor?
    @objc public var titleColor: UIColor?
    @objc public var titleFont: UIFont?
    @objc public var itemTitleColor: UIColor?
    @objc public var itemTitleFont: UIFont?
    @objc public var itemSubtitleColor: UIColor?
    @objc public var itemSubtitleFont: UIFont?
    @objc public var separatorColor: UIColor?
    @objc public var badgeBackgroundColor: UIColor?
    @objc public var badgeTextColor: UIColor?
    @objc public var avatarBackgroundColor: UIColor?
    @objc public var avatarTextColor: UIColor?
    /// The initials' font when there is no picture. Default `heading2Bold` (v5's
    /// `AvatarStyle.textFont`); the SwiftUI toolkit's `AvatarStyle.font`.
    @objc public var avatarTextFont: UIFont?
    @objc public var dateColor: UIColor?
    @objc public var dateFont: UIFont?

    // MARK: - The cell's own surfaces (step 8)
    //
    // v5's names. The rest of v5's fifty arrive with the controller's surface in step 9; these
    // are the ones the cell itself reads.

    /// The type glyph in front of the preview text, and the receipt's states. The receipt is
    /// v5's art; unset, `receiptFailedTint` leaves the error mark its own red, as v5 draws it.
    @objc public var messageTypeImageTint: UIColor?
    @objc public var receiptSentTint: UIColor?
    @objc public var receiptDeliveredTint: UIColor?
    @objc public var receiptReadTint: UIColor?
    @objc public var receiptFailedTint: UIColor?
    /// The typing line, which replaces the preview while someone is typing.
    @objc public var typingIndicatorTextColor: UIColor?
    @objc public var typingIndicatorTextFont: UIFont?
    /// The pin glyph beside the date — v5 tints it with the date's colour.
    @objc public var pinIconTint: UIColor?
    /// The avatar's badge: the presence dot and the two group-type discs.
    @objc public var statusIndicatorBorderColor: UIColor?
    @objc public var onlineStatusColor: UIColor?
    @objc public var privateGroupImageBackgroundColor: UIColor?
    @objc public var passwordGroupImageBackgroundColor: UIColor?
    @objc public var privateGroupImageTintColor: UIColor?
    @objc public var passwordGroupImageTintColor: UIColor?
    /// v5's `privateGroupIcon` / `protectedGroupIcon`.
    @objc public var privateGroupIcon: UIImage?
    @objc public var protectedGroupIcon: UIImage?
    /// v5's selection images, which replace the system checkmark accessory.
    @objc public var listItemSelectedImage: UIImage?
    @objc public var listItemDeSelectedImage: UIImage?
    @objc public var listItemSelectionTint: UIColor?

    // MARK: - The rest of v5's names (G17)
    //
    // v5's `ConversationsStyle` carries 49 properties; v6 carried 13 and the cell's 18 arrived
    // in step 8. These are the remainder, under v5's own names, so a migrating app's style
    // assignments compile. Where the surface is the system's on iOS — the navigation bar, the
    // swipe actions, the alerts — the property is accepted and its comment says so, because a
    // style that silently drops an assignment is worse than one that documents it.

    /// The bar. Unset means the **system** bar, which is why iOS 26 draws it as Liquid Glass
    /// and 18–25 draw v5's opaque bar (chrome.md §2). Setting these opts out of glass.
    @objc public var largeTitleFont: UIFont?
    @objc public var largeTitleColor: UIColor?
    @objc public var navigationBarTintColor: UIColor?
    @objc public var navigationBarItemsTintColor: UIColor?

    /// The component's own frame, which v5 draws around the list.
    @objc public var borderWidth: CGFloat = 0
    @objc public var borderColor: UIColor?

    /// The error state and its Retry button.
    @objc public var errorTitleTextFont: UIFont?
    @objc public var errorTitleTextColor: UIColor?
    @objc public var errorSubTitleFont: UIFont?
    @objc public var errorSubTitleTextColor: UIColor?
    @objc public var retryButtonTextColor: UIColor?
    @objc public var retryButtonTextFont: UIFont?
    @objc public var retryButtonBackgroundColor: UIColor?
    @objc public var retryButtonBorderColor: UIColor?
    @objc public var retryButtonBorderWidth: CGFloat = 0
    @objc public var retryButtonCornerRadius: CGFloat = 0

    /// The empty state.
    @objc public var emptyTitleTextFont: UIFont?
    @objc public var emptyTitleTextColor: UIColor?
    @objc public var emptySubTitleFont: UIFont?
    @objc public var emptySubTitleTextColor: UIColor?

    /// The table's separator. **Hidden by default** (plan D11, the Kotlin View toolkit's
    /// `setSeparatorVisibility(GONE)` at K:217, which is also v5's look); `hideSeparator`
    /// shows it and these style it.
    @objc public var tableViewSeparator: UIColor?
    @objc public var separatorHeight: CGFloat = 1

    /// The row, under v5's `listItem*` names. The cell reads the shorter `item*` names it has
    /// had since v6 shipped; these are the aliases a v5 app assigns, and the cell prefers
    /// whichever is set.
    @objc public var listItemTitleTextColor: UIColor?
    @objc public var listItemTitleFont: UIFont?
    @objc public var listItemSubTitleTextColor: UIColor?
    @objc public var listItemSubTitleFont: UIFont?
    @objc public var listItemBackground: UIColor?
    @objc public var listItemSelectedBackground: UIColor?
    @objc public var listItemBorderWidth: CGFloat = 0
    @objc public var listItemBorderColor: UIColor?
    @objc public var listItemCornerRadius: CGFloat = 0
    @objc public var listItemDeSelectedImageTint: UIColor?
    @objc public var listItemSelectionImageTint: UIColor?

    /// The loading shimmer's two colours.
    @objc public var shimmerColor1: UIColor?
    @objc public var shimmerColor2: UIColor?

    /// The two swipe actions' surfaces, v5's names. The system draws a swipe action, so the
    /// background and the glyph are what reach it (glass.md CG8).
    @objc public var pinActionBackgroundColor: UIColor?
    @objc public var pinActionIconTint: UIColor?
    @objc public var deleteActionBackgroundColor: UIColor?
    @objc public var deleteActionIconTint: UIColor?
    /// Compose's names for the same two, so a reader coming from Android finds them.
    @objc public var deleteOptionIcon: UIImage?
    @objc public var deleteOptionIconTint: UIColor?

    /// The selection toolbar's two buttons, Compose's names.
    @objc public var discardSelectionIcon: UIImage?
    @objc public var discardSelectionIconTint: UIColor?
    @objc public var submitSelectionIcon: UIImage?
    @objc public var submitSelectionIconTint: UIColor?
    @objc public var selectionCountTextColor: UIColor?
    @objc public var selectionCountTextFont: UIFont?

    /// The search field's own surfaces, under v5's `SearchBarStyle` names. The field is
    /// `UISearchController`'s under plan D1, and v5 styled that same controller
    /// (`CometChatListBase.swift:297–361`), so these reach it.
    @objc public var searchTintColor: UIColor?
    @objc public var searchBarTintColor: UIColor?
    @objc public var searchBarPlaceholderTextColor: UIColor?
    @objc public var searchBarPlaceholderTextFont: UIFont?
    @objc public var searchBarTextColor: UIColor?
    @objc public var searchBarTextFont: UIFont?
    @objc public var searchBarBackgroundColor: UIColor?
    @objc public var searchBarCancelIconTintColor: UIColor?
    @objc public var searchBarCrossIconTintColor: UIColor?
    @objc public var searchIconTintColor: UIColor?
    @objc public var searchBarCornerRadius: CGFloat = 0
    @objc public var searchBarStrokeColor: UIColor?
    @objc public var searchBarStrokeWidth: CGFloat = 0

    /// The mentions in a preview line, which the formatter chain styles.
    @objc public var mentionTextColor: UIColor?
    @objc public var mentionBackgroundColor: UIColor?

    /// The one global default, as v5 ships it: assigning this restyles every
    /// `CometChatConversations` that has not been given a style of its own.
    ///
    /// `@MainActor`, because a UIKit style is only ever read while laying out a view — which
    /// is also what makes it safe under strict concurrency, where a bare `static var` is not.
    @MainActor @objc public static var style = ConversationsStyle()

    @objc public override init() { super.init() }
}
