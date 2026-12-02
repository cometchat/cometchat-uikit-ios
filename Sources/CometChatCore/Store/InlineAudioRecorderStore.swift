import Foundation
import Observation

/// The inline audio recorder's store — a port of Android's
/// `CometChatInlineAudioRecorderViewModel`
/// (`chatuikit-core/…/core/viewmodel/CometChatInlineAudioRecorderViewModel.kt`, "IARVM").
///
/// Like the view model, it **only tracks state**: the six statuses of
/// ``InlineAudioRecorderStatus``, the duration, the playback position, the amplitudes, the
/// file and the error. It records nothing itself. On Android the toolkits drive a separate
/// recording engine (`InlineAudioRecorderManager`, `MediaRecorder` + `MediaPlayer`) and
/// mirror its callbacks into the view model; here that engine is ``recorder`` — an
/// ``InlineAudioRecording``, `AVAudioRecorder` + `AVAudioPlayer` by default
/// (``AVInlineAudioRecorder``), injectable for tests. One engine per store, as Compose
/// shares one manager per view model (`InlineAudioRecorderManagerRegistry`).
///
/// Transitions follow the view model: `startRecording` and `pauseRecording` check
/// ``InlineAudioRecorderStatus/isValidTransition(from:to:)``; the others check the status
/// they need directly; ``handleError(_:)`` and ``setState(_:)`` bypass the table
/// (IARVM:286-291, 369-371). Unlike Android, a recording played back can be resumed
/// (``resumeRecording()``, ENG-57435).
@MainActor
@Observable
public class InlineAudioRecorderStore {

    /// The complete state — Android's `state` flow.
    public private(set) var state = InlineAudioRecorderState()

    /// The recording engine the toolkit drives. Not observed.
    @ObservationIgnored public let recorder: any InlineAudioRecording

    /// A store in a fresh `idle` state over a recording engine.
    ///
    /// - Parameter recorder: the engine; ``AVInlineAudioRecorder`` by default.
    public init(recorder: (any InlineAudioRecording)? = nil) {
        self.recorder = recorder ?? AVInlineAudioRecorder()
    }

    /// A store pinned to `state`, for the storybook: its engine records and plays nothing.
    /// The state functions still work — they touch nothing but values.
    public convenience init(seeded state: InlineAudioRecorderState) {
        self.init(recorder: InertInlineAudioRecorder())
        self.state = state
    }

    // MARK: - Convenience accessors (IARVM:62-126)

    /// The recorder's status — `state.status`.
    public var status: InlineAudioRecorderStatus { state.status }
    /// The recording's length, in milliseconds — `state.duration`.
    public var duration: Int64 { state.duration }
    /// The playback position, in milliseconds — `state.currentPosition`.
    public var currentPosition: Int64 { state.currentPosition }
    /// The recorded amplitudes, 0…1, oldest first — `state.amplitudes`.
    public var amplitudes: [Float] { state.amplitudes }
    /// The recording's file path, once set — `state.filePath`.
    public var filePath: String? { state.filePath }
    /// The last error's message — `state.errorMessage`.
    public var errorMessage: String? { state.errorMessage }

    /// The duration as `MM:SS`.
    public var formattedDuration: String { formatTime(state.duration) }
    /// The playback position as `MM:SS`.
    public var formattedPosition: String { formatTime(state.currentPosition) }

    /// The time to show: the duration while recording, paused or completed; the position
    /// while playing; `00:00` otherwise.
    public var displayTime: String {
        switch state.status {
        case .recording, .paused, .completed: formattedDuration
        case .playing: formattedPosition
        default: "00:00"
        }
    }

    // MARK: - Transitions (IARVM:134-305)

    /// `idle` → `recording`, clearing the duration, position, amplitudes and error. The
    /// table's resume-after-playback moves (`completed`/`playing` → `recording`) are not
    /// starts: a start never discards a recording that is played back.
    @discardableResult
    public func startRecording() -> Bool {
        guard isValidTransition(from: state.status, to: .recording),
              state.status != .completed, state.status != .playing else { return false }
        state.status = .recording
        state.duration = 0
        state.currentPosition = 0
        state.amplitudes = []
        state.errorMessage = nil
        return true
    }

