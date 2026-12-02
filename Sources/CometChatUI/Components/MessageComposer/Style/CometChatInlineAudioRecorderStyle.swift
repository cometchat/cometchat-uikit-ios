import SwiftUI

// The inline audio recorder's styles — Compose's `CometChatInlineAudioRecorderStyle` and
// `CometChatInlineAudioWaveformStyle` (`chatuikit-compose …/shared/inlineaudiorecorder/
// style/`, ff3d94b42), sparse and resolved at render like every style in this module.
//
// Compose's names. Colour and type defaults are Compose's theme tokens (`:107-165` and
// the waveform's `:70-91`); the SIZES are v5's inline voice recorder
// (`Shared/Views/InlineVoiceRecorder/InlineVoiceRecorderStyle.swift`,
// `AudioWaveformView.swift`, origin/master-v5) — the sticker keyboard's rule
// (stickerkeyboard.md §5.1). The composer does not take this style: Compose hard-codes
// the default (MC:1322), so it is a parameter of `CometChatInlineAudioRecorder` only.
//
// Two of Compose's properties — `recordButtonIconColor`, `recordButtonBackgroundColor` —
// are declared and never read (android-bugs #70). They are not declared here: neither v5 nor
// the recorder on screen has such a control, the dot is `recordingIndicatorColor`
// (appearance spec §5; `scripts/composer-parity.py` records the removal).
// Compose's `border: BorderStroke?` is `borderColor` + `borderWidth` (D-30).
//
// The glyphs are v5's (`InlineVoiceRecorderStyle.swift:19-81`, appearance spec 4.13):
// `cc-recorder-delete`, `cc-recorder-pause` (recording and playback), `cc-recorder-resume`,
// `cc-send`, and SF `play.fill`. They are not style: Compose's recorder takes no icons.

/// The inline audio recorder's appearance — Compose's `CometChatInlineAudioRecorderStyle`.
public struct CometChatInlineAudioRecorderStyle: Equatable, Sendable {

    // MARK: Container

    /// Fill of the recorder row. Default `background1`.
    public var backgroundColor: Color?
    /// The row's border — Compose's `border` colour. Default `strokeLight`.
    public var borderColor: Color?
    /// Compose's `border` width; `0` removes the border (Compose: `border = null`). Default 1.
    public var borderWidth: CGFloat?
    /// The row's corner radius. Default 0 — v5's recorder has square corners inside the rounded
    /// compose box (Compose's is 8).
    public var borderRadius: CGFloat?

    // MARK: Waveform

    /// The waveform's own style; `nil` is its defaults.
    public var waveformStyle: CometChatInlineAudioWaveformStyle?

    // MARK: Duration

    /// The time label. Default `textSecondary`.
    public var durationTextColor: Color?
    /// Font of the time label; it grows with Dynamic Type up to AX1. Default `bodyRegular`.
    public var durationTextStyle: Font?

    // MARK: Recording dot

    /// The pulsing dot while recording. Default `error`.
    public var recordingIndicatorColor: Color?

    // MARK: Play / pause

    /// The play button's glyph. Default `primary` (v5).
    public var playButtonIconColor: Color?
    /// Fill behind the play button. Default clear.
    public var playButtonBackgroundColor: Color?
    /// Both pause buttons — playback and recording (CIAR:657, 746). Unset, each takes v5's
    /// default: `primary` for pause playback, `iconTintSecondary` for pause recording.
    public var pauseButtonIconColor: Color?
    /// Fill behind both pause buttons. Default clear.
    public var pauseButtonBackgroundColor: Color?

    // MARK: Delete

    /// The delete (trash) glyph. Default `iconTintSecondary`.
    public var deleteButtonIconColor: Color?
    /// Fill behind the delete button. Default clear.
    public var deleteButtonBackgroundColor: Color?

    // MARK: Send

    /// The send glyph. Default `primaryButtonIconTint` (white in both modes, v5).
    public var sendButtonIconColor: Color?
    /// The send button's circle. Default `primary`.
    public var sendButtonBackgroundColor: Color?

