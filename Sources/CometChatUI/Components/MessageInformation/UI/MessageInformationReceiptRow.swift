import SwiftUI
import CometChatCore

/// One group member's receipt — Compose's `ReceiptListItem` (`ReceiptListItem.kt:47-101` at
/// fd4ae7b16) in v5's row (`CometChatMessageInformation.swift:319-374` on master-v5): a 40 pt
/// avatar, the name, then "Read" **iff** the member read it and "Delivered" **iff** it was
/// delivered — each beside its own date in the trailing column — and the name alone with neither
/// (MI21). A receipt with no sender is a blank row (MI15). No separators.
///
/// Public so a story can render it alone.
public struct MessageInformationReceiptRow: View {
    let receipt: ChatReceipt
    let style: CometChatMessageInformationStyle

    public init(receipt: ChatReceipt, style: CometChatMessageInformationStyle = .init()) {
        self.receipt = receipt
        self.style = style
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    public var body: some View {
        let s = ResolvedMessageInformationStyle(style, theme: theme, colorScheme: colorScheme,
                                                renderPath: renderPath, reduceTransparency: reduceTransparency)
        HStack(alignment: .top, spacing: MessageInformationMetrics.avatarGap) {
            CometChatAvatar(title: name, url: receipt.sender?.avatarURL, size: s.avatarSize,
                            backgroundColor: receipt.sender == nil ? .clear : s.avatarBackground,
                            textColor: s.avatarTextColor, font: s.avatarFont)
                .opacity(receipt.sender == nil ? 0 : 1)
            VStack(alignment: .leading, spacing: MessageInformationMetrics.titleGap) {
                Text(name)
                    .font(s.itemNameTextStyle)
                    .foregroundStyle(s.itemNameTextColor)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !lines.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(lines, id: \.label) { line in
                            lineView(line, s)
                        }
                    }
                }
            }
        }
        .padding(.vertical, MessageInformationMetrics.rowVertical)
        .padding(.horizontal, MessageInformationMetrics.rowHorizontal)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(accessibilityValue)
        .accessibilityIdentifier("cometchat.messageInformation.row.\(receipt.senderUID)")
    }

    /// The name — empty for a sender-less receipt (MI15).
    var name: String { receipt.sender?.name ?? "" }

    /// One line under the name: its label and its date.
    struct Line: Equatable {
        enum Kind { case read, delivered }
        let kind: Kind
        let label: String
        let date: String
    }

    /// Read first, then Delivered, each only with its own stamp (KAD `:154-196`; MI-V1 not
    /// reproduced — each date is its own line's).
    var lines: [Line] {
        var lines: [Line] = []
        if let date = MessageReceiptMapper.readLine(receipt) {
            lines.append(Line(kind: .read, label: CometChatStrings.read, date: date))
        }
        if let date = MessageReceiptMapper.deliveredLine(receipt) {
            lines.append(Line(kind: .delivered, label: CometChatStrings.delivered, date: date))
        }
        return lines
    }

    /// "Read <date>, Delivered <date>" — VoiceOver's value for the row (tests.md 24).
    var accessibilityValue: String {
        lines.map { "\($0.label) \($0.date)" }.joined(separator: ", ")
    }

    @ViewBuilder
    private func lineView(_ line: Line, _ s: ResolvedMessageInformationStyle) -> some View {
        let isRead = line.kind == .read
        let label = Text(line.label)
            .font(isRead ? s.itemReadTextStyle : s.itemDeliveredTextStyle)
            .foregroundStyle(isRead ? s.itemReadTextColor : s.itemDeliveredTextColor)
        let date = Text(line.date)
            .font(isRead ? s.itemReadDateTextStyle : s.itemDeliveredDateTextStyle)
            .foregroundStyle(isRead ? s.itemReadDateTextColor : s.itemDeliveredDateTextColor)
        // v5's tail column holds the dates on the label's line; at accessibility sizes the date
        // reflows under its label rather than truncating.
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 0) { label; date }
        } else {
            HStack(spacing: 8) {
                label
                Spacer(minLength: 8)
                date
            }
        }
    }
}
