import UIKit
import CometChatCore

/// The UIKit toolkit's search style — v5's `SearchStyle`, carried.
///
/// `@objc`, `UIColor`/`UIFont`, sparse optionals resolved at render against `CometChatUIKitTheme`,
/// with an instance **and** a `static` default that each new screen copies — v5's shape, and the
/// header's and composer's.
///
/// `TextAppearance` becomes `…Font` throughout: an Android text appearance bundles font, size,
/// weight and sometimes a colour, while a `UIFont` carries no colour, so the
/// colour-versus-appearance ordering problem that bites on Android never arises here.
///
/// > v5 called this type `SearchStyle`, and the point of this toolkit is that a v5 app compiles, so
/// > the class carries v5's name; the pure layer's is `CometChatSearchStyle`. The two live in
/// > modules that never import each other. A file importing both — the parity suite — qualifies
/// > as it already does for `CometChatUI.CometChatSearch` versus `CometChatUIKit.CometChatSearch`.
@objc(CometChatSearchStyle)
public final class SearchStyle: NSObject {

    // MARK: - Screen

    @objc public var backgroundColor: UIColor?
    /// v5 applies these to the results table in `setupStyle`.
    @objc public var borderWidth: CGFloat = 0
    @objc public var borderColor: UIColor?
    @objc public var cornerRadius: CGFloat = 0

    // MARK: - Search bar

    @objc public var searchBarBackgroundColor: UIColor?
    @objc public var searchBarTextColor: UIColor?
    @objc public var searchBarPlaceholderTextColor: UIColor?
    /// **Live** (plan §7a D13). Android never reads its equivalent, but v5 applies all three
    /// today and carrying them inert would break a customisation v5 customers already have.
    @objc public var searchBarTextFont: UIFont?
    @objc public var searchBarPlaceholderTextFont: UIFont?
    @objc public var searchIconTintColor: UIColor?
    /// **Inert** — the magnifier is `UISearchController`'s own glyph and v5 has no property for
    /// replacing it. Carried because Android declares one (plan §7a D13 narrows the inert rule to
    /// this and the two separator colours).
    @objc public var searchIcon: UIImage?
    /// **Inert** — documented "not applied" in v5, and kept because v5 ships it.
    @objc public var searchBarStyle: UInt = 0

    // MARK: - Chips

    @objc public var filterChipBackgroundColor: UIColor?
    @objc public var filterChipSelectedBackgroundColor: UIColor?
    @objc public var filterChipSelectedBorderColor: UIColor?
    @objc public var filterChipTextColor: UIColor?
    @objc public var filterChipSelectedTextColor: UIColor?
    @objc public var filterChipIconTint: UIColor?
    @objc public var filterChipSelectedIconTint: UIColor?
    @objc public var filterChipCornerRadius: CGFloat = SearchUIKitMetrics.chipRadius
    @objc public var filterChipTextFont: UIFont?
    /// The rail behind the chips, when it is not glass.
    @objc public var filterChipRailBackgroundColor: UIColor?

    // MARK: - Rows

    @objc public var listItemBackground: UIColor?
    @objc public var messageItemBackgroundColor: UIColor?
    @objc public var listItemTitleTextColor: UIColor?
    @objc public var listItemTitleFont: UIFont?
    @objc public var listItemSubTitleTextColor: UIColor?
    @objc public var listItemSubTitleFont: UIFont?
    @objc public var messageTitleTextColor: UIColor?
    @objc public var messageSubtitleTextColor: UIColor?
    @objc public var messageDateTextColor: UIColor?
    @objc public var messageLinkTextColor: UIColor?
    @objc public var attachmentIconTint: UIColor?
    @objc public var attachmentIconBackgroundColor: UIColor?
    @objc public var messageTitleTextFont: UIFont?
    @objc public var messageSubtitleTextFont: UIFont?
    @objc public var messageDateTextFont: UIFont?
    /// A conversation row's date. v5 styled it through `dateStyle`; Android has the property.
    @objc public var conversationDateTextColor: UIColor?
    @objc public var conversationTimestampTextFont: UIFont?
    /// The last message's type glyph — v5's name for Android's `messageThreadIconTint`.
    @objc public var messageTypeImageTint: UIColor?
    /// The unread badge on a conversation row.
    @objc public var badgeBackgroundColor: UIColor?
    @objc public var badgeTextColor: UIColor?
    @objc public var badgeFont: UIFont?
    /// The scrim behind a media row's "+N", when a hit carries more than one attachment.
    @objc public var mediaExtraCountScrimColor: UIColor?
    /// **Inert** — Android declares these and never reads them, and separators are off in both
    /// sources anyway (plan §7a D16).
    @objc public var tableViewSeparator: UIColor?

