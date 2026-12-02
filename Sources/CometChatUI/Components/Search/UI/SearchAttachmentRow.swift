import SwiftUI
import CometChatCore

/// An audio or document hit — v5 §3.5, plan §3 state 22.
///
/// A **40 × 40 leading icon**, then a 14 pt semibold title over a 12 pt subtitle, then a 12 pt
/// trailing date. Audio's icon is a filled primary circle with a white play glyph; a document
/// takes the file-type glyph the Kit already draws for attachments.
///
/// The subtitle may carry a `· N Files` suffix, which appears only when the hit has **both** a
/// caption and more than one attachment — the mapper's rule, already applied by the time it
/// reaches here.
struct SearchAttachmentRow: View {
    let message: ChatMessage
    let text: SearchRowText
    let keyword: String
    let style: ResolvedSearchRowStyle
    var isAudio = false

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            icon
            VStack(alignment: .leading, spacing: 2) {
                Text(SearchHighlight.applied(text.title, keyword: keyword,
                                             base: style.typography.bodyBold,
                                             baseColor: style.messageTitleTextColor,
                                             color: style.highlightTextColor,
                                             font: style.typography.bodyBold))
                    .lineLimit(1)
                Text(SearchHighlight.applied(style.subtitle(text,
                                                            font: style.typography.caption1Regular,
                                                            color: style.messageSubtitleTextColor),
                                             keyword: keyword,
                                             color: style.highlightTextColor,
                                             font: style.typography.caption1Bold))
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(text.date)
                .font(style.typography.caption1Regular)
                .foregroundStyle(style.messageDateTextColor)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    @ViewBuilder private var icon: some View {
        if isAudio {
            Circle()
                .fill(style.attachmentIconBackgroundColor)
                .frame(width: 40, height: 40)
                .overlay {
                    Image(systemName: "play.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(style.colors.textWhite)
                }
                .accessibilityHidden(true)
        } else {
            // The Kit's own file-type glyph, which already knows v5's `file-type-<kind>` assets
            // — a document row must not invent a second icon table, which is the shape of
            // register S24's defect on the chips.
            FileTypeGlyph(type: FileType(mimeType: message.attachments.first?.mimeType,
                                         name: message.attachments.first?.fileName))
                .frame(width: 40, height: 40)
                .accessibilityHidden(true)
        }
    }
}
