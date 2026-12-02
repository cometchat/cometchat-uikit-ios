import Foundation
import CometChatSDK

/// Runs a list of formatters over a message's text. Android: `FormatterUtils`, in each
/// toolkit (Compose `FormatterUtils.kt:13-55`; View `FormatterUtils.kt:14-75`).
@MainActor
public enum FormatterUtils {

    /// Apply `formatters` in order, each to the previous one's output. Empty text comes
    /// back empty, with no formatter called. Android: `getFormattedText`.
    ///
    /// The View toolkit's formatters may return `null`, and a `null` keeps the previous
    /// result (View `:53-56`); here a formatter returns its input to do the same.
    public static func getFormattedText(_ baseMessage: BaseMessage,
                                        formattingType: FormattingType,
                                        alignment: FormattingBubbleAlignment,
                                        text: String,
                                        formatters: [any CometChatTextFormatter]) -> AttributedString {
        if text.isEmpty { return AttributedString(text) }
        var formatted = AttributedString(text)
        for formatter in formatters {
            formatted = formatter.prepareMessageString(baseMessage, formatted,
                                                       messageBubbleAlignment: alignment,
                                                       formattingType: formattingType)
        }
        return formatted
    }

    /// A text message's text, or `""` for any other message. Android: the View toolkit's
    /// `getMessageText` (View `:68-73`); Compose has none.
    public static func getMessageText(_ message: BaseMessage) -> String {
        (message as? TextMessage)?.text ?? ""
    }
}