    // MARK: Mic / resume

    /// The resume button, and the disabled mic at 40 % (CIAR:829). Default `iconTintSecondary` (v5).
    public var micButtonIconColor: Color?
    /// Fill behind the resume button and the disabled mic. Default clear.
    public var micButtonBackgroundColor: Color?

    /// Creates a recorder style; every `nil` property takes its theme default at render.
    public init(
        backgroundColor: Color? = nil,
        borderColor: Color? = nil,
        borderWidth: CGFloat? = nil,
        borderRadius: CGFloat? = nil,
        waveformStyle: CometChatInlineAudioWaveformStyle? = nil,
        durationTextColor: Color? = nil,
        durationTextStyle: Font? = nil,
        recordingIndicatorColor: Color? = nil,
        playButtonIconColor: Color? = nil,
        playButtonBackgroundColor: Color? = nil,
        pauseButtonIconColor: Color? = nil,
        pauseButtonBackgroundColor: Color? = nil,
        deleteButtonIconColor: Color? = nil,
        deleteButtonBackgroundColor: Color? = nil,
        sendButtonIconColor: Color? = nil,
        sendButtonBackgroundColor: Color? = nil,
        micButtonIconColor: Color? = nil,
        micButtonBackgroundColor: Color? = nil
    ) {
        self.backgroundColor = backgroundColor
        self.borderColor = borderColor
        self.borderWidth = borderWidth
        self.borderRadius = borderRadius
        self.waveformStyle = waveformStyle
        self.durationTextColor = durationTextColor
        self.durationTextStyle = durationTextStyle
        self.recordingIndicatorColor = recordingIndicatorColor
        self.playButtonIconColor = playButtonIconColor
        self.playButtonBackgroundColor = playButtonBackgroundColor
        self.pauseButtonIconColor = pauseButtonIconColor
        self.pauseButtonBackgroundColor = pauseButtonBackgroundColor
        self.deleteButtonIconColor = deleteButtonIconColor
        self.deleteButtonBackgroundColor = deleteButtonBackgroundColor
        self.sendButtonIconColor = sendButtonIconColor
        self.sendButtonBackgroundColor = sendButtonBackgroundColor
        self.micButtonIconColor = micButtonIconColor
        self.micButtonBackgroundColor = micButtonBackgroundColor
    }
}

/// The recorder's waveform — Compose's `CometChatInlineAudioWaveformStyle`.
public struct CometChatInlineAudioWaveformStyle: Equatable, Sendable {
    /// Bars not yet played, and every bar at rest. Default `neutral300`.
    public var barColor: Color?
    /// Every bar while recording. Default `primary`.
    public var recordingBarColor: Color?
    /// Bars already played. Default `primary`.
    public var playingBarColor: Color?
    /// A bar's width. Default 3 — v5's bar (Compose's is 2).
    public var barWidth: CGFloat?
    /// The gap between bars. Default 2.
    public var barSpacing: CGFloat?
    /// A silent bar. Default 4.8 — v5's 15 % of its 32 pt waveform (Compose's is 2).
    public var barMinHeight: CGFloat?
    /// A full-scale bar. Default 32 — v5's full height (Compose's is 16).
    public var barMaxHeight: CGFloat?
    /// A bar's corner radius. Default 1.5 — v5's (Compose's is 1).
    public var barCornerRadius: CGFloat?
    /// How many bars. `nil` — the default — is v5's waveform, as many bars as the width
    /// holds, drawn from the leading edge; a value fixes the count and centres the bars,
    /// as Compose's does (Compose's default is 45).
    public var barCount: Int?

