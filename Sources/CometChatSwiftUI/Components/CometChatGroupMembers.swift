import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif

/// **The connected group-members list** — the component an integrator uses.
///
/// Owns a `GroupMembersStore` (fetching, search, kick, ban, scope change, the SDK's group and
/// presence callbacks, the Kit's events) and renders the pure
/// `CometChatUI.CometChatGroupMembers` with the result. All appearance lives in the pure
/// layer; nothing is duplicated here.
///
/// ```swift
/// CometChatGroupMembers(group: group, onItemClick: { member in
///     openProfile(of: member)        // an SDK GroupMember, as on Android
/// })
/// ```
///
/// ## The surface rule
///
/// A connected component exposes its pure component's **entire** surface, plus data. What this
/// layer adds: `group` as an SDK `Group`, `store`, the two request builders, `excludeOwner`,
/// `searchKeyword`, the two bindings, `imageSource`, `embedsNavigationStack`, and callbacks in
/// SDK types.
///
/// ## It behaves as iOS v5's list does
///
/// The request builders shape the request; who may kick, ban or change a scope is read off
/// the viewer's own row; a failed action leaves the list as it was and shows a snackbar.
///
/// Shares its name with the pure component in `CometChatUI`; a file importing both qualifies.
public struct CometChatGroupMembers: View {

    @State private var store: GroupMembersStore

    /// A seam for tests: called once `.task` has applied the view's parameters to the store, so a test
    /// awaits it instead of a clock. Internal, never part of the API.
    var onParametersApplied: (() -> Void)?
    func parametersApplied(_ perform: @escaping () -> Void) -> Self {
        var copy = self
        copy.onParametersApplied = perform
        return copy
    }
    @State private var connection = GroupMembersConnection()
    /// The selection is this layer's, not the store's: it survives a refresh, keyed by uid.
    @State private var selectionState = GroupMembersSelection()

    @State private var internalSearchText = ""
    private let searchTextBinding: Binding<String>?
    private let selectionBinding: Binding<Set<String>>?

    private var searchText: Binding<String> { searchTextBinding ?? $internalSearchText }

    // Data
    private let group: CometChatSDK.Group
    private let groupMembersRequestBuilder: GroupMembersRequest.GroupMembersRequestBuilder?
    private let searchRequestBuilder: GroupMembersRequest.GroupMembersRequestBuilder?
    private let excludeOwner: Bool
    private let searchKeyword: String?
    private let imageSource: any ImageSource
    private let embedsNavigationStack: Bool
    // The pure surface
    private let style: CometChatGroupMembersStyle
    private let title: String?
    private let hideToolbar: Bool
    private let hideBackButton: Bool
    private let overflowMenu: (() -> AnyView)?
    private let hideSearch: Bool
    private let searchPlaceholderText: String?
    private let selectionMode: SelectionMode
    private let furtherSelectionEnabled: Bool
    private let hideSeparator: Bool
    private let hideUserStatus: Bool
    private let disableKick: Bool
    private let disableBan: Bool
    private let disableChangeScope: Bool
    private let hideLoadingState: Bool
    private let hideEmptyState: Bool
    private let hideErrorState: Bool
    private let loadingView: (() -> AnyView)?
    private let emptyView: (() -> AnyView)?
    private let errorView: ((GroupMembersError) -> AnyView)?
    private let listItemView: ((ChatGroupMember, Bool) -> AnyView)?
    private let leadingView: ((ChatGroupMember) -> AnyView)?
    private let titleView: ((ChatGroupMember) -> AnyView)?
    private let subtitleView: ((ChatGroupMember) -> AnyView)?
    private let tailView: ((ChatGroupMember) -> AnyView)?
    private let options: ((ChatGroupMember) -> [MenuOption])?
    private let addOptions: ((ChatGroupMember) -> [MenuOption])?
    // Callbacks
    private let onItemClick: ((CometChatSDK.GroupMember) -> Void)?
    private let onItemLongClick: ((CometChatSDK.GroupMember) -> Void)?
    private let onOptionSelected: ((CometChatSDK.GroupMember, MenuOption) -> Void)?
    private let onSelection: ((Set<String>) -> Void)?
    private let onBack: (() -> Void)?
    private let onError: ((CometChatError) -> Void)?
    private let onSearchTextChange: ((String) -> Void)?

