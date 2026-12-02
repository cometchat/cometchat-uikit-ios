import SwiftUI
import CometChatCore

/// **A conversation's pinned messages** — the pure SwiftUI layer (L1): it draws a
/// ``PinnedSavedListUIState`` and its rows, and reports what the user did. It holds no SDK type and
/// fetches nothing; `CometChatSwiftUI.CometChatPinnedMessages` feeds it from the store.
///
/// Behaviour is Android's Kotlin View toolkit (`chatuikit-kotlin/…/pinnedmessages/`, ff3d94b42)
/// with rulings D1–D14 of `plans/ios-uikit-v6-pinnedmessages/plan.md`; the look is iOS v5's. The
/// inputs follow `CometChatSavedMessages`, its sibling — the state and the rows side by side, and
/// the confirmation and the toast presented here.
///
/// * Each row is the standalone ``CometChatMessageBubble`` on the leading side, under "name • date"
///   (`PinnedMessageRow`).
/// * A tap anywhere on a row is `onMessageClick` — the host jumps to the message (D7).
/// * A long press opens the row's options — Info, Copy, Translate, Unpin, Delete as the store allows
///   (D4); a trailing swipe offers Unpin when it is allowed (D6). Both report through
///   `onOptionSelected`; the store asks before Unpin and Delete.
/// * Pull to refresh and Retry (D13, D3); v5's shimmer while loading (D2).
public struct CometChatPinnedMessages: View {
    let state: PinnedSavedListUIState
    let messages: [ChatMessage]
    let currentUserID: String?
    let style: CometChatPinnedMessagesStyle
    let bubbleFactories: [any BubbleFactory]
    let dateTimeFormatter: (any CometChatDateTimeFormatter)?
    let title: String
    let hideToolbar: Bool
    let hideBackIcon: Bool
    let loadingView: (() -> AnyView)?
    let emptyView: (() -> AnyView)?
    let errorView: ((@escaping () -> Void) -> AnyView)?
    let options: (ChatMessage) -> [MessageOption]
    let canUnpin: (ChatMessage) -> Bool
    let onMessageClick: ((ChatMessage) -> Void)?
    let onOptionSelected: ((ChatMessage, MessageOptionID) -> Void)?
    let confirmation: PinSaveConfirmation?
    let onConfirmUnpin: ((PinSaveConfirmation) -> Void)?
    let onDismissConfirmation: (() -> Void)?
    let deleteConfirmation: PinnedMessageDeleteConfirmation?
    let onConfirmDelete: ((PinnedMessageDeleteConfirmation) -> Void)?
    let onDismissDeleteConfirmation: (() -> Void)?
    let toast: Binding<CometChatToastMessage?>
    let onBack: (() -> Void)?
    let onRetry: (() -> Void)?
    let onRefresh: (@Sendable () async -> Void)?