    // MARK: - Section header and footer

    @objc public var sectionHeaderBackgroundColor: UIColor?
    @objc public var sectionHeaderTextColor: UIColor?
    @objc public var sectionHeaderFont: UIFont?
    @objc public var seeMoreTextColor: UIColor?
    @objc public var seeMoreFont: UIFont?

    // MARK: - States

    /// The shimmer's backdrop and its two bar colours. v5 left the pair unread at `65011ba58`
    /// and applies them at head (v5 D8).
    @objc public var loadingStateBackgroundColor: UIColor?
    @objc public var shimmerColor1: UIColor?
    @objc public var shimmerColor2: UIColor?
    /// The three state glyphs and their tints. v5's empty state is two labels with no icon; the
    /// icon is Android's, and both toolkits draw it.
    @objc public var emptyStateIcon: UIImage?
    @objc public var emptyStateIconTint: UIColor?
    @objc public var initialStateIcon: UIImage?
    @objc public var initialStateIconTint: UIColor?
    @objc public var errorStateIcon: UIImage?
    @objc public var errorStateIconTint: UIColor?
    @objc public var initialStateTextColor: UIColor?
    @objc public var initialStateTextFont: UIFont?
    @objc public var initialStateSubtitleTextColor: UIColor?
    @objc public var initialStateSubtitleTextFont: UIFont?
    @objc public var emptyTitleTextColor: UIColor?
    @objc public var emptyTitleFont: UIFont?
    @objc public var emptySubTitleTextColor: UIColor?
    @objc public var emptySubTitleFont: UIFont?
    @objc public var errorTitleTextColor: UIColor?
    @objc public var errorTitleFont: UIFont?
    @objc public var errorSubTitleTextColor: UIColor?
    @objc public var errorSubTitleFont: UIFont?

    /// **Live** (plan §7a D14). Android's built-in error view ships a real retry `MaterialButton`
    /// and behaviour follows Android, so ours does too and these style it. They were v5's six
    /// dead properties and are no longer the inert-surface precedent.
    @objc public var retryButtonTextColor: UIColor?
    @objc public var retryButtonFont: UIFont?
    @objc public var retryButtonBackgroundColor: UIColor?
    @objc public var retryButtonBorderColor: UIColor?
    @objc public var retryButtonBorderWidth: CGFloat = 0
    @objc public var retryButtonCornerRadius: CGFloat = 8

    /// The highlight a keyword match takes.
    @objc public var highlightTextColor: UIColor?

    @objc public override init() { super.init() }

    /// The instance every new screen copies, as v5 and the header and composer have it.
    ///
    /// `@MainActor`, because a mutable static is shared state and Swift 6 says so; every screen
    /// that reads it is already on the main actor.
    @MainActor
    @objc public static var `default` = SearchStyle()
}

/// v5's numbers for the UIKit strip and rows. The pure layer has its own copy because the two
/// modules are peers and never import each other — the same duplication `UsersStyle`
/// already has, and the parity suite is what keeps them honest.
@objc final class SearchUIKitMetrics: NSObject {
    @objc public static let chipHeight: CGFloat = 33
    @objc public static let chipRadius: CGFloat = 16.5
    @objc public static let chipHorizontalInset: CGFloat = 12
    @objc public static let chipStackSpacing: CGFloat = 4
    @objc public static let chipFontSize: CGFloat = 14
    @objc public static let chipGap: CGFloat = 8
    @objc public static let railHorizontalInset: CGFloat = 20
    /// Plan §7a D18 — v5's unexplained 27 pt, carried because it is baked into the measured
    /// strip heights the appearance baselines pin.
    @objc public static let railPad: CGFloat = 27
    @objc public static let sectionHeaderHeight: CGFloat = 30
    @objc public static let seeMoreHeight: CGFloat = 30
    @objc public static let conversationAvatar: CGFloat = 48
    /// v5's count, because loading is appearance. The Kotlin View toolkit hardcodes 10.
    @objc public static let shimmerRowCount = 20
}
