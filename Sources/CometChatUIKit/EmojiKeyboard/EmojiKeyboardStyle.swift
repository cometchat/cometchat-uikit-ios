import UIKit

/// Per-instance styling for the UIKit emoji keyboard, in UIKit's own currency.
///
/// **v5's `EmojiKeyboardStyle`** — its seven fields under their v5 names
/// (`Shared/Views/Emoji Keyboard/EmojiKeyboardStyle.swift:12-18`) plus v5 `BaseStyle`'s four.
/// A class rather than v5's `BaseStyle` subclass, so Objective-C can use it; v5's fluent
/// `set(…)` setters are these properties.
///
/// Unset colours and fonts fall back to ``CometChatUIKitTheme`` when the style is applied.
///
/// ``titleColor``, ``titleFont`` and ``cancelButtonTint`` are **inert**: v5's title / Cancel
/// header was built and never laid out (EK-V2), and the v6 keyboard does not draw it. They are
/// kept so a v5 app that set them still compiles.
@objc(EmojiKeyboardStyle)
public class EmojiKeyboardStyle: NSObject {

    // v5's seven
    /// The section header's font. Default: `bodyRegular` (v5: 14 pt system).
    @objc public var sectionHeaderFont: UIFont?
    /// The section header's colour. Default: `textSecondary` (v5: `accent600`).
    @objc public var sectionHeaderColor: UIColor?
    /// An unselected tab's icon. Default: `iconTintSecondary` (v5: `accent600`).
    @objc public var categoryIconTint: UIColor?
    /// The selected tab's icon. Default: `iconTintHighlight` (v5: v4 `primary`).
    @objc public var selectedCategoryIconTint: UIColor?
    /// **Inert** — the title / Cancel header never laid out in v5 (EK-V2) and is not drawn.
    @objc public var titleColor: UIColor?
    /// **Inert**, as ``titleColor``.
    @objc public var titleFont: UIFont?
    /// **Inert**, as ``titleColor``.
    @objc public var cancelButtonTint: UIColor?

    // v5 BaseStyle's four
    /// The keyboard's background. Default: `background1`.
    @objc public var background: UIColor?
    /// The keyboard's corner radius. Default 0 — the system sheet rounds the keyboard from outside.
    @objc public var cornerRadius: CGFloat = 0
    /// The border's width. Default 0 — v5 draws none.
    @objc public var borderWidth: CGFloat = 0
    /// The border's colour. Default: `strokeLight` (Kotlin's `strokeColorLight`).
    @objc public var borderColor: UIColor?

    /// A style with every colour and font unset — each follows the theme.
    @objc public override init() { super.init() }

    /// A copy, so an instance style taken from the shared default can change without changing
    /// the default.
    @objc public func copyStyle() -> EmojiKeyboardStyle {
        let c = EmojiKeyboardStyle()
        c.sectionHeaderFont = sectionHeaderFont
        c.sectionHeaderColor = sectionHeaderColor
        c.categoryIconTint = categoryIconTint
        c.selectedCategoryIconTint = selectedCategoryIconTint
        c.titleColor = titleColor
        c.titleFont = titleFont
        c.cancelButtonTint = cancelButtonTint
        c.background = background
        c.cornerRadius = cornerRadius
        c.borderWidth = borderWidth
        c.borderColor = borderColor
        return c
    }
}
