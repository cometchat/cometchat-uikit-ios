import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif

/// **The connected reaction list** — the people who reacted to a message, under a strip of tabs.
///
/// Owns a ``CometChatReactionListStore`` (or is given one), loads the message's reactions when it
/// appears, and renders the pure `CometChatUI.CometChatReactionList` with the store's values. All
/// appearance lives in the pure layer. Present it as a sheet and dismiss it on `onEmpty`:
///
/// ```swift
/// .sheet(item: $reactionsFor) { message in
///     CometChatReactionList(baseMessage: message, onEmpty: { reactionsFor = nil })
///         .presentationDetents([.medium])
///         .presentationDragIndicator(.visible)
/// }
/// ```
///
/// ## The Kotlin View toolkit's behaviour, defects included
///
/// - The sheet **opens on All**; `selectedReaction` is honoured because it is applied after the
///   message (RL2, RL-Q03).
/// - A tab tap **moves the underline only** — the rows change on the next scroll to the end
///   (RL1). Compose's fetch-on-tap is not this view's.
/// - The next page loads when the last row appears, with no end-of-list gate (RL8).
/// - Tapping my row removes the reaction **and** calls `onItemClick` (additive); a failed removal
///   is silent (RL23). After a removal the All count drops twice when my emoji had other reactors
///   (RL3).
/// - Nothing updates while open when someone else reacts (RL6).
public struct CometChatReactionList: View {

    @State private var store: CometChatReactionListStore

    private let baseMessage: BaseMessage
    private let reactionsRequestBuilder: ReactionsRequestBuilder?
    private let selectedReaction: String?
    private let style: CometChatReactionListStyle
    private let hideSeparator: Bool
    private let hideLoadingState: Bool
    private let hideErrorState: Bool
    private let errorText: String?
    private let loadingView: (() -> AnyView)?
    private let errorView: (() -> AnyView)?
    private let itemView: ((ReactedUser) -> AnyView)?
    private let leadingView: ((ReactedUser) -> AnyView)?
    private let titleView: ((ReactedUser) -> AnyView)?
    private let subtitleView: ((ReactedUser) -> AnyView)?
    private let trailingView: ((ReactedUser) -> AnyView)?
    private let onItemClick: ((CometChatSDK.Reaction, BaseMessage) -> Void)?
    private let onEmpty: (() -> Void)?
    private let onError: ((CometChatError) -> Void)?
    private let imageSource: any ImageSource

    /// Compose's 19 parameters less `modifier`, plus the Kotlin toolkit's `errorText` and
    /// `imageSource`.
    ///
    /// - Parameters:
    ///   - baseMessage: the message whose reactions to list.
    ///   - store: inject one to seed state, share it, or supply a subclass — Compose's
    ///     `viewModel`. By default the view makes its own, one per instance.
    ///   - reactionsRequestBuilder: the builder each tab's request starts from; pointed at the
    ///     message and the tab's emoji — and mutated per tab, never reset (RL20).
    ///   - selectedReaction: the tab to select once the message is set.
    ///   - style: the list's appearance.
    ///   - hideSeparator: hides the separators between rows (default `true`).
    ///   - hideLoadingState: loading draws nothing under the strip.
    ///   - hideErrorState: error draws nothing under the strip.
    ///   - errorText: replaces the default error text.
    ///   - loadingView: replaces the shimmer.
    ///   - errorView: replaces the error text.
    ///   - itemView: replaces a whole row; the row stays tappable.
    ///   - leadingView: replaces the avatar.
    ///   - titleView: replaces "You" or the name.
    ///   - subtitleView: replaces the line under the name.
    ///   - trailingView: replaces the emoji.
    ///   - onItemClick: a row was tapped — after the removal starts on my own row.
    ///   - onEmpty: the last reaction is gone; dismiss the sheet.
    ///   - onError: a fetch failed.
    ///   - imageSource: loads the avatars; defaults to the Kit's shared cached loader.
    public init(
        baseMessage: BaseMessage,
        store: CometChatReactionListStore? = nil,
        reactionsRequestBuilder: ReactionsRequestBuilder? = nil,
        selectedReaction: String? = nil,
        style: CometChatReactionListStyle = .init(),
        hideSeparator: Bool = true,
        hideLoadingState: Bool = false,
        hideErrorState: Bool = false,
        errorText: String? = nil,
        loadingView: (() -> AnyView)? = nil,
        errorView: (() -> AnyView)? = nil,
        itemView: ((ReactedUser) -> AnyView)? = nil,
        leadingView: ((ReactedUser) -> AnyView)? = nil,
        titleView: ((ReactedUser) -> AnyView)? = nil,
        subtitleView: ((ReactedUser) -> AnyView)? = nil,
        trailingView: ((ReactedUser) -> AnyView)? = nil,
        onItemClick: ((CometChatSDK.Reaction, BaseMessage) -> Void)? = nil,
        onEmpty: (() -> Void)? = nil,
        onError: ((CometChatError) -> Void)? = nil,
        imageSource: any ImageSource = CometChatSharedImageSource()
    ) {
        // Never loads here: `State(wrappedValue:)` keeps only the first initialiser's store, and
        // the store starts in `.task`.
        _store = State(wrappedValue: store ?? CometChatReactionListStore())
        self.baseMessage = baseMessage
        self.reactionsRequestBuilder = reactionsRequestBuilder
        self.selectedReaction = selectedReaction
        self.style = style
        self.hideSeparator = hideSeparator
        self.hideLoadingState = hideLoadingState
        self.hideErrorState = hideErrorState
        self.errorText = errorText
        self.loadingView = loadingView
        self.errorView = errorView
        self.itemView = itemView
        self.leadingView = leadingView
        self.titleView = titleView
        self.subtitleView = subtitleView
        self.trailingView = trailingView
        self.onItemClick = onItemClick
        self.onEmpty = onEmpty
        self.onError = onError
        self.imageSource = imageSource
    }

