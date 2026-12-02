import Foundation
import CometChatSDK

/// The final messages of a finished run, delivered together — Android's
/// `QueueCompletionResult` (`core/domain/model/QueueCompletionResult.kt`).
///
/// ``CometChatAIStreamService`` hands one of these to the run's
/// ``CometChatAIStreamService/QueueCompletionCallback`` once the run's queue has
/// drained after `run_finished`. Every field is optional: the result carries
/// whichever final messages had arrived by then, and a message that arrives later
/// is not delivered.
///
/// Equality is field by field, as Android's `data class`: each message compares
/// with `isEqual`, which is identity for the SDK's messages.
public struct QueueCompletionResult: Equatable {
    public let aiAssistantMessage: AIAssistantMessage?
    public let aiToolResultMessage: AIToolResultMessage?
    public let aiToolArgumentMessage: AIToolArgumentMessage?

    public init(aiAssistantMessage: AIAssistantMessage? = nil,
                aiToolResultMessage: AIToolResultMessage? = nil,
                aiToolArgumentMessage: AIToolArgumentMessage? = nil) {
        self.aiAssistantMessage = aiAssistantMessage
        self.aiToolResultMessage = aiToolResultMessage
        self.aiToolArgumentMessage = aiToolArgumentMessage
    }
}
