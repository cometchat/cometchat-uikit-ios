import SwiftUI

// Sparse overrides resolved at render: every property Optional, so a style carries only
// deliberate changes and the theme flows through the rest.
//
// Compose's names (`CometChatEmojiKeyboardStyle.kt:31-44`) for the ten fields the plan keeps
// (emojikeyboard/CometChatUI.md §3). `selectedCategoryBackgroundColor` and `tabBackgroundSize`
// are not carried: v5 draws no selected-tab circle (EK-D4; the sticker keyboard's precedent).
// Defaults are v5's look mapped to v6 tokens (EK-D4); where v5 has no element, Kotlin's value.

/// The emoji keyboard's appearance — Compose's `CometChatEmojiKeyboardStyle`.
public struct CometChatEmojiKeyboardStyle: Equatable, Sendable {
    /// The keyboard's background. Default `background1`.
    public var backgroundColor: Color?
    /// The keyboard's corner radius, all four corners. Default 0 — the system sheet rounds the
    /// keyboard from outside.
    public var cornerRadius: CGFloat?
    /// The border's width. Default 0. Drawn as an inset border; it **adds no padding** —
    /// Compose's 10 pt is not copied (EK17, Kotlin wins).
    public var strokeWidth: CGFloat?
    /// The border's colour. Default `strokeLight` (Kotlin's `strokeColorLight`).
    public var strokeColor: Color?
    /// `nil` — the default — draws **no** separator (v5 has none). A value draws a 1 pt line
    /// between the strip and the grid (EK-D4).
    public var separatorColor: Color?
    /// A section header's colour. Default `textSecondary` (v5's `accent600`).
    public var categoryTextColor: Color?
    /// A section header's font. Default `bodyRegular` (v5's 14 pt).
    public var categoryTextStyle: Font?
    /// An unselected tab's icon. Default `iconTintSecondary` (v5's `accent600`).
    public var categoryIconTint: Color?
    /// The selected tab's icon. Default `iconTintHighlight` (v5's v4 `primary`).
    public var selectedCategoryIconTint: Color?
    /// A tab icon's height. Default 24 — v5's tab cell, not Compose's 16. Its width stays v5's
    /// `screen / 8 × 0.75`.
    public var tabIconSize: CGFloat?

    /// Creates a style; every `nil` property takes its default.
    public init(
        backgroundColor: Color? = nil,
        cornerRadius: CGFloat? = nil,
        strokeWidth: CGFloat? = nil,
        strokeColor: Color? = nil,
        separatorColor: Color? = nil,
        categoryTextColor: Color? = nil,
        categoryTextStyle: Font? = nil,
        categoryIconTint: Color? = nil,
        selectedCategoryIconTint: Color? = nil,
        tabIconSize: CGFloat? = nil
    ) {
        self.backgroundColor = backgroundColor
        self.cornerRadius = cornerRadius
        self.strokeWidth = strokeWidth
        self.strokeColor = strokeColor
        self.separatorColor = separatorColor
        self.categoryTextColor = categoryTextColor
        self.categoryTextStyle = categoryTextStyle
        self.categoryIconTint = categoryIconTint
        self.selectedCategoryIconTint = selectedCategoryIconTint
        self.tabIconSize = tabIconSize
    }
}

// MARK: - Resolution

/// ``CometChatEmojiKeyboardStyle`` with the theme applied — computed once per `body`.
package struct ResolvedEmojiKeyboardStyle {
    /// The keyboard's background.
    public let backgroundColor: Color
    /// The keyboard's corner radius.
    public let cornerRadius: CGFloat
    /// The border's width.
    public let strokeWidth: CGFloat
    /// The border's colour.
    public let strokeColor: Color
    /// The separator's colour; `nil` draws none.
    public let separatorColor: Color?
    /// A section header's colour.
    public let categoryTextColor: Color
    /// A section header's font.
    public let categoryTextStyle: Font
    /// An unselected tab's icon tint.
    public let categoryIconTint: Color
    /// The selected tab's icon tint.
    public let selectedCategoryIconTint: Color
    /// A tab icon's height.
    public let tabIconSize: CGFloat

    // Not style properties: the images the strip reads directly.
    /// The eight tab images, by category id — `EmojiCategoryIcon` → v5's template PNG.
    public let tabIcons: [EmojiCategoryIcon: Image]

    /// Resolves `s` against `theme`'s colours for `colorScheme`: each `nil` property takes its
    /// theme default.
    public init(_ s: CometChatEmojiKeyboardStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme)
        let t = theme.typography
        backgroundColor = s.backgroundColor ?? c.background1
        cornerRadius = s.cornerRadius ?? 0
        strokeWidth = s.strokeWidth ?? 0
        strokeColor = s.strokeColor ?? c.strokeLight
        separatorColor = s.separatorColor
        categoryTextColor = s.categoryTextColor ?? c.textSecondary
        categoryTextStyle = s.categoryTextStyle ?? t.bodyRegular
        categoryIconTint = s.categoryIconTint ?? c.iconTintSecondary
        selectedCategoryIconTint = s.selectedCategoryIconTint ?? c.iconTintHighlight
        tabIconSize = s.tabIconSize ?? EmojiKeyboardMetrics.tabHeight
        tabIcons = Dictionary(uniqueKeysWithValues: EmojiCategoryIcon.allCases.map { ($0, Image($0.asset)) })
    }

    /// The image for a category, or `nil` for an unknown id (Android draws nothing).
    public func icon(for category: ChatEmojiCategory) -> Image? {
        EmojiCategoryIcon(categoryId: category.id).flatMap { tabIcons[$0] }
    }
}

// MARK: - Metrics

/// v5's keyboard geometry (`CometChatEmojiKeyboard.swift`, `origin/master-v5`), named, plus the
/// sheet's height (emojikeyboard/CometChatUI.md §2.3).
public enum EmojiKeyboardMetrics {
    /// The category strip's height, at the top (V5K:102).
    public static let stripHeight: CGFloat = 50
    /// The strip's side insets (V5K:214).
    public static let stripSideInset: CGFloat = 15
    /// A tab's height (V5K:207).
    public static let tabHeight: CGFloat = 24
    /// Between two tabs — the flow layout's default.
    public static let tabSpacing: CGFloat = 10
    /// A tab's width: the screen's eighth, three quarters of it (V5K:207).
    public static func tabWidth(screenWidth: CGFloat) -> CGFloat { screenWidth / 8 * 0.75 }
    /// An emoji cell's side (V5K:205).
    public static let cellSize: CGFloat = 30
    /// Between two cells, and between two rows — the flow layout's default.
    public static let cellSpacing: CGFloat = 10
    /// A section's insets around its cells (V5K:212).
    public static let gridInsets = EdgeInsets(top: 5, leading: 15, bottom: 5, trailing: 15)
    /// A section header's height (V5K:235).
    public static let headerHeight: CGFloat = 30
    /// A section header label's leading inset (`CometChatEmojiHeader.xib:18-31`).
    public static let headerLeadingInset: CGFloat = 16
    /// The glyph's point size — the system font at 30, not Dynamic Type (V5K:289).
    public static let glyphPointSize: CGFloat = 30
    /// The sheet the message list presents the keyboard in, from both entries — Kotlin's
    /// 400 dp fragment (KF:57-69) and v5's declared `shortFormHeight` (V5K:33-35).
    public static let sheetHeight: CGFloat = 400
}
