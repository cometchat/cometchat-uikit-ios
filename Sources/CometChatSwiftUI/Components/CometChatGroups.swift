import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif

/// **The connected groups list** — the component an integrator uses.
///
/// Owns a `GroupsStore` (fetching, search, the SDK's group callbacks, the Kit's events) and
/// renders the pure `CometChatUI.CometChatGroups` with the result. All appearance lives in the
/// pure layer; nothing is duplicated here.
///
/// ```swift
/// CometChatGroups(onItemClick: { group in
///     openChat(with: group)          // an SDK Group, as on Android
/// })
/// ```
///
/// ## The surface rule
///
/// A connected component exposes its pure component's **entire** surface, plus data. What this
/// layer adds: `store`, the two request builders, `searchKeyword`, `initialSelectedGroups`,
/// the two bindings, `imageSource`, `embedsNavigationStack`, and callbacks in SDK types.
///
/// ## A tap joins
///
/// A tap on a joined group is `onItemClick`. On a public group the user is not in, the group
/// is joined under a "Joining Group" alert and then handed to `onItemClick`; a failure is
/// `onError`'s. On a password group the user is not in it is `onItemClick` too — check
/// `hasJoined`, ask the password, and call `store.join(_:password:)`.
///
/// Shares its name with the pure component in `CometChatUI`; a file importing both qualifies.
public struct CometChatGroups: View {

    @State private var store: GroupsStore
    @State private var connection = GroupsConnection()

    // Two-way state is a BINDING when the integrator supplies one, internal `@State`
    // otherwise — see the connected conversations list for why.
    @State private var internalSearchText = ""
    @State private var internalSelection: Set<String> = []
    private let searchTextBinding: Binding<String>?
    private let selectionBinding: Binding<Set<String>>?

    private var searchText: Binding<String> { searchTextBinding ?? $internalSearchText }
    private var selection: Binding<Set<String>> { selectionBinding ?? $internalSelection }

    // Data
    private let groupsRequestBuilder: GroupsRequest.GroupsRequestBuilder?
    private let searchRequestBuilder: GroupsRequest.GroupsRequestBuilder?
    private let searchKeyword: String?
    private let initialSelectedGroups: [CometChatSDK.Group]?
    private let imageSource: any ImageSource
    private let embedsNavigationStack: Bool
    // The pure surface
    private let style: CometChatGroupsStyle
    private let title: String?
    private let hideToolbar: Bool
    private let hideBackIcon: Bool
    private let hideTitle: Bool
    private let hideToolbarSeparator: Bool
    private let overflowMenu: (() -> AnyView)?
    private let hideSearchBox: Bool
    private let searchPlaceholderText: String?
    private let selectionMode: SelectionMode
    private let hideGroupType: Bool
    private let hideSeparator: Bool
    private let hideLoadingState: Bool
    private let hideEmptyState: Bool
    private let hideErrorState: Bool
    private let loadingView: (() -> AnyView)?
    private let emptyView: (() -> AnyView)?
    private let errorView: ((@escaping () -> Void) -> AnyView)?
    private let itemView: ((ChatGroup, Bool) -> AnyView)?
    private let leadingView: ((ChatGroup) -> AnyView)?
    private let titleView: ((ChatGroup) -> AnyView)?
    private let subtitleView: ((ChatGroup) -> AnyView)?
    private let trailingView: ((ChatGroup) -> AnyView)?
    private let passwordGroupIcon: (() -> AnyView)?
    private let privateGroupIcon: (() -> AnyView)?
    private let options: ((ChatGroup) -> [MenuOption])?
    private let addOptions: ((ChatGroup) -> [MenuOption])?
    // Callbacks
    private let onItemClick: ((CometChatSDK.Group) -> Void)?
    private let onItemLongClick: ((CometChatSDK.Group) -> Void)?
    private let onOptionSelected: ((CometChatSDK.Group, MenuOption) -> Void)?
    private let onError: ((CometChatError) -> Void)?
    private let onLoad: (([CometChatSDK.Group]) -> Void)?
    private let onEmpty: (() -> Void)?
    private let onBack: (() -> Void)?
    private let onSelection: ((Set<String>) -> Void)?
    private let onSelectedItemProceed: (([CometChatSDK.Group]) -> Void)?
    private let onSearchTextChange: ((String) -> Void)?

