import UIKit
import AVFoundation
import CometChatCore

/// The list's audio engine — Android's `AudioBubbleStateManager` with one player playing at a time
/// (chatuikit-core `AudioBubbleStateManager.kt`): a player per `AudioPlaybackKey`, the file fetched
/// into the caches directory under the bubble's cache name, then played with `AVAudioPlayer`. Every
/// bubble draws the key's `AudioPlaybackState` and nothing else (bubbles.md B6).
///
/// The position is read at the Kotlin toolkit's cadence per bubble — 50 ms for the single bubble
/// (`audiobubble/CometChatAudioBubble.kt:57`), 200 ms for an audio card
/// (`audiosbubble/CometChatAudiosBubble.kt:703`) — through `AudioBubbleBehavior.uiKit`.
///
/// It keeps the SwiftUI engine's safeguards (`CometChatSwiftUI/SharedAudioPlayback.swift`): the
/// audio session is activated before every play and handed back when playback stops or ends; only
/// an HTTP 200 with a body is kept; a file the player cannot open is evicted, so the next tap
/// downloads it again.
@MainActor
final class MessageAudioPlayer: NSObject, AVAudioPlayerDelegate {
    /// Downloads `url` to a temporary file — `URLSession.shared`, or a test's server.
    typealias Download = @Sendable (_ url: URL) async throws -> (URL, URLResponse)
    /// Opens one file's player — `AVAudioPlayer`, or a test's.
    typealias MakePlayer = @MainActor (_ file: URL) throws -> any MessageAudioFilePlayer
    /// The audio session — `AVAudioSession.sharedInstance()`, or a test's. Asked for only when a
    /// note plays or stops, so building a list never wakes the audio system.
    typealias Session = @MainActor () -> any MessageAudioSession

    /// The Kit's download cache, `Caches/CometChatAudio`.
    nonisolated static let cacheDirectory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("CometChatAudio", isDirectory: true)

    private(set) var states: [AudioPlaybackKey: AudioPlaybackState] = [:]
    private var players: [AudioPlaybackKey: any MessageAudioFilePlayer] = [:]
    private var observers: [AudioPlaybackKey: [UUID: (AudioPlaybackState) -> Void]] = [:]
    private var current: AudioPlaybackKey?
    private var timer: Timer?
    private var downloads: [AudioPlaybackKey: Task<Void, Never>] = [:]
    /// Remote lengths read ahead, as Kotlin's LRU `durationCache` keeps them (`:706-712`).
    private var durations: [URL: TimeInterval] = [:]
    private let directory: URL
    private let download: Download
    private let session: Session
    private let makePlayer: MakePlayer
    /// Whether this engine activated the session and has not handed it back yet.
    private var holdsSession = false

    /// The list's engine: downloads into `directory` through `download`, plays with `makePlayer`
    /// under `session`. The defaults are the live ones; tests pass their own.
    init(directory: URL = MessageAudioPlayer.cacheDirectory,
         download: @escaping Download = { try await URLSession.shared.download(from: $0) },
         session: @escaping Session = { AVAudioSession.sharedInstance() },
         makePlayer: @escaping MakePlayer = { try AVAudioPlayer(contentsOf: $0) }) {
        self.directory = directory
        self.download = download
        self.session = session
        self.makePlayer = makePlayer
    }

    func state(_ key: AudioPlaybackKey) -> AudioPlaybackState { states[key] ?? .idle }

    /// Calls `handler` on every change of `key`'s state; returns the token for ``removeObserver(_:_:)``.
    func observe(_ key: AudioPlaybackKey, _ handler: @escaping (AudioPlaybackState) -> Void) -> UUID {
        let id = UUID()
        observers[key, default: [:]][id] = handler
        return id
    }

    func removeObserver(_ key: AudioPlaybackKey, _ id: UUID) {
        observers[key]?[id] = nil
    }

    private func set(_ key: AudioPlaybackKey, _ state: AudioPlaybackState) {
        states[key] = state
        observers[key]?.values.forEach { $0(state) }
    }

