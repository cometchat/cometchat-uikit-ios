import UIKit
import CometChatSDK
import CometChatCore

// The audio and voice-note bubbles (bubbles.md §4.4, B3, B7). Behaviour is the **Kotlin View
// toolkit's** at ff3d94b42, which is not Compose's — Core's `AudioBubbleContent` / `SingleAudio` /
// `AudioCard` answer with `AudioBubbleBehavior.uiKit`:
//
// * `audiobubble/CometChatAudioBubble.kt` — the voice note (embedded unchanged by
//   `audiosbubble/CometChatAudiosBubble.kt:147-156`) and every audio message with
//   `enableMultipleAttachments` off. The waveform seeks only while playing or paused (`:156-162`),
//   the button never shows a download ring (`:446-450`), a failure resets the time to zeros
//   (`:360`, `:464-468`), the bars are seeded once from the URL or the message id and never from
//   the downloaded file (`:271`), and the **caption** rides below the player (`:278-296`).
// * `audiosbubble/CometChatAudiosBubble.kt` — the player cards. Every card's download icon saves
//   **its own** file (`:280-285`) and shows iff that card has a URL (`:278-279`), the icon becomes
//   a spinner while the card downloads for playback (`:675-680`), the time line is the localised
//   `cometchat_downloading` (`:679`), a nameless card is "Audio" (`:251`, `:349`), the remote
//   length is read ahead (`:564-588`), and the position polls at 200 ms (`:703`).
//
// Two of that toolkit's defects are **not** copied (owner's decision 2026-10-01):
//
// * **L280** — Kotlin drops the live player on every bind (`resetVisualState()`, `:257-260`,
//   `:470-476`) and adopts it again on the next tap without pausing it (`:331-346`). The audio
//   going on playing off-screen is right and stays — v5 stops it outright, which is worse
//   (`Audio Bubble/CometChatAudioBubble.swift:108-115`) — but the stale face does not: the bubble
//   asks the shared player for this message's live state on every bind and draws it, as **Compose**
//   does (`compose/.../messagebubble/ui/CometChatAudioBubble.kt:120-143`), so the next tap pauses.
// * **L281** — Kotlin's waveform strip and its card `SeekBar` eat every touch, so the row's long
//   press and swipe never fire from either (`AudioWaveformBarsView.kt:116-124`;
//   `res/layout/cometchat_audios_bubble_item.xml:67-81`). Here both strips seek through
//   ``BubbleSeekGestures``, which lives beside the row's gestures rather than consuming them.
//
// The engine is the list's `MessageAudioPlayer`, one playing at a time (chatuikit-core
// `AudioBubblePlaybackState.kt:108`). The look is v5's: the classic `CometChatAudioBubble`
// (240 wide, `Audio Bubble/CometChatAudioBubble.swift:117-164`) for the voice note and the legacy
// bubble, the gallery's audio cards (`CometChatMultiAttachmentBubbles.swift:1166-1485`) otherwise.

enum AudioBubbleMetrics {
    static let width: CGFloat = 240
    static let playSize: CGFloat = 32
    static let playGlyph: CGFloat = 20
    static let inset: CGFloat = 12                   // p3
    static let waveformHeight: CGFloat = 24
    static let columnHeight: CGFloat = 50
    static let cardHeight: CGFloat = 68
    static let cardPlaySize: CGFloat = 44
    static let cardInset: CGFloat = 14
    static let itemSpacing: CGFloat = 5
    /// The single bubble's caption inset — Kotlin's `padding_2` on the sides and top, 0 at the
    /// bottom where the status line provides the gap (`audiobubble/CometChatAudioBubble.kt:107-111`).
    /// v5 draws no caption on this bubble, so there is no v5 literal to take.
    static let singleCaptionInset: CGFloat = 8       // p2
}

