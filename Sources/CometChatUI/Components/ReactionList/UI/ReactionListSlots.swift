import SwiftUI

// Modifier-based slot injection for the reaction list — the same contract as UserSlots.swift,
// namespaced `cometChatReactionList*`:
//
//   · these ADD to the initialiser parameters and never replace them
//   · an explicit initialiser argument WINS over a modifier
//
// Compose's seven slots (`CometChatReactionList.kt:98-108`), over the Kit's value type.

extension EnvironmentValues {
    /// The view `.cometChatReactionListLoadingView(_:)` sets; replaces the shimmer.
    @Entry public var cometChatReactionListLoadingView: (() -> AnyView)?
    /// The view `.cometChatReactionListErrorView(_:)` sets; replaces the error text.
    @Entry public var cometChatReactionListErrorView: (() -> AnyView)?
    /// The view `.cometChatReactionListItemView(_:)` sets; replaces a whole row.
    @Entry public var cometChatReactionListItemView: ((ReactedUser) -> AnyView)?
    /// The view `.cometChatReactionListLeadingView(_:)` sets; replaces the avatar.
    @Entry public var cometChatReactionListLeadingView: ((ReactedUser) -> AnyView)?
    /// The view `.cometChatReactionListTitleView(_:)` sets; replaces the name.
    @Entry public var cometChatReactionListTitleView: ((ReactedUser) -> AnyView)?
    /// The view `.cometChatReactionListSubtitleView(_:)` sets; replaces "Tap to remove".
    @Entry public var cometChatReactionListSubtitleView: ((ReactedUser) -> AnyView)?
    /// The view `.cometChatReactionListTrailingView(_:)` sets; replaces the emoji.
    @Entry public var cometChatReactionListTrailingView: ((ReactedUser) -> AnyView)?
}

extension View {

    /// Replaces the loading shimmer.
    public func cometChatReactionListLoadingView<V: View>(@ViewBuilder _ content: @escaping () -> V) -> some View {
        environment(\.cometChatReactionListLoadingView) { AnyView(content()) }
    }

    /// Replaces the error text.
    public func cometChatReactionListErrorView<V: View>(@ViewBuilder _ content: @escaping () -> V) -> some View {
        environment(\.cometChatReactionListErrorView) { AnyView(content()) }
    }

    /// Replaces a whole row. The row stays tappable.
    public func cometChatReactionListItemView<V: View>(
        @ViewBuilder _ content: @escaping (ReactedUser) -> V
    ) -> some View {
        environment(\.cometChatReactionListItemView) { AnyView(content($0)) }
    }

    /// Replaces the avatar.
    public func cometChatReactionListLeadingView<V: View>(
        @ViewBuilder _ content: @escaping (ReactedUser) -> V
    ) -> some View {
        environment(\.cometChatReactionListLeadingView) { AnyView(content($0)) }
    }

    /// Replaces the name ("You" on my row).
    public func cometChatReactionListTitleView<V: View>(
        @ViewBuilder _ content: @escaping (ReactedUser) -> V
    ) -> some View {
        environment(\.cometChatReactionListTitleView) { AnyView(content($0)) }
    }

    /// Replaces the line under the name — consulted for **every** row, mine or not; the default
    /// draws "Tap to remove" on mine only.
    public func cometChatReactionListSubtitleView<V: View>(
        @ViewBuilder _ content: @escaping (ReactedUser) -> V
    ) -> some View {
        environment(\.cometChatReactionListSubtitleView) { AnyView(content($0)) }
    }

    /// Replaces the emoji at the trailing edge.
    public func cometChatReactionListTrailingView<V: View>(
        @ViewBuilder _ content: @escaping (ReactedUser) -> V
    ) -> some View {
        environment(\.cometChatReactionListTrailingView) { AnyView(content($0)) }
    }
}
