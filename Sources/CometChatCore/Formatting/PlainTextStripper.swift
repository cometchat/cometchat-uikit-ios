import Foundation

/// Strips the markdown wire format down to plain text — Android's `PlainTextStripper`
/// (`chatuikit-core/…/core/formatter/PlainTextStripper.kt`), built on ``MarkdownRenderer``
/// as there, so it agrees with what the bubbles render. Its use on Android is push
/// notification text.
public enum PlainTextStripper {

    /// Removes every marker: inline ones (`**`, `_`, `~~`, `<u>`, `` ` ``, `[text](url)`
    /// keeps its text), code fences and their language, list prefixes and `> `. Segments
    /// are joined with a single space, as on Android.
    public static func strip(_ markdown: String) -> String {
        if markdown.isEmpty { return "" }
        return MarkdownRenderer.parse(markdown).map { segment in
            switch segment {
            case .text(let text, _), .bulletItem(let text, _),
                 .orderedItem(_, let text, _), .blockquote(let text, _):
                MarkdownRenderer.parseInline(text).plain
            case .codeBlock(let code, _):
                code
            }
        }.joined(separator: " ")
    }

    /// ``strip(_:)`` over text the formatter chain has already run over: the same characters,
    /// with the formatters' runs — a mention's ``CometChatMentionAttribute`` and its style slot,
    /// a custom formatter's own attributes — kept on the characters that survive.
    ///
    /// Android's order for the conversation subtitle (`ConversationUtils.getFormattedLastMessageText`,
    /// KCU:183–219; Compose `CometChatConversationListItem`, CLI:298–333): the formatters run on the
    /// raw text, markdown is parsed from **their** output, and their spans are laid back over the
    /// stripped text. Each block reuses the bubble's position map (``BubbleMarkdown/segmentText(_:formatted:)``);
    /// the markdown marks it adds are dropped, because the preview line is plain text.
    public static func strip(_ formatted: AttributedString) -> AttributedString {
        let raw = String(formatted.characters)
        if raw.isEmpty { return AttributedString() }
        var out = AttributedString()
        for (index, segment) in MarkdownRenderer.parse(raw).enumerated() {
            if index > 0 { out.append(AttributedString(" ")) }
            switch segment {
            case .text(let text, _), .bulletItem(let text, _),
                 .orderedItem(_, let text, _), .blockquote(let text, _):
                var block = BubbleMarkdown.segmentText(text, formatted: formatted)
                let whole = block.startIndex..<block.endIndex
                block[whole][RichTextFormatsAttribute.self] = nil
                block[whole][CometChatMarkdownLinkAttribute.self] = nil
                out.append(block)
            case .codeBlock(let code, _):
                out.append(AttributedString(code))
            }
        }
        return out
    }
}
