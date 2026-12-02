import SwiftUI
import CometChatCore

/// The search screen, pure — CometChatUI.md §1.
///
/// No SDK, no session, no network: it takes a `SearchState`, a `SearchResults`, a
/// `SearchChipState` and the current `searchText`, and renders them. That is what lets the
/// Storybook show every state in plan §3 with no login, and the rule is compile-enforced —
/// `CometChatUI` declares no `CometChatSDK` dependency.
///
/// **One scrolling surface with two sections**, not a list component (plan §2.2). The scaffold
/// owns the field, the focus and the loading / empty / error presentation; this owns the rail, the
/// sections and the rows.
///
/// **The view never caps rows.** The three-row preview is the store's page size, not a display
/// cap: the pure layer draws every row it is handed and draws the footer when that section has
/// more and no chip is selected. v5's `displayedMessageCount` mechanism has no counterpart here.
public struct CometChatSearch: View {

    // Data
    let state: SearchState
    let results: SearchResults
    let chips: SearchChipState
    let searchText: String

    // Chrome
    let searchPlaceholderText: String?
    private let hideSearchBar: Bool
    private let hideFilterChips: Bool
    private let hideSectionHeaders: Bool
    private let hideSeeMore: Bool
    private let hideDateSeparator: Bool
    let hideUserStatus: Bool
    let hideGroupType: Bool
    private let hideLoadingState: Bool
    private let hideEmptyState: Bool
    private let hideErrorState: Bool
    private let hideInitialState: Bool

    // Slots
    private let loadingView: (() -> AnyView)?
    private let emptyView: (() -> AnyView)?
    private let errorView: (() -> AnyView)?
    private let initialView: (() -> AnyView)?
    /// The eleven row slots (surface.md §3.1), bundled internally and taken as eleven separate
    /// parameters below — see ``SearchRowSlots``.
    let rowSlots: SearchRowSlots

    // Callbacks
    let onSearchTextChange: ((String) -> Void)?
    let onFilterTap: ((SearchFilter) -> Void)?
    let onConversationTap: ((ChatConversation) -> Void)?
    let onMessageTap: ((SearchMessageEntry) -> Void)?
    let onSeeMore: ((SearchScope) -> Void)?
    let onLoadMore: ((SearchScope) -> Void)?
    private let onRetry: (() -> Void)?
    private let onBack: (() -> Void)?

    // Appearance
    let style: CometChatSearchStyle
    let isPaginating: Set<SearchScope>
    let dateText: (Date) -> String