@MainActor
final class AudioBubbleView: UIView, MessageBubbleContent {
    private let column = UIStackView()
    let captionStack = UIStackView()
    private(set) var content: AudioBubbleContent?
    private var context: MessageBubbleContext?
    private var message: ChatMessage?
    private(set) var expanded = false
    private var boundMessageID: MessageID?
    private var observations: [(AudioPlaybackKey, UUID)] = []
    private weak var services: MessageBubbleServices?
    /// The Kotlin toolkit's rules — everything behavioural on this bubble goes through it.
    static let behavior = AudioBubbleBehavior.uiKit
    /// A card's download icon — the list replaces it in tests; `nil` saves it with `MediaDownloader`.
    var onDownload: ((FileDownload) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        column.axis = .vertical
        column.spacing = AudioBubbleMetrics.itemSpacing
        cometChatEmbed(column)
        captionStack.axis = .vertical
        captionStack.alignment = .leading
        accessibilityIdentifier = "cometchat.message.audio"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ message: ChatMessage, _ context: MessageBubbleContext) {
        self.message = message
        self.context = context
        services = context.services
        if message.id != boundMessageID {
            expanded = false
            boundMessageID = message.id
        }
        content = AudioBubbleContent(message, enableMultipleAttachments: context.enableMultipleAttachments,
                                     behavior: Self.behavior)
        render()
    }

    private func clearObservations() {
        for (key, id) in observations { services?.audio.removeObserver(key, id) }
        observations = []
    }