    /// Test seam — puts `key` in `state` with no file behind it, so a bubble can be bound against a
    /// player that is already running (what a recycled row meets).
    func setForTesting(_ key: AudioPlaybackKey, _ state: AudioPlaybackState) { set(key, state) }

    /// Play, pause or resume `key` — starting it pauses whichever other key was playing.
    func toggle(_ key: AudioPlaybackKey, url: URL?, cacheName: String) {
        switch state(key) {
        case .playing:
            players[key]?.pause()
            set(key, .paused(position: players[key]?.currentTime ?? 0, duration: players[key]?.duration ?? 0))
            stopTimer()
        case .paused, .stopped:
            start(key)
        case .preparing:
            break
        case .idle, .failed:
            guard let url else { return }
            set(key, .preparing(.downloading(fraction: nil)))
            let directory = self.directory, download = self.download
            downloads[key] = Task { [weak self] in
                let file = await Self.fetch(url, cacheName: cacheName, into: directory, download: download)
                guard let self, !Task.isCancelled else { return }
                self.downloads[key] = nil
                guard let file else {
                    self.set(key, .failed)
                    return
                }
                self.open(key, file, cached: !url.isFileURL)
            }
        }
    }

    /// Opens `file` for `key` and plays it. A file the player cannot open or prepare is evicted when
    /// it is the Kit's own cache entry — never a file the message points at — so the next tap
    /// downloads it again instead of failing on the same bytes for good.
    private func open(_ key: AudioPlaybackKey, _ file: URL, cached: Bool) {
        guard let player = try? makePlayer(file), player.prepareToPlay() else {
            if cached { try? FileManager.default.removeItem(at: file) }
            CometChatLog.emit(.warning, .data, "voice note could not be opened")
            set(key, .failed)
            return
        }
        player.delegate = self
        players[key] = player
        set(key, .preparing(.downloaded(file)))
        start(key)
    }

    func seek(_ key: AudioPlaybackKey, fraction: Double) {
        guard let player = players[key] else { return }
        player.currentTime = player.duration * min(max(fraction, 0), 1)
        switch state(key) {
        case .playing: set(key, .playing(position: player.currentTime, duration: player.duration))
        default: set(key, .paused(position: player.currentTime, duration: player.duration))
        }
    }

    /// The remote file's length, read once and remembered — Kotlin's `preloadDuration`, which asks
    /// `MediaMetadataRetriever` on a background thread and caches the answer per URL
    /// (`audiosbubble/CometChatAudiosBubble.kt:560-588`), so an idle card shows `00:00/00:32` before
    /// the first play. `nil` when the length cannot be read.
    func duration(for url: URL) async -> TimeInterval? {
        if let known = durations[url] { return known }
        let seconds = await Self.readDuration(url)
        guard let seconds, seconds > 0 else { return nil }
        durations[url] = seconds
        return seconds
    }

    nonisolated private static func readDuration(_ url: URL) async -> TimeInterval? {
        let asset = AVURLAsset(url: url)
        guard let duration = try? await asset.load(.duration) else { return nil }
        let seconds = CMTimeGetSeconds(duration)
        return seconds.isFinite && seconds > 0 ? seconds : nil
    }

    /// Stops everything — the list going away — and hands the audio session back.
    func stopAll() {
        players.values.forEach { $0.stop() }
        downloads.values.forEach { $0.cancel() }
        stopTimer()
        for key in states.keys where states[key]?.isPlaying == true {
            set(key, .paused(position: players[key]?.currentTime ?? 0, duration: players[key]?.duration ?? 0))
        }
        releaseSession()
    }

