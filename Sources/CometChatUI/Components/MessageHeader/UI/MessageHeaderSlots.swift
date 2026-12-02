import SwiftUI

// Modifier-based slot injection for the message header — the same contract as
// UserSlots.swift, namespaced `cometChatMessageHeader*`:
//
//   · these ADD to the initialiser parameters and never replace them
//   · an explicit initialiser argument WINS over a modifier
//   · `itemView` replaces the bar's content, so the region slots are not consulted
//
// Every slot takes Compose's `(User?, Group?)` shape, over the Kit's value types —
// the pure layer never sees the SDK.

public typealias MessageHeaderSlot = (ChatUser?, ChatGroup?) -> AnyView

extension EnvironmentValues {
    @Entry public var cometChatMessageHeaderLeadingView: MessageHeaderSlot?
    @Entry public var cometChatMessageHeaderTitleView: MessageHeaderSlot?
    @Entry public var cometChatMessageHeaderSubtitleView: MessageHeaderSlot?
    @Entry public var cometChatMessageHeaderTrailingView: MessageHeaderSlot?
    @Entry public var cometChatMessageHeaderAuxiliaryView: MessageHeaderSlot?
    @Entry public var cometChatMessageHeaderItemView: MessageHeaderSlot?
    /// The "now" relative dates are written against; `nil` means the clock. The
    /// gallery and snapshot tests pin it, so "Last seen 17 minutes ago" reads the
    /// same on every run.
    @Entry public var cometChatReferenceDate: Date?
}

extension View {
    /// Replaces the avatar and its badge.
    public func cometChatMessageHeaderLeadingView<V: View>(
        @ViewBuilder _ content: @escaping (ChatUser?, ChatGroup?) -> V) -> some View {
        environment(\.cometChatMessageHeaderLeadingView) { AnyView(content($0, $1)) }
    }
    public func cometChatMessageHeaderTitleView<V: View>(
        @ViewBuilder _ content: @escaping (ChatUser?, ChatGroup?) -> V) -> some View {
        environment(\.cometChatMessageHeaderTitleView) { AnyView(content($0, $1)) }
    }
    /// Replaces the presence / last-seen / member-count / typing line.
    public func cometChatMessageHeaderSubtitleView<V: View>(
        @ViewBuilder _ content: @escaping (ChatUser?, ChatGroup?) -> V) -> some View {
        environment(\.cometChatMessageHeaderSubtitleView) { AnyView(content($0, $1)) }
    }
    /// Adds a trailing view. The stock header has none.
    public func cometChatMessageHeaderTrailingView<V: View>(
        @ViewBuilder _ content: @escaping (ChatUser?, ChatGroup?) -> V) -> some View {
        environment(\.cometChatMessageHeaderTrailingView) { AnyView(content($0, $1)) }
    }
    /// Replaces the call and AI buttons together, as Compose's `auxiliaryView` does.
    public func cometChatMessageHeaderAuxiliaryView<V: View>(
        @ViewBuilder _ content: @escaping (ChatUser?, ChatGroup?) -> V) -> some View {
        environment(\.cometChatMessageHeaderAuxiliaryView) { AnyView(content($0, $1)) }
    }
    /// Replaces the bar's whole content; the bar's background stays.
    public func cometChatMessageHeaderItemView<V: View>(
        @ViewBuilder _ content: @escaping (ChatUser?, ChatGroup?) -> V) -> some View {
        environment(\.cometChatMessageHeaderItemView) { AnyView(content($0, $1)) }
    }
    public func cometChatReferenceDate(_ date: Date?) -> some View {
        environment(\.cometChatReferenceDate, date)
    }
}
