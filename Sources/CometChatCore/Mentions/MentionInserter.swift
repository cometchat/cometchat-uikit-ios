import Foundation

/// Inserts a picked mention into text. Android's `MentionInserter`
/// (`chatuikit-core/…/core/mentions/MentionInserter.kt:9-87` at ff3d94b42). Offsets are UTF-16,
/// as Kotlin's `String` indices are.
public enum MentionInserter {

    /// Android `MentionInserter.InsertionResult`.
    public struct InsertionResult: Hashable, Sendable {
        /// The text with the mention inserted.
        public let newText: String
        /// The caret after the prompt and its trailing space.
        public let newCursorPosition: Int
        /// What the input shows — `@Name`.
        public let promptText: String
        /// What is sent in its place — `<@uid:X>`.
        public let underlyingText: String
        /// Where the prompt starts in `newText`.
        public let spanStart: Int
        /// Where the prompt ends in `newText`, trailing whitespace excluded.
        public let spanEnd: Int

        /// Creates a result.
        public init(newText: String, newCursorPosition: Int, promptText: String, underlyingText: String,
                    spanStart: Int, spanEnd: Int) {
            self.newText = newText
            self.newCursorPosition = newCursorPosition
            self.promptText = promptText
            self.underlyingText = underlyingText
            self.spanStart = spanStart
            self.spanEnd = spanEnd
        }
    }

    /// Replace the tracking character and the query — `triggerIndex..<cursorPosition` — with
    /// the prompt and one space (unless the prompt already ends with one). Android
    /// `calculateInsertion` (`:38-65`).
    ///
    /// Kotlin's `substring` throws `StringIndexOutOfBoundsException` when `triggerIndex` is
    /// past the end of the text; the slicing here traps the same way. The composer only
    /// calls it with the indices its detection found in the same text.
    public static func calculateInsertion(currentText: String, triggerIndex: Int, cursorPosition: Int,
                                          promptText: String, underlyingText: String) -> InsertionResult {
        let units = Array(currentText.utf16)
        let beforeTrigger = triggerIndex > 0 ? string(units[0..<triggerIndex]) : ""
        let afterCursor = cursorPosition < units.count ? string(units[cursorPosition...]) : ""
        let mentionWithSpace = promptText.hasSuffix(" ") ? promptText : "\(promptText) "
        let newText = beforeTrigger + mentionWithSpace + afterCursor
        let beforeLength = beforeTrigger.utf16.count
        return InsertionResult(
            newText: newText,
            newCursorPosition: beforeLength + mentionWithSpace.utf16.count,
            promptText: promptText,
            underlyingText: underlyingText,
            spanStart: beforeLength,
            spanEnd: beforeLength + kotlinTrimEnd(promptText).utf16.count)
    }

    /// Android `replacePromptsWithUnderlying` (`:77-86`): every literal occurrence of each
    /// prompt, in the map's order (Kotlin's `mapOf` keeps insertion order). Unused by both
    /// toolkits' composers.
    public static func replacePromptsWithUnderlying(_ text: String,
                                                    _ mentions: KeyValuePairs<String, String>) -> String {
        var result = text
        for (prompt, underlying) in mentions {
            if prompt.isEmpty {
                // Kotlin's `replace("", x)` puts `x` at every UTF-16 boundary, ends included.
                let units = Array(result.utf16)
                var out = underlying
                for u in units { out += string([u][...]) + underlying }
                result = out
            } else {
                result = (result as NSString).replacingOccurrences(
                    of: prompt, with: underlying, options: .literal,
                    range: NSRange(location: 0, length: (result as NSString).length))
            }
        }
        return result
    }

    /// Kotlin `trimEnd()`: drops trailing characters for which `Char.isWhitespace` holds.
    static func kotlinTrimEnd(_ s: String) -> String {
        var units = Array(s.utf16)
        while let last = units.last, isKotlinWhitespace(last) { units.removeLast() }
        return string(units[...])
    }

    /// Kotlin `Char.isWhitespace` for one UTF-16 unit: Java's whitespace or a space separator.
    static func isKotlinWhitespace(_ u: UInt16) -> Bool {
        switch u {
        case 0x09...0x0D, 0x1C...0x1F, 0x20: return true
        case 0x85: return false
        default:
            guard let scalar = Unicode.Scalar(u) else { return false }
            return scalar.properties.generalCategory == .spaceSeparator
                || scalar.properties.generalCategory == .lineSeparator
                || scalar.properties.generalCategory == .paragraphSeparator
        }
    }

