import SwiftUI
import CometChatCore

// The AI assistant chat history — a function of a `ChatHistoryUIState`, the sections and the
// published confirmation / toast. No SDK, no store, no network, so every state renders in the
// storybook (aiassistantchathistory/plan.md §4). It composes `CometChatListScaffold` with v5's
// chrome (plan D1): the system navigation bar with an inline "Chat History" (ENG-58000), an
// `xmark` close item, no search; under the bar, the New Chat row as a bar of its own; then the
// date-grouped list, which scrolls under both.

/// The pure AI assistant chat history. Behaviour is Android's (the View toolkit wins where the
/// two disagree); the look is iOS v5's.
///
/// ```swift
/// CometChatAIAssistantChatHistory(state: .content, sections: sections,
///                                 onCloseClick: { dismiss() },
///                                 onNewChatClick: { startChat() },
///                                 onItemClick: { open($0) })
/// ```
public struct CometChatAIAssistantChatHistory: View {

    // Data
    let state: ChatHistoryUIState
    let sections: [ChatHistorySection]
    // Style
    let style: CometChatAIAssistantChatHistoryStyle
    // Callbacks
    let onCloseClick: (() -> Void)?
    let onNewChatClick: (() -> Void)?
    let onItemClick: ((ChatHistoryEntry) -> Void)?
    let onItemLongClick: ((ChatHistoryEntry) -> Void)?
    let onDelete: ((ChatHistoryEntry) -> Void)?
    let onOptionSelected: ((ChatHistoryEntry, MenuOption) -> Void)?
    let onScrollToEnd: (() -> Void)?
    // The menu
    let options: ((ChatHistoryEntry) -> [MenuOption])?
    let addOptions: ((ChatHistoryEntry) -> [MenuOption])?
    // The confirmation and the toast
    let confirmation: ChatHistoryDeleteConfirmation?
    let onConfirmDelete: ((ChatHistoryDeleteConfirmation) -> Void)?
    let onDismissConfirmation: (() -> Void)?
    let toast: Binding<CometChatToastMessage?>
    // States
    let hideEmptyState: Bool
    let hideErrorState: Bool
    let loadingView: (() -> AnyView)?
    let emptyView: (() -> AnyView)?
    let errorView: (() -> AnyView)?

    /// - Parameters:
    ///   - state: which state renders — the store's `uiState`.
    ///   - sections: the rows under their date headers, newest first — the store's `sections`.
    ///   - onCloseClick: the bar's `xmark` (Compose `onCloseClick`). The item shows only when this
    ///     is set, and then replaces the back button — v5 shows one way out (V5 `:118-125`).
    ///   - onNewChatClick: the New Chat bar.
    ///   - onItemClick: a row was tapped.
    ///   - onItemLongClick: a row was long-pressed. **Set, it replaces the menu and the swipe
    ///     entirely** (H11).
    ///   - onDelete: the built-in Delete option — the connected layer asks the store to confirm.
    ///   - onOptionSelected: any option was chosen, built-in or the host's.
    ///   - onScrollToEnd: the user scrolled to within two rows of the end — the View toolkit's
    ///     page trigger (K `:544-566`, H14). Never on first layout.
    ///   - options: replaces the option list (Compose `options`).
    ///   - addOptions: appended after Delete (Compose `addOptions`).
    ///   - confirmation: the pending "Delete this conversation?"; `nil` shows none.
    ///   - toast: "Unable to delete conversation"; cleared when it goes.
    ///   - errorView: no retry closure — the View toolkit ships no retry (H17).
    public init(
        state: ChatHistoryUIState,
        sections: [ChatHistorySection] = [],
        style: CometChatAIAssistantChatHistoryStyle = .init(),
        onCloseClick: (() -> Void)? = nil,
        onNewChatClick: (() -> Void)? = nil,
        onItemClick: ((ChatHistoryEntry) -> Void)? = nil,
        onItemLongClick: ((ChatHistoryEntry) -> Void)? = nil,
        onDelete: ((ChatHistoryEntry) -> Void)? = nil,
        onOptionSelected: ((ChatHistoryEntry, MenuOption) -> Void)? = nil,
        onScrollToEnd: (() -> Void)? = nil,
        options: ((ChatHistoryEntry) -> [MenuOption])? = nil,
        addOptions: ((ChatHistoryEntry) -> [MenuOption])? = nil,
        confirmation: ChatHistoryDeleteConfirmation? = nil,
        onConfirmDelete: ((ChatHistoryDeleteConfirmation) -> Void)? = nil,
        onDismissConfirmation: (() -> Void)? = nil,
        toast: Binding<CometChatToastMessage?> = .constant(nil),
        hideEmptyState: Bool = false,
        hideErrorState: Bool = false,
        loadingView: (() -> AnyView)? = nil,
        emptyView: (() -> AnyView)? = nil,
        errorView: (() -> AnyView)? = nil
    ) {
        self.state = state; self.sections = sections; self.style = style
        self.onCloseClick = onCloseClick; self.onNewChatClick = onNewChatClick
        self.onItemClick = onItemClick; self.onItemLongClick = onItemLongClick
        self.onDelete = onDelete; self.onOptionSelected = onOptionSelected
        self.onScrollToEnd = onScrollToEnd
        self.options = options; self.addOptions = addOptions
        self.confirmation = confirmation; self.onConfirmDelete = onConfirmDelete
        self.onDismissConfirmation = onDismissConfirmation; self.toast = toast
        self.hideEmptyState = hideEmptyState; self.hideErrorState = hideErrorState
        self.loadingView = loadingView; self.emptyView = emptyView; self.errorView = errorView
    }