    /// Creates a waveform style; every `nil` property takes its default at render.
    public init(barColor: Color? = nil, recordingBarColor: Color? = nil, playingBarColor: Color? = nil,
                barWidth: CGFloat? = nil, barSpacing: CGFloat? = nil, barMinHeight: CGFloat? = nil,
                barMaxHeight: CGFloat? = nil, barCornerRadius: CGFloat? = nil, barCount: Int? = nil) {
        self.barColor = barColor
        self.recordingBarColor = recordingBarColor
        self.playingBarColor = playingBarColor
        self.barWidth = barWidth
        self.barSpacing = barSpacing
        self.barMinHeight = barMinHeight
        self.barMaxHeight = barMaxHeight
        self.barCornerRadius = barCornerRadius
        self.barCount = barCount
    }
}

// MARK: - Resolved

/// ``CometChatInlineAudioWaveformStyle`` with every default filled in from the theme.
package struct ResolvedInlineAudioWaveformStyle: Equatable, Sendable {
    /// Bars not yet played, and every bar at rest.
    public let barColor: Color
    /// Every bar while recording.
    public let recordingBarColor: Color
    /// Bars already played.
    public let playingBarColor: Color
    /// A bar's width.
    public let barWidth: CGFloat
    /// The gap between bars.
    public let barSpacing: CGFloat
    /// A silent bar's height.
    public let barMinHeight: CGFloat
    /// A full-scale bar's height.
    public let barMaxHeight: CGFloat
    /// A bar's corner radius.
    public let barCornerRadius: CGFloat
    /// `nil` fills the width (v5).
    public let barCount: Int?

    /// Resolves `s` against `theme` in `colorScheme`; a negative `barCount` becomes 0.
    public init(_ s: CometChatInlineAudioWaveformStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme)
        barColor = s.barColor ?? c.neutral300
        recordingBarColor = s.recordingBarColor ?? c.primary
        playingBarColor = s.playingBarColor ?? c.primary
        barWidth = s.barWidth ?? 3
        barSpacing = s.barSpacing ?? 2
        barMinHeight = s.barMinHeight ?? InlineAudioRecorderMetrics.waveformHeight * 0.15
        barMaxHeight = s.barMaxHeight ?? InlineAudioRecorderMetrics.waveformHeight
        barCornerRadius = s.barCornerRadius ?? 1.5
        barCount = s.barCount.map { max($0, 0) }
    }
}

