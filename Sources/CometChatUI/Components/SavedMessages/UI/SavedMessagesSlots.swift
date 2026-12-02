import SwiftUI
import CometChatCore

// Modifier-based slot injection for the Saved Messages screen — the contract of
// ConversationSlots.swift, namespaced `cometChatSavedMessage*`:
//
//   · these ADD to the initialiser parameters and never replace them
//   · an explicit initialiser argument WINS over a modifier
//   · `itemView` replaces the whole row, so the four section slots are not consulted
//
// v5's five row slots (`set(listItemView:)`, `set(leadingView:)`, `set(titleView:)`,
// `set(subtitle:)`, `set(trailingView:)`), as every v6 list carries them; Android has none here.

extension EnvironmentValues {
    @Entry public var cometChatSavedMessageItemView: ((SavedMessageItem) -> AnyView)?
    @Entry public var cometChatSavedMessageLeadingView: ((SavedMessageItem) -> AnyView)?
    @Entry public var cometChatSavedMessageTitleView: ((SavedMessageItem) -> AnyView)?
    @Entry public var cometChatSavedMessageSubtitleView: ((SavedMessageItem) -> AnyView)?
    @Entry public var cometChatSavedMessageTrailingView: ((SavedMessageItem) -> AnyView)?
    @Entry public var cometChatSavedMessagesLoadingView: (() -> AnyView)?
    @Entry public var cometChatSavedMessagesEmptyView: (() -> AnyView)?
    @Entry public var cometChatSavedMessagesErrorView: (() -> AnyView)?
    /// "Now" for the rows' dates — the storybook pins it; `nil` is the clock.
    @Entry package var cometChatSavedMessagesNow: Date?
}

extension View {

    /// Replaces the **entire row**. The section slots are then not consulted.
    public func cometChatSavedMessageItemView<V: View>(
        @ViewBuilder _ content: @escaping (SavedMessageItem) -> V
    ) -> some View {
        environment(\.cometChatSavedMessageItemView) { AnyView(content($0)) }
    }

    /// Replaces the source's avatar.
    public func cometChatSavedMessageLeadingView<V: View>(
        @ViewBuilder _ content: @escaping (SavedMessageItem) -> V
    ) -> some View {
        environment(\.cometChatSavedMessageLeadingView) { AnyView(content($0)) }
    }

    /// Replaces the source's name.
    public func cometChatSavedMessageTitleView<V: View>(
        @ViewBuilder _ content: @escaping (SavedMessageItem) -> V
    ) -> some View {
        environment(\.cometChatSavedMessageTitleView) { AnyView(content($0)) }
    }

    /// Replaces the preview line — prefix, glyph and text.
    public func cometChatSavedMessageSubtitleView<V: View>(
        @ViewBuilder _ content: @escaping (SavedMessageItem) -> V
    ) -> some View {
        environment(\.cometChatSavedMessageSubtitleView) { AnyView(content($0)) }
    }

    /// Replaces the date.
    public func cometChatSavedMessageTrailingView<V: View>(
        @ViewBuilder _ content: @escaping (SavedMessageItem) -> V
    ) -> some View {
        environment(\.cometChatSavedMessageTrailingView) { AnyView(content($0)) }
    }

    /// Replaces the ten-row shimmer.
    public func cometChatSavedMessagesLoadingView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatSavedMessagesLoadingView) { AnyView(content()) }
    }

    public func cometChatSavedMessagesEmptyView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatSavedMessagesEmptyView) { AnyView(content()) }
    }

    /// No retry argument — Android ships no retry (SM-SV8).
    public func cometChatSavedMessagesErrorView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatSavedMessagesErrorView) { AnyView(content()) }
    }
}