    /// - Parameters:
    ///   - store: inject one to seed state, share it across screens, or supply a subclass —
    ///     Compose's `viewModel`.
    ///   - groupsRequestBuilder: what every page comes from, the first included. A search
    ///     uses it too, with the keyword, when no `searchRequestBuilder` is given.
    ///   - searchKeyword: puts the keyword in the field and searches for it.
    ///   - initialSelectedGroups: the selection to start with; in single mode only the first.
    ///   - onSelection: called with the selected guids each time a row is selected or
    ///     deselected. `store.sdkGroup(for:)` gives the SDK object for one.
    ///   - onSelectedItemProceed: called from the selection bar's tick with the selected
    ///     groups. The selection and the mode stay; the bar's cross clears the selection.
    ///   - embedsNavigationStack: the list draws a system navigation bar, which needs a stack.
    ///     Pass `false` when the host already has one.
    public init(
        store: GroupsStore? = nil,
        searchText: Binding<String>? = nil,
        selection: Binding<Set<String>>? = nil,
        groupsRequestBuilder: GroupsRequest.GroupsRequestBuilder? = nil,
        searchRequestBuilder: GroupsRequest.GroupsRequestBuilder? = nil,
        style: CometChatGroupsStyle = .init(),
        title: String? = nil,
        hideToolbar: Bool = false,
        hideBackIcon: Bool = true,
        hideTitle: Bool = false,
        hideToolbarSeparator: Bool = false,
        overflowMenu: (() -> AnyView)? = nil,
        hideSearchBox: Bool = false,
        searchPlaceholderText: String? = nil,
        searchKeyword: String? = nil,
        selectionMode: SelectionMode = .disabled,
        initialSelectedGroups: [CometChatSDK.Group]? = nil,
        hideGroupType: Bool = false,
        // Hidden by default: the Kotlin View toolkit's behaviour, and v5's look (GR16).
        hideSeparator: Bool = true,
        hideLoadingState: Bool = false,
        hideEmptyState: Bool = false,
        hideErrorState: Bool = false,
        embedsNavigationStack: Bool = true,
        imageSource: any ImageSource = CometChatSharedImageSource(),
        loadingView: (() -> AnyView)? = nil,
        emptyView: (() -> AnyView)? = nil,
        errorView: ((_ retry: @escaping () -> Void) -> AnyView)? = nil,
        itemView: ((ChatGroup, _ isSelected: Bool) -> AnyView)? = nil,
        leadingView: ((ChatGroup) -> AnyView)? = nil,
        titleView: ((ChatGroup) -> AnyView)? = nil,
        subtitleView: ((ChatGroup) -> AnyView)? = nil,
        trailingView: ((ChatGroup) -> AnyView)? = nil,
        passwordGroupIcon: (() -> AnyView)? = nil,
        privateGroupIcon: (() -> AnyView)? = nil,
        options: ((ChatGroup) -> [MenuOption])? = nil,
        addOptions: ((ChatGroup) -> [MenuOption])? = nil,
        onItemClick: ((CometChatSDK.Group) -> Void)? = nil,
        onItemLongClick: ((CometChatSDK.Group) -> Void)? = nil,
        onOptionSelected: ((CometChatSDK.Group, MenuOption) -> Void)? = nil,
        onError: ((CometChatError) -> Void)? = nil,
        onLoad: (([CometChatSDK.Group]) -> Void)? = nil,
        onEmpty: (() -> Void)? = nil,
        onBack: (() -> Void)? = nil,
        onSelection: ((Set<String>) -> Void)? = nil,
        onSelectedItemProceed: (([CometChatSDK.Group]) -> Void)? = nil,
        onSearchTextChange: ((String) -> Void)? = nil
    ) {
        // Callbacks are NOT assigned to the store here: `State(wrappedValue:)` keeps only the
        // first init's value, so they would land on a store that is thrown away.
        _store = State(wrappedValue: store ?? GroupsStore())
        self.searchTextBinding = searchText; self.selectionBinding = selection
        self.groupsRequestBuilder = groupsRequestBuilder
        self.searchRequestBuilder = searchRequestBuilder
        self.searchKeyword = searchKeyword; self.initialSelectedGroups = initialSelectedGroups
        self.imageSource = imageSource; self.embedsNavigationStack = embedsNavigationStack
        self.style = style; self.title = title
        self.hideToolbar = hideToolbar; self.hideBackIcon = hideBackIcon; self.hideTitle = hideTitle
        self.hideToolbarSeparator = hideToolbarSeparator; self.overflowMenu = overflowMenu
        self.hideSearchBox = hideSearchBox; self.searchPlaceholderText = searchPlaceholderText
        self.selectionMode = selectionMode
        self.hideGroupType = hideGroupType; self.hideSeparator = hideSeparator
        self.hideLoadingState = hideLoadingState; self.hideEmptyState = hideEmptyState
        self.hideErrorState = hideErrorState
        self.loadingView = loadingView; self.emptyView = emptyView; self.errorView = errorView
        self.itemView = itemView; self.leadingView = leadingView; self.titleView = titleView
        self.subtitleView = subtitleView; self.trailingView = trailingView
        self.passwordGroupIcon = passwordGroupIcon; self.privateGroupIcon = privateGroupIcon
        self.options = options; self.addOptions = addOptions
        self.onItemClick = onItemClick; self.onItemLongClick = onItemLongClick
        self.onOptionSelected = onOptionSelected
        self.onError = onError; self.onLoad = onLoad; self.onEmpty = onEmpty
        self.onBack = onBack; self.onSelection = onSelection
        self.onSelectedItemProceed = onSelectedItemProceed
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
        CometChatUI.CometChatGroups(
            state: store.state,
            selection: selection.wrappedValue,
            style: style,
            title: title,
            hideToolbar: hideToolbar,
            hideBackIcon: hideBackIcon,
            hideTitle: hideTitle,
            hideToolbarSeparator: hideToolbarSeparator,
            overflowMenu: overflowMenu,
            hideSearchBox: hideSearchBox,
            searchText: searchText.wrappedValue,
            searchPlaceholderText: searchPlaceholderText,
            selectionMode: selectionMode,
            hideGroupType: hideGroupType,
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
            passwordGroupIcon: passwordGroupIcon,
            privateGroupIcon: privateGroupIcon,
            options: options,
            addOptions: addOptions,
            onItemClick: onItemClick.map { handler in { forward($0, to: handler) } },
            onItemLongClick: onItemLongClick.map { handler in { forward($0, to: handler) } },
            onBack: onBack,
            onSelection: onSelection,
            onSelectedItemProceed: { ids in
                onSelectedItemProceed?(ids.compactMap { store.sdkGroup(for: $0) })
            },
            onJoinGroup: { group in
                guard let raw = store.sdkGroup(for: group.id) else { return }
                Task {
                    if let joined = await store.joinFromTap(raw) { onItemClick?(joined) }
                }
            },
            joinStatus: store.joinStatus,
            onSearchTextChange: { text in
                searchText.wrappedValue = text
                connection.searchTextChanged(text, store: store, report: onSearchTextChange)
            },
            scrollToTopToken: store.scrollToTopToken,
            onSelectionChange: { selection.wrappedValue = $0 },
            onLoadMore: { Task { await store.fetchGroups() } },
            onRetry: { store.retry() },
            onRefresh: { await store.refreshList() },
            onOptionSelected: { group, option in
                guard let raw = store.sdkGroup(for: group.id) else { return }
                onOptionSelected?(raw, option)
            }
        )
        .cometChatImageSource(imageSource)
        .cometChatConnectionNotice(store.connectionNotice)
        .task {
            let isFirst = connection.connect(
                store, groupsRequestBuilder: groupsRequestBuilder,
                searchRequestBuilder: searchRequestBuilder,
                onLoad: onLoad, onEmpty: onEmpty, onError: onError)
            guard isFirst else { return }
            selection.wrappedValue = GroupsConnection.initialSelection(
                initialSelectedGroups, mode: selectionMode, current: selection.wrappedValue)
            if let searchKeyword { applyKeyword(searchKeyword) }
        }
        .onChange(of: searchKeyword) { _, keyword in
            if let keyword { applyKeyword(keyword) }
        }
    }

