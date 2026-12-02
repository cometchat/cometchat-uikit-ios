import SwiftUI
import CometChatCore

// The Saved Messages screen — a function of a `PinnedSavedListUIState`, the rows and the published
// confirmation / toast. No SDK, no store, no network, so all nineteen states render in the
// storybook (savedmessages/CometChatUI.md). It composes `CometChatListScaffold` with v5's chrome:
// a pushed screen, the system navigation bar, an inline "Saved Messages", no search, no
// selection, no refresh.

/// The pure Saved Messages screen. Behaviour is Android's (Kotlin wins); the look is iOS v5's.
///
/// ```swift
/// CometChatSavedMessages(state: .content, messages: rows,
///                        onMessageClick: { open($0) }, onUnsave: { ask($0) })
/// ```
public struct CometChatSavedMessages: View {

    // Data
    let state: PinnedSavedListUIState
    let messages: [SavedMessageItem]
    // Style
    let style: CometChatSavedMessagesStyle
    let textFormatters: [any CometChatTextFormatter]
    // Chrome
    let hideBackIcon: Bool
    // Callbacks
    let onBack: (() -> Void)?
    let onMessageClick: ((SavedMessageItem) -> Void)?
    let onUnsave: ((SavedMessageItem) -> Void)?
    // The confirmation and the toast
    let confirmation: PinSaveConfirmation?
    let onConfirmUnsave: ((PinSaveConfirmation) -> Void)?
    let onDismissConfirmation: (() -> Void)?
    let toast: Binding<CometChatToastMessage?>
    // States
    let hideLoadingState: Bool
    let hideEmptyState: Bool
    let hideErrorState: Bool
    let loadingView: (() -> AnyView)?
    let emptyView: (() -> AnyView)?
    let errorView: (() -> AnyView)?
    // Row slots
    let itemView: ((SavedMessageItem) -> AnyView)?
    let leadingView: ((SavedMessageItem) -> AnyView)?
    let titleView: ((SavedMessageItem) -> AnyView)?
    let subtitleView: ((SavedMessageItem) -> AnyView)?
    let trailingView: ((SavedMessageItem) -> AnyView)?

    /// - Parameters:
    ///   - state: which chrome renders — the store's `uiState`.
    ///   - messages: the rows, in order.
    ///   - textFormatters: the preview's chain; empty is none (the connected layer resolves the
    ///     mentions default).
    ///   - hideBackIcon: hides the chevron (shown by default, as both Android toolkits show it).
    ///   - onBack: the chevron; `nil` dismisses (SM-D14, §6.1 A14).
    ///   - onMessageClick: a row was tapped.
    ///   - onUnsave: the row's trailing swipe — the only unsave trigger; `nil` removes the swipe.
    ///   - confirmation: the pending "Unsave" alert; `nil` shows none.
    ///   - onConfirmUnsave / onDismissConfirmation: the alert's two ends.
    ///   - toast: the "Message unsaved" toast; cleared when it goes.
    ///   - errorView: no retry closure — Android ships no retry (SM-SV8).
    ///   - itemView: replaces the whole row; the four section slots are then not consulted.
    public init(
        state: PinnedSavedListUIState,
        messages: [SavedMessageItem] = [],
        style: CometChatSavedMessagesStyle = .init(),
        textFormatters: [any CometChatTextFormatter] = [],
        hideBackIcon: Bool = false,
        onBack: (() -> Void)? = nil,
        onMessageClick: ((SavedMessageItem) -> Void)? = nil,
        onUnsave: ((SavedMessageItem) -> Void)? = nil,
        confirmation: PinSaveConfirmation? = nil,
        onConfirmUnsave: ((PinSaveConfirmation) -> Void)? = nil,
        onDismissConfirmation: (() -> Void)? = nil,
        toast: Binding<CometChatToastMessage?> = .constant(nil),
        hideLoadingState: Bool = false,
        hideEmptyState: Bool = false,
        hideErrorState: Bool = false,
        loadingView: (() -> AnyView)? = nil,
        emptyView: (() -> AnyView)? = nil,
        errorView: (() -> AnyView)? = nil,
        itemView: ((SavedMessageItem) -> AnyView)? = nil,
        leadingView: ((SavedMessageItem) -> AnyView)? = nil,
        titleView: ((SavedMessageItem) -> AnyView)? = nil,
        subtitleView: ((SavedMessageItem) -> AnyView)? = nil,
        trailingView: ((SavedMessageItem) -> AnyView)? = nil
    ) {
        self.state = state; self.messages = messages; self.style = style
        self.textFormatters = textFormatters; self.hideBackIcon = hideBackIcon
        self.onBack = onBack; self.onMessageClick = onMessageClick; self.onUnsave = onUnsave
        self.confirmation = confirmation; self.onConfirmUnsave = onConfirmUnsave
        self.onDismissConfirmation = onDismissConfirmation; self.toast = toast
        self.hideLoadingState = hideLoadingState; self.hideEmptyState = hideEmptyState
        self.hideErrorState = hideErrorState
        self.loadingView = loadingView; self.emptyView = emptyView; self.errorView = errorView
        self.itemView = itemView; self.leadingView = leadingView; self.titleView = titleView
        self.subtitleView = subtitleView; self.trailingView = trailingView
    }