    private func render() {
        clearObservations()
        column.arrangedSubviews.forEach { $0.removeFromSuperview() }
        guard let content, let context, let services else { return }
        // Kotlin's `render()` returns before the toggle and the caption when there is nothing to
        // draw (`audiosbubble/CometChatAudiosBubble.kt:179`), as Compose does (`:109`).
        guard !content.isEmpty else { return }
        let outgoing = context.alignment == .right
        let t = context.theme
        switch content.layout {
        case .voiceNote, .legacy:
            guard let single = content.single else { return }
            let row = VoiceNoteRowView()
            row.configure(single, outgoing: outgoing, theme: t)
            // One tap, one toggle. Kotlin's first tap after a bind re-enters `initAndPlay` and
            // `play()`s a player that never stopped, so a playing audio shows Pause and does not
            // pause (`:331-346`, `AudioBubblePlaybackState.kt:35`, `:99-111`); Compose asks the
            // shared state and pauses what is playing (`compose/…/CometChatAudioBubble.kt:186-189`),
            // which is what the restored face promises (L280 deviation).
            row.onPlay = { services.audio.toggle(single.playbackKey, url: single.url, cacheName: single.cacheFileName) }
            row.onSeek = { fraction in services.audio.seek(single.playbackKey, fraction: fraction) }
            // The bind reads the live state — the elapsed time, the waveform's progress and Pause
            // when this message is the one playing — and the observation puts the engine's ticks
            // back on the row, so the polling the row sees resumes with it
            // (Compose `:138-142`; L280 deviation).
            let live = Self.behavior.singleRestoresPlaybackOnRebind ? services.audio.state(single.playbackKey) : .idle
            row.apply(live, behavior: Self.behavior)
            observations.append((single.playbackKey, services.audio.observe(single.playbackKey) { [weak row] s in
                row?.apply(s, behavior: Self.behavior)
            }))
            column.layoutMargins = .zero
            column.addArrangedSubview(row)
            // Kotlin's single bubble carries the caption; Compose's does not (B3).
            if let caption = content.caption {
                let wrap = UIView()
                let inset = AudioBubbleMetrics.singleCaptionInset
                renderCaption(caption, into: captionStack, outgoing: outgoing, context: context,
                              maxWidth: AudioBubbleMetrics.width - 2 * inset)
                wrap.cometChatEmbed(captionStack, insets: UIEdgeInsets(top: inset, left: inset, bottom: 0, right: inset))
                column.addArrangedSubview(wrap)
            }
        case .audios:
            let width = MediaBubbleMetrics.gridWidth(listWidth: context.maxBubbleWidth * MessageListMetrics.bubbleWidthDivisor)
            let cardsStack = UIStackView()
            cardsStack.axis = .vertical
            cardsStack.spacing = AudioBubbleMetrics.itemSpacing
            cardsStack.widthAnchor.constraint(equalToConstant: width).isActive = true
            for index in 0..<content.visibleCount(expanded: expanded) {
                let card = content.cards[index]
                let view = AudioCardView()
                view.accessibilityIdentifier = "cometchat.message.audio.card.\(index)"
                view.configure(card, outgoing: outgoing, background: content.showsCardBackground, theme: t)
                if card.isAudio {
                    view.onPlay = {
                        guard card.tapPlays(services.audio.state(card.playbackKey)) else { return }
                        services.audio.toggle(card.playbackKey, url: card.url, cacheName: card.cacheFileName)
                    }
                    view.onSeek = { fraction in
                        guard card.canSeek(services.audio.state(card.playbackKey)) else { return }
                        services.audio.seek(card.playbackKey, fraction: fraction)
                    }
                    view.apply(services.audio.state(card.playbackKey))
                    observations.append((card.playbackKey,
                                         services.audio.observe(card.playbackKey) { [weak view] s in view?.apply(s) }))
                    // Kotlin reads the remote length ahead of the first play, so an idle card shows
                    // "00:00/00:32" (`preloadDuration`, `audiosbubble/CometChatAudiosBubble.kt:564-588`).
                    if Self.behavior.cardPreloadsDuration, let url = card.url {
                        Task { [weak view] in
                            guard let length = await services.audio.duration(for: url), let view else { return }
                            view.preloadedDuration = length
                        }
                    }
                } else {
                    view.onTap = { [weak self] in
                        MediaBubbleView.present(content.brokenCardRoute(at: index), from: self?.context?.presenter())
                    }
                }
                // Kotlin's icon saves the card's own file, the epoch milliseconds standing in for an
                // empty name (`:280-285`, `:357-365`) — not the renderer's index into the message's
                // downloadable list (L136).
                view.onDownload = { [weak self] in
                    guard let download = content.cardDownload(at: index) else { return }
                    if let onDownload = self?.onDownload { onDownload(download); return }
                    MediaDownloader(behavior: .uiKit).download(url: download.url, fileName: download.fileName)
                }
                cardsStack.addArrangedSubview(view)
            }
            if content.canCollapse {
                let toggle = UIButton(type: .system)
                toggle.accessibilityIdentifier = "cometchat.message.audio.toggle"
                toggle.setTitle(expanded ? CometChatStrings.fileListShowLess
                                         : CometChatStrings.fileListShowMore(content.hiddenCount), for: .normal)
                toggle.tintColor = outgoing ? t.white : t.textPrimary
                toggle.titleLabel?.font = UIFontMetrics.default.scaledFont(for: .systemFont(ofSize: 14, weight: .semibold))
                toggle.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
                toggle.addTarget(self, action: #selector(toggled), for: .touchUpInside)
                cardsStack.addArrangedSubview(toggle)
            }
            let wrap = UIView()
            wrap.cometChatEmbed(cardsStack, insets: UIEdgeInsets(top: 4, left: 4, bottom: 0, right: 4))   // p1
            column.addArrangedSubview(wrap)
            if let caption = content.caption {
                renderCaption(caption, into: captionStack, outgoing: outgoing, context: context, maxWidth: width)
                let captionWrap = UIView()
                captionWrap.cometChatEmbed(captionStack, insets: UIEdgeInsets(top: 1, left: 4, bottom: 0, right: 4))
                column.addArrangedSubview(captionWrap)
            }
        }
    }

    /// The caption, markdown and mentions resolved as the text bubble resolves them — Kotlin's
    /// `MultiAttachmentUtils.renderCaptionInto`, the same call both audio layouts make
    /// (`audiobubble/CometChatAudioBubble.kt:287-295`, `audiosbubble/CometChatAudiosBubble.kt:424-427`).
    private func renderCaption(_ caption: String, into stack: UIStackView, outgoing: Bool,
                               context: MessageBubbleContext, maxWidth: CGFloat) {
        var s = context.style
        s.textFont = UIFontMetrics.default.scaledFont(for: .systemFont(ofSize: 15))
        s.textColor = outgoing ? context.theme.white : context.theme.textPrimary
        let blocks = BubbleMarkdown.blocks(BubbleMentions.formattedText(
            caption, mentions: message?.mentions ?? [], alignment: context.alignment.messageAlignment.formatting,
            loggedInUserID: context.currentUserID))
        TextBlocksRenderer.render(blocks, into: stack, style: s, alignment: context.alignment,
                                  theme: context.theme, maxWidth: maxWidth)
    }

    @objc private func toggled() {
        expanded.toggle()
        render()
        var view: UIView? = superview
        while let v = view, !(v is UITableView) { view = v.superview }
        UIView.performWithoutAnimation {
            (view as? UITableView)?.beginUpdates()
            (view as? UITableView)?.endUpdates()
        }
    }

    override func removeFromSuperview() {
        clearObservations()
        super.removeFromSuperview()
    }

    /// Test seam — the "Show N more" toggle's tap.
    func toggleForTesting() { toggled() }
}

// MARK: - Voice note

/// v5's classic audio bubble: a 32 pt play circle p3 in, then the 28-bar waveform and the time
/// under it (`CometChatAudioBubble.swift:117-164`), 240 wide.
@MainActor
final class VoiceNoteRowView: UIView {
    let playButton = UIButton(type: .custom)
    let spinner = UIActivityIndicatorView(style: .medium)
    let waveform = WaveformView()
    let timeLabel = UILabel()
    var onPlay: (() -> Void)?
    var onSeek: ((Double) -> Void)?
    private var single: SingleAudio?
    private var outgoing = false
    private var theme: CometChatUIKitTheme?