    static func string(_ units: ArraySlice<UInt16>) -> String {
        String(utf16CodeUnits: Array(units), count: units.count)
    }
}

/// One mention tracked in the input. Android's `SelectedMention` (`MentionInserter.kt:99-106`).
public struct SelectedMention: Hashable, Sendable {
    /// The id of the suggestion item picked — one tracked mention per id.
    public let id: String
    /// The name of the suggestion item picked.
    public let name: String
    /// What the input shows — `@Name`.
    public let promptText: String
    /// What is sent in its place — `<@uid:X>`.
    public let underlyingText: String
    /// UTF-16 offsets of the prompt in the input.
    public let spanStart: Int
    /// The prompt's end, exclusive of trailing whitespace.
    public let spanEnd: Int

    /// Creates a tracked mention.
    public init(id: String, name: String, promptText: String, underlyingText: String,
                spanStart: Int, spanEnd: Int) {
        self.id = id
        self.name = name
        self.promptText = promptText
        self.underlyingText = underlyingText
        self.spanStart = spanStart
        self.spanEnd = spanEnd
    }

    /// Kotlin's data-class `copy` for the two positions.
    func copy(spanStart: Int, spanEnd: Int) -> SelectedMention {
        SelectedMention(id: id, name: name, promptText: promptText, underlyingText: underlyingText,
                        spanStart: spanStart, spanEnd: spanEnd)
    }
}

/// The mentions tracked in an input. Android's `SelectedMentionsManager`
/// (`MentionInserter.kt:114-198`).
///
/// **One mention per id**: adding a mention whose id is already tracked removes the earlier
/// one first, so the same user mentioned twice is tracked once — at the later position.
public final class SelectedMentionsManager {
    private var selectedMentions: [SelectedMention] = []

    /// Creates an empty manager.
    public init() {}

    /// Android `addMention`: drop any mention with the same id, then append.
    public func addMention(_ mention: SelectedMention) {
        selectedMentions.removeAll { javaEquals($0.id, mention.id) }
        selectedMentions.append(mention)
    }

    /// Android `removeMention(id)`.
    public func removeMention(_ id: String) {
        selectedMentions.removeAll { javaEquals($0.id, id) }
    }

    /// Android `removeMentionAt(position)` — every mention whose span contains the position,
    /// **end included** (`spanStart..spanEnd`).
    public func removeMentionAt(_ position: Int) {
        selectedMentions.removeAll { position >= $0.spanStart && position <= $0.spanEnd }
    }

    /// Android `getMentions()` — a copy, in insertion order.
    public func getMentions() -> [SelectedMention] { selectedMentions }

    /// Removes every tracked mention.
    public func clear() { selectedMentions.removeAll() }

    /// Android `getPromptToUnderlyingMap()` — `associate`, so a later mention with the same
    /// prompt wins.
    public func getPromptToUnderlyingMap() -> [String: String] {
        var map: [String: String] = [:]
        for m in selectedMentions { map[m.promptText] = m.underlyingText }
        return map
    }

    /// Android `updatePositions(changeStart, changeLength)`: a mention ending before the change
    /// stays; one starting at or after it shifts; one the change falls inside is dropped.
    public func updatePositions(_ changeStart: Int, _ changeLength: Int) {
        selectedMentions = selectedMentions.compactMap { mention in
            if mention.spanEnd < changeStart { return mention }
            if mention.spanStart >= changeStart {
                return mention.copy(spanStart: mention.spanStart + changeLength,
                                    spanEnd: mention.spanEnd + changeLength)
            }
            return nil
        }
    }

    /// Android `isPositionInMention` — end included.
    public func isPositionInMention(_ position: Int) -> Bool {
        selectedMentions.contains { position >= $0.spanStart && position <= $0.spanEnd }
    }

    /// Android `getMentionAt` — the first whose span contains the position, end included.
    public func getMentionAt(_ position: Int) -> SelectedMention? {
        selectedMentions.first { position >= $0.spanStart && position <= $0.spanEnd }
    }
}
