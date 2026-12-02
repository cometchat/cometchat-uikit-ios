import SwiftUI

/// The date separator between days, and the sticky date over the list (CometChatUI.md §1.3).
/// Compose's six `dateSeparator*` fields (`CometChatMessageListStyle.kt:185-190`): `TextColor`,
/// `TextStyle` → `font`, `BackgroundColor`, `CornerRadius`, `StrokeWidth` → `borderWidth`,
/// `StrokeColor` → `borderColor`. One style for both, as Compose (`MessageListHelpers.kt:80-100`, `:445-465`).
public struct DateSeparatorStyle: Equatable, Sendable {
    public var textColor: Color?
    public var font: Font?
    public var backgroundColor: Color?
    public var borderColor: Color?
    public var borderWidth: CGFloat?
    public var cornerRadius: CGFloat?

    public init(textColor: Color? = nil, font: Font? = nil, backgroundColor: Color? = nil,
                borderColor: Color? = nil, borderWidth: CGFloat? = nil, cornerRadius: CGFloat? = nil) {
        self.textColor = textColor; self.font = font; self.backgroundColor = backgroundColor
        self.borderColor = borderColor; self.borderWidth = borderWidth; self.cornerRadius = cornerRadius
    }
}

/// The "New" separator before the first unread message: line · label · line. Compose's five
/// `newMessagesSeparator*` fields (`CometChatMessageListStyle.kt:205-209`): `TextColor`,
/// `TextStyle` → `font`, `LineColor`, `LineHeight`, `VerticalPadding`.
public struct UnreadSeparatorStyle: Equatable, Sendable {
    public var textColor: Color?
    public var font: Font?
    public var lineColor: Color?
    /// The lines' thickness — Compose's `newMessagesSeparatorLineHeight`.
    public var lineHeight: CGFloat?
    /// Above and below the separator — Compose's `newMessagesSeparatorVerticalPadding`.
    public var verticalPadding: CGFloat?

    public init(textColor: Color? = nil, font: Font? = nil, lineColor: Color? = nil,
                lineHeight: CGFloat? = nil, verticalPadding: CGFloat? = nil) {
        self.textColor = textColor; self.font = font; self.lineColor = lineColor
        self.lineHeight = lineHeight; self.verticalPadding = verticalPadding
    }
}

package struct ResolvedDateSeparatorStyle: Equatable {
    public let textColor: Color
    public let font: Font
    public let backgroundColor: Color
    public let borderColor: Color
    public let borderWidth: CGFloat
    public let cornerRadius: CGFloat

    /// v5's `CometChatDate.style` (`DateStyle.swift:13-18`): `textPrimary` Caption1 medium on
    /// `background2`, a 1 pt `strokeDark` border, corner `r1` (4) when the style names none
    /// (`CometChatDate.swift:71`); padded `p1` / `p2` (`CometChatMessageList.swift:1588`).
    public init(_ s: DateSeparatorStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme)
        textColor = s.textColor ?? c.textPrimary
        font = s.font ?? theme.typography.caption1Medium
        backgroundColor = s.backgroundColor ?? c.background2
        borderColor = s.borderColor ?? c.strokeDark
        borderWidth = s.borderWidth ?? 1
        cornerRadius = s.cornerRadius ?? theme.shapes.extraSmall
    }
}

package struct ResolvedUnreadSeparatorStyle: Equatable {
    public let textColor: Color
    public let font: Font
    public let lineColor: Color
    public let lineHeight: CGFloat
    public let verticalPadding: CGFloat

    /// v5's `UnreadSeparatorCell` with `MessageListStyle`'s defaults: the label in `error`
    /// Caption1 medium between two 1 pt `error` lines, 8 apart (`UnreadMessageSeparatorCell.swift:35-39`,
    /// `MessageListStyle.swift:62-66`), inset 8 above and below (`:47-48`). Compose's defaults
    /// agree: 1 dp lines, 8 dp padding (`CometChatMessageListStyle.kt:339-340`).
    public init(_ s: UnreadSeparatorStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme)
        textColor = s.textColor ?? c.error
        font = s.font ?? theme.typography.caption1Medium
        lineColor = s.lineColor ?? c.error
        lineHeight = s.lineHeight ?? 1
        verticalPadding = s.verticalPadding ?? 8     // p2
    }
}