    override init(frame: CGRect) {
        super.init(frame: frame)
        let column = UIStackView(arrangedSubviews: [waveform, timeLabel])
        column.axis = .vertical
        column.spacing = 8                                                           // s2
        let row = UIStackView(arrangedSubviews: [playButton, column])
        row.spacing = AudioBubbleMetrics.inset
        row.alignment = .center
        cometChatEmbed(row, insets: UIEdgeInsets(top: 12, left: 12, bottom: 4, right: 12))
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: AudioBubbleMetrics.width),
            playButton.widthAnchor.constraint(equalToConstant: AudioBubbleMetrics.playSize),
            playButton.heightAnchor.constraint(equalToConstant: AudioBubbleMetrics.playSize),
            waveform.heightAnchor.constraint(equalToConstant: AudioBubbleMetrics.waveformHeight),
            heightAnchor.constraint(greaterThanOrEqualToConstant: AudioBubbleMetrics.columnHeight),
        ])
        playButton.layer.cornerRadius = AudioBubbleMetrics.playSize / 2
        playButton.addAction(UIAction { [weak self] _ in self?.onPlay?() }, for: .touchUpInside)
        playButton.accessibilityIdentifier = "cometchat.message.audio.play"
        spinner.translatesAutoresizingMaskIntoConstraints = false
        playButton.addSubview(spinner)
        spinner.centerXAnchor.constraint(equalTo: playButton.centerXAnchor).isActive = true
        spinner.centerYAnchor.constraint(equalTo: playButton.centerYAnchor).isActive = true
        spinner.isUserInteractionEnabled = false
        waveform.onSeek = { [weak self] f in self?.onSeek?(f) }
        timeLabel.numberOfLines = 1
        isAccessibilityElement = false
        accessibilityLabel = CometChatStrings.audioMessageAccessibility
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ single: SingleAudio, outgoing: Bool, theme t: CometChatUIKitTheme,
                   behavior: AudioBubbleBehavior = AudioBubbleView.behavior) {
        self.single = single
        self.outgoing = outgoing
        theme = t
        // v5's audio style (`AudioBubbleStyle`): the button `white` on outgoing, `neutral50` on
        // incoming, the glyph `primary`; the bars `white` / `primary`, unplayed at 50 %.
        playButton.backgroundColor = outgoing ? t.white : t.neutral50
        playButton.tintColor = t.primary
        spinner.color = t.primary
        // Kotlin seeds the bars once, from the URL or — with none — the message id, and never from
        // the downloaded file (`audiobubble/CometChatAudioBubble.kt:271`), so `.uiKit` always has a
        // key and the pattern is stable across a rebind.
        waveform.bars = AudioWaveform.stretched(single.waveformKey(cachedFile: nil, behavior: behavior)
                                                    .map { AudioWaveform.bars(key: $0) }
                                                ?? AudioWaveform.bars(key: UUID().uuidString))
        waveform.playedColor = outgoing ? t.white : t.primary
        waveform.unplayedColor = outgoing ? t.composerConstant(.bubbleVoiceNoteUnplayedOutgoing)
                                          : t.primary.withAlphaComponent(0.5)
        timeLabel.font = t.caption1Regular
        timeLabel.textColor = outgoing ? t.white : t.neutral600
    }

    func apply(_ state: AudioPlaybackState, behavior: AudioBubbleBehavior = AudioBubbleView.behavior) {
        guard let single else { return }
        timeLabel.text = single.timeText(state, behavior: behavior)
        waveform.progress = state.progress
        waveform.seekable = single.canSeek(state, behavior: behavior)
        switch single.button(state, behavior: behavior) {
        case .play:
            spinner.stopAnimating()
            playButton.setImage(UIImage(systemName: "play.fill"), for: .normal)
            playButton.accessibilityLabel = CometChatStrings.mediaPlay
        case .pause:
            spinner.stopAnimating()
            playButton.setImage(UIImage(systemName: "pause.fill"), for: .normal)
            playButton.accessibilityLabel = CometChatStrings.audioPause
        case .spinner, .ring:
            playButton.setImage(nil, for: .normal)
            spinner.startAnimating()
            playButton.accessibilityLabel = CometChatStrings.audioLoadingAccessibility
        }
    }
}

