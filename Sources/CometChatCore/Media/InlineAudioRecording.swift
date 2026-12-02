import Foundation
import AVFoundation

/// What the recording engine reports — Android's `InlineAudioRecorderCallback`
/// (`chatuikit-compose/…/inlineaudiorecorder/utils/InlineAudioRecorderManager.kt`). Every
/// call arrives on the main actor.
@MainActor
public protocol InlineAudioRecordingDelegate: AnyObject {
    /// The recorded duration so far, in milliseconds — every 100 ms while recording.
    func onDurationUpdate(_ durationMs: Int64)
    /// The latest amplitude, 0…1 — every 100 ms while recording.
    func onAmplitudeUpdate(_ amplitude: Float)
    /// The engine's own status changed.
    func onStatusChange(_ status: InlineAudioRecorderStatus)
    /// Recording finished with a non-empty file.
    func onRecordingComplete(file: URL, durationMs: Int64, amplitudes: [Float])
    /// The playback position, in milliseconds — every 100 ms while playing.
    func onPlaybackPositionUpdate(_ positionMs: Int64)
    /// Playback reached the end.
    func onPlaybackComplete()
    /// Something failed.
    func onError(_ message: String)
}

/// The inline recorder's engine — Android's `InlineAudioRecorderManager`: records, pauses,
/// resumes and stops; plays back, pauses and seeks; and reports through its delegate. Each
/// toolkit drives it and mirrors what it reports into ``InlineAudioRecorderStore``, as the
/// Android toolkits mirror their manager into the view model. ``AVInlineAudioRecorder`` is
/// the Kit's; a test injects its own.
@MainActor
public protocol InlineAudioRecording: AnyObject {
    /// Receives every report. Held weakly.
    var delegate: (any InlineAudioRecordingDelegate)? { get set }
    /// The engine's status.
    var currentStatus: InlineAudioRecorderStatus { get }
    /// The recorded file, until deleted, released or marked submitted. A recording resumed
    /// after a stop is in several parts: then it is `nil` until ``stopRecording()`` combines
    /// them into one file.
    var recordedFile: URL? { get }
    /// The recorded duration, in milliseconds — every part's, when resumed after a stop.
    var recordingDurationMs: Int64 { get }
    /// Every amplitude captured while recording, each 0…1, oldest first — every part's.
    var amplitudeHistory: [Float] { get }
    /// Whether the recording is playing back.
    var isPlaying: Bool { get }
    /// `idle` → `recording`. `false` when not idle or when recording cannot start.
    func startRecording() -> Bool
    /// `recording` → `paused`.
    func pauseRecording() -> Bool
    /// `paused` → `recording`; or `completed` or `playing` → `recording` until the file is
    /// marked submitted, stopping playback and recording a new part that ``stopRecording()``
    /// appends to the file.
    func resumeRecording() -> Bool
    /// `recording` or `paused` → `completed`; the file once it has bytes — every part
    /// combined into one, in order — else `nil`.
    func stopRecording() async -> URL?
    /// Stops everything, deletes the file and every part, back to `idle`.
    func deleteRecording()
    /// `completed` → `playing`.
    func startPlayback()
    /// `playing` → `completed`.
    func pausePlayback()
    /// Seeks, clamped to the recording.
    func seekTo(_ positionMs: Int64)
    /// The playback position, in milliseconds.
    func playbackPosition() -> Int64
    /// Keeps the file from deletion on ``release()`` — call once it has been sent. The
    /// recording can no longer be resumed.
    func markAsSubmitted()
    /// Stops everything and deletes an unsent file and every part.
    func release()
}

/// The Kit's recording engine: `AVAudioRecorder` and `AVAudioPlayer`, a port of Android's
/// `InlineAudioRecorderManager` — AAC in an `.m4a` at 44.1 kHz and 128 kbps in the caches
/// directory; duration and amplitude polled every 100 ms, the amplitude as the square root
/// of the normalised power so quiet sounds show; the playback position polled every 100 ms;
/// a stopped file waited for up to 500 ms until it has bytes. Android's audio focus is the
/// audio session here: `.playAndRecord` while recording, deactivated after.
///
/// A stopped recording can be resumed until it is sent (``resumeRecording()``), so the user can
/// play back what is recorded so far and then go on. `AVAudioRecorder` writes a playable file
/// only on `stop()` and cannot append to it afterwards, so each resume records a new part to
/// its own file; ``stopRecording()`` combines the parts in order into one `.m4a`
/// (`AVMutableComposition`, exported with the Apple M4A preset: AAC at the parts' 44.1 kHz mono).
/// A recording in one part is today's file as is — nothing is exported. The duration and the
/// amplitudes run on across the parts.
///
/// Recording needs the app's microphone permission (`NSMicrophoneUsageDescription`); asking
/// for it is the toolkit's job, as on Android.
@MainActor
public final class AVInlineAudioRecorder: InlineAudioRecording {

