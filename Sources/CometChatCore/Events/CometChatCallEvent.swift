import CometChatSDK

/// Call events raised by the Kit — Android's `CometChatCallEvent`
/// (`core/events/CometChatCallEvent.kt`).
public enum CometChatCallEvent {
    case outgoingCall(call: Call)
    case callAccepted(call: Call)
    case callRejected(call: Call)
    case callEnded(call: Call)
}