    /// `recording` → `paused` — and, since the table allows staying put, `paused` → `paused`.
    @discardableResult
    public func pauseRecording() -> Bool {
        guard isValidTransition(from: state.status, to: .paused) else { return false }
        state.status = .paused
        return true
    }

    /// `paused` → `recording`; or `completed` or `playing` → `recording`, going on after
    /// playing the recording back (ENG-57435). From those two the position goes back to the
    /// start and the file path is cleared: the engine records a new part, and the file comes
    /// again when recording stops. The duration and amplitudes run on.
    @discardableResult
    public func resumeRecording() -> Bool {
        switch state.status {
        case .paused:
            break
        case .completed, .playing:
            state.currentPosition = 0
            state.filePath = nil
        default:
            return false
        }
        state.status = .recording
        return true
    }

    /// `recording` or `paused` → `completed`, the position reset.
    @discardableResult
    public func stopRecording() -> Bool {
        guard state.status == .recording || state.status == .paused else { return false }
        state.status = .completed
        state.currentPosition = 0
        return true
    }

    /// Any state but `idle` → a fresh `idle` state.
    @discardableResult
    public func deleteRecording() -> Bool {
        guard state.status != .idle else { return false }
        state = InlineAudioRecorderState()
        return true
    }

    /// `completed` → `playing`.
    @discardableResult
    public func startPlayback() -> Bool {
        guard state.status == .completed else { return false }
        state.status = .playing
        return true
    }

    /// `playing` → `completed`.
    @discardableResult
    public func pausePlayback() -> Bool {
        guard state.status == .playing else { return false }
        state.status = .completed
        return true
    }

    /// Playback reached the end: `playing` → `completed`, the position reset.
    public func onPlaybackComplete() {
        guard state.status == .playing else { return }
        state.status = .completed
        state.currentPosition = 0
    }

    /// Seek, while `completed` or `playing`, clamped to the duration.
    @discardableResult
    public func seekTo(_ positionMs: Int64) -> Bool {
        guard state.status == .completed || state.status == .playing else { return false }
        state.currentPosition = min(max(positionMs, 0), state.duration)
        return true
    }

    /// Any state → `error`, keeping the message — without consulting the table.
    public func handleError(_ message: String) {
        state.status = .error
        state.errorMessage = message
    }

    /// `error` → a fresh `idle` state.
    @discardableResult
    public func recover() -> Bool {
        guard state.status == .error else { return false }
        state = InlineAudioRecorderState()
        return true
    }

    // MARK: - Updates (IARVM:314-371)

    /// The duration, never negative.
    public func updateDuration(_ durationMs: Int64) {
        state.duration = max(durationMs, 0)
    }

    /// The playback position, clamped to the duration.
    public func updatePosition(_ positionMs: Int64) {
        state.currentPosition = min(max(positionMs, 0), state.duration)
    }

    /// Appends an amplitude, clamped to 0…1.
    public func addAmplitude(_ amplitude: Float) {
        state.amplitudes.append(min(max(amplitude, 0), 1))
    }

    /// Sets the recording's file path; `nil` clears it.
    public func setFilePath(_ path: String?) {
        state.filePath = path
    }

    /// Empties the amplitudes.
    public func clearAmplitudes() {
        state.amplitudes = []
    }

    /// Replaces the whole state — restoring one, or mirroring the engine's status.
    public func setState(_ newState: InlineAudioRecorderState) {
        state = newState
    }

    // MARK: - Utilities (IARVM:381-429)

    /// Milliseconds as `MM:SS`.
    public func formatTime(_ durationMs: Int64) -> String {
        let totalSeconds = durationMs / 1000
        return String(format: "%02lld:%02lld", totalSeconds / 60, totalSeconds % 60)
    }

    /// Android's `isValidTransition` — ``InlineAudioRecorderStatus/isValidTransition(from:to:)``.
    public func isValidTransition(from: InlineAudioRecorderStatus, to: InlineAudioRecorderStatus) -> Bool {
        InlineAudioRecorderStatus.isValidTransition(from: from, to: to)
    }

    /// Back to a fresh `idle` state — Android's `release`, which `onCleared` calls. The
    /// engine is released by its owner, as Compose releases its manager.
    public func release() {
        state = InlineAudioRecorderState()
    }
}