    /// - Parameters:
    ///   - group: the group whose members are listed. Its owner decides the "Owner" chip and,
    ///     with the rows loaded so far, which actions each row offers.
    ///   - store: inject one to seed state, share it across screens, or supply a subclass —
    ///     Compose's `viewModel`.
    ///   - groupMembersRequestBuilder: the request the list pages on — 30 a page by default.
    ///   - searchRequestBuilder: the request a search runs on; the list builder when `nil`.
    ///   - excludeOwner: hides the owner's row.
    ///   - searchKeyword: puts the keyword in the field, whose change searches for it.
    ///   - furtherSelectionEnabled: off, a tap can deselect a member and cannot select another.
    ///   - onSelection: called from the selection bar's tick with the selected uids. Bind
    ///     `selection` to follow each change. `store.sdkMember(for:)` gives the SDK object.
    ///     The bar's cross clears the selection and leaves selection mode.
    ///   - embedsNavigationStack: the list draws a system navigation bar, which needs a stack.
    ///     Pass `false` when the host already has one.
    public init(
        group: CometChatSDK.Group,
        store: GroupMembersStore? = nil,
        searchText: Binding<String>? = nil,
        selection: Binding<Set<String>>? = nil,
        groupMembersRequestBuilder: GroupMembersRequest.GroupMembersRequestBuilder? = nil,
        searchRequestBuilder: GroupMembersRequest.GroupMembersRequestBuilder? = nil,
        excludeOwner: Bool = false,
        style: CometChatGroupMembersStyle = .init(),
        title: String? = nil,
        hideToolbar: Bool = false,
        // Shown by default, as v5's Cancel is; it calls `onBack`, or dismisses when there is none.
        hideBackButton: Bool = false,
        overflowMenu: (() -> AnyView)? = nil,
        hideSearch: Bool = false,
        searchPlaceholderText: String? = nil,
        searchKeyword: String? = nil,
        selectionMode: SelectionMode = .disabled,
        furtherSelectionEnabled: Bool = true,
        hideSeparator: Bool = true,
        hideUserStatus: Bool = false,
        disableKick: Bool = false,
        disableBan: Bool = false,
        disableChangeScope: Bool = false,
        hideLoadingState: Bool = false,
        hideEmptyState: Bool = false,
        hideErrorState: Bool = false,
        embedsNavigationStack: Bool = true,
        imageSource: any ImageSource = CometChatSharedImageSource(),
        loadingView: (() -> AnyView)? = nil,
        emptyView: (() -> AnyView)? = nil,
        errorView: ((GroupMembersError) -> AnyView)? = nil,
        listItemView: ((ChatGroupMember, _ isSelected: Bool) -> AnyView)? = nil,
        leadingView: ((ChatGroupMember) -> AnyView)? = nil,
        titleView: ((ChatGroupMember) -> AnyView)? = nil,
        subtitleView: ((ChatGroupMember) -> AnyView)? = nil,
        tailView: ((ChatGroupMember) -> AnyView)? = nil,
        options: ((ChatGroupMember) -> [MenuOption])? = nil,
        addOptions: ((ChatGroupMember) -> [MenuOption])? = nil,
        onItemClick: ((CometChatSDK.GroupMember) -> Void)? = nil,
        onItemLongClick: ((CometChatSDK.GroupMember) -> Void)? = nil,
        onOptionSelected: ((CometChatSDK.GroupMember, MenuOption) -> Void)? = nil,
        onSelection: ((Set<String>) -> Void)? = nil,
        onBack: (() -> Void)? = nil,
        onError: ((CometChatError) -> Void)? = nil,
        onSearchTextChange: ((String) -> Void)? = nil
    ) {
        // Callbacks are NOT assigned to the store here: `State(wrappedValue:)` keeps only the
        // first init's value, so they would land on a store that is thrown away.
        _store = State(wrappedValue: store ?? GroupMembersStore())
        self.group = group
        self.searchTextBinding = searchText; self.selectionBinding = selection
        self.groupMembersRequestBuilder = groupMembersRequestBuilder
        self.searchRequestBuilder = searchRequestBuilder
        self.excludeOwner = excludeOwner; self.searchKeyword = searchKeyword
        self.imageSource = imageSource; self.embedsNavigationStack = embedsNavigationStack
        self.style = style; self.title = title
        self.hideToolbar = hideToolbar; self.hideBackButton = hideBackButton
        self.overflowMenu = overflowMenu
        self.hideSearch = hideSearch; self.searchPlaceholderText = searchPlaceholderText
        self.selectionMode = selectionMode; self.furtherSelectionEnabled = furtherSelectionEnabled
        self.hideSeparator = hideSeparator; self.hideUserStatus = hideUserStatus
        self.disableKick = disableKick; self.disableBan = disableBan
        self.disableChangeScope = disableChangeScope
        self.hideLoadingState = hideLoadingState; self.hideEmptyState = hideEmptyState
        self.hideErrorState = hideErrorState
        self.loadingView = loadingView; self.emptyView = emptyView; self.errorView = errorView
        self.listItemView = listItemView; self.leadingView = leadingView; self.titleView = titleView
        self.subtitleView = subtitleView; self.tailView = tailView
        self.options = options; self.addOptions = addOptions
        self.onItemClick = onItemClick; self.onItemLongClick = onItemLongClick
        self.onOptionSelected = onOptionSelected; self.onSelection = onSelection
        self.onBack = onBack; self.onError = onError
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
        CometChatUI.CometChatGroupMembers(
            // The store's copy once it has one: a kick lowers its count and an ownership
            // change moves the "Owner" chip.
            group: store.chatGroup ?? ConversationMapper.map(group),
            state: store.state,
            dialog: store.dialog,
            viewerUID: store.viewerUID,
            selection: selectionState.ids,
            style: style,
            title: title,
            hideToolbar: hideToolbar,
            hideBackButton: hideBackButton,
            overflowMenu: overflowMenu,
            hideSearch: hideSearch,
            searchText: searchText.wrappedValue,
            searchPlaceholderText: searchPlaceholderText,
            selectionMode: selectionState.mode,
            furtherSelectionEnabled: furtherSelectionEnabled,
            isActionInFlight: store.isLoading,
            hideSeparator: hideSeparator,
            hideUserStatus: hideUserStatus,
            disableKick: disableKick,
            disableBan: disableBan,
            disableChangeScope: disableChangeScope,
            hideLoadingState: hideLoadingState,
            hideEmptyState: hideEmptyState,
            hideErrorState: hideErrorState,
            loadingView: loadingView,
            emptyView: emptyView,
            errorView: errorView,
            listItemView: listItemView,
            leadingView: leadingView,
            titleView: titleView,
            subtitleView: subtitleView,
            tailView: tailView,
            options: options,
            addOptions: addOptions,
            // `nil` stays `nil`: the pure layer decides what a tap and a long press do from
            // whether a handler was given at all.
            onItemClick: onItemClick.map { handler in { forward($0, to: handler) } },
            onItemLongClick: onItemLongClick.map { handler in { forward($0, to: handler) } },
            onBack: onBack,
            onSelection: onSelection,
            onSearchTextChange: { text in
                searchText.wrappedValue = text
                connection.searchTextChanged(text, store: store, report: onSearchTextChange)
            },
            onSelectionChange: { select($0) },
            onSelectionDiscard: {
                selectionState.discard()
                selectionBinding?.wrappedValue = []
            },
            onLoadMore: { Task { await store.fetchGroupMembers() } },
            // v5's Retry: the loading state, then the fetch again.
            onRetry: { Task { await store.retry() } },
            onKick: { store.showKickConfirmation($0) },
            onBan: { store.showBanConfirmation($0) },
            onChangeScope: { store.showScopeSelection($0) },
            onOptionSelected: { member, option in
                guard let raw = store.sdkMember(for: member.id) else { return }
                onOptionSelected?(raw, option)
            },
            onKickConfirmed: { member in act(on: member) { await store.kick($0) } },
            onBanConfirmed: { member in act(on: member) { await store.ban($0) } },
            onScopeSelected: { member, scope in act(on: member) { await store.changeScope($0, to: scope) } },
            onDialogDismiss: { store.dismissDialog() }
        )
        .cometChatImageSource(imageSource)
        .cometChatConnectionNotice(store.connectionNotice)
        // A failed kick, ban or scope change, and the viewer being banned, are snackbars.
        .cometChatToast(Binding(get: { store.toast }, set: { store.toast = $0 }))
        // The builders, the group and `excludeOwner` go to the store, then it fetches (v5's
        // `init(group:groupMembersRequestBuilder:)`). Keyed on the group, so another group
        // reconnects.
        .task(id: group.guid) {
            defer { onParametersApplied?() }
            if let onError { store.onError = onError }   // an injected store keeps its own
            let isFirst = connection.connect(
                store, group: group, groupMembersRequestBuilder: groupMembersRequestBuilder,
                searchRequestBuilder: searchRequestBuilder, excludeOwner: excludeOwner)
            guard isFirst else { return }
            selectionState = GroupMembersSelection(mode: selectionMode,
                                                   ids: (selectionBinding?.wrappedValue ?? []).sorted(),
                                                   furtherSelectionEnabled: furtherSelectionEnabled)
            if let searchKeyword { applyKeyword(searchKeyword) }
        }
        .onChange(of: excludeOwner) { _, exclude in store.setExcludeOwner(exclude) }
        // A new mode starts with nothing selected.
        .onChange(of: selectionMode) { _, mode in
            selectionState.setMode(mode)
            selectionBinding?.wrappedValue = []
        }
        // A member who is no longer listed is no longer selected (v5 `remove(groupMember:)`).
        .onChange(of: furtherSelectionEnabled) { _, enabled in
            selectionState.furtherSelectionEnabled = enabled
        }
        .onChange(of: store.itemCount) { _, _ in
            let listed = Set(store.items.compactMap(\.uid)).union(store.state.members.map(\.id))
            selectionState.keep(only: listed)
            if let binding = selectionBinding, binding.wrappedValue != selectionState.ids {
                binding.wrappedValue = selectionState.ids
            }
        }
        .onChange(of: selectionBinding?.wrappedValue) { _, ids in
            if let ids, ids != selectionState.ids { selectionState.replace(ids) }
        }
        .onChange(of: searchKeyword) { _, keyword in
            if let keyword { applyKeyword(keyword) }
        }
    }

