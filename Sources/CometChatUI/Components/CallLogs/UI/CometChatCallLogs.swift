import SwiftUI

// The call log. A function of a `CallLogsState` and nothing else — no SDK, no store, no
// network — so every state renders in the storybook. It composes `CometChatListScaffold` and
// maps its data state onto the scaffold's presentation state.
//
// The parameters are Compose's `CometChatCallLogs` (C:79-123, plans/ios-uikit-v6-calls/
// surface.md §2.1) less `viewModel` and `callLogRequestBuilder`, which the connected layer
// adds; the look is iOS v5's (gaps.md §C); where Android's two toolkits differ, the Kotlin
// View toolkit wins (plan §2 rule 0).

public struct CometChatCallLogs: View {

    /// The long press's release is not also a tap (`CallLogLongPressGate`).
    @State var longPressGate = CallLogLongPressGate()

    // Data
    let state: CallLogsState
    // Style
    let style: CometChatCallLogsStyle
    // Toolbar
    let title: String?
    let hideToolbar: Bool
    let hideBackButton: Bool
    let hideTitle: Bool
    let overflowMenu: (() -> AnyView)?
    // Visibility
    let hideSeparator: Bool
    let hideLoadingState: Bool
    let hideEmptyState: Bool
    let hideErrorState: Bool
    // Date
    let dateTimeFormatter: (any CometChatDateTimeFormatter)?
    // Slots
    let loadingView: (() -> AnyView)?
    let emptyView: (() -> AnyView)?
    let errorView: ((@escaping () -> Void) -> AnyView)?
    let listItemView: ((ChatCallLog) -> AnyView)?
    let leadingView: ((ChatCallLog) -> AnyView)?
    let titleView: ((ChatCallLog) -> AnyView)?
    let subtitleView: ((ChatCallLog) -> AnyView)?
    let trailingView: ((ChatCallLog) -> AnyView)?
    let incomingCallIcon: (() -> AnyView)?
    let outgoingCallIcon: (() -> AnyView)?
    let missedCallIcon: (() -> AnyView)?
    let audioCallIcon: (() -> AnyView)?
    let videoCallIcon: (() -> AnyView)?
    // Menus
    let options: ((ChatCallLog) -> [MenuOption])?
    let addOptions: ((ChatCallLog) -> [MenuOption])?
    // Callbacks
    let onItemClick: ((ChatCallLog) -> Void)?
    let onItemLongClick: ((ChatCallLog) -> Void)?
    let onCallIconClick: ((ChatCallLog) -> Void)?
    let onBack: (() -> Void)?
    /// Compose's three data callbacks. The pure list has no data to load, so it never calls
    /// them: whoever produces `state` does — the connected list hands them to its store, which
    /// also reports a failed refresh that keeps the rows on screen (ledger CA8), a failure no
    /// `state` shows. Carried here so both layers take one surface.
    let onError: ((CometChatError) -> Void)?
    let onLoad: (([ChatCallLog]) -> Void)?
    let onEmpty: (() -> Void)?
    // iOS-only: a pure component has no store to call.
    let onLoadMore: (() -> Void)?
    let onRetry: (() -> Void)?
    let onRefresh: (@Sendable () async -> Void)?
    /// A row's option was chosen — from its swipe actions or its context menu.
    let onOptionSelected: ((ChatCallLog, MenuOption) -> Void)?
    /// The connected list's own call-back (plan D6): what a **1:1** row's button does when the
    /// host set no `onCallIconClick`. It never reaches a group row, and it does not show a
    /// group row's button — D13 still keys that on `onCallIconClick` alone.
    let defaultCallBack: ((ChatCallLog) -> Void)?

