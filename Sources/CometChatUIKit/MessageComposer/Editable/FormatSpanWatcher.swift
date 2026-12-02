import Foundation
import CometChatCore

/// The View toolkit's `FormatSpanWatcher` (`chatuikit-kotlin/…/shared/spans/FormatSpanWatcher.kt`,
/// "FSW"): keeps format spans' bounds right as text is typed or deleted, and holds the
/// pending formats a collapsed caret applies to what is typed next.
///
/// Ported line for line. Its `SpanWatcher` callbacks do nothing on Android (FSW:180-196),
/// so attaching it to the text is a no-op here: the composer calls
/// ``handleTextChanged(_:start:before:count:)`` from its text watcher, as KT does.
///
/// Two helpers it declares never act: the leading-margin extensions only touch
/// `LeadingMarginSpan.Standard` spans that are not format spans, and every
/// `LeadingMarginSpan.Standard` in the composer is one (the bullet, numbered and quote
/// spans) — so `extendLeadingMarginSpans…` find nothing to move. Kept as no-ops.
@MainActor
final class FormatSpanWatcher {

    private var isModifying = false
    /// Formats applied to newly typed text (FSW:44).
    private(set) var pendingFormats: Set<RichTextFormat> = []
    /// Formats turned off at the caret, so they are not re-detected (FSW:55).
    private(set) var explicitlyDisabledFormats: Set<RichTextFormat> = []

    // MARK: - Public API (FSW:61-176)

    func getPendingFormats() -> Set<RichTextFormat> { pendingFormats }

    func getExplicitlyDisabledFormats() -> Set<RichTextFormat> { explicitlyDisabledFormats }

    /// `togglePendingFormat` (FSW:87-104).
    @discardableResult
    func togglePendingFormat(_ format: RichTextFormat) -> Bool {
        if pendingFormats.contains(format) {
            pendingFormats.remove(format)
            explicitlyDisabledFormats.insert(format)
            return false
        } else if explicitlyDisabledFormats.contains(format) {
            explicitlyDisabledFormats.remove(format)
            pendingFormats.insert(format)
            return true
        } else {
            pendingFormats.insert(format)
            return true
        }
    }

    func isPendingFormat(_ format: RichTextFormat) -> Bool { pendingFormats.contains(format) }

    func isExplicitlyDisabled(_ format: RichTextFormat) -> Bool { explicitlyDisabledFormats.contains(format) }

    /// `clearPendingFormats` (FSW:120-123).
    func clearPendingFormats() {
        pendingFormats.removeAll()
        explicitlyDisabledFormats.removeAll()
    }

    func setPendingFormats(_ formats: Set<RichTextFormat>?) {
        pendingFormats = formats ?? []
        explicitlyDisabledFormats.removeAll()
    }

    /// `disableFormat` (FSW:138-141).
    func disableFormat(_ format: RichTextFormat) {
        pendingFormats.remove(format)
        explicitlyDisabledFormats.insert(format)
    }

    /// `disableFormatWithSpanUpdate` (FSW:147-151).
    func disableFormatWithSpanUpdate(_ e: ComposerEditable, _ format: RichTextFormat, _ cursorPos: Int) {
        pendingFormats.remove(format)
        explicitlyDisabledFormats.insert(format)
        updateSpanFlagsAtPosition(e, cursorPos, inclusive: false, targetFormat: format)
    }

    /// `enableFormat` (FSW:156-159).
    func enableFormat(_ format: RichTextFormat) {
        explicitlyDisabledFormats.remove(format)
        pendingFormats.insert(format)
    }

    func clearExplicitlyDisabled(_ format: RichTextFormat) { explicitlyDisabledFormats.remove(format) }

    /// `enableFormatWithSpanUpdate` (FSW:171-175).
    func enableFormatWithSpanUpdate(_ e: ComposerEditable, _ format: RichTextFormat, _ cursorPos: Int) {
        explicitlyDisabledFormats.remove(format)
        pendingFormats.insert(format)
        updateSpanFlagsAtPosition(e, cursorPos, inclusive: true, targetFormat: format)
    }

    /// `attachTo` — the watcher's span callbacks are empty, so there is nothing to attach.
    func attachTo(_ e: ComposerEditable?) {}

    // MARK: - Text changes (FSW:212-235)