/// ``CometChatInlineAudioRecorderStyle`` with every default filled in from the theme, and
/// v5's glyphs.
package struct ResolvedInlineAudioRecorderStyle: Equatable, Sendable {
    /// Fill of the recorder row.
    public let backgroundColor: Color
    /// The row's border.
    public let borderColor: Color
    /// The row's border width; `0` draws none.
    public let borderWidth: CGFloat
    /// The row's corner radius.
    public let borderRadius: CGFloat
    /// The waveform's resolved style.
    public let waveformStyle: ResolvedInlineAudioWaveformStyle
    /// The time label.
    public let durationTextColor: Color
    /// Font of the time label.
    public let durationTextStyle: Font
    /// The pulsing dot while recording.
    public let recordingIndicatorColor: Color
    /// The play button's glyph.
    public let playButtonIconColor: Color
    /// Fill behind the play button.
    public let playButtonBackgroundColor: Color
    /// The pause-playback glyph.
    public let pauseButtonIconColor: Color
    /// The pause-recording glyph — `pauseButtonIconColor` when set, else v5's `iconTintSecondary`.
    public let pauseRecordingButtonIconColor: Color
    /// Fill behind both pause buttons.
    public let pauseButtonBackgroundColor: Color
    /// The delete (trash) glyph.
    public let deleteButtonIconColor: Color
    /// Fill behind the delete button.
    public let deleteButtonBackgroundColor: Color
    /// The send glyph.
    public let sendButtonIconColor: Color
    /// The send button's circle.
    public let sendButtonBackgroundColor: Color
    /// The resume button's glyph, and the disabled mic at 40 %.
    public let micButtonIconColor: Color
    /// Fill behind the resume button and the disabled mic.
    public let micButtonBackgroundColor: Color

    // v5's glyphs (appearance spec 13.3-13.11).
    /// Delete: `cc-recorder-delete`.
    public let deleteIcon: Image
    /// Play: SF `play.fill`.
    public let playIcon: Image
    /// Pause playback: `cc-recorder-pause`.
    public let pausePlaybackIcon: Image
    /// Pause recording: `cc-recorder-pause`.
    public let pauseRecordingIcon: Image
    /// Resume recording, and the disabled mic: `cc-recorder-resume`.
    public let resumeRecordingIcon: Image
    /// Send: `cc-send`.
    public let sendIcon: Image

    /// Resolves `s` against `theme` in `colorScheme`, its `waveformStyle` included; a negative
    /// `borderWidth` becomes 0.
    public init(_ s: CometChatInlineAudioRecorderStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme)
        let t = theme.typography
        backgroundColor = s.backgroundColor ?? c.background1
        borderColor = s.borderColor ?? c.strokeLight
        borderWidth = max(s.borderWidth ?? 1, 0)
        borderRadius = s.borderRadius ?? 0
        waveformStyle = ResolvedInlineAudioWaveformStyle(s.waveformStyle ?? .init(), theme: theme,
                                                         colorScheme: colorScheme)
        durationTextColor = s.durationTextColor ?? c.textSecondary
        durationTextStyle = s.durationTextStyle ?? t.bodyRegular
        recordingIndicatorColor = s.recordingIndicatorColor ?? c.error
        // v5's tints (InlineVoiceRecorderStyle.swift:26-81, appearance spec 13.5-13.11).
        playButtonIconColor = s.playButtonIconColor ?? c.primary
        playButtonBackgroundColor = s.playButtonBackgroundColor ?? .clear
        pauseButtonIconColor = s.pauseButtonIconColor ?? c.primary
        pauseRecordingButtonIconColor = s.pauseButtonIconColor ?? c.iconTintSecondary
        pauseButtonBackgroundColor = s.pauseButtonBackgroundColor ?? .clear
        deleteButtonIconColor = s.deleteButtonIconColor ?? c.iconTintSecondary
        deleteButtonBackgroundColor = s.deleteButtonBackgroundColor ?? .clear
        sendButtonIconColor = s.sendButtonIconColor ?? c.primaryButtonIconTint
        sendButtonBackgroundColor = s.sendButtonBackgroundColor ?? c.primary
        micButtonIconColor = s.micButtonIconColor ?? c.iconTintSecondary
        micButtonBackgroundColor = s.micButtonBackgroundColor ?? .clear
        deleteIcon = Image(CometChatAsset.recorderDelete)
        playIcon = Image(systemName: "play.fill")
        pausePlaybackIcon = Image(CometChatAsset.recorderPause)
        pauseRecordingIcon = Image(CometChatAsset.recorderPause)
        resumeRecordingIcon = Image(CometChatAsset.recorderResume)
        sendIcon = Image(CometChatAsset.send)
    }
}

// MARK: - The `.singleLine` composer's shapes (ENG-57725)

/// The surfaces and send glyph of the recorder's three `.singleLine` shapes — the composer's
/// own shapes, with what the recorder's style **set** ahead of them. Unset, each is what the
/// composer draws for its other shapes (R3): Liquid Glass on iOS 26 unless Reduce Transparency,
/// else the theme's `background1` in a `strokeDefault` hairline; and the composer's
/// `backgroundColor`, `strokeColor` / `strokeWidth` and `cornerRadius` reach them as they
/// reach every shape.
struct InlineAudioRecorderShapes: Equatable {
    /// The bin circle: the shapes' surface (the `+` circle's). `deleteButtonBackgroundColor`,
    /// set, fills it instead of the glass.
    var bin: ComposerSurface<Color>
    /// The recorder capsule: the shapes' surface, fully round. The recorder's `backgroundColor`
    /// fills it instead of the glass; `borderColor`, `borderWidth` and `borderRadius` set its
    /// outline and corner.
    var capsule: ComposerSurface<Color>
    /// The send circle: the composer's active ``ComposerSendCircle`` — solid
    /// `sendButtonActiveBackgroundColor`, never glass. `sendButtonBackgroundColor`, set, fills it.
    var send: ComposerSurface<Color>
    /// The composer's send glyph (`sendButtonActiveIcon`, else v5's `cc-send`).
    var sendIcon: Image
    /// The composer's send tint (`sendButtonIconTint`, else white); the recorder's
    /// `sendButtonIconColor`, set, instead.
    var sendIconTint: Color

