import Foundation

/// The `type` strings of the SDK's AI assistant events — Android's
/// `UIKitConstants.AIAssistantEventType` (`core/constants/UIKitConstants.kt:645-652`).
///
/// ``CometChatAIStreamService`` compares an event's `type` with these ignoring case,
/// as Android does, rather than testing the event's class.
///
/// Android's values, except ``toolCallStart`` and ``toolCallEnd``: Android has
/// `tool_call_started` / `tool_call_ended`, which neither SDK sends, so its tool calls never
/// run. Both SDKs type those events `tool_call_start` and `tool_call_end` (Android SDK
/// `CometChatConstants.java:964-965`; the iOS SDK's `AIAssistantBaseEvent.processEvent` maps
/// `tool_call_end` to `AIAssistantToolEndedEvent`), and these match them.
enum AIAssistantEventType {
    static let runStarted = "run_started"
    static let runFinished = "run_finished"
    static let toolCallStart = "tool_call_start"
    static let toolCallEnd = "tool_call_end"
    static let textMessageStart = "text_message_start"
    static let textMessageEnd = "text_message_end"

    /// Android's `RUN_FINISHED.equals(type, ignoreCase = true)`.
    static func matches(_ constant: String, _ type: String) -> Bool {
        constant.caseInsensitiveCompare(type) == .orderedSame
    }
}