    /// The keyword goes into the field and is searched for at once (v5 `set(searchKeyword:)`).
    private func applyKeyword(_ keyword: String) {
        searchText.wrappedValue = keyword
        connection.searchNow(keyword, store: store)
    }

    /// Rows are pure values; callbacks are SDK objects. A miss means the row was removed
    /// between render and tap — doing nothing is correct.
    private func forward(_ group: ChatGroup, to handler: (CometChatSDK.Group) -> Void) {
        guard let raw = store.sdkGroup(for: group.id) else { return }
        handler(raw)
    }
}

/// What "connected" means for the groups list, apart from drawing: the order things are
/// handed to the store in, and the search field's own wait. A class of its own so both can be
/// tested without a view.
@MainActor
final class GroupsConnection {
    private var connectedStore: ObjectIdentifier?
    private var handedGroupsBuilder: ObjectIdentifier?
    private var handedSearchBuilder: ObjectIdentifier?
    private var searchTask: Task<Void, Never>?
    /// The field's debounce clock. Replaced by tests.
    var sleep: (Duration) async throws -> Void = { try await Task.sleep(for: $0) }

    /// Callbacks, then the builders, **then** `start()` — so the first page comes from the
    /// integrator's builder. Starting is once per store; a builder is handed over again only
    /// when it is a different instance.
    /// - Returns: `true` the first time a store is connected.
    @discardableResult
    func connect(_ store: GroupsStore,
                 groupsRequestBuilder: GroupsRequest.GroupsRequestBuilder?,
                 searchRequestBuilder: GroupsRequest.GroupsRequestBuilder?,
                 onLoad: (([CometChatSDK.Group]) -> Void)?, onEmpty: (() -> Void)?,
                 onError: ((CometChatError) -> Void)?) -> Bool {
        // Only what the view was given: an injected store keeps its own callbacks.
        if let onLoad { store.onLoad = onLoad }
        if let onEmpty { store.onEmpty = onEmpty }
        if let onError { store.onError = onError }

        let isFirst = connectedStore != ObjectIdentifier(store)
        if isFirst {
            connectedStore = ObjectIdentifier(store)
            handedGroupsBuilder = nil
            handedSearchBuilder = nil
        }
        if let groupsRequestBuilder, handedGroupsBuilder != ObjectIdentifier(groupsRequestBuilder) {
            handedGroupsBuilder = ObjectIdentifier(groupsRequestBuilder)
            store.setGroupsRequestBuilder(groupsRequestBuilder)
        }
        if let searchRequestBuilder, handedSearchBuilder != ObjectIdentifier(searchRequestBuilder) {
            handedSearchBuilder = ObjectIdentifier(searchRequestBuilder)
            store.setSearchRequestBuilder(searchRequestBuilder)
        }
        if isFirst { store.start() }
        return isFirst
    }

