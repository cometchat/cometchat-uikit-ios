import UIKit
import CometChatCore

// The span objects the View toolkit's composer puts on its `Editable`
// (`chatuikit-kotlin/…/shared/spans/` at ff3d94b42). They are markers: what each one
// looks like is decided when the text view draws the text (`ComposerTextRenderer`).
// Identity matters — `getSpans` hands back the objects, and the engine removes and
// re-sets them one by one.

/// `RichTextFormatSpan` — a span that is one of the ten formats.
@MainActor
protocol RichTextFormatSpan: AnyObject {
    var formatType: RichTextFormat { get }
}

@MainActor final class BoldFormatSpan: RichTextFormatSpan {
    var formatType: RichTextFormat { .bold }
}

@MainActor final class ItalicFormatSpan: RichTextFormatSpan {
    var formatType: RichTextFormat { .italic }
}

@MainActor final class UnderlineFormatSpan: RichTextFormatSpan {
    var formatType: RichTextFormat { .underline }
}

@MainActor final class StrikethroughFormatSpan: RichTextFormatSpan {
    var formatType: RichTextFormat { .strikethrough }
}

@MainActor final class InlineCodeFormatSpan: RichTextFormatSpan {
    var formatType: RichTextFormat { .inlineCode }
}

@MainActor final class CodeBlockFormatSpan: RichTextFormatSpan {
    var formatType: RichTextFormat { .codeBlock }
}

/// `LinkFormatSpan(url)`.
@MainActor final class LinkFormatSpan: RichTextFormatSpan {
    let url: String
    init(_ url: String) { self.url = url }
    var formatType: RichTextFormat { .link }
}

@MainActor final class BulletListFormatSpan: RichTextFormatSpan {
    var formatType: RichTextFormat { .bulletList }
}

/// `NumberedListFormatSpan(number)` — draws `"N."` in the line's leading margin.
@MainActor final class NumberedListFormatSpan: RichTextFormatSpan {
    var number: Int
    init(_ number: Int) { self.number = number }
    var formatType: RichTextFormat { .orderedList }
}

@MainActor final class BlockquoteFormatSpan: RichTextFormatSpan {
    var formatType: RichTextFormat { .blockquote }
}

/// `TypefaceSpan("monospace")` — set beside a code block's zero-width placeholder
/// (KT:1978-1982).
@MainActor final class MonospaceSpan {}

/// `ForegroundColorSpan` / `BackgroundColorSpan` — the mention insertion's colour spans
/// (`MentionInsertionHelper.kt:87-104`).
@MainActor final class ForegroundColorSpan {
    let color: UIColor
    init(_ color: UIColor) { self.color = color }
}

@MainActor final class BackgroundColorSpan {
    let color: UIColor
    init(_ color: UIColor) { self.color = color }
}

/// Android's `PromptTextStyle` — how a mention looks in the composer: colour, font and a
/// background drawn at 20 % (`NonEditableSpan.kt:36-44`).
struct PromptTextStyle: Equatable {
    var color: UIColor?
    var font: UIFont?
    var backgroundColor: UIColor?
}

/// `NonEditableSpan` — an inserted mention. `id` is the formatter's tracking character.
@MainActor final class NonEditableSpan {
    var id: Character
    var text: String
    var suggestionItem: SuggestionItem?
    var textAppearance: PromptTextStyle?

    /// `NonEditableSpan(id, text, suggestionItem)`.
    init(_ id: Character, _ text: String, suggestionItem: SuggestionItem, textAppearance: PromptTextStyle?) {
        self.id = id
        self.text = text
        self.suggestionItem = suggestionItem
        self.textAppearance = textAppearance
    }

    /// `NonEditableSpan(id, text, textAppearance)` — a restored mention, with no item.
    init(_ id: Character, _ text: String, textAppearance: PromptTextStyle?) {
        self.id = id
        self.text = text
        self.suggestionItem = nil
        self.textAppearance = textAppearance
    }

    /// Android's 20 % background alpha (`BACKGROUND_ALPHA = 51`).
    static let backgroundAlpha: CGFloat = 51.0 / 255.0
}

/// `ConsumedMentionEditSpan` — a mention turned to plain text inside code.
@MainActor final class ConsumedMentionEditSpan {
    let id: Character
    let text: String?
    let suggestionItem: SuggestionItem?
    let textAppearance: PromptTextStyle?

    init(id: Character, text: String?, suggestionItem: SuggestionItem?, textAppearance: PromptTextStyle?) {
        self.id = id
        self.text = text
        self.suggestionItem = suggestionItem
        self.textAppearance = textAppearance
    }

    /// `canRestore()`.
    func canRestore() -> Bool { id != "\u{0}" && !(text ?? "").isEmpty }
}