    func handleTextChanged(_ e: ComposerEditable?, start: Int, before: Int, count: Int) {
        guard !isModifying, let e else { return }
        isModifying = true
        defer { isModifying = false }
        if count > before {
            let insertedLength = count - before
            handleTextInserted(e, start, insertedLength)
            if !pendingFormats.isEmpty && insertedLength > 0 {
                applyPendingFormats(e, start, start + insertedLength)
            }
        } else if before > count {
            handleTextDeleted(e, start, before - count)
        }
    }

    // MARK: - Insertion (FSW:262-326)

    private func handleTextInserted(_ e: ComposerEditable, _ insertPosition: Int, _ insertedLength: Int) {
        let insertEnd = min(insertPosition + insertedLength, e.length)
        let insertedText = insertPosition <= insertEnd ? e.substring(insertPosition, insertEnd) : ""
        let hasNewline = insertedText.contains("\n")

        for span in e.spans(0, e.length, RichTextFormatSpan.self) {
            let spanStart = e.spanStart(span)
            let spanEnd = e.spanEnd(span)
            let formatType = span.formatType
            let isFormatDisabled = explicitlyDisabledFormats.contains(formatType)

            let wasInsideSpan = insertPosition > spanStart && insertPosition <= spanEnd
            let wasAtSpanEnd = insertPosition == spanEnd

            if formatType == .link && wasAtSpanEnd { continue }

            if hasNewline && formatType == .orderedList && wasInsideSpan {
                truncateSpanAtNewline(e, span, insertPosition, insertedLength)
                continue
            }
            if hasNewline && formatType == .bulletList && wasInsideSpan {
                truncateSpanAtNewline(e, span, insertPosition, insertedLength)
                continue
            }

            if wasInsideSpan && !wasAtSpanEnd {
                if isFormatDisabled && EditableSpanManager.isTextStyleFormat(formatType) {
                    let originalSpanEnd = spanEnd - insertedLength
                    if insertPosition >= originalSpanEnd {
                        e.removeSpan(span)
                        if originalSpanEnd > spanStart {
                            e.setSpan(span, spanStart, originalSpanEnd, .exclusiveExclusive)
                        }
                        continue
                    }
                }
                if hasNewline && shouldSplitOnNewline(span) {
                    splitSpanAtNewline(e, span, insertPosition, insertedLength)
                }
                // CODE_BLOCK → extendLeadingMarginSpansForCodeBlock: nothing to extend (see type docs).
            } else if wasAtSpanEnd && spanStart < spanEnd && !isFormatDisabled {
                if !hasNewline || !shouldSplitOnNewline(span) {
                    extendSpanToIncludeInsertedText(e, span, spanStart, spanEnd, insertedLength)
                } else {
                    extendSpanToIncludeInsertedText(e, span, spanStart, spanEnd, insertedLength)
                    let updatedStart = e.spanStart(span)
                    let updatedEnd = e.spanEnd(span)
                    if updatedStart >= 0 && updatedEnd > updatedStart {
                        splitSpanAtNewline(e, span, insertPosition, insertedLength)
                    }
                }
            }
        }
    }

    // MARK: - Deletion (FSW:332-354)

    private func handleTextDeleted(_ e: ComposerEditable, _ deleteStart: Int, _ deletedLength: Int) {
        for span in e.spans(0, e.length, RichTextFormatSpan.self) {
            let s = e.spanStart(span), end = e.spanEnd(span)
            if s < 0 || end < 0 || s >= end { e.removeSpan(span) }
        }
        if e.isEmpty {
            clearPendingFormats()
            for ts in e.spans(0, 0, MonospaceSpan.self) { e.removeSpan(ts) }
        }
    }

    // MARK: - Pending formats (FSW:360-406)

    /// Formats never applied to a newline typed alone (FSW:686-691).
    static let skipOnNewlineFormats: Set<RichTextFormat> = [.orderedList, .bulletList, .blockquote, .inlineCode]
    /// Block formats checked per line (FSW:694-699).
    static let blockFormats: Set<RichTextFormat> = [.orderedList, .bulletList, .blockquote, .codeBlock]

