import SwiftUI

// Compose's shape exactly (`CometChatCallButtonsStyle.kt:15-42` on dev-v6): one
// `CallButtonStyle` per button and the gap between them — 21 properties. Sparse, as
// every v6 style is: `nil` means "the default", resolved at render.
//
// The defaults are v5's look (`CallButtonStyle.swift` on master-v5): the `phone`
// and `video` glyphs in the primary icon tint, clear backgrounds, no padding, 8pt
// apart.

/// One call button's style.
public struct CallButtonStyle: Equatable, Sendable {
    public var icon: Image?
    public var iconTint: Color?
    /// `nil` draws the glyph at v5's natural size; a value sizes it into a square.
    public var iconSize: CGFloat?
    public var textColor: Color?
    public var textStyle: Font?
    public var backgroundColor: Color?
    public var cornerRadius: CGFloat?
    /// A stroke is drawn only above zero, as Compose draws it.
    public var strokeWidth: CGFloat?
    public var strokeColor: Color?
    public var buttonPadding: CGFloat?

    public init(icon: Image? = nil, iconTint: Color? = nil, iconSize: CGFloat? = nil,
                textColor: Color? = nil, textStyle: Font? = nil, backgroundColor: Color? = nil,
                cornerRadius: CGFloat? = nil, strokeWidth: CGFloat? = nil,
                strokeColor: Color? = nil, buttonPadding: CGFloat? = nil) {
        self.icon = icon; self.iconTint = iconTint; self.iconSize = iconSize
        self.textColor = textColor; self.textStyle = textStyle
        self.backgroundColor = backgroundColor; self.cornerRadius = cornerRadius
        self.strokeWidth = strokeWidth; self.strokeColor = strokeColor
        self.buttonPadding = buttonPadding
    }
}

public struct CometChatCallButtonsStyle: Equatable, Sendable {
    public var voiceCallButtonStyle: CallButtonStyle?
    public var videoCallButtonStyle: CallButtonStyle?
    public var marginBetweenButtons: CGFloat?

    public init(voiceCallButtonStyle: CallButtonStyle? = nil,
                videoCallButtonStyle: CallButtonStyle? = nil,
                marginBetweenButtons: CGFloat? = nil) {
        self.voiceCallButtonStyle = voiceCallButtonStyle
        self.videoCallButtonStyle = videoCallButtonStyle
        self.marginBetweenButtons = marginBetweenButtons
    }
}

// MARK: - Resolution

package struct ResolvedCallButtonStyle {
    public let icon: Image
    public let iconTint: Color
    public let iconSize: CGFloat?
    public let textColor: Color
    public let textStyle: Font
    public let backgroundColor: Color
    public let cornerRadius: CGFloat
    public let strokeWidth: CGFloat
    public let strokeColor: Color
    public let buttonPadding: CGFloat

    init(_ s: CallButtonStyle?, defaultIcon: Image, colors c: CometChatColorScheme,
         typography t: CometChatTypography) {
        let s = s ?? .init()
        icon = s.icon ?? defaultIcon
        iconTint = s.iconTint ?? c.iconTintPrimary
        iconSize = s.iconSize
        textColor = s.textColor ?? c.iconTintPrimary      // v5 tints its label like the glyph
        textStyle = s.textStyle ?? t.bodyRegular           // v5 Body.regular
        backgroundColor = s.backgroundColor ?? .clear
        cornerRadius = s.cornerRadius ?? 0
        strokeWidth = s.strokeWidth ?? 0
        strokeColor = s.strokeColor ?? .clear
        buttonPadding = s.buttonPadding ?? 0
    }
}

package struct ResolvedCallButtonsStyle {
    public let voice: ResolvedCallButtonStyle
    public let video: ResolvedCallButtonStyle
    public let marginBetweenButtons: CGFloat

    public init(_ s: CometChatCallButtonsStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme)
        voice = .init(s.voiceCallButtonStyle, defaultIcon: Image(systemName: "phone"),
                      colors: c, typography: theme.typography)
        video = .init(s.videoCallButtonStyle, defaultIcon: Image(systemName: "video"),
                      colors: c, typography: theme.typography)
        marginBetweenButtons = s.marginBetweenButtons ?? 8   // v5 Spacing.s2
    }
}
