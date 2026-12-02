import Foundation

/// The composer's mode — Android's `ComposerMode`, declared beside the view model
/// (`CometChatMessageComposerViewModel.kt:79-88`).
public enum ComposerMode: Hashable, Sendable {
    /// Text input.
    case normal
    /// The attachment menu is open.
    case attachmentPopupOpen
    /// Recording audio, in `state`.
    case recording(RecordingState)
}
