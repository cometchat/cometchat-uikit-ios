import Foundation

// The audio and voice-note bubbles' rules as values (bubbles.md §4.4, B3, B7;
// message-list/bubble-audio). Behaviour is Android v6's at ff3d94b42 — Compose's
// `CometChatAudiosBubble.kt` (the audio cards, the default), `CometChatVoiceNoteBubble.kt` and
// `CometChatAudioBubble.kt` (the voice note, and every audio message with
// `enableMultipleAttachments` off), `AudioWaveformBars.kt`, and chatuikit-core's
// `AudioBubbleStateManager.kt` / `AudioBubblePlaybackState.kt` / `WaveformUtils.kt`, routed by
// `InternalContentRenderer.kt` (ICR) `:901-944`. The look is v5's and lives in the views; the
// playback engine is injected and reports an `AudioPlaybackState`.
//
// The Kotlin View toolkit draws the same two shapes from different rules, so every rule that parts
// ways takes an ``AudioBubbleBehavior`` (the file bubble's `FileBubbleBehavior` pattern): Kotlin's
// `audiobubble/CometChatAudioBubble.kt` + `audiobubble/AudioWaveformBarsView.kt` (the voice note,
// and every audio message with `enableMultipleAttachments` off) and
// `audiosbubble/CometChatAudiosBubble.kt` (the cards, which embeds the single bubble unchanged for
// a voice note, `:147-156`), routed by Kotlin's ICR `:121-125`, `:439-459`.

// MARK: - Toolkit differences

/// Where the two Android toolkits differ for the audio bubbles. `.swiftUI` is Compose, `.uiKit`
/// the Kotlin View toolkit. Each flag names the Android lines on both sides.
public struct AudioBubbleBehavior: Hashable, Sendable {

    // MARK: The voice note and the legacy single audio

    /// The waveform seeks only while the player is playing or paused — Kotlin's seek listener
    /// checks `PlayState` (`audiobubble/CometChatAudioBubble.kt:156-162`). Compose seeks whenever
    /// the file is on the device, the end of a playthrough included (`isDownloaded`, `:209`).
    public let singleSeeksOnlyWhilePlaying: Bool

    /// The download reports progress as a determinate ring. Compose draws one once the fraction is
    /// known (`CometChatAudioBubble.kt:236`); Kotlin's button holds one indeterminate `ProgressBar`
    /// and nothing else (`showLoadingState`, `:446-450`; `cometchat_audio_bubble.xml:28-36`).
    public let singleShowsDownloadRing: Bool

    /// A failed download or a player that would not open resets the time line to zeros —
    /// Kotlin's `showIdleState()` (`:360`, `:373`, `:464-468`). Compose puts back the file size it
    /// started with (`durationText = initialDisplayText`, `:131`, `:177`).
    public let singleFailureShowsZeroTime: Bool

    /// The bars are re-seeded from the downloaded file's path once there is one — Compose does
    /// (`:126`, `:172`; android-bugs.md L144), so the pattern changes under the user after a
    /// download. Kotlin seeds once in `setMessage` and never again (`:271`).
    public let singleReseedsWaveformFromFile: Bool

    /// With no URL the bars are seeded from the message id — Kotlin's `audioUrl ?: messageId.toString()`
    /// (`:271`). Compose has no key and draws a fresh random placeholder instead (`:108`).
    public let singleSeedsWaveformFromMessageID: Bool

    /// The single-audio bubble draws the message's caption (and the "edited" label beside it) —
    /// Kotlin renders both in `setMessage` (`:278-297`), for the voice note and the legacy bubble
    /// alike. Compose's `CometChatAudioBubble` has no caption at all (B3).
    public let singleCarriesCaption: Bool

    /// A re-bind asks the shared player for this message's live state and draws it — the elapsed
    /// time, the waveform's progress, the Pause icon — so a recycled bubble whose audio is still
    /// playing tells the truth and the next tap pauses it. Compose does this (`:120-143`,
    /// `:138-142`); Kotlin's View toolkit instead forgets the player on every bind
    /// (`resetVisualState()` nulls `playbackState` and stops polling, `:257-260`, `:470-476`) and
    /// adopts it again on the next tap without pausing (`:331-346`, `AudioBubblePlaybackState.kt:35`).
    ///
    /// **Owner's decision 2026-10-01 (L280 deviation):** Kotlin's forget is *not* copied. The audio
    /// going on playing off-screen stays as Android has it — v5 stops it outright, which is worse —
    /// but the stale face does not, so both iOS toolkits restore on bind and this reads `true` on
    /// both sides. Kept as a flag, as `cardPreloadsDuration` is, so a view asks instead of assuming.
    public let singleRestoresPlaybackOnRebind: Bool