    /// Resolves the shapes from the recorder's sparse `style` and the composer's resolved style —
    /// on the main actor, where the send circle's surface (a view's) is resolved.
    @MainActor
    init(_ style: CometChatInlineAudioRecorderStyle, composer: ResolvedComposerStyle, displayScale: CGFloat) {
        let shapes = composer.surface(.attachment, displayScale: displayScale)
        bin = shapes
        if let fill = style.deleteButtonBackgroundColor {
            bin.fill = fill
            bin.isGlass = false
        }
        capsule = shapes
        if let fill = style.backgroundColor {
            capsule.fill = fill
            capsule.isGlass = false
        }
        if let color = style.borderColor { capsule.strokeColor = color }
        if let width = style.borderWidth { capsule.strokeWidth = max(width, 0) }
        if let radius = style.borderRadius { capsule.cornerRadius = radius }
        send = ComposerSendCircle<EmptyView>.surface(.active, isAgentChat: false, style: composer,
                                                     displayScale: displayScale)
        if let fill = style.sendButtonBackgroundColor { send.fill = fill }
        sendIcon = composer.shapeSendActiveIcon
        sendIconTint = style.sendButtonIconColor ?? composer.shapeSendIconTint
    }
}

/// v5's recorder geometry (`CometChatInlineVoiceRecorder.swift:26-83, 206-207`;
/// `CometChatCompactMessageComposer.swift:1257`). Not style — Compose's sizes are fixed
/// in its layout too (CIAR:369, 393-396, 576, 849).
enum InlineAudioRecorderMetrics {
    /// The panel's height (v5 pins 56) — `.multiLine` and the standalone recorder.
    static let rowHeight: CGFloat = 56

    // The `.singleLine` composer's three shapes (ENG-57725) — its row's sizes.
    /// The recorder capsule's resting height — the input capsule's.
    static let singleLineHeight: CGFloat = ComposerMetrics.inputMinHeight
    /// The bin circle — the composer's circles.
    static let singleLineButtonSize: CGFloat = ComposerMetrics.circleSize
    /// The send circle — the composer's.
    static let singleLineSendSize: CGFloat = ComposerMetrics.circleSize
    /// The recorder capsule's leading and trailing inset — the input capsule's.
    static let singleLineInset: CGFloat = ComposerMetrics.inputLeadingInset

    /// Leading and trailing inset.
    static let horizontalInset: CGFloat = 12
    /// Between controls (`Spacing.s2`).
    static let spacing: CGFloat = 8
    /// The delete, play/pause and pause/resume buttons.
    static let buttonSize: CGFloat = 32
    /// The SF `play.fill` glyph's box — the mark inside v5's 24 pt assets, which draw at
    /// their natural size.
    static let glyphSize: CGFloat = 18
    /// The send button, a circle.
    static let sendButtonSize: CGFloat = 36
    /// The recording dot.
    static let indicatorSize: CGFloat = 10
    /// The waveform's height.
    static let waveformHeight: CGFloat = 32
    /// The duration's width — Compose's fixed 48 (CIAR:496), a minimum here so the time
    /// is never clipped at large Dynamic Type (D-34).
    static let durationMinWidth: CGFloat = 48
    /// The slide-out on send or delete (CIAR:301-319).
    static let dismissDuration: Double = 0.25
    static let dismissDistance: CGFloat = 500
}
