import Foundation

/// The result of a text formatting operation: the new text and the new selection —
/// Android's `FormattedResult` (`chatuikit-core/…/core/formatter/FormattedResult.kt`).
/// Positions are UTF-16 offsets.
public struct FormattedResult: Hashable, Sendable {
    /// The text after applying or removing formatting.
    public let text: String
    /// The selection's start after the operation.
    public let newSelectionStart: Int
    /// The selection's end after the operation.
    public let newSelectionEnd: Int

    /// Creates a result from the new text and selection.
    public init(text: String, newSelectionStart: Int, newSelectionEnd: Int) {
        self.text = text
        self.newSelectionStart = newSelectionStart
        self.newSelectionEnd = newSelectionEnd
    }
}
