import SwiftUI
import CometChatCore

/// A text, card or link hit — v5 §3.3, plan §3 states 19–20.
///
/// **No avatar.** The row's text starts at x = 16, where a conversation row's avatar would be,
/// which is what tells the two sections apart at a glance. The title is the chat's name in
/// **secondary** colour, and the date is pinned to the title's line rather than the row's middle.
///
/// A link hit renders here too: its target is plain, untappable text (plan §7 D8), because the
/// row already navigates to the message and a tappable link would give one row two destinations.
/// It still runs the formatter chain, so a hit carrying both a URL and markdown renders both
/// (plan §7a D15).
struct SearchMessageRow: View {
    let message: ChatMessage
    let text: SearchRowText
    let keyword: String
    let style: ResolvedSearchRowStyle
    var isLink = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(SearchHighlight.applied(text.title, keyword: keyword,
                                             base: style.typography.heading4Medium,
                                             baseColor: style.messageTitleTextColor,
                                             color: style.highlightTextColor,
                                             font: style.typography.heading4Bold))
                    .lineLimit(1)
                Spacer(minLength: 8)
                // Pinned to the TITLE's line. v5 does it with a `.defaultLow` bottom constraint
                // so the date sits level with the name rather than at the row's midpoint.
                Text(text.date)
                    .font(style.typography.caption1Regular)
                    .foregroundStyle(style.messageDateTextColor)
            }
            subtitle
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var subtitle: some View {
        Text(SearchHighlight.applied(style.subtitle(text, font: style.typography.bodyRegular,
                                                    color: subtitleColor),
                                     keyword: keyword,
                                     color: style.highlightTextColor,
                                     font: style.typography.bodyBold))
            .lineLimit(1)
    }

    /// A link row's body takes the link colour; everything else takes the subtitle's. It is a
    /// colour and nothing more — no underline, no tap target.
    private var subtitleColor: Color {
        isLink ? style.messageLinkTextColor : style.messageSubtitleTextColor
    }
}