    /// The field changed. An emptied field shows the loaded list at once; anything else is
    /// searched for 600 ms after the last keystroke (Android's two 300 ms waits, as one).
    func searchTextChanged(_ text: String, store: GroupsStore, report: ((String) -> Void)?) {
        searchTask?.cancel()
        report?(text)
        guard !text.isEmpty else {
            searchTask = nil
            store.search(nil)
            return
        }
        let sleep = self.sleep
        searchTask = Task { [weak self] in
            try? await sleep(.milliseconds(600))
            guard !Task.isCancelled, self != nil else { return }
            store.search(text)
        }
    }

    /// A keyword set in code is searched for with no wait.
    func searchNow(_ keyword: String, store: GroupsStore) {
        searchTask?.cancel()
        store.search(keyword)
    }

    /// Waits for a pending field search — for tests.
    func waitForIdle() async { await searchTask?.value }

    /// Compose's rule for `initialSelectedGroups` (C:199–211): nothing outside selection mode,
    /// only the first in single mode, all of them in multiple.
    static func initialSelection(_ groups: [CometChatSDK.Group]?, mode: SelectionMode,
                                 current: Set<String>) -> Set<String> {
        guard let groups, mode != .disabled else { return current }
        switch mode {
        case .single:   return groups.first.map { [$0.guid] } ?? current
        case .multiple: return current.union(groups.map(\.guid))
        case .disabled: return current
        }
    }
}