    static let pollInterval: Duration = .milliseconds(100)
    static let flushPollMilliseconds = 50
    static let flushTimeoutMilliseconds = 500

    /// Receives every report; cleared by ``release()``.
    public weak var delegate: (any InlineAudioRecordingDelegate)?
    /// The engine's status.
    public private(set) var currentStatus: InlineAudioRecorderStatus = .idle
    /// The `.m4a` in the caches directory, until deleted, released or marked submitted: the
    /// first part's file, or — once ``stopRecording()`` has combined several parts — the
    /// combined file. `nil` while a later part is recording.
    public private(set) var recordedFile: URL?
    /// The recorded duration, in milliseconds, excluding paused time, across every part.
    public private(set) var recordingDurationMs: Int64 = 0
    /// Every amplitude captured while recording, each 0…1, oldest first, across every part.
    public private(set) var amplitudeHistory: [Float] = []

    /// Makes the recorder for one part — `AVAudioRecorder`, or a test's.
    typealias MakePartRecorder = @MainActor (_ file: URL, _ settings: [String: Any]) throws -> any InlineAudioPartRecorder

    /// AAC in an `.m4a`, 44.1 kHz mono at 128 kbps — every part's settings.
    static let recordingSettings: [String: Any] = [
        AVFormatIDKey: kAudioFormatMPEG4AAC,
        AVSampleRateKey: 44_100,
        AVNumberOfChannelsKey: 1,
        AVEncoderBitRateKey: 128_000,
    ]

    private let makePartRecorder: MakePartRecorder
    private var audioRecorder: (any InlineAudioPartRecorder)?
    /// Every part's file, in recording order; the last is being recorded while `isRecording`.
    private var parts: [URL] = []
    /// The parts combined by the last ``stopRecording()``, until a resume makes it stale.
    private var combinedFile: URL?
    /// The first part's file name without its extension; later parts and the combined file
    /// add to it.
    private var baseName = ""
    private var player: AVAudioPlayer?
    private var isRecording = false
    private var isPaused = false
    private var startTime = Date()
    private var pausedDuration: Int64 = 0
    private var recordingTicker: Task<Void, Never>?
    private var playbackTicker: Task<Void, Never>?
    private var playbackFinished: PlaybackFinished?

    /// An idle engine; nothing is recorded or activated until ``startRecording()``.
    public init() {
        makePartRecorder = { file, settings in try AVAudioRecorder(url: file, settings: settings) }
    }

    /// An idle engine whose parts are recorded by `makePartRecorder` — for tests.
    init(makePartRecorder: @escaping MakePartRecorder) {
        self.makePartRecorder = makePartRecorder
    }

    /// Whether the player is playing.
    public var isPlaying: Bool { player?.isPlaying == true }

    // MARK: Recording

    /// `idle` → `recording`: activates the audio session and records to a new file. A
    /// failure reports `onError`, moves to `error` and returns `false`.
    public func startRecording() -> Bool {
        guard currentStatus == .idle else { return false }
        baseName = "inline_audio_\(Int64(Date().timeIntervalSince1970 * 1000))"
        let file = Self.cachesFile(baseName)
        do {
            try beginPart(file)
            recordedFile = file
        } catch {
            delegate?.onError("Failed to start recording: \(error.localizedDescription)")
            setStatus(.error)
            deactivateSession()
            return false
        }
        isRecording = true
        isPaused = false
        startTime = Date()
        pausedDuration = 0
        recordingDurationMs = 0
        amplitudeHistory = []
        setStatus(.recording)
        startRecordingTicker()
        return true
    }

    /// `recording` → `paused`, reporting the duration so far.
    public func pauseRecording() -> Bool {
        guard currentStatus == .recording, isRecording, !isPaused else { return false }
        pausedDuration += elapsedSinceStart()
        recordingDurationMs = pausedDuration
        audioRecorder?.pause()
        isPaused = true
        stopRecordingTicker()
        setStatus(.paused)
        delegate?.onDurationUpdate(recordingDurationMs)
        return true
    }