/// The 28 bars, the played ones in the played colour (`AudioWaveformBars.kt:44-53`).
///
/// Kotlin's `AudioWaveformBarsView` eats every touch once a seek listener is attached, which
/// `VoiceNoteRowView`'s counterpart does unconditionally (`onTouchEvent`,
/// `AudioWaveformBarsView.kt:116-124`; `audiobubble/CometChatAudioBubble.kt:154`), so there the
/// options menu cannot be opened from the strip and no swipe replies from it. **Not copied**
/// (android-bugs.md L281, owner's decision 2026-10-01): the strip seeks through
/// ``BubbleSeekGestures``, so a tap or a drag scrubs while the row's long press, swipe-to-reply and
/// tap keep working over it. With nothing to seek — Kotlin's `seekable` gate, `:156-162` — the
/// recognisers refuse to begin and the strip is as transparent as Kotlin's listener-less one
/// (`:117`).
@MainActor
final class WaveformView: UIView {
    var bars: [Float] = [] { didSet { setNeedsDisplay() } }
    var progress: Double = 0 { didSet { setNeedsDisplay() } }
    var playedColor: UIColor = .white
    var unplayedColor: UIColor = .gray
    var seekable = false
    var onSeek: ((Double) -> Void)?
    /// The strip's own tap and pan — public to the suite so the arbitration can be asserted.
    private(set) lazy var seek = BubbleSeekGestures(on: self)

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        contentMode = .redraw
        seek.canSeek = { [weak self] in self?.seekable == true && self?.onSeek != nil }
        seek.onSeek = { [weak self] fraction in self?.onSeek?(fraction) }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        guard !bars.isEmpty else { return }
        let played = AudioWaveform.playedCount(progress: progress, count: bars.count)
        let barWidth: CGFloat = 3
        let gap = max((bounds.width - barWidth * CGFloat(bars.count)) / CGFloat(max(bars.count - 1, 1)), 0)
        for (index, bar) in bars.enumerated() {
            let height = max(bounds.height * CGFloat(0.15 + 0.85 * Double(bar)), 2)
            let x = CGFloat(index) * (barWidth + gap)
            let path = UIBezierPath(roundedRect: CGRect(x: x, y: (bounds.height - height) / 2, width: barWidth, height: height),
                                    cornerRadius: 1.5)
            (index < played ? playedColor : unplayedColor).setFill()
            path.fill()
        }
    }
}

// MARK: - Audio card

