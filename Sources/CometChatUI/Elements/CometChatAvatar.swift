import SwiftUI

// MARK: - Avatar

public struct CometChatAvatar: View {
    private let title: String
    private let url: URL?
    private let size: CGFloat
    private let backgroundColor: Color
    private let textColor: Color
    private let font: Font

    /// The conversations row's entry point, kept as-is.
    public init(title: String, url: URL?, style: ResolvedListItemStyle) {
        self.init(title: title, url: url, size: style.avatarSize,
                  backgroundColor: style.avatarBackground,
                  textColor: style.avatarTextColor, font: style.avatarFont)
    }

    /// Token-based entry point, so a row that is not a conversation (Users,
    /// Groups, Group Members) can draw the same avatar without borrowing the
    /// conversations style type. Added with `CometChatUsers`; the older
    /// initialiser delegates here.
    public init(title: String, url: URL?, size: CGFloat,
                backgroundColor: Color, textColor: Color, font: Font) {
        self.title = title; self.url = url; self.size = size
        self.backgroundColor = backgroundColor; self.textColor = textColor; self.font = font
    }

    public var body: some View {
        CometChatAsyncImage(url: url) {
            Circle()
                .fill(backgroundColor)
                // The circle is a fixed size while the font follows Dynamic
                // Type, so at accessibility sizes the initials shrink to fit
                // rather than truncating to "…". At ordinary sizes they fit and
                // nothing changes.
                .overlay(Text(initials).font(font)
                    .lineLimit(1).minimumScaleFactor(0.3)
                    .foregroundStyle(textColor))
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)              // the row carries the label
    }
    /// FIX (2026-08-11): skip non-letter graphemes. Taking the raw first
    /// character of each word turned "🎉 emoji only 🚀🔥" into "🎉E". Affects
    /// every component with an avatar, so it is fixed once here.
    private var initials: String {
        let letters = title.split(separator: " ").compactMap { word in
            word.first(where: \.isLetter)
        }
        let result = letters.prefix(2).map(String.init).joined().uppercased()
        return result.isEmpty ? "#" : result   // a title with no letters at all
    }
}

// MARK: - Previews

#Preview("Avatar — initials, unicode, fallback") {
    let s = ResolvedConversationsStyle(CometChatConversationsStyle(), theme: CometChatTheme(),
                                       colorScheme: .light, renderPath: .glass).item
    return HStack(spacing: 16) {
        CometChatAvatar(title: "Alice Nguyen", url: nil, style: s)
        CometChatAvatar(title: "🎉 emoji only 🚀", url: nil, style: s)   // must read "EO", not "🎉E"
        CometChatAvatar(title: "日本語のグループ", url: nil, style: s)
        CometChatAvatar(title: "أحمد محمود", url: nil, style: s)
        CometChatAvatar(title: "🚀🔥", url: nil, style: s)               // no letters → "#"
    }.padding()
}
