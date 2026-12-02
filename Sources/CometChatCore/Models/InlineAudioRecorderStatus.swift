import Foundation

/// The inline audio recorder's status — Android's `InlineAudioRecorderStatus`
/// (`chatuikit-core/…/core/viewmodel/InlineAudioRecorderStatus.kt:57-93`), the same six
/// states, with the view model's legal transitions
/// (`CometChatInlineAudioRecorderViewModel.kt:403-429`) plus two of the Kit's own: a recording
/// stopped to play it back can be resumed (ENG-57435), which Android's cannot.
public enum InlineAudioRecorderStatus: CaseIterable, Hashable, Sendable {
    /// Not recording; the recorder is hidden and the composer shows its input.
    case idle
    /// Recording: animated waveform, timer, pause, delete and send.
    case recording
    /// Recording paused: static waveform, play, resume, delete and send.
    case paused
    /// Recording complete, ready to send or play.
    case completed
    /// Playing the recording back.
    case playing
    /// Something failed; `recover` returns to `.idle`.
    case error

    /// Android's `isValidTransition(from, to)` — the view model's table, which its
    /// recording and playback functions check — with `completed → recording` and
    /// `playing → recording` added: resuming after playing the recording back (ENG-57435).
    ///
    /// | From | To |
    /// |---|---|
    /// | idle | recording |
    /// | recording | paused, completed, idle, error |
    /// | paused | recording, completed, idle, error |
    /// | completed | recording, playing, idle |
    /// | playing | recording, completed, idle |
    /// | error | idle |
    ///
    /// Staying in the same state is always valid.
    public static func isValidTransition(from: InlineAudioRecorderStatus, to: InlineAudioRecorderStatus) -> Bool {
        if from == to { return true } // Same state is always valid (no-op)
        switch from {
        case .idle: return to == .recording
        case .recording: return [.paused, .completed, .idle, .error].contains(to)
        case .paused: return [.recording, .completed, .idle, .error].contains(to)
        case .completed: return [.recording, .playing, .idle].contains(to)
        case .playing: return [.recording, .completed, .idle].contains(to)
        case .error: return to == .idle
        }
    }

    /// Every transition the recorder can actually make: the table of
    /// ``isValidTransition(from:to:)``, plus `.error` from any state — Android's
    /// `handleError` sets it without consulting the table (IARVM:286-291), so an error while
    /// idle, completed or playing lands in `.error` too.
    ///
    /// (`setState` bypasses the table as well, IARVM:369-371; it restores a whole saved
    /// state rather than making a transition, so it is not counted here.)
    public static func isReachable(from: InlineAudioRecorderStatus, to: InlineAudioRecorderStatus) -> Bool {
        to == .error || isValidTransition(from: from, to: to)
    }
}