    private func start(_ key: AudioPlaybackKey) {
        if let playing = current, playing != key, let other = players[playing], other.isPlaying {
            other.pause()
            set(playing, .paused(position: other.currentTime, duration: other.duration))
        }
        guard let player = players[key] else { return }
        stopTimer()
        activateSession()
        guard player.play() else {
            // Nothing plays: the session goes back, and the next tap opens the file again.
            players[key] = nil
            if current == key { current = nil }
            releaseSession()
            CometChatLog.emit(.warning, .data, "voice note did not start playing")
            set(key, .failed)
            return
        }
        current = key
        set(key, .playing(position: player.currentTime, duration: player.duration))
        timer = Timer.scheduledTimer(withTimeInterval: AudioBubbleView.behavior.pollInterval(for: key),
                                     repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let key = self.current, let p = self.players[key], p.isPlaying else { return }
                self.set(key, .playing(position: p.currentTime, duration: p.duration))
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    /// Takes the session for playback before every play: whatever ran before — the composer's
    /// recorder (`InlineAudioRecording.swift:517`), a call, the media viewer — may have left it
    /// deactivated or in another category.
    private func activateSession() {
        do {
            let session = session()
            try session.setCategory(.playback)
            try session.setActive(true, options: [])
            holdsSession = true
        } catch {
            CometChatLog.emit(.warning, .data, "voice note: the audio session could not be activated")
        }
    }

    /// Hands the session back so other apps' audio resumes — only when this engine took it and
    /// none of its players is still playing.
    private func releaseSession() {
        guard holdsSession, !players.values.contains(where: { $0.isPlaying }) else { return }
        holdsSession = false
        try? session().setActive(false, options: .notifyOthersOnDeactivation)
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let id = ObjectIdentifier(player)
        MainActor.assumeIsolated {
            guard let (key, held) = players.first(where: { ObjectIdentifier($0.value) == id }) else { return }
            held.currentTime = 0
            // A late end of a note another one already paused leaves the playing one's timer alone.
            if current == key {
                stopTimer()
                current = nil
            }
            set(key, .stopped(duration: held.duration))
            releaseSession()
        }
    }

    /// The file under `directory` as `cacheName` — the Kotlin engine's temp download then rename, so
    /// a half-written file is never played. A cached file counts only when it has bytes; a download
    /// is kept only when it is an HTTP 200 with a body, so an error page or an empty reply never
    /// becomes the note's file.
    nonisolated static func fetch(_ url: URL, cacheName: String, into directory: URL,
                                  download: Download) async -> URL? {
        if url.isFileURL { return url }
        let destination = directory.appendingPathComponent(cacheName.replacingOccurrences(of: "/", with: "_"))
        if hasContent(destination) { return destination }
        do {
            let (temp, response) = try await download(url)
            defer { try? FileManager.default.removeItem(at: temp) }
            guard (response as? HTTPURLResponse)?.statusCode == 200, hasContent(temp) else {
                CometChatLog.emit(.warning, .data, "voice note download failed")
                return nil
            }
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try? FileManager.default.removeItem(at: destination)
            try FileManager.default.moveItem(at: temp, to: destination)
            return destination
        } catch {
            CometChatLog.emit(.warning, .data, "voice note download failed")
            return nil
        }
    }

    nonisolated private static func hasContent(_ file: URL) -> Bool {
        ((try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) > 0
    }
}

/// What the engine asks of one file's player — `AVAudioPlayer`'s own calls, so a test can play
/// without audio hardware and make a play or a prepare fail.
@MainActor
protocol MessageAudioFilePlayer: AnyObject {
    var delegate: (any AVAudioPlayerDelegate)? { get set }
    var currentTime: TimeInterval { get set }
    var duration: TimeInterval { get }
    var isPlaying: Bool { get }
    func prepareToPlay() -> Bool
    func play() -> Bool
    func pause()
    func stop()
}

extension AVAudioPlayer: MessageAudioFilePlayer {}

/// What the engine asks of the app's audio session — `AVAudioSession`'s own calls, so a test can
/// see the session taken before a play and handed back after.
@MainActor
protocol MessageAudioSession: AnyObject {
    func setCategory(_ category: AVAudioSession.Category) throws
    func setActive(_ active: Bool, options: AVAudioSession.SetActiveOptions) throws
}

extension AVAudioSession: MessageAudioSession {}