    /// How often the single bubble's position is read — `POLL_INTERVAL_MS`
    /// (`audiobubble/CometChatAudioBubble.kt:57`; Compose `:59`, both 50 ms).
    public let singlePollInterval: TimeInterval

    // MARK: The audio cards

    /// A card's download icon saves **that card's** file, with the epoch milliseconds standing in
    /// for an empty name — Kotlin calls `Utils.downloadFile` on the bound attachment
    /// (`audiosbubble/CometChatAudiosBubble.kt:280-285`). Compose raises `onDownloadClick(index)`,
    /// which the renderer resolves against the message's downloadable list and names `file_<ms>`
    /// (ICR `:583-593`; android-bugs.md L136).
    public let cardDownloadsItsOwnFile: Bool

    /// A card's download icon shows iff **that card** has a URL (`:278-279`, `:355-356`). Compose
    /// also requires the message's single attachment to have one, so one URL-less primary hides
    /// every card's icon (`showDownloadIcon && audioUrl.isNotEmpty()`, `:366`, `:439`; L138).
    public let cardDownloadIconIsPerCard: Bool

    /// The trailing download icon is replaced by a spinner while the card downloads for playback —
    /// Kotlin's `showDownloadingState()` (`:675-680`). Compose leaves the icon alone (`:366-376`).
    public let cardDownloadIconSpinsWhileDownloading: Bool

    /// The downloading time line is the localised `cometchat_downloading` plus an ellipsis
    /// (`:679`). Compose hard-codes English `"Downloading…"` (`:359`; L141).
    public let cardLocalizesDownloading: Bool

    /// What a card with no file name is called. Kotlin's `DEFAULT_FILE_NAME` on both the player and
    /// the broken card (`:251`, `:349`); Compose names the player card `"Audio"` (`:198`) and leaves
    /// the broken one blank (`:431`).
    public let namelessBrokenCardName: String

    /// What stands in for a card's missing name in its cache file. Kotlin `"audio.m4a"` (`:472`),
    /// Compose the displayed `"Audio"` (`:198`, `:216`).
    public let namelessCardCacheName: String

    /// How often a card's position is read — Kotlin's `POLL_INTERVAL_MS` is 200 ms
    /// (`audiosbubble/CometChatAudiosBubble.kt:703`), Compose's 100 ms (`:68`).
    public let cardPollInterval: TimeInterval

    /// The card reads the remote length ahead of the first play so it can show `00:00/00:32` —
    /// both toolkits do (`preloadDuration`, `:564-588`; Compose `:226-244`), which is why this is
    /// the same on both sides. Kept as a flag so a view can ask instead of assuming.
    public let cardPreloadsDuration: Bool

    public static let swiftUI = AudioBubbleBehavior(
        singleSeeksOnlyWhilePlaying: false,
        singleShowsDownloadRing: true,
        singleFailureShowsZeroTime: false,
        singleReseedsWaveformFromFile: true,
        singleSeedsWaveformFromMessageID: false,
        singleCarriesCaption: false,
        singleRestoresPlaybackOnRebind: true,
        singlePollInterval: 0.05,
        cardDownloadsItsOwnFile: false,
        cardDownloadIconIsPerCard: false,
        cardDownloadIconSpinsWhileDownloading: false,
        cardLocalizesDownloading: false,
        namelessBrokenCardName: "",
        namelessCardCacheName: "Audio",
        cardPollInterval: 0.1,
        cardPreloadsDuration: true)