    /// The pure list over the store's values; loads when it appears, and reports `.empty` and
    /// `.error` once per change.
    public var body: some View {
        CometChatUI.CometChatReactionList(
            tabs: store.reactionHeaders,
            activeTabIndex: store.activeTabIndex,
            users: store.reactedUsers,
            uiState: store.uiState,
            style: style,
            hideSeparator: hideSeparator,
            hideLoadingState: hideLoadingState,
            hideErrorState: hideErrorState,
            errorText: errorText,
            loadingView: loadingView,
            errorView: errorView,
            itemView: itemView,
            leadingView: leadingView,
            titleView: titleView,
            subtitleView: subtitleView,
            trailingView: trailingView,
            onTabSelected: { Self.selectTab(at: $0, in: store) },
            onItemClick: { Self.tap($0, in: store, onItemClick: onItemClick) },
            onLoadMore: { store.fetchReactedUsers() }
        )
        .cometChatImageSource(imageSource)
        .task {
            Self.load(store, message: baseMessage, builder: reactionsRequestBuilder,
                      selectedReaction: selectedReaction)
        }
        // Compose's `LaunchedEffect(uiState)` (`CometChatReactionList.kt:153-159`).
        .onChange(of: store.uiState, initial: true) { _, state in
            Self.report(state, onEmpty: onEmpty, onError: onError)
        }
    }

    /// Compose's lifecycle order (`CometChatReactionList.kt:137-150`): start, the builder, the
    /// message (which selects All), the selection, the first fetch.
    static func load(_ store: CometChatReactionListStore, message: BaseMessage,
                     builder: ReactionsRequestBuilder?, selectedReaction: String?) {
        store.start()
        if let builder { store.setReactionsRequestBuilder(builder) }
        store.setBaseMessage(message)
        if let selectedReaction { store.setSelectedReaction(selectedReaction) }
        store.fetchReactedUsers()
    }

    /// A tab tap selects and **does not fetch** (RL1; Kotlin `CometChatReactionList.kt:165-173`).
    static func selectTab(at index: Int, in store: CometChatReactionListStore) {
        guard store.reactionHeaders.indices.contains(index) else { return }
        store.setSelectedReaction(store.reactionHeaders[index].id)
    }

    /// My row removes, then every row calls back with the SDK objects — additive, as both Android
    /// toolkits (`CometChatReactionList.kt:176-187`). A row whose SDK object is gone calls nothing.
    static func tap(_ user: ReactedUser, in store: CometChatReactionListStore,
                    onItemClick: ((CometChatSDK.Reaction, BaseMessage) -> Void)?) {
        guard let message = store.baseMessage else { return }
        if user.isMe { store.removeReaction(message, emoji: user.emoji) }
        if let reaction = store.sdkReaction(for: user) { onItemClick?(reaction, message) }
    }

    /// `.empty` → `onEmpty`, `.error` → `onError`; once per change.
    static func report(_ state: ReactionListUIState, onEmpty: (() -> Void)?,
                       onError: ((CometChatError) -> Void)?) {
        switch state {
        case .empty: onEmpty?()
        case .error(let error): onError?(error)
        case .loading, .content: break
        }
    }
}
