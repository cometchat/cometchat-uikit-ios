import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif

/// The users list, connected — the pure list over a `UsersStore`, with Compose's parameters
/// (C:102–149) and callbacks that speak SDK types.
///
/// ```swift
/// CometChatUsers(onItemClick: { user in openChat(with: user) })
/// ```
///
/// The behaviour is Android's view model's, through the store: a live search in the navigation
/// bar, 300 ms after the last keystroke; an online user moves to the top; each return to the
/// screen asks for the next page, and leaving it clears the selection
/// (plans/ios-uikit-v6-users-parity/plan.md §4).
public struct CometChatUsers: View {

    @State private var store: UsersStore
    @State private var connection = UsersConnection()
    @Environment(\.dismiss) private var dismiss

    // Two-way search text: a BINDING when the integrator supplies one, internal `@State`
    // otherwise — see the connected conversations list for why.
    @State private var internalSearchText = ""
    private let searchTextBinding: Binding<String>?
    private var searchText: Binding<String> { searchTextBinding ?? $internalSearchText }

    // Data
    private let usersRequestBuilder: UsersRequest.UsersRequestBuilder?
    private let searchRequestBuilder: UsersRequest.UsersRequestBuilder?
    private let searchKeyword: String?
    private let imageSource: any ImageSource
    private let embedsNavigationStack: Bool
    // The pure surface
    private let style: CometChatUsersStyle
    private let title: String?
    private let hideToolbar: Bool
    private let hideBackIcon: Bool
    private let hideTitle: Bool
    private let overflowMenu: (() -> AnyView)?
    private let hideSearchBox: Bool
    private let searchPlaceholderText: String?
    private let selectionMode: SelectionMode
    private let hideStatusIndicator: Bool
    private let hideStickyHeader: Bool
    private let hideSeparator: Bool
    private let hideLoadingState: Bool
    private let hideEmptyState: Bool
    private let hideErrorState: Bool
    private let loadingView: (() -> AnyView)?
    private let emptyView: (() -> AnyView)?
    private let errorView: ((@escaping () -> Void) -> AnyView)?
    private let itemView: ((ChatUser, Bool) -> AnyView)?
    private let leadingView: ((ChatUser) -> AnyView)?
    private let titleView: ((ChatUser) -> AnyView)?
    private let subtitleView: ((ChatUser) -> AnyView)?
    private let trailingView: ((ChatUser) -> AnyView)?
    private let options: ((ChatUser) -> [MenuOption])?
    private let addOptions: ((ChatUser) -> [MenuOption])?
    // Callbacks
    private let onItemClick: ((CometChatSDK.User) -> Void)?
    private let onItemLongClick: ((CometChatSDK.User) -> Void)?
    private let onOptionSelected: ((CometChatSDK.User, MenuOption) -> Void)?
    private let onError: ((CometChatError) -> Void)?
    private let onLoad: (([CometChatSDK.User]) -> Void)?
    private let onEmpty: (() -> Void)?
    private let onBackPress: (() -> Void)?
    private let onSelection: (([CometChatSDK.User]) -> Void)?
    private let onSelectionChange: (([CometChatSDK.User]) -> Void)?
    private let onSearchTextChange: ((String) -> Void)?

