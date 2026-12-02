import Foundation

/// How the list lays its rows out — Android's `UIKitConstants.MessageListAlignment`, the list's
/// `messageAlignment` (Compose `CometChatMessageList.kt:505`).
public enum MessageListAlignment: Hashable, Sendable {
    /// Incoming on the leading side, outgoing on the trailing side, actions and calls centred.
    case standard
    /// Every row on the leading side, drawn as incoming; actions and calls stay centred
    /// (`MessageListItem.kt:246-262`).
    case leftAligned

    /// The side `natural` — the sender's alignment — is drawn on.
    public func rowAlignment(_ natural: MessageAlignment) -> MessageAlignment {
        switch self {
        case .standard: natural
        case .leftAligned: natural == .centred ? .centred : .incoming
        }
    }
}
