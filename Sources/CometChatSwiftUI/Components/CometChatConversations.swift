import SwiftUI
import CometChatSDK
// Separate module under SwiftPM; the SAME module in the CocoaPods build, where
// the pure layer ships inside this pod. canImport resolves both without a fork.
#if canImport(CometChatUI)
import CometChatUI
#endif

/// **The connected Conversations screen** — the component an integrator uses.
///
/// Owns a `ConversationsStore` (fetching, listeners, merge rules) and renders the
/// pure `CometChatUI.CometChatConversations` with the result. All appearance
/// lives in the pure layer; nothing is duplicated here.
///
/// ```swift
/// CometChatConversations { conversation in
///     navigate(to: conversation)          // an SDK ChatConversation, as on Android
/// }
/// ```
///
/// ## The surface rule
///
/// **A connected component exposes its pure component's entire surface, plus
/// data — never a subset** (plan CV7.6). This was violated once: L2 shipped 17 of
/// L1's 41 parameters and none of the view slots, because the surface was built
/// up from what the sample app happened to need instead of down from L1's
/// contract. All 24 components inherit this rule.
///
/// ## Naming
///
/// Shares its name with the pure component in `CometChatUI`, matching Android
/// where `CometChatConversations` *is* the connected component. Swift resolves by
/// module, so importing both requires qualifying `CometChatUI.CometChatConversations`.
///
/// ## Callbacks speak SDK types
///
/// `onItemClick` hands back `CometChatSDK.Conversation`, not our value type,
/// because a tap handler almost always needs the real object to open a message
/// screen with. Parity with Android, plan §5.
public struct CometChatConversations: View {

    @State private var store: ConversationsStore

    // Two-way state is a BINDING when the integrator supplies one, internal
    // `@State` otherwise. SwiftUI's own `List(selection:)` and `.searchable(text:)`
    // are bindings, and without them there is no way to clear a search, restore a
    // query, preselect rows, or clear a selection after acting on it — a
    // functional gap, not only an idiom one.
    @State private var internalSearchText = ""
    @State private var internalSelection: Set<String> = []
    private let searchTextBinding: Binding<String>?
    private let selectionBinding: Binding<Set<String>>?

    private var searchText: Binding<String> { searchTextBinding ?? $internalSearchText }
    private var selection: Binding<Set<String>> { selectionBinding ?? $internalSelection }

    // ── Toolbar ──────────────────────────────────────────────────────────────
    private let title: String?
    private let style: CometChatConversationsStyle
    private let hideToolbar: Bool
    private let hideBackIcon: Bool
    private let overflowMenu: (() -> AnyView)?

    // ── Search ───────────────────────────────────────────────────────────────
    private let hideSearchBox: Bool
    private let searchPlaceholderText: String?
    private let hideSearchEndIcon: Bool

    // ── Visibility ───────────────────────────────────────────────────────────
    private let selectionMode: SelectionMode
    private let hideUserStatus: Bool
    private let hideGroupType: Bool
    private let hideReceipts: Bool
    private let hideSeparator: Bool
    private let hideDeleteOption: Bool
    private let hidePinOption: Bool
    private let embedsNavigationStack: Bool
    private let hideLoadingState: Bool
    private let hideEmptyState: Bool
    private let hideErrorState: Bool

    // ── Formatting & media ───────────────────────────────────────────────────
    private let dateFormat: DateFormatter?
    private let dateTimeFormatter: (any CometChatDateTimeFormatter)?
    /// `nil` means "the default chain", which is a `CometChatMentionsFormatter` — what both
    /// Android toolkits install when the parameter is left alone (C:180, K:240).
    private let textFormatters: [any CometChatTextFormatter]?
    private let mentionAllLabelId: String?
    private let mentionAllLabel: String?
    private let disableSoundForMessages: Bool
    private let customSoundForMessages: URL?
    private let imageSource: any ImageSource

    // ── Slots ────────────────────────────────────────────────────────────────
    private let itemView: ((ChatConversation, Bool) -> AnyView)?
    private let leadingView: ((ChatConversation) -> AnyView)?
    private let titleView: ((ChatConversation) -> AnyView)?
    private let subtitleView: ((ChatConversation) -> AnyView)?
    private let trailingView: ((ChatConversation) -> AnyView)?
    private let loadingView: (() -> AnyView)?
    private let emptyView: (() -> AnyView)?
    private let errorView: ((@escaping () -> Void) -> AnyView)?

