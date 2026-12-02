import SwiftUI
import CometChatCore

// The meeting (group call) bubble (bubbles.md §4.9). Behaviour is Compose's `CometChatMeetCallBubble`
// (`CometChatMeetCallBubble.kt:81-299`) routed by `InternalContentRenderer.kt:371-373`, `:1424-1462`:
// a glyph by Core's `MeetCallType`, the mapper's title and date (B9), the pinned / saved glyphs in
// the row (the status line is hidden for a meeting — `MessageStatusLine.isHidden`), and Join, which
// raises a callback — what it opens is the connected layer's (Compose's list launches the conference
// screen, ICR `:1452-1457`). The look is v5's `CometChatCallBubble` (`CometChatCallBubble.swift:106-148`)
// at 240 wide (`CallingExtensionDecorator.swift:212`):
//
//   stack          vertical, centred, spacing p2; insets p3 top, p1 sides, p2 bottom   :136-146
//   ├─ row         p2 from the bubble's sides, spacing p2, centred                       :115-119, :136-137
//   │  ├─ icon     40 × 40 circle (r5), 20 × 20 glyph                                    :128-134, :165
//   │  ├─ text     title over date, spacing p1                                            :110-112
//   │  └─ pin/save Compose's: after the text, bottom-aligned, 4 after it and 4 apart; §3's glyphs
//   │              in the date's colour (`CometChatMeetCallBubble.kt:245-277`) — v5 draws none here
//   ├─ separator   1 pt, the stack's width (p1 from the bubble)                           :139-140
//   └─ Join        v5's system button, centred; Compose's full-width tap target          :47-52, :123
//
// Strings: the title and date are the mapper's; "Join" is `cometchat_join`; the spoken description
// is Compose's English (L159).

// MARK: - Environment

extension EnvironmentValues {
    /// Where Join goes when the bubble's factory has no `onJoinClick` — the connected list opens
    /// the conference (Compose's `CometChatCallActivity.launchConferenceCallScreen`, ICR `:1452-1457`).
    @Entry public var cometChatMeetingJoinClick: MessageMeetingJoinAction? = nil
}

/// Join was tapped on a meeting: the message, and the session id the bubble read — empty for
/// every meeting the Kit sends, which Compose's own handler ignores (android-bugs.md L155).
public struct MessageMeetingJoinAction: Sendable {
    let handler: @MainActor @Sendable (ChatMessage, String) -> Void

    public init(_ handler: @escaping @MainActor @Sendable (ChatMessage, String) -> Void) {
        self.handler = handler
    }

    @MainActor public func callAsFunction(_ message: ChatMessage, _ sessionID: String) {
        handler(message, sessionID)
    }
}

extension View {
    /// Handles Join on the meeting bubbles.
    public func cometChatMeetingJoinClick(_ action: MessageMeetingJoinAction?) -> some View {
        environment(\.cometChatMeetingJoinClick, action)
    }
}

// MARK: - Factory

/// Meeting messages — `custom` / `meeting` (bubbles.md §4.9). No status line: the date is in the
/// content (B2 table).
public struct MeetingBubbleFactory: BubbleFactory {
    /// Join, with the session id — Compose's `onJoinClick: (String) -> Unit`. `nil` hands the tap
    /// to the environment's ``MessageMeetingJoinAction``.
    public let onJoinClick: (@MainActor @Sendable (String) -> Void)?

    public init(onJoinClick: (@MainActor @Sendable (String) -> Void)? = nil) {
        self.onJoinClick = onJoinClick
    }

    public var kind: MessageKind { .meeting }

    @MainActor public func content(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView {
        AnyView(CometChatMeetCallBubble(message: message, alignment: alignment, onJoinClick: onJoinClick))
    }
}

// MARK: - Public view

/// A meeting message's content — Compose's `CometChatMeetCallBubble(message:alignment:…)`.
///
/// The glyph's direction is the sender's (``ChatMessage/meetCallType``), the colours the row's
/// alignment — as Compose, which picks them separately (android-bugs.md L158).
///
/// Style: `style` over the row's `meetCallBubbleStyle`, over v5's defaults.
public struct CometChatMeetCallBubble: View {
    let message: ChatMessage
    let alignment: MessageAlignment
    let style: MeetCallBubbleStyle?
    let onJoinClick: (@MainActor @Sendable (String) -> Void)?

    public init(message: ChatMessage, alignment: MessageAlignment, style: MeetCallBubbleStyle? = nil,
                onJoinClick: (@MainActor @Sendable (String) -> Void)? = nil) {
        self.message = message; self.alignment = alignment; self.style = style; self.onJoinClick = onJoinClick
    }

    @Environment(\.cometChatMessageBubbleStyle) private var bubbleStyle
    @Environment(\.cometChatMeetingJoinClick) private var joinAction
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The glyph's type — the sender's direction, whatever the alignment (L158).
    var type: MeetCallType { message.meetCallType ?? .voiceIncoming }
    private var title: String { message.strings.meetingTitle ?? "" }
    private var date: String { message.strings.meetingDate ?? "" }
    /// Pinned, then saved; none when deleted (`CometChatMeetCallBubble.kt:99`, `:110-111`).
    private var indicators: [PinSaveIndicator] { MessageStatusLine.indicators(message) }

