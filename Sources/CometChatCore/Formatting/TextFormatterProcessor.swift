import Foundation

/// Swaps displayed prompt text for its wire text. Android:
/// `chatuikit-core/…/core/mentions/TextFormatterProcessor.kt` (`processSpans`,
/// `processPrompts`, `ProcessingResult`).
///
/// Offsets and matching are in UTF-16 code units, as they are on the JVM.
public enum TextFormatterProcessor {

    /// Android `ProcessingResult`.
    public struct ProcessingResult: Hashable, Sendable {
        public let processedText: String
        public let originalText: String
    }

    /// Replace each range with its wire text, the last range first. A range is inclusive
    /// (Kotlin `IntRange`) and is skipped unless it starts at 0 or later and ends inside
    /// the text as it stands when its turn comes. Android `processSpans` (`:40-60`).
    public static func processSpans(_ text: String,
                                    spanToUnderlyingMap: [ClosedRange<Int>: String]) -> ProcessingResult {
        if spanToUnderlyingMap.isEmpty { return ProcessingResult(processedText: text, originalText: text) }
        // `sortedByDescending` is stable; a dictionary has no order to keep, and ranges
        // are unique keys, so only equal starts need a tie-break — take the longer first,
        // deterministically.
        let sorted = spanToUnderlyingMap.sorted {
            $0.key.lowerBound != $1.key.lowerBound ? $0.key.lowerBound > $1.key.lowerBound
                                                   : $0.key.upperBound > $1.key.upperBound
        }
        let result = NSMutableString(string: text)
        for (range, underlying) in sorted where range.lowerBound >= 0 && range.upperBound < result.length {
            result.replaceCharacters(in: NSRange(location: range.lowerBound, length: range.count),
                                     with: underlying)
        }
        return ProcessingResult(processedText: result as String, originalText: text)
    }

    /// Replace **every** occurrence of each prompt with its wire text, prompts in the
    /// map's order. Android `processPrompts` (`:69-86`) — `String.replace`, so a plain
    /// `@Name` the user typed is replaced too if it equals a mention's prompt.
    ///
    /// Takes key-value pairs rather than a dictionary: Android iterates a `Map` in
    /// insertion order, and a Swift `Dictionary` has none.
    public static func processPrompts(_ text: String,
                                      promptToUnderlyingMap: KeyValuePairs<String, String>) -> ProcessingResult {
        processPrompts(text, promptToUnderlying: promptToUnderlyingMap.map { ($0.key, $0.value) })
    }

    public static func processPrompts(_ text: String,
                                      promptToUnderlying: [(String, String)]) -> ProcessingResult {
        if promptToUnderlying.isEmpty { return ProcessingResult(processedText: text, originalText: text) }
        var result = text
        for (prompt, underlying) in promptToUnderlying {
            result = javaReplace(result, prompt, underlying)
        }
        return ProcessingResult(processedText: result, originalText: text)
    }

    /// The wire text of formatted text: every run marked with `CometChatMentionAttribute`
    /// is replaced by the mention's `underlyingText`, the rest kept.
    ///
    /// The `AttributedString` form of `processSpans` — the ranges are the mention runs.
    /// Serialising what a mentions formatter produced gives back the text it was given,
    /// for every mention it resolved.
    public static func underlyingText(of text: AttributedString) -> String {
        var out = ""
        for run in text.runs {
            if let mention = run[CometChatMentionAttribute.self] {
                out += mention.underlyingText
            } else {
                out += String(text[run.range].characters)
            }
        }
        return out
    }

    /// Kotlin `String.replace(old, new)`: literal, UTF-16, left to right, non-overlapping.
    /// An empty `old` inserts `new` between every code unit and at both ends, as the JVM does.
    static func javaReplace(_ s: String, _ old: String, _ new: String) -> String {
        let ns = s as NSString
        if old.isEmpty {
            var out = new
            for i in 0..<ns.length { out += ns.substring(with: NSRange(location: i, length: 1)) + new }
            return out
        }
        return ns.replacingOccurrences(of: old, with: new, options: .literal,
                                       range: NSRange(location: 0, length: ns.length))
    }
}