    @Environment(\.cometChatTheme) var theme
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.cometChatRenderPath) var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.calendar) private var calendar
    @Environment(\.cometChatHiddenAIAssistantChatHistoryElements) private var hiddenElements
    @Environment(\.cometChatAIAssistantChatHistoryNow) private var pinnedNow
    @Environment(\.cometChatAIAssistantChatHistoryLoadingView) private var envLoadingView
    @Environment(\.cometChatAIAssistantChatHistoryEmptyView) private var envEmptyView
    @Environment(\.cometChatAIAssistantChatHistoryErrorView) private var envErrorView

    /// Which near-end rows are on screen, and whether the user is scrolling — a reference held
    /// by `@State` and never observed, so scroll callbacks invalidate nothing (traps.md).
    @State private var paging = PagingTracker()

    // Hidden if the initialiser says so OR the environment does. Union, not override.
    var isEmptyStateHidden: Bool { hideEmptyState || hiddenElements.contains(.emptyState) }
    var isErrorStateHidden: Bool { hideErrorState || hiddenElements.contains(.errorState) }

    // An explicit initialiser argument wins over a modifier.
    var resolvedLoadingView: (() -> AnyView)? { loadingView ?? envLoadingView }
    var resolvedEmptyView: (() -> AnyView)? { emptyView ?? envEmptyView }
    var resolvedErrorView: (() -> AnyView)? { errorView ?? envErrorView }

    var resolved: ResolvedAIAssistantChatHistoryStyle {
        .init(style, theme: theme, colorScheme: colorScheme, renderPath: renderPath,
              reduceTransparency: reduceTransparency)
    }

    public var body: some View {
        let s = resolved
        CometChatListScaffold(
            title: CometChatStrings.chatHistoryTitle,
            state: scaffoldState,
            style: s.scaffold,
            hideSearchBox: true,
            selectionMode: .disabled,
            // v5's chrome: the system bar (plan D1, V5 `:160-169`), its title inline. A large
            // title in a detent sheet collapses as the list scrolls or the sheet changes detent,
            // and the title is gone (ENG-58000); presented lists take `.inline` (the scaffold).
            chrome: .navigationBar,
            titleDisplayMode: Self.titleDisplayMode,
            hideLoadingState: false,
            hideEmptyState: isEmptyStateHidden,
            hideErrorState: isErrorStateHidden,
            loadingView: resolvedLoadingView ?? { AnyView(AIAssistantChatHistoryShimmer(surface: s.shimmerSurface)) },
            emptyView: resolvedEmptyView ?? {
                AnyView(SavedMessagesStateView(icon: Image(.emptyState),
                                               title: CometChatStrings.noConversationHistoryTitle,
                                               subtitle: CometChatStrings.noConversationHistorySubtitle,
                                               style: s.emptyState))
            },
            // The scaffold's slot hands a retry closure; the View toolkit has no retry (H17).
            errorView: { _ in
                resolvedErrorView?() ?? AnyView(SavedMessagesStateView(
                    icon: Image(.errorState),
                    title: CometChatStrings.errorConversationsTitle,
                    subtitle: CometChatStrings.messageListErrorSubtitle,
                    style: s.errorState))
            }
        ) { _ in
            // ONE branch for the rows, so a delete animates inside the same list (traps.md).
            if state == .content {
                list(s)
            } else {
                EmptyView()
            }
        }
        // The New Chat row under the bar, in every state (plan §10): chrome the list scrolls
        // under (ENG-58000).
        .modifier(NewChatRowChrome(placement: Self.newChatPlacement(isMaterial: s.chromeBackgroundIsMaterial),
                                   fill: s.backgroundColor) {
            AIAssistantChatHistoryNewChatBar(style: s) { onNewChatClick?() }
        })
        .navigationBarBackButtonHidden(onCloseClick != nil)
        .toolbar { barItems(s) }
        .modifier(HeaderFill(color: s.chromeBackgroundIsMaterial ? nil : s.headerBackgroundColor))
        // On its own presenter, so Cancel is drawn in `textPrimary` and the screen keeps the
        // host's tint (`cometChatAlertTint`, ENG-57722).
        .background {
            Color.clear
                .alert(confirmation?.title ?? CometChatStrings.deleteConversationTitle,
                       isPresented: Binding(get: { confirmation != nil },
                                            set: { if !$0 { onDismissConfirmation?() } }),
                       presenting: confirmation) { presented in
                    // `presenting` hands the value to the actions, so the binding clearing first
                    // cannot lose it (traps.md).
                    Button(presented.cancelTitle, role: .cancel) { onDismissConfirmation?() }
                    Button(presented.confirmTitle, role: .destructive) { onConfirmDelete?(presented) }
                } message: { presented in
                    Text(presented.body)
                }
                .cometChatAlertTint()
        }
        .cometChatToast(toast)
    }

    /// The close item, and on the fallback path a styled title when the host restyles it — the
    /// system's inline title is the default and takes no per-screen font (plan §6.3).
    @ToolbarContentBuilder
    private func barItems(_ s: ResolvedAIAssistantChatHistoryStyle) -> some ToolbarContent {
        if let onCloseClick {
            ToolbarItem(placement: .topBarLeading) {
                Button(action: onCloseClick) {
                    s.closeIcon.foregroundStyle(s.closeIconTint)
                }
                .accessibilityLabel(CometChatStrings.a11yClose)
                .accessibilityIdentifier("cometchat.aiAssistantChatHistory.close")
            }
        }
        if !s.chromeBackgroundIsMaterial, style.chatHistoryHeaderTextColor != nil || s.headerTextFont != nil {
            ToolbarItem(placement: .principal) {
                Text(CometChatStrings.chatHistoryTitle)
                    .font(s.headerTextFont ?? theme.typography.heading4Bold)
                    .foregroundStyle(s.headerTextColor)
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }

    private func list(_ s: ResolvedAIAssistantChatHistoryStyle) -> some View {
        let now = pinnedNow ?? Date()
        let lastIDs = Set(sections.flatMap(\.entries).suffix(2).map(\.id))
        return List {
            ForEach(sections) { section in
                Section {
                    ForEach(section.entries) { entry in
                        row(entry, s)
                            .listRowInsets(EdgeInsets())
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                            .onAppear {
                                guard lastIDs.contains(entry.id) else { return }
                                paging.nearEnd.insert(entry.id)
                                if paging.isUserScrolling { onScrollToEnd?() }
                            }
                            .onDisappear { paging.nearEnd.remove(entry.id) }
                    }
                } header: {
                    AIAssistantChatHistoryDateHeader(
                        text: ChatHistoryMapper.headerText(for: section.day, now: now, calendar: calendar),
                        style: s, fill: s.dateSeparatorBackgroundColor)
                    .listRowInsets(EdgeInsets())
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        // A plain list pads its sections like a plain table; v5's sit flush (traps.md).
        .environment(\.defaultMinListRowHeight, 0)
        .environment(\.defaultMinListHeaderHeight, 0)
        .listSectionSpacing(0)
        .contentMargins(.top, 0, for: .scrollContent)
        .onScrollPhaseChange { _, phase in
            paging.isUserScrolling = phase != .idle
            if paging.isUserScrolling, !paging.nearEnd.isEmpty { onScrollToEnd?() }
        }
        .accessibilityIdentifier("cometchat.aiAssistantChatHistory.list")
    }

    @ViewBuilder
    private func row(_ entry: ChatHistoryEntry, _ s: ResolvedAIAssistantChatHistoryStyle) -> some View {
        let items = menuOptions(for: entry)
        Button { onItemClick?(entry) } label: {
            AIAssistantChatHistoryListItem(entry: entry, style: s)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("cometchat.aiAssistantChatHistory.row.\(entry.id)")
        .modifier(ChatHistoryRowActions(
            items: items, onLongClick: onItemLongClick.map { handler in { handler(entry) } },
            deleteIcon: s.deleteOptionIcon, deleteTint: s.deleteOptionIconTint,
            deleteTextColor: s.deleteOptionTextColor, deleteTextFont: s.deleteOptionTextFont,
            select: { select($0, on: entry) }))
    }

    /// The option list a long press or a swipe offers: `options` **replaces** Delete;
    /// `addOptions` **follows** it (C `:347-381`). Empty when `onItemLongClick` is set (H11).
    func menuOptions(for entry: ChatHistoryEntry) -> [MenuOption] {
        guard onItemLongClick == nil else { return [] }
        if let options { return options(entry) }
        return [Self.deleteOption] + (addOptions?(entry) ?? [])
    }

    /// The built-in Delete, then the host is told — the Delete routes through the confirmation.
    func select(_ option: MenuOption, on entry: ChatHistoryEntry) {
        if option.id == Self.deleteOptionID { onDelete?(entry) }
        onOptionSelected?(entry, option)
    }

    /// `UIKitConstants.ConversationOption.DELETE`.
    public static let deleteOptionID = "delete"
    static var deleteOption: MenuOption {
        MenuOption(id: deleteOptionID, title: CometChatStrings.optionDelete, systemImage: "trash", isDestructive: true)
    }

    /// `ChatHistoryUIState` onto the scaffold's, in one place. The copy is the state's identity and
    /// accessibility; the slots draw each state.
    var scaffoldState: ListScaffoldState {
        switch state {
        case .loading: .loading
        case .content: .content
        case .empty:
            .empty(EmptyContent(icon: "tray", title: CometChatStrings.noConversationHistoryTitle,
                                subtitle: CometChatStrings.noConversationHistorySubtitle))
        case .error: .error(message: CometChatStrings.messageListErrorSubtitle, retry: nil)
        }
    }

    /// The bar's title: inline, at every detent and however far the list has scrolled (ENG-58000).
    static var titleDisplayMode: NavigationBarItem.TitleDisplayMode { .inline }

    /// How the New Chat row is hosted. On Liquid Glass it is a **bar** (`safeAreaBar`): the top
    /// scroll edge effect reaches under it, so the rows fade beneath the row and the navigation bar
    /// as one surface. Elsewhere it is a plain inset over the screen's flat colour, which stops at
    /// the row's own edges and leaves the navigation bar's zone to the bar.
    enum NewChatPlacement: Equatable { case bar, inset }

    static func newChatPlacement(isMaterial: Bool) -> NewChatPlacement {
        guard isMaterial, #available(iOS 26.0, *) else { return .inset }
        return .bar
    }

    // Test seams — the scaffold's parameters cannot be read back off a built view.
    var scaffoldChromeForTesting: ListScaffoldChrome { .navigationBar }
    var titleDisplayModeForTesting: NavigationBarItem.TitleDisplayMode { Self.titleDisplayMode }
    var titleForTesting: String { CometChatStrings.chatHistoryTitle }
    var showsCloseItemForTesting: Bool { onCloseClick != nil }
}

/// Which near-end rows are visible and whether a scroll is under way — written from scroll
/// callbacks, read by them, drawn by nothing.
final class PagingTracker {
    var nearEnd: Set<MessageID> = []
    var isUserScrolling = false
}

/// The row's long press and trailing swipe: one option list for both (Conversations D7), or
/// the host's long-click handler alone (H11). `.contextMenu` claims the press, so the two are
/// exclusive — which is Android's rule here too.
private struct ChatHistoryRowActions: ViewModifier {
    let items: [MenuOption]
    let onLongClick: (() -> Void)?
    let deleteIcon: Image
    let deleteTint: Color
    let deleteTextColor: Color
    let deleteTextFont: Font
    let select: (MenuOption) -> Void

    func body(content: Content) -> some View {
        if let onLongClick {
            content.simultaneousGesture(LongPressGesture(minimumDuration: 0.4).onEnded { _ in onLongClick() })
        } else if items.isEmpty {
            content
        } else {
            content
                .contextMenu {
                    ForEach(items) { option in
                        Button(role: option.isDestructive ? .destructive : nil) { select(option) } label: {
                            label(option)
                        }
                    }
                }
                // v5's trailing swipe (V5 `:524-542`), no full swipe.
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    ForEach(items) { option in
                        Button { select(option) } label: {
                            if option.id == CometChatAIAssistantChatHistory.deleteOptionID {
                                Label { Text(option.title).font(deleteTextFont).foregroundStyle(deleteTextColor) }
                                      icon: { deleteIcon }
                            } else {
                                label(option)
                            }
                        }
                        .tint(option.id == CometChatAIAssistantChatHistory.deleteOptionID ? deleteTint : nil)
                    }
                }
        }
    }

    @ViewBuilder private func label(_ option: MenuOption) -> some View {
        if option.id == CometChatAIAssistantChatHistory.deleteOptionID {
            Label { Text(option.title) } icon: { deleteIcon }
        } else if let image = option.systemImage {
            Label(option.title, systemImage: image)
        } else {
            Text(option.title)
        }
    }
}

/// The New Chat row as chrome over the list (``CometChatAIAssistantChatHistory/NewChatPlacement``):
/// either way its height reaches the list as content inset, never a layout gap, so the rows scroll
/// under it.
private struct NewChatRowChrome<Row: View>: ViewModifier {
    let placement: CometChatAIAssistantChatHistory.NewChatPlacement
    /// The screen's colour, behind the row on the fallback path.
    let fill: Color
    @ViewBuilder let row: () -> Row

    func body(content: Content) -> some View {
        if placement == .bar, #available(iOS 26.0, *) {
            content
                // Nothing opaque of its own: the edge effect is its material.
                .safeAreaBar(edge: .top, spacing: 0) { row() }
                // SOFT, named rather than left to the system, as the search rail's.
                .scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            content.safeAreaInset(edge: .top, spacing: 0) {
                // Clipped to the row: a fill that ignored the safe area painted the bar's zone too.
                row().background(fill, ignoresSafeAreaEdges: [])
            }
        }
    }
}

/// The bar's fill on the fallback path, only when the host sets one.
private struct HeaderFill: ViewModifier {
    let color: Color?
    func body(content: Content) -> some View {
        if let color {
            content.toolbarBackground(color, for: .navigationBar).toolbarBackgroundVisibility(.visible, for: .navigationBar)
        } else {
            content
        }
    }
}

// MARK: - Previews

#Preview("Chat history — content") {
    NavigationStack {
        CometChatAIAssistantChatHistory(state: .content,
                                        sections: ChatHistoryMapper.sections(ChatHistoryEntry.samples),
                                        onCloseClick: {})
    }
    .environment(\.cometChatAIAssistantChatHistoryNow, ChatHistoryEntry.sampleNow)
}

#Preview("Chat history — loading, empty, error") {
    TabView {
        NavigationStack { CometChatAIAssistantChatHistory(state: .loading) }
            .tabItem { Text(verbatim: "Loading") }
        NavigationStack { CometChatAIAssistantChatHistory(state: .empty) }
            .tabItem { Text(verbatim: "Empty") }
        NavigationStack { CometChatAIAssistantChatHistory(state: .error(.unknown)) }
            .tabItem { Text(verbatim: "Error") }
    }
}
