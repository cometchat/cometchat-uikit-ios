import SwiftUI

// The call row's content style (bubbles.md §4.8, B4): sparse, nested on `MessageBubbleStyle` as
// `callActionBubbleStyle`, so it rides the list's `actionBubbleStyle` tier like every centred
// style. Android's names (`CometChatCallActionBubbleStyle.kt:22-43`); v5's values
// (`CallActionBubbleStyle.swift:13-33`, `CometChatMessageBubble.swift:483-487`).

public struct CallActionBubbleStyle: Equatable, Sendable {
    public var backgroundColor: Color?
    public var borderColor: Color?
    public var borderWidth: CGFloat?
    public var cornerRadius: CGFloat?
    public var textColor: Color?
    public var textFont: Font?
    public var iconTint: Color?
    public var missedCallTextColor: Color?
    public var missedCallTextFont: Font?
    public var missedCallIconTint: Color?
    /// The pill behind a missed call. v5 has none, so it defaults to `backgroundColor`.
    public var missedCallBackgroundColor: Color?

    public init(backgroundColor: Color? = nil, borderColor: Color? = nil, borderWidth: CGFloat? = nil,
                cornerRadius: CGFloat? = nil, textColor: Color? = nil, textFont: Font? = nil,
                iconTint: Color? = nil, missedCallTextColor: Color? = nil, missedCallTextFont: Font? = nil,
                missedCallIconTint: Color? = nil, missedCallBackgroundColor: Color? = nil) {
        self.backgroundColor = backgroundColor; self.borderColor = borderColor
        self.borderWidth = borderWidth; self.cornerRadius = cornerRadius
        self.textColor = textColor; self.textFont = textFont; self.iconTint = iconTint
        self.missedCallTextColor = missedCallTextColor; self.missedCallTextFont = missedCallTextFont
        self.missedCallIconTint = missedCallIconTint; self.missedCallBackgroundColor = missedCallBackgroundColor
    }

    /// `self`'s values over `base`'s — a factory's tier over the list's.
    func merged(over base: CallActionBubbleStyle?) -> CallActionBubbleStyle {
        guard let base else { return self }
        return CallActionBubbleStyle(
            backgroundColor: backgroundColor ?? base.backgroundColor, borderColor: borderColor ?? base.borderColor,
            borderWidth: borderWidth ?? base.borderWidth, cornerRadius: cornerRadius ?? base.cornerRadius,
            textColor: textColor ?? base.textColor, textFont: textFont ?? base.textFont,
            iconTint: iconTint ?? base.iconTint, missedCallTextColor: missedCallTextColor ?? base.missedCallTextColor,
            missedCallTextFont: missedCallTextFont ?? base.missedCallTextFont,
            missedCallIconTint: missedCallIconTint ?? base.missedCallIconTint,
            missedCallBackgroundColor: missedCallBackgroundColor ?? base.missedCallBackgroundColor)
    }
}

/// The call row's style with every value decided, for one row: the missed values already chosen.
package struct ResolvedCallActionBubbleStyle: Equatable {
    public let backgroundColor: Color
    public let borderColor: Color
    public let borderWidth: CGFloat
    public let cornerRadius: CGFloat
    public let textColor: Color
    public let textFont: Font
    public let iconTint: Color

    /// v5's call row: `background2`, a 1 pt `strokeDefault` border kept on a missed call too,
    /// corner 16, Caption1 regular `textSecondary`, `iconTintSecondary` glyph; a missed call takes
    /// `error` for its text and glyph (`CallActionBubbleStyle.swift:13-33`,
    /// `CallingExtensionDecorator.swift:134-135`). Compose drops the stroke and tints the pill on
    /// a missed call (`CometChatCallActionBubble.kt:119-139`) — look, so v5's is taken.
    public init(_ s: CallActionBubbleStyle, missed: Bool, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme), t = theme.typography
        let background = s.backgroundColor ?? c.background2
        backgroundColor = missed ? (s.missedCallBackgroundColor ?? background) : background
        borderColor = s.borderColor ?? c.strokeDefault
        borderWidth = s.borderWidth ?? 1
        // v5's literal 16 (`CometChatMessageBubble.swift:487`), not the r4 token.
        cornerRadius = s.cornerRadius ?? 16
        textColor = missed ? (s.missedCallTextColor ?? c.error) : (s.textColor ?? c.textSecondary)
        textFont = missed ? (s.missedCallTextFont ?? t.caption1Regular) : (s.textFont ?? t.caption1Regular)
        iconTint = missed ? (s.missedCallIconTint ?? c.error) : (s.iconTint ?? c.iconTintSecondary)
    }
}
