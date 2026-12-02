import SwiftUI
import CometChatCore

// The audio bubbles' content styles (bubbles.md §4.4, B4): sparse, every property Optional, nested
// on `MessageBubbleStyle` so the list's incoming and outgoing styles each carry them. Two, as
// Compose has two and routes them apart (ICR `:916-937`): `AudioBubbleStyle` — Compose's
// `CometChatAudioBubbleStyle` — for the voice note and for every audio message with
// `enableMultipleAttachments` off; `AudiosBubbleStyle` — `CometChatAudiosBubbleStyle` — for the
// audio cards. Compose's names; the unset values are v5's: the classic `CometChatAudioBubble`
// (`AudioBubbleStyle.swift:58-110`) and the gallery's `AudioFileRowView`
// (`CometChatMultiAttachmentBubbles.swift:1230-1485`).

/// The voice note's content style — Compose's `CometChatAudioBubbleStyle`.
///
/// Four of Compose's properties are declared and never read — `pauseIconTint` (the pause glyph is
/// drawn in `playIconTint`), `audioWaveColor`, `subtitleTextColor`, `subtitleFont`
/// (`CometChatAudioBubble.kt:104-106`, `:206`, `:239-240`). They are copied inert, for API parity,
/// and change no pixel (android-bugs.md L142).
public struct AudioBubbleStyle: Equatable, Sendable {
    /// The play and the pause glyph. Default v5's `primary` on both sides (`AudioBubbleStyle.swift:60-63`).
    public var playIconTint: Color?
    /// Inert — Compose draws the pause glyph in `playIconTint` (L142).
    public var pauseIconTint: Color?
    /// The play button's circle. Default v5's `neutral50` incoming, `white` outgoing (`:66`, `:100`, `:106`).
    public var buttonBackgroundColor: Color?
    /// Inert (L142).
    public var audioWaveColor: Color?
    /// Inert (L142).
    public var subtitleTextColor: Color?
    /// Inert (L142).
    public var subtitleFont: Font?
    /// Waveform bars already played. Default v5's waveform tint: `primary` incoming, `white`
    /// outgoing (`:69-73`, `:107`).
    public var playedBarColor: Color?
    /// Waveform bars not yet played. Default the played colour at 50 % — Compose's split
    /// (`CometChatAudioBubbleStyle.kt:117`, `:180`); v5's GIF has one colour.
    public var unplayedBarColor: Color?
    /// The time line. Default v5's `neutral600` incoming, `white` outgoing (`:79`, `:102`, `:108`).
    public var durationTextColor: Color?
    /// Default v5's Caption1 regular (`:76`).
    public var durationFont: Font?

    public init(playIconTint: Color? = nil, pauseIconTint: Color? = nil, buttonBackgroundColor: Color? = nil,
                audioWaveColor: Color? = nil, subtitleTextColor: Color? = nil, subtitleFont: Font? = nil,
                playedBarColor: Color? = nil, unplayedBarColor: Color? = nil, durationTextColor: Color? = nil,
                durationFont: Font? = nil) {
        self.playIconTint = playIconTint; self.pauseIconTint = pauseIconTint
        self.buttonBackgroundColor = buttonBackgroundColor; self.audioWaveColor = audioWaveColor
        self.subtitleTextColor = subtitleTextColor; self.subtitleFont = subtitleFont
        self.playedBarColor = playedBarColor; self.unplayedBarColor = unplayedBarColor
        self.durationTextColor = durationTextColor; self.durationFont = durationFont
    }

    /// `self`'s values over `base`'s, field by field.
    public func merged(over base: AudioBubbleStyle?) -> AudioBubbleStyle {
        guard let base else { return self }
        return AudioBubbleStyle(
            playIconTint: playIconTint ?? base.playIconTint, pauseIconTint: pauseIconTint ?? base.pauseIconTint,
            buttonBackgroundColor: buttonBackgroundColor ?? base.buttonBackgroundColor,
            audioWaveColor: audioWaveColor ?? base.audioWaveColor,
            subtitleTextColor: subtitleTextColor ?? base.subtitleTextColor,
            subtitleFont: subtitleFont ?? base.subtitleFont,
            playedBarColor: playedBarColor ?? base.playedBarColor,
            unplayedBarColor: unplayedBarColor ?? base.unplayedBarColor,
            durationTextColor: durationTextColor ?? base.durationTextColor,
            durationFont: durationFont ?? base.durationFont)
    }
}

/// The voice note's style with every drawn value decided — the inert fields are not.
struct ResolvedAudioBubbleStyle {
    let playIconTint: Color
    let buttonBackgroundColor: Color
    let playedBarColor: Color
    let unplayedBarColor: Color
    let durationTextColor: Color
    let durationFont: Font

