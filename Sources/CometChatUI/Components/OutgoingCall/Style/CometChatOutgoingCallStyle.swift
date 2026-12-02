import SwiftUI

/// Sparse overrides for the outgoing-call screen, resolved at render. The properties are
/// Compose's `CometChatOutgoingCallStyle` (COS:38-57); the defaults are **iOS v5's**
/// `OutgoingCallStyle` (cited `V5OCS:`), which the Kit's look follows (gaps.md CX12).
public struct CometChatOutgoingCallStyle: Equatable, Sendable {
    // Container
    public var backgroundColor: Color?
    public var cornerRadius: CGFloat?
    public var strokeWidth: CGFloat?
    public var strokeColor: Color?
    // The callee's name
    public var titleColor: Color?
    public var titleFont: Font?
    // The status line — "Calling…", "Ringing…"
    public var subtitleColor: Color?
    public var subtitleFont: Font?
    // The end button
    public var endCallIcon: Image?
    public var endCallIconTint: Color?
    public var endCallButtonBackgroundColor: Color?
    public var avatarStyle: AvatarStyle?

    public init(backgroundColor: Color? = nil, cornerRadius: CGFloat? = nil,
                strokeWidth: CGFloat? = nil, strokeColor: Color? = nil,
                titleColor: Color? = nil, titleFont: Font? = nil,
                subtitleColor: Color? = nil, subtitleFont: Font? = nil,
                endCallIcon: Image? = nil, endCallIconTint: Color? = nil,
                endCallButtonBackgroundColor: Color? = nil, avatarStyle: AvatarStyle? = nil) {
        self.backgroundColor = backgroundColor; self.cornerRadius = cornerRadius
        self.strokeWidth = strokeWidth; self.strokeColor = strokeColor
        self.titleColor = titleColor; self.titleFont = titleFont
        self.subtitleColor = subtitleColor; self.subtitleFont = subtitleFont
        self.endCallIcon = endCallIcon; self.endCallIconTint = endCallIconTint
        self.endCallButtonBackgroundColor = endCallButtonBackgroundColor
        self.avatarStyle = avatarStyle
    }
}

package struct ResolvedOutgoingCallStyle {
    public let backgroundColor: Color
    public let cornerRadius: CGFloat, strokeWidth: CGFloat, strokeColor: Color
    public let titleColor: Color, titleFont: Font
    public let subtitleColor: Color, subtitleFont: Font
    public let endCallIcon: Image, endCallIconIsSymbol: Bool
    public let endCallIconTint: Color, endCallButtonBackgroundColor: Color
    public let avatarSize: CGFloat, avatarBackground: Color, avatarTextColor: Color, avatarFont: Font

    public init(_ s: CometChatOutgoingCallStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme); let t = theme.typography
        backgroundColor = s.backgroundColor ?? c.background3                        // V5OCS:11
        cornerRadius = s.cornerRadius ?? 0                                          // V5OCS:14
        strokeWidth = s.strokeWidth ?? 0                                            // V5OCS:13
        strokeColor = s.strokeColor ?? .clear                                       // V5OCS:12
        titleColor = s.titleColor ?? c.textPrimary                                  // V5OCS:15
        titleFont = s.titleFont ?? t.heading1Bold                                   // V5OCS:16 — 24 bold
        subtitleColor = s.subtitleColor ?? c.textSecondary                          // V5OCS:17
        subtitleFont = s.subtitleFont ?? t.bodyRegular                              // V5OCS:18 — 14 regular
        endCallIcon = s.endCallIcon ?? Image(systemName: "phone.down.fill")         // V5OCS:21
        endCallIconIsSymbol = s.endCallIcon == nil
        endCallIconTint = s.endCallIconTint ?? c.white                              // V5OCS:20
        endCallButtonBackgroundColor = s.endCallButtonBackgroundColor ?? c.error    // V5OCS:19
        let a = s.avatarStyle ?? .init()
        avatarSize = a.size ?? 120                                                  // V5OC:24
        avatarBackground = a.backgroundColor ?? c.extendedPrimary500
        avatarTextColor = a.textColor ?? c.white
        avatarFont = a.font ?? t.heading2Bold                                       // v5 `AvatarStyle.swift`:21
    }
}
