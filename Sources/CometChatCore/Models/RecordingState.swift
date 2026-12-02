import Foundation

/// The view model's recording state — Android's `RecordingState`, declared beside the view
/// model (`CometChatMessageComposerViewModel.kt:64-73`).
///
/// Distinct from ``InlineAudioRecorderStatus``, the inline recorder's own six states. On
/// Android `setRecordingState` exists and no toolkit calls it (VM:862-877), so in practice
/// the composer only ever enters `.start` — copied (android-bugs #29).
public enum RecordingState: CaseIterable, Hashable, Sendable {
    /// Ready to start recording.
    case start
    /// Recording.
    case recording
    /// Recording is paused.
    case paused
    /// Recording is complete, ready to send or preview.
    case stopped

    /// The transitions the view model's `setRecordingState` accepts (VM:866-872); any other
    /// is ignored. `start` → `recording` → `paused` ⇄ `recording`, either → `stopped`,
    /// `stopped` → `start`. Unlike the recorder's table, staying put is not accepted.
    public static func isValidTransition(from: RecordingState, to: RecordingState) -> Bool {
        switch from {
        case .start: to == .recording
        case .recording: to == .paused || to == .stopped
        case .paused: to == .recording || to == .stopped
        case .stopped: to == .start
        }
    }
}