    /// - Parameters:
    ///   - store: the view model. `nil` makes one this view owns.
    ///   - usersRequestBuilder: the request every page comes from — the instance, as Android
    ///     keeps it. Set later, it applies from the next page on: nothing is cleared or
    ///     refetched (Kotlin's rule; ledger US24).
    ///   - searchRequestBuilder: what a search uses; the list's builder when `nil`.
    ///   - searchKeyword: put in the field and searched for.
    ///   - hideSeparator: hidden by default — the Kotlin View toolkit's (K:158) and v5's look.
    ///   - itemView: replaces the whole row. The Kit wires **no** tap, long press or selection
    ///     to it — the view handles its own (both Android toolkits; ledger US4).
    ///   - onSelection: the selection bar's tick, with the selection. It and the mode stay.
    ///   - onSelectionChange: every change of the selection, and its value each time the screen
    ///     appears (K:490–497).
    ///   - onBackPress: the back button, when shown. `nil` dismisses the screen.
    public init(
        store: UsersStore? = nil,
        usersRequestBuilder: UsersRequest.UsersRequestBuilder? = nil,
        searchRequestBuilder: UsersRequest.UsersRequestBuilder? = nil,
        searchKeyword: String? = nil,
        searchText: Binding<String>? = nil,
        imageSource: any ImageSource = CometChatSharedImageSource(),
        embedsNavigationStack: Bool = true,
        style: CometChatUsersStyle = .init(),
        title: String? = nil,
        hideToolbar: Bool = false,
        hideBackIcon: Bool = true,
        hideTitle: Bool = false,
        overflowMenu: (() -> AnyView)? = nil,
        hideSearchBox: Bool = false,
        searchPlaceholderText: String? = nil,
        selectionMode: SelectionMode = .disabled,
        hideStatusIndicator: Bool = false,
        hideStickyHeader: Bool = false,
        hideSeparator: Bool = true,
        hideLoadingState: Bool = false,
        hideEmptyState: Bool = false,
        hideErrorState: Bool = false,
        loadingView: (() -> AnyView)? = nil,
        emptyView: (() -> AnyView)? = nil,
        errorView: ((_ retry: @escaping () -> Void) -> AnyView)? = nil,
        itemView: ((ChatUser, _ isSelected: Bool) -> AnyView)? = nil,
        leadingView: ((ChatUser) -> AnyView)? = nil,
        titleView: ((ChatUser) -> AnyView)? = nil,
        subtitleView: ((ChatUser) -> AnyView)? = nil,
        trailingView: ((ChatUser) -> AnyView)? = nil,
        options: ((ChatUser) -> [MenuOption])? = nil,
        addOptions: ((ChatUser) -> [MenuOption])? = nil,
        onItemClick: ((CometChatSDK.User) -> Void)? = nil,
        onItemLongClick: ((CometChatSDK.User) -> Void)? = nil,
        onOptionSelected: ((CometChatSDK.User, MenuOption) -> Void)? = nil,
        onError: ((CometChatError) -> Void)? = nil,
        onLoad: (([CometChatSDK.User]) -> Void)? = nil,
        onEmpty: (() -> Void)? = nil,
        onBackPress: (() -> Void)? = nil,
        onSelection: (([CometChatSDK.User]) -> Void)? = nil,
        onSelectionChange: (([CometChatSDK.User]) -> Void)? = nil,
        onSearchTextChange: ((String) -> Void)? = nil
    ) {
        // Callbacks are NOT assigned to the store here: `State(wrappedValue:)` keeps only the
        // first init's value, so they would land on a store that is thrown away.
        _store = State(wrappedValue: store ?? UsersStore())
        self.searchTextBinding = searchText
        self.usersRequestBuilder = usersRequestBuilder
        self.searchRequestBuilder = searchRequestBuilder
        self.searchKeyword = searchKeyword
        self.imageSource = imageSource; self.embedsNavigationStack = embedsNavigationStack
        self.style = style; self.title = title
        self.hideToolbar = hideToolbar; self.hideBackIcon = hideBackIcon; self.hideTitle = hideTitle
        self.overflowMenu = overflowMenu
        self.hideSearchBox = hideSearchBox; self.searchPlaceholderText = searchPlaceholderText
        self.selectionMode = selectionMode
        self.hideStatusIndicator = hideStatusIndicator; self.hideStickyHeader = hideStickyHeader
        self.hideSeparator = hideSeparator
        self.hideLoadingState = hideLoadingState; self.hideEmptyState = hideEmptyState
        self.hideErrorState = hideErrorState
        self.loadingView = loadingView; self.emptyView = emptyView; self.errorView = errorView
        self.itemView = itemView; self.leadingView = leadingView; self.titleView = titleView
        self.subtitleView = subtitleView; self.trailingView = trailingView
        self.options = options; self.addOptions = addOptions
        self.onItemClick = onItemClick; self.onItemLongClick = onItemLongClick
        self.onOptionSelected = onOptionSelected
        self.onError = onError; self.onLoad = onLoad; self.onEmpty = onEmpty
        self.onBackPress = onBackPress; self.onSelection = onSelection
        self.onSelectionChange = onSelectionChange
        self.onSearchTextChange = onSearchTextChange
    }

    public var body: some View {
        // The system navigation bar needs a stack around it, as v5's controller needs a
        // `UINavigationController`. The component supplies its own by default.
        if embedsNavigationStack {
            NavigationStack { list }
        } else {
            list
        }
    }

