import SwiftUI
import CometChatCore

// The audio and voice-note bubbles, singular and plural (bubbles.md §4.4, B3, B7). Behaviour is
// Compose's at ff3d94b42 — the audio cards `CometChatAudiosBubble`, the voice note
// `CometChatVoiceNoteBubble` over `CometChatAudioBubble`, and `CometChatAudioBubble` for every audio
// message with `enableMultipleAttachments` off, routed by ICR `:901-944`; the rules are Core's
// `AudioBubbleContent`. The look is v5's — the classic `CometChatAudioBubble`
// (`Audio Bubble/CometChatAudioBubble.swift:117-164`, 240 wide, `MessagesDataSource.swift:1172-1175`)
// for the voice note and the legacy bubble, the gallery's `AudiosBubble` / `AudioFileRowView`
// (`CometChatMultiAttachmentBubbles.swift:1166-1485`, in `CometChatMultiAttachmentBubble`'s `p1`
// margins, `:998-1011`) for the cards.
//
//   voice note / legacy (240 wide)             audio cards (W wide, p1 margins)
//   ├─ play      32 circle, 20 glyph,          ├─ card   min 68, r3, 5 apart; a card background
//   │            p3 from the leading and top   │         only with two or more
//   └─ column    p3 after the play, p3 to the  │  ├─ play      44 circle, 20 glyph, at 14
//      │         trailing, p3 top, p bottom    │  ├─ name      14 semibold, 14 after the play
//      ├─ waveform 24 tall, 28 bars            │  ├─ seek bar  5 below, 16 tall, 12 knob
//      └─ time     s2 below, 2 above the       │  ├─ time      4 below, 11 regular
//                  column's bottom (≥ 50)      │  └─ download  28, 12 after the text, 14 from
//                                              │               the trailing edge
//                                              ├─ broken     v5's file card: 56, `cc-unsupported`
//                                              ├─ toggle     the file stack's, past three cards
//                                              └─ caption    6 below, the text bubble
//
// W is v5's `bubbleWidth`, the media grid's (`MediaBubbleMetrics.gridWidth`). v5 pins the voice
// note to 240 × 50 while its column alone asks for 50 below a 12 pt inset; here the column's
// constraints win and the height is a minimum, so Dynamic Type grows it.
//
// The player is injected — `cometChatAudioPlayback` makes one per `AudioPlaybackKey`, and
// `cometChatAudioBubblePlayers` keeps them, one playing at a time; the bubble draws the player's
// `AudioPlaybackState` and nothing else (B6). Strings: none of its own (B9) — Core's accessibility
// labels, the time lines from `SingleAudio` / `AudioCard`, the file names the attachments'.

// MARK: - Factories

/// Audio messages — a player card per attachment, or Android's legacy single audio with
/// `enableMultipleAttachments` off (bubbles.md §4.4, B3).
///
/// `onDownloadClick` is Compose's `CometChatAudiosBubble` parameter (`CometChatAudiosBubble.kt:103`),
/// with the message and the card's index. Without it the download icon raises nothing: the
/// connected list downloads through Core's `MediaDownloader` with ``AudioBubbleContent/download(at:now:)``.
public struct AudioBubbleFactory: BubbleFactory {
    /// A card's download icon was tapped, with its index.
    public let onDownloadClick: (@MainActor @Sendable (ChatMessage, Int) -> Void)?

    public init(onDownloadClick: (@MainActor @Sendable (ChatMessage, Int) -> Void)? = nil) {
        self.onDownloadClick = onDownloadClick
    }

    public var kind: MessageKind { .audio }

    @MainActor public func content(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView {
        // Bound explicitly, not through `map` with an attributed closure literal: the pinned
        // Xcode rejects `{ @MainActor (i: Int) in … }` ("extraneous whitespace between
        // attribute name and `(`"), and the attribute cannot move to the annotation because
        // the source closure is also `@Sendable`.
        var download: (@MainActor (Int) -> Void)?
        if let f = onDownloadClick { download = { i in f(message, i) } }
        return AnyView(AudioBubbleSwitch(message: message, alignment: alignment, onDownloadClick: download))
    }
}

/// Voice notes — `metadata.audioType == "voice_note"`, decided by the mapper (B7): the single-audio
/// look with its waveform, whatever `enableMultipleAttachments` says (ICR `:910-921`, `:936-942`).
public struct VoiceNoteBubbleFactory: BubbleFactory {
    public init() {}

