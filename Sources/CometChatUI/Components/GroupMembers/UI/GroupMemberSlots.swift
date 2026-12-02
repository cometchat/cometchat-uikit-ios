import SwiftUI

// Modifier-based slot injection for the group-members list — the same contract as
// GroupSlots.swift, namespaced `cometChatGroupMember*`:
//
//   · these ADD to the initialiser parameters and never replace them
//   · an explicit initialiser argument WINS over a modifier
//   · `listItemView` replaces the whole row, so the region slots are not consulted

extension EnvironmentValues {
    @Entry public var cometChatGroupMemberListItemView: ((ChatGroupMember, Bool) -> AnyView)?
    @Entry public var cometChatGroupMemberLeadingView: ((ChatGroupMember) -> AnyView)?
    @Entry public var cometChatGroupMemberTitleView: ((ChatGroupMember) -> AnyView)?
    @Entry public var cometChatGroupMemberSubtitleView: ((ChatGroupMember) -> AnyView)?
    @Entry public var cometChatGroupMemberTailView: ((ChatGroupMember) -> AnyView)?
    @Entry public var cometChatGroupMembersLoadingView: (() -> AnyView)?
    @Entry public var cometChatGroupMembersEmptyView: (() -> AnyView)?
    @Entry public var cometChatGroupMembersErrorView: ((GroupMembersError) -> AnyView)?
    @Entry public var cometChatGroupMembersOverflowMenu: (() -> AnyView)?
}

extension View {

    /// Replaces the **entire row**. Receives the member and whether it is selected.
    public func cometChatGroupMemberListItemView<V: View>(
        @ViewBuilder _ content: @escaping (_ member: ChatGroupMember, _ isSelected: Bool) -> V
    ) -> some View {
        environment(\.cometChatGroupMemberListItemView) { AnyView(content($0, $1)) }
    }

    /// Replaces the avatar and its presence dot.
    public func cometChatGroupMemberLeadingView<V: View>(
        @ViewBuilder _ content: @escaping (ChatGroupMember) -> V
    ) -> some View {
        environment(\.cometChatGroupMemberLeadingView) { AnyView(content($0)) }
    }

    public func cometChatGroupMemberTitleView<V: View>(
        @ViewBuilder _ content: @escaping (ChatGroupMember) -> V
    ) -> some View {
        environment(\.cometChatGroupMemberTitleView) { AnyView(content($0)) }
    }

    /// Adds a line under the name. The scope chip stays.
    public func cometChatGroupMemberSubtitleView<V: View>(
        @ViewBuilder _ content: @escaping (ChatGroupMember) -> V
    ) -> some View {
        environment(\.cometChatGroupMemberSubtitleView) { AnyView(content($0)) }
    }

    /// **Replaces the scope chip** with your own trailing view, as v5's `set(trailView:)` does.
    public func cometChatGroupMemberTailView<V: View>(
        @ViewBuilder _ content: @escaping (ChatGroupMember) -> V
    ) -> some View {
        environment(\.cometChatGroupMemberTailView) { AnyView(content($0)) }
    }

    public func cometChatGroupMembersLoadingView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatGroupMembersLoadingView) { AnyView(content()) }
    }

    public func cometChatGroupMembersEmptyView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatGroupMembersEmptyView) { AnyView(content()) }
    }

    /// Receives the error, as Compose's `errorView` does — not a retry action.
    public func cometChatGroupMembersErrorView<V: View>(
        @ViewBuilder _ content: @escaping (GroupMembersError) -> V
    ) -> some View {
        environment(\.cometChatGroupMembersErrorView) { AnyView(content($0)) }
    }

    /// The navigation bar's trailing item — Compose's `overflowMenu`.
    public func cometChatGroupMembersOverflowMenu<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatGroupMembersOverflowMenu) { AnyView(content()) }
    }
}
