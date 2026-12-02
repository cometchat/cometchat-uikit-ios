import Foundation
import CometChatSDK

/// Search's one-line presentation over the Kit's single `MarkdownRenderer` — the **seventh**
/// (plan §2.1).
///
/// The Kit already has one parser and six presentations over it: the message bubble, the AI
/// bubble, the conversation preview (stripped), the SwiftUI reply/edit preview, the UIKit
/// reply/edit preview, and composer editing. Search is one line of inline formats, no block
/// constructs, every newline flattened to a space — v5's own rule, and the shape that fits a row
/// whose label is `numberOfLines = 1`.
///
/// **The ordering is the deviation, and it costs nothing** (plan §7 D7). Android's Search runs
/// `[richText, mentions]`, so markdown is applied first and then destroyed by the formatter that
/// follows — totally in Compose, and on the mention-bearing branch in the View toolkit. Here the
/// formatters run **first** and markdown is parsed from *their* output, which is what the message
/// bubble already does, so the two sets of offsets line up by construction and markdown and
/// mentions both survive. The fix is inherited, not invented.
///
/// A second benefit falls out of the same ordering: Android's inverted order corrupts mention uids
/// containing underscores — `<@uid:john_doe_1>` is italicised into `<@uid:johndoe1>` before the
/// mention formatter ever sees it, so the mention silently fails to resolve. Running the
/// formatters first makes that unreachable rather than fixed.
public enum SearchMarkdown {

    /// One line of `text`, with its inline markdown marked and its newlines flattened.
    ///
    /// This is the presentation itself, over text the formatters have already produced. Use it
    /// when the chain has already run — the mapper's path — and ``line(_:formatters:)`` when it
    /// has not.
    ///
    /// Link targets survive on ``CometChatMarkdownLinkAttribute`` because they cost nothing to
    /// keep and a presentation may want them later; they are rendered as plain text and are not
    /// tappable (plan §7 D8).
    public static func line(_ formatted: AttributedString) -> AttributedString {
        // Flatten FIRST, so a marker split across a line break still parses as one run and so the
        // parser is never handed a block construct to find. v5 parses and then flattens, which
        // reaches the same place for inline formats and would differ for a fenced block — and a
        // fenced block in a one-line row has no rendering either way.
        marked(flatten(formatted))
    }

    /// `text`'s inline markdown stripped, with each format marked on the surviving run and every
    /// attribute already present preserved where it does not overlap a stripped marker.
    ///
    /// This is `BubbleMarkdown.segmentText` and not a fresh parse, deliberately: a formatter that
    /// ran before this one — the mentions formatter, say — keeps its runs, which is exactly what
    /// Android's Search loses.
    static func marked(_ text: AttributedString) -> AttributedString {
        BubbleMarkdown.segmentText(String(text.characters), formatted: text)
    }

    /// The whole chain for one message: formatters first, then markdown from their output.
    ///
    /// It takes the **SDK** message because `CometChatTextFormatter` is defined over
    /// `BaseMessage` — `prepareConversationSpan(_:_:)` and its siblings all take one, and a
    /// custom formatter reads the message to decide what to mark. A value-typed entry point
    /// could only serve the formatters the Kit ships and would silently drop an integrator's,
    /// which is the same class of defect as the span wipe this component refused to copy.
    ///
    /// `formattingType` is `.conversations`: Search is a list of rows, not a bubble, and the
    /// Kotlin View toolkit asks for the conversations variant here too.
    @MainActor
    public static func line(_ message: BaseMessage,
                            formatters: [any CometChatTextFormatter]) -> AttributedString {
        let text = FormatterUtils.getMessageText(message)
        guard !text.isEmpty else { return AttributedString() }
        let formatted = FormatterUtils.getFormattedText(message,
                                                        formattingType: .conversations,
                                                        alignment: .left,
                                                        text: text,
                                                        formatters: formatters)
        return line(formatted)
    }

    /// Every newline becomes a single space, and runs of whitespace collapse with it.
    ///
    /// v5 replaces `\n` with `" "` and leaves the rest alone, which can leave a row reading
    /// `"first line  second line"` when the source had a trailing space before the break. Core
    /// collapses the run instead: it is invisible in v5's own rendering (a `UILabel` does not
    /// collapse, but the double space falls at a line's end in practice) and it is what keeps the
    /// two toolkits' *measured* widths identical, which the appearance parity suite compares.
    static func flatten(_ text: AttributedString) -> AttributedString {
        var result = AttributedString()
        var pendingWhitespace = false
        var wroteAnything = false

        for run in text.runs {
            let slice = text[run.range]
            var buffer = AttributedString()
            for character in slice.characters {
                if character.isNewline || character == "\t" || character == " " {
                    pendingWhitespace = wroteAnything || !buffer.characters.isEmpty
                    continue
                }
                if pendingWhitespace {
                    buffer.append(AttributedString(" "))
                    pendingWhitespace = false
                }
                buffer.append(AttributedString(String(character)))
                wroteAnything = true
            }
            // The run's attributes ride along with its characters, so a bold run that spanned a
            // newline stays bold across the space that replaced it.
            if !buffer.characters.isEmpty {
                buffer.setAttributes(run.attributes)
                result.append(buffer)
            }
        }
        return result
    }
}