    public static let uiKit = AudioBubbleBehavior(
        singleSeeksOnlyWhilePlaying: true,
        singleShowsDownloadRing: false,
        singleFailureShowsZeroTime: true,
        singleReseedsWaveformFromFile: false,
        singleSeedsWaveformFromMessageID: true,
        singleCarriesCaption: true,
        singleRestoresPlaybackOnRebind: true,
        singlePollInterval: 0.05,
        cardDownloadsItsOwnFile: true,
        cardDownloadIconIsPerCard: true,
        cardDownloadIconSpinsWhileDownloading: true,
        cardLocalizesDownloading: true,
        namelessBrokenCardName: "Audio",
        namelessCardCacheName: "audio.m4a",
        cardPollInterval: 0.2,
        cardPreloadsDuration: true)

    /// The poll interval for `key`'s bubble — the single bubble's for a message key, a card's for
    /// an attachment key.
    public func pollInterval(for key: AudioPlaybackKey) -> TimeInterval {
        switch key {
        case .message: singlePollInterval
        case .attachment: cardPollInterval
        }
    }
}

// MARK: - Playback key

/// Which player a bubble shares — Android's `AudioBubbleStateManager` map key
/// (`AudioBubbleStateManager.kt:11-15`), which also names the download cache file.
public enum AudioPlaybackKey: Hashable, Sendable {
    /// The voice note and the single-audio bubble: the message's id (`message.id.toInt()`,
    /// `CometChatAudioBubble.kt:73`, `:116`) — so every unsent message (id 0) shares one player,
    /// and one cache file when the names match (android-bugs.md L18).
    case message(MessageID)
    /// An audio card: its URL, else its file name (`(audioUrl.ifEmpty { fileName }).hashCode()`,
    /// `CometChatAudiosBubble.kt:197`, `:206`) — so the same file in two messages shares one
    /// player and one cache file (L140).
    case attachment(String)
}

// MARK: - What the play button shows

/// The play button's face for a playback state.
public enum AudioPlayButton: Equatable, Sendable {
    case play
    case pause
    /// An indeterminate spinner — downloading with no progress yet, or preparing.
    case spinner
    /// A determinate ring — the voice note while its download reports progress
    /// (`CometChatAudioBubble.kt:236`).
    case ring(Double)
}

// MARK: - Content

/// What an audio message's bubble draws — decided from the message and the list's
/// `enableMultipleAttachments`, as Compose's renderer decides (ICR `:908-943`).
public struct AudioBubbleContent: Equatable, Sendable {

    /// Which of Compose's audio bubbles draws the message.
    public enum Layout: Hashable, Sendable {
        /// `CometChatVoiceNoteBubble` — a voice note with `enableMultipleAttachments` on: the
        /// single-audio look over the message's attachment (ICR `:910-921`).
        case voiceNote
        /// `CometChatAudiosBubble` — picker audio with `enableMultipleAttachments` on, the default:
        /// a player card per attachment, more than three collapsing behind a toggle, the caption
        /// under them (ICR `:922-934`).
        case audios
        /// `CometChatAudioBubble` — every audio message, voice note or not, with
        /// `enableMultipleAttachments` off: the single-audio look, no caption (B3; ICR `:936-942`).
        case legacy
    }

    /// Cards shown before the toggle (`COLLAPSED_AUDIO_COUNT`, `CometChatAudiosBubble.kt:67`).
    public static let collapsedCount = 3

    public let layout: Layout
    /// The voice note's and the legacy bubble's one file; `nil` in the ``Layout/audios`` layout.
    public let single: SingleAudio?
    /// The audio cards — ``Layout/audios`` only, every attachment kept, a non-audio one as a
    /// broken card (`CometChatAudiosBubble.kt:106-108`, `:137`). Empty draws nothing (`:109`).
    public let cards: [AudioCard]
    /// The caption under the cards — ``Layout/audios`` only, when the text is not empty
    /// (`MultiAttachmentCaption`'s `isNullOrEmpty`, `MultiAttachmentBubbleUtils.kt:741`).
    public let caption: String?
    /// The download rules, shared with the file bubble — `downloadFileAttachment` (ICR `:583-593`)
    /// over `getAttachmentsList` (ICR `:683-714`).
    let downloads: FileBubbleContent
    /// Which toolkit's rules this content answers with.
    public let behavior: AudioBubbleBehavior