    private func select(_ ids: Set<String>) {
        selectionState.replace(ids)
        selectionBinding?.wrappedValue = selectionState.ids
    }

    /// The keyword goes into the field, and the field's change searches.
    private func applyKeyword(_ keyword: String) {
        searchText.wrappedValue = keyword
        connection.searchTextChanged(keyword, store: store, report: onSearchTextChange)
    }

    /// Rows are pure values; callbacks and the store's actions take SDK objects. A miss means
    /// the row was removed between render and tap — doing nothing is correct.
    private func forward(_ member: ChatGroupMember, to handler: (CometChatSDK.GroupMember) -> Void) {
        guard let raw = store.sdkMember(for: member.id) else { return }
        handler(raw)
    }

    private func act(on member: ChatGroupMember,
                     _ action: @escaping @MainActor (CometChatSDK.GroupMember) async -> Void) {
        guard let raw = store.sdkMember(for: member.id) else {
            store.dismissDialog()
            return
        }
        Task { await action(raw) }
    }
}

/// What "connected" means for the members list, apart from drawing: what is handed to the
/// store and when, and the search field's wait. A class of its own so both can be tested
/// without a view.
@MainActor
final class GroupMembersConnection {
    private var connectedTo: (store: ObjectIdentifier, guid: String)?
    private var searchTask: Task<Void, Never>?
    /// The field's debounce clock. Replaced by tests.
    var sleep: (Duration) async throws -> Void = { try await Task.sleep(for: $0) }

