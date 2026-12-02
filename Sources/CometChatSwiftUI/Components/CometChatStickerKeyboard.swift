import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif

/// **The connected sticker keyboard** — Compose's `CometChatStickerKeyboard`
/// (`chatuikit-compose/…/stickerkeyboard/ui/CometChatStickerKeyboard.kt:79-166`).
///
/// Owns a ``CometChatStickerKeyboardStore`` (or is given one), fetches the sticker
/// sets through the stickers extension when it appears, and renders the pure
/// `CometChatUI.CometChatStickerKeyboard` with the store's values. All appearance
/// lives in the pure layer.
///
/// ```swift
/// CometChatStickerKeyboard(onStickerClick: { sticker in
///     send(sticker)                 // the keyboard stays open
/// })
/// .frame(height: 296)
/// ```
///
/// ## Compose's behaviour, bugs included
///
/// - Passing `onStickerClick` **replaces the store's own handler, even with
///   `nil`** — an injected store's `onStickerClick` is overwritten when the
///   keyboard appears (SKC:104-106; android-bugs.md #33).
/// - `onError` fires every time the state becomes an error, including when the
///   keyboard appears on a store already in error (SKC:114-118).
/// - Swiping the pager back to the set it first showed does not select that set's
///   tab (SKC:194-201; android-bugs.md #32).
public struct CometChatStickerKeyboard: View {

    @State private var store: CometChatStickerKeyboardStore

    private let style: CometChatStickerKeyboardStyle
    private let hideLoadingState: Bool
    private let hideEmptyState: Bool
    private let hideErrorState: Bool
    private let loadingView: (() -> AnyView)?
    private let emptyStateTitleText: String?
    private let emptyStateSubtitleText: String?
    private let errorStateText: String?
    private let emptyView: (() -> AnyView)?
    private let errorView: ((@escaping () -> Void) -> AnyView)?
    private let onStickerClick: ((Sticker) -> Void)?
    private let onError: ((CometChatError) -> Void)?
    private let imageSource: any ImageSource

    /// Compose's 14 parameters (stickerkeyboard.md §3.1), less `modifier`, plus
    /// `imageSource`.
    ///
    /// - Parameters:
    ///   - store: inject one to seed state, share it, or supply a subclass —
    ///     Compose's `viewModel`. By default the keyboard makes its own, over the
    ///     stickers extension. It starts fetching when the keyboard appears.
    ///   - style: the keyboard's appearance.
    ///   - hideLoadingState: loading renders nothing.
    ///   - hideEmptyState: empty renders nothing.
    ///   - hideErrorState: error renders nothing.
    ///   - loadingView: replaces the shimmer.
    ///   - emptyStateTitleText: replaces the empty state's title.
    ///   - emptyStateSubtitleText: replaces the empty state's subtitle.
    ///   - errorStateText: replaces the error message.
    ///   - emptyView: replaces the empty state.
    ///   - errorView: replaces the error state; call `onRetry` to fetch again.
    ///   - onStickerClick: a sticker was tapped. Set on the store when the keyboard
    ///     appears — replacing its handler, even when `nil`.
    ///   - onError: the fetch failed; called whenever the state becomes an error.
    ///   - imageSource: loads the sticker and tab images; defaults to the Kit's
    ///     shared cached loader.
    public init(
        store: CometChatStickerKeyboardStore? = nil,
        style: CometChatStickerKeyboardStyle = .init(),
        hideLoadingState: Bool = false,
        hideEmptyState: Bool = false,
        hideErrorState: Bool = false,
        loadingView: (() -> AnyView)? = nil,
        emptyStateTitleText: String? = nil,
        emptyStateSubtitleText: String? = nil,
        errorStateText: String? = nil,
        emptyView: (() -> AnyView)? = nil,
        errorView: ((_ onRetry: @escaping () -> Void) -> AnyView)? = nil,
        onStickerClick: ((Sticker) -> Void)? = nil,
        onError: ((CometChatError) -> Void)? = nil,
        imageSource: any ImageSource = CometChatSharedImageSource()
    ) {
        // Never fetches here: `State(wrappedValue:)` keeps only the first
        // initialiser's store, and the store starts in `.task`.
        _store = State(wrappedValue: store ?? CometChatStickerKeyboardStore())
        self.style = style
        self.hideLoadingState = hideLoadingState
        self.hideEmptyState = hideEmptyState
        self.hideErrorState = hideErrorState
        self.loadingView = loadingView
        self.emptyStateTitleText = emptyStateTitleText
        self.emptyStateSubtitleText = emptyStateSubtitleText
        self.errorStateText = errorStateText
        self.emptyView = emptyView
        self.errorView = errorView
        self.onStickerClick = onStickerClick
        self.onError = onError
        self.imageSource = imageSource
    }

    /// The pure keyboard over the store's values; sets the store's handler and
    /// starts it when it appears, and reports every error state to `onError`.
    public var body: some View {
        CometChatUI.CometChatStickerKeyboard(
            uiState: store.uiState,
            stickerSets: store.stickerSets,
            selectedSetIndex: store.selectedSetIndex,
            style: style,
            hideLoadingState: hideLoadingState,
            hideEmptyState: hideEmptyState,
            hideErrorState: hideErrorState,
            loadingView: loadingView,
            emptyStateTitleText: emptyStateTitleText,
            emptyStateSubtitleText: emptyStateSubtitleText,
            errorStateText: errorStateText,
            emptyView: emptyView,
            errorView: errorView,
            onStickerClick: { store.onStickerClicked($0) },
            onTabSelected: { store.selectStickerSet($0) },
            onRetry: { store.retry() }
        )
        .cometChatImageSource(imageSource)
        .task {
            Self.apply(onStickerClick: onStickerClick, to: store)
            store.start()
        }
        // SKC:114-118 — every time the state becomes an error, and on appearing in one.
        .onChange(of: store.uiState, initial: true) { _, state in
            Self.report(state, to: onError)
        }
    }

    /// SKC:104-106: the store's handler is **replaced**, even by `nil`
    /// (android-bugs.md #33).
    static func apply(onStickerClick: ((Sticker) -> Void)?, to store: CometChatStickerKeyboardStore) {
        store.onStickerClick = onStickerClick
    }

    /// SKC:114-118.
    static func report(_ state: StickerKeyboardUIState, to onError: ((CometChatError) -> Void)?) {
        if case .error(let error) = state { onError?(error) }
    }
}