    private func applyPendingFormats(_ e: ComposerEditable, _ start: Int, _ end: Int) {
        guard start < end else { return }
        let inserted = e.substring(start, end)
        let isOnlyNewline = inserted == "\n"

        // Kotlin iterates an EnumSet — declaration order.
        for format in RichTextFormat.enumOrder where pendingFormats.contains(format) {
            if isOnlyNewline && Self.skipOnNewlineFormats.contains(format) { continue }
            if isRangeCoveredByFormat(e, start, end, format) { continue }
            if Self.blockFormats.contains(format) && isLineAlreadyCoveredByBlockFormat(e, start, format) { continue }
            switch format {
            case .orderedList:
                e.setSpan(NumberedListFormatSpan(calculateNextListNumber(e, start)), start, end, .inclusiveInclusive)
            case .bulletList:
                e.setSpan(BulletListFormatSpan(), start, end, .inclusiveInclusive)
            case .inlineCode:
                e.setSpan(InlineCodeFormatSpan(), start, end, .inclusiveInclusive)
            case .blockquote:
                e.setSpan(BlockquoteFormatSpan(), start, end, .inclusiveInclusive)
            default:
                EditableSpanManager.applyFormat(e, start, end, format)
            }
        }
    }

    private func isLineAlreadyCoveredByBlockFormat(_ e: ComposerEditable, _ position: Int,
                                                   _ format: RichTextFormat) -> Bool {
        let lineStart = Self.findLineStart(e, position)
        let lineEnd = Self.findLineEnd(e, position)
        let searchEnd = min(max(lineEnd, lineStart + 1), e.length)
        return e.spans(lineStart, searchEnd, RichTextFormatSpan.self).contains { $0.formatType == format }
    }

    private func isRangeCoveredByFormat(_ e: ComposerEditable, _ start: Int, _ end: Int,
                                        _ format: RichTextFormat) -> Bool {
        e.spans(start, end, RichTextFormatSpan.self).contains { span in
            span.formatType == format && e.spanStart(span) <= start && e.spanEnd(span) >= end
        }
    }

    /// `calculateNextListNumber` (FSW:432-454): the previous line's highest number + 1.
    private func calculateNextListNumber(_ e: ComposerEditable, _ position: Int) -> Int {
        if position <= 0 { return 1 }
        var currentLineStart = position
        while currentLineStart > 0 && !e.isChar(currentLineStart - 1, "\n") { currentLineStart -= 1 }
        if currentLineStart == 0 { return 1 }
        let prevLineEnd = currentLineStart - 1
        var prevLineStart = prevLineEnd
        while prevLineStart > 0 && !e.isChar(prevLineStart - 1, "\n") { prevLineStart -= 1 }
        let spans = e.spans(prevLineStart, prevLineEnd + 1, NumberedListFormatSpan.self)
        guard let maxNumber = spans.map(\.number).max() else { return 1 }
        return maxNumber + 1
    }

    // MARK: - Span helpers (FSW:460-591)

    private func truncateSpanAtNewline(_ e: ComposerEditable, _ span: RichTextFormatSpan,
                                       _ insertPosition: Int, _ insertedLength: Int) {
        let spanStart = e.spanStart(span)
        guard let flags = e.spanFlags(span) else { return }
        let insertEnd = insertPosition + insertedLength
        var newlinePos = -1
        var i = insertPosition
        while i < min(insertEnd, e.length) {
            if e.isChar(i, "\n") { newlinePos = i; break }
            i += 1
        }
        if newlinePos == -1 { return }
        if spanStart < newlinePos {
            e.removeSpan(span)
            e.setSpan(span, spanStart, newlinePos, flags)
        } else {
            e.removeSpan(span)
        }
    }

    private func extendSpanToIncludeInsertedText(_ e: ComposerEditable, _ span: RichTextFormatSpan,
                                                 _ spanStart: Int, _ spanEnd: Int, _ insertedLength: Int) {
        guard let flags = e.spanFlags(span) else { return }
        let newEnd = min(spanEnd + insertedLength, e.length)
        if newEnd > spanStart {
            e.removeSpan(span)
            e.setSpan(span, spanStart, newEnd, flags)
            // CODE_BLOCK → extendLeadingMarginSpans: nothing to extend (see type docs).
        }
    }

    private func splitSpanAtNewline(_ e: ComposerEditable, _ span: RichTextFormatSpan,
                                    _ insertPosition: Int, _ insertedLength: Int) {
        let spanStart = e.spanStart(span)
        let spanEnd = e.spanEnd(span)
        guard let flags = e.spanFlags(span) else { return }
        let formatType = span.formatType
        let insertEnd = insertPosition + insertedLength
        var newlinePos = -1
        var i = insertPosition
        while i < min(insertEnd, e.length) {
            if e.isChar(i, "\n") { newlinePos = i; break }
            i += 1
        }
        if newlinePos == -1 { return }
        e.removeSpan(span)
        if spanStart < newlinePos {
            e.setSpan(createSpanCopy(span), spanStart, newlinePos, flags)
        }
        let afterNewline = newlinePos + 1
        if afterNewline < spanEnd {
            e.setSpan(createSpanCopy(span), afterNewline, spanEnd, flags)
        }
        if shouldContinueFormatOnNewLine(formatType) {
            pendingFormats.insert(formatType)
            explicitlyDisabledFormats.remove(formatType)
        }
    }

