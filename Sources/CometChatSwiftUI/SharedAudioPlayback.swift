import Foundation
import AVFoundation
import Observation
#if canImport(CometChatUI)
import CometChatUI
#endif
import CometChatCore

/// The Kit's audio engine for the audio and voice-note bubbles — what Compose's bubbles do around
/// `MediaPlayer` (`CometChatAudioBubble.kt:118-262`, `CometChatAudiosBubble.kt:195-302`): a remote
/// file is downloaded into the cache under the bubble's name (`SingleAudio.cacheFileName`,
/// `AudioCard.cacheFileName`) through a `.part` file renamed on completion, so a killed download
/// leaves nothing that passes the cache check; a cached file is played without downloading; a file
/// the player cannot open is evicted and the bubble falls back to its play button. The connected
/// list installs it with `.cometChatAudioPlayback` (plan §7 `message-list/connected`).
///
/// `duration(for:)` is Compose's read-ahead for the audio cards: the remote length, cached per URL
/// when positive (`CometChatAudiosBubble.kt:70-71`, `:226-244`).
public struct CometChatSharedAudioPlayback: AudioPlayback {
    public init() {}

    @MainActor public func makePlayer() -> any MessageAudioPlayer { CometChatAudioFilePlayer() }

    public func duration(for url: URL) async -> TimeInterval? {
        await AudioDurationCache.shared.duration(for: url)
    }
}

/// The remote lengths read so far — Compose's `audioDurationCache`. A failed read is not kept, so
/// the next bubble tries again, as Compose's `containsKey` check does.
actor AudioDurationCache {
    static let shared = AudioDurationCache()
    private var durations: [URL: TimeInterval] = [:]

    func duration(for url: URL) async -> TimeInterval? {
        if let known = durations[url] { return known }
        guard let time = try? await AVURLAsset(url: url).load(.duration), time.isNumeric, time.seconds > 0 else {
            return nil
        }
        durations[url] = time.seconds
        return time.seconds
    }
}

