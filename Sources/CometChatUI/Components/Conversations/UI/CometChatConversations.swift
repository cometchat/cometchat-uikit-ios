import SwiftUI

// The component. Composes CometChatListScaffold and maps its data state
// onto the scaffold's presentation state — no shell of its own.

public struct CometChatConversations: View {

    // Data
    let state: ConversationsState
    let selection: Set<String>
    // Style
    let style: CometChatConversationsStyle
    // Toolbar
    let title: String?
    let hideToolbar: Bool
    // Search
    let hideSearchBox: Bool
    let searchText: String
    let searchPlaceholderText: String?
    let hideSearchEndIcon: Bool
    let hideBackIcon: Bool
    let hideDeleteOption: Bool
    /// Hides the Pin / Unpin affordance — Compose's `hidePinOption` (C:131). The item is also
    /// absent when the app's pin feature is off or the row carries an administrator's pin, both
    /// of which the connected layer answers.
    let hidePinOption: Bool
    /// Whether the app may pin at all — the SDK's `isPinConversationEnabled()`, read at render
    /// time by the connected component because it is false until app settings arrive.
    let isPinEnabled: Bool
    // Selection
    let selectionMode: SelectionMode
    // Visibility — `hide*` convention kept for Android parity (master §5.2)
    let hideUserStatus: Bool
    let hideGroupType: Bool
    let hideReceipts: Bool
    let hideSeparator: Bool
    let hideLoadingState: Bool
    let hideEmptyState: Bool
    let hideErrorState: Bool
    // Formatting
    /// Android's pair, both of them (G16). `dateFormat` wins outright when set
    /// (`CometChatConversations.kt:104`); otherwise the nine buckets of
    /// ``CometChatDateTimeFormatter`` are asked, and the Kit's relative default is the last
    /// resort. v6 had one `(Date) -> String` closure, which could not express "format other
    /// days like this but leave today alone".
    let dateFormat: DateFormatter?
    let dateTimeFormatter: (any CometChatDateTimeFormatter)?
    /// The formatter chain the preview line runs — Compose's `textFormatters`, which defaults
    /// to a `CometChatMentionsFormatter` on both Android toolkits, so `<@uid:…>` tokens read
    /// as names (G20).
    ///
    /// Kept for Android's surface; this pure view cannot run it. A formatter reads the SDK
    /// message, which L1 never sees, so the chain runs where the row is mapped —
    /// `ConversationsStore.textFormatters`, which the connected component sets from its own
    /// parameter — and each row's `LastMessagePreview.formattedText` arrives already formatted.
    /// The row styles the mention runs it carries (ENG-40716 / ENG-40717).
    let textFormatters: [any CometChatTextFormatter]
    /// Compose's `mentionAllLabelId` / `mentionAllLabel`. Like ``textFormatters``, applied where
    /// the row is mapped (`ConversationsStore.setMentionAllLabel(id:label:)`).
    let mentionAllLabelId: String?
    let mentionAllLabel: String?
    // Slots — names match Android's *View params (all 8)
    /// Increment to scroll the list back to the top. A token rather than a
    /// `Bool` so two consecutive requests are two events (Android's
    /// `scrollToTopEvent`).
    let scrollToTopToken: Int
    let overflowMenu: (() -> AnyView)?
    let itemView: ((ChatConversation, Bool) -> AnyView)?
    let leadingView: ((ChatConversation) -> AnyView)?
    let titleView: ((ChatConversation) -> AnyView)?
    let subtitleView: ((ChatConversation) -> AnyView)?
    let trailingView: ((ChatConversation) -> AnyView)?
    let loadingView: (() -> AnyView)?
    let emptyView: (() -> AnyView)?
    let errorView: ((@escaping () -> Void) -> AnyView)?
    // Menus
    let options: ((ChatConversation) -> [MenuOption])?
    let addOptions: ((ChatConversation) -> [MenuOption])?
    // Callbacks
    let onItemClick: ((ChatConversation) -> Void)?
    let onItemLongClick: ((ChatConversation) -> Void)?
    /// Android's `onSelection`: fires **once**, from the selection toolbar's submit, with the
    /// whole set (C:273–283 and K:452–460, which agree; plan D8). v6 fired it on every toggle,
    /// which is v5's behaviour and not v6's (android-bugs C10).
    let onSelection: ((Set<String>) -> Void)?
    /// How the pure layer reports a toggle back to whoever owns the set — SwiftUI's binding,
    /// which Compose does not need because its view model owns the selection internally.
    let onSelectionChange: ((Set<String>) -> Void)?
    let onSearchClick: (() -> Void)?
    let onLoadMore: (() -> Void)?
    let onRetry: (() -> Void)?
    let onRefresh: (@Sendable () async -> Void)?
    let onDelete: ((ChatConversation) -> Void)?
    /// Pin and unpin, already confirmed: the row's own alert runs first for an unpin, as
    /// Android's `CometChatDialog` does (C:424–450), and pinning is immediate.
    let onPin: ((ChatConversation) -> Void)?
    let onUnpin: ((ChatConversation) -> Void)?
    let onBack: (() -> Void)?
    let onOptionSelected: ((ChatConversation, MenuOption) -> Void)?