    public var kind: MessageKind { .voiceNote }

    @MainActor public func content(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView {
        AnyView(AudioBubbleSwitch(message: message, alignment: alignment, onDownloadClick: nil))
    }
}

/// Compose's switch on `LocalEnableMultipleAttachments` and `isVoiceNote` (ICR `:908-943`).
private struct AudioBubbleSwitch: View {
    let message: ChatMessage
    let alignment: MessageAlignment
    let onDownloadClick: (@MainActor (Int) -> Void)?
    @Environment(\.cometChatEnableMultipleAttachments) private var enableMultipleAttachments

    var body: some View {
        switch AudioBubbleContent(message, enableMultipleAttachments: enableMultipleAttachments).layout {
        case .voiceNote: CometChatVoiceNoteBubble(message: message, alignment: alignment)
        case .audios: CometChatAudiosBubble(message: message, alignment: alignment, onDownloadClick: onDownloadClick)
        case .legacy: CometChatAudioBubble(message: message, alignment: alignment)
        }
    }
}

// MARK: - Metrics

/// v5's measurements; padding tokens named as v5 names them.
enum AudioBubbleMetrics {
    // The classic bubble (`CometChatAudioBubble.swift:15-47`, `:117-149`).
    static let width: CGFloat = 240                     // `MessagesDataSource.swift:1175`
    static let playSize: CGFloat = 32                   // `:17`
    static let playGlyph: CGFloat = 20                  // `:29`
    static let inset: CGFloat = 12                      // p3 — the play's leading and top, the column's gaps
    static let bottomInset: CGFloat = 2                 // p (s = 2) — below the column (`:144`)
    static let columnHeight: CGFloat = 50               // `:145`, a minimum here
    static let waveformHeight: CGFloat = 24             // `:38`
    static let waveformToTime: CGFloat = 8              // s2 (`:131`)
    static let timeToColumnBottom: CGFloat = 2          // `:128`
    /// The download ring's stroke — Compose's 3 dp (`CometChatAudioBubble.kt:236`); v5 has none.
    static let ringWidth: CGFloat = 3
    /// v5's recorder bars, which the voice note's waveform takes (v5's is a GIF; appearance spec 13.9,
    /// `CometChatInlineAudioWaveformStyle`): 3 wide, corner 1.5, a silent bar 15 % of the height.
    static let barWidth: CGFloat = 3
    static let barCorner: CGFloat = 1.5
    static let barFloor: Double = 0.15

    // The audio cards (`CometChatMultiAttachmentBubbles.swift:1170-1485`).
    static let margins: CGFloat = 4                     // p1 (`:1006-1009`)
    static let sectionSpacing: CGFloat = 6              // `GalleryBubbleStyle.swift:101`
    static let cardHeight: CGFloat = 68                 // `audioCardHeight` (`:44`), a minimum here
    static let cardPlaySize: CGFloat = 44               // `:1336-1337`
    static let cardPlayGlyph: CGFloat = 20              // `:1342-1343`
    static let cardInset: CGFloat = 14                  // the play's leading, the play → text, the download's trailing
    static let textToDownload: CGFloat = 12             // `:1349`
    static let nameToSeek: CGFloat = 5                  // `:1317`
    static let seekToTime: CGFloat = 4                  // `:1312`
    static let seekHeight: CGFloat = 16                 // `:1331`
}

// MARK: - The voice note and the legacy single audio

/// A voice note — Compose's `CometChatVoiceNoteBubble`, which draws `CometChatAudioBubble` with the
/// row's `audioBubbleStyle` (`CometChatVoiceNoteBubble.kt:20-31`; ICR `:916-921`). Public as
/// Compose's is.
public struct CometChatVoiceNoteBubble: View {
    let message: ChatMessage
    let alignment: MessageAlignment
    let style: AudioBubbleStyle?