/// One bubble's player over `AVAudioPlayer` — Compose's `AudioBubblePlaybackState` with the
/// bubble's download around it.
@MainActor
@Observable
package final class CometChatAudioFilePlayer: MessageAudioPlayer {

    /// Downloads `source` to `destination`, reporting `0…1` while the size is known; `true` on
    /// success. The seam tests replace, so no test touches the network.
    package typealias Download = @Sendable (_ source: URL, _ destination: URL,
                                            _ progress: @escaping @Sendable (Double) -> Void) async -> Bool

    package private(set) var state: AudioPlaybackState = .idle
    package private(set) var cachedFile: URL?

    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored package private(set) var loading: Task<Void, Never>?
    @ObservationIgnored private let finished = FinishObserver()
    @ObservationIgnored private let directory: URL
    @ObservationIgnored private let download: Download
    @ObservationIgnored private let session: VoiceNoteSession

    /// Compose polls the position every 50 ms (`CometChatAudioBubble.kt:59`).
    static let pollInterval: Duration = .milliseconds(50)

    package init(directory: URL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0],
                 session: VoiceNoteSession = .shared,
                 download: @escaping Download = CometChatAudioFilePlayer.liveDownload) {
        self.directory = directory
        self.session = session
        self.download = download
        finished.onFinish = { [weak self] in self?.didFinish() }
    }

    deinit {
        // A player freed while it held the session must not keep it from being handed back.
        let session = self.session
        Task { @MainActor in session.settle() }
    }

    package func play(_ url: URL) {
        play(url, cacheFileName: url.lastPathComponent.isEmpty ? "audio" : url.lastPathComponent)
    }

    package func play(_ url: URL, cacheFileName: String) {
        if let player {
            guard !player.isPlaying else { return }
            session.take(self)
            player.play()
            state = .playing(position: player.currentTime, duration: player.duration)
            startTicker()
            return
        }
        if case .preparing = state { return }
        if url.isFileURL {
            load(url)
            return
        }
        let target = directory.appendingPathComponent(cacheFileName)
        if Self.hasContent(target) {
            load(target)
            return
        }
        // `onPlayTap` with nothing downloaded (`CometChatAudioBubble.kt:162-183`).
        state = .preparing(.downloading(fraction: nil))
        let download = self.download
        let owner = WeakPlayer(self)
        loading = Task {
            let ok = await download(url, target) { fraction in
                Task { @MainActor in owner.player?.downloaded(fraction) }
            }
            guard let player = owner.player, !Task.isCancelled else { return }
            if ok { player.load(target) } else { player.state = .idle }
        }
    }

    package func pause() {
        guard let player else { return }
        player.pause()
        ticker?.cancel()
        state = .paused(position: player.currentTime, duration: player.duration)
        session.release(self)
    }

    package func seek(to fraction: Double) {
        guard let player else { return }
        player.currentTime = player.duration * min(max(fraction, 0), 1)
        state = player.isPlaying ? .playing(position: player.currentTime, duration: player.duration)
                                 : .paused(position: player.currentTime, duration: player.duration)
    }

    package func stop() {
        loading?.cancel()
        ticker?.cancel()
        guard let player else {
            state = .idle
            return
        }
        player.stop()
        player.currentTime = 0
        state = .stopped(duration: player.duration)
        session.release(self)
    }

    // MARK: - Internals

    /// The download's progress, while it is still under way.
    private func downloaded(_ fraction: Double) {
        guard case .preparing(.downloading) = state else { return }
        state = .preparing(.downloading(fraction: fraction))
    }

    /// `initFromFile` then `play` (`:170-180`); a file the player cannot open is deleted and the
    /// bubble returns to its play button (`onError`, `:171-176`).
    private func load(_ file: URL) {
        state = .preparing(.downloaded(file))
        do {
            let made = try AVAudioPlayer(contentsOf: file)
            made.delegate = finished
            made.prepareToPlay()
            player = made
            cachedFile = file
            session.take(self)
            made.play()
            state = .playing(position: made.currentTime, duration: made.duration)
            startTicker()
        } catch {
            // Only the Kit's own cache entry is evicted, never a file the message points at.
            if file.path.hasPrefix(directory.path) { try? FileManager.default.removeItem(at: file) }
            cachedFile = nil
            player = nil
            state = .idle
            session.release(self)
            CometChatLog.emit(.warning, .data, "audio could not be opened")
        }
    }

    private func startTicker() {
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.pollInterval)
                guard let self, let player = self.player else { return }
                guard player.isPlaying else {
                    // Paused by the system — a call, Siri, another app's audio — not by the
                    // user: the bubble shows paused instead of a frozen "playing"
                    // (uikit-ios#1483 F52).
                    self.state = .paused(position: player.currentTime, duration: player.duration)
                    session.release(self)
                    return
                }
                self.state = .playing(position: player.currentTime, duration: player.duration)
            }
        }
    }

    /// Played to the end: Android's `STOPPED` (`AudioBubblePlaybackState.kt:92-97`).
    private func didFinish() {
        ticker?.cancel()
        guard let player else { return }
        player.currentTime = 0
        state = .stopped(duration: player.duration)
        session.release(self)
    }

    nonisolated private static func hasContent(_ file: URL) -> Bool {
        ((try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) > 0
    }


    /// `downloadFile` (`CometChatAudioBubble.kt:245-264`): into `<name>.part`, renamed on completion;
    /// an HTTP error or an empty body keeps nothing.
    package static let liveDownload: Download = { source, destination, progress in
        let part = destination.appendingPathExtension("part")
        do {
            let (temp, response) = try await URLSession.shared.download(from: source, delegate: DownloadProgress(progress))
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard (200..<300).contains(status) else {
                try? FileManager.default.removeItem(at: temp)
                return false
            }
            try? FileManager.default.removeItem(at: part)
            try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: temp, to: part)
            guard hasContent(part) else {
                try? FileManager.default.removeItem(at: part)
                return false
            }
            try? FileManager.default.removeItem(at: destination)
            try FileManager.default.moveItem(at: part, to: destination)
            return true
        } catch {
            try? FileManager.default.removeItem(at: part)
            CometChatLog.emit(.warning, .data, "audio download failed")
            return false
        }
    }
}

