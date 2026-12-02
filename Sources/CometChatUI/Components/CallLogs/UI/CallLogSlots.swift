import SwiftUI

// Modifier-based slot injection for the call log — the same contract as GroupSlots.swift,
// namespaced `cometChatCallLog*` (a row's parts) and `cometChatCallLogs*` (the screen's):
//
//   · these ADD to the initialiser parameters and never replace them
//   · an explicit initialiser argument WINS over a modifier
//   · `listItemView` replaces the whole row, so the region and icon slots are not consulted

extension EnvironmentValues {
    @Entry public var cometChatCallLogListItemView: ((ChatCallLog) -> AnyView)?
    @Entry public var cometChatCallLogLeadingView: ((ChatCallLog) -> AnyView)?
    @Entry public var cometChatCallLogTitleView: ((ChatCallLog) -> AnyView)?
    @Entry public var cometChatCallLogSubtitleView: ((ChatCallLog) -> AnyView)?
    @Entry public var cometChatCallLogTrailingView: ((ChatCallLog) -> AnyView)?
    @Entry public var cometChatCallLogIncomingCallIcon: (() -> AnyView)?
    @Entry public var cometChatCallLogOutgoingCallIcon: (() -> AnyView)?
    @Entry public var cometChatCallLogMissedCallIcon: (() -> AnyView)?
    @Entry public var cometChatCallLogAudioCallIcon: (() -> AnyView)?
    @Entry public var cometChatCallLogVideoCallIcon: (() -> AnyView)?
    @Entry public var cometChatCallLogsLoadingView: (() -> AnyView)?
    @Entry public var cometChatCallLogsEmptyView: (() -> AnyView)?
    @Entry public var cometChatCallLogsErrorView: ((@escaping () -> Void) -> AnyView)?
    @Entry public var cometChatCallLogsOverflowMenu: (() -> AnyView)?
}

extension View {

    /// Replaces the **entire row** — Compose's `listItemView`.
    public func cometChatCallLogListItemView<V: View>(
        @ViewBuilder _ content: @escaping (ChatCallLog) -> V
    ) -> some View {
        environment(\.cometChatCallLogListItemView) { AnyView(content($0)) }
    }

    /// Replaces the avatar.
    public func cometChatCallLogLeadingView<V: View>(
        @ViewBuilder _ content: @escaping (ChatCallLog) -> V
    ) -> some View {
        environment(\.cometChatCallLogLeadingView) { AnyView(content($0)) }
    }

    /// Replaces the name.
    public func cometChatCallLogTitleView<V: View>(
        @ViewBuilder _ content: @escaping (ChatCallLog) -> V
    ) -> some View {
        environment(\.cometChatCallLogTitleView) { AnyView(content($0)) }
    }

    /// Replaces the direction icon and the date.
    public func cometChatCallLogSubtitleView<V: View>(
        @ViewBuilder _ content: @escaping (ChatCallLog) -> V
    ) -> some View {
        environment(\.cometChatCallLogSubtitleView) { AnyView(content($0)) }
    }

    /// Replaces the call-back button, on every row — a group log's too.
    public func cometChatCallLogTrailingView<V: View>(
        @ViewBuilder _ content: @escaping (ChatCallLog) -> V
    ) -> some View {
        environment(\.cometChatCallLogTrailingView) { AnyView(content($0)) }
    }

    /// The 16-pt icon beside the date on an incoming call.
    public func cometChatCallLogIncomingCallIcon<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatCallLogIncomingCallIcon) { AnyView(content()) }
    }

    /// The 16-pt icon beside the date on an outgoing call.
    public func cometChatCallLogOutgoingCallIcon<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatCallLogOutgoingCallIcon) { AnyView(content()) }
    }

    /// The 16-pt icon beside the date on a missed call.
    public func cometChatCallLogMissedCallIcon<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatCallLogMissedCallIcon) { AnyView(content()) }
    }

    /// The call-back glyph on a voice call.
    public func cometChatCallLogAudioCallIcon<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatCallLogAudioCallIcon) { AnyView(content()) }
    }

    /// The call-back glyph on a video call.
    public func cometChatCallLogVideoCallIcon<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatCallLogVideoCallIcon) { AnyView(content()) }
    }

    public func cometChatCallLogsLoadingView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatCallLogsLoadingView) { AnyView(content()) }
    }

    public func cometChatCallLogsEmptyView<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatCallLogsEmptyView) { AnyView(content()) }
    }

    /// `retry` reloads the list — call it from your button.
    public func cometChatCallLogsErrorView<V: View>(
        @ViewBuilder _ content: @escaping (_ retry: @escaping () -> Void) -> V
    ) -> some View {
        environment(\.cometChatCallLogsErrorView) { retry in AnyView(content(retry)) }
    }

    /// The navigation bar's trailing item — Compose's `overflowMenu`.
    public func cometChatCallLogsOverflowMenu<V: View>(
        @ViewBuilder _ content: @escaping () -> V
    ) -> some View {
        environment(\.cometChatCallLogsOverflowMenu) { AnyView(content()) }
    }
}