    public var body: some View {
        let s = ResolvedMeetCallBubbleStyle((style ?? MeetCallBubbleStyle()).merged(over: bubbleStyle?.meetCallBubbleStyle),
                                            alignment: alignment, theme: theme, colorScheme: colorScheme)
        VStack(alignment: .center, spacing: MeetingBubbleMetrics.stackSpacing) {
            infoRow(s)
            Rectangle()
                .fill(s.separatorColor)
                .frame(height: MeetingBubbleMetrics.separatorHeight)
            joinButton(s)
        }
        .padding(EdgeInsets(top: MeetingBubbleMetrics.top, leading: MeetingBubbleMetrics.side,
                            bottom: MeetingBubbleMetrics.bottom, trailing: MeetingBubbleMetrics.side))
        .frame(width: MeetingBubbleMetrics.width)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cometchat.message.meeting")
    }

    private func infoRow(_ s: ResolvedMeetCallBubbleStyle) -> some View {
        let side = MessageStatusInfoView.glyphSide(dynamicTypeSize: dynamicTypeSize)
        let reserved = indicators.isEmpty ? 0
            : MeetingBubbleMetrics.indicatorGap + CGFloat(indicators.count) * side
                + CGFloat(indicators.count - 1) * MeetingBubbleMetrics.indicatorGap
        return HStack(alignment: .center, spacing: MeetingBubbleMetrics.rowSpacing) {
            Circle()
                .fill(s.iconBackgroundColor)
                .frame(width: MeetingBubbleMetrics.icon, height: MeetingBubbleMetrics.icon)
                .overlay {
                    Image(systemName: type.symbolName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: MeetingBubbleMetrics.glyph, height: MeetingBubbleMetrics.glyph)
                        .foregroundStyle(s.callIconTint)
                }
            VStack(alignment: .leading, spacing: MeetingBubbleMetrics.textSpacing) {
                Text(title)
                    .font(s.titleTextFont)
                    .foregroundStyle(s.titleTextColor)
                    .lineLimit(1)
                // Compose drops an empty subtitle (`CometChatMeetCallBubble.kt:233`).
                if !date.isEmpty {
                    Text(date)
                        .font(s.subtitleTextFont)
                        .foregroundStyle(s.subtitleTextColor)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, reserved)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(type.composeAccessibilityDescription(title: title))
        .accessibilityValue(date)
        // The glyphs sit at the row's end on its bottom edge (`.align(Alignment.Bottom)`, `:252`),
        // in the space the text leaves them.
        .overlay(alignment: .bottomTrailing) {
            if !indicators.isEmpty {
                HStack(spacing: MeetingBubbleMetrics.indicatorGap) {
                    ForEach(indicators, id: \.self) { indicator in
                        Image(systemName: indicator == .pinned ? "pin.fill" : "bookmark.fill")
                            .resizable()
                            .renderingMode(.template)
                            .scaledToFit()
                            .frame(width: side, height: side)
                            .foregroundStyle(s.subtitleTextColor)
                            .accessibilityLabel(indicator == .pinned ? CometChatStrings.pinnedIndicator
                                                                     : CometChatStrings.savedIndicator)
                    }
                }
            }
        }
        .padding(.horizontal, MeetingBubbleMetrics.rowInset)
    }

    private func joinButton(_ s: ResolvedMeetCallBubbleStyle) -> some View {
        Button {
            Self.join(message, onJoinClick: onJoinClick, action: joinAction)
        } label: {
            Text(CometChatStrings.meetingJoin)
                .font(s.joinButtonTextFont)
                .foregroundStyle(s.joinButtonTextColor)
                .lineLimit(1)
                .padding(.vertical, MeetingBubbleMetrics.joinVertical)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("cometchat.message.meeting.join")
    }
}

extension CometChatMeetCallBubble {
    /// Join: the session id as Compose reads it — `customData.sessionId`, empty for a Kit-sent
    /// meeting (L155) — to `onJoinClick`, else to the environment's action with the message.
    @MainActor static func join(_ message: ChatMessage, onJoinClick: (@MainActor @Sendable (String) -> Void)?,
                                action: MessageMeetingJoinAction?) {
        let sessionID = MeetCall.sessionID(message.custom)
        if let onJoinClick { onJoinClick(sessionID) } else { action?(message, sessionID) }
    }
}

extension MeetCallType {
    /// v5's SF Symbols (`CallBubbleStyle.swift:47-48`, `:70-78`): incoming points down-left,
    /// outgoing up-right — filled, unlike the call row's.
    var symbolName: String {
        switch self {
        case .voiceIncoming: "phone.arrow.down.left.fill"
        case .videoIncoming: "arrow.down.left.video.fill"
        case .voiceOutgoing: "phone.arrow.up.right.fill"
        case .videoOutgoing: "arrow.up.right.video.fill"
        }
    }
}

/// v5's measurements (`CometChatSpacing` — v6 has no spacing tokens).
enum MeetingBubbleMetrics {
    static let width: CGFloat = 240               // CallingExtensionDecorator.swift:212
    static let top: CGFloat = 12                  // p3
    static let side: CGFloat = 4                  // p1
    static let bottom: CGFloat = 8                // p2
    static let stackSpacing: CGFloat = 8          // p2
    /// The row's inset inside the stack: v5 pins it p2 from the bubble, the stack p1 (`:136-137`).
    static let rowInset: CGFloat = 4              // p2 − p1
    static let rowSpacing: CGFloat = 8            // p2
    static let textSpacing: CGFloat = 4           // p1
    static let icon: CGFloat = 40
    static let glyph: CGFloat = 20
    static let separatorHeight: CGFloat = 1
    /// Compose's 4 dp after the text and between the glyphs (`CometChatMeetCallBubble.kt:253`, `:270`).
    static let indicatorGap: CGFloat = 4
    /// A `.system` `UIButton`'s padding above and below its title — what v5's JOIN draws; pinned by
    /// `MeetingBubbleFactoryTests.v5Geometry` against a UIKit replica of v5's bubble.
    static let joinVertical: CGFloat = 6
}