    /// `s` over v5's default for `alignment`. Anything but an outgoing row takes the incoming
    /// palette, as Compose's `else -> incoming()` (`CometChatAudioBubble.kt:66-69`).
    init(_ s: AudioBubbleStyle, alignment: MessageAlignment, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme)
        let out = alignment == .outgoing
        playIconTint = s.playIconTint ?? c.primary
        buttonBackgroundColor = s.buttonBackgroundColor ?? (out ? c.white : c.neutral50)
        playedBarColor = s.playedBarColor ?? (out ? c.white : c.primary)
        // Compose's defaults, independent of a custom played colour: white 50 % outgoing, primary
        // at 50 % incoming (`CometChatAudioBubbleStyle.kt:117`, `:180`).
        unplayedBarColor = s.unplayedBarColor ?? (out
            ? CometChatColorScheme.color(CometChatPalette.color(.bubbleVoiceNoteUnplayedOutgoing,
                                                               colorScheme == .dark ? .dark : .light))
            : c.primary.opacity(0.5))
        durationTextColor = s.durationTextColor ?? (out ? c.white : c.neutral600)
        durationFont = s.durationFont ?? theme.typography.caption1Regular
    }
}

/// The audio cards' content style — Compose's `CometChatAudiosBubbleStyle`.
public struct AudiosBubbleStyle: Equatable, Sendable {
    /// Each card, and the toggle, when there are two or more. Default v5's `background2` incoming,
    /// white 18 % outgoing (`CometChatMultiAttachmentBubbles.swift:1379-1380`). One audio sits flat.
    public var cardBackgroundColor: Color?
    /// Default v5's `r3` (`:1325`).
    public var cardCornerRadius: CGFloat?
    /// Between cards. Default v5's 5 (`:1177`).
    public var itemSpacing: CGFloat?
    /// The play button's circle. Default v5's `primary` incoming, `white` outgoing (`:1386`).
    public var playButtonBackgroundColor: Color?
    /// The play and pause glyphs and the spinner. Default v5's `white` incoming, `primary` outgoing (`:1387`).
    public var playIconTint: Color?
    /// The seek bar's played part. Default v5's `primary` incoming, `white` outgoing (`:1392`).
    public var seekFillColor: Color?
    /// The seek bar's track. Default v5's `neutral400` incoming, white 40 % outgoing (`:1394-1396`).
    public var seekTrackColor: Color?
    /// The seek knob. Default v5's `white` (`:1361`).
    public var seekKnobColor: Color?
    /// The seek knob's edge. Default v5's black 12 % (`:1363`).
    public var seekKnobBorderColor: Color?
    /// The file name — and a broken card's. Default v5's `textPrimary` incoming, `white` outgoing (`:1388`).
    public var titleTextColor: Color?
    /// Default v5's 14 pt semibold (`:1292`); a broken card, v5's file card name, 15 pt medium
    /// (`GalleryBubbleStyle.swift:108`).
    public var titleFont: Font?
    /// The time line. Default v5's `textSecondary` incoming, white 70 % outgoing (`:1389-1391`).
    public var durationTextColor: Color?
    /// Default v5's 11 pt regular (`:1306`).
    public var durationFont: Font?
    /// The download glyph. Default v5's `primary` incoming, `white` outgoing (`:1400`).
    public var downloadIconTint: Color?
    /// The "Show +N more" / "Show less" toggle. v5 has no audio toggle, so its file stack's: the
    /// default `textPrimary` incoming, `white` outgoing (`GalleryBubbleStyle.swift:113`).
    public var toggleTextColor: Color?
    /// Default v5's 14 pt semibold (`:112`).
    public var toggleFont: Font?
    /// The caption. Default v5's `textPrimary` incoming, `white` outgoing (`:117`).
    public var captionTextColor: Color?
    /// Default v5's 15 pt regular (`:116`).
    public var captionFont: Font?

    public init(cardBackgroundColor: Color? = nil, cardCornerRadius: CGFloat? = nil, itemSpacing: CGFloat? = nil,
                playButtonBackgroundColor: Color? = nil, playIconTint: Color? = nil, seekFillColor: Color? = nil,
                seekTrackColor: Color? = nil, seekKnobColor: Color? = nil, seekKnobBorderColor: Color? = nil,
                titleTextColor: Color? = nil, titleFont: Font? = nil, durationTextColor: Color? = nil,
                durationFont: Font? = nil, downloadIconTint: Color? = nil, toggleTextColor: Color? = nil,
                toggleFont: Font? = nil, captionTextColor: Color? = nil, captionFont: Font? = nil) {
        self.cardBackgroundColor = cardBackgroundColor; self.cardCornerRadius = cardCornerRadius
        self.itemSpacing = itemSpacing; self.playButtonBackgroundColor = playButtonBackgroundColor
        self.playIconTint = playIconTint; self.seekFillColor = seekFillColor; self.seekTrackColor = seekTrackColor
        self.seekKnobColor = seekKnobColor; self.seekKnobBorderColor = seekKnobBorderColor
        self.titleTextColor = titleTextColor; self.titleFont = titleFont
        self.durationTextColor = durationTextColor; self.durationFont = durationFont
        self.downloadIconTint = downloadIconTint; self.toggleTextColor = toggleTextColor
        self.toggleFont = toggleFont; self.captionTextColor = captionTextColor; self.captionFont = captionFont
    }

