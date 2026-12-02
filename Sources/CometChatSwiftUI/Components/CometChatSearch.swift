import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif

/// **The connected search screen** — the component an integrator uses.
///
/// Owns a `SearchStore` and renders the pure `CometChatUI.CometChatSearch` with the result. All
/// appearance lives in the pure layer and nothing is duplicated here — including the glass path,
/// which is read from `\.cometChatRenderPath` *inside* L1 and never from this wrapper.
///
/// ```swift
/// CometChatSearch(
///     onConversationClick: { conversation in open(conversation) },   // an SDK Conversation
///     onMessageClick: { message in jump(to: message) })              // an SDK BaseMessage
/// ```
///
/// ## Names are Android's
///
/// `hideSearchBar`, `hintText`, `dateTimeFormatter`. The v5 vocabulary belongs to the **other**
/// toolkit, whose audience is migrating from v5, and the two must not converge — symmetry between
/// the toolkits is the failure mode, not the goal.
///
/// ## The surface rule
///
/// A connected component exposes its pure component's **entire** surface, plus data — never a
/// subset. Of L1's parameters, the ones not carried here are the ones the **store** owns:
/// `state`, `results` and `chips` are `store.state` / `.results` / `.chips`, which is the whole
/// point of connecting; `searchText` is a binding whose value is handed down; `onFilterTap` is
/// `store.toggleFilter`; `onSeeMore` and `onLoadMore` are the two `fetchMore…`; `onRetry`
/// re-issues the current query; and `hideSectionHeaders` / `hideSeeMore` are derived.
///
/// ## There are no listeners
///
/// Search registers none in either source, so there is no `connect()`/`disconnect()` pair and a
/// result row never updates after it is fetched. Android's dead-after-detach defect is **not**
/// copied: a `.task` subscription restarts by construction, and copying it would mean writing
/// code specifically to break SwiftUI (plan §7a D17).
public struct CometChatSearch: View {

    @State private var store: SearchStore

    /// A seam for tests: called once `.task` has applied the view's parameters to the store, so a test
    /// awaits it instead of a clock. Internal, never part of the API.
    var onParametersApplied: (() -> Void)?
    func parametersApplied(_ perform: @escaping () -> Void) -> Self {
        var copy = self
        copy.onParametersApplied = perform
        return copy
    }
    @State private var internalSearchText = ""
    /// The scoped user's or group's name, for the field's placeholder.
    @State private var scopeName: String?
    private let searchTextBinding: Binding<String>?

    private var searchText: Binding<String> { searchTextBinding ?? $internalSearchText }

    // ── Data ─────────────────────────────────────────────────────────────────
    private let searchScopes: [SearchScope]
    private let uid: String?
    private let guid: String?
    private let searchFilters: [SearchFilter]
    private let initialSearchFilter: SearchFilter?
    private let conversationsRequestBuilder: (() -> ConversationRequest.ConversationRequestBuilder)?
    private let messagesRequestBuilder: (() -> MessagesRequest.MessageRequestBuilder)?

    // ── Chrome ───────────────────────────────────────────────────────────────
    private let style: CometChatSearchStyle
    private let hintText: String?
    private let hideSearchBar: Bool
    private let hideFilterChips: Bool
    private let hideUserStatus: Bool
    private let hideGroupType: Bool
    private let hideDateSeparator: Bool
    private let hideLoadingState: Bool
    private let hideEmptyState: Bool
    private let hideErrorState: Bool
    private let hideInitialState: Bool
    private let dateTimeFormatter: (any CometChatDateTimeFormatter)?

    // ── Slots ────────────────────────────────────────────────────────────────
    private let loadingView: (() -> AnyView)?
    private let emptyView: (() -> AnyView)?
    /// **No `onRetry` argument** — plan §7 D6. Compose's error slot takes one; the Kotlin View
    /// toolkit's `setErrorView(View)` does not, and the View toolkit is the API authority. The
    /// built-in error view still has a real retry button (D14); that is a different thing.
    private let errorView: (() -> AnyView)?
    private let initialView: (() -> AnyView)?

    // ── Row slots ────────────────────────────────────────────────────────────
    //
    // All eleven, as L1 has them and for the same reason: a connected component exposes its pure
    // component's ENTIRE surface. They take `ChatConversation` and `ChatMessage` — the value
    // types L1 renders — not SDK models, which is what keeps a slot usable from a `#Preview`.
    private let conversationItemView: ((ChatConversation) -> AnyView)?
    private let conversationLeadingView: ((ChatConversation) -> AnyView)?
    private let conversationTitleView: ((ChatConversation) -> AnyView)?
    private let conversationSubtitleView: ((ChatConversation) -> AnyView)?
    private let conversationTrailingView: ((ChatConversation) -> AnyView)?
    private let textMessageItemView: ((ChatMessage) -> AnyView)?
    private let imageMessageItemView: ((ChatMessage) -> AnyView)?
    private let videoMessageItemView: ((ChatMessage) -> AnyView)?
    private let audioMessageItemView: ((ChatMessage) -> AnyView)?
    private let documentMessageItemView: ((ChatMessage) -> AnyView)?
    private let linkMessageItemView: ((ChatMessage) -> AnyView)?

