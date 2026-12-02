import SwiftUI

// Sparse overrides resolved at render (plan §6.3): every property Optional, so a
// style carries only deliberate changes and theme changes still flow through
// everything it didn't touch.
//
// Compose's 25 properties. Every one is applied, as the UIKit header applies them
// (ENG-57382 §6) — except `popupMenuStyle`, which stays inert because the menu is a
// system `Menu`.
//
// The header draws three separate elements — the back circle, the identity pill and
// the trailing pill (ENG-57382 §3) — and `backgroundColor`, `strokeColor`,
// `strokeWidth` and `cornerRadius` apply to **each element on its own**.

public struct CometChatMessageHeaderStyle: Equatable, Sendable {
    // Elements — the back circle, the identity pill and the trailing pill, each on its own
    /// Fills every element. Set, it applies on every iOS version and replaces Liquid Glass
    /// on iOS 26; `nil` is glass on iOS 26 and the theme's `background1` on iOS 18–25.
    public var backgroundColor: Color?
    /// The colour of each element's outline. `nil` is the theme's `strokeLight`.
    public var strokeColor: Color?
    /// The width of each element's outline. `nil` keeps the opaque elements' one-pixel edge
    /// (none on glass); `0` draws no outline; above zero, that width on every element, glass
    /// included.
    public var strokeWidth: CGFloat?
    /// Each element's corner radius. `nil` is fully round — a circle or a capsule; `0` is
    /// square.
    public var cornerRadius: CGFloat?
    // Text
    public var titleTextColor: Color?
    public var titleTextStyle: Font?
    public var subtitleTextColor: Color?
    public var subtitleTextStyle: Font?
    public var typingIndicatorTextColor: Color?
    public var typingIndicatorTextStyle: Font?
    // Controls
    public var backIcon: Image?
    public var backIconTint: Color?
    public var menuIcon: Image?
    public var menuIconTint: Color?
    public var newChatIcon: Image?
    public var newChatIconTint: Color?
    public var chatHistoryIcon: Image?
    public var chatHistoryIconTint: Color?
    /// The video call button's glyph.
    public var videoCallIcon: Image?
    public var videoCallIconTint: Color?
    /// The voice call button's glyph.
    public var voiceCallIcon: Image?
    public var voiceCallIconTint: Color?
    // Nested
    public var avatarStyle: AvatarStyle?
    public var statusIndicatorStyle: StatusIndicatorStyle?
    /// Declared, not applied — the menu is a system `Menu`.
    public var popupMenuStyle: PopupMenuStyle?

    public init() {}
}

// MARK: - Resolution

