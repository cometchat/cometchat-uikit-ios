import SwiftUI

// The bubble container's style — the second tier of the three-tier chain (plan §5 rule 5):
// a factory's own style, then the explicit incoming / outgoing / action style, then the
// alignment default. Sparse: every property Optional, resolved at render (CometChatUI.md §3).
// Per-kind content styles (text colour, image corner…) belong to each factory (bubbles.md).

public struct MessageBubbleStyle: Equatable, Sendable {
    public var backgroundColor: Color?
    public var cornerRadius: CGFloat?
    public var borderColor: Color?
    public var borderWidth: CGFloat?
    /// The sender name above an incoming bubble in a group.
    public var senderNameTextColor: Color?
    public var senderNameFont: Font?
    /// The time on the status line.
    public var timeTextColor: Color?
    public var timeFont: Font?
    /// The text the default content draws; the text factory takes it as its default.
    public var textColor: Color?
    public var textFont: Font?
    /// The text bubble's content style for this side (bubbles.md §4.1) — Compose's
    /// `CometChatMessageBubbleStyle.textBubbleStyle`.
    public var textBubbleStyle: TextBubbleStyle?
    /// The tombstone's content style for this side (bubbles.md §4.6) — Compose's
    /// `CometChatMessageBubbleStyle.deleteBubbleStyle`.
    public var deleteBubbleStyle: DeleteBubbleStyle?
    /// The call row's content style (bubbles.md §4.8) — read on the centred tier, Compose's
    /// `callActionBubbleStyle`.
    public var callActionBubbleStyle: CallActionBubbleStyle?
    /// The image bubble's content style for this side (bubbles.md §4.2) — Compose's
    /// `imagesBubbleStyle` / `imageBubbleStyle`, one style for both layouts (B3).
    public var imageBubbleStyle: ImageBubbleStyle?
    /// The video bubble's content style for this side (bubbles.md §4.3) — Compose's
    /// `videosBubbleStyle` / `videoBubbleStyle`.
    public var videoBubbleStyle: VideoBubbleStyle?
    /// The file bubble's content style for this side (bubbles.md §4.5) — Compose's
    /// `filesBubbleStyle` / `fileBubbleStyle`, one style for both layouts (B3).
    public var fileBubbleStyle: FileBubbleStyle?
    /// The moderation warning's style — Compose's `CometChatMessageBubbleStyle.moderationViewStyle`.
    /// Accepted and **inert**, as Compose's: its default bottom view never reads it and draws its
    /// fixed colours (`InternalContentRenderer.kt:2098-2116`; android-bugs.md L111).
    public var moderationViewStyle: ModerationViewStyle?
    /// The voice note's content style for this side, and every audio message's with
    /// `enableMultipleAttachments` off (bubbles.md §4.4) — Compose's `audioBubbleStyle`.
    public var audioBubbleStyle: AudioBubbleStyle?
    /// The audio cards' content style for this side (bubbles.md §4.4) — Compose's `audiosBubbleStyle`.
    public var audiosBubbleStyle: AudiosBubbleStyle?
    /// The meeting bubble's content style for this side (bubbles.md §4.9) — Compose's
    /// `meetCallBubbleStyle`.
    public var meetCallBubbleStyle: MeetCallBubbleStyle?
    /// The poll bubble's content style for this side (bubbles.md §4.11) — Compose's `pollBubbleStyle`.
    public var pollBubbleStyle: PollBubbleStyle?
    /// The collaborative bubble's content style for this side (bubbles.md §4.12) — Compose's
    /// `collaborativeBubbleStyle`, one for documents and whiteboards.
    public var collaborativeBubbleStyle: CollaborativeBubbleStyle?
    /// The AI assistant bubble's style — Compose's `CometChatMessageBubbleStyle.aiAssistantBubbleStyle`
    /// (`:97`). Accepted and **inert**, as Compose's: its renderer drops it and draws every reply with
    /// the default incoming style (bubbles.md §4.15; android-bugs.md L13). It is not carried into
    /// ``ResolvedMessageBubbleStyle``, so nothing downstream can read it.
    public var aiAssistantBubbleStyle: AIAssistantBubbleStyle?

    public init(backgroundColor: Color? = nil, cornerRadius: CGFloat? = nil,
                borderColor: Color? = nil, borderWidth: CGFloat? = nil,
                senderNameTextColor: Color? = nil, senderNameFont: Font? = nil,
                timeTextColor: Color? = nil, timeFont: Font? = nil,
                textColor: Color? = nil, textFont: Font? = nil) {
        self.backgroundColor = backgroundColor; self.cornerRadius = cornerRadius
        self.borderColor = borderColor; self.borderWidth = borderWidth
        self.senderNameTextColor = senderNameTextColor; self.senderNameFont = senderNameFont
        self.timeTextColor = timeTextColor; self.timeFont = timeFont
        self.textColor = textColor; self.textFont = textFont
    }
}