    @Environment(\.cometChatTheme) var theme
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.cometChatRenderPath) var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.cometChatHiddenSavedMessagesElements) private var hiddenElements
    /// Read here, inside the pushed screen — environment flows down (traps.md).
    @Environment(\.dismiss) private var dismiss

    @Environment(\.cometChatSavedMessageItemView) private var envItemView
    @Environment(\.cometChatSavedMessageLeadingView) private var envLeadingView
    @Environment(\.cometChatSavedMessageTitleView) private var envTitleView
    @Environment(\.cometChatSavedMessageSubtitleView) private var envSubtitleView
    @Environment(\.cometChatSavedMessageTrailingView) private var envTrailingView
    @Environment(\.cometChatSavedMessagesLoadingView) private var envLoadingView
    @Environment(\.cometChatSavedMessagesEmptyView) private var envEmptyView
    @Environment(\.cometChatSavedMessagesErrorView) private var envErrorView

    // Hidden if the initialiser says so OR the environment does. Union, not override.
    var isBackIconHidden: Bool     { hideBackIcon     || hiddenElements.contains(.backIcon) }
    var isLoadingStateHidden: Bool { hideLoadingState || hiddenElements.contains(.loadingState) }
    var isEmptyStateHidden: Bool   { hideEmptyState   || hiddenElements.contains(.emptyState) }
    var isErrorStateHidden: Bool   { hideErrorState   || hiddenElements.contains(.errorState) }

    // An explicit initialiser argument wins over a modifier.
    var resolvedItemView: ((SavedMessageItem) -> AnyView)?     { itemView ?? envItemView }
    var resolvedLeadingView: ((SavedMessageItem) -> AnyView)?  { leadingView ?? envLeadingView }
    var resolvedTitleView: ((SavedMessageItem) -> AnyView)?    { titleView ?? envTitleView }
    var resolvedSubtitleView: ((SavedMessageItem) -> AnyView)? { subtitleView ?? envSubtitleView }
    var resolvedTrailingView: ((SavedMessageItem) -> AnyView)? { trailingView ?? envTrailingView }
    var resolvedLoadingView: (() -> AnyView)? { loadingView ?? envLoadingView }
    var resolvedEmptyView: (() -> AnyView)?   { emptyView ?? envEmptyView }
    var resolvedErrorView: (() -> AnyView)?   { errorView ?? envErrorView }

    var resolved: ResolvedSavedMessagesStyle {
        .init(style, theme: theme, colorScheme: colorScheme, renderPath: renderPath,
              reduceTransparency: reduceTransparency)
    }

    public var body: some View {
        let s = resolved
        CometChatListScaffold(
            title: CometChatStrings.savedMessages,
            state: scaffoldState,
            style: s.scaffold,
            hideBackIcon: isBackIconHidden,
            // `onBack` if set, else dismiss (SM-D14, §6.1 A14) — Kotlin's dead chevron (SM-SV18)
            // is not copied.
            onBack: { if let onBack { onBack() } else { dismiss() } },
            backIcon: s.backIcon,
            backIconTint: s.backIconTint,
            hideSearchBox: true,
            selectionMode: .disabled,
            // v5's chrome: a pushed list screen with an inline title (plan §3; batch X2).
            chrome: .navigationBar,
            titleDisplayMode: .inline,
            hideLoadingState: isLoadingStateHidden,
            hideEmptyState: isEmptyStateHidden,
            hideErrorState: isErrorStateHidden,
            loadingView: resolvedLoadingView ?? {
                AnyView(SavedMessagesShimmer(style: s.scaffold.shimmer))
            },
            emptyView: resolvedEmptyView ?? {
                AnyView(SavedMessagesStateView(icon: s.emptyIcon, iconTint: s.emptyIconTint,
                                               title: CometChatStrings.noSavedMessages,
                                               subtitle: CometChatStrings.noSavedMessagesSubtitle,
                                               style: s.emptyState))
            },
            // The scaffold's slot hands a retry closure; Saved has no retry (SM-SV8), so it is ignored.
            errorView: { _ in
                resolvedErrorView?() ?? AnyView(SavedMessagesStateView(
                    icon: s.errorIcon, iconTint: s.errorIconTint,
                    title: CometChatStrings.errorConversationsTitle,
                    subtitle: CometChatStrings.somethingWentWrongPleaseTryAgain,
                    style: s.errorState))
            }
        ) { _ in
            // ONE branch for the rows: the optimistic removal animates and a rollback re-inserts
            // into the same list (traps.md — a branch per state destroys the subtree).
            if state == .content {
                list(s)
            } else {
                EmptyView()
            }
        }
        .toolbar { titleItem(s) }
        .cometChatPinSaveConfirmation(confirmation,
                                      onConfirm: { onConfirmUnsave?($0) },
                                      onDismiss: { onDismissConfirmation?() })
        .cometChatToast(toast)
    }

    /// The bar's title is the system's on Liquid Glass (tinted, never restyled); on the fallback
    /// path v5's title colour and font apply.
    @ToolbarContentBuilder
    private func titleItem(_ s: ResolvedSavedMessagesStyle) -> some ToolbarContent {
        if !s.chromeBackgroundIsMaterial {
            ToolbarItem(placement: .principal) {
                Text(CometChatStrings.savedMessages)
                    .font(s.titleFont)
                    .foregroundStyle(s.titleColor)
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }

    private func list(_ s: ResolvedSavedMessagesStyle) -> some View {
        // `List`, not ScrollView + LazyVStack: `.swipeActions` is a List-only modifier.
        List {
            ForEach(messages) { item in
                row(item, s)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)                                 // V5SM :99
                    .listRowBackground(Color.clear)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
    }

    @ViewBuilder
    private func row(_ item: SavedMessageItem, _ s: ResolvedSavedMessagesStyle) -> some View {
        if let resolvedItemView {
            resolvedItemView(item)
                .contentShape(.rect)
                .onTapGesture { onMessageClick?(item) }
                .modifier(SavedMessageUnsaveSwipe(item: item, onUnsave: onUnsave, icon: s.unsaveIcon,
                                                  tint: s.unsaveActionBackgroundColor))
        } else {
            SavedMessageListItem(
                item: item, sparseStyle: style.itemStyle ?? .init(), resolved: s.item,
                textFormatters: textFormatters, dateText: nil,
                onTap: { onMessageClick?(item) }, onUnsave: onUnsave,
                unsaveIcon: s.unsaveIcon, unsaveTint: s.unsaveActionBackgroundColor,
                leadingView: resolvedLeadingView, titleView: resolvedTitleView,
                subtitleView: resolvedSubtitleView, trailingView: resolvedTrailingView)
        }
    }

    /// `PinnedSavedListUIState` onto the scaffold's, in one place (CometChatUI.md §1.3). The copy
    /// is the state's identity and accessibility; the slots draw each state.
    var scaffoldState: ListScaffoldState {
        switch state {
        case .loading: .loading
        case .content: .content
        case .empty:
            .empty(EmptyContent(icon: "bookmark", title: CometChatStrings.noSavedMessages,
                                subtitle: CometChatStrings.noSavedMessagesSubtitle))
        case .error: .error(message: CometChatStrings.somethingWentWrongPleaseTryAgain, retry: nil)
        }
    }

    // Test seams — the scaffold's parameters cannot be read back off a built view.
    var scaffoldChromeForTesting: ListScaffoldChrome { .navigationBar }
    var titleDisplayModeForTesting: NavigationBarItem.TitleDisplayMode { .inline }
    var hidesSearchForTesting: Bool { true }
    var selectionModeForTesting: SelectionMode { .disabled }
    var titleForTesting: String { CometChatStrings.savedMessages }
}

// MARK: - Previews

#Preview("Saved Messages — content") {
    NavigationStack {
        CometChatSavedMessages(state: .content, messages: SavedMessageItem.samples, onUnsave: { _ in })
    }
    .environment(\.cometChatSavedMessagesNow, SavedMessageItem.sampleNow)
}

#Preview("Saved Messages — loading, empty, error") {
    TabView {
        NavigationStack { CometChatSavedMessages(state: .loading) }
            .tabItem { Text(verbatim: "Loading") }
        NavigationStack { CometChatSavedMessages(state: .empty) }
            .tabItem { Text(verbatim: "Empty") }
        NavigationStack { CometChatSavedMessages(state: .error(.unknown)) }
            .tabItem { Text(verbatim: "Error") }
    }
}
