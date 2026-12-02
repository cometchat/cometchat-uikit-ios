import SwiftUI

// Modifier-based slot injection — the idiomatic SwiftUI surface (plan §15.3).
//
// The initialiser takes `AnyView`-returning closures because eight generic slot
// parameters would be unusable. That erasure is free at runtime (measured: 0.000
// ms/s hitch, master PRE-2c) but NOT free at the call site:
//
//     CometChatConversations(itemView: { AnyView(MyRow($0)) })   // not how SwiftUI reads
//
// These modifiers give the `@ViewBuilder` form instead:
//
//     CometChatConversations()
//         .cometChatConversationItemView { conversation, isSelected in MyRow(conversation) }
//
// They **add to** the initialiser parameters and never replace them: those
// parameters are what the UIKit wrapper and the Objective-C façade are built on
// (§15.5). Deleting them "to tidy the API" would silently remove UIKit's entire
// override surface while every SwiftUI call site still compiled.
//
// Precedence: an explicit initialiser argument WINS over a modifier. The nearer,
// more specific declaration should be the one that takes effect.

extension EnvironmentValues {
    @Entry public var cometChatConversationItemView: ((ChatConversation, Bool) -> AnyView)?
    @Entry public var cometChatConversationLeadingView: ((ChatConversation) -> AnyView)?
    @Entry public var cometChatConversationTitleView: ((ChatConversation) -> AnyView)?
    @Entry public var cometChatConversationSubtitleView: ((ChatConversation) -> AnyView)?
    @Entry public var cometChatConversationTrailingView: ((ChatConversation) -> AnyView)?
    @Entry public var cometChatConversationLoadingView: (() -> AnyView)?
    @Entry public var cometChatConversationEmptyView: (() -> AnyView)?
    @Entry public var cometChatConversationErrorView: ((@escaping () -> Void) -> AnyView)?
}

extension View {

    /// Replaces the **entire row**. The leading/title/subtitle/trailing slots are
    /// then never consulted — they describe regions of *our* row, and there is no
    /// row of ours left (§15.1).
    public func cometChatConversationItemView<V: View>(
        @ViewBuilder _ content: @escaping (_ conversation: ChatConversation, _ isSelected: Bool) -> V
    ) -> some View {
        environment(\.cometChatConversationItemView) { AnyView(content($0, $1)) }
    }

    /// Replaces the avatar + presence/group badge.
    public func cometChatConversationLeadingView<V: View>(
        @ViewBuilder _ content: @escaping (ChatConversation) -> V
    ) -> some View {
        environment(\.cometChatConversationLeadingView) { AnyView(content($0)) }
    }

    public func cometChatConversationTitleView<V: View>(
        @ViewBuilder _ content: @escaping (ChatConversation) -> V
    ) -> some View {
        environment(\.cometChatConversationTitleView) { AnyView(content($0)) }
    }

    /// Replaces the preview line — type glyph, sender prefix and message text.
    public func cometChatConversationSubtitleView<V: View>(
        @ViewBuilder _ content: @escaping (ChatConversation) -> V
    ) -> some View {
        environment(\.cometChatConversationSubtitleView) { AnyView(content($0)) }
    }

    /// Replaces the date + unread badge + receipt column.
    public func cometChatConversationTrailingView<V: View>(
        @ViewBuilder _ content: @escaping (ChatConversation) -> V
    ) -> some View {
        environment(\.cometChatConversationTrailingView) { AnyView(content($0)) }
    }

    public func cometChatConversationLoadingView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatConversationLoadingView) { AnyView(content()) }
    }

    public func cometChatConversationEmptyView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatConversationEmptyView) { AnyView(content()) }
    }

    /// `retry` re-runs the fetch — call it from your button.
    public func cometChatConversationErrorView<V: View>(
        @ViewBuilder _ content: @escaping (_ retry: @escaping () -> Void) -> V
    ) -> some View {
        environment(\.cometChatConversationErrorView) { retry in AnyView(content(retry)) }
    }
}
