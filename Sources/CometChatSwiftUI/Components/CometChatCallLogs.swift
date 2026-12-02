import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif
import CometChatCore

/// **The connected call log** — the component an integrator uses.
///
/// Owns a `CallLogsStore` (paging, refresh when a call ends or the socket reconnects) and
/// renders the pure `CometChatUI.CometChatCallLogs` with the result. All appearance lives in the
/// pure layer; nothing is duplicated here.
///
/// ```swift
/// CometChatCallLogs(onItemClick: { log in path.append(log) })   // push CometChatCallLogDetails
/// ```
///
/// ## The surface rule
///
/// A connected component exposes its pure component's **entire** surface, plus data. What this
/// layer adds: `store`, `callLogRequestBuilder`, `imageSource` and `embedsNavigationStack`.
/// Rows are Kit values (`ChatCallLog`), not the Calls SDK's `CallLog` (plan D12);
/// `store.sdkCallLog(for:)` hands back the SDK object.
///
/// ## The call-back button
///
/// * **A 1:1 log** rings its counterpart with the log's call type by default (plan D6), on the
///   outgoing screen — `.cometChatCallPresenter()`'s when it is installed, else this list's own.
/// * **A group log** shows the button only when `onCallIconClick` is set (D13).
/// * `onCallIconClick` replaces the default on every row.
///
/// `onItemClick` has no default: navigation is the host's. `onLoad`, `onEmpty` and `onError`
/// are the store's — `onError` also hears a failed refresh that keeps the rows (ledger CA8).
///
/// Shares its name with the pure component in `CometChatUI`; a file importing both qualifies.
public struct CometChatCallLogs: View {

    @State private var store: CallLogsStore
    /// The list's own cover for the call-back's call, when no root presenter is installed.
    @State var cover = CallCoverState()
    @Environment(\.cometChatCallCoordinator) private var injectedCoordinator

    // Data
    private let callLogRequestBuilder: CallLogsQuery?
    private let imageSource: any ImageSource
    private let embedsNavigationStack: Bool
    // The pure surface
    private let style: CometChatCallLogsStyle
    private let title: String?
    private let hideToolbar: Bool
    private let hideBackButton: Bool
    private let hideTitle: Bool
    private let overflowMenu: (() -> AnyView)?
    private let hideSeparator: Bool
    private let hideLoadingState: Bool
    private let hideEmptyState: Bool
    private let hideErrorState: Bool
    private let dateTimeFormatter: (any CometChatDateTimeFormatter)?
    private let loadingView: (() -> AnyView)?
    private let emptyView: (() -> AnyView)?
    private let errorView: ((@escaping () -> Void) -> AnyView)?
    private let listItemView: ((ChatCallLog) -> AnyView)?
    private let leadingView: ((ChatCallLog) -> AnyView)?
    private let titleView: ((ChatCallLog) -> AnyView)?
    private let subtitleView: ((ChatCallLog) -> AnyView)?
    private let trailingView: ((ChatCallLog) -> AnyView)?
    private let incomingCallIcon: (() -> AnyView)?
    private let outgoingCallIcon: (() -> AnyView)?
    private let missedCallIcon: (() -> AnyView)?
    private let audioCallIcon: (() -> AnyView)?
    private let videoCallIcon: (() -> AnyView)?
    private let options: ((ChatCallLog) -> [MenuOption])?
    private let addOptions: ((ChatCallLog) -> [MenuOption])?
    // Callbacks
    private let onItemClick: ((ChatCallLog) -> Void)?
    private let onItemLongClick: ((ChatCallLog) -> Void)?
    private let onCallIconClick: ((ChatCallLog) -> Void)?
    private let onBack: (() -> Void)?
    private let onError: ((CometChatError) -> Void)?
    private let onLoad: (([ChatCallLog]) -> Void)?
    private let onEmpty: (() -> Void)?
    private let onOptionSelected: ((ChatCallLog, MenuOption) -> Void)?