    public init(
        state: CallLogsState,
        style: CometChatCallLogsStyle = .init(),
        title: String? = nil,
        hideToolbar: Bool = false,
        // Hidden by default: the call log is a tab's root (CA55; Compose and Kotlin agree).
        hideBackButton: Bool = true,
        hideTitle: Bool = false,
        overflowMenu: (() -> AnyView)? = nil,
        // Hidden by default — the Kotlin View toolkit's behaviour, which is also v5's look.
        // Compose shows one; the View toolkit wins on both iOS toolkits (ledger CA52).
        hideSeparator: Bool = true,
        hideLoadingState: Bool = false,
        hideEmptyState: Bool = false,
        hideErrorState: Bool = false,
        dateTimeFormatter: (any CometChatDateTimeFormatter)? = nil,
        loadingView: (() -> AnyView)? = nil,
        emptyView: (() -> AnyView)? = nil,
        errorView: ((@escaping () -> Void) -> AnyView)? = nil,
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
        onLoadMore: (() -> Void)? = nil,
        onRetry: (() -> Void)? = nil,
        onRefresh: (@Sendable () async -> Void)? = nil,
        onOptionSelected: ((ChatCallLog, MenuOption) -> Void)? = nil
    ) {
        self.init(state: state, style: style, title: title, hideToolbar: hideToolbar,
                  hideBackButton: hideBackButton, hideTitle: hideTitle, overflowMenu: overflowMenu,
                  hideSeparator: hideSeparator, hideLoadingState: hideLoadingState,
                  hideEmptyState: hideEmptyState, hideErrorState: hideErrorState,
                  dateTimeFormatter: dateTimeFormatter, loadingView: loadingView, emptyView: emptyView,
                  errorView: errorView, listItemView: listItemView, leadingView: leadingView,
                  titleView: titleView, subtitleView: subtitleView, trailingView: trailingView,
                  incomingCallIcon: incomingCallIcon, outgoingCallIcon: outgoingCallIcon,
                  missedCallIcon: missedCallIcon, audioCallIcon: audioCallIcon, videoCallIcon: videoCallIcon,
                  options: options, addOptions: addOptions, onItemClick: onItemClick,
                  onItemLongClick: onItemLongClick, onCallIconClick: onCallIconClick, onBack: onBack,
                  onError: onError, onLoad: onLoad, onEmpty: onEmpty, onLoadMore: onLoadMore,
                  onRetry: onRetry, onRefresh: onRefresh, onOptionSelected: onOptionSelected,
                  defaultCallBack: nil)
    }

    /// The connected list's entry point: the public surface plus `defaultCallBack`, the D6
    /// call-back a 1:1 row falls back on. Not public — a host sets `onCallIconClick`.
    package init(
        state: CallLogsState,
        style: CometChatCallLogsStyle,
        title: String?,
        hideToolbar: Bool,
        hideBackButton: Bool,
        hideTitle: Bool,
        overflowMenu: (() -> AnyView)?,
        hideSeparator: Bool,
        hideLoadingState: Bool,
        hideEmptyState: Bool,
        hideErrorState: Bool,
        dateTimeFormatter: (any CometChatDateTimeFormatter)?,
        loadingView: (() -> AnyView)?,
        emptyView: (() -> AnyView)?,
        errorView: ((@escaping () -> Void) -> AnyView)?,
        listItemView: ((ChatCallLog) -> AnyView)?,
        leadingView: ((ChatCallLog) -> AnyView)?,
        titleView: ((ChatCallLog) -> AnyView)?,
        subtitleView: ((ChatCallLog) -> AnyView)?,
        trailingView: ((ChatCallLog) -> AnyView)?,
        incomingCallIcon: (() -> AnyView)?,
        outgoingCallIcon: (() -> AnyView)?,
        missedCallIcon: (() -> AnyView)?,
        audioCallIcon: (() -> AnyView)?,
        videoCallIcon: (() -> AnyView)?,
        options: ((ChatCallLog) -> [MenuOption])?,
        addOptions: ((ChatCallLog) -> [MenuOption])?,
        onItemClick: ((ChatCallLog) -> Void)?,
        onItemLongClick: ((ChatCallLog) -> Void)?,
        onCallIconClick: ((ChatCallLog) -> Void)?,
        onBack: (() -> Void)?,
        onError: ((CometChatError) -> Void)?,
        onLoad: (([ChatCallLog]) -> Void)?,
        onEmpty: (() -> Void)?,
        onLoadMore: (() -> Void)?,
        onRetry: (() -> Void)?,
        onRefresh: (@Sendable () async -> Void)?,
        onOptionSelected: ((ChatCallLog, MenuOption) -> Void)?,
        defaultCallBack: ((ChatCallLog) -> Void)?
    ) {
        self.state = state; self.style = style
        self.title = title; self.hideToolbar = hideToolbar; self.hideBackButton = hideBackButton
        self.hideTitle = hideTitle; self.overflowMenu = overflowMenu
        self.hideSeparator = hideSeparator
        self.hideLoadingState = hideLoadingState; self.hideEmptyState = hideEmptyState
        self.hideErrorState = hideErrorState
        self.dateTimeFormatter = dateTimeFormatter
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
        self.onLoadMore = onLoadMore; self.onRetry = onRetry; self.onRefresh = onRefresh
        self.onOptionSelected = onOptionSelected
        self.defaultCallBack = defaultCallBack
    }

