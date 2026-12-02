import Foundation

/// Lets ``RichTextEditorController`` query and change the mentions in the text view —
/// Android's `MentionSpanProvider` (`chatuikit-core/…/core/formatter/MentionSpanProvider.kt`).
///
/// The controller knows no toolkit's mention type; each toolkit implements this over its
/// own text view, so the controller can turn mentions into ``ConsumedMentionSpan``s when
/// code formatting is applied, and restore them when it is removed. Offsets are UTF-16.
public protocol MentionSpanProvider: AnyObject {

    /// All mentions whose ranges overlap `start..<end`, ordered by start position.
    func getMentionsInRange(_ start: Int, _ end: Int) -> [MentionSpanProviderMentionInfo]

    /// Removes the mention at `start..<end`, leaving its text as plain text.
    func removeMentionSpan(_ start: Int, _ end: Int)

    /// Re-creates the mention at `start..<end` from `consumed`. The text is unchanged.
    func restoreMentionSpan(_ start: Int, _ end: Int, _ consumed: ConsumedMentionSpan)
}

extension MentionSpanProvider {
    /// Android's nested `MentionSpanProvider.MentionInfo`.
    public typealias MentionInfo = MentionSpanProviderMentionInfo
}

/// A mention found in a range — Android's `MentionSpanProvider.MentionInfo`. (A Swift
/// protocol cannot nest a type, so it is top-level, with `MentionSpanProvider.MentionInfo`
/// as its alias.) `suggestionItem` and `textAppearance` are `AnyHashable?` for the reason
/// given on ``ConsumedMentionSpan``.
public struct MentionSpanProviderMentionInfo: Hashable {
    /// Inclusive start in the plain text.
    public let start: Int
    /// Exclusive end in the plain text.
    public let end: Int
    /// The mention's tracking character, e.g. `@`.
    public let id: Character
    /// The mention's display text.
    public let displayText: String
    /// The toolkit's suggestion item for the mention.
    public let suggestionItem: AnyHashable?
    /// The toolkit's text appearance for the mention.
    public let textAppearance: AnyHashable?

    /// Creates the mention info.
    public init(start: Int, end: Int, id: Character, displayText: String,
                suggestionItem: AnyHashable?, textAppearance: AnyHashable?) {
        self.start = start
        self.end = end
        self.id = id
        self.displayText = displayText
        self.suggestionItem = suggestionItem
        self.textAppearance = textAppearance
    }
}