    /// - Parameters:
    ///   - store: inject one to seed state or share it — Compose's `viewModel`.
    ///   - callLogRequestBuilder: what every page comes from, the first included (ledger CA1).
    ///     A value, so yours is never changed (CA2).
    ///   - onCallIconClick: the call-back button on every row. Unset, a 1:1 log rings (D6) and
    ///     a group log has no button (D13).
    ///   - embedsNavigationStack: the list draws a system navigation bar, which needs a stack.
    ///     Pass `false` when the host already has one — to push `CometChatCallLogDetails`, say.
    ///   - imageSource: defaults to a shared cached loader.
    public init(
        store: CallLogsStore? = nil,
        callLogRequestBuilder: CallLogsQuery? = nil,
        style: CometChatCallLogsStyle = .init(),
        title: String? = nil,
        hideToolbar: Bool = false,
        // Hidden by default: the call log is a tab's root (CA55).
        hideBackButton: Bool = true,
        hideTitle: Bool = false,
        overflowMenu: (() -> AnyView)? = nil,
        // Hidden by default: the Kotlin View toolkit's behaviour, and v5's look (CA52).
        hideSeparator: Bool = true,
        hideLoadingState: Bool = false,
        hideEmptyState: Bool = false,
        hideErrorState: Bool = false,
        dateTimeFormatter: (any CometChatDateTimeFormatter)? = nil,
        embedsNavigationStack: Bool = true,
        imageSource: any ImageSource = CometChatSharedImageSource(),
        loadingView: (() -> AnyView)? = nil,
        emptyView: (() -> AnyView)? = nil,
        errorView: ((_ retry: @escaping () -> Void) -> AnyView)? = nil,
        listItemView: ((ChatCallLog) -> AnyView)? = nil,
        leadingView: ((ChatCallLog) -> AnyView)? = nil,
        titleView: ((ChatCallLog) -> AnyView)? = nil,
        subtitleView: ((ChatCallLog) -> AnyView)? = nil,
        trailingView: ((ChatCallLog) -> AnyView)? = nil,
        incomingCallIcon: (() -> AnyView)? = nil,
        outgoingCallIcon: (() -> AnyView)? = nil,
        missedCallIcon: (() -> AnyView)? = nil,
        audioCallIcon: (() -> AnyView)? = nil,
        videoCallIcon: (() -> AnyView)? = nil,
        options: ((ChatCallLog) -> [MenuOption])? = nil,
        addOptions: ((ChatCallLog) -> [MenuOption])? = nil,
        onItemClick: ((ChatCallLog) -> Void)? = nil,
        onItemLongClick: ((ChatCallLog) -> Void)? = nil,
        onCallIconClick: ((ChatCallLog) -> Void)? = nil,
        onBack: (() -> Void)? = nil,
        onError: ((CometChatError) -> Void)? = nil,
        onLoad: (([ChatCallLog]) -> Void)? = nil,
        onEmpty: (() -> Void)? = nil,
        onOptionSelected: ((ChatCallLog, MenuOption) -> Void)? = nil
    ) {
        // Callbacks are NOT assigned to the store here: `State(wrappedValue:)` keeps only the
        // first init's value, so they would land on a store that is thrown away.
        _store = State(wrappedValue: store ?? CallLogsStore())
        self.callLogRequestBuilder = callLogRequestBuilder
        self.imageSource = imageSource; self.embedsNavigationStack = embedsNavigationStack
        self.style = style; self.title = title
        self.hideToolbar = hideToolbar; self.hideBackButton = hideBackButton; self.hideTitle = hideTitle
        self.overflowMenu = overflowMenu; self.hideSeparator = hideSeparator
        self.hideLoadingState = hideLoadingState; self.hideEmptyState = hideEmptyState
        self.hideErrorState = hideErrorState; self.dateTimeFormatter = dateTimeFormatter
        self.loadingView = loadingView; self.emptyView = emptyView; self.errorView = errorView
        self.listItemView = listItemView; self.leadingView = leadingView; self.titleView = titleView
        self.subtitleView = subtitleView; self.trailingView = trailingView
        self.incomingCallIcon = incomingCallIcon; self.outgoingCallIcon = outgoingCallIcon
        self.missedCallIcon = missedCallIcon; self.audioCallIcon = audioCallIcon
        self.videoCallIcon = videoCallIcon
        self.options = options; self.addOptions = addOptions
        self.onItemClick = onItemClick; self.onItemLongClick = onItemLongClick
        self.onCallIconClick = onCallIconClick; self.onBack = onBack
        self.onError = onError; self.onLoad = onLoad; self.onEmpty = onEmpty
        self.onOptionSelected = onOptionSelected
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
        let coordinator = CallCoordinator.resolved(injectedCoordinator)
        return pureList(coordinator: coordinator)
            .cometChatImageSource(imageSource)
            // Above the list, never in a row (CometChatSwiftUI.md §4).
            .modifier(ComponentCallCover(cover: cover, coordinator: coordinator))
            .task { connect() }
            .onChange(of: callLogRequestBuilder) { _, query in
                if let query { store.set(query: query) }
            }
    }

