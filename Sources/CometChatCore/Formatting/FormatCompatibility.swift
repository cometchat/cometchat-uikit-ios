import Foundation

/// Compatibility rules between rich-text formats — Android's `FormatCompatibility`
/// (`chatuikit-core/…/core/formatter/FormatCompatibility.kt`), the rules the editor's
/// toolbar uses. (``RichTextFormat/incompatibleFormats`` is a second, different table
/// Android keeps for the v5 toolbar; both are ported.)
///
/// - A code block is incompatible with every other format.
/// - Bullet and ordered lists are mutually exclusive.
/// - A link is incompatible with inline code.
/// - All other inline formats are compatible.
public enum FormatCompatibility {

    private struct Pair: Hashable { let a: RichTextFormat; let b: RichTextFormat }

    private static let incompatiblePairs: [Pair] = [
        // Code block incompatible with everything
        Pair(a: .codeBlock, b: .bold),
        Pair(a: .codeBlock, b: .italic),
        Pair(a: .codeBlock, b: .underline),
        Pair(a: .codeBlock, b: .strikethrough),
        Pair(a: .codeBlock, b: .inlineCode),
        Pair(a: .codeBlock, b: .link),
        Pair(a: .codeBlock, b: .bulletList),
        Pair(a: .codeBlock, b: .orderedList),
        Pair(a: .codeBlock, b: .blockquote),
        // Bullet and ordered lists are mutually exclusive
        Pair(a: .bulletList, b: .orderedList),
        // Link incompatible with inline code
        Pair(a: .link, b: .inlineCode),
    ]

    /// The formats that should be disabled given the currently active ones.
    public static func getDisabledFormats(_ activeFormats: Set<RichTextFormat>) -> Set<RichTextFormat> {
        var disabled = Set<RichTextFormat>()
        for active in activeFormats {
            for pair in incompatiblePairs {
                if active == pair.a { disabled.insert(pair.b) }
                if active == pair.b { disabled.insert(pair.a) }
            }
        }
        return disabled
    }

    /// True if `format` is compatible with every one of `activeFormats`.
    public static func isCompatible(_ format: RichTextFormat, _ activeFormats: Set<RichTextFormat>) -> Bool {
        !getDisabledFormats(activeFormats).contains(format)
    }
}