    public init(message: ChatMessage, alignment: MessageAlignment, style: AudioBubbleStyle? = nil) {
        self.message = message; self.alignment = alignment; self.style = style
    }

    public var body: some View {
        CometChatAudioBubble(message: message, alignment: alignment, style: style)
    }
}

/// One audio file with its waveform — Compose's `CometChatAudioBubble`, drawn for a voice note and,
/// with `enableMultipleAttachments` off, for every audio message: the message's single attachment,
/// no caption (B3). Public as Compose's is.
///
/// Style: `style` over the row's `audioBubbleStyle`, over v5's defaults.
public struct CometChatAudioBubble: View {
    let alignment: MessageAlignment
    let style: AudioBubbleStyle?
    let audio: SingleAudio

    public init(message: ChatMessage, alignment: MessageAlignment, style: AudioBubbleStyle? = nil) {
        self.alignment = alignment
        self.style = style
        audio = SingleAudio(message)
    }

    @Environment(\.cometChatMessageBubbleStyle) private var bubbleStyle
    @Environment(\.cometChatAudioPlayback) private var playback
    @Environment(\.cometChatAudioBubblePlayers) private var players
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    /// `generatePlaceholder` — random bars until there is a URL or a file (`CometChatAudioBubble.kt:108`).
    @State private var placeholder = AudioWaveform.randomPlaceholder()

    var resolved: ResolvedAudioBubbleStyle {
        ResolvedAudioBubbleStyle((style ?? AudioBubbleStyle()).merged(over: bubbleStyle?.audioBubbleStyle),
                                 alignment: alignment, theme: theme, colorScheme: colorScheme)
    }

    public var body: some View {
        let s = resolved
        let player = players.player(for: audio.playbackKey, playback: playback)
        let state = player.state
        let bars = audio.waveformKey(cachedFile: player.cachedFile).map { AudioWaveform.bars(key: $0) } ?? placeholder
        HStack(alignment: .top, spacing: AudioBubbleMetrics.inset) {
            AudioPlayControl(face: audio.button(state), diameter: AudioBubbleMetrics.playSize,
                             glyph: AudioBubbleMetrics.playGlyph, background: s.buttonBackgroundColor,
                             tint: s.playIconTint) {
                AudioPlayTap.single(audio, player: player, players: players)
            }
            VStack(alignment: .leading, spacing: AudioBubbleMetrics.waveformToTime) {
                VoiceNoteWaveform(amplitudes: bars, progress: state.progress, played: s.playedBarColor,
                                  unplayed: s.unplayedBarColor,
                                  onSeek: audio.canSeek(state) ? { player.seek(to: $0) } : nil)
                    .frame(height: AudioBubbleMetrics.waveformHeight)
                Text(audio.timeText(state))
                    .font(s.durationFont)
                    .foregroundStyle(s.durationTextColor)
                    .lineLimit(1)
                    .frame(minHeight: AudioBubbleMetrics.columnHeight - AudioBubbleMetrics.waveformHeight
                           - AudioBubbleMetrics.waveformToTime - AudioBubbleMetrics.timeToColumnBottom)
                    .accessibilityIdentifier("cometchat.message.audio.time")
            }
            .padding(.bottom, AudioBubbleMetrics.timeToColumnBottom)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, AudioBubbleMetrics.inset)
        .padding(.trailing, AudioBubbleMetrics.inset)
        .padding(.top, AudioBubbleMetrics.inset)
        .padding(.bottom, AudioBubbleMetrics.bottomInset)
        .frame(width: AudioBubbleMetrics.width, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(CometChatStrings.audioMessageAccessibility)
        .accessibilityIdentifier("cometchat.message.audio")
    }
}

extension AudioWaveform {
    /// A placeholder from the system's generator — a fresh pattern per bubble, as Compose's.
    static func randomPlaceholder() -> [Float] {
        var generator = SystemRandomNumberGenerator()
        return placeholder(using: &generator)
    }
}

/// The voice note's bars — Compose's `SeekableWaveform` over `AudioWaveformBars`
/// (`SeekableWaveform.kt:18-58`, `AudioWaveformBars.kt:19-60`): the bars spread across the width,
/// stretched between the lowest and the highest, the first `ceil(progress × count)` in the played
/// colour; a tap seeks there, a horizontal drag shows its position and seeks where it ends
/// (``HorizontalSeekGesture``: a vertical one scrolls the list). In v5's recorder bars
/// (`AudioBubbleMetrics`).
struct VoiceNoteWaveform: View {
    let amplitudes: [Float]
    let progress: Double
    let played: Color
    let unplayed: Color
    let onSeek: ((Double) -> Void)?

