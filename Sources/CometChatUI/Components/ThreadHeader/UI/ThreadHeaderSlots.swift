import SwiftUI
import CometChatCore

// Modifier-based slot injection for the thread header — the same contract as
// `StickerKeyboardSlots.swift`, namespaced `cometChatThreadHeader*`:
//
//   · these ADD to the initialiser parameters and never replace them
//   · an explicit initialiser argument WINS over a modifier
//
// Compose's three slots (`CometChatThreadHeader.kt:155`, `:167-168`), over the Kit's values: the
// bubble slot receives a `ChatMessage`, because the pure layer never sees the SDK.

extension EnvironmentValues {
    /// The view `.cometChatThreadHeaderMessageBubbleView(_:)` sets; replaces the parent's bubble.
    @Entry public var cometChatThreadHeaderMessageBubbleView: ((ChatMessage) -> AnyView)?
    /// The view `.cometChatThreadHeaderReplyCountView(_:)` sets; replaces the count's text.
    @Entry public var cometChatThreadHeaderReplyCountView: ((Int) -> AnyView)?
    /// The view `.cometChatThreadHeaderThreadSubscriptionView(_:)` sets; replaces the bell.
    @Entry public var cometChatThreadHeaderThreadSubscriptionView: (() -> AnyView)?
}

extension View {

    /// Replaces the parent's bubble. The section's margins and the height cap stay.
    public func cometChatThreadHeaderMessageBubbleView<V: View>(
        @ViewBuilder _ content: @escaping (ChatMessage) -> V
    ) -> some View {
        environment(\.cometChatThreadHeaderMessageBubbleView) { AnyView(content($0)) }
    }

    /// Replaces the reply count's text — handed the count; the bar and the bell stay, and the view
    /// gets no padding of its own.
    public func cometChatThreadHeaderReplyCountView<V: View>(
        @ViewBuilder _ content: @escaping (Int) -> V
    ) -> some View {
        environment(\.cometChatThreadHeaderReplyCountView) { AnyView(content($0)) }
    }

    /// Replaces the bell. It never shows where the bell could not — an unsent parent, the feature
    /// off, or the bell hidden.
    public func cometChatThreadHeaderThreadSubscriptionView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatThreadHeaderThreadSubscriptionView) { AnyView(content()) }
    }
}
