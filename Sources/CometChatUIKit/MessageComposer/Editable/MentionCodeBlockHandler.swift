import Foundation

/// The View toolkit's `MentionCodeBlockHandler` (`chatuikit-kotlin/…/shared/spans/MentionCodeBlockHandler.kt`,
/// "MCBH"): a mention inside code becomes a consumed mention — plain text that remembers
/// it was one — and comes back when the code format is removed. Consumed mentions travel
/// in the message's metadata under `consumed_mentions`.
@MainActor
enum MentionCodeBlockHandler {

    /// `CONSUMED_MENTIONS_KEY` (MCBH:85).
    static let consumedMentionsKey = "consumed_mentions"

    /// `consumeMentionsInRange` (MCBH:32-52).
    static func consumeMentionsInRange(_ e: ComposerEditable, _ start: Int, _ end: Int) {
        guard start >= 0, end >= 0, start < end, start <= e.length, end <= e.length else { return }
        for span in e.spans(start, end, NonEditableSpan.self) {
            let s = e.spanStart(span), t = e.spanEnd(span)
            if s >= end || t <= start { continue }
            let consumed = ConsumedMentionEditSpan(id: span.id, text: span.text, suggestionItem: span.suggestionItem,
                                               textAppearance: span.textAppearance)
            e.removeSpan(span)
            e.setSpan(consumed, s, t, .exclusiveExclusive)
        }
    }

    /// `restoreMentionsInRange` (MCBH:64-83) — a restored mention has no suggestion item.
    static func restoreMentionsInRange(_ e: ComposerEditable, _ start: Int, _ end: Int) {
        guard start >= 0, end >= 0, start < end, start <= e.length, end <= e.length else { return }
        for consumed in e.spans(start, end, ConsumedMentionEditSpan.self) {
            guard consumed.canRestore() else { continue }
            let s = e.spanStart(consumed), t = e.spanEnd(consumed)
            if s >= end || t <= start { continue }
            e.removeSpan(consumed)
            e.setSpan(NonEditableSpan(consumed.id, consumed.text ?? "", textAppearance: consumed.textAppearance),
                      s, t, .exclusiveExclusive)
        }
    }

    /// `extractConsumedMentionMetadata` (MCBH:97-115): `[{id, text, start, end}]`, the id as
    /// the tracking character's code; `nil` when there are none.
    static func extractConsumedMentionMetadata(_ e: ComposerEditable) -> [[String: Any]]? {
        let spans = e.allSpans(ConsumedMentionEditSpan.self)
        if spans.isEmpty { return nil }
        var array: [[String: Any]] = []
        for span in spans {
            let s = e.spanStart(span), t = e.spanEnd(span)
            if s < 0 || t < 0 { continue }
            array.append([
                "id": Int(span.id.utf16.first ?? 0),
                "text": span.text ?? "",
                "start": s,
                "end": t,
            ])
        }
        return array.isEmpty ? nil : array
    }

    /// `restoreConsumedMentionsFromMetadata` (MCBH:124-148).
    static func restoreConsumedMentionsFromMetadata(_ e: ComposerEditable, _ metadata: [String: Any]?) {
        guard let metadata, let array = metadata[consumedMentionsKey] as? [Any] else { return }
        for item in array {
            guard let obj = item as? [String: Any] else { continue }
            let idCode = (obj["id"] as? NSNumber)?.intValue ?? 0
            let text = obj["text"] as? String ?? ""
            let start = (obj["start"] as? NSNumber)?.intValue ?? -1
            let end = (obj["end"] as? NSNumber)?.intValue ?? -1
            if idCode == 0 || start < 0 || end < 0 || start >= end { continue }
            if start > e.length || end > e.length { continue }
            guard let scalar = Unicode.Scalar(UInt16(truncatingIfNeeded: idCode)) else { continue }
            e.setSpan(ConsumedMentionEditSpan(id: Character(scalar), text: text, suggestionItem: nil, textAppearance: nil),
                      start, end, .exclusiveExclusive)
        }
    }
}
