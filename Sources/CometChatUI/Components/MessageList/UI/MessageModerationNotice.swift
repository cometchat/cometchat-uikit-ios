import SwiftUI
import CometChatCore

// State 21 — the warning in the bottom slot under a disapproved message.
//
// Behaviour is Compose's default bottom view (`CometChatMessageBubble.kt:525-543`,
// `InternalContentRenderer.kt:2072-2118`): the list's default when neither the integrator's
// `bottomView` nor the factory's bottom slot answers, drawn for a disapproved text or media message
// unless `hideModerationView` (Core's `ChatMessage.showsModerationNotice`).
//
// The look is v5's `ModerationDisapprovedView` (`UIView+Extensions.swift:76-150`) with
// `ModerationStyle`'s defaults (`ModerationStyle.swift:12-15`), embedded edge to edge in the
// bubble's bottom view (`CometChatMessageBubble.swift:252-256`, `:362-366`):
//
//   background   errorColor100 (the `moderationBackground` constant), the full bubble width,
//                square — the bubble's clip rounds its bottom corners (`MessageRow.bubble`)
//   glyph        SF `exclamationmark.triangle.fill`, 16 × 16, `error`, level with the text's top
//   text         Body regular, `error`, no line limit (v5 `numberOfLines = 0`)
//   insets       12 leading (p3) · 8 between (p2) · 12 trailing (p3) · 8 top and bottom (p2)
//
// Compose's own look — `error_100`, an 18 dp glyph 6 dp from Caption1 text, two lines at most, and
// a width that never widens the bubble — is not taken: v5 governs appearance, and there the
// warning's text widens the bubble up to its maximum width, as a label does in v5's stack.

enum ModerationNoticeMetrics {
    static let horizontal: CGFloat = 12     // p3
    static let vertical: CGFloat = 8        // p2
    static let gap: CGFloat = 8             // p2
    static let glyph: CGFloat = 16
}

/// The moderation warning — Compose's `DefaultBottomView`, drawn as v5's.
struct MessageModerationNotice: View {
    let message: ChatMessage

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    /// The mapper's copy, else the key's — the view holds no string (bubbles.md B9).
    var text: String { message.strings.moderationNotice ?? CometChatStrings.moderationBlockMessage }

    var body: some View {
        let c = theme.colors(for: colorScheme)
        HStack(alignment: .top, spacing: ModerationNoticeMetrics.gap) {
            Image(systemName: "exclamationmark.triangle.fill")
                .resizable()
                .scaledToFit()
                .frame(width: ModerationNoticeMetrics.glyph, height: ModerationNoticeMetrics.glyph)
                .foregroundStyle(c.error)
                .accessibilityLabel(CometChatStrings.moderationWarning)
            Text(text)
                .font(theme.typography.bodyRegular)
                .foregroundStyle(c.error)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, ModerationNoticeMetrics.horizontal)
        .padding(.vertical, ModerationNoticeMetrics.vertical)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Self.background(colorScheme))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("cometchat.message.moderation")
    }

    /// v5's `errorColor100`, which has no v6 token.
    static func background(_ scheme: ColorScheme) -> Color {
        CometChatColorScheme.color(CometChatPalette.color(.moderationBackground, scheme == .dark ? .dark : .light))
    }
}

// MARK: - Previews

#Preview("Moderation notice") {
    VStack(spacing: 12) {
        MessageModerationNotice(message: ChatMessage.sampleModerated[1])
        MessageModerationNotice(message: ChatMessage.sampleModerated[1]).environment(\.colorScheme, .dark)
    }
    .padding()
}
