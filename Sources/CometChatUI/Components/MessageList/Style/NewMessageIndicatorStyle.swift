import SwiftUI
import CometChatCore

/// The new-message indicator (state 23): the "scroll to bottom" button over the list's
/// bottom-trailing corner, with the count of new messages above its arrow. Compose's
/// `newMessageIndicator*` style fields (`CometChatMessageListStyle.kt:193-202`), grouped.
public struct NewMessageIndicatorStyle: Equatable, Sendable {
    public var backgroundColor: Color?
    /// Declared and **never read**, as Compose's deprecated `newMessageIndicatorTextColor`: the
    /// badge draws its own colours (`MessageListHelpers.kt:396`; android-bugs.md L88).
    public var textColor: Color?
    /// Declared and **never read**, as Compose's deprecated `newMessageIndicatorTextStyle` (L88).
    public var textFont: Font?
    /// Nil is v5's capsule: half the shorter side (`CometChatNewMessageIndicator.swift:78-81`).
    public var cornerRadius: CGFloat?
    /// The shadow's radius. v5 draws none, so the default is 0.
    public var elevation: CGFloat?
    public var strokeColor: Color?
    public var strokeWidth: CGFloat?
    public var iconTint: Color?
    public var iconSize: CGFloat?
    /// The inset on every side.
    public var padding: CGFloat?

    public init(backgroundColor: Color? = nil, textColor: Color? = nil, textFont: Font? = nil,
                cornerRadius: CGFloat? = nil, elevation: CGFloat? = nil, strokeColor: Color? = nil,
                strokeWidth: CGFloat? = nil, iconTint: Color? = nil, iconSize: CGFloat? = nil,
                padding: CGFloat? = nil) {
        self.backgroundColor = backgroundColor; self.textColor = textColor; self.textFont = textFont
        self.cornerRadius = cornerRadius; self.elevation = elevation; self.strokeColor = strokeColor
        self.strokeWidth = strokeWidth; self.iconTint = iconTint; self.iconSize = iconSize
        self.padding = padding
    }
}

package struct ResolvedNewMessageIndicatorStyle: Equatable {
    public let backgroundColor: Color
    /// Nil: a capsule.
    public let cornerRadius: CGFloat?
    public let elevation: CGFloat
    public let strokeColor: Color
    public let strokeWidth: CGFloat
    public let iconTint: Color
    public let iconSize: CGFloat
    public let padding: CGFloat
    /// The badge — v5's `title` label: Caption1 medium in `white` on `primary`
    /// (`NewMessageIndicatorStyle.swift:12-14`). Compose's badge is not styleable either (L88).
    public let badgeTextColor: Color
    public let badgeFont: Font
    public let badgeBackgroundColor: Color

    /// v5's `NewMessageIndicatorStyle` (`NewMessageIndicatorStyle.swift:11-21`): `background3`,
    /// a 1 pt `strokeDefault` border, the `chevron.down` symbol at 24 in `iconTintSecondary`,
    /// `p2` inside (`CometChatNewMessageIndicator.swift:139-144`).
    public init(_ s: NewMessageIndicatorStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme)
        backgroundColor = s.backgroundColor ?? c.background3
        cornerRadius = s.cornerRadius
        elevation = s.elevation ?? 0
        strokeColor = s.strokeColor ?? c.strokeDefault
        strokeWidth = s.strokeWidth ?? 1
        iconTint = s.iconTint ?? c.iconTintSecondary
        iconSize = s.iconSize ?? 24
        padding = s.padding ?? 8                      // p2
        badgeTextColor = c.white
        badgeFont = theme.typography.caption1Medium
        badgeBackgroundColor = c.primary
    }
}