    /// `paused` → `recording`, the same part going on. Or, once stopped and until marked
    /// submitted, `completed` or `playing` → `recording`: playback stops and a new part
    /// starts, which the next ``stopRecording()`` appends; the duration and the amplitudes run
    /// on from where they were. A recorder that refuses to resume reports `onError` and moves
    /// to `error`.
    public func resumeRecording() -> Bool {
        switch currentStatus {
        case .paused where isRecording && isPaused:
            guard audioRecorder?.record() == true else { return failResume() }
        case .completed, .playing:
            guard recordedFile != nil, !parts.isEmpty else { return false }
            releasePlayer()
            removeCombinedFile()
            do {
                try beginPart(Self.cachesFile("\(baseName)_part\(parts.count + 1)"))
            } catch {
                deactivateSession()
                return failResume()
            }
            recordedFile = nil
            pausedDuration = recordingDurationMs
            isRecording = true
        default:
            return false
        }
        startTime = Date()
        isPaused = false
        setStatus(.recording)
        startRecordingTicker()
        return true
    }

    /// `recording` or `paused` → `completed`, deactivating the audio session; then waits up
    /// to 500 ms for the part just stopped to have bytes. One part is the file; several are
    /// combined into one, in order — a part that stayed empty left out. Reports
    /// `onRecordingComplete` and returns the file, or `nil` if nothing has bytes. A failed
    /// combination reports `onError` and moves to `error`.
    public func stopRecording() async -> URL? {
        guard currentStatus == .recording || currentStatus == .paused else { return nil }
        if !isPaused { recordingDurationMs = pausedDuration + elapsedSinceStart() }
        audioRecorder?.stop()
        audioRecorder = nil
        isRecording = false
        isPaused = false
        stopRecordingTicker()
        deactivateSession()
        setStatus(.completed)

        guard let last = parts.last else { return nil }
        var waited = 0
        while !Self.hasBytes(last) && waited < Self.flushTimeoutMilliseconds {
            try? await Task.sleep(for: .milliseconds(Self.flushPollMilliseconds))
            waited += Self.flushPollMilliseconds
        }
        // A deletion, release or resume while waiting has taken this recording over.
        guard parts.last == last else { return nil }
        if parts.count > 1 {
            for part in parts where !Self.hasBytes(part) { try? FileManager.default.removeItem(at: part) }
            parts.removeAll { !Self.hasBytes($0) }
        }
        guard let first = parts.first, Self.hasBytes(first) else { return nil }
        let file: URL
        if parts.count == 1 {
            file = first
        } else {
            let sources = parts
            let output = Self.cachesFile("\(baseName)_combined\(sources.count)")
            let failure: (any Error)?
            do {
                try await Self.combine(sources, into: output)
                failure = nil
            } catch {
                failure = error
            }
            guard failure == nil, parts == sources else {
                try? FileManager.default.removeItem(at: output)
                // Unless a deletion, release or resume took the recording over meanwhile.
                if let failure, parts == sources {
                    delegate?.onError("Failed to combine recording: \(failure.localizedDescription)")
                    setStatus(.error)
                }
                return nil
            }
            combinedFile = output
            file = output
        }
        recordedFile = file
        delegate?.onRecordingComplete(file: file, durationMs: recordingDurationMs, amplitudes: amplitudeHistory)
        return file
    }

    /// Stops recording and playback, deletes the file and every part, resets to `idle` and
    /// reports a zero duration, amplitude and position.
    public func deleteRecording() {
        if isRecording { audioRecorder?.stop() }
        audioRecorder = nil
        isRecording = false
        isPaused = false
        releasePlayer()
        stopRecordingTicker()
        deleteFile()
        recordingDurationMs = 0
        pausedDuration = 0
        amplitudeHistory = []
        setStatus(.idle)
        delegate?.onDurationUpdate(0)
        delegate?.onAmplitudeUpdate(0)
        delegate?.onPlaybackPositionUpdate(0)
        deactivateSession()
    }

    // MARK: Playback

