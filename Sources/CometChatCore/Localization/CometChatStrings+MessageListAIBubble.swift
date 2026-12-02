import Foundation

// The AI assistant bubble's strings (plan §4 states 35–37; bubbles.md §4.15) — Android's keys and
// translations (chatuikit-compose `values*/strings.xml` at ff3d94b42).

extension CometChatStrings {
    /// The stream bubble's thinking label — `cometchat_thinking`, Compose's `ShimmerThinkingText`
    /// (`CometChatAIAssistantBubble.kt:440`). Android marks it `translatable="false"`, so every
    /// locale shows the English, as here. The UIKit toolkit's card-loading fallback too
    /// (Kotlin `aiassistantbubble/CometChatAIAssistantBubble.kt:569`; android-bugs.md L121).
    public static var aiThinking: String { s("cometchat_thinking", "Thinking...") }
    /// The interrupted stream's error box — `cometchat_something_went_wrong_try_again`
    /// (`CometChatAIAssistantBubble.kt:490`). Android's value ends in a space; kept.
    public static var aiStreamInterrupted: String {
        s("cometchat_something_went_wrong_try_again", "Something went wrong on our end. Please try again. ")
    }
    /// The AI reply's copy button — `cometchat_a11y_copy` (`InternalContentRenderer.kt:2166`).
    public static var a11yCopy: String { s("cometchat_a11y_copy", "Copy") }
}