    /// - Parameters:
    ///   - message: An audio or voice-note message. Without ``ChatMessage/media`` (fixtures) its
    ///     ``ChatMessage/attachments`` stand in for the SDK's list and the first for the single one.
    ///   - enableMultipleAttachments: The list's flag, default `true`.
    ///   - behavior: `.swiftUI` (Compose) or `.uiKit` (the View toolkit).
    public init(_ message: ChatMessage, enableMultipleAttachments: Bool = true,
                behavior: AudioBubbleBehavior = .swiftUI) {
        self.behavior = behavior
        downloads = FileBubbleContent(message, enableMultipleAttachments: true)
        if enableMultipleAttachments && message.kind != .voiceNote {
            layout = .audios
            single = nil
            let showsDownload = downloads.showsDownloadIcon
            cards = (message.media?.resolvedAttachments ?? message.attachments).map {
                AudioCard($0, messageShowsDownload: showsDownload, behavior: behavior)
            }
            caption = (message.text?.isEmpty ?? true) ? nil : message.text
        } else {
            layout = enableMultipleAttachments ? .voiceNote : .legacy
            single = SingleAudio(message)
            cards = []
            // Kotlin's single bubble renders the caption too (`:278-296`); Compose's does not (B3).
            caption = behavior.singleCarriesCaption ? (message.text?.isEmpty ?? true ? nil : message.text)
                                                    : nil
        }
    }

    /// Whether the cards collapse behind the toggle — more than three.
    public var canCollapse: Bool { cards.count > Self.collapsedCount }

    /// Cards drawn: all when expanded or at most three, else three (`CometChatAudiosBubble.kt:112-113`).
    public func visibleCount(expanded: Bool) -> Int {
        canCollapse && !expanded ? Self.collapsedCount : cards.count
    }

    /// The toggle's "+N" — the cards the collapsed stack hides (`:114`).
    public var hiddenCount: Int { max(0, cards.count - Self.collapsedCount) }

    /// A card is drawn on its own background only when there are two or more; one audio sits
    /// flat on the bubble (`CometChatAudiosBubble.kt:119`; v5 `CometChatMultiAttachmentBubbles.swift:1187`).
    public var showsCardBackground: Bool { cards.count > 1 }

    /// Whether the bubble draws nothing at all — the cards layout with no attachment, where both
    /// toolkits return before the toggle and the caption (`CometChatAudiosBubble.kt:179`;
    /// Compose `:109`).
    public var isEmpty: Bool { layout == .audios && cards.isEmpty }

    /// What card `index`'s download icon saves — the file bubble's rule, `downloadFileAttachment`
    /// (ICR `:931`, `:583-593`).
    public func download(at index: Int, now: Date = Date()) -> FileDownload? {
        downloads.download(at: index, now: now)
    }

    /// What card `index`'s download icon saves under ``behavior``.
    ///
    /// `.uiKit`: **that card's** file, the epoch milliseconds standing in for an empty name —
    /// `Utils.downloadFile(context, url, fileName ?: System.currentTimeMillis().toString())`
    /// (`CometChatAudiosBubble.kt:283`, `:362`), which is the Kotlin file bubble's rule too.
    /// `.swiftUI`: ``download(at:now:)``, the renderer's index into the downloadable list (L136).
    public func cardDownload(at index: Int, now: Date = Date()) -> FileDownload? {
        guard behavior.cardDownloadsItsOwnFile else { return download(at: index, now: now) }
        guard cards.indices.contains(index),
              let url = cards[index].attachment.url?.absoluteString, !url.isEmpty else { return nil }
        let name = cards[index].attachment.fileName
        return FileDownload(url: url, fileName: name.isEmpty ? String(Self.millis(now)) : name)
    }

    /// What a tap on broken card `index` opens — Compose starts the image viewer on that one
    /// attachment, whose no-preview page offers a download (`CometChatAudiosBubble.kt:406-414`).
    /// A playable card's body opens nothing (`:313`).
    public func brokenCardRoute(at index: Int) -> MessageMediaRoute {
        guard cards.indices.contains(index), !cards[index].isAudio else { return .none }
        let a = cards[index].attachment
        return .imageViewer(MediaViewerRequest(url: a.url?.absoluteString ?? "", fileName: a.fileName,
                                               mimeType: a.mimeType))
    }

    /// `System.currentTimeMillis()`.
    static func millis(_ date: Date) -> Int64 { Int64((date.timeIntervalSince1970 * 1000).rounded(.down)) }
}

// MARK: - The voice note (and the legacy single audio)

