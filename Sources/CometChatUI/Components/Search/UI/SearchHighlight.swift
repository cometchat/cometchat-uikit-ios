import SwiftUI
import CometChatCore

// Keyword highlighting — CometChatUI.md §1.6, plan §7 D9.
//
// ONE implementation, where v5 had two. v5's `highlightKeyword` painted titles and its
// `applySearchHighlight` painted subtitles, with different behaviour — and the subtitle one was
// gated on a static the Kit never wrote, so **it never ran in a shipped app** (register S23).
// D9 collapses them: case-insensitive, every occurrence, bold plus the highlight colour, titles
// AND subtitles, no pill.

enum SearchHighlight {

    /// `text` with every case-insensitive occurrence of `keyword` made bold and recoloured.
    ///
    /// It overwrites **font and foreground only**, so a mention's colour and a markdown run's
    /// attributes survive wherever they do not overlap a match. The highlight is presentation;
    /// the text is not, and it arrives already formatted by the mapper and the markdown
    /// presentation.
    static func applied(_ text: AttributedString, keyword: String,
                        color: Color, font: Font) -> AttributedString {
        let keyword = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty, !text.characters.isEmpty else { return text }

        var result = text
        // `AttributedString.range(of:)` searches from a start index, so walking it forward finds
        // EVERY occurrence rather than only the first — which is the half of v5's title
        // implementation that was right, kept.
        var searchStart = result.startIndex
        while searchStart < result.endIndex,
              let found = result[searchStart...].range(of: keyword,
                                                       options: [.caseInsensitive]) {
            result[found].font = font
            result[found].foregroundColor = color
            // Advance past the match. A zero-width match cannot happen — `keyword` is non-empty
            // — but stepping by at least one index keeps the loop total regardless.
            searchStart = found.upperBound > found.lowerBound
                ? found.upperBound
                : result.index(afterCharacter: found.lowerBound)
        }
        return result
    }

    /// The same, over a plain string.
    static func applied(_ text: String, keyword: String, base: Font, baseColor: Color,
                        color: Color, font: Font) -> AttributedString {
        var attributed = AttributedString(text)
        attributed.font = base
        attributed.foregroundColor = baseColor
        return applied(attributed, keyword: keyword, color: color, font: font)
    }
}