    /// The pure list over the store's values. `onError`, `onLoad` and `onEmpty` are not handed
    /// down: the store fires them (`connect()`), and the pure list never would.
    func pureList(coordinator: CallCoordinator) -> CometChatUI.CometChatCallLogs {
        let store = store
        return CometChatUI.CometChatCallLogs(
            state: store.state,
            style: style,
            title: title,
            hideToolbar: hideToolbar,
            hideBackButton: hideBackButton,
            hideTitle: hideTitle,
            overflowMenu: overflowMenu,
            hideSeparator: hideSeparator,
            hideLoadingState: hideLoadingState,
            hideEmptyState: hideEmptyState,
            hideErrorState: hideErrorState,
            dateTimeFormatter: dateTimeFormatter,
            loadingView: loadingView,
            emptyView: emptyView,
            errorView: errorView,
            listItemView: listItemView,
            leadingView: leadingView,
            titleView: titleView,
            subtitleView: subtitleView,
            trailingView: trailingView,
            incomingCallIcon: incomingCallIcon,
            outgoingCallIcon: outgoingCallIcon,
            missedCallIcon: missedCallIcon,
            audioCallIcon: audioCallIcon,
            videoCallIcon: videoCallIcon,
            options: options,
            addOptions: addOptions,
            onItemClick: onItemClick,
            onItemLongClick: onItemLongClick,
            onCallIconClick: onCallIconClick,
            onBack: onBack,
            onError: nil,
            onLoad: nil,
            onEmpty: nil,
            onLoadMore: { Task { await store.fetchNext() } },
            onRetry: { store.retry() },
            onRefresh: { await store.refresh() },
            onOptionSelected: onOptionSelected,
            defaultCallBack: { callBack($0, coordinator: coordinator) })
    }

    /// Callbacks, then the query, **then** `start()` — so page one comes from the integrator's
    /// query. `start()` is idempotent, so the list does not reload when it comes back (CA11).
    func connect() {
        // Only what the view was given: an injected store keeps its own callbacks.
        if let onLoad { store.onLoad = onLoad }
        if let onEmpty { store.onEmpty = onEmpty }
        if let onError { store.onError = onError }
        if let callLogRequestBuilder { store.set(query: callLogRequestBuilder) }
        store.start()
    }

    /// Plan D6: the call-back rings a 1:1 log's counterpart with the log's call type — through
    /// the coordinator, as the call buttons' calls go, onto the outgoing screen. The pure list
    /// never hands this a group log (D13).
    func callBack(_ log: ChatCallLog, coordinator: CallCoordinator) {
        let party = log.counterpart
        guard !party.isGroup else { return }
        let user = CometChatSDK.User(uid: party.id, name: party.name)
        user.avatar = party.avatarURL?.absoluteString
        cover.present(.outgoing(coordinator.placeCall(to: user, kind: log.kind)), on: coordinator)
    }
}