    public init(state: SearchState,
                results: SearchResults = .init(),
                chips: SearchChipState = .init(),
                searchText: String = "",
                searchPlaceholderText: String? = nil,
                hideSearchBar: Bool = false,
                hideFilterChips: Bool = false,
                hideSectionHeaders: Bool = false,
                hideSeeMore: Bool = false,
                hideDateSeparator: Bool = false,
                hideUserStatus: Bool = false,
                hideGroupType: Bool = false,
                hideLoadingState: Bool = false,
                hideEmptyState: Bool = false,
                hideErrorState: Bool = false,
                hideInitialState: Bool = false,
                isPaginating: Set<SearchScope> = [],
                style: CometChatSearchStyle = .init(),
                loadingView: (() -> AnyView)? = nil,
                emptyView: (() -> AnyView)? = nil,
                errorView: (() -> AnyView)? = nil,
                initialView: (() -> AnyView)? = nil,
                conversationItemView: ((ChatConversation) -> AnyView)? = nil,
                conversationLeadingView: ((ChatConversation) -> AnyView)? = nil,
                conversationTitleView: ((ChatConversation) -> AnyView)? = nil,
                conversationSubtitleView: ((ChatConversation) -> AnyView)? = nil,
                conversationTrailingView: ((ChatConversation) -> AnyView)? = nil,
                textMessageItemView: ((ChatMessage) -> AnyView)? = nil,
                imageMessageItemView: ((ChatMessage) -> AnyView)? = nil,
                videoMessageItemView: ((ChatMessage) -> AnyView)? = nil,
                audioMessageItemView: ((ChatMessage) -> AnyView)? = nil,
                documentMessageItemView: ((ChatMessage) -> AnyView)? = nil,
                linkMessageItemView: ((ChatMessage) -> AnyView)? = nil,
                dateText: @escaping (Date) -> String = { ConversationDateText.string(for: $0) },
                onSearchTextChange: ((String) -> Void)? = nil,
                onFilterTap: ((SearchFilter) -> Void)? = nil,
                onConversationTap: ((ChatConversation) -> Void)? = nil,
                onMessageTap: ((SearchMessageEntry) -> Void)? = nil,
                onSeeMore: ((SearchScope) -> Void)? = nil,
                onLoadMore: ((SearchScope) -> Void)? = nil,
                onRetry: (() -> Void)? = nil,
                onBack: (() -> Void)? = nil) {
        self.state = state; self.results = results; self.chips = chips
        self.searchText = searchText; self.searchPlaceholderText = searchPlaceholderText
        self.hideSearchBar = hideSearchBar; self.hideFilterChips = hideFilterChips
        self.hideSectionHeaders = hideSectionHeaders; self.hideSeeMore = hideSeeMore
        self.hideDateSeparator = hideDateSeparator
        self.hideUserStatus = hideUserStatus; self.hideGroupType = hideGroupType
        self.hideLoadingState = hideLoadingState; self.hideEmptyState = hideEmptyState
        self.hideErrorState = hideErrorState; self.hideInitialState = hideInitialState
        self.isPaginating = isPaginating; self.style = style
        self.loadingView = loadingView; self.emptyView = emptyView
        self.errorView = errorView; self.initialView = initialView
        rowSlots = SearchRowSlots(conversationItem: conversationItemView,
                                  conversationLeading: conversationLeadingView,
                                  conversationTitle: conversationTitleView,
                                  conversationSubtitle: conversationSubtitleView,
                                  conversationTrailing: conversationTrailingView,
                                  textMessageItem: textMessageItemView,
                                  imageMessageItem: imageMessageItemView,
                                  videoMessageItem: videoMessageItemView,
                                  audioMessageItem: audioMessageItemView,
                                  documentMessageItem: documentMessageItemView,
                                  linkMessageItem: linkMessageItemView)
        self.dateText = dateText
        self.onSearchTextChange = onSearchTextChange; self.onFilterTap = onFilterTap
        self.onConversationTap = onConversationTap; self.onMessageTap = onMessageTap
        self.onSeeMore = onSeeMore; self.onLoadMore = onLoadMore
        self.onRetry = onRetry; self.onBack = onBack
    }