/// The voice note's one file — Compose's `CometChatAudioBubble` over `message.attachment`
/// (`CometChatAudioBubble.kt:72-76`).
public struct SingleAudio: Equatable, Sendable {
    /// The file's URL; `nil` when the attachment has none (Compose's `""`), which nothing plays.
    public let url: URL?
    /// The attachment's name, else `audio_<id>.m4a` (`:74`) — only the cache file uses it.
    public let fileName: String
    /// Bytes; `0` when unknown (`:75`).
    public let fileSize: Int
    public let playbackKey: AudioPlaybackKey
    let messageID: MessageID

    /// The message's single attachment — `MediaMessage.getAttachment()`; without
    /// ``ChatMessage/media`` (fixtures), the first of ``ChatMessage/attachments``.
    public init(_ message: ChatMessage) {
        self.init(messageID: message.id,
                  attachment: message.media?.attachment ?? (message.media == nil ? message.attachments.first : nil))
    }

    init(messageID: MessageID, attachment: ChatAttachment?) {
        self.messageID = messageID
        let raw = attachment?.url?.absoluteString ?? ""
        url = raw.isEmpty ? nil : attachment?.url
        fileName = attachment?.fileName ?? "audio_\(messageID).m4a"
        fileSize = attachment?.size ?? 0
        playbackKey = .message(messageID)
    }

    /// Where the engine caches the download — `"${messageId}_${fileName}"` (`:122`, `:167`): two
    /// unsent messages with the same file name share it (L18).
    public var cacheFileName: String {
        "\(messageID)_\(MediaDownloader.sanitizedFileName(fileName) ?? "")"
    }

    /// The time line before the file is on the device: its size, else zeros — Compose's
    /// `initialDisplayText` (`:113`; android-bugs.md L143).
    public var initialTimeText: String {
        fileSize > 0 ? AudioTimeFormat.size(fileSize) : "00:00 / 00:00"
    }

    /// The time line for `state`: "position / length" once the player is loaded, else
    /// ``initialTimeText`` — while it downloads, prepares, or after a failure (`:113-158`,
    /// `:174-177`, `:193-197`).
    ///
    /// `.uiKit` shows zeros after a failure instead of the size it started with — Kotlin's
    /// `showIdleState()` sets the literal `"00:00 / 00:00"`
    /// (`audiobubble/CometChatAudioBubble.kt:360`, `:373`, `:464-468`).
    public func timeText(_ state: AudioPlaybackState, behavior: AudioBubbleBehavior = .swiftUI) -> String {
        switch state {
        case .playing(let p, let d), .paused(let p, let d):
            "\(AudioTimeFormat.duration(p)) / \(AudioTimeFormat.duration(d))"
        case .stopped(let d):
            "00:00 / \(AudioTimeFormat.duration(d))"
        case .failed:
            behavior.singleFailureShowsZeroTime ? "00:00 / 00:00" : initialTimeText
        case .idle, .preparing:
            initialTimeText
        }
    }

    /// The play button (`AudioBubblePlayPauseButton`, `:216-243`): a ring while the download
    /// reports progress, a spinner while it does not or while the player prepares.
    ///
    /// `.uiKit` never draws a ring — Kotlin's button holds one indeterminate `ProgressBar`
    /// (`showLoadingState`, `audiobubble/CometChatAudioBubble.kt:446-450`).
    public func button(_ state: AudioPlaybackState, behavior: AudioBubbleBehavior = .swiftUI) -> AudioPlayButton {
        switch state {
        case .preparing(.downloading(let fraction?)) where fraction > 0 && behavior.singleShowsDownloadRing:
            .ring(min(fraction, 1))
        case .preparing: .spinner
        case .playing: .pause
        case .idle, .paused, .stopped, .failed: .play
        }
    }

    /// Whether the waveform seeks: once the file is on the device (`isDownloaded`, `:209`) —
    /// preparing it included.
    ///
    /// `.uiKit`: only while playing or paused — Kotlin's seek listener reads `PlayState` and does
    /// nothing otherwise (`audiobubble/CometChatAudioBubble.kt:156-162`), so a file played to the
    /// end cannot be scrubbed until it plays again.
    public func canSeek(_ state: AudioPlaybackState, behavior: AudioBubbleBehavior = .swiftUI) -> Bool {
        switch state {
        case .playing, .paused: true
        case .preparing(.downloaded), .stopped: !behavior.singleSeeksOnlyWhilePlaying
        case .idle, .preparing, .failed: false
        }
    }

