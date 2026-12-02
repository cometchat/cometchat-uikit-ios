import UIKit

/// Per-instance styling for the UIKit sticker keyboard, in UIKit's own currency.
///
/// **v5's `StickerKeyboardStyle`** — its eight fields under their v5 names
/// (`Extensions/Sticker/StickerKeyboardStyle.swift:10-21`). The View toolkit's
/// `tabActiveIndicatorColor` (`CometChatStickerKeyboardStyle.kt:36`) is not carried:
/// v5 marks no selected tab, so there is no bar to colour (appearance spec 18.4, §5).
/// A class rather than v5's struct, so Objective-C can use it.
///
/// Unset properties fall back to ``CometChatUIKitTheme`` when the style is
/// applied — the defaults are v5's tokens (and Android's, which agree).
///
/// ``tabIconSize`` and ``stickerItemSize`` are the View toolkit's, and — as there
/// (`CometChatStickerKeyboardStyle.kt:35, 39`) — they are declared and **never
/// read**: the tab icon is v5's 32 pt and a sticker cell v5's quarter-width
/// (android-bugs.md #34).
@objc(StickerKeyboardStyle)
public class StickerKeyboardStyle: NSObject {

    /// The keyboard's background. Default: `background1`.
    @objc public var backgroundColor: UIColor?
    /// The 1 pt line above the tab bar. Default: `strokeDefault`.
    @objc public var separatorColor: UIColor?
    /// The empty state's title. Default: `textPrimary`.
    @objc public var emptyStateTitleTextColor: UIColor?
    /// The empty state's title font. Default: `heading4Medium`.
    @objc public var emptyStateTitleTextFont: UIFont?
    /// The empty state's subtitle. Default: `textSecondary`.
    @objc public var emptyStateSubtitleTextColor: UIColor?
    /// The empty state's subtitle font. Default: `bodyRegular`.
    @objc public var emptyStateSubtitleTextFont: UIFont?
    /// The error state's text. Default: `textSecondary`.
    @objc public var errorStateTextColor: UIColor?
    /// The error state's text font. Default: `bodyRegular`.
    @objc public var errorStateTextFont: UIFont?

    /// Declared and never read, as in the View toolkit (android-bugs.md #34).
    /// Android's default, 36.
    @objc public var tabIconSize: CGFloat = 36
    /// Declared and never read, as in the View toolkit (android-bugs.md #34).
    /// Android's default, 80.
    @objc public var stickerItemSize: CGFloat = 80

    /// A style with every colour and font unset — each follows the theme.
    @objc public override init() { super.init() }

    /// A copy, so an instance style taken from the shared default can change
    /// without changing the default — v5's struct copied on assignment.
    @objc public func copyStyle() -> StickerKeyboardStyle {
        let c = StickerKeyboardStyle()
        c.backgroundColor = backgroundColor
        c.separatorColor = separatorColor
        c.emptyStateTitleTextColor = emptyStateTitleTextColor
        c.emptyStateTitleTextFont = emptyStateTitleTextFont
        c.emptyStateSubtitleTextColor = emptyStateSubtitleTextColor
        c.emptyStateSubtitleTextFont = emptyStateSubtitleTextFont
        c.errorStateTextColor = errorStateTextColor
        c.errorStateTextFont = errorStateTextFont
        c.tabIconSize = tabIconSize
        c.stickerItemSize = stickerItemSize
        return c
    }
}
