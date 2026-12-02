import SwiftUI
import CometChatCore

// The meeting bubble's content style (bubbles.md §4.9, B4): sparse, nested on `MessageBubbleStyle`
// as `meetCallBubbleStyle`, so the list's incoming and outgoing styles each carry one — Compose's
// `CometChatMessageBubbleStyle.meetCallBubbleStyle` (`CometChatMessageBubbleStyle.kt:109`). Android's
// names (`style/CometChatMeetCallBubbleStyle.kt:57-67`, a `TextStyle` as a `Font`); v5's values
// (`CallBubbleStyle.swift:28-80`). The container — background, corner, border — is the row's.

public struct MeetCallBubbleStyle: Equatable, Sendable {
    /// The glyph. Default v5's `iconColorHighlight` (`CallBubbleStyle.swift:42-45`).
    public var callIconTint: Color?
    /// The 40 pt circle behind the glyph. Default v5's `white` (`:49`).
    public var iconBackgroundColor: Color?
    /// Default v5's `neutral900` incoming, `white` outgoing (`:65`, `:74`).
    public var titleTextColor: Color?
    /// Default v5's Body medium (`:28`).
    public var titleTextFont: Font?
    /// The date. Default v5's `neutral600` incoming, `white` outgoing (`:66`, `:75`); the pinned /
    /// saved glyphs take it too (`CometChatMeetCallBubble.kt:260`, `:268`).
    public var subtitleTextColor: Color?
    /// Default v5's Caption1 regular (`:30`).
    public var subtitleTextFont: Font?
    /// The 1 pt line above Join. Default v5's `borderColorDark` incoming, white 30 % outgoing
    /// (`:72`, `:79`).
    public var separatorColor: Color?
    /// Default v5's `textColorHighlight` incoming, `white` outgoing (`:34-37`, `:76`).
    public var joinButtonTextColor: Color?
    /// Default v5's Button medium (`:39`).
    public var joinButtonTextFont: Font?

    public init(callIconTint: Color? = nil, iconBackgroundColor: Color? = nil, titleTextColor: Color? = nil,
                titleTextFont: Font? = nil, subtitleTextColor: Color? = nil, subtitleTextFont: Font? = nil,
                separatorColor: Color? = nil, joinButtonTextColor: Color? = nil, joinButtonTextFont: Font? = nil) {
        self.callIconTint = callIconTint; self.iconBackgroundColor = iconBackgroundColor
        self.titleTextColor = titleTextColor; self.titleTextFont = titleTextFont
        self.subtitleTextColor = subtitleTextColor; self.subtitleTextFont = subtitleTextFont
        self.separatorColor = separatorColor
        self.joinButtonTextColor = joinButtonTextColor; self.joinButtonTextFont = joinButtonTextFont
    }

    /// `self`'s values over `base`'s, field by field.
    public func merged(over base: MeetCallBubbleStyle?) -> MeetCallBubbleStyle {
        guard let base else { return self }
        return MeetCallBubbleStyle(
            callIconTint: callIconTint ?? base.callIconTint,
            iconBackgroundColor: iconBackgroundColor ?? base.iconBackgroundColor,
            titleTextColor: titleTextColor ?? base.titleTextColor, titleTextFont: titleTextFont ?? base.titleTextFont,
            subtitleTextColor: subtitleTextColor ?? base.subtitleTextColor,
            subtitleTextFont: subtitleTextFont ?? base.subtitleTextFont,
            separatorColor: separatorColor ?? base.separatorColor,
            joinButtonTextColor: joinButtonTextColor ?? base.joinButtonTextColor,
            joinButtonTextFont: joinButtonTextFont ?? base.joinButtonTextFont)
    }
}

/// The meeting bubble's style with every value decided, for one side.
package struct ResolvedMeetCallBubbleStyle: Equatable {
    public let callIconTint: Color
    public let iconBackgroundColor: Color
    public let titleTextColor: Color
    public let titleTextFont: Font
    public let subtitleTextColor: Color
    public let subtitleTextFont: Font
    public let separatorColor: Color
    public let joinButtonTextColor: Color
    public let joinButtonTextFont: Font

    /// v5's `CallBubbleStyle(styleType:)` (`CallBubbleStyle.swift:62-81`). A centred row has no v5
    /// style — a meeting is never centred by default (`MessageAlignment.of`) — and takes the
    /// incoming values.
    public init(_ s: MeetCallBubbleStyle, alignment: MessageAlignment, theme: CometChatTheme,
                colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme), t = theme.typography
        let outgoing = alignment == .outgoing
        callIconTint = s.callIconTint ?? c.iconTintHighlight
        iconBackgroundColor = s.iconBackgroundColor ?? c.white
        titleTextColor = s.titleTextColor ?? (outgoing ? c.white : c.neutral900)
        titleTextFont = s.titleTextFont ?? t.bodyMedium
        subtitleTextColor = s.subtitleTextColor ?? (outgoing ? c.white : c.neutral600)
        subtitleTextFont = s.subtitleTextFont ?? t.caption1Regular
        separatorColor = s.separatorColor ?? (outgoing
            ? CometChatColorScheme.color(CometChatPalette.color(.bubbleMeetingSeparatorOutgoing,
                                                                colorScheme == .dark ? .dark : .light))
            : c.strokeDark)
        joinButtonTextColor = s.joinButtonTextColor ?? (outgoing ? c.white : c.textHighlight)
        joinButtonTextFont = s.joinButtonTextFont ?? t.buttonMedium
    }
}