    /// The builders first, then the group, then the first fetch — v5's
    /// `init(group:groupMembersRequestBuilder:)`, where the group only builds a default
    /// request when no builder is set. Once per store and group.
    /// - Returns: `true` the first time this store is connected to this group.
    @discardableResult
    func connect(_ store: GroupMembersStore, group: CometChatSDK.Group,
                 groupMembersRequestBuilder: GroupMembersRequest.GroupMembersRequestBuilder?,
                 searchRequestBuilder: GroupMembersRequest.GroupMembersRequestBuilder?,
                 excludeOwner: Bool) -> Bool {
        let id = ObjectIdentifier(store)
        guard connectedTo?.store != id || connectedTo?.guid != group.guid else { return false }
        connectedTo = (id, group.guid)
        store.setGroup(group)
        if let groupMembersRequestBuilder { store.setGroupMembersRequestBuilder(groupMembersRequestBuilder) }
        if let searchRequestBuilder { store.setSearchRequestBuilder(searchRequestBuilder) }
        store.setExcludeOwner(excludeOwner)
        Task { await store.fetchGroupMembers() }
        return true
    }

    /// The field changed. A search runs 600 ms after the last keystroke (Android's two 300 ms
    /// waits, as one); an emptied field ends the search at once.
    func searchTextChanged(_ text: String, store: GroupMembersStore, report: ((String) -> Void)?) {
        searchTask?.cancel()
        searchTask = nil
        guard !text.isEmpty else {
            report?("")
            store.search(nil)
            return
        }
        let sleep = self.sleep
        searchTask = Task { [weak self] in
            try? await sleep(.milliseconds(600))
            guard !Task.isCancelled, self != nil else { return }
            report?(text)
            store.search(text)
        }
    }

    /// Waits for a pending field search — for tests.
    func waitForIdle() async { await searchTask?.value }
}