    @Environment(\.cometChatTheme) var theme
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.cometChatRenderPath) var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.cometChatHiddenCallLogsElements) private var hiddenElements
    // The date's "now", calendar, zone and locale — read as the message header reads them, so
    // the gallery and the snapshots pin one instant and one zone (`cometChatReferenceDate`).
    @Environment(\.cometChatReferenceDate) private var referenceDate
    @Environment(\.calendar) private var calendar
    @Environment(\.timeZone) private var timeZone
    @Environment(\.locale) private var locale

    // Hidden if the initialiser says so OR the environment does. Union, not override.
    var isToolbarHidden: Bool      { hideToolbar      || hiddenElements.contains(.toolbar) }
    var isTitleHidden: Bool        { hideTitle        || hiddenElements.contains(.title) }
    var isBackButtonHidden: Bool   { hideBackButton   || hiddenElements.contains(.backButton) }
    var isSeparatorHidden: Bool    { hideSeparator    || hiddenElements.contains(.separator) }
    var isLoadingStateHidden: Bool { hideLoadingState || hiddenElements.contains(.loadingState) }
    var isEmptyStateHidden: Bool   { hideEmptyState   || hiddenElements.contains(.emptyState) }
    var isErrorStateHidden: Bool   { hideErrorState   || hiddenElements.contains(.errorState) }

    @Environment(\.cometChatCallLogListItemView) private var envListItemView
    @Environment(\.cometChatCallLogLeadingView) private var envLeadingView
    @Environment(\.cometChatCallLogTitleView) private var envTitleView
    @Environment(\.cometChatCallLogSubtitleView) private var envSubtitleView
    @Environment(\.cometChatCallLogTrailingView) private var envTrailingView
    @Environment(\.cometChatCallLogIncomingCallIcon) private var envIncomingCallIcon
    @Environment(\.cometChatCallLogOutgoingCallIcon) private var envOutgoingCallIcon
    @Environment(\.cometChatCallLogMissedCallIcon) private var envMissedCallIcon
    @Environment(\.cometChatCallLogAudioCallIcon) private var envAudioCallIcon
    @Environment(\.cometChatCallLogVideoCallIcon) private var envVideoCallIcon
    @Environment(\.cometChatCallLogsLoadingView) private var envLoadingView
    @Environment(\.cometChatCallLogsEmptyView) private var envEmptyView
    @Environment(\.cometChatCallLogsErrorView) private var envErrorView
    @Environment(\.cometChatCallLogsOverflowMenu) private var envOverflowMenu

    // An explicit initialiser argument wins over a modifier.
    var resolvedListItemView: ((ChatCallLog) -> AnyView)? { listItemView ?? envListItemView }
    var resolvedLeadingView:  ((ChatCallLog) -> AnyView)? { leadingView ?? envLeadingView }
    var resolvedTitleView:    ((ChatCallLog) -> AnyView)? { titleView ?? envTitleView }
    var resolvedSubtitleView: ((ChatCallLog) -> AnyView)? { subtitleView ?? envSubtitleView }
    var resolvedTrailingView: ((ChatCallLog) -> AnyView)? { trailingView ?? envTrailingView }
    var resolvedLoadingView:  (() -> AnyView)? { loadingView ?? envLoadingView }
    var resolvedEmptyView:    (() -> AnyView)? { emptyView ?? envEmptyView }
    var resolvedErrorView:    ((@escaping () -> Void) -> AnyView)? { errorView ?? envErrorView }
    var resolvedOverflowMenu: (() -> AnyView)? { overflowMenu ?? envOverflowMenu }
    var resolvedIcons: CallLogIcons {
        CallLogIcons(incoming: incomingCallIcon ?? envIncomingCallIcon,
                     outgoing: outgoingCallIcon ?? envOutgoingCallIcon,
                     missed: missedCallIcon ?? envMissedCallIcon,
                     audio: audioCallIcon ?? envAudioCallIcon,
                     video: videoCallIcon ?? envVideoCallIcon)
    }

    var resolved: ResolvedCallLogsStyle {
        .init(style, theme: theme, colorScheme: colorScheme, renderPath: renderPath,
              reduceTransparency: reduceTransparency)
    }

    /// The bar's title: Compose passes an empty one when the title is hidden.
    var barTitle: String { isTitleHidden ? "" : (title ?? CometChatStrings.callLogsTitle) }

    public var body: some View {
        let s = resolved
        let dateText = dateWriter
        CometChatListScaffold(
            title: barTitle,
            state: scaffoldState,
            style: s.scaffold,
            hideToolbar: isToolbarHidden,
            hideBackIcon: isBackButtonHidden,
            onBack: onBack,
            overflowMenu: resolvedOverflowMenu,
            onRefresh: onRefresh,
            // v5 and Android have no search on this screen (gaps.md CX9).
            hideSearchBox: true,
            // v5's chrome: a system large-title bar (CX9).
            chrome: .navigationBar,
            hideLoadingState: isLoadingStateHidden,
            hideEmptyState: isEmptyStateHidden,
            hideErrorState: isErrorStateHidden,
            // The three states are always passed as slots: v5's look for them is not the
            // shared state views' (CallLogsStateViews.swift).
            loadingView: resolvedLoadingView ?? { AnyView(CallLogsShimmer(surface: s.shimmerSurface, highlight: s.shimmerHighlight)) },
            emptyView: resolvedEmptyView ?? {
                AnyView(GroupsStateView(title: CometChatStrings.callLogsEmptyTitle,
                                        subtitle: CometChatStrings.callLogsEmptySubtitle,
                                        style: s.emptyState,
                                        symbolSize: CallLogsStateMetrics.phoneSymbolSize))
            },
            errorView: resolvedErrorView ?? { retry in
                AnyView(GroupsStateView(title: CometChatStrings.callLogsErrorTitle,
                                        subtitle: CometChatStrings.callLogsErrorSubtitle,
                                        style: s.errorState, retry: (s.retry, retry)))
            }
        ) { header in
            // ONE branch for populated + paginating: a branch per state would destroy the
            // subtree between them, and the scroll position with it.
            if let render = listRenderState {
                list(header, render.logs, showLoadMore: render.showLoadMore,
                     paginating: render.paginating, s, dateText: dateText)
            } else {
                EmptyView()
            }
        }
        .tint(s.navigationBarItemsTintColor)
        .toolbar(isToolbarHidden ? .hidden : .automatic, for: .navigationBar)
        .modifier(CallLogsBarBackground(color: s.navigationBarBackgroundColor))
        .modifier(CallLogsContainerBorder(color: s.strokeColor, width: s.strokeWidth, radius: s.cornerRadius))
        // Announced by the state, whatever view draws it — a host's, or none when it is hidden —
        // as Android announces outside its visibility checks (K:449, 484, 502) and as UIKit does.
        .onAppear { Self.announce(announcement) }
        .onChange(of: announcement) { _, text in Self.announce(text) }
    }

    /// What VoiceOver hears when the list enters a state: loading, empty, error.
    var announcement: String? {
        switch state {
        case .loading: CometChatStrings.a11yLoadingCallLogs
        case .empty:   CometChatStrings.a11yNoCallLogs
        case .error:   CometChatStrings.a11yErrorLoadingCallLogs
        case .populated, .paginating: nil
        }
    }

    private static func announce(_ text: String?) {
        guard let text else { return }
        AccessibilityNotification.Announcement(text).post()
    }

    /// Non-nil whenever the list is showing.
    var listRenderState: (logs: [ChatCallLog], showLoadMore: Bool, paginating: Bool)? {
        switch state {
        case .populated(let logs, let hasMore): (logs, hasMore, false)
        case .paginating(let logs):             (logs, true, true)
        case .loading, .empty, .error:          nil
        }
    }

    /// Maps the data state onto the scaffold's. The copy the scaffold is handed is never
    /// drawn — the slots above draw each state — but it is Android's all the same.
    var scaffoldState: ListScaffoldState {
        switch state {
        case .loading: .loading
        case .empty:   .empty(.init(icon: "phone.fill", title: CometChatStrings.callLogsEmptyTitle,
                                    subtitle: CometChatStrings.callLogsEmptySubtitle))
        // The error state shows fixed copy, not the exception's text (KL:77-85).
        case .error:   .error(message: CometChatStrings.callLogsErrorSubtitle, retry: onRetry)
        case .populated, .paginating: .content
        }
    }

    /// Writes each row's date with this view's environment. Captured once per body.
    private var dateWriter: (ChatCallLog) -> String {
        let formatter = dateTimeFormatter, now = referenceDate ?? Date()
        let calendar = calendar, timeZone = timeZone, locale = locale
        return { log in
            Self.dateText(for: log, formatter: formatter, now: now, calendar: calendar,
                          timeZone: timeZone, locale: locale)
        }
    }

    /// The row's date: Core's text mapper, in the environment's zone. Views never format.
    static func dateText(for log: ChatCallLog, formatter: (any CometChatDateTimeFormatter)?,
                         now: Date, calendar: Calendar, timeZone: TimeZone, locale: Locale) -> String {
        var calendar = calendar
        calendar.timeZone = timeZone
        return CallLogsText.date(for: log, formatter: formatter, now: now, calendar: calendar, locale: locale)
    }

    /// What this component asks the scaffold for — test seams, because the scaffold's
    /// parameters cannot be read back off a built view.
    var scaffoldChromeForTesting: ListScaffoldChrome { .navigationBar }
    var hidesSearchBoxForTesting: Bool { true }
}