    /// `completed` → `playing`, from the current position. A player that cannot start
    /// reports `onError` and stays `completed`.
    public func startPlayback() {
        guard currentStatus == .completed, let file = recordedFile else { return }
        do {
            if player == nil {
                let made = try AVAudioPlayer(contentsOf: file)
                let finished = PlaybackFinished { [weak self] in self?.handlePlaybackCompletion() }
                made.delegate = finished
                playbackFinished = finished
                made.prepareToPlay()
                player = made
            }
            try AVAudioSession.sharedInstance().setActive(true)
            player?.play()
        } catch {
            delegate?.onError("Failed to start playback: \(error.localizedDescription)")
            releasePlayer()
            return
        }
        setStatus(.playing)
        startPlaybackTicker()
    }

    /// `playing` → `completed`, keeping the position.
    public func pausePlayback() {
        guard currentStatus == .playing else { return }
        player?.pause()
        stopPlaybackTicker()
        setStatus(.completed)
    }

    /// Seeks while `completed` or `playing`, clamped to the recording, and reports the
    /// position.
    public func seekTo(_ positionMs: Int64) {
        guard currentStatus == .completed || currentStatus == .playing else { return }
        let clamped = min(max(positionMs, 0), recordingDurationMs)
        player?.currentTime = TimeInterval(clamped) / 1000
        delegate?.onPlaybackPositionUpdate(clamped)
    }

    /// The player's position, in milliseconds; `0` with no player.
    public func playbackPosition() -> Int64 {
        Int64((player?.currentTime ?? 0) * 1000)
    }

    /// Forgets the file, so ``release()`` and ``deleteRecording()`` leave it on disk, and ends
    /// the recording: it can no longer be resumed. The parts a combined file was made from
    /// are deleted now — the file holds them all.
    public func markAsSubmitted() {
        guard let sent = recordedFile else { return }
        for file in ownedFiles where file != sent { try? FileManager.default.removeItem(at: file) }
        parts = []
        combinedFile = nil
        recordedFile = nil
    }

    /// Stops recording and playback, deletes an unsent file and every part, deactivates the
    /// audio session, returns to `idle` without reporting it, and drops the delegate.
    public func release() {
        if isRecording { audioRecorder?.stop() }
        audioRecorder = nil
        isRecording = false
        isPaused = false
        releasePlayer()
        stopRecordingTicker()
        deleteFile()
        recordingDurationMs = 0
        pausedDuration = 0
        amplitudeHistory = []
        deactivateSession()
        currentStatus = .idle
        delegate = nil
    }

    // MARK: Private

