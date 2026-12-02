import SwiftUI
import CometChatCore

// The media bubbles' sources beyond `ImageSource` — the L1 half (plan §7,
// `message-list/media-sources`; bubbles.md B6). The pure bubbles never decode a video or play
// a sound themselves: they ask the environment, and the defaults never load, so every state —
// loading, loaded, failed, downloading, playing — renders from fixtures. The connected toolkit
// supplies the real sources.

// MARK: - Video posters

/// The first frame a video bubble shows before it plays.
public protocol VideoPosterSource: Sendable {
    /// `nil` when there is no poster — the bubble draws its placeholder.
    func poster(for url: URL) async -> Image?
    /// The video's length in seconds, for a video tile's duration pill — Android reads it with the
    /// same retriever as the frame (`MultiAttachmentBubbleUtils.kt:701-716`). `nil` when unknown,
    /// which hides the pill. Defaults to `nil`.
    func duration(for url: URL) async -> TimeInterval?
}

extension VideoPosterSource {
    public func duration(for url: URL) async -> TimeInterval? { nil }
}

/// Default: no poster, ever — the placeholder, which is a valid final state.
public struct NoVideoPosterSource: VideoPosterSource {
    public init() {}
    public func poster(for url: URL) async -> Image? { nil }
}

extension EnvironmentValues {
    @Entry public var cometChatVideoPosterSource: any VideoPosterSource = NoVideoPosterSource()
}

extension View {
    /// Supplies the posters video bubbles draw.
    public func cometChatVideoPosterSource(_ source: any VideoPosterSource) -> some View {
        environment(\.cometChatVideoPosterSource, source)
    }
}

// MARK: - Audio playback

/// One audio bubble's player. Observable, so the bubble follows its state.
@MainActor
public protocol MessageAudioPlayer: AnyObject, Observable {
    var state: AudioPlaybackState { get }
    /// Starts, or resumes, `url` — a remote file is fetched first (`.preparing`).
    func play(_ url: URL)
    /// ``play(_:)``, told the name the bubble caches a download under — `SingleAudio.cacheFileName`,
    /// `AudioCard.cacheFileName` (Compose's `"${id}_${fileName}"`). Defaults to ``play(_:)``.
    func play(_ url: URL, cacheFileName: String)
    func pause()
    /// Seeks to `fraction` (`0...1`) of the duration.
    func seek(to fraction: Double)
    /// The bubble left the screen or another bubble started playing.
    func stop()
    /// The downloaded file, once there is one — the voice note re-seeds its waveform with its path
    /// (`CometChatAudioBubble.kt:126`, `:172`; android-bugs.md L144). Defaults to `nil`.
    var cachedFile: URL? { get }
}

extension MessageAudioPlayer {
    public var cachedFile: URL? { nil }
    public func play(_ url: URL, cacheFileName: String) { play(url) }
}

/// Makes the player for an audio or voice-note bubble.
public protocol AudioPlayback: Sendable {
    @MainActor func makePlayer() -> any MessageAudioPlayer
    /// A remote file's length in seconds, read ahead so an audio card shows "00:00/00:32" before
    /// its first play — Compose's `MediaMetadataRetriever` preload, cached per URL
    /// (`CometChatAudiosBubble.kt:70-71`, `:226-244`). `nil` when unknown. Defaults to `nil`.
    func duration(for url: URL) async -> TimeInterval?
}

extension AudioPlayback {
    public func duration(for url: URL) async -> TimeInterval? { nil }
}

/// Default: a player that stays idle — the play button, never a sound.
public struct NoAudioPlayback: AudioPlayback {
    public init() {}
    @MainActor public func makePlayer() -> any MessageAudioPlayer { IdleAudioPlayer() }
}

@MainActor
@Observable
final class IdleAudioPlayer: MessageAudioPlayer {
    var state: AudioPlaybackState { .idle }
    func play(_ url: URL) {}
    func pause() {}
    func seek(to fraction: Double) {}
    func stop() {}
}

extension EnvironmentValues {
    @Entry public var cometChatAudioPlayback: any AudioPlayback = NoAudioPlayback()
}

extension View {
    /// Supplies the players audio and voice-note bubbles play with.
    public func cometChatAudioPlayback(_ playback: any AudioPlayback) -> some View {
        environment(\.cometChatAudioPlayback, playback)
    }
}

// MARK: - The players the audio bubbles share

/// Every audio bubble's player, by ``AudioPlaybackKey`` — Android's `AudioBubbleStateManager`
/// (`AudioBubbleStateManager.kt:9-33`): a bubble's player outlives the bubble, so a row scrolled
/// away and back finds its position, and only one plays at a time (`pauseAllExcept`,
/// `AudioBubblePlaybackState.kt:108`). Players are made by the environment's ``AudioPlayback`` on
/// first use. Keys are Android's, defects included: unsent messages share one player (L18), and
/// so does the same file in two messages' cards (L140).
@MainActor
public final class AudioBubblePlayers {
    /// The list's default, one for the app — Android's singleton.
    nonisolated public static let shared = AudioBubblePlayers()

    private var players: [AudioPlaybackKey: any MessageAudioPlayer] = [:]

    nonisolated public init() {}

    /// `key`'s player, made by `playback` the first time — `getOrCreate` (`:13-15`).
    public func player(for key: AudioPlaybackKey, playback: any AudioPlayback) -> any MessageAudioPlayer {
        if let existing = players[key] { return existing }
        let made = playback.makePlayer()
        players[key] = made
        return made
    }

    /// `key`'s player if one was made — `peek` (`:18`).
    public func peek(_ key: AudioPlaybackKey) -> (any MessageAudioPlayer)? { players[key] }

    /// Plays `key`'s player from `url`, pausing every other one that plays first. `cacheFileName`,
    /// when given, is the name the player caches a download under.
    public func play(_ key: AudioPlaybackKey, url: URL, cacheFileName: String? = nil) {
        for (other, player) in players where other != key && player.state.isPlaying { player.pause() }
        if let cacheFileName { players[key]?.play(url, cacheFileName: cacheFileName) } else { players[key]?.play(url) }
    }

    /// Stops and forgets `key`'s player — `remove` (`:32`).
    public func remove(_ key: AudioPlaybackKey) { players.removeValue(forKey: key)?.stop() }

    /// Stops and forgets every player — `clearAll` (`:26-30`).
    public func clearAll() {
        players.values.forEach { $0.stop() }
        players.removeAll()
    }
}

extension EnvironmentValues {
    /// The players the audio and voice-note bubbles share; ``AudioBubblePlayers/shared`` by default.
    @Entry public var cometChatAudioBubblePlayers: AudioBubblePlayers = .shared
}