    /// The drag's position while one is under way (`isDragging` / `localProgress`, `:29-31`).
    @State private var dragProgress: Double?

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            Canvas { context, size in
                let heights = AudioWaveform.stretched(amplitudes)
                for bar in VoiceNoteWaveformLayout.bars(heights, progress: dragProgress ?? progress, in: size) {
                    context.fill(Path(roundedRect: bar.rect, cornerRadius: AudioBubbleMetrics.barCorner),
                                 with: .color(bar.played ? played : unplayed))
                }
            }
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .local) { location in
                guard let onSeek else { return }
                onSeek(AudioSeekBarMetrics.fraction(x: location.x, width: width))
            }
            .gesture(Self.seekGesture(width: width, drag: $dragProgress, onSeek: onSeek))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CometChatStrings.a11yAudioWaveform)
        .accessibilityIdentifier("cometchat.message.audio.waveform")
    }

    /// The bars' drag: across only, and only with something to seek — a drag down that starts on
    /// the bars is the list's scroll (ENG-57998). While it moves, `drag` holds its position; where
    /// the finger lifts, it seeks; a cancelled drag does not.
    static func seekGesture(width: CGFloat, drag: Binding<Double?>,
                            onSeek: ((Double) -> Void)?) -> HorizontalSeekGesture {
        HorizontalSeekGesture(seekable: onSeek != nil,
                              onChanged: { x in drag.wrappedValue = AudioSeekBarMetrics.fraction(x: x, width: width) },
                              onEnded: { lifted in
                                  if lifted, let dragged = drag.wrappedValue { onSeek?(dragged) }
                                  drag.wrappedValue = nil
                              })
    }
}

/// Where the voice note's bars go.
enum VoiceNoteWaveformLayout {
    struct Bar: Equatable {
        let rect: CGRect
        let played: Bool
    }

    /// One bar per height (`0…1` of the span), `barWidth` wide, the gaps sharing what is left of the
    /// width (`AudioWaveformBars.kt:37-40`), centred vertically (`:54`), between v5's floor and the
    /// full height (`CometChatWaveformLevels.barHeight`).
    static func bars(_ heights: [Float], progress: Double, in size: CGSize) -> [Bar] {
        let n = heights.count
        guard n > 0 else { return [] }
        let w = AudioBubbleMetrics.barWidth
        let gap = n > 1 ? (size.width - CGFloat(n) * w) / CGFloat(n - 1) : 0
        let playedCount = AudioWaveform.playedCount(progress: progress, count: n)
        return heights.enumerated().map { i, level in
            let h = CGFloat(CometChatWaveformLevels.barHeight(level: level, minHeight: size.height * AudioBubbleMetrics.barFloor,
                                                              maxHeight: size.height))
            return Bar(rect: CGRect(x: CGFloat(i) * (w + gap), y: (size.height - h) / 2, width: w, height: h),
                       played: i < playedCount)
        }
    }
}

// MARK: - The play control

/// What a tap on the play button does — Compose's `onPlayTap` (`CometChatAudioBubble.kt:162-191`,
/// `CometChatAudiosBubble.kt:262-295`) over the injected player: pause while playing, else play —
/// which fetches a remote file first — through the shared players, so every other one pauses.
enum AudioPlayTap {
    /// The voice note: nothing to play without a URL (Compose tries `""`, which fails silently).
    @MainActor static func single(_ audio: SingleAudio, player: any MessageAudioPlayer, players: AudioBubblePlayers) {
        if player.state.isPlaying { player.pause(); return }
        guard let url = audio.url else { return }
        players.play(audio.playbackKey, url: url, cacheFileName: audio.cacheFileName)
    }