    public init(
        state: ConversationsState,
        selection: Set<String> = [],
        style: CometChatConversationsStyle = .init(),
        title: String? = nil,
        hideToolbar: Bool = false,
        hideSearchBox: Bool = false,
        searchText: String = "",
        searchPlaceholderText: String? = nil,
        hideSearchEndIcon: Bool = false,
        hideBackIcon: Bool = true,
        hideDeleteOption: Bool = false,
        hidePinOption: Bool = false,
        isPinEnabled: Bool = false,
        selectionMode: SelectionMode = .disabled,
        hideUserStatus: Bool = false,
        hideGroupType: Bool = false,
        hideReceipts: Bool = false,
        // Hidden by default — the Kotlin View toolkit's behaviour
        // (`setSeparatorVisibility(GONE)`, K:217), which is also v5's look
        // (`separatorStyle = .none`). Compose shows one; the XML toolkit wins on both
        // iOS toolkits (plan D11 and rule 0, android-bugs C15). Show it with
        // `hideSeparator: false`, and style it with `separatorColor` / `separatorHeight`.
        hideSeparator: Bool = true,
        hideLoadingState: Bool = false,
        hideEmptyState: Bool = false,
        hideErrorState: Bool = false,
        dateFormat: DateFormatter? = nil,
        dateTimeFormatter: (any CometChatDateTimeFormatter)? = nil,
        textFormatters: [any CometChatTextFormatter] = [],
        mentionAllLabelId: String? = nil,
        mentionAllLabel: String? = nil,
        scrollToTopToken: Int = 0,
        overflowMenu: (() -> AnyView)? = nil,
        itemView: ((ChatConversation, _ isSelected: Bool) -> AnyView)? = nil,
        leadingView: ((ChatConversation) -> AnyView)? = nil,
        titleView: ((ChatConversation) -> AnyView)? = nil,
        subtitleView: ((ChatConversation) -> AnyView)? = nil,
        trailingView: ((ChatConversation) -> AnyView)? = nil,
        loadingView: (() -> AnyView)? = nil,
        emptyView: (() -> AnyView)? = nil,
        errorView: ((@escaping () -> Void) -> AnyView)? = nil,
        options: ((ChatConversation) -> [MenuOption])? = nil,
        addOptions: ((ChatConversation) -> [MenuOption])? = nil,
        onItemClick: ((ChatConversation) -> Void)? = nil,
        onItemLongClick: ((ChatConversation) -> Void)? = nil,
        onSelection: ((Set<String>) -> Void)? = nil,
        onSelectionChange: ((Set<String>) -> Void)? = nil,
        onSearchClick: (() -> Void)? = nil,
        onLoadMore: (() -> Void)? = nil,
        onRetry: (() -> Void)? = nil,
        onRefresh: (@Sendable () async -> Void)? = nil,
        onDelete: ((ChatConversation) -> Void)? = nil,
        onPin: ((ChatConversation) -> Void)? = nil,
        onUnpin: ((ChatConversation) -> Void)? = nil,
        onBack: (() -> Void)? = nil,
        onOptionSelected: ((ChatConversation, MenuOption) -> Void)? = nil
    ) {
        self.state = state; self.selection = selection; self.style = style
        self.title = title; self.hideToolbar = hideToolbar
        self.hideSearchBox = hideSearchBox; self.searchText = searchText
        self.searchPlaceholderText = searchPlaceholderText; self.hideSearchEndIcon = hideSearchEndIcon
        self.hideBackIcon = hideBackIcon; self.hideDeleteOption = hideDeleteOption
        self.hidePinOption = hidePinOption; self.isPinEnabled = isPinEnabled
        self.selectionMode = selectionMode
        self.hideUserStatus = hideUserStatus; self.hideGroupType = hideGroupType
        self.hideReceipts = hideReceipts; self.hideSeparator = hideSeparator
        self.hideLoadingState = hideLoadingState; self.hideEmptyState = hideEmptyState
        self.hideErrorState = hideErrorState
        self.dateFormat = dateFormat; self.dateTimeFormatter = dateTimeFormatter
        self.textFormatters = textFormatters
        self.mentionAllLabelId = mentionAllLabelId; self.mentionAllLabel = mentionAllLabel
        self.scrollToTopToken = scrollToTopToken
        self.overflowMenu = overflowMenu
        self.itemView = itemView; self.leadingView = leadingView; self.titleView = titleView
        self.subtitleView = subtitleView; self.trailingView = trailingView
        self.loadingView = loadingView; self.emptyView = emptyView; self.errorView = errorView
        self.options = options; self.addOptions = addOptions
        self.onItemClick = onItemClick; self.onItemLongClick = onItemLongClick
        self.onSelection = onSelection; self.onSelectionChange = onSelectionChange
        self.onSearchClick = onSearchClick
        self.onLoadMore = onLoadMore; self.onRetry = onRetry; self.onRefresh = onRefresh
        self.onDelete = onDelete; self.onPin = onPin; self.onUnpin = onUnpin
        self.onBack = onBack; self.onOptionSelected = onOptionSelected
    }

