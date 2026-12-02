import CometChatSDK

/// User events raised by the Kit — Android's `CometChatUserEvent`
/// (`core/events/CometChatUserEvent.kt`).
///
/// No Kit component emits these: on Android the app's own user-details screen
/// does. An integrator that blocks a user from its own screen emits them so
/// Conversations, Users and the message header update.
public enum CometChatUserEvent {
    case userBlocked(user: User)
    case userUnblocked(user: User)
}