    /// A card: nothing with no URL and nothing loaded (`:263`); a loaded card with no URL plays its file.
    @MainActor static func card(_ card: AudioCard, player: any MessageAudioPlayer, players: AudioBubblePlayers) {
        guard card.tapPlays(player.state) else { return }
        if player.state.isPlaying { player.pause(); return }
        guard let url = card.url ?? player.cachedFile else { return }
        players.play(card.playbackKey, url: url, cacheFileName: card.cacheFileName)
    }
}

/// The round play / pause button with its download and prepare faces — Compose's
/// `AudioBubblePlayPauseButton` (`CometChatAudioBubble.kt:216-243`) and the card's circle
/// (`CometChatAudiosBubble.kt:320-336`), in v5's circles and SF glyphs (`play.fill`, `pause.fill`;
/// `CometChatAudioBubble.swift:53-56`, `CometChatMultiAttachmentBubbles.swift:1289`). Not tappable
/// while the file downloads or the player prepares.
struct AudioPlayControl: View {
    let face: AudioPlayButton
    let diameter: CGFloat
    let glyph: CGFloat
    let background: Color
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(background)
                switch face {
                case .play, .pause:
                    Image(systemName: face == .pause ? "pause.fill" : "play.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(width: glyph, height: glyph)
                        .foregroundStyle(tint)
                case .spinner:
                    ProgressView().tint(tint)
                case .ring(let fraction):
                    Circle()
                        .trim(from: 0, to: CGFloat(fraction))
                        .stroke(tint, style: StrokeStyle(lineWidth: AudioBubbleMetrics.ringWidth, lineCap: .round))
                        .rotationEffect(.degrees(-90))   // RTL-pinned: starts at 12 o'clock and fills clockwise either way, as Compose's ring
                        .padding(AudioBubbleMetrics.ringWidth / 2)
                }
            }
            .frame(width: diameter, height: diameter)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        // Compose drops the click, not the colours (`CometChatAudioBubble.kt:230`) — so no `disabled` dimming.
        .allowsHitTesting(!Self.isBusy(face))
        .accessibilityLabel(Self.label(face))
        .accessibilityIdentifier("cometchat.message.audio.play")
    }

    static func isBusy(_ face: AudioPlayButton) -> Bool {
        switch face {
        case .spinner, .ring: true
        case .play, .pause: false
        }
    }

    /// Compose's `audioBubbleCd` (`CometChatAudioBubble.kt:221-226`): "Downloading" with a ring,
    /// "Loading" with a spinner, "Pause" while playing, else "Play".
    static func label(_ face: AudioPlayButton) -> String {
        switch face {
        case .ring: CometChatStrings.audioDownloadingAccessibility
        case .spinner: CometChatStrings.audioLoadingAccessibility
        case .pause: CometChatStrings.audioPause
        case .play: CometChatStrings.mediaPlay
        }
    }
}

// MARK: - Default: the audio cards

/// An audio message as a stack of player cards — Compose's `CometChatAudiosBubble`, the default,
/// public as Compose's is. More than three cards collapse behind "Show +N more"; the caption sits
/// under them. An attachment that is not audio is a broken card whose tap raises the environment's
/// ``MessageMediaClickAction`` (Compose opens the image viewer's no-preview page; Core's
/// ``AudioBubbleContent/brokenCardRoute(at:)``). An empty message draws nothing (`:109`).
///
/// Style: `style` over the row's `audiosBubbleStyle`, over v5's defaults.
public struct CometChatAudiosBubble: View {
    let message: ChatMessage
    let alignment: MessageAlignment
    let style: AudiosBubbleStyle?
    let onDownloadClick: (@MainActor (Int) -> Void)?
    let content: AudioBubbleContent

    public init(message: ChatMessage, alignment: MessageAlignment, style: AudiosBubbleStyle? = nil,
                onDownloadClick: (@MainActor (Int) -> Void)? = nil) {
        self.message = message
        self.alignment = alignment
        self.style = style
        self.onDownloadClick = onDownloadClick
        content = AudioBubbleContent(message, enableMultipleAttachments: true)
    }

