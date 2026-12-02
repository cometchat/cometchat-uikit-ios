import SwiftUI

// Modifier-based slot injection for the groups list — the same contract as
// ConversationSlots.swift, namespaced `cometChatGroup*`:
//
//   · these ADD to the initialiser parameters and never replace them
//   · an explicit initialiser argument WINS over a modifier
//   · `itemView` replaces the whole row, so the region slots are not consulted

extension EnvironmentValues {
    @Entry public var cometChatGroupItemView: ((ChatGroup, Bool) -> AnyView)?
    @Entry public var cometChatGroupLeadingView: ((ChatGroup) -> AnyView)?
    @Entry public var cometChatGroupTitleView: ((ChatGroup) -> AnyView)?
    @Entry public var cometChatGroupSubtitleView: ((ChatGroup) -> AnyView)?
    @Entry public var cometChatGroupTrailingView: ((ChatGroup) -> AnyView)?
    @Entry public var cometChatGroupsLoadingView: (() -> AnyView)?
    @Entry public var cometChatGroupsEmptyView: (() -> AnyView)?
    @Entry public var cometChatGroupsErrorView: ((@escaping () -> Void) -> AnyView)?
    @Entry public var cometChatGroupsOverflowMenu: (() -> AnyView)?
}

extension View {

    /// Replaces the **entire row**. Receives the group and whether it is selected.
    public func cometChatGroupItemView<V: View>(
        @ViewBuilder _ content: @escaping (_ group: ChatGroup, _ isSelected: Bool) -> V
    ) -> some View {
        environment(\.cometChatGroupItemView) { AnyView(content($0, $1)) }
    }

    /// Replaces the avatar and its group-type badge.
    public func cometChatGroupLeadingView<V: View>(
        @ViewBuilder _ content: @escaping (ChatGroup) -> V
    ) -> some View {
        environment(\.cometChatGroupLeadingView) { AnyView(content($0)) }
    }

    public func cometChatGroupTitleView<V: View>(
        @ViewBuilder _ content: @escaping (ChatGroup) -> V
    ) -> some View {
        environment(\.cometChatGroupTitleView) { AnyView(content($0)) }
    }

    /// Replaces the member-count line.
    public func cometChatGroupSubtitleView<V: View>(
        @ViewBuilder _ content: @escaping (ChatGroup) -> V
    ) -> some View {
        environment(\.cometChatGroupSubtitleView) { AnyView(content($0)) }
    }

    /// Adds a trailing column. The stock row has none.
    public func cometChatGroupTrailingView<V: View>(
        @ViewBuilder _ content: @escaping (ChatGroup) -> V
    ) -> some View {
        environment(\.cometChatGroupTrailingView) { AnyView(content($0)) }
    }

    public func cometChatGroupsLoadingView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatGroupsLoadingView) { AnyView(content()) }
    }

    public func cometChatGroupsEmptyView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatGroupsEmptyView) { AnyView(content()) }
    }

    /// `retry` reloads the list — call it from your button.
    public func cometChatGroupsErrorView<V: View>(
        @ViewBuilder _ content: @escaping (_ retry: @escaping () -> Void) -> V
    ) -> some View {
        environment(\.cometChatGroupsErrorView) { retry in AnyView(content(retry)) }
    }

    /// The navigation bar's trailing item — Compose's `overflowMenu`.
    public func cometChatGroupsOverflowMenu<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatGroupsOverflowMenu) { AnyView(content()) }
    }
}
