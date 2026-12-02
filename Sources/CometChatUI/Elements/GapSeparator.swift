import SwiftUI

// MARK: - Backfill gap (state 16 — an entry between rows, not a list state)

/// A horizontal rule that can carry a dash pattern reliably.
struct HLine: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return p
    }
}

public struct GapSeparator: View {
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .caption) private var height: CGFloat = 36
    public init() {}

    // FIX (2026-08-11): the label wrapped to two lines and the rules were pushed
    // to the edges, so it read as broken rather than deliberate. The label is now
    // single-line and intrinsically sized; the rules take the remaining width.
    public var body: some View {
        let c = theme.colors(for: colorScheme)
        HStack(spacing: 8) {
            rule(c)
            Text(CometChatStrings.gapLabel)
                .font(theme.typography.caption2Regular)
                .foregroundStyle(c.textTertiary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
            rule(c)
        }
        .padding(.horizontal, 16)
        .frame(height: height)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(CometChatStrings.gapAccessibility)
    }

    private func rule(_ c: CometChatColorScheme) -> some View {
        HLine()
            .stroke(c.strokeDefault, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            .frame(height: 1)
            .frame(maxWidth: .infinity)
    }
}

// MARK: - Previews

#Preview("Glass chrome — both paths") {
    ForEach(RenderPath.allCases, id: \.self) { path in
        Text("Navigation surface")
            .padding()
            .frame(maxWidth: .infinity)
            .cometChatGlassChrome()
            .cometChatRenderPath(path)
    }
}

#Preview("Leaf views") {
    let style = ResolvedConversationsStyle(CometChatConversationsStyle(), theme: CometChatTheme(),
                                              colorScheme: .light, renderPath: .glass).item
    return VStack(alignment: .leading, spacing: 20) {
        HStack(spacing: 12) {
            CometChatAvatar(title: "Alice Nguyen", url: nil, style: style)
            CometChatAvatar(title: "🎉 emoji only", url: nil, style: style)
            CometChatAvatar(title: "日本語", url: nil, style: style)
        }
        HStack(spacing: 12) {
            ForEach(ReceiptState.allCases, id: \.self) {
                CometChatReceipts(state: $0, style: style)
            }
        }
        HStack(spacing: 12) {
            CometChatBadgeCount(count: 1, style: style)
            CometChatBadgeCount(count: 42, style: style)
            CometChatBadgeCount(count: 128, style: style)
        }
        ForEach(ConnectionNotice.allCases, id: \.self) { CometChatConnectionNoticeBar(notice: $0) }
        GapSeparator()
    }
    .padding()
}

// MARK: - Previews

#Preview("Gap separator — light / dark / narrow") {
    VStack(spacing: 24) {
        GapSeparator()
        GapSeparator().environment(\.colorScheme, .dark).background(.black)
        GapSeparator().frame(width: 240)     // the wrap case that was broken
    }
}