    // ── Menus ────────────────────────────────────────────────────────────────
    private let options: ((ChatConversation) -> [MenuOption])?
    private let addOptions: ((ChatConversation) -> [MenuOption])?

    // ── Callbacks ────────────────────────────────────────────────────────────
    private let onItemClick: ((CometChatSDK.Conversation) -> Void)?
    private let onItemLongClick: ((CometChatSDK.Conversation) -> Void)?
    private let onSelection: ((Set<String>) -> Void)?
    private let onOptionSelected: ((CometChatSDK.Conversation, MenuOption) -> Void)?
    private let onSearchClick: (() -> Void)?
    private let onBack: (() -> Void)?
    private let onError: ((CometChatError) -> Void)?
    private let onLoad: (([CometChatSDK.Conversation]) -> Void)?
    private let onEmpty: (() -> Void)?

    /// - Parameters:
    ///   - store: inject one to seed state, share it across screens, or supply a
    ///     subclass. Android's `conversationListViewModel`.
    ///   - policy: behaviour hooks — Android's `open fun` overrides expressed as a
    ///     value (§14.7 D1). Ignored when `store` is supplied, since that store
    ///     already carries its own.
    ///   - imageSource: defaults to a shared cached loader. Without one the Kit
    ///     falls back to `NoImageSource` and every avatar renders as initials.
    public init(
        store: ConversationsStore? = nil,
        searchText: Binding<String>? = nil,
        selection: Binding<Set<String>>? = nil,
        pageSize: Int = 30,
        policy: ConversationsPolicy = .default,
        conversationsRequestBuilder: (() -> ConversationRequest.ConversationRequestBuilder)? = nil,
        title: String? = nil,
        style: CometChatConversationsStyle = .init(),
        hideToolbar: Bool = false,
        hideBackIcon: Bool = true,
        overflowMenu: (() -> AnyView)? = nil,
        hideSearchBox: Bool = false,
        searchPlaceholderText: String? = nil,
        hideSearchEndIcon: Bool = false,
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
        hideDeleteOption: Bool = false,
        hidePinOption: Bool = false,
        embedsNavigationStack: Bool = true,
        hideLoadingState: Bool = false,
        hideEmptyState: Bool = false,
        hideErrorState: Bool = false,
        dateFormat: DateFormatter? = nil,
        dateTimeFormatter: (any CometChatDateTimeFormatter)? = nil,
        textFormatters: [any CometChatTextFormatter]? = nil,
        mentionAllLabelId: String? = nil,
        mentionAllLabel: String? = nil,
        /// Android parity: these live on the component, not only on the store.
        /// An integrator following Android's docs looks for them here.
        disableSoundForMessages: Bool = false,
        customSoundForMessages: URL? = nil,
        imageSource: any ImageSource = CometChatSharedImageSource(),
        itemView: ((ChatConversation, _ isSelected: Bool) -> AnyView)? = nil,
        leadingView: ((ChatConversation) -> AnyView)? = nil,
        titleView: ((ChatConversation) -> AnyView)? = nil,
        subtitleView: ((ChatConversation) -> AnyView)? = nil,
        trailingView: ((ChatConversation) -> AnyView)? = nil,
        loadingView: (() -> AnyView)? = nil,
        emptyView: (() -> AnyView)? = nil,
        errorView: ((_ retry: @escaping () -> Void) -> AnyView)? = nil,
        options: ((ChatConversation) -> [MenuOption])? = nil,
        addOptions: ((ChatConversation) -> [MenuOption])? = nil,
        onItemClick: ((CometChatSDK.Conversation) -> Void)? = nil,
        onItemLongClick: ((CometChatSDK.Conversation) -> Void)? = nil,
        onSelection: ((Set<String>) -> Void)? = nil,
        onOptionSelected: ((CometChatSDK.Conversation, MenuOption) -> Void)? = nil,
        onSearchClick: (() -> Void)? = nil,
        onBack: (() -> Void)? = nil,
        onLoad: (([CometChatSDK.Conversation]) -> Void)? = nil,
        onEmpty: (() -> Void)? = nil,
        onError: ((CometChatError) -> Void)? = nil
    ) {
        _store = State(wrappedValue: store ?? ConversationsStore(
            pageSize: pageSize, policy: policy,
            conversationsRequestBuilder: conversationsRequestBuilder))
        // NOT assigned here. `State(wrappedValue:)` keeps only the value from the
        // FIRST init; every later init builds a store that is immediately
        // discarded. Assigning the callbacks there would set them on the throwaway
        // and leave the live store's stale. They are applied in `body` instead.
        self.onLoad = onLoad
        self.onEmpty = onEmpty

        self.searchTextBinding = searchText
        self.selectionBinding = selection
        self.title = title; self.style = style
        self.hideToolbar = hideToolbar; self.hideBackIcon = hideBackIcon
        self.overflowMenu = overflowMenu
        self.hideSearchBox = hideSearchBox
        self.searchPlaceholderText = searchPlaceholderText
        self.hideSearchEndIcon = hideSearchEndIcon
        self.selectionMode = selectionMode
        self.hideUserStatus = hideUserStatus; self.hideGroupType = hideGroupType
        self.hideReceipts = hideReceipts; self.hideSeparator = hideSeparator
        self.hideDeleteOption = hideDeleteOption
        self.hidePinOption = hidePinOption
        self.embedsNavigationStack = embedsNavigationStack
        self.hideLoadingState = hideLoadingState
        self.hideEmptyState = hideEmptyState
        self.hideErrorState = hideErrorState
        self.dateFormat = dateFormat
        self.dateTimeFormatter = dateTimeFormatter
        self.textFormatters = textFormatters
        self.mentionAllLabelId = mentionAllLabelId
        self.mentionAllLabel = mentionAllLabel
        self.disableSoundForMessages = disableSoundForMessages
        self.customSoundForMessages = customSoundForMessages
        self.imageSource = imageSource
        self.itemView = itemView; self.leadingView = leadingView
        self.titleView = titleView; self.subtitleView = subtitleView
        self.trailingView = trailingView
        self.loadingView = loadingView; self.emptyView = emptyView
        self.errorView = errorView
        self.options = options; self.addOptions = addOptions
        self.onItemClick = onItemClick; self.onItemLongClick = onItemLongClick
        self.onSelection = onSelection
        self.onOptionSelected = onOptionSelected
        self.onSearchClick = onSearchClick
        self.onBack = onBack
        self.onError = onError
    }

