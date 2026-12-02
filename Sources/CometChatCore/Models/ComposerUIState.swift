import Foundation
import CometChatSDK

/// The composer's UI state — Android's `MessageComposerUIState`
/// (`chatuikit-core/…/core/state/MessageComposerUIState.kt:23-79`), the same seven cases.
///
/// The store sets it as the view model does; it is not the source of truth for edit or
/// reply — those are the store's own values (plan §3.1). Holds the SDK's `BaseMessage`, as
/// Android does, so it is not `Sendable` and stays on the main actor. Equality is Android's:
/// messages by identity (the SDK's models do not override `equals`), errors by value.
public enum ComposerUIState: Equatable {
    /// Ready for input — the initial state, and the state after a reply is consumed.
    case idle
    /// A message is being sent. No UI renders it.
    case sending
    /// Editing `message`.
    case editing(BaseMessage)
    /// Replying to `message`.
    case replying(BaseMessage)
    /// An AI agent is generating a response.
    case aiGenerating
    /// `message` was sent or edited.
    case success(BaseMessage)
    /// An operation failed. Android carries the `CometChatException`; v6 carries the Kit's
    /// translation of it.
    case error(CometChatError)

    /// Same case, with messages compared by identity and errors by value.
    public static func == (lhs: ComposerUIState, rhs: ComposerUIState) -> Bool {
        switch (lhs, rhs) {
        case (.idle, .idle), (.sending, .sending), (.aiGenerating, .aiGenerating): true
        case let (.editing(a), .editing(b)), let (.replying(a), .replying(b)), let (.success(a), .success(b)): a === b
        case let (.error(a), .error(b)): a == b
        default: false
        }
    }
}