/// v5 paints this screen's navigation bar; the resolver decides whether v6 does.
private struct CallLogsBarBackground: ViewModifier {
    let color: Color?

    func body(content: Content) -> some View {
        if let color {
            content
                .toolbarBackground(color, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
        } else {
            content
        }
    }
}

/// Compose's container stroke and corner radius. Nothing by default, as on v5.
private struct CallLogsContainerBorder: ViewModifier {
    let color: Color
    let width: CGFloat
    let radius: CGFloat

    func body(content: Content) -> some View {
        if width > 0 || radius > 0 {
            content
                .clipShape(RoundedRectangle(cornerRadius: radius))
                .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(color, lineWidth: width))
        } else {
            content
        }
    }
}

// MARK: - Previews

#Preview("Call logs — populated") {
    NavigationStack {
        CometChatCallLogs(state: .populated(ChatCallLog.samples, hasMore: false))
    }
    .cometChatReferenceDate(ChatCallLog.sampleNow)
}

#Preview("Call logs — loading, empty, error") {
    TabView {
        NavigationStack { CometChatCallLogs(state: .loading) }.tabItem { Text(verbatim: "Loading") }
        NavigationStack { CometChatCallLogs(state: .empty) }.tabItem { Text(verbatim: "Empty") }
        NavigationStack { CometChatCallLogs(state: .error(.init("x")), onRetry: {}) }
            .tabItem { Text(verbatim: "Error") }
    }
}

#Preview("Call logs — extremes, dark") {
    NavigationStack {
        CometChatCallLogs(state: .populated(ChatCallLog.sampleExtremes, hasMore: false))
    }
    .cometChatReferenceDate(ChatCallLog.sampleNow)
    .environment(\.colorScheme, .dark)
}
