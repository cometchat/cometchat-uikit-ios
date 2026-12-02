import SwiftUI
import CometChatCore

// MARK: - Receipt

/// v5's receipt (bubbles.md §3 "Receipt"; `CometChatReceipt.swift:37-69`): the Kit's receipt art —
/// `cc-messages-wait` / `-sent` / `-delivered` / `-read` / `-error` (`ReceiptState.art`) — in a
/// 16 × 16 box, tinted as v5's `ReceiptStyle` (`ReceiptStyle.swift:12-22`): `iconTintSecondary`
/// for wait, sent and delivered, `messageRead` for read; the error mark keeps its own red.
///
/// One drawing for every receipt in the Kit. The conversation row once drew SF Symbols at a
/// 16-pt font size — a different tick, and a box whose width varied per symbol — beside the
/// message list's art (bug bash 1, #14).
public struct CometChatReceipts: View {
    private let state: ReceiptState
    private let tints: ReceiptArtTints
    /// The message list announces its receipt; a conversation row carries it in its own label.
    private let announces: Bool

    /// A list item's receipt — Conversations. The list item's receipt colours tint the art; the
    /// error mark keeps its own colours unless the style sets a failed tint.
    public init(state: ReceiptState, style: ResolvedListItemStyle) {
        self.state = state; self.tints = ReceiptArtTints(style); self.announces = false
    }

    /// The receipt over theme tokens — the message list and Search. Announced with Compose's
    /// content descriptions (`CometChatReceipts.kt:51-56`).
    public init(state: ReceiptState, colors: CometChatColorScheme) {
        self.state = state; self.tints = ReceiptArtTints(colors); self.announces = true
    }

    public var body: some View {
        let image = Image(Self.art(state))
            .renderingMode(tints.drawsOriginal(state) ? .original : .template)
            .resizable()
            .scaledToFit()
            .frame(width: Self.artSide, height: Self.artSide)
            .foregroundStyle(tints.tint(state))
        if announces {
            image.accessibilityLabel(CometChatStrings.receiptAccessibilityLabel(state))
        } else {
            image.accessibilityHidden(true)
        }
    }

    /// v5 pins the receipt to 16 × 16 (`CometChatReceipt.swift:37`); Android draws it 16 dp
    /// (`CometChatReceipt.kt:48-49`).
    static let artSide: CGFloat = 16

    /// The art for `state` — v5's `set(receipt:)` (`CometChatReceipt.swift:47-69`), from Core.
    static func art(_ state: ReceiptState) -> CometChatAsset { state.art }
}

/// v5's `ReceiptStyle` tints, as colours (`ReceiptStyle.swift:18-22`). `failed` is `nil` by
/// default: v5 draws the error image `.alwaysOriginal`, so its tint changes nothing. Set — by a
/// list item's `ReceiptStyle.failedTint` — it tints the mark as a template, as before.
struct ReceiptArtTints: Equatable {
    let wait, sent, delivered, read: Color
    let failed: Color?

    init(sending: Color, sent: Color, delivered: Color, read: Color, failed: Color?) {
        self.wait = sending; self.sent = sent; self.delivered = delivered; self.read = read
        self.failed = failed
    }

    init(_ c: CometChatColorScheme) {
        self.init(sending: c.iconTintSecondary, sent: c.iconTintSecondary,
                  delivered: c.iconTintSecondary, read: c.messageRead, failed: nil)
    }

    /// A list item's receipt colours (`ReceiptStyle` on the row's style). The row's style has no
    /// wait tint, so an in-progress message takes the sent one, as before.
    init(_ style: ResolvedListItemStyle) {
        self.init(sending: style.receiptSent, sent: style.receiptSent,
                  delivered: style.receiptDelivered, read: style.receiptRead,
                  failed: style.receiptFailed)
    }

    func tint(_ state: ReceiptState) -> Color {
        switch state {
        case .sending: wait
        case .sent: sent
        case .delivered: delivered
        case .read: read
        case .failed: failed ?? read    // unused when the mark draws its own colours
        }
    }

    /// Whether the art draws in its own colours — the error mark, unless a tint was set.
    func drawsOriginal(_ state: ReceiptState) -> Bool {
        state == .failed && failed == nil
    }
}

// MARK: - Previews

#Preview("Receipt — conversation row") {
    let s = ResolvedConversationsStyle(CometChatConversationsStyle(), theme: CometChatTheme(),
                                       colorScheme: .light, renderPath: .glass).item
    return HStack(spacing: 16) {
        ForEach(ReceiptState.allCases, id: \.self) { r in
            VStack(spacing: 4) {
                CometChatReceipts(state: r, style: s)
                Text(r.rawValue).font(.caption2).foregroundStyle(.secondary)
            }
        }
    }.padding()
}

#Preview("Receipt — message list") {
    let c = CometChatTheme().colors(for: .light)
    return HStack(spacing: 16) {
        ForEach(ReceiptState.allCases, id: \.self) { r in
            VStack(spacing: 4) {
                CometChatReceipts(state: r, colors: c)
                Text(r.rawValue).font(.caption2).foregroundStyle(.secondary)
            }
        }
    }.padding()
}
