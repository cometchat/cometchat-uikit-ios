import SwiftUI

// The pure sticker keyboard: renders the store's values and reports taps. No SDK,
// no fetching — the connected `CometChatSwiftUI.CometChatStickerKeyboard` owns the
// store (stickerkeyboard.md §3).
//
// Behaviour is Compose's `CometChatStickerKeyboard` (SKC:79-234); appearance is
// v5's keyboard (V5K) — tab bar at the bottom, 32 pt icons, a 4-column grid of
// v5-sized cells. File keys: stickerkeyboard.md, table at the top.

/// A panel of sticker sets: a pager of 4-column grids with a tab bar of set icons
/// at the bottom.
///
/// ```swift
/// CometChatStickerKeyboard(uiState: .content,
///                          stickerSets: sets,
///                          selectedSetIndex: selected,
///                          onStickerClick: { send($0) },
///                          onTabSelected: { selected = $0 })
/// ```
///
/// The keyboard fills the space it is given, as Compose's does; v5's own height is
/// ``StickerKeyboardMetrics/height(screenLength:)``.
public struct CometChatStickerKeyboard: View {

    // Data
    let uiState: StickerKeyboardUIState
    let stickerSets: [StickerSet]
    let selectedSetIndex: Int
    // Style
    let style: CometChatStickerKeyboardStyle
    // Visibility
    let hideLoadingState: Bool
    let hideEmptyState: Bool
    let hideErrorState: Bool
    // Slots and texts
    let loadingView: (() -> AnyView)?
    let emptyStateTitleText: String?
    let emptyStateSubtitleText: String?
    let errorStateText: String?
    let emptyView: (() -> AnyView)?
    let errorView: ((@escaping () -> Void) -> AnyView)?
    // Callbacks
    let onStickerClick: ((Sticker) -> Void)?
    let onTabSelected: ((Int) -> Void)?
    let onRetry: (() -> Void)?

