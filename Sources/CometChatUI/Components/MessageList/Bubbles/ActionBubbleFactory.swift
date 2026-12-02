import SwiftUI
import CometChatCore

// The centred rows (plan §4 states 16, 17; bubbles.md §4.7, §4.8): a group action's sentence and
// a call's status, each a pill in the middle of the list. The chrome around them — none with
// these built-ins, all eight with an integrator's factory (L15) — is the row's (B2). Both texts
// are the mapper's `strings.action` (B9); the call's glyph and colour follow Core's
// `CallActionType`, never the text.

// MARK: - Group action — state 16

/// A group action's sentence — "Kabir Rao joined", "Alice Nguyen made Kabir Rao admin". Behaviour
/// is Compose's `CometChatActionBubble` (`CometChatActionBubble.kt:50-64`, `:110-147`): the text,
/// centred, in a pill. The pill is the row's centred container — the list's `actionBubbleStyle`
/// (`background2`, 1 pt `strokeDefault`, corner 11 — `MessageBubbleStyle.swift`).
public struct GroupActionBubbleFactory: BubbleFactory {
    public init() {}
    public var kind: MessageKind { .groupAction }

    @MainActor public func content(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView {
        AnyView(GroupActionContent(text: message.strings.action ?? ""))
    }
}

/// v5's `CometChatGroupActionBubble` (`CometChatGroupActionBubble.swift:50-65`): one centred
/// line, inset `p1` / `p3`, 22 pt tall; Caption1 regular `textSecondary` from the centred
/// style. The 22 is a minimum here, so a larger text size grows the pill instead of clipping it.
struct GroupActionContent: View {
    let text: String
    @Environment(\.cometChatMessageBubbleStyle) private var style

    var body: some View {
        Text(text)
            .font(style?.textFont)
            .foregroundStyle(style?.textColor ?? .primary)
            .lineLimit(1)
            .multilineTextAlignment(.center)
            .padding(EdgeInsets(top: ActionRowMetrics.groupVertical, leading: ActionRowMetrics.groupHorizontal,
                                bottom: ActionRowMetrics.groupVertical, trailing: ActionRowMetrics.groupHorizontal))
            .frame(minHeight: ActionRowMetrics.groupHeight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(CometChatStrings.actionMessageAccessibility(text))
    }
}

// MARK: - Call action — state 17

/// A call's status row, for `.audioCall` and `.videoCall` — register one per kind. Behaviour is
/// Compose's `CometChatCallActionBubble` (`CometChatCallActionBubble.kt:55-168`); the label, glyph
/// and missed colour are iOS v5's status rule (`CallingExtensionDecorator.swift:109-196`; L311), and
/// so is the look.
///
/// The row draws its own pill from `CallActionBubbleStyle`, so the centred container is cleared:
/// v5 styles call rows from the call style alone, never the group-action one
/// (`CometChatMessageBubble.swift:483-487`).
public struct CallActionBubbleFactory: BubbleFactory {
    public let kind: MessageKind

    /// - Parameter kind: `.audioCall` or `.videoCall`.
    public init(kind: MessageKind) { self.kind = kind }

    @MainActor public func content(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView {
        AnyView(CallActionContent(call: message.call ?? ChatCall(status: nil, initiatedByMe: false),
                                  isVideo: message.kind == .videoCall, text: message.strings.action ?? ""))
    }

    public func style(for alignment: MessageAlignment) -> MessageBubbleStyle? {
        MessageBubbleStyle(backgroundColor: .clear, borderWidth: 0)
    }
}

/// v5's call row (`CallingExtensionDecorator.swift:165-196`): a 20 pt glyph and a one-line
/// Caption1 label, `p1` apart, `p2` either side, 32 pt tall — a minimum here, as the group row's.
struct CallActionContent: View {
    let call: ChatCall
    let isVideo: Bool
    let text: String
    @Environment(\.cometChatMessageBubbleStyle) private var bubble
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let s = ResolvedCallActionBubbleStyle(bubble?.callActionBubbleStyle ?? .init(), missed: call.isMissed,
                                              theme: theme, colorScheme: colorScheme)
        HStack(spacing: ActionRowMetrics.callSpacing) {
            Image(systemName: call.symbolName(isVideo: isVideo))
                .resizable()
                .scaledToFit()
                .frame(width: ActionRowMetrics.callGlyph, height: ActionRowMetrics.callGlyph)
                .foregroundStyle(s.iconTint)
            Text(text)
                .font(s.textFont)
                .foregroundStyle(s.textColor)
                .lineLimit(1)
        }
        .padding(.horizontal, ActionRowMetrics.callHorizontal)
        .frame(minHeight: ActionRowMetrics.callHeight)
        .background(s.backgroundColor, in: RoundedRectangle(cornerRadius: s.cornerRadius))
        .overlay {
            if s.borderWidth > 0 {
                RoundedRectangle(cornerRadius: s.cornerRadius).strokeBorder(s.borderColor, lineWidth: s.borderWidth)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CometChatStrings.callAccessibility(text))
    }
}

/// v5's measurements (`CometChatSpacing` — v6 has no spacing tokens).
enum ActionRowMetrics {
    static let groupVertical: CGFloat = 4      // p1
    static let groupHorizontal: CGFloat = 12   // p3
    static let groupHeight: CGFloat = 22
    static let callSpacing: CGFloat = 4        // p1
    static let callHorizontal: CGFloat = 8     // p2
    static let callGlyph: CGFloat = 20
    static let callHeight: CGFloat = 32
}