    /// `updateSpanFlagsAtPosition` (FSW:597-636). For a code block it also re-flags every
    /// `LeadingMarginSpan.Standard` other than a quote with the span's exact bounds — which
    /// are the bullet and numbered list spans.
    private func updateSpanFlagsAtPosition(_ e: ComposerEditable, _ position: Int, inclusive: Bool,
                                           targetFormat: RichTextFormat) {
        guard position >= 0, position <= e.length else { return }
        for span in e.spans(0, e.length, RichTextFormatSpan.self) where span.formatType == targetFormat {
            let spanStart = e.spanStart(span)
            let spanEnd = e.spanEnd(span)
            guard spanStart <= position && position <= spanEnd else { continue }
            let newFlags: SpanFlag = inclusive ? .inclusiveInclusive : .exclusiveExclusive
            guard let current = e.spanFlags(span) else { continue }
            // `(current and SPAN_INCLUSIVE_INCLUSIVE) != (new and SPAN_INCLUSIVE_INCLUSIVE)`.
            if Self.inclusiveBits(current) != Self.inclusiveBits(newFlags) {
                e.removeSpan(span)
                e.setSpan(span, spanStart, spanEnd, newFlags)
                if targetFormat == .codeBlock {
                    let margins: [RichTextFormatSpan] = e.spans(spanStart, spanEnd, RichTextFormatSpan.self)
                        .filter { $0 is BulletListFormatSpan || $0 is NumberedListFormatSpan }
                    for margin in margins where e.spanStart(margin) == spanStart && e.spanEnd(margin) == spanEnd {
                        e.removeSpan(margin)
                        e.setSpan(margin, spanStart, spanEnd, newFlags)
                    }
                }
            }
        }
    }

    /// Android's flag values ANDed with `SPAN_INCLUSIVE_INCLUSIVE` (0x12): EE 0x21 → 0,
    /// II 0x12 → 0x12, IE 0x11 → 0x10, EI 0x22 → 0x02.
    static func inclusiveBits(_ flag: SpanFlag) -> Int {
        switch flag {
        case .exclusiveExclusive: 0x00
        case .inclusiveInclusive: 0x12
        case .inclusiveExclusive: 0x10
        case .exclusiveInclusive: 0x02
        }
    }

    // MARK: - Classification (FSW:642-682)

    private func shouldSplitOnNewline(_ span: RichTextFormatSpan) -> Bool {
        switch span.formatType {
        case .bold, .italic, .strikethrough, .underline, .inlineCode, .link: true
        case .codeBlock, .bulletList, .orderedList, .blockquote: false
        }
    }

    private func shouldContinueFormatOnNewLine(_ format: RichTextFormat) -> Bool {
        switch format {
        case .bold, .italic, .strikethrough, .underline: true
        default: false
        }
    }

    private func createSpanCopy(_ original: RichTextFormatSpan) -> RichTextFormatSpan {
        switch original.formatType {
        case .link: LinkFormatSpan((original as? LinkFormatSpan)?.url ?? "")
        case .orderedList: NumberedListFormatSpan((original as? NumberedListFormatSpan)?.number ?? 1)
        default: EditableSpanManager.createSpan(original.formatType)
        }
    }

    // MARK: - Lines (FSW:702-716)

    static func findLineStart(_ e: ComposerEditable, _ position: Int) -> Int {
        if position <= 0 { return 0 }
        var i = position - 1
        while i > 0 && !e.isChar(i, "\n") { i -= 1 }
        return (i == 0 && !e.isChar(0, "\n")) ? 0 : i + 1
    }

    static func findLineEnd(_ e: ComposerEditable, _ position: Int) -> Int {
        let length = e.length
        if position >= length { return length }
        var i = position
        while i < length && !e.isChar(i, "\n") { i += 1 }
        return i
    }
}

extension RichTextFormat {
    /// Kotlin's `RichTextFormat` declaration order — what an `EnumSet` iterates in.
    static let enumOrder: [RichTextFormat] = [
        .bold, .italic, .strikethrough, .inlineCode, .codeBlock, .link,
        .bulletList, .orderedList, .blockquote, .underline,
    ]
}
