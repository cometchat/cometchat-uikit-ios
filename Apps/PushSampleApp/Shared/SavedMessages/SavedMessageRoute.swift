import CometChatSDK

/// Where a saved message opens — the Android hosts' rule (`SavedMessagesActivity.kt:47-63`;
/// Compose `AppNavigation` `:467-491`): the `Group` it was sent to, or the one-to-one peer — the
/// receiver when I sent it, the sender otherwise. `nil` when the SDK left that source unresolved
/// (SM-SV11): the tap is then a no-op, copied.
enum SavedMessageRoute {
    static func hit(for message: CometChatSDK.BaseMessage) -> ChatTarget.MessageHit? {
        if message.receiverType == .group {
            return message.receiver is CometChatSDK.Group ? ChatTarget.MessageHit(message) : nil
        }
        let me = CometChat.getLoggedInUser()?.uid
        let peer: CometChatSDK.User? = message.sender?.uid == me
            ? message.receiver as? CometChatSDK.User
            : message.sender
        return peer == nil ? nil : ChatTarget.MessageHit(message)
    }
}