    // ── Callbacks ────────────────────────────────────────────────────────────
    private let onConversationClick: ((CometChatSDK.Conversation) -> Void)?
    private let onMessageClick: ((BaseMessage) -> Void)?
    private let onLoadConversations: (([ChatConversation]) -> Void)?
    private let onLoadMessages: (([SearchMessageEntry]) -> Void)?
    private let onEmpty: (() -> Void)?
    private let onError: ((CometChatError) -> Void)?
    private let onBack: (() -> Void)?
    /// Loads avatars and media thumbnails; defaults to the Kit's shared cached loader, as every
    /// other connected screen's does. Video rows take their poster from the shared poster source.
    private let imageSource: any ImageSource

    public init(searchStore: SearchStore? = nil,
                searchText: Binding<String>? = nil,
                searchScopes: [SearchScope] = SearchScope.all,
                uid: String? = nil,
                guid: String? = nil,
                searchFilters: [SearchFilter] = SearchFilter.defaultOrder,
                initialSearchFilter: SearchFilter? = nil,
                conversationsRequestBuilder: (() -> ConversationRequest.ConversationRequestBuilder)? = nil,
                messagesRequestBuilder: (() -> MessagesRequest.MessageRequestBuilder)? = nil,
                style: CometChatSearchStyle = .init(),
                hintText: String? = nil,
                hideSearchBar: Bool = false,
                hideFilterChips: Bool = false,
                hideUserStatus: Bool = false,
                hideGroupType: Bool = false,
                hideDateSeparator: Bool = false,
                hideLoadingState: Bool = false,
                hideEmptyState: Bool = false,
                hideErrorState: Bool = false,
                hideInitialState: Bool = false,
                dateTimeFormatter: (any CometChatDateTimeFormatter)? = nil,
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
                onConversationClick: ((CometChatSDK.Conversation) -> Void)? = nil,
                onMessageClick: ((BaseMessage) -> Void)? = nil,
                onLoadConversations: (([ChatConversation]) -> Void)? = nil,
                onLoadMessages: (([SearchMessageEntry]) -> Void)? = nil,
                onEmpty: (() -> Void)? = nil,
                onError: ((CometChatError) -> Void)? = nil,
                onBack: (() -> Void)? = nil,
                imageSource: any ImageSource = CometChatSharedImageSource()) {
        _store = State(wrappedValue: searchStore ?? SearchStore())
        searchTextBinding = searchText
        self.searchScopes = searchScopes
        self.uid = uid; self.guid = guid
        self.searchFilters = searchFilters
        self.initialSearchFilter = initialSearchFilter
        self.conversationsRequestBuilder = conversationsRequestBuilder
        self.messagesRequestBuilder = messagesRequestBuilder
        self.style = style; self.hintText = hintText
        self.hideSearchBar = hideSearchBar; self.hideFilterChips = hideFilterChips
        self.hideUserStatus = hideUserStatus; self.hideGroupType = hideGroupType
        self.hideDateSeparator = hideDateSeparator
        self.hideLoadingState = hideLoadingState; self.hideEmptyState = hideEmptyState
        self.hideErrorState = hideErrorState; self.hideInitialState = hideInitialState
        self.dateTimeFormatter = dateTimeFormatter
        self.loadingView = loadingView; self.emptyView = emptyView
        self.errorView = errorView; self.initialView = initialView
        self.conversationItemView = conversationItemView
        self.conversationLeadingView = conversationLeadingView
        self.conversationTitleView = conversationTitleView
        self.conversationSubtitleView = conversationSubtitleView
        self.conversationTrailingView = conversationTrailingView
        self.textMessageItemView = textMessageItemView
        self.imageMessageItemView = imageMessageItemView
        self.videoMessageItemView = videoMessageItemView
        self.audioMessageItemView = audioMessageItemView
        self.documentMessageItemView = documentMessageItemView
        self.linkMessageItemView = linkMessageItemView
        self.onConversationClick = onConversationClick; self.onMessageClick = onMessageClick
        self.onLoadConversations = onLoadConversations; self.onLoadMessages = onLoadMessages
        self.onEmpty = onEmpty; self.onError = onError; self.onBack = onBack
        self.imageSource = imageSource
    }

