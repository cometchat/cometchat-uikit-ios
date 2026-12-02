import Foundation

/// Detects a mention being typed: the tracking character before the caret, and the query
/// after it. Android's `MentionDetector` (`chatuikit-core/…/core/mentions/MentionDetector.kt`
/// at ff3d94b42), which Compose's composer runs on every value change through
/// `detectMention` (`MentionDetection.kt:96-119`).
///
/// Offsets are UTF-16, as Kotlin's `String` indices are. Kotlin's `Char` is one UTF-16 code
/// unit, so a tracking character outside the Basic Multilingual Plane cannot exist on
/// Android; here such a character never matches.
///
/// A mention is detected when, searching back from the caret, the first tracking character
/// found is at the start or after a space or newline, and is not immediately followed by a
/// space or newline — checked against the **whole** text, not the caret, so typing `@`
/// before an existing space is not a mention. The search does not stop at spaces ("@John
/// Paul"), only at a newline; a query ending in two spaces closes the mention.
public final class MentionDetector {

    /// Android's `MentionDetectionResult`.
    public struct MentionDetectionResult: Hashable, Sendable {
        /// Whether a mention is being typed.
        public let isActive: Bool
        /// The text between the tracking character and the caret.
        public let query: String
        /// The tracking character's offset; -1 when inactive.
        public let triggerIndex: Int
        /// The caret's offset; -1 when inactive.
        public let cursorPosition: Int

        /// Creates a result.
        public init(isActive: Bool, query: String, triggerIndex: Int, cursorPosition: Int) {
            self.isActive = isActive
            self.query = query
            self.triggerIndex = triggerIndex
            self.cursorPosition = cursorPosition
        }

        /// Android `MentionDetectionResult.INACTIVE`.
        public static let inactive = MentionDetectionResult(isActive: false, query: "",
                                                            triggerIndex: -1, cursorPosition: -1)
    }

    private let trackingCharacter: Character

    /// Creates a detector for `trackingCharacter`, `@` by default.
    public init(trackingCharacter: Character = "@") {
        self.trackingCharacter = trackingCharacter
    }

    private static let space = UInt16(0x20)
    private static let newline = UInt16(0x0A)

    /// Android `detectMention(text, cursorPosition)`.
    public func detectMention(_ text: String, _ cursorPosition: Int) -> MentionDetectionResult {
        let units = Array(text.utf16)
        if units.isEmpty || cursorPosition <= 0 || cursorPosition > units.count {
            return .inactive
        }
        let tracking: UInt16? = trackingCharacter.utf16.count == 1 ? trackingCharacter.utf16.first : nil

        var triggerIndex = -1
        var i = cursorPosition - 1
        while i >= 0 {
            let char = units[i]
            if let tracking, char == tracking {
                if i == 0 || units[i - 1] == Self.space || units[i - 1] == Self.newline {
                    if i < units.count - 1 && (units[i + 1] == Self.space || units[i + 1] == Self.newline) {
                        return .inactive
                    }
                    triggerIndex = i
                }
                break
            }
            if char == Self.newline { break }
            i -= 1
        }
        if triggerIndex == -1 { return .inactive }

        let queryUnits = units[(triggerIndex + 1)..<cursorPosition]
        if let last = queryUnits.last {
            let secondLast: UInt16? = queryUnits.count > 1 ? queryUnits[queryUnits.endIndex - 2] : nil
            if last == Self.space && secondLast == Self.space { return .inactive }
        }
        let query = (text as NSString).substring(with: NSRange(location: triggerIndex + 1,
                                                                length: cursorPosition - triggerIndex - 1))
        return MentionDetectionResult(isActive: true, query: query,
                                      triggerIndex: triggerIndex, cursorPosition: cursorPosition)
    }

    /// Android `isTrackingCharacter(char)`.
    public func isTrackingCharacter(_ char: Character) -> Bool { char == trackingCharacter }

    /// Android `getTrackingCharacter()`.
    public func getTrackingCharacter() -> Character { trackingCharacter }

    /// Android `getReplacementRange` — the trigger to the caret, or `(-1, -1)` when inactive.
    public func getReplacementRange(_ text: String, _ detectionResult: MentionDetectionResult) -> (Int, Int) {
        guard detectionResult.isActive else { return (-1, -1) }
        return (detectionResult.triggerIndex, detectionResult.cursorPosition)
    }
}

/// Holds the last detection result. Android's `MentionDetectionState`
/// (`MentionDetector.kt:147-203`). Public on Android and used by neither toolkit's composer.
public final class MentionDetectionState {
    private let detector: MentionDetector
    private var currentResult = MentionDetector.MentionDetectionResult.inactive

    /// Creates the state over `detector`, starting inactive.
    public init(detector: MentionDetector = MentionDetector()) {
        self.detector = detector
    }

    /// Detect, store and return.
    @discardableResult
    public func update(_ text: String, _ cursorPosition: Int) -> MentionDetector.MentionDetectionResult {
        currentResult = detector.detectMention(text, cursorPosition)
        return currentResult
    }

    /// The last stored result.
    public func getCurrentResult() -> MentionDetector.MentionDetectionResult { currentResult }
    /// True if the last result is an active mention.
    public func isActive() -> Bool { currentResult.isActive }
    /// The last result's query.
    public func getQuery() -> String { currentResult.query }
    /// The last result's trigger offset; -1 when inactive.
    public func getTriggerIndex() -> Int { currentResult.triggerIndex }
    /// Resets the stored result to inactive.
    public func reset() { currentResult = .inactive }
    /// The last result's trigger-to-caret range, or `(-1, -1)` when inactive.
    public func getReplacementRange(_ text: String) -> (Int, Int) {
        detector.getReplacementRange(text, currentResult)
    }
    /// The detector's tracking character.
    public func getTrackingCharacter() -> Character { detector.getTrackingCharacter() }
}