    /// Activates the audio session and records `file` as the next part.
    private func beginPart(_ file: URL) throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        try session.setActive(true)
        let recorder = try makePartRecorder(file, Self.recordingSettings)
        recorder.isMeteringEnabled = true
        guard recorder.record() else { throw CometChatError(code: "RECORDING_ERROR", message: "record() refused") }
        audioRecorder = recorder
        parts.append(file)
    }

    private func failResume() -> Bool {
        delegate?.onError("Failed to resume recording")
        setStatus(.error)
        return false
    }

    /// Every file this engine has written and not handed over.
    private var ownedFiles: [URL] { parts + (combinedFile.map { [$0] } ?? []) }

    private func removeCombinedFile() {
        if let combinedFile { try? FileManager.default.removeItem(at: combinedFile) }
        combinedFile = nil
    }

    /// `name`.m4a in the caches directory.
    private static func cachesFile(_ name: String) -> URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("\(name).m4a")
    }

    /// Writes `parts`, in order, into one `.m4a` at `output`: an `AVMutableComposition` of
    /// the parts end to end, exported with the Apple M4A preset — AAC, keeping the parts' sample
    /// rate and channel. (Passthrough refuses to join AAC parts.)
    nonisolated static func combine(_ parts: [URL], into output: URL) async throws {
        let composition = AVMutableComposition()
        var cursor = CMTime.zero
        for part in parts {
            let asset = AVURLAsset(url: part)
            let duration = try await asset.load(.duration)
            try await composition.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: asset, at: cursor)
            cursor = CMTimeAdd(cursor, duration)
        }
        guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetAppleM4A) else {
            throw CometChatError(code: "RECORDING_ERROR", message: "export unavailable")
        }
        try? FileManager.default.removeItem(at: output)
        try await export.export(to: output, as: .m4a)
    }

    private func setStatus(_ status: InlineAudioRecorderStatus) {
        currentStatus = status
        delegate?.onStatusChange(status)
    }

    private func elapsedSinceStart() -> Int64 {
        Int64(Date().timeIntervalSince(startTime) * 1000)
    }

    private func startRecordingTicker() {
        recordingTicker?.cancel()
        recordingTicker = Task { [weak self] in
            while !Task.isCancelled {
                self?.recordingTick()
                try? await Task.sleep(for: Self.pollInterval)
            }
        }
    }

    private func stopRecordingTicker() {
        recordingTicker?.cancel()
        recordingTicker = nil
    }

    func recordingTick() {
        guard isRecording, !isPaused, let recorder = audioRecorder else { return }
        recordingDurationMs = pausedDuration + elapsedSinceStart()
        delegate?.onDurationUpdate(recordingDurationMs)
        recorder.updateMeters()
        let amplitude = Self.processAmplitude(power: recorder.peakPower(forChannel: 0))
        amplitudeHistory.append(amplitude)
        delegate?.onAmplitudeUpdate(amplitude)
    }

    /// Android normalises the peak amplitude to 0…1 and takes its square root
    /// (`processAmplitude`); `AVAudioRecorder` reports decibels, converted to linear first.
    nonisolated static func processAmplitude(power: Float) -> Float {
        let linear = min(max(pow(10, power / 20), 0), 1)
        return min(max(linear.squareRoot(), 0), 1)
    }

    private func startPlaybackTicker() {
        playbackTicker?.cancel()
        playbackTicker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.pollInterval)
                guard let self, self.isPlaying else { return }
                self.delegate?.onPlaybackPositionUpdate(self.playbackPosition())
            }
        }
    }

    private func stopPlaybackTicker() {
        playbackTicker?.cancel()
        playbackTicker = nil
    }

    private func handlePlaybackCompletion() {
        stopPlaybackTicker()
        player?.currentTime = 0
        currentStatus = .completed
        delegate?.onPlaybackPositionUpdate(0)
        delegate?.onPlaybackComplete()
        delegate?.onStatusChange(.completed)
    }

    private func releasePlayer() {
        player?.stop()
        player = nil
        playbackFinished = nil
        stopPlaybackTicker()
    }

    /// Deletes every part and the combined file — or only the unsent ones' remains, once
    /// ``markAsSubmitted()`` has handed the file over.
    private func deleteFile() {
        for file in ownedFiles { try? FileManager.default.removeItem(at: file) }
        parts = []
        combinedFile = nil
        recordedFile = nil
    }

    private func deactivateSession() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    nonisolated static func hasBytes(_ file: URL) -> Bool {
        return ((try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) > 0
    }
}

/// What the engine asks of the recorder of one part — `AVAudioRecorder`'s own calls, so a
/// test can record without a microphone.
@MainActor
protocol InlineAudioPartRecorder: AnyObject {
    var isMeteringEnabled: Bool { get set }
    func record() -> Bool
    func pause()
    func stop()
    func updateMeters()
    func peakPower(forChannel channelNumber: Int) -> Float
}

extension AVAudioRecorder: InlineAudioPartRecorder {}

/// `AVAudioPlayerDelegate` for the end of playback, forwarded to the main actor.
private final class PlaybackFinished: NSObject, AVAudioPlayerDelegate, @unchecked Sendable {
    private let onFinish: @MainActor () -> Void

    init(_ onFinish: @escaping @MainActor () -> Void) {
        self.onFinish = onFinish
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let onFinish = self.onFinish
        DispatchQueue.main.async { MainActor.assumeIsolated { onFinish() } }
    }
}

/// A seeded recorder store's engine: records and plays nothing.
@MainActor
final class InertInlineAudioRecorder: InlineAudioRecording {
    weak var delegate: (any InlineAudioRecordingDelegate)?
    let currentStatus: InlineAudioRecorderStatus = .idle
    let recordedFile: URL? = nil
    let recordingDurationMs: Int64 = 0
    let amplitudeHistory: [Float] = []
    let isPlaying = false
    func startRecording() -> Bool { false }
    func pauseRecording() -> Bool { false }
    func resumeRecording() -> Bool { false }
    func stopRecording() async -> URL? { nil }
    func deleteRecording() {}
    func startPlayback() {}
    func pausePlayback() {}
    func seekTo(_ positionMs: Int64) {}
    func playbackPosition() -> Int64 { 0 }
    func markAsSubmitted() {}
    func release() {}
}