    /// - Parameters:
    ///   - state: the screen state — the store's `uiState`.
    ///   - messages: the rows, newest pin first — the store's `messages`.
    ///   - currentUserID: the logged-in user's uid — an own row is "You", in the outgoing colours.
    ///   - bubbleFactories: the integrator's bubbles, over the built-in ones, as the message list.
    ///   - dateTimeFormatter: its `otherDays` replaces the header's date; its `time` the bubble's.
    ///   - options: a row's long-press options — the store's `options(for:destructiveColor:)`.
    ///   - canUnpin: whether a row offers the Unpin swipe — the store's `canUnpin(_:)`.
    ///   - onOptionSelected: an option was chosen, from the menu or the swipe (`.unpin`).
    ///   - confirmation: the pending Unpin confirmation, presented as v5's alert.
    ///   - deleteConfirmation: the pending Delete confirmation.
    ///   - onRefresh: pull to refresh; `nil` turns it off.
    public init(state: PinnedSavedListUIState,
                messages: [ChatMessage] = [],
                currentUserID: String?,
                style: CometChatPinnedMessagesStyle = .init(),
                bubbleFactories: [any BubbleFactory] = [],
                dateTimeFormatter: (any CometChatDateTimeFormatter)? = nil,
                title: String = CometChatStrings.pinnedMessagesTitle,
                hideToolbar: Bool = false,
                hideBackIcon: Bool = false,
                loadingView: (() -> AnyView)? = nil,
                emptyView: (() -> AnyView)? = nil,
                errorView: ((@escaping () -> Void) -> AnyView)? = nil,
                options: @escaping (ChatMessage) -> [MessageOption] = { _ in [] },
                canUnpin: @escaping (ChatMessage) -> Bool = { _ in false },
                onMessageClick: ((ChatMessage) -> Void)? = nil,
                onOptionSelected: ((ChatMessage, MessageOptionID) -> Void)? = nil,
                confirmation: PinSaveConfirmation? = nil,
                onConfirmUnpin: ((PinSaveConfirmation) -> Void)? = nil,
                onDismissConfirmation: (() -> Void)? = nil,
                deleteConfirmation: PinnedMessageDeleteConfirmation? = nil,
                onConfirmDelete: ((PinnedMessageDeleteConfirmation) -> Void)? = nil,
                onDismissDeleteConfirmation: (() -> Void)? = nil,
                toast: Binding<CometChatToastMessage?> = .constant(nil),
                onBack: (() -> Void)? = nil,
                onRetry: (() -> Void)? = nil,
                onRefresh: (@Sendable () async -> Void)? = nil) {
        self.state = state; self.messages = messages; self.currentUserID = currentUserID; self.style = style
        self.bubbleFactories = bubbleFactories; self.dateTimeFormatter = dateTimeFormatter
        self.title = title; self.hideToolbar = hideToolbar; self.hideBackIcon = hideBackIcon
        self.loadingView = loadingView; self.emptyView = emptyView; self.errorView = errorView
        self.options = options; self.canUnpin = canUnpin
        self.onMessageClick = onMessageClick; self.onOptionSelected = onOptionSelected
        self.confirmation = confirmation; self.onConfirmUnpin = onConfirmUnpin
        self.onDismissConfirmation = onDismissConfirmation
        self.deleteConfirmation = deleteConfirmation; self.onConfirmDelete = onConfirmDelete
        self.onDismissDeleteConfirmation = onDismissDeleteConfirmation
        self.toast = toast
        self.onBack = onBack; self.onRetry = onRetry; self.onRefresh = onRefresh
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var resolved: ResolvedPinnedMessagesStyle {
        ResolvedPinnedMessagesStyle(style, theme: theme, colorScheme: colorScheme, renderPath: renderPath,
                                    reduceTransparency: reduceTransparency)
    }

    var scaffoldState: ListScaffoldState {
        switch state {
        case .loading: .loading
        case .empty: .empty(EmptyContent(icon: "pin", title: CometChatStrings.noPinnedMessages,
                                         subtitle: CometChatStrings.noPinnedMessagesSubtitle))
        case .error(let e): .error(message: e.message, retry: onRetry)
        case .content: messages.isEmpty ? .empty(EmptyContent(icon: "pin", title: CometChatStrings.noPinnedMessages,
                                                                subtitle: CometChatStrings.noPinnedMessagesSubtitle))
                                        : .content
        }
    }

    public var body: some View {
        let s = resolved
        CometChatListScaffold(
            title: title,
            state: scaffoldState,
            style: s.scaffold,
            hideToolbar: hideToolbar,
            hideBackIcon: hideBackIcon,
            onBack: onBack,
            onRefresh: onRefresh,
            hideSearchBox: true,
            // v5's chrome: the system bar with an inline title (`prefersLargeTitles = false`).
            chrome: .navigationBar,
            titleDisplayMode: .inline,
            loadingView: loadingView ?? { AnyView(PinnedMessagesShimmer(surface: s.shimmerSurface)) },
            emptyView: emptyView ?? {
                AnyView(GroupsStateView(title: CometChatStrings.noPinnedMessages,
                                        subtitle: CometChatStrings.noPinnedMessagesSubtitle,
                                        style: s.emptyState))
            },
            errorView: errorView ?? { retry in
                AnyView(GroupsStateView(title: CometChatStrings.errorConversationsTitle,
                                        subtitle: CometChatStrings.somethingWentWrongPleaseTryAgain,
                                        style: s.errorState, retry: (s.retry, retry)))
            }
        ) { _ in
            list(s)
        }
        .environment(\.cometChatLoggedInUserID, currentUserID)
        .cometChatPinSaveConfirmation(confirmation,
                                      onConfirm: { onConfirmUnpin?($0) },
                                      onDismiss: { onDismissConfirmation?() })
        .modifier(PinnedDeleteAlert(confirmation: deleteConfirmation,
                                    onConfirm: { onConfirmDelete?($0) },
                                    onDismiss: { onDismissDeleteConfirmation?() }))
        .cometChatToast(toast)
        .accessibilityIdentifier("cometchat.pinnedMessages")
    }

    private func list(_ s: ResolvedPinnedMessagesStyle) -> some View {
        let map = BubbleFactoryMap(custom: bubbleFactories)
        // `List`: `.swipeActions` is a List-only modifier, and it reuses rows.
        return List {
            ForEach(messages) { message in
                PinnedMessageRow(message: message, currentUserID: currentUserID,
                                 factory: map.isCustom(message) ? map.factory(for: message) : nil,
                                 style: s,
                                 dateText: PinnedMessagesText.date(message.sentAt, formatter: dateTimeFormatter),
                                 timeText: timeText(for:))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture { onMessageClick?(message) }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("cometchat.pinnedMessages.row.\(message.id)")
                    .modifier(PinnedRowMenu(options: options(message),
                                            onSelect: { onOptionSelected?(message, $0) }))
                    .modifier(PinnedRowSwipe(enabled: canUnpin(message), tint: s.unpinActionBackgroundColor,
                                             onUnpin: { onOptionSelected?(message, .unpin) }))
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
    }

    /// The bubble's time — the integrator's `time` answer, else the device's 12 / 24-hour time,
    /// as the message list's default.
    func timeText(for message: ChatMessage) -> String {
        dateTimeFormatter?.time(message.sentAt) ?? CometChatMessageList.deviceTimeText(message.sentAt)
    }
}

/// The long-press menu: the row's options, Delete destructive (KA `:298-323`).
private struct PinnedRowMenu: ViewModifier {
    let options: [MessageOption]
    let onSelect: (MessageOptionID) -> Void

    func body(content: Content) -> some View {
        if options.isEmpty {
            content
        } else {
            content.contextMenu {
                ForEach(options, id: \.id) { option in
                    Button(role: option.id == .delete ? .destructive : nil) {
                        onSelect(option.id)
                    } label: {
                        switch option.icon {
                        case .system(let name)?: Label(option.title, systemImage: name)
                        case .asset(let asset)?: Label { Text(option.title) } icon: { Image(asset) }
                        case nil: Text(option.title)
                        }
                    }
                    .accessibilityIdentifier("cometchat.pinnedMessages.option.\(option.id.rawValue)")
                }
            }
        }
    }
}

/// v5's trailing swipe: one "Unpin message" action in the error colour, which asks first
/// (`CometChatPinnedMessages.swift`:645-663; ruling D6). Not attached when Unpin is not offered —
/// an empty set of swipe actions leaves the list tracking a swipe that reveals nothing.
private struct PinnedRowSwipe: ViewModifier {
    let enabled: Bool
    let tint: Color
    let onUnpin: () -> Void

    func body(content: Content) -> some View {
        if enabled {
            content.swipeActions(edge: .trailing, allowsFullSwipe: false) {
                Button(action: onUnpin) {
                    Label(CometChatStrings.unpinMessage, systemImage: "pin.slash")
                }
                .tint(tint)
                .accessibilityIdentifier("cometchat.pinnedMessages.swipe.unpin")
            }
        } else {
            content
        }
    }
}

/// The delete confirmation as a system alert, Delete destructive — the message list's look.
private struct PinnedDeleteAlert: ViewModifier {
    let confirmation: PinnedMessageDeleteConfirmation?
    let onConfirm: (PinnedMessageDeleteConfirmation) -> Void
    let onDismiss: () -> Void
    /// The confirmation on screen, kept while the alert animates away.
    @State private var shown: PinnedMessageDeleteConfirmation?

    func body(content: Content) -> some View {
        content
            // On its own presenter, so Cancel is drawn in `textPrimary` and the screen keeps the
            // host's tint (`cometChatAlertTint`, ENG-57722).
            .background {
                Color.clear
                    .alert(shown?.title ?? "",
                           isPresented: Binding(get: { confirmation != nil }, set: { if !$0 { onDismiss() } })) {
                        Button(shown?.cancelTitle ?? "", role: .cancel) {}
                            .accessibilityIdentifier("cometchat.deleteConfirmation.cancel")
                        Button(shown?.confirmTitle ?? "", role: .destructive) { if let shown { onConfirm(shown) } }
                            .accessibilityIdentifier("cometchat.deleteConfirmation.confirm")
                    } message: {
                        Text(shown?.body ?? "")
                    }
                    .cometChatAlertTint()
            }
            .onChange(of: confirmation, initial: true) { _, new in if let new { shown = new } }
    }
}
