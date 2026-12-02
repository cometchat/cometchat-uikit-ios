import SwiftUI
import CometChatCore

/// The strip's bell — **internal** (batch plan §6.1 A7: the Kit ships no public bell; Kotlin has
/// none). v5's look (`CometChatThreadedMessageHeader.swift:60-69`, `:396-408`): `bell` tinted
/// `iconTintPrimary` while the thread is not followed, `bell.slash` tinted `iconTintHighlight` while
/// it is, in a 24 pt box with a 44 pt hit area. VoiceOver hears the **action** — Android's keys
/// (TH-Q2). No in-flight state: a refused tap simply does nothing (android-bugs.md TH-A17).
struct ThreadHeaderBell: View {
    let isSubscribed: Bool
    let tintColor: Color
    let selectedTintColor: Color
    let onTap: () -> Void

    /// What VoiceOver hears: the action a tap takes.
    var accessibilityText: String {
        isSubscribed ? CometChatStrings.threadMute : CometChatStrings.threadUnmute
    }

    var body: some View {
        Button(action: onTap) {
            Image(systemName: isSubscribed ? "bell.slash" : "bell")
                .font(.system(size: ThreadHeaderMetrics.bellGlyph))
                .foregroundStyle(isSubscribed ? selectedTintColor : tintColor)
                .frame(width: ThreadHeaderMetrics.bellSize, height: ThreadHeaderMetrics.bellSize)
                .cometChatMinimumHitArea()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityText)
        .accessibilityIdentifier("cometchat.threadHeader.subscription")
    }
}

/// The reply-count bar — **internal** (Compose's private `ReplyCountBar`, `:371-430`): the count's
/// text or its slot, a spacer, then the bell or its slot. A filled `extendedPrimary100` band, v5's
/// 4 / 20 insets, no separator lines.
struct ThreadHeaderReplyCountBar: View {
    let replyCount: Int
    let replyCountText: String
    let style: ResolvedThreadHeaderStyle
    let hideReplyCount: Bool
    let showsBell: Bool
    let isSubscribed: Bool
    let replyCountView: ((Int) -> AnyView)?
    let threadSubscriptionView: (() -> AnyView)?
    let onSubscriptionToggle: (() -> Void)?

    var body: some View {
        HStack(spacing: ThreadHeaderMetrics.barSpacing) {
            if !hideReplyCount {
                if let replyCountView {
                    // Compose renders the slot with no padding of its own (`:390-392`).
                    replyCountView(replyCount)
                } else {
                    Text(replyCountText)
                        .font(style.replyCountTextStyle)
                        .foregroundStyle(style.replyCountTextColor)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, ThreadHeaderMetrics.barHorizontal)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("cometchat.threadHeader.replyCount")
                }
            }
            Spacer(minLength: 0)
            if showsBell {
                Group {
                    if let threadSubscriptionView {
                        threadSubscriptionView()
                    } else {
                        ThreadHeaderBell(isSubscribed: isSubscribed, tintColor: style.threadSubscriptionTintColor,
                                         selectedTintColor: style.threadSubscriptionSelectedTintColor,
                                         onTap: { onSubscriptionToggle?() })
                    }
                }
                .padding(.trailing, ThreadHeaderMetrics.barHorizontal)
            }
        }
        .padding(.vertical, ThreadHeaderMetrics.barVertical)
        .frame(minHeight: ThreadHeaderMetrics.bellSize + 2 * ThreadHeaderMetrics.barVertical)
        .frame(maxWidth: .infinity)
        .background(style.replyCountBackgroundColor)
    }
}