    public var body: some View {
        // A `.navigationBar` chrome needs a stack around it, exactly as v5's controller needs a
        // `UINavigationController` — and v5 does nothing without one. The component supplies
        // its own by default so it works standalone; an integrator who already has a stack
        // passes `embedsNavigationStack: false` and keeps theirs (chrome.md §3).
        if embedsNavigationStack {
            NavigationStack { list }
        } else {
            list
        }
    }

    private var list: some View {
        CometChatUI.CometChatConversations(
            state: store.state,
            selection: selection.wrappedValue,
            style: style,
            title: title,
            hideToolbar: hideToolbar,
            hideSearchBox: hideSearchBox,
            searchText: searchText.wrappedValue,
            searchPlaceholderText: searchPlaceholderText,
            hideSearchEndIcon: hideSearchEndIcon,
            hideBackIcon: hideBackIcon,
            hideDeleteOption: hideDeleteOption,
            hidePinOption: hidePinOption,
            // Read every render: the SDK answers `false` until app settings arrive, so a value
            // captured once leaves the affordance permanently missing (SDK doc comment).
            isPinEnabled: store.isPinConversationEnabled,
            selectionMode: selectionMode,
            hideUserStatus: hideUserStatus,
            hideGroupType: hideGroupType,
            hideReceipts: hideReceipts,
            hideSeparator: hideSeparator,
            hideLoadingState: hideLoadingState,
            hideEmptyState: hideEmptyState,
            hideErrorState: hideErrorState,
            dateFormat: dateFormat,
            dateTimeFormatter: dateTimeFormatter,
            textFormatters: resolvedTextFormatters,
            mentionAllLabelId: mentionAllLabelId,
            mentionAllLabel: mentionAllLabel,
            scrollToTopToken: store.scrollToTopToken,
            overflowMenu: overflowMenu,
            itemView: itemView,
            leadingView: leadingView,
            titleView: titleView,
            subtitleView: subtitleView,
            trailingView: trailingView,
            loadingView: loadingView,
            emptyView: emptyView,
            errorView: errorView,
            options: options,
            addOptions: addOptions,
            onItemClick: { forward($0, to: onItemClick) },
            onItemLongClick: { forward($0, to: onItemLongClick) },
            // Plan D8: `onSelection` is the toolbar's submit, fired once with the whole set;
            // the binding update is its own callback. v6 called the integrator's handler on
            // every toggle (android-bugs C10).
            onSelection: onSelection,
            onSelectionChange: { selection.wrappedValue = $0 },
            onSearchClick: onSearchClick,
            onLoadMore: { Task { await store.loadMore() } },
            onRetry: { Task { await store.refresh() } },
            // Pull to refresh keeps the rows while page one reloads, as v5 and Users do: `refresh()`
            // blanks the list to `.loading`, which swaps it for the shimmer mid-pull (ENG-57996).
            onRefresh: { await store.refreshKeepingRows() },
            onDelete: { conversation in
                Task {
                    do { try await store.delete(conversation) }
                    catch let error as CometChatError { onError?(error) }
                    catch { onError?(.unknown) }
                }
            },
            onPin: { conversation in
                Task {
                    do { try await store.pin(conversation) }
                    catch let error as CometChatError { onError?(error) }
                    catch { onError?(.unknown) }
                }
            },
            onUnpin: { conversation in
                Task {
                    do { try await store.unpin(conversation) }
                    catch let error as CometChatError { onError?(error) }
                    catch { onError?(.unknown) }
                }
            },
            onBack: onBack,
            onOptionSelected: { conversation, option in
                guard let raw = store.sdkConversation(for: conversation.id) else { return }
                onOptionSelected?(raw, option)
            }
        )
        .cometChatImageSource(imageSource)
        .cometChatConnectionNotice(store.connectionNotice)
        .task {
            // Only what the view was given: a store handed in carries its integrator's own
            // callbacks and custom sound, and a nil from the view must not erase them (the
            // Users list's S4; Android's component never puts these on its view model at all, and
            // sets the custom sound only when there is one).
            if let onLoad { store.onLoad = onLoad }
            if let onEmpty { store.onEmpty = onEmpty }
            // Previously `onError` fired for deletes only, while fetch failures
            // went to `.error` state and nowhere else — so a caller wiring up
            // logging silently got half the failures.
            if let onError { store.onError = onError }
            store.disableSoundForMessages = disableSoundForMessages
            if let customSoundForMessages { store.customSoundForMessages = customSoundForMessages }
            // The preview's formatter chain runs where the row is mapped — the store — so the
            // fetch and every realtime re-map read a mention as `@Name` (ENG-40717). Set before
            // `start()` so the first page maps with it; `nil` leaves the store's own chain.
            if let textFormatters { store.textFormatters = textFormatters }
            if let mentionAllLabelId, let mentionAllLabel {
                store.setMentionAllLabel(id: mentionAllLabelId, label: mentionAllLabel)
            }
            store.start()
        }
    }

    /// Android's default chain: a `CometChatMentionsFormatter`, so `<@uid:…>` tokens in a
    /// preview read as names rather than as wire format (C:180–186, K:240). Passing an empty
    /// array is how an integrator asks for none. The store's, so the pure view is handed the
    /// chain the rows were actually mapped with.
    private var resolvedTextFormatters: [any CometChatTextFormatter] {
        textFormatters ?? store.effectiveTextFormatters
    }

    /// Rows are pure values; callbacks are SDK objects. The store holds the
    /// mapping. A miss means the row was removed between render and tap, in
    /// which case doing nothing is the correct response.
    private func forward(_ conversation: ChatConversation,
                         to handler: ((CometChatSDK.Conversation) -> Void)?) {
        guard let handler, let raw = store.sdkConversation(for: conversation.id) else { return }
        handler(raw)
    }
}