    /// `self`'s values over `base`'s, field by field.
    public func merged(over base: AudiosBubbleStyle?) -> AudiosBubbleStyle {
        guard let base else { return self }
        return AudiosBubbleStyle(
            cardBackgroundColor: cardBackgroundColor ?? base.cardBackgroundColor,
            cardCornerRadius: cardCornerRadius ?? base.cardCornerRadius,
            itemSpacing: itemSpacing ?? base.itemSpacing,
            playButtonBackgroundColor: playButtonBackgroundColor ?? base.playButtonBackgroundColor,
            playIconTint: playIconTint ?? base.playIconTint, seekFillColor: seekFillColor ?? base.seekFillColor,
            seekTrackColor: seekTrackColor ?? base.seekTrackColor, seekKnobColor: seekKnobColor ?? base.seekKnobColor,
            seekKnobBorderColor: seekKnobBorderColor ?? base.seekKnobBorderColor,
            titleTextColor: titleTextColor ?? base.titleTextColor, titleFont: titleFont ?? base.titleFont,
            durationTextColor: durationTextColor ?? base.durationTextColor,
            durationFont: durationFont ?? base.durationFont,
            downloadIconTint: downloadIconTint ?? base.downloadIconTint,
            toggleTextColor: toggleTextColor ?? base.toggleTextColor, toggleFont: toggleFont ?? base.toggleFont,
            captionTextColor: captionTextColor ?? base.captionTextColor, captionFont: captionFont ?? base.captionFont)
    }
}

/// The audio cards' style with every drawn value decided.
struct ResolvedAudiosBubbleStyle {
    let cardBackgroundColor: Color
    let cardCornerRadius: CGFloat
    let itemSpacing: CGFloat
    let playButtonBackgroundColor: Color
    let playIconTint: Color
    let seekFillColor: Color
    let seekTrackColor: Color
    let seekKnobColor: Color
    let seekKnobBorderColor: Color
    let titleTextColor: Color
    let titleFont: Font
    /// A broken card's name — `titleFont` when set, else v5's file-card name.
    let brokenTitleFont: Font
    let durationTextColor: Color
    let durationFont: Font
    let downloadIconTint: Color
    let toggleTextColor: Color
    let toggleFont: Font
    let captionTextColor: Color
    let captionFont: Font

    /// `s` over v5's default for `alignment`. Anything but an outgoing row takes the incoming
    /// palette, as Compose's `else -> incoming()` (`CometChatAudiosBubble.kt:96-99`).
    init(_ s: AudiosBubbleStyle, alignment: MessageAlignment, theme: CometChatTheme, colorScheme: ColorScheme,
         dynamicTypeSize: DynamicTypeSize) {
        let c = theme.colors(for: colorScheme)
        let out = alignment == .outgoing
        func constant(_ k: CometChatPalette.Constant) -> Color {
            CometChatColorScheme.color(CometChatPalette.color(k, colorScheme == .dark ? .dark : .light))
        }
        func literal(_ size: CGFloat, _ weight: UIFont.Weight) -> Font {
            ResolvedAttachmentTileStyle.literalFont(size: size, weight: weight, dynamicTypeSize: dynamicTypeSize)
        }
        cardBackgroundColor = s.cardBackgroundColor ?? (out ? constant(.bubbleAudioCardOutgoing) : c.background2)
        cardCornerRadius = s.cardCornerRadius ?? theme.shapes.medium        // r3
        itemSpacing = s.itemSpacing ?? 5
        playButtonBackgroundColor = s.playButtonBackgroundColor ?? (out ? c.white : c.primary)
        playIconTint = s.playIconTint ?? (out ? c.primary : c.white)
        seekFillColor = s.seekFillColor ?? (out ? c.white : c.primary)
        seekTrackColor = s.seekTrackColor ?? (out ? constant(.bubbleAudioTrackOutgoing) : c.neutral400)
        seekKnobColor = s.seekKnobColor ?? c.white
        seekKnobBorderColor = s.seekKnobBorderColor ?? constant(.bubbleAudioKnobStroke)
        titleTextColor = s.titleTextColor ?? (out ? c.white : c.textPrimary)
        titleFont = s.titleFont ?? literal(14, .semibold)
        brokenTitleFont = s.titleFont ?? literal(15, .medium)
        durationTextColor = s.durationTextColor ?? (out ? constant(.bubbleAudioTimeOutgoing) : c.textSecondary)
        durationFont = s.durationFont ?? literal(11, .regular)
        downloadIconTint = s.downloadIconTint ?? (out ? c.white : c.primary)
        toggleTextColor = s.toggleTextColor ?? (out ? c.white : c.textPrimary)
        toggleFont = s.toggleFont ?? literal(14, .semibold)
        captionTextColor = s.captionTextColor ?? (out ? c.white : c.textPrimary)
        captionFont = s.captionFont ?? literal(15, .regular)
    }
}