    /// What the waveform's bars are seeded with — the downloaded file's path once there is one,
    /// else the URL (`:126`, `:136`, `:172`; L144). `nil` — no file, no URL — draws a random
    /// placeholder (`:108`).
    ///
    /// `.uiKit`: the URL, else the message id as a string, and never the downloaded path — Kotlin
    /// seeds once in `setMessage` (`audiobubble/CometChatAudioBubble.kt:271`), so the pattern never
    /// changes under the user and a URL-less message still gets stable bars.
    public func waveformKey(cachedFile: URL?, behavior: AudioBubbleBehavior = .swiftUI) -> String? {
        if behavior.singleReseedsWaveformFromFile, let cachedFile { return cachedFile.path }
        if let url { return url.absoluteString }
        return behavior.singleSeedsWaveformFromMessageID ? String(messageID) : nil
    }
}

// MARK: - An audio card

/// One card of the audio stack — Compose's `AudioAttachmentCard`, or `BrokenAttachmentCard` for
/// an attachment that is not audio (`CometChatAudiosBubble.kt:182-451`).
public struct AudioCard: Equatable, Sendable {
    public let attachment: ChatAttachment
    /// Its MIME, lowercased, starts with `audio/` (`isAudio`, `MultiAttachmentBubbleUtils.kt:148`);
    /// anything else is a broken card.
    public let isAudio: Bool
    public let playbackKey: AudioPlaybackKey
    /// The card's download icon: the message's single attachment has a URL (ICR
    /// `shouldShowDownloadIcon`, `:501-507`) and so does this card (`:366`, `:439`). `.uiKit` asks
    /// only about this card (`CometChatAudiosBubble.kt:278-279`, `:355-356`).
    public let showsDownload: Bool
    /// Which toolkit's rules this card answers with.
    public let behavior: AudioBubbleBehavior

    init(_ attachment: ChatAttachment, messageShowsDownload: Bool, behavior: AudioBubbleBehavior = .swiftUI) {
        self.attachment = attachment
        self.behavior = behavior
        isAudio = attachment.mimeType.lowercased().hasPrefix("audio/")
        let raw = attachment.url?.absoluteString ?? ""
        playbackKey = .attachment(Self.stateKey(attachment))
        showsDownload = (behavior.cardDownloadIconIsPerCard || messageShowsDownload) && !raw.isEmpty
    }

    /// The file's URL; `nil` for none.
    public var url: URL? { (attachment.url?.absoluteString ?? "").isEmpty ? nil : attachment.url }

    /// What the player map is keyed on — the URL, falling back to the file name when there is none.
    /// Both toolkits agree on every case iOS can represent: Compose's `audioUrl.ifEmpty { fileName }`
    /// (`CometChatAudiosBubble.kt:197`) and Kotlin's `(fileUrl ?: fileName ?: "")` (`:638`) part ways
    /// only for a URL that is present but empty, which `URL?` cannot hold (L140).
    static func stateKey(_ attachment: ChatAttachment) -> String {
        let raw = attachment.url?.absoluteString ?? ""
        return raw.isEmpty ? attachment.fileName : raw
    }

    /// The card's name — the attachment's, else ``AudioBubbleBehavior/namelessBrokenCardName`` on a
    /// broken card and `"Audio"` on a player card (`CometChatAudiosBubble.kt:251`, `:349`;
    /// Compose `:198`, `:431`).
    public var displayName: String {
        guard attachment.fileName.isEmpty else { return attachment.fileName }
        return isAudio ? "Audio" : behavior.namelessBrokenCardName
    }

    /// Where the engine caches the download — `"${stateId}_${fileName}"`, `stateId` the Java
    /// `hashCode` of the URL, else of the file name (`CometChatAudiosBubble.kt:195-197`, `:215`, `:268`).
    /// A missing name is Kotlin's `"audio.m4a"` (`:472`), Compose's `"Audio"`.
    public var cacheFileName: String {
        let name = MediaDownloader.sanitizedFileName(attachment.fileName) ?? behavior.namelessCardCacheName
        return "\(Self.javaHashCode(Self.stateKey(attachment)))_\(name)"
    }