    /// The two confirmations' subjects. `@State` on the component rather than on the row:
    /// a row is recreated on every list update, which would dismiss the alert mid-decision.
    @State var pendingDelete: ChatConversation?
    @State var pendingUnpin: ChatConversation?
    /// The rows on screen, for the scroll-to-top rule (`ConversationsScrollToTop`).
    @State var visibleRows = VisibleConversationRows()

    @Environment(\.cometChatTheme) var theme
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.cometChatRenderPath) var renderPath
    @Environment(\.cometChatConnectionNotice) var connectionNotice

    // Modifier-supplied slots (§15.3). An explicit initialiser argument wins —
    // the nearer, more specific declaration should be the one that takes effect.
    @Environment(\.cometChatHiddenConversationElements) private var hiddenElements

    // Hidden if the initialiser says so OR the environment does. Union, not
    // override: a subtree may hide more, never silently reveal less.
    var isToolbarHidden: Bool      { hideToolbar      || hiddenElements.contains(.toolbar) }
    var isBackIconHidden: Bool     { hideBackIcon     || hiddenElements.contains(.backIcon) }
    var isSearchBoxHidden: Bool    { hideSearchBox    || hiddenElements.contains(.searchBox) }
    var isSearchEndIconHidden: Bool { hideSearchEndIcon || hiddenElements.contains(.searchEndIcon) }
    var isUserStatusHidden: Bool   { hideUserStatus   || hiddenElements.contains(.userStatus) }
    var isGroupTypeHidden: Bool    { hideGroupType    || hiddenElements.contains(.groupType) }
    var areReceiptsHidden: Bool    { hideReceipts     || hiddenElements.contains(.receipts) }
    var isSeparatorHidden: Bool    { hideSeparator    || hiddenElements.contains(.separator) }
    var isDeleteOptionHidden: Bool { hideDeleteOption || hiddenElements.contains(.deleteOption) }

    /// Android gates the Pin / Unpin item on three things at render time:
    /// `!hidePinOption && CometChatUIKit.isPinConversationEnabled() && !conversation.isSystemPinned`
    /// (CLC:329–333, K:704–708). The flag is read per render rather than once, because the SDK
    /// answers `false` until app settings have arrived.
    func isPinOptionShown(for conversation: ChatConversation) -> Bool {
        !hidePinOption && isPinEnabled && !conversation.isSystemPinned
    }

    /// Delete, unless hidden — by the parameter **or** the environment's `.deleteOption` — or the
    /// row is an administrator's pin. That pin is the server's, not the user's: deleting a pinned
    /// row with no messages is refused ("does not have access … or it does not exist"), and with
    /// messages only their history goes — the row comes back, still pinned, on the next fetch. Both
    /// seen live; offering an action that can never remove the row is the defect.
    /// Android and v5 both offer it (CLC:355–368) — android-bugs C25.
    func isDeleteOptionShown(for conversation: ChatConversation) -> Bool {
        !isDeleteOptionHidden && !conversation.isSystemPinned
    }
    var isLoadingStateHidden: Bool { hideLoadingState || hiddenElements.contains(.loadingState) }
    var isEmptyStateHidden: Bool   { hideEmptyState   || hiddenElements.contains(.emptyState) }
    var isErrorStateHidden: Bool   { hideErrorState   || hiddenElements.contains(.errorState) }

    @Environment(\.cometChatConversationItemView) private var envItemView
    @Environment(\.cometChatConversationLeadingView) private var envLeadingView
    @Environment(\.cometChatConversationTitleView) private var envTitleView
    @Environment(\.cometChatConversationSubtitleView) private var envSubtitleView
    @Environment(\.cometChatConversationTrailingView) private var envTrailingView
    @Environment(\.cometChatConversationLoadingView) private var envLoadingView
    @Environment(\.cometChatConversationEmptyView) private var envEmptyView
    @Environment(\.cometChatConversationErrorView) private var envErrorView

    var resolvedItemView:     ((ChatConversation, Bool) -> AnyView)? { itemView ?? envItemView }
    var resolvedLeadingView:  ((ChatConversation) -> AnyView)? { leadingView ?? envLeadingView }
    var resolvedTitleView:    ((ChatConversation) -> AnyView)? { titleView ?? envTitleView }
    var resolvedSubtitleView: ((ChatConversation) -> AnyView)? { subtitleView ?? envSubtitleView }
    var resolvedTrailingView: ((ChatConversation) -> AnyView)? { trailingView ?? envTrailingView }
    var resolvedLoadingView:  (() -> AnyView)? { loadingView ?? envLoadingView }
    var resolvedEmptyView:    (() -> AnyView)? { emptyView ?? envEmptyView }
    var resolvedErrorView:    ((@escaping () -> Void) -> AnyView)? { errorView ?? envErrorView }

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var resolved: ResolvedConversationsStyle {
        .init(style, theme: theme, colorScheme: colorScheme, renderPath: renderPath,
              reduceTransparency: reduceTransparency)
    }

    public var body: some View {
        let s = resolved
        CometChatListScaffold(
            title: title ?? CometChatStrings.chats,
            state: scaffoldState,
            style: s.scaffold,
            hideToolbar: isToolbarHidden,
            hideBackIcon: isBackIconHidden,
            onBack: onBack,
            overflowMenu: overflowMenu,
            // No floating compose button (plan D2). Neither Android v6 nor v5 has one on this
            // screen — v5's sample app adds a bar button of its own — so the Kit drew an
            // affordance no reference has, and with it went the only Kit-drawn glass surface
            // this component had (glass.md CG1). The scaffold keeps the parameter for the
            // components that do want one.
            onRefresh: onRefresh,
            hideSearchBox: isSearchBoxHidden,
            searchText: searchText,
            searchPlaceholderText: searchPlaceholderText,
            hideSearchEndIcon: isSearchEndIconHidden,
            onSearchClick: onSearchClick,
            selectionMode: selectionMode,
            selectionCount: selection.count,
            // Plan D1: v5's chrome, so iOS draws the bar — glass on 26, opaque below.
            chrome: .navigationBar,
            // Plan D3: the field opens `CometChatSearch` rather than filtering in place, as
            // Android v6 and v5 both do. Live in-list search is gone with it.
            searchIsTapThrough: true,
            onSelectionSubmit: { onSelection?(selection) },
            onSelectionDiscard: { onSelectionChange?([]) },
            hideLoadingState: isLoadingStateHidden,
            hideEmptyState: isEmptyStateHidden,
            hideErrorState: isErrorStateHidden,
            // v5's look for the three states (WS-07 CNV-7), as UIKit's: always passed as slots, as
            // the groups list does; a host's own view wins. Search-empty keeps the scaffold's.
            loadingView: resolvedLoadingView ?? { AnyView(ConversationsShimmer(surface: s.scaffold.shimmer.surface)) },
            emptyView: resolvedEmptyView ?? { defaultEmptyView(s) },
            errorView: resolvedErrorView ?? { retry in defaultErrorView(s, retry: retry) }
        ) { header in
            // ONE branch for populated + paginating, deliberately.
            //
            // A `switch` with a case per state compiles to `_ConditionalContent`,
            // and moving between branches DESTROYS the subtree. The header —
            // which holds the search field — lives inside that subtree, so every
            // populated⇄paginating transition tore down the search box and took
            // keyboard focus with it: type a query, pause past the debounce, and
            // the rest of your typing went nowhere. Scroll position is at risk
            // for the same reason. Paginating is populated plus a spinner, so it
            // renders through the same call and stays one identity.
            if let render = listRenderState {
                list(header, render.entries,
                     showLoadMore: render.showLoadMore,
                     paginating: render.paginating, s)
            } else {
                EmptyView()
            }
        }
    }

    /// The row takes one closure; the two public parameters above compose into it, with
    /// Android's precedence (`ConversationDateText`).
    var rowDateText: (Date) -> String {
        { [dateFormat, dateTimeFormatter] date in
            ConversationDateText.string(for: date, dateFormat: dateFormat,
                                        formatter: dateTimeFormatter)
        }
    }

    /// What this component asks the scaffold for. Internal seams: the scaffold's parameters
    /// are not readable back off a built view.
    var scaffoldChromeForTesting: ListScaffoldChrome { .navigationBar }
    var searchIsTapThroughForTesting: Bool { true }

    /// Non-nil whenever there are rows to draw. Collapsing `.populated` and
    /// `.paginating` into one shape is what keeps them a single view identity.
    var listRenderState: (entries: [ConversationListEntry], showLoadMore: Bool, paginating: Bool)? {
        switch state {
        case .populated(let entries, let hasMore): (entries, hasMore, false)
        case .paginating(let entries):             (entries, true, true)
        default:                                   nil
        }
    }

    /// Maps the component's data state onto the scaffold's presentation states.
    /// The component supplies the COPY; the scaffold owns the LAYOUT — so the
    /// empty-state layout is verified once, not once per list screen.
    var scaffoldState: ListScaffoldState {
        switch state {
        case .loading:               .loading
        // Android's own copy, from Android's own keys (C:322–323, :333–334). v6 used invented
        // keys for the empty state and showed the raw error string — which could read
        // "Could not delete the conversation." under a Retry button (G15).
        case .empty:                 .empty(.init(icon: "bubble.left.and.bubble.right",
                                                  title: CometChatStrings.emptyConversationsTitle,
                                                  subtitle: CometChatStrings.emptyConversationsSubtitle))
        case .searchEmpty(let q):    .searchEmpty(query: q)
        case .error:                 .error(message: CometChatStrings.somethingWentWrongPleaseTryAgain,
                                            retry: onRetry)
        case .populated, .paginating: .content
        }
    }




    /// Fixed formatter so fixtures with pinned timestamps produce stable baselines.
    /// Delegates to the shared relative formatter — "now-ness", not a clock.
    nonisolated static func defaultDate(_ d: Date) -> String {
        RelativeDateFormatter.string(for: d)
    }
}

