import Foundation

/// Kotlin's `String` operations, as the composer's formatter package uses them.
///
/// Android's rich-text engine (`chatuikit-core/…/core/formatter/`) measures every position
/// in **UTF-16 code units** — a Kotlin `String` is UTF-16 — and uses Kotlin's and Java's
/// definitions of whitespace, trimming, splitting and regular expressions. A Swift
/// `String` counts `Character`s and compares by canonical equivalence, so a port written
/// with Swift's own operations would place spans on the wrong characters around emoji and
/// combining marks, and would disagree about what is blank. Every operation here works on
/// UTF-16 units with Kotlin's semantics; the formatter files call nothing else.
///
/// Out-of-range indices trap, as Kotlin's throw `StringIndexOutOfBoundsException` — the
/// same inputs fail on both platforms.
enum KotlinText {

    // MARK: Length and slicing

    /// Kotlin's `length`: UTF-16 code units.
    static func length(_ s: String) -> Int { s.utf16.count }

    /// Kotlin's `substring(start, end)`.
    static func substring(_ s: String, _ start: Int, _ end: Int) -> String {
        let units = s.utf16
        precondition(start >= 0 && end <= units.count && start <= end,
                     "substring(\(start), \(end)) of length \(units.count)")
        let a = units.index(units.startIndex, offsetBy: start)
        let b = units.index(a, offsetBy: end - start)
        return String(decoding: Array(units[a..<b]), as: UTF16.self)
    }

    /// Kotlin's `substring(start)`.
    static func substring(_ s: String, _ start: Int) -> String {
        substring(s, start, length(s))
    }

    /// Kotlin's `s[i]`.
    static func char(_ s: String, _ i: Int) -> UInt16 {
        let units = s.utf16
        precondition(i >= 0 && i < units.count, "index \(i) of length \(units.count)")
        return units[units.index(units.startIndex, offsetBy: i)]
    }

    /// Kotlin's `getOrNull(i)`.
    static func charOrNull(_ s: String, _ i: Int) -> UInt16? {
        i >= 0 && i < length(s) ? char(s, i) : nil
    }

    // MARK: Searching

    /// Kotlin's `indexOf(char, startIndex)` — Java's: a negative start searches from 0,
    /// a start past the end finds nothing.
    static func indexOf(_ s: String, _ c: Character, _ startIndex: Int = 0) -> Int {
        let target = unit(c)
        let units = Array(s.utf16)
        var i = max(startIndex, 0)
        while i < units.count {
            if units[i] == target { return i }
            i += 1
        }
        return -1
    }

    /// Kotlin's `lastIndexOf(char, startIndex)` — Java's: a start past the end searches
    /// the whole string, a negative start finds nothing.
    static func lastIndexOf(_ s: String, _ c: Character, _ startIndex: Int? = nil) -> Int {
        let target = unit(c)
        let units = Array(s.utf16)
        var i = min(startIndex ?? units.count - 1, units.count - 1)
        while i >= 0 {
            if units[i] == target { return i }
            i -= 1
        }
        return -1
    }

    /// Kotlin's `indexOf(string)`.
    static func indexOf(_ s: String, _ needle: String) -> Int {
        let hay = Array(s.utf16), n = Array(needle.utf16)
        guard n.count <= hay.count else { return -1 }
        for i in 0...(hay.count - n.count) where hay[i..<(i + n.count)].elementsEqual(n) { return i }
        return -1
    }

    /// Kotlin's `lastIndexOf(string, startIndex)` — Java's: the last occurrence starting
    /// at or before `startIndex`.
    static func lastIndexOf(_ s: String, _ needle: String, _ startIndex: Int? = nil) -> Int {
        let hay = Array(s.utf16), n = Array(needle.utf16)
        var i = min(startIndex ?? hay.count, hay.count - n.count)
        while i >= 0 {
            if hay[i..<(i + n.count)].elementsEqual(n) { return i }
            i -= 1
        }
        return -1
    }

    /// Kotlin's `contains(string)` / `contains(char)`.
    static func contains(_ s: String, _ needle: String) -> Bool { indexOf(s, needle) >= 0 }

    /// Kotlin's `startsWith(prefix)` — code unit for code unit, not by `Character`.
    static func startsWith(_ s: String, _ prefix: String) -> Bool {
        s.utf16.starts(with: prefix.utf16)
    }

    /// Kotlin's `endsWith(suffix)`.
    static func endsWith(_ s: String, _ suffix: String) -> Bool {
        s.utf16.reversed().starts(with: suffix.utf16.reversed())
    }

