import Foundation

/// A formatting span over a range of the editor's plain text — Android's `RichTextSpan`
/// (`chatuikit-core/…/core/formatter/RichTextSpan.kt`).
///
/// Offsets are **UTF-16** code units, as on Android. Spans are immutable;
/// ``RichTextSpanManager`` produces new ones.
public struct RichTextSpan: Hashable, Sendable {
    /// Inclusive start in the plain text.
    public let start: Int
    /// Exclusive end in the plain text.
    public let end: Int
    /// The formats applied to this range.
    public let formats: Set<RichTextFormat>

    /// Creates a span.
    public init(start: Int, end: Int, formats: Set<RichTextFormat>) {
        self.start = start
        self.end = end
        self.formats = formats
    }

    /// True if this span covers zero or negative length.
    public var isEmpty: Bool { start >= end }

    /// Length of the span; never negative.
    public var length: Int { max(end - start, 0) }

    /// True if `position` is in `start..<end`.
    public func contains(_ position: Int) -> Bool { position >= start && position < end }

    /// True if this span overlaps `rangeStart..<rangeEnd`.
    public func overlaps(_ rangeStart: Int, _ rangeEnd: Int) -> Bool {
        start < rangeEnd && end > rangeStart
    }

    /// A copy shifted by `offset`.
    public func shift(_ offset: Int) -> RichTextSpan {
        RichTextSpan(start: start + offset, end: end + offset, formats: formats)
    }

    /// Kotlin's data-class `copy`.
    public func copy(start: Int? = nil, end: Int? = nil, formats: Set<RichTextFormat>? = nil) -> RichTextSpan {
        RichTextSpan(start: start ?? self.start, end: end ?? self.end, formats: formats ?? self.formats)
    }
}
