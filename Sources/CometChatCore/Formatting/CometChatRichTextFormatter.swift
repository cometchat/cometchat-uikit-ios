import Foundation
import CometChatSDK

/// Android's markdown formatter, shipped because Android publishes it in both toolkits' `.api`
/// and an integrator can construct one and pass it to `setTextFormatters`.
///
/// **It is a presentation over the Kit's single parser, not a second engine** (plan §2.1). Android
/// has two: `MarkdownRenderer` serves the bubble, captions, previews, the composer and push, while
/// a second inline-only engine (`RichTextSpanManager.fromMarkdown`) exists solely to back this
/// class — which Android instantiates in exactly two places in its whole codebase, both of them
/// Search. iOS does not port the second engine; this runs `MarkdownRenderer.parseInline` and marks
/// the runs the same way `BubbleMarkdown` does, so there is one parser and one set of answers.
///
/// What it does **not** do is style. Core marks: inline formats become ``RichTextFormatsAttribute``
/// runs and a link's target rides on ``CometChatMarkdownLinkAttribute``. Each toolkit turns the
/// marks into its own fonts and colours, which is what lets the pure layer stay SDK-free.
///
/// Link targets are kept on the value and rendered as **plain, untappable text** (plan §7 D8): the
/// row already navigates to the message, and a tappable link would give one row two destinations.
public final class CometChatRichTextFormatter: CometChatTextFormatter {

    public let formatterState: CometChatTextFormatterState

    public init() {
        // The tracking character is required by the state and never consulted: this formatter has
        // no suggestions and never participates in the composer's typeahead — `disableSuggestions`
        // is `true` and `search(_:)` does nothing. Android's is the same, a subclass whose only
        // live members are the four span methods.
        formatterState = CometChatTextFormatterState(trackingCharacter: "\u{0}")
    }

    // MARK: - Suggestions: there are none

    public func search(_ queryString: String?) {}
    public func onScrollToBottom() {}
    public var disableSuggestions: Bool { true }

    // MARK: - Spans

    /// Inline markdown, marked. Identical on every surface, because markdown does not depend on
    /// which side a bubble sits or which screen it is drawn on.
    public func prepareLeftMessageBubbleSpan(_ baseMessage: BaseMessage,
                                             _ text: AttributedString) -> AttributedString {
        Self.marked(text)
    }

    public func prepareRightMessageBubbleSpan(_ baseMessage: BaseMessage,
                                              _ text: AttributedString) -> AttributedString {
        Self.marked(text)
    }

    public func prepareComposerSpan(_ baseMessage: BaseMessage,
                                    _ text: AttributedString) -> AttributedString {
        Self.marked(text)
    }

    public func prepareConversationSpan(_ baseMessage: BaseMessage,
                                        _ text: AttributedString) -> AttributedString {
        Self.marked(text)
    }

    /// The markers are the wire text, so stripping back to "original" means handing it back
    /// unchanged — the same answer the protocol's default gives, stated here because it is a
    /// decision rather than an omission: `**bold**` is what the message actually says.
    public func getOriginalText(_ text: String) -> String { text }

    // MARK: - The one implementation

    /// `text`'s inline markdown stripped, with each format marked on the surviving run.
    ///
    /// Any attributes already on `text` are preserved where they do not overlap a stripped
    /// marker — which is the whole reason this is `BubbleMarkdown.segmentText` and not a fresh
    /// parse: a formatter that ran before this one (the mentions formatter, say) keeps its runs.
    /// Android's Search does the opposite, running `[richText, mentions]` so that the mentions
    /// formatter rebuilds from a plain string and destroys these spans. Not copied — plan §7 D7.
    ///
    /// It lives on ``SearchMarkdown`` rather than here so it is reachable off the main actor:
    /// `CometChatTextFormatter` is `@MainActor` (a formatter owns suggestion state a view reads),
    /// and marking inline markdown is a pure transformation that the mapper may want from a
    /// background context.
    static func marked(_ text: AttributedString) -> AttributedString { SearchMarkdown.marked(text) }
}
