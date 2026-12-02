import Foundation

/// The state of ``CometChatCreatePollStore`` — Android's `CreatePollUIState`
/// (`chatuikit-core/…/state/CreatePollUIState.kt:20-45`), one case per subclass.
///
/// ```
/// [initial]  → idle
/// idle       → submitting   createPoll with a valid form
/// submitting → success      the extension call succeeded
/// submitting → error        the extension call failed
/// error      → idle         dismissError()
/// any        → idle         reset()
/// ```
public enum CreatePollUIState: Equatable, Sendable {
    /// Ready for input — the initial state.
    case idle
    /// The extension call is in flight.
    case submitting
    /// The poll was created. The store does **not** reset itself afterwards
    /// (Android parity — `CometChatCreatePollViewModel.kt:144-146`).
    case success
    /// The call failed. Android carries a `CometChatException`; the Kit's error
    /// type is ``CometChatError``, with the same code and message.
    case error(CometChatError)
}