    public var body: some View {
        CometChatUI.CometChatSearch(
            state: store.state,
            results: store.results,
            chips: store.chips,
            searchText: searchText.wrappedValue,
            searchPlaceholderText: hintText ?? placeholder,
            hideSearchBar: hideSearchBar,
            hideFilterChips: hideFilterChips,
            // Derived, not exposed: headers are hidden in chips-only mode, and "Show More" is
            // suppressed whenever any chip is selected (plan §4 rule 5).
            hideSectionHeaders: store.chips.isFiltered && searchText.wrappedValue.isEmpty,
            hideSeeMore: store.chips.isFiltered,
            hideDateSeparator: hideDateSeparator,
            hideUserStatus: hideUserStatus,
            hideGroupType: hideGroupType,
            hideLoadingState: hideLoadingState,
            hideEmptyState: hideEmptyState,
            hideErrorState: hideErrorState,
            hideInitialState: hideInitialState,
            isPaginating: store.isPaginating,
            style: style,
            loadingView: loadingView,
            emptyView: emptyView,
            errorView: errorView,
            initialView: initialView,
            conversationItemView: conversationItemView,
            conversationLeadingView: conversationLeadingView,
            conversationTitleView: conversationTitleView,
            conversationSubtitleView: conversationSubtitleView,
            conversationTrailingView: conversationTrailingView,
            textMessageItemView: textMessageItemView,
            imageMessageItemView: imageMessageItemView,
            videoMessageItemView: videoMessageItemView,
            audioMessageItemView: audioMessageItemView,
            documentMessageItemView: documentMessageItemView,
            linkMessageItemView: linkMessageItemView,
            dateText: { date in
                ConversationDateText.string(for: date, formatter: dateTimeFormatter)
            },
            onSearchTextChange: { text in
                // `.searchable` writes its binding more than once per gesture — clearing the
                // field sets "" on the clear and again on the focus change — and Android's
                // `doAfterTextChanged` fires only on a real change. A repeat is dropped: passed
                // through, one clear ran `search("")` three times and fired
                // `onLoadConversations([])` / `onLoadMessages([])` three times where Android
                // fires once. The callback matrix is what counted it.
                guard text != searchText.wrappedValue else { return }
                searchText.wrappedValue = text
                // The 450 ms debounce and the cancel-on-change are the store's.
                store.search(text)
            },
            onFilterTap: { store.toggleFilter($0) },
            onConversationTap: { forward($0) },
            onMessageTap: { forward($0) },
            onSeeMore: { fetchMore($0) },
            onLoadMore: { fetchMore($0) },
            onRetry: { store.search(searchText.wrappedValue, filters: store.chips.selected) },
            onBack: onBack)
        // The media rows' thumbnails load through these — without them the rows drew their
        // placeholder for ever, which is what Ashfaq saw (2026-10-09). The pure layer never
        // fetches; the connected layer supplies the loader, as Conversations and the Message List.
        .cometChatImageSource(imageSource)
        .cometChatVideoPosterSource(CometChatSharedVideoPosterSource())
        .task(id: [uid, guid]) {
            scopeName = await SearchScopeName.resolve(uid: uid, guid: guid)
        }
        .task {
            // Applied in `body`'s `.task`, never `init`: `State(wrappedValue:)` keeps only the
            // first init's value, so callbacks assigned in `init` land on a throwaway instance
            // and never fire. Eight of this component's members are closures and all of them
            // are exposed to that.
            // The data inputs follow Android's `CometChatSearch.kt:163-185`: the scopes, `uid` and
            // `guid` are copied as they are (a nil `uid` / `guid` means a global search, `setUid(null)`),
            // while `initialSearchFilter` and the two request builders only when there is one
            // (`?.let`). The callbacks are the view's own: an injected store keeps what it was given.
            store.searchScopes = searchScopes
            store.uid = uid
            store.guid = guid
            store.searchFilters = searchFilters
            if let initialSearchFilter { store.initialSearchFilter = initialSearchFilter }
            if let conversationsRequestBuilder { store.conversationsRequestBuilder = conversationsRequestBuilder }
            if let messagesRequestBuilder { store.messagesRequestBuilder = messagesRequestBuilder }
            if let onError { store.onError = onError }
            if let onEmpty { store.onEmpty = onEmpty }
            if let onLoadConversations { store.onLoadConversations = onLoadConversations }
            if let onLoadMessages { store.onLoadMessages = onLoadMessages }
            onParametersApplied?()
        }
    }

    /// Scope-derived, and `uid` wins when both are set — v5's rule. The NAME, fetched from the
    /// id; the raw uid or guid showed here before ("Search for superhero1").
    private var placeholder: String? {
        SearchScopeName.placeholder(uid: uid, guid: guid, name: scopeName)
    }

    private func fetchMore(_ scope: SearchScope) {
        Task {
            switch scope {
            case .conversations: await store.fetchMoreConversations()
            case .messages: await store.fetchMoreMessages()
            }
        }
    }

    /// Rows are pure values; callbacks are SDK objects, as Android and v5 both do. A miss means
    /// the row left between render and tap — doing nothing is correct.
    private func forward(_ conversation: ChatConversation) {
        guard let handler = onConversationClick,
              let raw = store.sdkConversation(for: conversation.id) else { return }
        handler(raw)
    }

    private func forward(_ entry: SearchMessageEntry) {
        guard let handler = onMessageClick,
              let raw = store.sdkMessage(for: entry.id) else { return }
        handler(raw)
    }
}