/// One card of the audio stack — v5's `AudioFileRowView` (`:1300-1485`): a 44 pt play circle, the
/// name, a seek bar and the time, the download icon; a broken (non-audio) card is v5's file card
/// with the `cc-unsupported` glyph.
@MainActor
final class AudioCardView: UIControl {
    let playButton = UIButton(type: .custom)
    let spinner = UIActivityIndicatorView(style: .medium)
    let nameLabel = UILabel()
    let slider = AudioSeekSlider()
    let timeLabel = UILabel()
    let downloadButton = UIButton(type: .system)
    /// Replaces the download icon while the card fetches its file for playback — Kotlin's
    /// `showDownloadingState()` (`audiosbubble/CometChatAudiosBubble.kt:675-680`).
    let downloadSpinner = UIActivityIndicatorView(style: .medium)
    var onPlay: (() -> Void)?
    var onSeek: ((Double) -> Void)?
    var onDownload: (() -> Void)?
    var onTap: (() -> Void)?
    private var card: AudioCard?
    private var playbackState: AudioPlaybackState = .idle
    /// The remote length read ahead, so an idle card can show `00:00/00:32` (`preloadDuration`, `:564-588`).
    var preloadedDuration: TimeInterval? {
        didSet { if oldValue != preloadedDuration { apply(playbackState) } }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        let texts = UIStackView(arrangedSubviews: [nameLabel, slider, timeLabel])
        texts.axis = .vertical
        texts.spacing = 4
        texts.setCustomSpacing(5, after: nameLabel)
        let row = UIStackView(arrangedSubviews: [playButton, texts, downloadButton])
        row.alignment = .center
        row.spacing = AudioBubbleMetrics.cardInset
        row.setCustomSpacing(12, after: texts)
        cometChatEmbed(row, insets: UIEdgeInsets(top: 8, left: 14, bottom: 8, right: 14))
        NSLayoutConstraint.activate([
            playButton.widthAnchor.constraint(equalToConstant: AudioBubbleMetrics.cardPlaySize),
            playButton.heightAnchor.constraint(equalToConstant: AudioBubbleMetrics.cardPlaySize),
            downloadButton.widthAnchor.constraint(equalToConstant: 28),
            downloadButton.heightAnchor.constraint(equalToConstant: 28),
            slider.heightAnchor.constraint(equalToConstant: 16),
            heightAnchor.constraint(greaterThanOrEqualToConstant: AudioBubbleMetrics.cardHeight),
        ])
        playButton.layer.cornerRadius = AudioBubbleMetrics.cardPlaySize / 2
        playButton.addAction(UIAction { [weak self] _ in self?.onPlay?() }, for: .touchUpInside)
        playButton.accessibilityIdentifier = "cometchat.message.audio.card.play"
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.isUserInteractionEnabled = false
        playButton.addSubview(spinner)
        spinner.centerXAnchor.constraint(equalTo: playButton.centerXAnchor).isActive = true
        spinner.centerYAnchor.constraint(equalTo: playButton.centerYAnchor).isActive = true
        slider.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            onSeek?(Double(slider.value))
        }, for: .valueChanged)
        // The track seeks through its recognisers, not through the control's own tracking, so the
        // row's long press and swipe-to-reply still fire from it (L281 deviation). A disabled or
        // hidden track seeks nothing and the recognisers stand down — Kotlin's `!isEnabled()`
        // fall-through, which its never-disabled `SeekBar` never reaches
        // (`audiosbubble/CometChatAudiosBubble.kt:216`, `:346`).
        slider.seek.canSeek = { [weak self] in
            guard let slider = self?.slider else { return false }
            return slider.isEnabled && !slider.isHidden
        }
        slider.seek.onSeek = { [weak self] fraction in
            guard let self else { return }
            slider.value = Float(fraction)
            slider.sendActions(for: .valueChanged)
        }
        downloadButton.setImage(UIImage(systemName: "arrow.down.to.line"), for: .normal)
        downloadButton.accessibilityLabel = CometChatStrings.downloadAudioAccessibility
        downloadButton.addAction(UIAction { [weak self] _ in self?.onDownload?() }, for: .touchUpInside)
        downloadSpinner.translatesAutoresizingMaskIntoConstraints = false
        downloadSpinner.isUserInteractionEnabled = false
        downloadButton.addSubview(downloadSpinner)
        downloadSpinner.centerXAnchor.constraint(equalTo: downloadButton.centerXAnchor).isActive = true
        downloadSpinner.centerYAnchor.constraint(equalTo: downloadButton.centerYAnchor).isActive = true
        nameLabel.lineBreakMode = .byTruncatingMiddle
        addAction(UIAction { [weak self] _ in self?.onTap?() }, for: .touchUpInside)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ card: AudioCard, outgoing: Bool, background: Bool, theme t: CometChatUIKitTheme) {
        self.card = card
        backgroundColor = background ? (outgoing ? t.composerConstant(.bubbleAudioCardOutgoing) : t.background2) : .clear
        layer.cornerRadius = 12                                                          // r3
        // Kotlin names a nameless card `DEFAULT_FILE_NAME` on both the player and the broken card
        // (`audiosbubble/CometChatAudiosBubble.kt:251`, `:349`).
        nameLabel.text = card.displayName
        nameLabel.font = UIFontMetrics.default.scaledFont(for: .systemFont(ofSize: 14, weight: .semibold))
        nameLabel.textColor = outgoing ? t.white : t.textPrimary
        timeLabel.font = UIFontMetrics.default.scaledFont(for: .systemFont(ofSize: 11))
        timeLabel.textColor = outgoing ? t.composerConstant(.bubbleAudioTimeOutgoing) : t.textSecondary
        playButton.backgroundColor = outgoing ? t.white : t.primary
        playButton.tintColor = outgoing ? t.primary : t.white
        spinner.color = outgoing ? t.primary : t.white
        slider.minimumTrackTintColor = outgoing ? t.white : t.primary
        slider.maximumTrackTintColor = outgoing ? t.composerConstant(.bubbleAudioTrackOutgoing) : t.neutral400
        downloadButton.tintColor = outgoing ? t.white : t.primary
        downloadButton.isHidden = !card.showsDownload
        if !card.isAudio {
            // v5's file card for an attachment that is not audio.
            playButton.setImage(CometChatAsset.unsupported.uiImage, for: .normal)
            playButton.backgroundColor = .clear
            playButton.isUserInteractionEnabled = false
            slider.isHidden = true
            timeLabel.isHidden = true
        } else {
            playButton.isUserInteractionEnabled = true
            slider.isHidden = false
            timeLabel.isHidden = false
        }
    }

    func apply(_ state: AudioPlaybackState) {
        playbackState = state
        guard let card, card.isAudio else { return }
        timeLabel.text = card.timeText(state, preloadedDuration: preloadedDuration)
        slider.value = Float(state.progress)
        slider.isEnabled = card.canSeek(state)
        // Kotlin swaps the trailing download icon for a spinner while the card downloads for
        // playback and restores it on every other refresh (`:644-645`, `:675-680`).
        let downloading = card.behavior.cardDownloadIconSpinsWhileDownloading && AudioCard.isDownloading(state)
        if downloading { downloadSpinner.startAnimating() } else { downloadSpinner.stopAnimating() }
        downloadSpinner.color = downloadButton.tintColor
        downloadButton.setImage(downloading ? nil : UIImage(systemName: "arrow.down.to.line"), for: .normal)
        switch card.button(state) {
        case .play:
            spinner.stopAnimating()
            playButton.setImage(UIImage(systemName: "play.fill"), for: .normal)
        case .pause:
            spinner.stopAnimating()
            playButton.setImage(UIImage(systemName: "pause.fill"), for: .normal)
        case .spinner, .ring:
            playButton.setImage(nil, for: .normal)
            spinner.startAnimating()
        }
    }
}

