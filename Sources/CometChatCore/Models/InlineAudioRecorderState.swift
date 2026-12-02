import Foundation

/// Everything the inline audio recorder renders — Android's `InlineAudioRecorderState`
/// (`chatuikit-core/…/core/viewmodel/InlineAudioRecorderState.kt`), the same six fields and
/// the same derived flags.
public struct InlineAudioRecorderState: Equatable, Sendable {
    /// Which of the six states the recorder is in.
    public var status: InlineAudioRecorderStatus
    /// The recorded duration, in milliseconds.
    public var duration: Int64
    /// The playback position, in milliseconds — polled every 100 ms while playing.
    public var currentPosition: Int64
    /// The recorded file, once recording completes.
    public var filePath: String?
    /// Why the recorder is in `.error`.
    public var errorMessage: String?
    /// Amplitudes captured while recording, each 0…1, oldest first.
    public var amplitudes: [Float]

    /// A state; every field defaults to a fresh `idle` recorder's.
    public init(status: InlineAudioRecorderStatus = .idle, duration: Int64 = 0, currentPosition: Int64 = 0,
                filePath: String? = nil, errorMessage: String? = nil, amplitudes: [Float] = []) {
        self.status = status
        self.duration = duration
        self.currentPosition = currentPosition
        self.filePath = filePath
        self.errorMessage = errorMessage
        self.amplitudes = amplitudes
    }

    /// The playback progress, 0…1; `0` with no duration.
    public var playbackProgress: Float {
        duration > 0 ? min(max(Float(currentPosition) / Float(duration), 0), 1) : 0
    }

    /// `true` while `idle`.
    public var canStartRecording: Bool { status == .idle }
    /// `true` while `recording`.
    public var canPauseRecording: Bool { status == .recording }
    /// `true` while `paused`, `completed` or `playing` — a recording played back can be
    /// resumed (ENG-57435).
    public var canResumeRecording: Bool { status == .paused || status == .completed || status == .playing }
    /// `true` while `recording` or `paused`.
    public var canStopRecording: Bool { status == .recording || status == .paused }
    /// `true` while `completed`.
    public var canStartPlayback: Bool { status == .completed }
    /// `true` while `playing`.
    public var canPausePlayback: Bool { status == .playing }
    /// `true` in any state but `idle`.
    public var canDelete: Bool { status != .idle }
    /// `true` while `completed`, `playing` or `paused`.
    public var canSubmit: Bool { status == .completed || status == .playing || status == .paused }
    /// `true` while `recording`.
    public var isRecording: Bool { status == .recording }
    /// `true` while `playing`.
    public var isPlaying: Bool { status == .playing }
    /// `true` while in `error`.
    public var hasError: Bool { status == .error }
}
