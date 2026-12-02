import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif

/// **The connected Saved Messages screen** — the component an integrator uses.
///
/// Owns a `SavedMessagesStore` and renders the pure `CometChatUI.CometChatSavedMessages` with it
/// (savedmessages/CometChatSwiftUI.md). All appearance lives in the pure layer — including the
/// glass path, read from `\.cometChatRenderPath` inside it.
///
/// ```swift
/// NavigationStack {
///     CometChatSavedMessages(onMessageClick: { message in open(message) })   // an SDK BaseMessage
/// }
/// ```
///
/// ## Names are Android's
///
/// `onBackClick`, `onMessageClick`, `textFormatters` (Compose `CometChatSavedMessages.kt:76-84`;
/// Kotlin `setOnBackClickListener` / `setOnMessageClickListener` / `setTextFormatters`). v5's
/// vocabulary belongs to the UIKit toolkit.
///
/// ## The surface rule
///
/// The pure screen's 23 parameters: 16 carried here, 7 owned by the store — `state`, `messages`,
/// `onUnsave` (`store.requestUnsave`, so the trailing swipe is always offered), `confirmation`,
/// `onConfirmUnsave`, `onDismissConfirmation` and `toast` — plus `store`.
///
/// ## Behaviour
///
/// Kotlin's: the first load once per screen instance (SM-SV19), the store's own listener and the
/// bus keep it live, a failed unsave is silent (SM-SV9), the error state has no retry (SM-SV8).
/// There is no `onError`, `onLoad` or `onEmpty` on this toolkit — Android has none; read
/// `store.uiState`.
public struct CometChatSavedMessages: View {

    @State private var store: SavedMessagesStore
    /// Kotlin's `loaded` flag: re-appearing does not refetch.
    @State private var loaded = LoadedFlag()

    // ── Android's ─────────────────────────────────────────────────────────────
    private let textFormatters: [any CometChatTextFormatter]?
    private let imageSource: any ImageSource
    private let onBackClick: (() -> Void)?
    private let onMessageClick: ((BaseMessage) -> Void)?
    // ── The Kit's list conventions ───────────────────────────────────────────
    private let style: CometChatSavedMessagesStyle
    private let hideBackIcon: Bool
    private let hideLoadingState: Bool
    private let hideEmptyState: Bool
    private let hideErrorState: Bool
    private let loadingView: (() -> AnyView)?
    private let emptyView: (() -> AnyView)?
    private let errorView: (() -> AnyView)?
    private let itemView: ((SavedMessageItem) -> AnyView)?
    private let leadingView: ((SavedMessageItem) -> AnyView)?
    private let titleView: ((SavedMessageItem) -> AnyView)?
    private let subtitleView: ((SavedMessageItem) -> AnyView)?
    private let trailingView: ((SavedMessageItem) -> AnyView)?

    /// - Parameters:
    ///   - store: Compose's `viewModel`; `nil` creates one. A seeded store renders its fixture and
    ///     never fetches.
    ///   - textFormatters: the preview's chain; `nil` is Android's default, a mentions formatter.
    ///   - imageSource: loads the rows' avatars; defaults to the Kit's shared cached loader.
    ///   - onBackClick: the chevron; `nil` dismisses (SM-D14, §6.1 A14).
    ///   - onMessageClick: a row was tapped, with the SDK message behind it.
    public init(store: SavedMessagesStore? = nil,
                textFormatters: [any CometChatTextFormatter]? = nil,
                imageSource: any ImageSource = CometChatSharedImageSource(),
                style: CometChatSavedMessagesStyle = .init(),
                onBackClick: (() -> Void)? = nil,
                onMessageClick: ((BaseMessage) -> Void)? = nil,
                hideBackIcon: Bool = false,
                hideLoadingState: Bool = false,
                hideEmptyState: Bool = false,
                hideErrorState: Bool = false,
                loadingView: (() -> AnyView)? = nil,
                emptyView: (() -> AnyView)? = nil,
                errorView: (() -> AnyView)? = nil,
                itemView: ((SavedMessageItem) -> AnyView)? = nil,
                leadingView: ((SavedMessageItem) -> AnyView)? = nil,
                titleView: ((SavedMessageItem) -> AnyView)? = nil,
                subtitleView: ((SavedMessageItem) -> AnyView)? = nil,
                trailingView: ((SavedMessageItem) -> AnyView)? = nil) {
        _store = State(wrappedValue: store ?? SavedMessagesStore())
        self.textFormatters = textFormatters
        self.imageSource = imageSource
        self.style = style
        self.onBackClick = onBackClick
        self.onMessageClick = onMessageClick
        self.hideBackIcon = hideBackIcon
        self.hideLoadingState = hideLoadingState
        self.hideEmptyState = hideEmptyState
        self.hideErrorState = hideErrorState
        self.loadingView = loadingView
        self.emptyView = emptyView
        self.errorView = errorView
        self.itemView = itemView
        self.leadingView = leadingView
        self.titleView = titleView
        self.subtitleView = subtitleView
        self.trailingView = trailingView
    }

    public var body: some View {
        pure
        .cometChatImageSource(imageSource)
        .task {
            // Listeners first, then the load — once per instance (Kotlin's `loaded`, KSM
            // `:152-155`), not on every re-entry as Compose does (SM-SV19).
            store.start()
            guard !loaded.value else { return }
            loaded.value = true
            store.reload()
        }
    }

    /// The pure screen over the store — every carried parameter forwarded, the seven store-owned
    /// ones bound to it.
    var pure: CometChatUI.CometChatSavedMessages {
        CometChatUI.CometChatSavedMessages(
            state: store.uiState,
            messages: store.messages,
            style: style,
            textFormatters: resolvedTextFormatters,
            hideBackIcon: hideBackIcon,
            onBack: onBackClick,
            onMessageClick: { forward($0) },
            onUnsave: { store.requestUnsave($0) },
            confirmation: store.pinSaveConfirmation,
            onConfirmUnsave: { store.confirmUnsave($0) },
            onDismissConfirmation: { store.dismissUnsaveConfirmation() },
            toast: Binding(get: { store.toast }, set: { if $0 == nil { store.clearToast() } }),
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
            trailingView: trailingView)
    }

    /// Android's default chain: a mentions formatter (CSM `:121-122`; KSM `:70-72`). An empty
    /// array asks for none.
    var resolvedTextFormatters: [any CometChatTextFormatter] {
        textFormatters ?? [CometChatMentionsFormatter()]
    }

    /// Rows are values; callbacks are SDK objects. A miss — the row left between render and
    /// tap — does nothing.
    func forward(_ item: SavedMessageItem) {
        guard let onMessageClick, let raw = store.sdkMessage(for: item.id) else { return }
        onMessageClick(raw)
    }

    /// A reference held by `@State`, so the load guard survives re-renders without invalidating.
    final class LoadedFlag { var value = false }

    // Test seams.
    var storeForTesting: SavedMessagesStore { store }
}
