import SwiftUI

// MARK: - Unread badge

public struct CometChatBadgeCount: View {
    private let count: Int
    private let font: Font
    private let textColor: Color
    private let background: Color

    public init(count: Int, style: ResolvedListItemStyle) {
        self.init(count: count, font: style.badgeFont, textColor: style.badgeTextColor,
                  background: style.badgeBackground)
    }

    /// Token-based entry point, so a row that is not a conversation can draw the same badge
    /// without borrowing the conversations style type — the same addition `CometChatAvatar`
    /// needed for `CometChatUsers`, and for the same reason: a shared element must take tokens,
    /// not a component's resolved style. Added with `CometChatSearch`.
    public init(count: Int, font: Font, textColor: Color, background: Color) {
        self.count = count; self.font = font
        self.textColor = textColor; self.background = background
    }

    public var body: some View {
        if count > 0 {
            // The Kotlin View toolkit's threshold: `count < 999` prints the number, 999 and
            // above print the localised cap (`setCount`, CometChatBadgeCount.kt:242–255), so
            // 999 itself already reads "999+". Compose caps at 1000 instead and v6 capped at
            // 99 — the XML toolkit wins on both iOS toolkits (plan rule 0; android-bugs C23).
            // Its space padding around single digits is not copied: that sizes a TextView
            // into a circle, which the padding below already does.
            Text(count < 999 ? "\(count)" : CometChatStrings.unreadMessageCountMax)
                .font(font)
                .foregroundStyle(textColor)
                .padding(.horizontal, 7).padding(.vertical, 3)
                .background(Capsule().fill(background))
                .accessibilityHidden(true)
        }
    }
}

// MARK: - Previews

#Preview("Unread badge — 0 · n · capped") {
    let s = ResolvedConversationsStyle(CometChatConversationsStyle(), theme: CometChatTheme(),
                                       colorScheme: .light, renderPath: .glass).item
    return HStack(spacing: 12) {
        CometChatBadgeCount(count: 0, style: s)     // renders nothing
        CometChatBadgeCount(count: 1, style: s)
        CometChatBadgeCount(count: 42, style: s)
        CometChatBadgeCount(count: 1200, style: s)  // "999+"
    }.padding()
}
