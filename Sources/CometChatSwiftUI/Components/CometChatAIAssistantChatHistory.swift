import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif

/// **The connected AI assistant chat history** — the component an integrator uses.
///
/// Owns an `AIAssistantChatHistoryStore` and renders the pure
/// `CometChatUI.CometChatAIAssistantChatHistory` with it (aiassistantchathistory/plan.md §6.1). All
/// appearance lives in the pure layer — including the glass path.
///
/// ```swift
/// NavigationStack {
///     CometChatAIAssistantChatHistory(user: agent,
///                                     onCloseClick: { dismiss() },
///                                     onNewChatClick: { startNewChat() },
///                                     onItemClick: { message in open(parent: message) })
/// }
/// ```
///
/// ## Names are Android's
///
/// Compose's `user`, `group`, `viewModel` (here `store`), `style`, `onCloseClick`,
/// `onNewChatClick`, `onItemClick`, `onItemLongClick`, `options`, `addOptions`
/// (`CometChatAIAssistantChatHistory.kt:75-95`); its `*StateView` slots take the Kit's
/// `loadingView` / `emptyView` / `errorView`, as every list here does. Plus the View toolkit's two
/// visibility switches as `hideEmptyState` / `hideErrorState`, `onOptionSelected` (Compose's
/// `MenuItem.onClick`) and `onError`. v5's vocabulary belongs to the UIKit toolkit.
///
/// ## Behaviour
///
/// Android's, defects included (android-bugs.md): the user scope fetches, the group scope does
/// not until something calls `store.fetchMessages()` (H1), the request is built once (H2), a page
/// loads when the user scrolls to within two rows of the end (H14), a failed page shows the error
/// state with no retry (H4, H17). Delete asks "Delete this conversation?" and a failure toasts
/// "Unable to delete conversation" (H15, H16). There is no request builder here — Android has
/// none (plan D12); reach `store.setMessagesRequestBuilder(_:)` if you must.
public struct CometChatAIAssistantChatHistory: View {

    @State private var store: AIAssistantChatHistoryStore
    /// The scope last handed to the store, so re-appearing (a chat pushed over the history and
    /// popped) does not call `setUser` again — which would fetch the next page (H3).
    @State private var applied = AppliedScope()

    // ── Compose's ─────────────────────────────────────────────────────────────
    private let user: User?
    private let group: CometChatSDK.Group?
    private let style: CometChatAIAssistantChatHistoryStyle
    private let onCloseClick: (() -> Void)?
    private let onNewChatClick: (() -> Void)?
    private let onItemClick: ((BaseMessage) -> Void)?
    private let onItemLongClick: ((BaseMessage) -> Void)?
    private let loadingView: (() -> AnyView)?
    private let emptyView: (() -> AnyView)?
    private let errorView: (() -> AnyView)?
    private let options: ((ChatHistoryEntry) -> [MenuOption])?
    private let addOptions: ((ChatHistoryEntry) -> [MenuOption])?
    // ── The View toolkit's and the Kit's ─────────────────────────────────────
    private let onOptionSelected: ((BaseMessage, MenuOption) -> Void)?
    private let hideEmptyState: Bool
    private let hideErrorState: Bool
    private let onError: ((CometChatError) -> Void)?

