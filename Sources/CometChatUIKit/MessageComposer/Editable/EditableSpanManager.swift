import Foundation
import CometChatCore

/// The View toolkit's `RichTextSpanManager` (`chatuikit-kotlin/…/shared/spans/RichTextSpanManager.kt`,
/// "KRTSM") — applying, removing and toggling format spans on the composer's text. Named
/// apart from Core's `RichTextSpanManager`, which is the core formatter package's.
@MainActor
enum EditableSpanManager {

    /// `TEXT_STYLE_FORMATS` (KRTSM:30-37).
    static let textStyleFormats: Set<RichTextFormat> = [.bold, .italic, .underline, .strikethrough, .inlineCode, .link]

    /// `applyFormat` (KRTSM:51-61): a new exclusive-exclusive span over `[start, end)`.
    static func applyFormat(_ e: ComposerEditable, _ start: Int, _ end: Int, _ format: RichTextFormat) {
        guard isValidRange(e, start, end) else { return }
        e.setSpan(createSpan(format), start, end, .exclusiveExclusive)
    }

    /// `removeFormat` (KRTSM:73-100): removes the format's spans touching the range and
    /// re-applies the parts outside it.
    static func removeFormat(_ e: ComposerEditable, _ start: Int, _ end: Int, _ format: RichTextFormat) {
        guard isValidRange(e, start, end) else { return }
        for span in e.spans(start, end, RichTextFormatSpan.self) where span.formatType == format {
            let spanStart = e.spanStart(span)
            let spanEnd = e.spanEnd(span)
            e.removeSpan(span)
            if spanStart < start {
                e.setSpan(createSpan(format), spanStart, start, .exclusiveExclusive)
            }
            if spanEnd > end {
                e.setSpan(createSpan(format), end, spanEnd, .exclusiveExclusive)
            }
        }
    }

    /// `toggleFormat` (KRTSM:115-155): removes the spans covering the whole range when every
    /// position has the format, else applies it.
    static func toggleFormat(_ e: ComposerEditable, _ format: RichTextFormat, _ selStart: Int, _ selEnd: Int) {
        guard isValidRange(e, selStart, selEnd) else { return }
        let fullyCovered = (selStart..<selEnd).allSatisfy { formatsAt(e, $0).contains(format) }
        if fullyCovered {
            for span in e.spans(selStart, selEnd, RichTextFormatSpan.self) where span.formatType == format {
                let spanStart = e.spanStart(span)
                let spanEnd = e.spanEnd(span)
                if spanStart <= selStart && spanEnd >= selEnd {
                    e.removeSpan(span)
                    if spanStart < selStart {
                        e.setSpan(createSpan(format), spanStart, selStart, .exclusiveExclusive)
                    }
                    if spanEnd > selEnd {
                        e.setSpan(createSpan(format), selEnd, spanEnd, .exclusiveExclusive)
                    }
                }
            }
        } else {
            applyFormat(e, selStart, selEnd, format)
        }
    }

    /// `getFormatsAt` (KRTSM:167-187): formats whose span contains the position or ends at it.
    static func formatsAt(_ e: ComposerEditable, _ position: Int) -> Set<RichTextFormat> {
        guard position >= 0, position <= e.length else { return [] }
        var result = Set<RichTextFormat>()
        let queryStart = max(position - 1, 0)
        let queryEnd = min(position + 1, e.length)
        for span in e.spans(queryStart, queryEnd, RichTextFormatSpan.self) {
            let s = e.spanStart(span), end = e.spanEnd(span)
            if s <= position && position <= end && s < end { result.insert(span.formatType) }
        }
        return result
    }

    /// `getFormatsInRange` (KRTSM:201-215).
    static func formatsInRange(_ e: ComposerEditable, _ start: Int, _ end: Int) -> Set<RichTextFormat> {
        guard isValidRange(e, start, end) else { return [] }
        var result = Set<RichTextFormat>()
        for span in e.spans(start, end, RichTextFormatSpan.self) {
            if e.spanStart(span) < end && e.spanEnd(span) > start { result.insert(span.formatType) }
        }
        return result
    }

    /// `isTextStyleFormat` (KRTSM:225).
    static func isTextStyleFormat(_ format: RichTextFormat) -> Bool { textStyleFormats.contains(format) }

    /// `createSpan` (KRTSM:238-259) — an ordered list starts at 1, a link with no URL.
    static func createSpan(_ format: RichTextFormat) -> RichTextFormatSpan {
        switch format {
        case .bold: BoldFormatSpan()
        case .italic: ItalicFormatSpan()
        case .underline: UnderlineFormatSpan()
        case .strikethrough: StrikethroughFormatSpan()
        case .inlineCode: InlineCodeFormatSpan()
        case .codeBlock: CodeBlockFormatSpan()
        case .bulletList: BulletListFormatSpan()
        case .orderedList: NumberedListFormatSpan(1)
        case .blockquote: BlockquoteFormatSpan()
        case .link: LinkFormatSpan("")
        }
    }

    /// `applyLinkFormat` (KRTSM:274-288): the range's links go first.
    static func applyLinkFormat(_ e: ComposerEditable, _ start: Int, _ end: Int, _ url: String) {
        guard isValidRange(e, start, end) else { return }
        removeFormat(e, start, end, .link)
        e.setSpan(LinkFormatSpan(url), start, end, .exclusiveExclusive)
    }

    /// `getLinkUrl` (KRTSM:300-305): the first link touching the range.
    static func linkUrl(_ e: ComposerEditable, _ start: Int, _ end: Int) -> String? {
        guard start >= 0, end >= 0, start <= e.length, end <= e.length else { return nil }
        return e.spans(start, end, LinkFormatSpan.self).first?.url
    }

    static func isValidRange(_ e: ComposerEditable, _ start: Int, _ end: Int) -> Bool {
        start >= 0 && end >= 0 && start < end && start <= e.length && end <= e.length
    }
}