    /// Creates a keyboard that draws the given state and reports taps; it holds no
    /// data of its own.
    ///
    /// - Parameters:
    ///   - uiState: what to show — the store's `uiState`.
    ///   - stickerSets: the sets, in order; drawn only in `.content`.
    ///   - selectedSetIndex: the selected set — the highlighted tab, and the page the
    ///     pager opens on and scrolls to when it changes.
    ///   - style: the keyboard's appearance.
    ///   - hideLoadingState: loading renders nothing.
    ///   - hideEmptyState: empty renders nothing.
    ///   - hideErrorState: error renders nothing.
    ///   - loadingView: replaces the shimmer.
    ///   - emptyStateTitleText: replaces `cometchat_no_stickers_available`.
    ///   - emptyStateSubtitleText: replaces `cometchat_you_don_t_have_any_stickers_yet`.
    ///   - errorStateText: replaces `cometchat_looks_like_something_went_wrong_n_please_try_again`.
    ///   - emptyView: replaces the empty state.
    ///   - errorView: replaces the error state; it is handed `onRetry`.
    ///   - onStickerClick: a sticker was tapped. The keyboard does not close.
    ///   - onTabSelected: a tab was tapped, or the pager was swiped to a page — the
    ///     set to select.
    ///   - onRetry: Retry was tapped.
    public init(
        uiState: StickerKeyboardUIState,
        stickerSets: [StickerSet] = [],
        selectedSetIndex: Int = 0,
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
        onTabSelected: ((Int) -> Void)? = nil,
        onRetry: (() -> Void)? = nil
    ) {
        self.uiState = uiState
        self.stickerSets = stickerSets
        self.selectedSetIndex = selectedSetIndex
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
        self.onTabSelected = onTabSelected
        self.onRetry = onRetry
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    // Modifier-supplied slots. An explicit initialiser argument wins.
    @Environment(\.cometChatStickerKeyboardLoadingView) private var envLoadingView
    @Environment(\.cometChatStickerKeyboardEmptyView) private var envEmptyView
    @Environment(\.cometChatStickerKeyboardErrorView) private var envErrorView

    var resolvedLoadingView: (() -> AnyView)? { loadingView ?? envLoadingView }
    var resolvedEmptyView: (() -> AnyView)? { emptyView ?? envEmptyView }
    var resolvedErrorView: ((@escaping () -> Void) -> AnyView)? { errorView ?? envErrorView }

    var resolved: ResolvedStickerKeyboardStyle {
        .init(style, theme: theme, colorScheme: colorScheme)
    }

    /// What the body draws for the current state — a value, so tests can read it.
    enum Region: Equatable {
        case nothing, shimmer, customLoading, empty, customEmpty, error, customError, content
    }

    /// SKC:127-164, one branch per state as Compose's `when`.
    var region: Region {
        switch uiState {
        case .loading:
            if hideLoadingState { .nothing } else if resolvedLoadingView != nil { .customLoading } else { .shimmer }
        case .empty:
            if hideEmptyState { .nothing } else if resolvedEmptyView != nil { .customEmpty } else { .empty }
        case .error:
            if hideErrorState { .nothing } else if resolvedErrorView != nil { .customError } else { .error }
        case .content:
            .content
        }
    }

    /// The background with the current state's region over it: the shimmer, the
    /// empty or error state (or their custom views), or the pager and tab bar.
    public var body: some View {
        let s = resolved
        let retry: () -> Void = { onRetry?() }
        ZStack {
            s.backgroundColor
            switch region {
            case .nothing:
                Color.clear
            case .shimmer:
                StickerKeyboardLoadingState(style: s)
            case .customLoading:
                resolvedLoadingView?()
            case .empty:
                StickerKeyboardEmptyState(style: s, titleText: emptyStateTitleText,
                                          subtitleText: emptyStateSubtitleText)
            case .customEmpty:
                resolvedEmptyView?()
            case .error:
                StickerKeyboardErrorState(style: s, messageText: errorStateText, onRetry: retry)
            case .customError:
                resolvedErrorView?(retry)
            case .content:
                StickerKeyboardContent(stickerSets: stickerSets,
                                       selectedSetIndex: selectedSetIndex,
                                       style: s,
                                       onTabSelected: { onTabSelected?($0) },
                                       onStickerClick: { onStickerClick?($0) })
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The pager and the tab bar — Compose's `StickerKeyboardContent` (SKC:172-234).
///
/// The pager's page and the captured selection are `@State` seeded by the first
/// initialiser only — Compose's `rememberPagerState(initialPage:)` and the value
/// its effect closes over. They are reset only when this view leaves and
/// re-enters, as Compose's are when the state leaves and returns to Content.
struct StickerKeyboardContent: View {
    let stickerSets: [StickerSet]
    let selectedSetIndex: Int
    let style: ResolvedStickerKeyboardStyle
    let onTabSelected: (Int) -> Void
    let onStickerClick: (Sticker) -> Void

    @State private var currentPage: Int?
    @State private var sync: StickerPagerSync

    init(stickerSets: [StickerSet], selectedSetIndex: Int, style: ResolvedStickerKeyboardStyle,
         onTabSelected: @escaping (Int) -> Void, onStickerClick: @escaping (Sticker) -> Void) {
        self.stickerSets = stickerSets
        self.selectedSetIndex = selectedSetIndex
        self.style = style
        self.onTabSelected = onTabSelected
        self.onStickerClick = onStickerClick
        _currentPage = State(initialValue: selectedSetIndex)
        _sync = State(initialValue: StickerPagerSync(initialSelectedIndex: selectedSetIndex))
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(stickerSets.indices, id: \.self) { page in
                        StickerGrid(stickers: stickerSets[page].stickers, style: style,
                                    onStickerClick: onStickerClick)
                            .containerRelativeFrame(.horizontal)
                            .id(page)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $currentPage)
            .scrollIndicators(.hidden)
            .frame(maxHeight: .infinity)
            // Tab → pager (SKC:187-191).
            .onChange(of: selectedSetIndex) { _, selected in
                guard let page = StickerPagerSync.pageToScroll(currentPage: currentPage ?? 0,
                                                               selectedSetIndex: selected) else { return }
                withAnimation { currentPage = page }
            }
            // Pager → tab (SKC:194-201) — bug #32, see StickerPagerSync.
            .onChange(of: currentPage) { _, page in
                guard let page, let tab = sync.tabToSelect(forPage: page) else { return }
                onTabSelected(tab)
            }

            StickerKeyboardSeparator(style: style)

            StickerTabBar(stickerSets: stickerSets, selectedIndex: selectedSetIndex,
                          style: style, onTabSelected: onTabSelected)
        }
    }
}

// MARK: - Previews

#Preview("Sticker keyboard — states") {
    ScrollView {
        VStack(spacing: 16) {
            CometChatStickerKeyboard(uiState: .content, stickerSets: StickerSet.samples, selectedSetIndex: 1)
                .frame(height: StickerKeyboardMetrics.height(screenLength: 844))
            CometChatStickerKeyboard(uiState: .loading)
                .frame(height: StickerKeyboardMetrics.height(screenLength: 844))
            CometChatStickerKeyboard(uiState: .empty)
                .frame(height: 200)
            CometChatStickerKeyboard(uiState: .sampleFetchFailed, onRetry: {})
                .frame(height: 200)
        }
    }
}
