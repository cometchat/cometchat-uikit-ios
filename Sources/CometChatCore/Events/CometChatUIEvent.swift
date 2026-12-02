import CometChatSDK

/// UI events raised by the Kit — Android's `CometChatUIEvent`
/// (`core/events/CometChatUIEvent.kt`): the same 7 types and fields.
public enum CometChatUIEvent {
    /// Show a panel at `position`. `content` is `Any`, as on Android, because its
    /// real type belongs to a toolkit Core cannot import: the SwiftUI toolkit
    /// reads `@MainActor () -> AnyView`, the UIKit toolkit `@MainActor () -> UIView`.
    /// A consumer ignores a type it does not recognise, as Android ignores a failed
    /// cast.
    case showPanel(id: [String: String], position: CustomUIPosition, content: Any)
    case hidePanel(id: [String: String], position: CustomUIPosition)
    case activeChatChanged(id: [String: String], message: BaseMessage?, user: User?, group: Group?, unreadCount: Int = 0)
    /// Put `text` into the composer whose receiver is `id`.
    case composeMessage(id: String, text: String)
    case openChat(user: User?, group: Group?)
    case agentChatThreadResolved(receiverId: String, parentMessageId: Int)
    /// A card's action was tapped. `actionEvent` is the Cards SDK's event, typed
    /// `Any` because Core cannot import the Cards SDK.
    case cardActionClicked(message: BaseMessage, actionEvent: Any)
}
