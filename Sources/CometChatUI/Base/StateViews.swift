import SwiftUI

// Shared state presentations owned by the scaffold, not by any one screen.

// MARK: - Default states

public struct StateView: View {
    private let icon: String, title: String, subtitle: String
    private let style: ResolvedStateViewStyle
    private let retry: (() -> Void)?
    public init(icon: String, title: String, subtitle: String,
                style: ResolvedStateViewStyle, retry: (() -> Void)? = nil) {
        self.icon = icon; self.title = title; self.subtitle = subtitle
        self.style = style; self.retry = retry
    }
    public var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 40, weight: .light))
                .foregroundStyle(style.iconTint)
            Text(title).font(style.titleFont).foregroundStyle(style.titleColor)
            Text(subtitle).font(style.subtitleFont).foregroundStyle(style.subtitleColor)
                .multilineTextAlignment(.center).padding(.horizontal, 32)
            if let retry {
                // `.foregroundStyle` and a 44pt target, both load-bearing.
                //
                // Without the tint this Button took SwiftUI's DEFAULT accent —
                // system blue #0088FF — which is two separate bugs at once: it
                // bypassed the theme entirely (an integrator restyling the Kit
                // would find this one control stubbornly blue), and it measured
                // 3.52:1 on white, under the 4.5:1 text minimum. The accessibility
                // audit called it "Contrast nearly passed", which is exactly what
                // 3.52 against 4.5 looks like.
                //
                // It is the only interactive control in the error state, so if it
                // is hard to hit the state has no way out.
                Button(CometChatStrings.tryAgain, action: retry)
                    .font(style.subtitleFont)
                    .foregroundStyle(style.retryColor)
                    .padding(.top, 4)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("cometchat.state.retry")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}

public struct ShimmerList: View {
    private let style: ResolvedShimmerStyle
    public init(style: ResolvedShimmerStyle) { self.style = style }
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    public var body: some View {
        let c = theme.colors(for: colorScheme)
        VStack(spacing: 0) {
            ForEach(0..<8, id: \.self) { _ in
                HStack(spacing: 12) {
                    Circle().fill(style.surface).frame(width: style.avatarSize, height: style.avatarSize)
                    VStack(alignment: .leading, spacing: 7) {
                        RoundedRectangle(cornerRadius: 4).fill(style.surface).frame(width: 140, height: 12)
                        RoundedRectangle(cornerRadius: 4).fill(style.surface).frame(width: 210, height: 10)
                    }
                    Spacer()
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
            }
            Spacer()
        }
        .accessibilityLabel(CometChatStrings.loadingConversations)
    }
}


// MARK: - Previews

#Preview("State views") {
    let s = ResolvedConversationsStyle(CometChatConversationsStyle(), theme: CometChatTheme(),
                                       colorScheme: .light, renderPath: .glass)
    return VStack(spacing: 0) {
        StateView(icon: "bubble.left.and.bubble.right", title: "No conversations yet",
                  subtitle: "Start a chat to see it here", style: s.emptyState)
            .frame(height: 200)
        Divider()
        StateView(icon: "exclamationmark.triangle", title: "Couldn't load",
                  subtitle: "Check your connection", style: s.errorState, retry: {})
            .frame(height: 200)
        Divider()
        ShimmerList(style: s.scaffold.shimmer).frame(height: 240)
    }
}