    /// Kotlin's `removePrefix(prefix)`.
    static func removePrefix(_ s: String, _ prefix: String) -> String {
        startsWith(s, prefix) ? substring(s, length(prefix)) : s
    }

    /// Kotlin's `replaceFirst(old, new)` for a literal `old`.
    static func replaceFirst(_ s: String, _ old: String, _ new: String) -> String {
        let i = indexOf(s, old)
        guard i >= 0 else { return s }
        return substring(s, 0, i) + new + substring(s, i + length(old))
    }

    /// Kotlin's `replaceRange(start, end, replacement)`.
    static func replaceRange(_ s: String, _ start: Int, _ end: Int, _ replacement: String) -> String {
        precondition(start <= end, "End index (\(end)) is less than start index (\(start)).")
        return substring(s, 0, start) + replacement + substring(s, end)
    }

    /// Kotlin's `removeRange(start, end)`.
    static func removeRange(_ s: String, _ start: Int, _ end: Int) -> String {
        replaceRange(s, start, end, "")
    }

    /// Java's `StringBuilder.insert(offset, str)`.
    static func insert(_ s: String, _ offset: Int, _ str: String) -> String {
        substring(s, 0, offset) + str + substring(s, offset)
    }

    // MARK: Whitespace

    /// Kotlin's `Char.isWhitespace()`: Java's `isWhitespace` or `isSpaceChar` — the Unicode
    /// space, line and paragraph separators, plus `\t \n \u{0B} \f \r` and `\u{1C}`–`\u{1F}`.
    /// A surrogate is never whitespace. Differs from `CharacterSet.whitespacesAndNewlines`,
    /// which includes `\u{85}` and excludes `\u{1C}`–`\u{1F}`.
    static func isWhitespace(_ unit: UInt16) -> Bool {
        if (0x09...0x0D).contains(unit) || (0x1C...0x1F).contains(unit) { return true }
        guard let scalar = Unicode.Scalar(unit) else { return false }
        switch scalar.properties.generalCategory {
        case .spaceSeparator, .lineSeparator, .paragraphSeparator: return true
        default: return false
        }
    }

    /// Kotlin's `isBlank()`.
    static func isBlank(_ s: String) -> Bool { s.utf16.allSatisfy(isWhitespace) }

    /// Kotlin's `trim()`.
    static func trim(_ s: String) -> String {
        let units = Array(s.utf16)
        var start = 0, end = units.count
        while start < end && isWhitespace(units[start]) { start += 1 }
        while end > start && isWhitespace(units[end - 1]) { end -= 1 }
        return String(decoding: units[start..<end], as: UTF16.self)
    }

    /// Kotlin's `trimStart()`.
    static func trimStart(_ s: String) -> String {
        let units = Array(s.utf16)
        var start = 0
        while start < units.count && isWhitespace(units[start]) { start += 1 }
        return String(decoding: units[start...], as: UTF16.self)
    }

    /// Kotlin's `trimEnd(char)`.
    static func trimEnd(_ s: String, _ c: Character) -> String {
        let target = unit(c)
        let units = Array(s.utf16)
        var end = units.count
        while end > 0 && units[end - 1] == target { end -= 1 }
        return String(decoding: units[..<end], as: UTF16.self)
    }

    // MARK: Splitting

    /// Kotlin's `split("\n")` / `split('\n')`: every piece, empty ones included.
    static func split(_ s: String, _ separator: Character) -> [String] {
        let target = unit(separator)
        var result: [String] = []
        var current: [UInt16] = []
        for u in s.utf16 {
            if u == target {
                result.append(String(decoding: current, as: UTF16.self))
                current = []
            } else {
                current.append(u)
            }
        }
        result.append(String(decoding: current, as: UTF16.self))
        return result
    }

    /// Kotlin's `lines()`: splits on `\r\n`, `\n` and `\r`.
    static func lines(_ s: String) -> [String] {
        let units = Array(s.utf16)
        var result: [String] = []
        var start = 0, i = 0
        while i < units.count {
            if units[i] == 0x0D || units[i] == 0x0A {
                result.append(String(decoding: units[start..<i], as: UTF16.self))
                if units[i] == 0x0D && i + 1 < units.count && units[i + 1] == 0x0A { i += 1 }
                start = i + 1
            }
            i += 1
        }
        result.append(String(decoding: units[start...], as: UTF16.self))
        return result
    }

    // MARK: Characters and numbers