/// A bubble container's style with every value decided.
public struct ResolvedMessageBubbleStyle: Equatable {
    public let backgroundColor: Color
    public let cornerRadius: CGFloat
    public let borderColor: Color
    public let borderWidth: CGFloat
    public let senderNameTextColor: Color
    public let senderNameFont: Font
    public let timeTextColor: Color
    public let timeFont: Font
    public let textColor: Color
    public let textFont: Font
    /// The text bubble's sparse content style, passed through for the text factory to resolve.
    public internal(set) var textBubbleStyle: TextBubbleStyle?
    /// The tombstone's sparse content style, passed through for the tombstone to resolve.
    public internal(set) var deleteBubbleStyle: DeleteBubbleStyle?
    /// The call row's sparse content style, passed through for the call factory to resolve.
    public internal(set) var callActionBubbleStyle: CallActionBubbleStyle?
    /// The media bubbles' sparse content styles, passed through for them to resolve.
    public internal(set) var imageBubbleStyle: ImageBubbleStyle?
    public internal(set) var videoBubbleStyle: VideoBubbleStyle?
    /// The file bubble's sparse content style, passed through for the file factory to resolve.
    public internal(set) var fileBubbleStyle: FileBubbleStyle?
    /// The audio bubbles' sparse content styles, passed through for the audio factories to resolve.
    public internal(set) var audioBubbleStyle: AudioBubbleStyle?
    public internal(set) var audiosBubbleStyle: AudiosBubbleStyle?
    /// The poll bubble's sparse content style, passed through for the poll factory to resolve.
    public internal(set) var pollBubbleStyle: PollBubbleStyle?
    /// A fill behind the status line's time, receipt and indicators — only a sticker's, v5's black
    /// 60 % pill (bubbles.md §4.10; `MessageUtils.swift:80-88`); `nil` everywhere else.
    public internal(set) var timePillBackground: Color?
    /// The pill's corner — v5's `r2` (`MessageUtils.swift:85`).
    public internal(set) var timePillCornerRadius: CGFloat = 0
    /// The meeting bubble's sparse content style, passed through for it to resolve.
    public internal(set) var meetCallBubbleStyle: MeetCallBubbleStyle?
    /// The collaborative bubble's sparse content style, passed through for it to resolve.
    public internal(set) var collaborativeBubbleStyle: CollaborativeBubbleStyle?

    /// Every value given — the merge of a factory's style over the list's.
    public init(backgroundColor: Color, cornerRadius: CGFloat, borderColor: Color, borderWidth: CGFloat,
                senderNameTextColor: Color, senderNameFont: Font, timeTextColor: Color, timeFont: Font,
                textColor: Color, textFont: Font) {
        self.backgroundColor = backgroundColor; self.cornerRadius = cornerRadius
        self.borderColor = borderColor; self.borderWidth = borderWidth
        self.senderNameTextColor = senderNameTextColor; self.senderNameFont = senderNameFont
        self.timeTextColor = timeTextColor; self.timeFont = timeFont
        self.textColor = textColor; self.textFont = textFont
    }

    /// v5's defaults per alignment (bubbles.md §3): incoming `neutral300` with `neutral600`
    /// time; outgoing `primary` with `white` text and time; corner `r3` (12). Centred rows
    /// take v5's action style: `background2` with a 1 pt `strokeDefault` border, corner 11,
    /// `textSecondary` text (`GroupActionBubbleStyle.swift:17-35`, `CometChatMessageBubble.swift:474-488`).
    public init(_ s: MessageBubbleStyle, alignment: MessageAlignment, theme: CometChatTheme,
                colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme), t = theme.typography
        switch alignment {
        case .outgoing:
            backgroundColor = s.backgroundColor ?? c.primary
            cornerRadius = s.cornerRadius ?? theme.shapes.medium
            borderColor = s.borderColor ?? .clear
            borderWidth = s.borderWidth ?? 0
            timeTextColor = s.timeTextColor ?? c.white
            textColor = s.textColor ?? c.white
        case .incoming:
            backgroundColor = s.backgroundColor ?? c.neutral300
            cornerRadius = s.cornerRadius ?? theme.shapes.medium
            borderColor = s.borderColor ?? .clear
            borderWidth = s.borderWidth ?? 0
            timeTextColor = s.timeTextColor ?? c.neutral600
            textColor = s.textColor ?? c.neutral900
        case .centred:
            backgroundColor = s.backgroundColor ?? c.background2
            cornerRadius = s.cornerRadius ?? 11          // v5 action bubble corner
            borderColor = s.borderColor ?? c.strokeDefault
            borderWidth = s.borderWidth ?? 1
            timeTextColor = s.timeTextColor ?? c.textSecondary
            textColor = s.textColor ?? c.textSecondary
        }
        senderNameTextColor = s.senderNameTextColor ?? c.primary
        senderNameFont = s.senderNameFont ?? t.caption1Medium
        timeFont = s.timeFont ?? t.caption2Regular
        // v5: body text in bubbles, Caption1 regular in group-action and call rows
        // (`GroupActionBubbleStyle.swift:32`, `CallActionBubbleStyle.swift:27`).
        textFont = s.textFont ?? (alignment == .centred ? t.caption1Regular : t.bodyRegular)
        textBubbleStyle = s.textBubbleStyle
        deleteBubbleStyle = s.deleteBubbleStyle
        callActionBubbleStyle = s.callActionBubbleStyle
        imageBubbleStyle = s.imageBubbleStyle
        videoBubbleStyle = s.videoBubbleStyle
        fileBubbleStyle = s.fileBubbleStyle
        audioBubbleStyle = s.audioBubbleStyle
        audiosBubbleStyle = s.audiosBubbleStyle
        meetCallBubbleStyle = s.meetCallBubbleStyle
        pollBubbleStyle = s.pollBubbleStyle
        collaborativeBubbleStyle = s.collaborativeBubbleStyle
    }
}