    private var list: some View {
        CometChatUI.CometChatUsers(
            state: store.state,
            selection: store.selectedIDs,
            style: style,
            title: title,
            hideToolbar: hideToolbar,
            hideBackIcon: hideBackIcon,
            hideTitle: hideTitle,
            overflowMenu: overflowMenu,
            hideSearchBox: hideSearchBox,
            searchText: searchText.wrappedValue,
            searchPlaceholderText: searchPlaceholderText,
            selectionMode: selectionMode,
            hideStatusIndicator: hideStatusIndicator,
            hideStickyHeader: hideStickyHeader,
            hideSeparator: hideSeparator,
            hideLoadingState: hideLoadingState,
            hideEmptyState: hideEmptyState,
            hideErrorState: hideErrorState,
            loadingView: loadingView,
            emptyView: emptyView,
            errorView: errorView,
            itemView: itemView,
            leadingView: leadingView,
            titleView: titleView,
            subtitleView: subtitleView,
            trailingView: trailingView,
            options: options,
            addOptions: addOptions,
            onItemClick: onItemClick.map { handler in { user in sdk(user).map(handler) } },
            onItemLongClick: onItemLongClick.map { handler in { user in sdk(user).map(handler) } },
            onBack: onBackPress ?? { dismiss() },
            onSelection: { _ in onSelection?(store.selectedUsers) },
            onSelectionChange: { store.setSelection($0) },
            onSearchTextChange: { text in
                searchText.wrappedValue = text
                onSearchTextChange?(text)
                store.search(text)
            },
            onLoadMore: { store.fetchUsers() },
            onRetry: { store.retry() },
            onRefresh: { await store.refreshList()?.value },
            onOptionSelected: { user, option in
                guard let raw = store.sdkUser(for: user.id) else { return }
                onOptionSelected?(raw, option)
            }
        )
        .cometChatImageSource(imageSource)
        .cometChatConnectionNotice(store.connectionNotice)
        // Android's view fetches on entering the window and clears the selection on leaving it
        // (K:1096–1107) — `onAppear` / `onDisappear` are those two moments here.
        .onAppear {
            connection.connect(store, usersRequestBuilder: usersRequestBuilder,
                               searchRequestBuilder: searchRequestBuilder,
                               onLoad: onLoad, onEmpty: onEmpty, onError: onError,
                               onSelectionChange: onSelectionChange)
            store.attachView()
            if connection.takeKeyword(searchKeyword) { applyKeyword(searchKeyword) }
        }
        .onDisappear { store.detachView() }
        .onChange(of: searchKeyword) { _, keyword in applyKeyword(keyword) }
    }

    /// Compose's `LaunchedEffect(searchKeyword)` (C:195–200): into the field, and searched for.
    private func applyKeyword(_ keyword: String?) {
        guard let keyword else { return }
        searchText.wrappedValue = keyword
        store.search(keyword.isEmpty ? nil : keyword)
    }

    /// Rows and slots are pure values; callbacks are handed SDK objects. A miss means the row is
    /// gone, or the store is seeded and holds none — nothing is called then.
    private func sdk(_ user: ChatUser) -> CometChatSDK.User? { store.sdkUser(for: user.id) }
}

/// What "connected" means for the users list, apart from drawing: the order things are handed
/// to the store in. A class of its own so it can be tested without a view.
@MainActor
final class UsersConnection {
    private var connectedStore: ObjectIdentifier?
    private var handedUsersBuilder: ObjectIdentifier?
    private var handedSearchBuilder: ObjectIdentifier?
    private var keywordTaken = false

    /// Callbacks — each only when given, so a store handed in keeps the integrator's own — then
    /// the builders, so the first page comes from the integrator's. A builder is handed over
    /// again only when it is a different instance.
    func connect(_ store: UsersStore,
                 usersRequestBuilder: UsersRequest.UsersRequestBuilder?,
                 searchRequestBuilder: UsersRequest.UsersRequestBuilder?,
                 onLoad: (([CometChatSDK.User]) -> Void)?, onEmpty: (() -> Void)?,
                 onError: ((CometChatError) -> Void)?,
                 onSelectionChange: (([CometChatSDK.User]) -> Void)?) {
        if let onLoad { store.onLoad = onLoad }
        if let onEmpty { store.onEmpty = onEmpty }
        if let onError { store.onError = onError }
        if let onSelectionChange { store.onSelectionChange = onSelectionChange }

        if connectedStore != ObjectIdentifier(store) {
            connectedStore = ObjectIdentifier(store)
            handedUsersBuilder = nil
            handedSearchBuilder = nil
        }
        if let usersRequestBuilder, handedUsersBuilder != ObjectIdentifier(usersRequestBuilder) {
            handedUsersBuilder = ObjectIdentifier(usersRequestBuilder)
            store.setUsersRequestBuilder(usersRequestBuilder)
        }
        let search = searchRequestBuilder.map(ObjectIdentifier.init)
        if search != handedSearchBuilder {
            handedSearchBuilder = search
            store.setSearchRequestBuilder(searchRequestBuilder)
        }
    }

    /// `true` once, for a keyword the screen was opened with.
    func takeKeyword(_ keyword: String?) -> Bool {
        guard keyword != nil, !keywordTaken else { return false }
        keywordTaken = true
        return true
    }
}