    @Environment(\.cometChatTheme) var theme
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.cometChatSearchHidden) var hidden
    @Environment(\.cometChatRenderPath) var renderPath
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency

    /// Scroll-derived state, in ONE place, read only where the day header is drawn.
    @State private var stickyDate = SearchStickyDateModel()

    // MARK: - Body

    public var body: some View {
        let scaffoldStyle = ResolvedScaffoldStyle.default(
            theme: theme, colorScheme: colorScheme, renderPath: renderPath,
            reduceTransparency: reduceTransparency)
            // `backgroundColor` reaches the scaffold's own page too, not only the results.
            .replacingBackground(style.backgroundColor)
        return CometChatListScaffold(
            // NO TITLE, and no band reserved for one. v5 sets `largeTitleDisplayMode = .never`
            // and never assigns a title; `.inline` with an empty title reserves nothing, which
            // is what plan §7a D24's additive scaffold parameter buys.
            title: "",
            state: scaffoldState,
            style: scaffoldStyle,
            // The Kit draws its own chevron only when it has somewhere to send it. Android's
            // search bar always carries a back icon because Android has no system bar; here the
            // system bar supplies one whenever the screen is pushed, so a Kit chevron on top of
            // it is a second back button — which is what shipped first. With `onBack` set the
            // Kit's chevron replaces the system's; without it the system's is left alone (v5
            // relies on the navigation controller the same way, surface.md §5.6).
            hideBackIcon: hidesSearchBar || onBack == nil,
            onBack: onBack,
            // The field is Search's own (`searchBar`), drawn with the chips — never the bar's
            // `.searchable`: a result pushed while a system search is presented opened its chat
            // under a second back button (see `SearchTextField`).
            hideSearchBox: true,
            // v5's chrome: a system navigation bar, for the back button.
            chrome: .navigationBar,
            titleDisplayMode: .inline,
            hideLoadingState: hideLoadingState || hidden.contains(.loadingState),
            hideEmptyState: hideEmptyState || hidden.contains(.emptyState),
            hideErrorState: hideErrorState || hidden.contains(.errorState),
            loadingView: { loadingView?() ?? AnyView(SearchShimmer()) },
            emptyView: emptyStateView,
            // The slot, and **Search's own default behind it**.
            //
            // This read `{ _ in errorView?() ?? AnyView(EmptyView()) }`, which is a non-nil
            // closure however the slot is set — so the scaffold's `errorView?(…) ?? StateView`
            // never reached its fallback and the error state rendered an empty screen under the
            // search field. `SearchScreenTests` did not catch it: it asserts the retry closure on
            // the scaffold *state*, and nothing consumed that closure.
            //
            // The default is built here rather than left to the scaffold because the scaffold's
            // is titled `errorTitle` — "Couldn't load conversations" — and Search's title is
            // "Oops!" in both sources (v5 `:819`, Android `cometchat_user_list_error_state_title`).
            errorView: { retry in
                errorView?() ?? AnyView(
                    StateView(icon: "exclamationmark.triangle",
                              title: CometChatStrings.searchErrorTitle,
                              subtitle: CometChatStrings.searchErrorSubtitle,
                              style: scaffoldStyle.errorState,
                              // D14's retry. The label is the Kit's own `tryAgain`, not Android's
                              // "Retry": the button's EXISTENCE is Android's behaviour, its copy is
                              // appearance, v5 ships no such button, and the house label is what
                              // every other state view in the Kit says. The UIKit toolkit matches.
                              retry: retry))
            }
        ) { _ in
            results(scrolling: true)
        }
        // The field and the rail over EVERY state, as content inset (glass.md §2) — see `rail`.
        .modifier(SearchRailInset(
            isMaterial: GlassRendering.isMaterial(renderPath: renderPath,
                                                  reduceTransparency: reduceTransparency)) {
            // 6 pt between field and chips: the gap the system field left above the rail.
            VStack(spacing: 6) {
                searchBar
                rail
            }
        })
    }

    // MARK: - State mapping

    /// `SearchState` becomes `ListScaffoldState` in ONE place and nowhere else.
    ///
    /// `.searchEmpty` is unreachable from this component and is not mapped: the whole screen is a
    /// search, so `.empty` already carries the no-results copy.
    var scaffoldState: ListScaffoldState {
        switch state {
        case .initial:
            .empty(EmptyContent(icon: "magnifyingglass",
                                title: CometChatStrings.searchInitialTitle,
                                subtitle: CometChatStrings.searchInitialSubtitle))
        case .loading:
            .loading
        case .content:
            .content
        case .empty:
            .empty(EmptyContent(icon: "magnifyingglass",
                                title: CometChatStrings.searchEmptyTitle,
                                subtitle: CometChatStrings.searchEmptySubtitle(searchText)))
        case .error:
            // Retry is NON-NIL: Android's built-in error view ships a real retry button, and
            // behaviour follows Android (plan §7a D14). This is not the `errorView` slot gaining
            // an `onRetry` — D6 still refuses that.
            .error(message: CometChatStrings.searchErrorSubtitle, retry: onRetry)
        }
    }

    /// The initial state and the empty state share the scaffold's empty chrome but not their
    /// slots: an integrator replaces them separately, as Android does.
    private var emptyStateView: (() -> AnyView)? {
        switch state {
        case .initial:
            if hideInitialState || hidden.contains(.initialState) { return { AnyView(EmptyView()) } }
            return initialView
        default:
            return emptyView
        }
    }

    var hidesSearchBar: Bool { hideSearchBar || hidden.contains(.searchBar) }
    var hidesChips: Bool { hideFilterChips || hidden.contains(.filterChips) }
    var hidesHeaders: Bool { hideSectionHeaders || hidden.contains(.sectionHeaders) }
    var hidesSeeMore: Bool { hideSeeMore || hidden.contains(.seeMore) }
    var hidesUserStatus: Bool { hideUserStatus || hidden.contains(.userStatus) }
    var hidesGroupType: Bool { hideGroupType || hidden.contains(.groupType) }
    /// D21 — `hideDateSeparator` reaches L1, because L1 is what renders the headers under D2 and
    /// the flag would otherwise drive nothing.
    var hidesStickyDate: Bool { hideDateSeparator || hidden.contains(.stickyDate) }
    var stickyDateModel: SearchStickyDateModel { stickyDate }
}
