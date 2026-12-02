import SwiftUI
import CometChatCore

/// A photo or video hit — v5 §3.4, plan §3 state 21.
///
/// The thumbnail is **96 × 64 on the right**, radius 8, which is the one row that puts its image
/// trailing rather than leading. A single video takes a play glyph; more than one attachment
/// takes a `+N` badge over a 45 % black scrim, counting the ones the thumbnail does not show.
///
/// These rows only appear when a media chip is selected, which is why the title reads as the chat
/// rather than the sender in a global search — that is the mapper's call and arrives on
/// ``SearchRowText``.
struct SearchMediaRow: View {
    let message: ChatMessage
    let text: SearchRowText
    let keyword: String
    let style: ResolvedSearchRowStyle
    var isVideo = false

    /// How many attachments the one thumbnail does not stand for.
    private var extraCount: Int { max(0, message.attachments.count - 1) }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(SearchHighlight.applied(text.title, keyword: keyword,
                                             base: style.typography.heading4Medium,
                                             baseColor: style.messageTitleTextColor,
                                             color: style.highlightTextColor,
                                             font: style.typography.heading4Bold))
                    .lineLimit(1)
                Text(SearchHighlight.applied(style.subtitle(text,
                                                            font: style.typography.bodyRegular,
                                                            color: style.messageSubtitleTextColor),
                                             keyword: keyword,
                                             color: style.highlightTextColor,
                                             font: style.typography.bodyBold))
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            thumbnail
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var thumbnail: some View {
        SearchMediaThumbnail(url: message.attachments.first?.url, isVideo: isVideo) {
            Rectangle().fill(style.colors.background3)
        }
        .frame(width: 96, height: 64)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay { overlayGlyph }
        .accessibilityHidden(true)
    }

    /// A play glyph for a single video, a `+N` scrim when there is more than one attachment.
    /// They are alternatives: v5 draws the count over the scrim and the glyph only when the
    /// thumbnail stands for exactly one video.
    @ViewBuilder private var overlayGlyph: some View {
        if extraCount > 0 {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(style.mediaExtraCountScrimColor)
                Text(verbatim: "+\(extraCount)")
                    .font(style.typography.heading4Medium)
                    .foregroundStyle(style.colors.textWhite)
            }
        } else if isVideo {
            Image(systemName: "play.fill")
                .font(.system(size: 20))
                .foregroundStyle(style.colors.textWhite)
                .shadow(color: .black.opacity(0.35), radius: 4)
        }
    }
}


/// The row's thumbnail: an image through the image source, a video's poster through the poster
/// source — v5 extracted a frame with `AVAssetImageGenerator`, Android lets Glide decode the
/// video. The first version asked the image source for the video file and drew the placeholder
/// for ever.
private struct SearchMediaThumbnail<Fallback: View>: View {
    let url: URL?
    let isVideo: Bool
    @ViewBuilder let fallback: () -> Fallback

    @Environment(\.cometChatImageSource) private var images
    @Environment(\.cometChatVideoPosterSource) private var posters
    @State private var loaded: Image?

    var body: some View {
        Group {
            if let loaded {
                loaded.resizable().scaledToFill()
            } else {
                fallback()
            }
        }
        .task(id: url) {
            loaded = nil
            guard let url else { return }
            loaded = isVideo ? await posters.poster(for: url) : await images.image(for: url)
        }
    }
}
