import Foundation

/// A mention turned into plain text by code formatting (inline code or a code block),
/// kept so the mention can be restored when the code formatting is removed — Android's
/// `ConsumedMentionSpan` (`chatuikit-core/…/core/formatter/ConsumedMentionSpan.kt`).
///
/// Android types `suggestionItem` and `textAppearance` as `Any?` so Core need not know
/// the toolkits' types; here they are `AnyHashable?`, which keeps them opaque to Core and
/// keeps Android's data-class equality over all four fields.
public struct ConsumedMentionSpan: Hashable {
    /// The mention's tracking character, e.g. `@`.
    public let id: Character
    /// The mention's display text.
    public let text: String?
    /// The toolkit's suggestion item for the mention (usually a ``SuggestionItem``).
    public let suggestionItem: AnyHashable?
    /// The toolkit's text appearance for the mention.
    public let textAppearance: AnyHashable?

    /// Creates a record of a consumed mention.
    public init(id: Character, text: String?, suggestionItem: AnyHashable?, textAppearance: AnyHashable?) {
        self.id = id
        self.text = text
        self.suggestionItem = suggestionItem
        self.textAppearance = textAppearance
    }

    /// True if there is enough data to restore the mention.
    public func canRestore() -> Bool { text != nil }
}
