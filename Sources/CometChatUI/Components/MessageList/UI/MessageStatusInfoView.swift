import SwiftUI
import CometChatCore

// The default `statusInfo` slot — states 11–14 and the status-line half of 40 (bubbles.md §3).
// What it holds is Core's `MessageStatusLine` (Compose's `DefaultStatusInfoView`,
// `InternalContentRenderer.kt:1826-1953`); how it looks is v5's `MessageUtils.buildStatusInfo`
// (`MessageUtils.swift:139-244`):
//
//   container   spacer-led row, spacing p1, margins p1 / 20 / p1 / p2        :139-150
//   └─ pill     min height 16; a sticker's filled black 60 %, corner r2       :152-157, :80-88
//      ├─ pin.fill, bookmark.fill   square, max(12, date font × 0.9), p1 apart :196-209
//      ├─ time     Caption2; "edited" + two spaces before it                    :167-191
//      └─ receipt  16 × 16, p1 after the time and p1 from the end                :214-234
//
// Android's 16 dp indicator glyphs, timestamp tint and separator dot are not taken (plan D10).

/// A message's status line: pin and save indicators, the time, the receipt.
struct MessageStatusInfoView: View {
    let line: MessageStatusLine
    let style: ResolvedMessageBubbleStyle

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// v5's `CometChatSpacing` (v6 has no spacing tokens — bubbles.md §3).
    enum Metrics {
        static let spacing: CGFloat = 4               // p1
        static let pillInset: CGFloat = 4             // p1, each end of the pill
        static let minGlyph: CGFloat = 12
        static let glyphScale: CGFloat = 0.9
    }

    /// v5's `max(12, dateStyle.textFont.pointSize * 0.9)` (`MessageUtils.swift:200`). The date
    /// font is Caption2 (10 pt, `MessageBubbleStyle.swift:136`, `:149`), scaled as the type scale
    /// scales it — `UIFontMetrics.default`, uncapped (appearance spec §2).
    static func glyphSide(dynamicTypeSize: DynamicTypeSize) -> CGFloat {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        let pointSize = UIFontMetrics.default.scaledValue(for: CometChatTypeScale.Token.caption2Regular.size,
                                                          compatibleWith: traits)
        return max(Metrics.minGlyph, pointSize * Metrics.glyphScale)
    }

    var body: some View {
        HStack(alignment: .center, spacing: Metrics.spacing) {
            Spacer(minLength: 0)
            pill
        }
        .padding(MessageRowMetrics.statusInsets)
    }

    private var pill: some View {
        let side = Self.glyphSide(dynamicTypeSize: dynamicTypeSize)
        return HStack(alignment: .center, spacing: Metrics.spacing) {
            ForEach(line.indicators, id: \.self) { indicator in
                Image(systemName: indicator == .pinned ? "pin.fill" : "bookmark.fill")
                    .resizable()
                    .renderingMode(.template)
                    .scaledToFit()
                    .frame(width: side, height: side)
                    .foregroundStyle(style.timeTextColor)
                    .accessibilityLabel(indicator == .pinned ? CometChatStrings.pinnedIndicator
                                                             : CometChatStrings.savedIndicator)
            }
            if let time = line.timeLabel {
                Text(time)
                    .font(style.timeFont)
                    .foregroundStyle(style.timeTextColor)
                    .lineLimit(1)
            }
            if let receipt = line.receipt {
                CometChatReceipts(state: receipt, colors: theme.colors(for: colorScheme))
            }
        }
        .padding(.horizontal, Metrics.pillInset)
        .frame(minHeight: MessageRowMetrics.statusMinHeight)
        // A sticker's pill (bubbles.md §4.10): v5 fills the pill view itself, the time and receipt
        // inset p1 inside it (`MessageUtils.swift:152-157`, `:80-88`).
        .background {
            if let fill = style.timePillBackground {
                RoundedRectangle(cornerRadius: style.timePillCornerRadius).fill(fill)
            }
        }
    }
}

// MARK: - Previews

#Preview("Status line — states 11–14, 40") {
    let theme = CometChatTheme()
    let outgoing = ResolvedMessageBubbleStyle(.init(), alignment: .outgoing, theme: theme, colorScheme: .light)
    let incoming = ResolvedMessageBubbleStyle(.init(), alignment: .incoming, theme: theme, colorScheme: .light)
    VStack(alignment: .trailing, spacing: 8) {
        ForEach(ReceiptState.allCases, id: \.self) { r in
            MessageStatusInfoView(line: MessageStatusLine(indicators: [], time: "10:30", edited: nil, receipt: r),
                                  style: outgoing)
                .background(outgoing.backgroundColor)
        }
        MessageStatusInfoView(line: MessageStatusLine(indicators: [.pinned, .saved], time: "10:30",
                                                      edited: "Edited", receipt: nil), style: incoming)
            .background(incoming.backgroundColor)
    }
    .frame(width: 240)
    .padding()
}