// MARK: - Previews

//
// These live next to the component because CometChatUI carries the sample values.
// Had the fixtures stayed in CometChatUIPreview, a `#Preview` here would be a dependency
// cycle — and the component would be previewable only from another module.

private func previewEntries(_ c: [ChatConversation]) -> [ConversationListEntry] {
    c.map { .conversation($0) }
}

#Preview("Conversations — populated") {
    CometChatConversations(state: .populated(previewEntries(ChatConversation.samples), hasMore: false))
}

#Preview("Conversations — states") {
    ScrollView {
        VStack(spacing: 16) {
            ForEach(ConversationsPreviewState.allCases) { s in
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: s.rawValue).font(.caption.bold()).foregroundStyle(.secondary)
                    CometChatConversations(state: s.state, onRetry: {})
                        .frame(height: 260)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(.quaternary))
                }
            }
        }.padding()
    }
}

private enum ConversationsPreviewState: String, CaseIterable, Identifiable {
    case loading = "Loading", empty = "Empty"
    case searchEmpty = "Search — no results", error = "Error"
    var id: String { rawValue }
    var state: ConversationsState {
        switch self {
        case .loading:     .loading
        case .empty:       .empty
        case .searchEmpty: .searchEmpty(query: "zzz")
        case .error:       .error(.init("Network unavailable"))
        }
    }
}

#Preview("Conversations — dark + brand") {
    CometChatConversations(state: .populated(previewEntries(ChatConversation.samples), hasMore: false))
        .cometChatTheme(.brand)
        .environment(\.colorScheme, .dark)
}

#Preview("Row — content extremes") {
    let style = ResolvedConversationsStyle(CometChatConversationsStyle(), theme: CometChatTheme(),
                                              colorScheme: .light, renderPath: .glass)
    return VStack(spacing: 0) {
        ForEach(ChatConversation.sampleExtremes) { c in
            ConversationListItem(conversation: c, style: style.item,
                               dateTimeFormatter: { _ in "08:53" })
            Divider()
        }
    }
}