    /// Java's `String.hashCode()`: `s[0]·31^(n-1) + … + s[n-1]` over UTF-16, wrapping at 32 bits.
    static func javaHashCode(_ string: String) -> Int32 {
        var h: Int32 = 0
        for unit in string.utf16 { h = h &* 31 &+ Int32(unit) }
        return h
    }

    /// The card's time line — `"position/length"` with no spaces (`refreshTime`, `:209-212`); the
    /// length the player's once loaded, else `preloadedDuration` (the remote duration Compose reads
    /// ahead, `:226-244`), else zero. While the file downloads, Compose's literal "Downloading…"
    /// (`:359`; L141).
    /// `.uiKit` reads the localised `cometchat_downloading` instead (`:679`).
    public func timeText(_ state: AudioPlaybackState, preloadedDuration: TimeInterval?) -> String {
        if Self.isDownloading(state) {
            return behavior.cardLocalizesDownloading ? CometChatStrings.downloading + "\u{2026}"
                                                     : CometChatStrings.audioCardDownloading
        }
        let position: TimeInterval, loaded: TimeInterval
        switch state {
        case .playing(let p, let d), .paused(let p, let d): (position, loaded) = (p, d)
        case .stopped(let d): (position, loaded) = (0, d)
        case .idle, .preparing, .failed: (position, loaded) = (0, 0)
        }
        let length = loaded > 0 ? loaded : (preloadedDuration ?? 0)
        return "\(AudioTimeFormat.duration(position))/\(AudioTimeFormat.duration(length))"
    }

    /// The play button: a spinner while downloading or preparing, never a ring (`:328-335`).
    public func button(_ state: AudioPlaybackState) -> AudioPlayButton {
        switch state {
        case .preparing: .spinner
        case .playing: .pause
        case .idle, .paused, .stopped, .failed: .play
        }
    }

    /// Whether the seek bar moves the player: only while playing or paused (`onSeek`, `:297-302`)
    /// — not before the first play, nor once it has played to the end.
    public func canSeek(_ state: AudioPlaybackState) -> Bool {
        switch state {
        case .playing, .paused: true
        case .idle, .preparing, .stopped, .failed: false
        }
    }

    /// Whether a tap on the play button does anything: not with no URL and nothing loaded
    /// (`if (audioUrl.isEmpty() && !isDownloaded) return`, `:263`).
    public func tapPlays(_ state: AudioPlaybackState) -> Bool {
        if url != nil { return true }
        switch state {
        case .playing, .paused, .stopped: return true
        case .idle, .preparing, .failed: return false
        }
    }

    /// `isDownloading` — the engine is fetching the file.
    public static func isDownloading(_ state: AudioPlaybackState) -> Bool {
        guard case .preparing(let transfer) = state else { return false }
        if case .downloaded = transfer { return false }
        return true
    }
}

// MARK: - Formatting

/// The audio bubbles' number formats.
public enum AudioTimeFormat {
    /// Compose's `formatDurationMs` (`CometChatAudioBubble.kt:266-270`): `"00:00"` for zero or
    /// less; else whole seconds, truncated, as `mm:ss` with the minutes unbounded — US digits.
    public static func duration(_ seconds: TimeInterval) -> String {
        MediaDurationLabel.text(seconds: seconds) ?? "00:00"
    }

    /// Compose's own `formatFileSize` (`CometChatAudioBubble.kt:272-279`), not the file bubble's:
    /// `"0 KB"` for zero or less, bytes under 1 KB, whole (truncated) KB under 1 MB, else MB to one
    /// decimal with a US point in every locale (L143).
    public static func size(_ bytes: Int) -> String {
        if bytes <= 0 { return "0 KB" }
        if bytes < 1024 { return "\(bytes) B" }
        if bytes < 1024 * 1024 { return "\(bytes / 1024) KB" }
        // Java's `%.1f` rounds the shortest decimal half-up (1.25 → "1.3"), as the file bubble's does.
        return FileBubbleContent.oneDecimal(Double(bytes) / (1024.0 * 1024.0), locale: Locale(identifier: "en_US_POSIX"))
            + " MB"
    }
}

// MARK: - The waveform