    /// - Parameters:
    ///   - store: Compose's `viewModel`; `nil` creates one. A seeded store renders its fixture and
    ///     never fetches. Keep one store per agent — the request is built once (H2).
    ///   - user: the agent whose history to show; set, it fetches the first page.
    ///   - group: a group scope — built, **not fetched** (H1).
    ///   - onCloseClick: the bar's `xmark`; it shows only when this is set.
    ///   - onNewChatClick: the New Chat bar.
    ///   - onItemClick: a row was tapped, with the conversation's root message.
    ///   - onItemLongClick: a row was long-pressed; set, it replaces the menu and the swipe (H11).
    ///   - options: replaces the option list; `addOptions` follows Delete.
    ///   - onOptionSelected: any option was chosen, with the row's message. Delete confirms first
    ///     either way.
    ///   - onError: a page failed (the screen shows the error state too).
    public init(store: AIAssistantChatHistoryStore? = nil,
                user: User? = nil,
                group: CometChatSDK.Group? = nil,
                style: CometChatAIAssistantChatHistoryStyle = .init(),
                onCloseClick: (() -> Void)? = nil,
                onNewChatClick: (() -> Void)? = nil,
                onItemClick: ((BaseMessage) -> Void)? = nil,
                onItemLongClick: ((BaseMessage) -> Void)? = nil,
                loadingView: (() -> AnyView)? = nil,
                emptyView: (() -> AnyView)? = nil,
                errorView: (() -> AnyView)? = nil,
                options: ((ChatHistoryEntry) -> [MenuOption])? = nil,
                addOptions: ((ChatHistoryEntry) -> [MenuOption])? = nil,
                onOptionSelected: ((BaseMessage, MenuOption) -> Void)? = nil,
                hideEmptyState: Bool = false,
                hideErrorState: Bool = false,
                onError: ((CometChatError) -> Void)? = nil) {
        _store = State(wrappedValue: store ?? AIAssistantChatHistoryStore())
        self.user = user
        self.group = group
        self.style = style
        self.onCloseClick = onCloseClick
        self.onNewChatClick = onNewChatClick
        self.onItemClick = onItemClick
        self.onItemLongClick = onItemLongClick
        self.loadingView = loadingView
        self.emptyView = emptyView
        self.errorView = errorView
        self.options = options
        self.addOptions = addOptions
        self.onOptionSelected = onOptionSelected
        self.hideEmptyState = hideEmptyState
        self.hideErrorState = hideErrorState
        self.onError = onError
    }

    public var body: some View {
        pure
            // Compose's `LaunchedEffect(viewModel, uid, guid)` and `DisposableEffect(viewModel)`:
            // the listeners for as long as the screen is up, the scope applied when it changes —
            // `setUser` then `setGroup`, as C `:101-104` — and only then.
            .task(id: ScopeKey(uid: user?.uid, guid: group?.guid)) {
                store.start()
                applyScope()
            }
            .onDisappear { store.stop() }
            .onChange(of: store.uiState) { _, state in
                if case .error(let error) = state { onError?(error) }
            }
    }

    /// The pure screen over the store — every carried parameter forwarded, the store-owned ones
    /// bound to it.
    var pure: CometChatUI.CometChatAIAssistantChatHistory {
        CometChatUI.CometChatAIAssistantChatHistory(
            state: store.uiState,
            sections: store.sections,
            style: style,
            onCloseClick: onCloseClick,
            onNewChatClick: onNewChatClick,
            onItemClick: { entry in forward(entry, to: onItemClick) },
            onItemLongClick: onItemLongClick.map { handler in { entry in forward(entry, to: handler) } },
            onDelete: { store.requestDelete($0) },
            onOptionSelected: { entry, option in
                guard let onOptionSelected, let raw = store.sdkMessage(for: entry.id) else { return }
                onOptionSelected(raw, option)
            },
            onScrollToEnd: { store.fetchMessages() },
            options: options,
            addOptions: addOptions,
            confirmation: store.deleteConfirmation,
            onConfirmDelete: { store.confirmDelete($0) },
            onDismissConfirmation: { store.dismissDeleteConfirmation() },
            toast: Binding(get: { store.toast }, set: { if $0 == nil { store.clearToast() } }),
            hideEmptyState: hideEmptyState,
            hideErrorState: hideErrorState,
            loadingView: loadingView,
            emptyView: emptyView,
            errorView: errorView)
    }

    /// Rows are values; callbacks are SDK objects. A miss — the row left between render and
    /// tap — does nothing.
    func forward(_ entry: ChatHistoryEntry, to handler: ((BaseMessage) -> Void)?) {
        guard let handler, let raw = store.sdkMessage(for: entry.id) else { return }
        handler(raw)
    }

    /// The scope, handed to the store only when it changed — `setUser` then `setGroup`.
    func applyScope() {
        let key = ScopeKey(uid: user?.uid, guid: group?.guid)
        guard applied.key != key else { return }
        applied.key = key
        if let user { store.setUser(user) }
        if let group { store.setGroup(group) }
    }

    /// What `.task(id:)` restarts on — Compose's effect keys.
    struct ScopeKey: Equatable {
        let uid: String?
        let guid: String?
    }

    /// A reference held by `@State`, so the guard survives re-renders without invalidating.
    final class AppliedScope { var key: ScopeKey? }

    // Test seams.
    var storeForTesting: AIAssistantChatHistoryStore { store }
}