/// Resolved once per body so call sites never repeat `??` chains. Only what the
/// header actually draws is resolved — `popupMenuStyle` has no field here, which is
/// what keeps it inert.
package struct ResolvedMessageHeaderStyle {
    /// The row layout's bar colour (the call log details screen); the elements use `elementFill`.
    public let backgroundColor: Color
    public let titleTextColor: Color
    public let titleTextStyle: Font
    public let subtitleTextColor: Color
    public let subtitleTextStyle: Font
    public let typingIndicatorTextColor: Color
    public let typingIndicatorTextStyle: Font
    public let backIcon: Image?
    public let backIconTint: Color
    public let menuIcon: Image
    public let menuIconTint: Color
    public let newChatIcon: Image
    public let newChatIconTint: Color
    public let chatHistoryIcon: Image
    public let chatHistoryIconTint: Color
    // Avatar — 32pt inside the identity pill (ENG-57382 §3), v5's 40pt in the row layout
    public let avatarSize: CGFloat
    public let avatarBackground: Color
    public let avatarTextColor: Color
    public let avatarFont: Font
    // Group badge — v5's 13pt disc with a 2pt ring
    public let badgeSize: CGFloat
    public let badgeRingWidth: CGFloat
    public let badgeRingColor: Color
    public let privateBadgeColor: Color
    public let passwordBadgeColor: Color
    public let badgeGlyphTint: Color
    public let privateGroupIcon: Image?
    public let protectedGroupIcon: Image?
    // Elements — the back circle, the identity pill and the trailing pill (ENG-57382 §4)
    /// Whether each element is Liquid Glass: `GlassRendering`'s answer, and only while
    /// `backgroundColor` is unset — a set colour replaces the glass.
    public let elementIsMaterial: Bool
    /// What an opaque element is filled with: `backgroundColor`, else `background1`.
    public let elementFill: Color
    public let elementStrokeColor: Color
    /// `0` draws no outline.
    public let elementStrokeWidth: CGFloat
    /// `nil` is fully round.
    public let elementCornerRadius: CGFloat?
    /// Whether the row layout's bar is Liquid Glass — `GlassRendering`'s answer, so on
    /// iOS 18–25 it is `false` whatever the render path says.
    public let chromeBackgroundIsMaterial: Bool

    /// - Parameters:
    ///   - displayScale: the screen's scale; the default outline is one pixel wide.
    ///   - rowLayout: the call log details screen's one-row layout (v5's 40pt avatar).
    public init(_ s: CometChatMessageHeaderStyle, theme: CometChatTheme, colorScheme: ColorScheme,
                renderPath: RenderPath, reduceTransparency: Bool = false,
                displayScale: CGFloat = 1, rowLayout: Bool = false) {
        let c = theme.colors(for: colorScheme)
        let t = theme.typography
        backgroundColor = s.backgroundColor ?? c.background1
        titleTextColor = s.titleTextColor ?? c.textPrimary
        titleTextStyle = s.titleTextStyle ?? t.heading4Bold          // v5 Heading4.bold
        subtitleTextColor = s.subtitleTextColor ?? c.textSecondary
        subtitleTextStyle = s.subtitleTextStyle ?? t.caption1Regular  // v5 Caption1.regular
        typingIndicatorTextColor = s.typingIndicatorTextColor ?? c.textHighlight
        typingIndicatorTextStyle = s.typingIndicatorTextStyle ?? t.caption1Regular
        backIcon = s.backIcon
        backIconTint = s.backIconTint ?? c.iconTintPrimary
        menuIcon = s.menuIcon ?? Image(systemName: "ellipsis")
        menuIconTint = s.menuIconTint ?? c.iconTintPrimary
        newChatIcon = s.newChatIcon ?? Image(systemName: "square.and.pencil")
        newChatIconTint = s.newChatIconTint ?? c.iconTintPrimary
        chatHistoryIcon = s.chatHistoryIcon ?? Image(systemName: "clock.arrow.circlepath")
        chatHistoryIconTint = s.chatHistoryIconTint ?? c.iconTintPrimary
        let a = s.avatarStyle ?? .init()
        avatarSize = a.size ?? (rowLayout ? MessageHeaderMetrics.Row.avatarSize : MessageHeaderMetrics.avatarSize)
        avatarBackground = a.backgroundColor ?? c.avatarFallbackBackground  // v5 `CometChatMessageHeader.avatarStyle`
        avatarTextColor = a.textColor ?? c.avatarFallbackText
        // The initials keep v5's 1:2 ratio to the disc: heading2 (20pt) in the row's 40pt avatar,
        // heading4 (16pt) in the identity pill's 32pt one, so they never spill past its edge.
        avatarFont = a.font ?? (rowLayout ? t.heading2Bold : t.heading4Bold)
        let b = s.statusIndicatorStyle ?? .init()
        badgeSize = b.size ?? 13
        badgeRingWidth = b.strokeWidth ?? 2
        badgeRingColor = b.strokeColor ?? c.background1
        privateBadgeColor = b.backgroundColor ?? c.success
        passwordBadgeColor = b.backgroundColor ?? c.warning
        badgeGlyphTint = c.background1
        privateGroupIcon = b.privateGroupIcon
        protectedGroupIcon = b.protectedGroupIcon
        let material = GlassRendering.isMaterial(renderPath: renderPath, reduceTransparency: reduceTransparency)
        chromeBackgroundIsMaterial = material
        elementIsMaterial = material && s.backgroundColor == nil
        elementFill = s.backgroundColor ?? c.background1
        elementStrokeColor = s.strokeColor ?? c.strokeLight
        // Unset, the opaque elements keep a one-pixel edge and glass has none; a set width is
        // that width, `0` included — the UIKit header's `borderWidth`, as the composer reads it.
        elementStrokeWidth = s.strokeWidth.map { max(0, $0) } ?? (elementIsMaterial ? 0 : 1 / max(displayScale, 1))
        elementCornerRadius = s.cornerRadius.map { max(0, $0) }
    }
}

extension CometChatMessageHeaderStyle {
    /// The header's four call-icon properties laid over the call buttons' own style, as the
    /// UIKit header applies them to its buttons (ENG-57382 §6). Unset ones leave `base` alone.
    package func applyingCallIcons(to base: CometChatCallButtonsStyle) -> CometChatCallButtonsStyle {
        var out = base
        var voice = out.voiceCallButtonStyle ?? .init()
        var video = out.videoCallButtonStyle ?? .init()
        if let voiceCallIcon { voice.icon = voiceCallIcon }
        if let voiceCallIconTint { voice.iconTint = voiceCallIconTint }
        if let videoCallIcon { video.icon = videoCallIcon }
        if let videoCallIconTint { video.iconTint = videoCallIconTint }
        out.voiceCallButtonStyle = voice
        out.videoCallButtonStyle = video
        return out
    }
}