/// The card's seek track — v5's flat slider. Kotlin's `SeekBar` is never disabled, so
/// `AbsSeekBar.onTouchEvent` consumes every touch on it and the row's long press never fires from
/// the track (`res/layout/cometchat_audios_bubble_item.xml:67-81`; the bubble guards the *seek* on
/// `PlayState` instead, `audiosbubble/CometChatAudiosBubble.kt:260-273`). **Not copied**
/// (android-bugs.md L281, owner's decision 2026-10-01).
///
/// A `UIControl` tracks its own touches and would consume them ahead of the row's gestures, so the
/// track does not track: `beginTracking` refuses, and the value follows ``BubbleSeekGestures``
/// instead — the same tap and pan the waveform uses, under the same arbitration. Dragging the track
/// seeks to wherever the finger is (the thumb jumps to it rather than being carried, which is how a
/// tap on the track already behaved), and a hold or a right flick belongs to the row.
@MainActor
final class AudioSeekSlider: UISlider {
    /// The track's own tap and pan; `canSeek` and `onSeek` are set by the card.
    private(set) lazy var seek = BubbleSeekGestures(on: self)

    override init(frame: CGRect) {
        super.init(frame: frame)
        // `UISlider` carries its own pan and long press for the thumb, either of which would race
        // the row's long press and swipe for the same touch. The track's seek is ``seek`` alone.
        let mine = seek
        for recognizer in gestureRecognizers ?? [] where (recognizer.delegate as AnyObject?) !== mine {
            recognizer.isEnabled = false
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// `false` — the control never tracks either, so nothing it does can pre-empt the row's long
    /// press, swipe or tap. Seeking is the recognisers' job.
    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool { false }

    /// The recognisers that actually run on the track — ``seek``'s two.
    var activeRecognizers: [UIGestureRecognizer] { (gestureRecognizers ?? []).filter(\.isEnabled) }
}