    /// `remember(message.id) { mutableStateOf(false) }` (`CometChatAudiosBubble.kt:111`).
    @State private var expanded = false
    @Environment(\.cometChatMessageBubbleStyle) private var bubbleStyle
    @Environment(\.cometChatMessageListWidth) private var listWidth
    @Environment(\.cometChatMessageMediaClick) private var mediaClick
    @Environment(\.cometChatMessageDownload) private var download
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// `onDownloadClick`, else the environment's ``MessageDownloadAction`` (the connected list's).
    private func downloadTapped(_ index: Int) {
        if let onDownloadClick { onDownloadClick(index) } else { download?(message, .attachment(index)) }
    }

    var resolved: ResolvedAudiosBubbleStyle {
        ResolvedAudiosBubbleStyle((style ?? AudiosBubbleStyle()).merged(over: bubbleStyle?.audiosBubbleStyle),
                                  alignment: alignment, theme: theme, colorScheme: colorScheme,
                                  dynamicTypeSize: dynamicTypeSize)
    }

    public var body: some View {
        if !content.cards.isEmpty {
            let s = resolved
            let width = MediaBubbleMetrics.gridWidth(listWidth: listWidth)
            let background = content.showsCardBackground ? s.cardBackgroundColor : .clear
            let shape = UnevenRoundedRectangle(cornerRadii: .init(topLeading: s.cardCornerRadius,
                                                                  bottomLeading: s.cardCornerRadius,
                                                                  bottomTrailing: s.cardCornerRadius,
                                                                  topTrailing: s.cardCornerRadius))
            VStack(alignment: .leading, spacing: AudioBubbleMetrics.sectionSpacing) {
                VStack(spacing: s.itemSpacing) {
                    ForEach(0..<content.visibleCount(expanded: expanded), id: \.self) { index in
                        card(index, style: s, background: background, shape: shape)
                            .accessibilityIdentifier("cometchat.message.audio.card.\(index)")
                    }
                    if content.canCollapse {
                        FileExpandToggle(expanded: expanded, hidden: content.hiddenCount, color: s.toggleTextColor,
                                         font: s.toggleFont, background: background, shape: shape,
                                         identifier: "cometchat.message.audio.toggle") { expanded.toggle() }
                    }
                }
                if content.caption != nil {
                    CometChatTextBubble(message: message, alignment: alignment,
                                        style: TextBubbleStyle(textColor: s.captionTextColor, textFont: s.captionFont))
                        .accessibilityIdentifier("cometchat.message.audio.caption")
                }
            }
            .frame(width: width)
            .padding(AudioBubbleMetrics.margins)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("cometchat.message.audio.cards")
        }
    }

    @ViewBuilder
    private func card(_ index: Int, style s: ResolvedAudiosBubbleStyle, background: Color,
                      shape: UnevenRoundedRectangle) -> some View {
        let card = content.cards[index]
        if card.isAudio {
            AudioCardRow(card: card, style: s, background: background, shape: shape) { downloadTapped(index) }
        } else {
            BrokenAudioCard(card: card, style: s, background: background, shape: shape,
                            onTap: { mediaClick?(message, index, card.attachment) },
                            onDownload: { downloadTapped(index) })
        }
    }
}

/// One audio card — v5's `AudioFileRowView` with Compose's `AudioAttachmentCard` behaviour
/// (`CometChatAudiosBubble.kt:182-378`).
private struct AudioCardRow: View {
    let card: AudioCard
    let style: ResolvedAudiosBubbleStyle
    let background: Color
    let shape: UnevenRoundedRectangle
    let onDownload: () -> Void

    @Environment(\.cometChatAudioPlayback) private var playback
    @Environment(\.cometChatAudioBubblePlayers) private var players
    /// The remote length read ahead (`audioDurationCache`, `:226-244`).
    @State private var preloaded: TimeInterval?

