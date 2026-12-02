import Foundation

/// The Kotlin `String` operations the View toolkit's composer relies on, on UTF-16 units
/// with Kotlin's whitespace — Core's `KotlinText` is internal to Core.
enum KotlinString {

    /// Kotlin's `Char.isWhitespace()` on one UTF-16 unit.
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

    /// Kotlin's `isNotBlank()`.
    static func isNotBlank(_ s: String) -> Bool { !isBlank(s) }

    /// Kotlin's `trim()`.
    static func trim(_ s: String) -> String {
        let units = Array(s.utf16)
        var start = 0, end = units.count
        while start < end && isWhitespace(units[start]) { start += 1 }
        while end > start && isWhitespace(units[end - 1]) { end -= 1 }
        return String(decoding: units[start..<end], as: UTF16.self)
    }

    /// Kotlin's `length`.
    static func length(_ s: String) -> Int { s.utf16.count }

    /// Kotlin's `lastIndexOf(string, startIndex)`.
    static func lastIndexOf(_ s: String, _ needle: String, _ startIndex: Int) -> Int {
        let hay = Array(s.utf16), n = Array(needle.utf16)
        guard !n.isEmpty, n.count <= hay.count else { return n.isEmpty ? min(startIndex, hay.count) : -1 }
        var i = min(startIndex, hay.count - n.count)
        while i >= 0 {
            if hay[i..<(i + n.count)].elementsEqual(n) { return i }
            i -= 1
        }
        return -1
    }
}