/// A weak reference a `Sendable` closure can carry.
private final class WeakPlayer: Sendable {
    nonisolated(unsafe) weak var player: CometChatAudioFilePlayer?
    init(_ player: CometChatAudioFilePlayer) { self.player = player }
}

/// The voice-note players holding the audio session (uikit-ios#1483 F51). Playback takes it as
/// `.playback`, audible with the silent switch on as Android's media stream is; when the last player
/// pauses, stops, finishes or is freed, the session is handed back with
/// `.notifyOthersOnDeactivation`, so other apps' audio resumes. During a call the session is the
/// call's: a voice note plays inside it and never changes its category, route or activation.
@MainActor
package final class VoiceNoteSession {
    package static let shared = VoiceNoteSession()

    private var holders: [ObjectIdentifier: WeakHolder] = [:]
    private var pendingDeactivation: Task<Void, Never>?
    private let isCallLive: () -> Bool
    private let activate: () -> Void
    private let deactivate: () -> Void

    package init(isCallLive: @escaping () -> Bool = { CallCoordinator.shared.hasLiveCall },
                 activate: @escaping () -> Void = {
                     let session = AVAudioSession.sharedInstance()
                     try? session.setCategory(.playback)
                     try? session.setActive(true)
                 },
                 deactivate: @escaping () -> Void = {
                     try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
                 }) {
        self.isCallLive = isCallLive
        self.activate = activate
        self.deactivate = deactivate
    }

    func take(_ owner: AnyObject) {
        prune()
        guard !isCallLive() else { return }
        pendingDeactivation?.cancel()
        pendingDeactivation = nil
        activate()
        holders[ObjectIdentifier(owner)] = WeakHolder(owner)
    }

    func release(_ owner: AnyObject) {
        guard holders.removeValue(forKey: ObjectIdentifier(owner)) != nil else { return }
        settle()
    }

    /// Hands the session back once no player holds it — a turn later, so a player taking over from
    /// the one just paused keeps it instead of handing it to other apps and taking it back — and
    /// never during a call.
    func settle() {
        prune()
        guard holders.isEmpty, pendingDeactivation == nil else { return }
        pendingDeactivation = Task { @MainActor [weak self] in
            await Task.yield()
            guard let self, !Task.isCancelled else { return }
            self.pendingDeactivation = nil
            self.prune()
            guard self.holders.isEmpty, !self.isCallLive() else { return }
            self.deactivate()
        }
    }

    /// The players holding the session; for tests.
    var holderCount: Int { holders.values.filter { $0.object != nil }.count }
    /// The pending hand-back, joined by tests.
    func awaitSettled() async { await pendingDeactivation?.value }

    private func prune() { holders = holders.filter { $0.value.object != nil } }
}

private final class WeakHolder {
    weak var object: AnyObject?
    init(_ object: AnyObject) { self.object = object }
}

/// `AVAudioPlayerDelegate` needs an `NSObject`; the player hears the end through this.
@MainActor
private final class FinishObserver: NSObject, AVAudioPlayerDelegate {
    var onFinish: (() -> Void)?

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.onFinish?() }
    }
}

/// The download's progress, while its size is known (`onProgress`, `:255-257`).
private final class DownloadProgress: NSObject, URLSessionDownloadDelegate, Sendable {
    private let report: @Sendable (Double) -> Void

    init(_ report: @escaping @Sendable (Double) -> Void) { self.report = report }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard totalBytesExpectedToWrite > 0 else { return }
        report(min(max(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite), 0), 1))
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {}
}