    var body: some View {
        let s = style
        let player = players.player(for: card.playbackKey, playback: playback)
        let state = player.state
        HStack(spacing: 0) {
            AudioPlayControl(face: card.button(state), diameter: AudioBubbleMetrics.cardPlaySize,
                             glyph: AudioBubbleMetrics.cardPlayGlyph, background: s.playButtonBackgroundColor,
                             tint: s.playIconTint) {
                AudioPlayTap.card(card, player: player, players: players)
            }
            .padding(.leading, AudioBubbleMetrics.cardInset)
            VStack(alignment: .leading, spacing: 0) {
                Text(card.attachment.fileName)
                    .font(s.titleFont)
                    .foregroundStyle(s.titleTextColor)
                    .lineLimit(1)
                    .truncationMode(.tail)
                AudioSeekBar(fraction: state.progress, trackColor: s.seekTrackColor, fillColor: s.seekFillColor,
                             knobColor: s.seekKnobColor, knobStrokeColor: s.seekKnobBorderColor,
                             height: AudioBubbleMetrics.seekHeight, enabled: card.canSeek(state), seeksOnDrag: true) {
                    player.seek(to: $0)
                }
                .padding(.top, AudioBubbleMetrics.nameToSeek)
                .accessibilityHidden(true)
                Text(card.timeText(state, preloadedDuration: preloaded))
                    .font(s.durationFont)
                    .foregroundStyle(s.durationTextColor)
                    .lineLimit(1)
                    .padding(.top, AudioBubbleMetrics.seekToTime)
                    .accessibilityIdentifier("cometchat.message.audio.card.time")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, AudioBubbleMetrics.cardInset)
            .padding(.trailing, AudioBubbleMetrics.textToDownload)
            // v5 keeps the control's room when it is hidden, so the text never takes it (MAB `:1349-1353`).
            FileDownloadButton(tint: s.downloadIconTint, box: FileBubbleMetrics.downloadControl,
                               glyph: FileBubbleMetrics.downloadGlyph, label: CometChatStrings.downloadAudioAccessibility,
                               identifier: "cometchat.message.audio.download", action: onDownload)
                .opacity(card.showsDownload ? 1 : 0)
                .disabled(!card.showsDownload)
                .accessibilityHidden(!card.showsDownload)
                .padding(.trailing, AudioBubbleMetrics.cardInset)
        }
        .frame(minHeight: AudioBubbleMetrics.cardHeight)
        .background(background, in: shape)
        .task(id: card.url) {
            guard let url = card.url else { return }
            preloaded = await playback.duration(for: url)
        }
    }
}

/// An attachment that is not audio — v5's file card with its `unsupported` glyph
/// (`CometChatMultiAttachmentBubbles.swift:1190-1211`, `:777-790`), holding what Compose's
/// `BrokenAttachmentCard` holds: the glyph and the name, no size line (`CometChatAudiosBubble.kt:387-451`).
private struct BrokenAudioCard: View {
    let card: AudioCard
    let style: ResolvedAudiosBubbleStyle
    let background: Color
    let shape: UnevenRoundedRectangle
    let onTap: () -> Void
    let onDownload: () -> Void

    var body: some View {
        let s = style
        HStack(spacing: 0) {
            Image(CometChatAsset.unsupported)
                .resizable()
                .scaledToFit()
                .frame(width: FileBubbleMetrics.glyphSize, height: FileBubbleMetrics.glyphSize)
                .accessibilityLabel(card.attachment.fileName.isEmpty ? CometChatStrings.unsupportedAttachment
                                                                     : card.attachment.fileName)
                .padding(.leading, FileBubbleMetrics.cardInset)
            Text(card.attachment.fileName)
                .font(s.brokenTitleFont)
                .foregroundStyle(s.titleTextColor)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, FileBubbleMetrics.cardInset)
                .padding(.trailing, FileBubbleMetrics.textToDownload)
            FileDownloadButton(tint: s.downloadIconTint, box: FileBubbleMetrics.downloadControl,
                               glyph: FileBubbleMetrics.downloadGlyph,
                               label: CometChatStrings.downloadAttachmentAccessibility,
                               identifier: "cometchat.message.audio.download", action: onDownload)
                .opacity(card.showsDownload ? 1 : 0)
                .disabled(!card.showsDownload)
                .accessibilityHidden(!card.showsDownload)
                .padding(.trailing, FileBubbleMetrics.cardInset)
        }
        .frame(minHeight: FileBubbleMetrics.cardHeight)
        .background(background, in: shape)
        .contentShape(shape)
        .onTapGesture(perform: onTap)
        .accessibilityAddTraits(.isButton)
    }
}