/// The voice note's bars — chatuikit-core's `WaveformUtils` (`WaveformUtils.kt:15-47`) and
/// Compose's `AudioWaveformBars` (`AudioWaveformBars.kt:19-60`). The bars are not the audio's: a
/// pseudo-random pattern seeded by a string (L144).
public enum AudioWaveform {
    /// `BAR_COUNT` (`CometChatAudioBubble.kt:58`).
    public static let barCount = 28
    static let minAmplitude: Float = 0.15
    static let maxAmplitude: Float = 1

    /// `generateDeterministicWaveform(key, barCount)` (`WaveformUtils.kt:21-29`): Kotlin's
    /// `Random(key.hashCode().toLong())`, one `0.3 + 0.7 × nextFloat()` per bar plus
    /// `sin(index × 0.5) × 0.2`, clamped to `0.15…1` — bit for bit.
    public static func bars(key: String, count: Int = barCount) -> [Float] {
        var random = KotlinRandom(seed: Int64(javaHashCode(key)))
        return (0..<max(count, 0)).map { index in
            let base: Float = 0.3 + random.nextFloat() * 0.7
            let variation = Float(Foundation.sin(Double(Float(index) * 0.5))) * 0.2
            return min(max(base + variation, minAmplitude), maxAmplitude)
        }
    }

    /// `generatePlaceholder(barCount)` (`WaveformUtils.kt:31-33`): `0.15 + 0.7 × random` per bar,
    /// a fresh pattern each time.
    public static func placeholder<G: RandomNumberGenerator>(count: Int = barCount, using generator: inout G) -> [Float] {
        (0..<max(count, 0)).map { _ in minAmplitude + Float.random(in: 0..<1, using: &generator) * 0.7 }
    }

    /// Bars drawn in the played colour: `ceil(progress × count)`, progress clamped to `0…1`
    /// (`AudioWaveformBars.kt:44`).
    public static func playedCount(progress: Double, count: Int) -> Int {
        Int((Float(min(max(progress, 0), 1)) * Float(count)).rounded(.up))          // Float, as Kotlin
    }

    /// Each bar's share of the full height, `0…1`: the amplitudes clamped to `0.15…1` and
    /// stretched so the lowest is the floor and the highest the ceiling (`AudioWaveformBars.kt:46-53`).
    /// A flat pattern stretches to the floor.
    public static func stretched(_ amplitudes: [Float]) -> [Float] {
        let clamped = amplitudes.map { min(max($0, minAmplitude), maxAmplitude) }
        guard let low = clamped.min(), let high = clamped.max() else { return [] }
        let range = max(high - low, 0.01)
        return clamped.map { min(max(($0 - low) / range, 0), 1) }
    }

    /// Java's `String.hashCode`: `s[0]·31^(n−1) + … + s[n−1]` over UTF-16 code units, wrapping.
    static func javaHashCode(_ string: String) -> Int32 {
        string.utf16.reduce(Int32(0)) { $0 &* 31 &+ Int32($1) }
    }
}

/// Kotlin's `Random(seed: Long)` — `XorWowRandom(seed.toInt(), seed.shr(32).toInt())`, the
/// generator `WaveformUtils` seeds (kotlin-stdlib `XorWowRandom.kt`).
struct KotlinRandom {
    private var x: Int32, y: Int32, z: Int32, w: Int32, v: Int32, addend: Int32

    init(seed: Int64) {
        let seed1 = Int32(truncatingIfNeeded: seed)
        let seed2 = Int32(truncatingIfNeeded: seed >> 32)
        x = seed1; y = seed2; z = 0; w = 0; v = ~seed1
        addend = (seed1 << 10) ^ Int32(bitPattern: UInt32(bitPattern: seed2) >> 4)
        for _ in 0..<64 { _ = nextInt() }
    }

    mutating func nextInt() -> Int32 {
        var t = x
        t ^= Int32(bitPattern: UInt32(bitPattern: t) >> 2)
        x = y; y = z; z = w
        let v0 = v
        w = v0
        t = (t ^ (t << 1)) ^ v0 ^ (v0 << 4)
        v = t
        addend &+= 362_437
        return t &+ addend
    }

    /// `nextBits(24) / (1 shl 24)`.
    mutating func nextFloat() -> Float {
        Float(Int32(bitPattern: UInt32(bitPattern: nextInt()) >> 8)) / Float(1 << 24)
    }
}
