import SwiftUI
import CometChatCore

// Modifier-based slot injection, as `ConversationSlots.swift`: the `@ViewBuilder` form of the
// initialiser's `AnyView` closures. They add to the initialiser and never replace it; an
// explicit initialiser argument wins over a modifier (CometChatUI.md §4).
//
// Row slots take `(message, alignment)` — Android's convention (plan §5 rule 2). An integrator
// slot outranks a factory's slot, which outranks the list's default (rule 4).

/// A row slot: draws one region of a message's row.
public typealias MessageRowSlot = @MainActor (ChatMessage, MessageAlignment) -> AnyView

extension EnvironmentValues {
    // Row slots
    @Entry public var cometChatMessageLeadingView: MessageRowSlot?
    @Entry public var cometChatMessageHeaderView: MessageRowSlot?
    @Entry public var cometChatMessageReplyView: MessageRowSlot?
    @Entry public var cometChatMessageContentView: MessageRowSlot?
    @Entry public var cometChatMessageStatusInfoView: MessageRowSlot?
    @Entry public var cometChatMessageBottomView: MessageRowSlot?
    @Entry public var cometChatMessageFooterView: MessageRowSlot?
    @Entry public var cometChatMessageThreadView: MessageRowSlot?
    // List slots
    @Entry public var cometChatMessageListLoadingView: (() -> AnyView)?
    @Entry public var cometChatMessageListEmptyView: (() -> AnyView)?
    @Entry public var cometChatMessageListErrorView: ((@escaping () -> Void) -> AnyView)?
    @Entry public var cometChatMessageListHeaderView: (() -> AnyView)?
    @Entry public var cometChatMessageListFooterView: (() -> AnyView)?
    @Entry public var cometChatNewMessagesSeparatorView: (() -> AnyView)?
    @Entry public var cometChatNewMessageIndicatorView: ((Int, @escaping () -> Void) -> AnyView)?
}

extension View {
    /// Replaces the avatar region of every row.
    public func cometChatMessageLeadingView<V: View>(
        @ViewBuilder _ content: @escaping @MainActor (ChatMessage, MessageAlignment) -> V) -> some View {
        environment(\.cometChatMessageLeadingView) { AnyView(content($0, $1)) }
    }
    /// Replaces the sender-name region above each bubble.
    public func cometChatMessageHeaderView<V: View>(
        @ViewBuilder _ content: @escaping @MainActor (ChatMessage, MessageAlignment) -> V) -> some View {
        environment(\.cometChatMessageHeaderView) { AnyView(content($0, $1)) }
    }
    /// Replaces the quoted-message region inside each bubble.
    public func cometChatMessageReplyView<V: View>(
        @ViewBuilder _ content: @escaping @MainActor (ChatMessage, MessageAlignment) -> V) -> some View {
        environment(\.cometChatMessageReplyView) { AnyView(content($0, $1)) }
    }
    /// Replaces every bubble's payload, whatever its kind.
    public func cometChatMessageContentView<V: View>(
        @ViewBuilder _ content: @escaping @MainActor (ChatMessage, MessageAlignment) -> V) -> some View {
        environment(\.cometChatMessageContentView) { AnyView(content($0, $1)) }
    }
    /// Replaces the time and receipt line.
    public func cometChatMessageStatusInfoView<V: View>(
        @ViewBuilder _ content: @escaping @MainActor (ChatMessage, MessageAlignment) -> V) -> some View {
        environment(\.cometChatMessageStatusInfoView) { AnyView(content($0, $1)) }
    }
    /// Replaces the region under the payload inside the bubble (the moderation notice).
    public func cometChatMessageBottomView<V: View>(
        @ViewBuilder _ content: @escaping @MainActor (ChatMessage, MessageAlignment) -> V) -> some View {
        environment(\.cometChatMessageBottomView) { AnyView(content($0, $1)) }
    }
    /// Replaces the reactions region under each bubble.
    public func cometChatMessageFooterView<V: View>(
        @ViewBuilder _ content: @escaping @MainActor (ChatMessage, MessageAlignment) -> V) -> some View {
        environment(\.cometChatMessageFooterView) { AnyView(content($0, $1)) }
    }
    /// Replaces the "N replies" region under each bubble.
    public func cometChatMessageThreadView<V: View>(
        @ViewBuilder _ content: @escaping @MainActor (ChatMessage, MessageAlignment) -> V) -> some View {
        environment(\.cometChatMessageThreadView) { AnyView(content($0, $1)) }
    }

    public func cometChatMessageListLoadingView<V: View>(@ViewBuilder _ content: @escaping () -> V) -> some View {
        environment(\.cometChatMessageListLoadingView) { AnyView(content()) }
    }
    public func cometChatMessageListEmptyView<V: View>(@ViewBuilder _ content: @escaping () -> V) -> some View {
        environment(\.cometChatMessageListEmptyView) { AnyView(content()) }
    }
    /// `retry` fetches the older page again.
    public func cometChatMessageListErrorView<V: View>(
        @ViewBuilder _ content: @escaping (_ retry: @escaping () -> Void) -> V) -> some View {
        environment(\.cometChatMessageListErrorView) { retry in AnyView(content(retry)) }
    }
    /// A fixed region above the list — it does not scroll with the messages.
    public func cometChatMessageListHeaderView<V: View>(@ViewBuilder _ content: @escaping () -> V) -> some View {
        environment(\.cometChatMessageListHeaderView) { AnyView(content()) }
    }
    /// A fixed region below the list — it does not scroll with the messages.
    public func cometChatMessageListFooterView<V: View>(@ViewBuilder _ content: @escaping () -> V) -> some View {
        environment(\.cometChatMessageListFooterView) { AnyView(content()) }
    }
    /// Replaces the "New" separator before the first unread message.
    public func cometChatNewMessagesSeparatorView<V: View>(@ViewBuilder _ content: @escaping () -> V) -> some View {
        environment(\.cometChatNewMessagesSeparatorView) { AnyView(content()) }
    }
    /// Replaces the new-message indicator. `count` is the number of new messages (0 shows the
    /// arrow alone); `scrollToBottom` is the tap — Compose's `newMessageIndicatorView`.
    public func cometChatNewMessageIndicatorView<V: View>(
        @ViewBuilder _ content: @escaping (_ count: Int, _ scrollToBottom: @escaping () -> Void) -> V) -> some View {
        environment(\.cometChatNewMessageIndicatorView) { count, tap in AnyView(content(count, tap)) }
    }
}