    /// Kotlin's `Char.isLetterOrDigit()` on one UTF-16 unit: a surrogate is neither.
    static func isLetterOrDigit(_ unit: UInt16) -> Bool {
        guard let scalar = Unicode.Scalar(unit) else { return false }
        switch scalar.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter,
             .otherLetter, .decimalNumber:
            return true
        default:
            return false
        }
    }

    /// Kotlin's `String.toIntOrNull()` — a 32-bit `Int`, so a number past 2³¹−1 is `nil`
    /// as on Android, not a 64-bit Swift value.
    static func toIntOrNull(_ s: String) -> Int32? { Int32(s) }

    // MARK: -

    static func unit(_ c: Character) -> UInt16 {
        let units = Array(String(c).utf16)
        precondition(units.count == 1, "a Kotlin Char is one UTF-16 unit")
        return units[0]
    }
}

/// A Java regular expression, run with `NSRegularExpression` on UTF-16 offsets.
///
/// ICU's syntax is Java's, but its `\d`, `\s` and `\w` are Unicode-aware where Java's are
/// ASCII, and its `.` also stops at `\u{0B}` and `\u{0C}`. Patterns handed to this type are
/// therefore written with explicit classes: `[0-9]` for `\d`, `[ \t\n\u{0B}\f\r]` for `\s`,
/// and `[^\n\r\u{85}\u{2028}\u{2029}]` for `.`.
struct KotlinRegex {
    /// Java's `\s`.
    static let space = "[ \\t\\n\\x{0B}\\f\\r]"
    /// Java's `.` without `DOTALL`.
    static let dot = "[^\\n\\r\\x{85}\\x{2028}\\x{2029}]"

    let regex: NSRegularExpression
    /// The same pattern anchored at both ends, for `matches`.
    private let whole: NSRegularExpression
    /// `find` and `findAll` pass over a match with a delimiter inside a bare URL
    /// (``MarkdownRenderer/firstMatchOutsideBareURLs(_:in:)``).
    private let skipsBareURLs: Bool

    init(_ pattern: String, skippingBareURLs: Bool = false) {
        // `try!` on literals: a malformed pattern is a programming error the tests catch.
        regex = try! NSRegularExpression(pattern: pattern)
        whole = try! NSRegularExpression(pattern: "\\A(?:" + pattern + ")\\z")
        skipsBareURLs = skippingBareURLs
    }

    /// `_italic_` with ``MarkdownRenderer/underscoreItalicPattern``'s word-boundary rule, outside
    /// bare URLs — the one underscore rule, shared by every Kotlin-shaped parser in Core.
    static let underscoreItalic = KotlinRegex(MarkdownRenderer.underscoreItalicPattern, skippingBareURLs: true)

    struct Match {
        let range: NSRange
        let groups: [String]
        var start: Int { range.location }
        /// Kotlin's `range.last + 1`.
        var end: Int { range.location + range.length }
    }

    /// Kotlin's `Regex.find(text)`.
    func find(_ s: String) -> Match? {
        let ns = s as NSString
        let first = skipsBareURLs
            ? MarkdownRenderer.firstMatchOutsideBareURLs(regex, in: s)
            : regex.firstMatch(in: s, range: NSRange(location: 0, length: ns.length))
        guard let m = first else { return nil }
        return Self.match(m, in: ns)
    }

    /// Kotlin's `Regex.findAll(text)`.
    func findAll(_ s: String) -> [Match] {
        let ns = s as NSString
        let all = skipsBareURLs
            ? MarkdownRenderer.matchesOutsideBareURLs(regex, in: s)
            : regex.matches(in: s, range: NSRange(location: 0, length: ns.length))
        return all.map { Self.match($0, in: ns) }
    }

    /// Kotlin's `String.matches(regex)`: the whole string.
    func matches(_ s: String) -> Bool {
        whole.firstMatch(in: s, range: NSRange(location: 0, length: (s as NSString).length)) != nil
    }

    /// Kotlin's `String.replace(regex, replacement)` with a literal replacement.
    func replaceAll(_ s: String, with replacement: String) -> String {
        let ns = s as NSString
        return regex.stringByReplacingMatches(in: s, range: NSRange(location: 0, length: ns.length),
                                              withTemplate: NSRegularExpression.escapedTemplate(for: replacement))
    }

    private static func match(_ m: NSTextCheckingResult, in ns: NSString) -> Match {
        let groups = (0..<m.numberOfRanges).map { i -> String in
            let r = m.range(at: i)
            return r.location == NSNotFound ? "" : ns.substring(with: r)
        }
        return Match(range: m.range, groups: groups)
    }
}
