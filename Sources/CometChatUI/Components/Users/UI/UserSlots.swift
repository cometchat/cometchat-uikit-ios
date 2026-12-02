import SwiftUI

// Modifier-based slot injection for the Users list — the same contract as
// ConversationSlots.swift, namespaced `cometChatUser*`. Read that file for the
// reasoning; the rules are identical:
//
//   · these ADD to the initialiser parameters and never replace them
//   · an explicit initialiser argument WINS over a modifier
//   · `itemView` replaces the whole row, so the region slots are not consulted

extension EnvironmentValues {
    @Entry public var cometChatUserItemView: ((ChatUser, Bool) -> AnyView)?
    @Entry public var cometChatUserLeadingView: ((ChatUser) -> AnyView)?
    @Entry public var cometChatUserTitleView: ((ChatUser) -> AnyView)?
    @Entry public var cometChatUserSubtitleView: ((ChatUser) -> AnyView)?
    @Entry public var cometChatUserTrailingView: ((ChatUser) -> AnyView)?
    @Entry public var cometChatUserLoadingView: (() -> AnyView)?
    @Entry public var cometChatUserEmptyView: (() -> AnyView)?
    @Entry public var cometChatUserErrorView: ((@escaping () -> Void) -> AnyView)?
}

extension View {

    /// Replaces the **entire row**. Receives the user and whether it is selected.
    public func cometChatUserItemView<V: View>(
        @ViewBuilder _ content: @escaping (_ user: ChatUser, _ isSelected: Bool) -> V
    ) -> some View {
        environment(\.cometChatUserItemView) { AnyView(content($0, $1)) }
    }

    /// Replaces the avatar + presence dot.
    public func cometChatUserLeadingView<V: View>(
        @ViewBuilder _ content: @escaping (ChatUser) -> V
    ) -> some View {
        environment(\.cometChatUserLeadingView) { AnyView(content($0)) }
    }

    public func cometChatUserTitleView<V: View>(
        @ViewBuilder _ content: @escaping (ChatUser) -> V
    ) -> some View {
        environment(\.cometChatUserTitleView) { AnyView(content($0)) }
    }

    /// Adds a line under the name. The stock row has none — Android's
    /// `DefaultSubtitleView` is empty — so this slot adds rather than replaces.
    public func cometChatUserSubtitleView<V: View>(
        @ViewBuilder _ content: @escaping (ChatUser) -> V
    ) -> some View {
        environment(\.cometChatUserSubtitleView) { AnyView(content($0)) }
    }

    /// Adds a trailing column. The stock row has none.
    public func cometChatUserTrailingView<V: View>(
        @ViewBuilder _ content: @escaping (ChatUser) -> V
    ) -> some View {
        environment(\.cometChatUserTrailingView) { AnyView(content($0)) }
    }

    public func cometChatUserLoadingView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatUserLoadingView) { AnyView(content()) }
    }

    public func cometChatUserEmptyView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatUserEmptyView) { AnyView(content()) }
    }

    /// `retry` re-runs the fetch — call it from your button.
    public func cometChatUserErrorView<V: View>(
        @ViewBuilder _ content: @escaping (_ retry: @escaping () -> Void) -> V
    ) -> some View {
        environment(\.cometChatUserErrorView) { retry in AnyView(content(retry)) }
    }
}
