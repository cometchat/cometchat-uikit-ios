import SwiftUI

// The list shell every list-type component composes: Conversations, Users,
// Groups, GroupMembers, BannedMembers, CallLogs, Search.
//
// A BASE COMPONENT IS A COMPONENT. It owns states, so it carries its own
// previews, its own story, and its own inventory rows — the same obligations as
// any screen. It is not invisible infrastructure.
//
// Android v6 has no equivalent, and pays for it: CometChatConversations 518
// lines, Users 600, Groups 611, GroupMembers 1119 — each re-implementing
// toolbar, search and state switching. This is an INTERNAL improvement; the
// public API of each component is unchanged, so parity holds (master §5.2).

// MARK: - State

/// The scaffold owns the *presentation* of these states; the component supplies
/// the *content*. "No conversations yet" vs "No users found" is the component's
/// copy rendered in the scaffold's layout — so the layout is verified once, not
/// once per list screen.
public enum ListScaffoldState {
    case loading
    case empty(EmptyContent)
    case searchEmpty(query: String)
    case error(message: String, retry: (() -> Void)?)
    case content
}

public struct EmptyContent {
    public let icon: String
    public let title: String
    public let subtitle: String
    public init(icon: String, title: String, subtitle: String) {
        self.icon = icon; self.title = title; self.subtitle = subtitle
    }
}

/// Shared so the floating action and the header it aligns with can never drift
/// apart — that drift is what made the button look misplaced.
/// File-scope because a generic type cannot hold static stored properties.
enum Metrics {
    static let horizontalPadding: CGFloat = 16
    static let headerTopPadding: CGFloat = 8
    /// The title row's laid-out height — the floating action centres on this.
    static let titleRowHeight: CGFloat = 40
    static let floatingAction: CGFloat = 40
}

// MARK: - Scaffold

public struct CometChatListScaffold<Content: View>: View {

    // Toolbar
    private let title: String
    private let hideToolbar: Bool
    private let hideBackIcon: Bool
    private let onBack: (() -> Void)?
    /// The chevron's glyph and tint. ADDITIVE, defaulted to the scaffold's own (`chevron.backward`,
    /// `iconTintPrimary`), so no existing caller changes; Saved Messages' style sets them.
    private let backIcon: Image?
    private let backIconTint: Color?
    // Search
    private let hideSearchBox: Bool
    private let searchText: String
    private let searchPlaceholderText: String?
    private let hideSearchEndIcon: Bool
    private let onSearchTextChange: ((String) -> Void)?
    private let onSearchClick: (() -> Void)?
    // Selection
    private let selectionMode: SelectionMode
    private let selectionCount: Int
    private let chrome: ListScaffoldChrome
    /// How the system bar draws its title under `.navigationBar` chrome.
    ///
    /// ADDITIVE, defaulted to `.large` so no existing caller changes. `CometChatSearch` needs
    /// `.inline`: v5's Search sets `prefersLargeTitles = false`, `largeTitleDisplayMode = .never`
    /// and never assigns a title at all, so a hardcoded `.large` reserves an empty title band
    /// above the search field that v5 does not have (search plan §7a D24). An inline bar with no
    /// title reserves nothing — measured on a device by `search/spike-chiprail`, where the
    /// surface's own safe area came back as the status bar alone. The members list is pushed or
    /// presented and takes an inline title too.
    private let titleDisplayMode: NavigationBarItem.TitleDisplayMode
    private let searchIsTapThrough: Bool
    private let onSelectionSubmit: (() -> Void)?
    private let onSelectionDiscard: (() -> Void)?
    /// What the selection toolbar's two buttons say to a screen reader. Each list has its own
    /// Android strings for them; `nil` keeps the conversation list's, which were the only ones.
    private let selectionDiscardLabel: String?
    private let selectionSubmitLabel: ((Int) -> String)?
    /// Whether the selection items are up. `nil` keeps the rule the other lists have — a mode
    /// is on and something is selected; the members list decides for itself, because its
    /// toolbar is up at a count of zero (group-members ledger GM19).
    private let showsSelectionToolbar: Bool?
    // State + slots
    private let state: ListScaffoldState
    private let hideLoadingState: Bool
    private let hideEmptyState: Bool
    private let hideErrorState: Bool
    private let loadingView: (() -> AnyView)?
    private let emptyView: (() -> AnyView)?
    private let errorView: ((@escaping () -> Void) -> AnyView)?
    private let style: ResolvedScaffoldStyle
    /// Trailing toolbar slot — Android's `overflowMenu`. Sits beside the title,
    /// left of the floating action so the two never collide.
    private let overflowMenu: (() -> AnyView)?
    private let floatingActionIcon: String?
    private let floatingActionLabel: String?
    private let onFloatingAction: (() -> Void)?
    private let onRefresh: (@Sendable () async -> Void)?
    private let content: (AnyView) -> Content

    public init(
        title: String,
        state: ListScaffoldState,
        style: ResolvedScaffoldStyle,
        hideToolbar: Bool = false,
        hideBackIcon: Bool = true,
        onBack: (() -> Void)? = nil,
        backIcon: Image? = nil,
        backIconTint: Color? = nil,
        overflowMenu: (() -> AnyView)? = nil,
        floatingActionIcon: String? = nil,
        floatingActionLabel: String? = nil,
        onFloatingAction: (() -> Void)? = nil,
        onRefresh: (@Sendable () async -> Void)? = nil,
        hideSearchBox: Bool = false,
        searchText: String = "",
        searchPlaceholderText: String? = nil,
        hideSearchEndIcon: Bool = false,
        onSearchTextChange: ((String) -> Void)? = nil,
        onSearchClick: (() -> Void)? = nil,
        selectionMode: SelectionMode = .disabled,
        selectionCount: Int = 0,
        // `.inList` is what every component does today and stays the default, so adding the
        // bar for one of them changes none of the others (conversations chrome.md §3).
        chrome: ListScaffoldChrome = .inList,
        titleDisplayMode: NavigationBarItem.TitleDisplayMode = .large,
        searchIsTapThrough: Bool = false,
        onSelectionSubmit: (() -> Void)? = nil,
        onSelectionDiscard: (() -> Void)? = nil,
        selectionDiscardLabel: String? = nil,
        selectionSubmitLabel: ((Int) -> String)? = nil,
        showsSelectionToolbar: Bool? = nil,
        hideLoadingState: Bool = false,
        hideEmptyState: Bool = false,
        hideErrorState: Bool = false,
        loadingView: (() -> AnyView)? = nil,
        emptyView: (() -> AnyView)? = nil,
        errorView: ((@escaping () -> Void) -> AnyView)? = nil,
        @ViewBuilder content: @escaping (_ header: AnyView) -> Content
    ) {
        self.title = title; self.state = state; self.style = style
        self.hideToolbar = hideToolbar; self.hideBackIcon = hideBackIcon; self.onBack = onBack
        self.backIcon = backIcon; self.backIconTint = backIconTint
        self.overflowMenu = overflowMenu
        self.floatingActionIcon = floatingActionIcon; self.floatingActionLabel = floatingActionLabel
        self.onFloatingAction = onFloatingAction
        self.onRefresh = onRefresh
        self.hideSearchBox = hideSearchBox; self.searchText = searchText
        self.searchPlaceholderText = searchPlaceholderText; self.hideSearchEndIcon = hideSearchEndIcon
        self.onSearchTextChange = onSearchTextChange
        self.onSearchClick = onSearchClick
        self.selectionMode = selectionMode; self.selectionCount = selectionCount
        self.chrome = chrome; self.titleDisplayMode = titleDisplayMode
        self.searchIsTapThrough = searchIsTapThrough
        self.onSelectionSubmit = onSelectionSubmit
        self.onSelectionDiscard = onSelectionDiscard
        self.selectionDiscardLabel = selectionDiscardLabel
        self.selectionSubmitLabel = selectionSubmitLabel
        self.showsSelectionToolbar = showsSelectionToolbar
        self.hideLoadingState = hideLoadingState; self.hideEmptyState = hideEmptyState
        self.hideErrorState = hideErrorState
        self.loadingView = loadingView; self.emptyView = emptyView; self.errorView = errorView
        self.content = content
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cometChatConnectionNotice) private var connectionNotice

    public var body: some View {
        switch chrome {
        case .inList:       inListChrome
        case .navigationBar: navigationBarChrome
        }
    }

    /// v5's chrome: a system large-title navigation bar with the search field in it
    /// (chrome.md §1). The bar's background and tint stay unset, so iOS draws it — glass on
    /// 26, v5's opaque bar below, and nothing for the Kit to gate (glass.md CG3).
    private var navigationBarChrome: some View {
        VStack(spacing: 0) {
            // Clipped to its own frame: its background ignores the safe area, so unclipped it also filled the
            // navigation bar's zone — a grey band behind the title and the field.
            if let notice = connectionNotice { CometChatConnectionNoticeBar(notice: notice).clipped() }
            stateContent
                .environment(\.cometChatDismissSearchFocus) { barSearchFocused = false }
        }
        .background(style.backgroundColor)
        .scrollDismissesKeyboard(.immediately)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(titleDisplayMode)
        // The system's back button yields to the Kit's chevron, never the other way round: when
        // the Kit draws its own (`hideBackIcon == false`) the system's is hidden so a pushed screen
        // does not show two; when it does not, the system's is left to appear on push as it
        // would on any screen. This read `hideBackIcon` — hiding the system's exactly when the
        // Kit drew none — so a pushed Search showed both chevrons, and a pushed Conversations
        // with the default showed neither.
        // While selecting, the ✕ takes the back button's place (v5 replaces the leading item;
        // Android hides back) — the system's too.
        .navigationBarBackButtonHidden(!hideBackIcon || isSelecting)
        .modifier(SoftTopEdge())
        .background(alignment: .topLeading) {
            // The field is the navigation bar's (`ScaffoldSearchControllerHost`): nothing is laid out
            // here, so no strip sits under the bar and the rows scroll under the field into the bar's
            // own soft edge. `hideSearchBox` installs no search controller at all.
            if !hideSearchBox {
                ScaffoldSearchControllerHost(placeholder: searchPlaceholderText ?? CometChatStrings.search,
                                             text: searchText,
                                             tapThrough: searchIsTapThrough,
                                             hideEndIcon: hideSearchEndIcon,
                                             isFocused: $barSearchFocused,
                                             onTextChange: onSearchTextChange,
                                             onSearchClick: onSearchClick)
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
            }
        }
        .toolbar { barItems }
    }

    /// Back, overflow, and — in selection mode — the count with discard and submit. Toolbar
    /// items, so the system draws them (glass.md CG5): a Kit-drawn selection bar would be a
    /// second surface to gate for no gain.
    @ToolbarContentBuilder private var barItems: some ToolbarContent {
        if !hideBackIcon && !isSelecting {
            ToolbarItem(placement: .topBarLeading) {
                CometChatBackButton(icon: backIcon, tint: backIconTint ?? theme.colors(for: colorScheme).iconTintPrimary) {
                    onBack?()
                }
            }
        }
        if isSelecting {
            // v5's one button: the ✕ and, beside it, the number selected — the count is part of
            // what discards, and the title stays the title (ResolvedSelectionBarStyle).
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    onSelectionDiscard?()
                } label: {
                    HStack(spacing: 8) {
                        selectionBar.discardIcon
                            .foregroundStyle(selectionBar.discardIconTint)
                        Text(verbatim: "\(selectionCount)")
                            .font(selectionBar.countTextFont)
                            .foregroundStyle(selectionBar.countTextColor)
                            .monospacedDigit()
                    }
                }
                .accessibilityLabel(selectionDiscardLabel ?? CometChatStrings.cancel)
                // A bare "2" tells a screen-reader user nothing; the button says what it does,
                // its value how many it would discard.
                .accessibilityValue(CometChatStrings.selectedCount(selectionCount))
                .accessibilityIdentifier("cometchat.selection.discard")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    onSelectionSubmit?()
                } label: {
                    selectionBar.submitIcon
                        .foregroundStyle(selectionBar.submitIconTint.map(AnyShapeStyle.init) ?? AnyShapeStyle(.tint))
                }
                .accessibilityLabel(
                    selectionSubmitLabel?(selectionCount)
                        ?? CometChatStrings.a11ySubmitSelectionOfConversations(selectionCount))
                .accessibilityIdentifier("cometchat.selection.submit")
            }
        } else if let overflowMenu {
            ToolbarItem(placement: .topBarTrailing) { overflowMenu() }
        }
    }

    private var inListChrome: some View {
        ZStack(alignment: .topTrailing) {
            // Bottom layer, so anything above consumes its own taps first. This
            // only ever receives taps that landed on genuinely empty space.
            Color.clear
                .contentShape(.rect)
                .onTapGesture { searchFocused = false }

            VStack(spacing: 0) {
                // Connection state overlays ANY data state, so it sits above the
                // content and below the header — one place, every list screen.
                if let notice = connectionNotice { CometChatConnectionNoticeBar(notice: notice).clipped() }
                stateContent
                    // Rows call this on tap. It cannot be a blanket tap-catcher
                    // over the whole scaffold: the search field lives INSIDE the
                    // scrolling header, so a catcher spanning everything would
                    // race the field's own focus tap and unfocus it the instant
                    // it was tapped.
                    .environment(\.cometChatDismissSearchFocus) { searchFocused = false }
            }
            // Top-trailing, fixed, glass. The header scrolls away beneath it;
            // this does not, so the primary action is always reachable — and at
            // the top, where iOS puts it, rather than as a bottom-right FAB
            // (which would be the Material affordance §5.2b warns about).
            floatingAction
        }
        .background(style.backgroundColor)
        // Dragging the list dismisses the keyboard — the canonical iOS gesture,
        // and the one people actually reach for on a full-screen list.
        .scrollDismissesKeyboard(.immediately)
    }

    /// The scrolling header — title and search travel WITH the list, iOS-style,
    /// rather than sitting in a fixed bar. Components hand this to their
    /// ScrollView as the first element (see `scrollingHeader`).
    ///
    /// **Empty under `.navigationBar` chrome**, where the title and the search field are the
    /// system bar's. The chromes are alternatives, but `stateContent` is shared by both and
    /// hands this to the component in every state, so without the gate a `.navigationBar`
    /// screen draws its title and search twice — once in the bar and once scrolling beneath
    /// it. Conversations is such a screen (D1), and that is exactly what it did.
    @ViewBuilder public var scrollingHeader: some View {
        if !hideToolbar, chrome == .inList {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    if !hideBackIcon {
                        // Shared element: carries the "Back, not the title" label
                        // fix and the reason no container gesture may sit over it.
                        CometChatBackButton(icon: backIcon, tint: backIconTint ?? theme.colors(for: colorScheme).iconTintPrimary) {
                            onBack?()
                        }
                    }
                    Text(title).font(style.titleFont).foregroundStyle(style.titleColor)
                        .contentShape(.rect)
                        .onTapGesture { searchFocused = false }
                    Spacer(minLength: 8)
                    if let overflowMenu { overflowMenu() }
                    // Reserve room so the title never runs under the floating
                    // action pinned above this row.
                    // Only reserve the floating action's space when it is actually
                    // shown. During selection it is not: composing a new chat while
                    // picking existing ones is not a thing anyone does, and the
                    // reserved gutter pushed the selection count underneath the
                    // glass button pinned above this row.
                    //
                    // That is what the accessibility audit was reporting on
                    // selectionMultiple. The count was drawn in `primary` — a
                    // perfectly legible purple — but measured 1.06:1 because the
                    // pixels at its frame were the glass circle covering it. The
                    // text was not low-contrast, it was INVISIBLE, and only the
                    // element tree showed that: a StaticText labelled '2' at
                    // exactly the frame the audit named.
                    if floatingActionIcon != nil && !isSelecting {
                        Color.clear.frame(width: Metrics.floatingAction + 8, height: 1)
                    }
                    if isSelecting {
                        Text(verbatim: "\(selectionCount)")
                            .font(selectionBar.countTextFont)
                            .foregroundStyle(selectionBar.countTextColor)
                            // A bare "2" tells a screen-reader user nothing.
                            .accessibilityLabel(CometChatStrings.selectedCount(selectionCount))
                            .accessibilityIdentifier("cometchat.selection.count")
                    }
                }
                .frame(minHeight: Metrics.titleRowHeight, alignment: .leading)
                .padding(.horizontal, Metrics.horizontalPadding)
                .padding(.top, Metrics.headerTopPadding)
                .padding(.bottom, 12)

                if !hideSearchBox { searchField }
            }
            .frame(maxWidth: .infinity)
            // NOTE: the dismissal gesture is on the TITLE, not on this container.
            //
            // It was on the container, and it swallowed taps to the back button —
            // `onBack` never fired, and the chevron looked perfectly normal. A
            // `TextField` consumes its own taps so the field survived, but a
            // plain `Button` does not, so the back affordance was dead.
            // Scoping the gesture to the title keeps all three behaviours:
            // tapping the title dismisses, tapping the field focuses, tapping
            // back navigates.
        }
    }

    /// Focus is owned by the scaffold, not the component: the field lives here,
    /// and "tap elsewhere to dismiss" has to be enforced across the whole
    /// scaffold body rather than by each of the 24 screens that embed it.
    @FocusState private var searchFocused: Bool
    /// The bar field's focus under `.navigationBar` chrome. A `UISearchBar` is UIKit's first
    /// responder, not a SwiftUI focusable, so it reports and takes focus through this.
    @State private var barSearchFocused = false

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").font(.system(size: 15))
                .foregroundStyle(style.searchPlaceholderColor)
            // A real TextField. The previous static Text *looked* like a search
            // box and could not be typed into — a defect invisible to any visual
            // review, which is why interaction tests exist (§ tests).
            TextField(
                searchPlaceholderText ?? CometChatStrings.search,
                text: Binding(get: { searchText }, set: { onSearchTextChange?($0) })
            )
            .textFieldStyle(.plain)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .foregroundStyle(style.searchTextColor)
            .focused($searchFocused)
            // Android's `onSearchClick`. Focus is the SwiftUI equivalent of
            // clicking into the field — there is no separate tap to observe.
            .onChange(of: searchFocused) { _, focused in
                if focused { onSearchClick?() }
            }
            .submitLabel(.search)
            // At v5's 14-pt body the field is one 18.67-pt line, below the 44-pt minimum the
            // accessibility audit checks (it passed at 17 pt). The target and the accessibility
            // frame grow to 44, centred on the line; the layout and the look do not change.
            .contentShape([.interaction, .accessibility], MinimumHeightShape(minHeight: 44))
            .accessibilityIdentifier("cometchat.search.field")
            if !hideSearchEndIcon && !searchText.isEmpty {
                Button { onSearchTextChange?("") } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 15))
                        .foregroundStyle(style.searchPlaceholderColor)
                        // The GLYPH stays 15pt; the TAP TARGET is 44x44, Apple's
                        // documented minimum. It measured 18x17 — the accessibility
                        // audit reported "Hit area is too small", and a clear button
                        // you have to aim at is a real handling problem, not a
                        // technicality.
                        //
                        // frame + contentShape, not padding: padding would push the
                        // field's layout around and shrink the text area. This grows
                        // only the hit region, leaving the design untouched.
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                // Negative trailing inset absorbs the extra width so the icon still
                // sits where it did — the target extends outward, invisibly.
                .padding(.trailing, -12)
                .accessibilityLabel(CometChatStrings.clearSearch)
                .accessibilityIdentifier("cometchat.search.clear")
            }
        }
        .font(theme.typography.bodyRegular)
        .padding(.horizontal, 12).padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: style.searchCornerRadius)
            .fill(style.searchBackgroundColor))
        .padding(.horizontal, 16).padding(.bottom, 10)
        .accessibilityLabel(CometChatStrings.searchConversations)
    }

    /// Floating glass action. Glass belongs to the NAVIGATION layer, and a
    /// floating primary action is navigation — so this is a correct use of the
    /// material, unlike a glass row or bubble (plan §7.5 rule 1).
    /// Selection is ACTIVE, not merely available. `selectionMode != .disabled`
    /// only says the list supports selection; the count is meaningful once
    /// something is actually selected.
    private var selectionBar: ResolvedSelectionBarStyle {
        style.selectionBar ?? .default(theme: theme, colorScheme: colorScheme)
    }

    private var isSelecting: Bool {
        showsSelectionToolbar ?? (selectionMode != .disabled && selectionCount > 0)
    }

    @ViewBuilder private var floatingAction: some View {
        if let icon = floatingActionIcon, !isSelecting {
            Button { onFloatingAction?() } label: {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(theme.colors(for: colorScheme).iconTintHighlight)
                    .frame(width: Metrics.floatingAction, height: Metrics.floatingAction)
            }
            .cometChatGlassCircle()
            // The glass circle is decoration around the button, not a control of
            // its own. Left unmerged it surfaced as a SEPARATE accessibility
            // element, which cost twice: the audit measured the translucent
            // circle against the backdrop (1.06:1 on white — glass is meant to be
            // barely-there, so it can never pass) and VoiceOver had an extra
            // unlabelled stop next to the real button.
            //
            // Combining makes the button one element with one label. The icon is
            // what identifies the control and it is high-contrast; the circle is
            // ornament, which is exactly the case WCAG 1.4.11 does not cover.
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            // Sits exactly where a trailing item in the title row would, so it
            // reads as part of that row rather than floating between the title
            // and the search field. Header top padding + half the title's line
            // box, minus half the button — keeps the optical centres aligned.
            .padding(.trailing, Metrics.horizontalPadding)
            .padding(.top, Metrics.headerTopPadding
                     + (Metrics.titleRowHeight - Metrics.floatingAction) / 2)
            .accessibilityLabel(floatingActionLabel ?? "")
            .accessibilityIdentifier("cometchat.floatingAction")
        }
    }

    /// Drives the exact closure the search `TextField` binding writes to, so a
    /// test can prove input reaches the owner without needing a UI runner.
    public func debugSetSearchText(_ value: String) { onSearchTextChange?(value) }

    // MARK: State — one exhaustive switch, shared by every list screen

    @ViewBuilder private var stateContent: some View {
        switch state {
        case .loading:
            if !hideLoadingState {
                // Header stays visible in non-content states — iOS keeps the
                // title while a screen is empty or failed.
                VStack(spacing: 0) { scrollingHeader; loadingView?() ?? AnyView(ShimmerList(style: style.shimmer)) }
            } else { Spacer() }
        case .empty(let e):
            if !hideEmptyState {
                VStack(spacing: 0) { scrollingHeader
                    emptyView?() ?? AnyView(StateView(icon: e.icon, title: e.title,
                                                      subtitle: e.subtitle, style: style.emptyState)) }
            } else { Spacer() }
        case .searchEmpty(let query):
            VStack(spacing: 0) { scrollingHeader
                StateView(icon: "magnifyingglass", title: CometChatStrings.noResultsTitle,
                          subtitle: CometChatStrings.noResultsSubtitle(query), style: style.emptyState) }
        case .error(let message, let retry):
            if !hideErrorState {
                VStack(spacing: 0) { scrollingHeader
                    errorView?({ retry?() }) ?? AnyView(
                        StateView(icon: "exclamationmark.triangle", title: CometChatStrings.errorTitle,
                                  subtitle: message, style: style.errorState, retry: retry)) }
            } else { Spacer() }
        case .content:
            // The component owns the ScrollView, so it receives the header and
            // places it as the first element — that is what makes it scroll away.
            // Pull-to-refresh is expected on any iOS list. It lives here so all
            // six list screens get it once, not six times — and only on a list
            // that has something to refresh: `nil` turns it off, rather than
            // leaving a spinner that does nothing.
            if let onRefresh {
                content(AnyView(scrollingHeader))
                    .refreshable { await onRefresh() }
            } else {
                content(AnyView(scrollingHeader))
            }
        }
    }
}

// MARK: - Previews
//
// The scaffold owns these states, so it proves them — not each of the six list
// screens that compose it.

private func previewStyle(_ scheme: ColorScheme = .light) -> ResolvedScaffoldStyle {
    .default(theme: CometChatTheme(), colorScheme: scheme, renderPath: .glass)
}

#Preview("Scaffold — every state") {
    ScrollView {
        VStack(spacing: 16) {
            ForEach(["loading", "empty", "searchEmpty", "error", "content"], id: \.self) { name in
                VStack(alignment: .leading, spacing: 4) {
                    Text(name).font(.caption.bold()).foregroundStyle(.secondary)
                    scaffold(for: name)
                        .frame(height: 240)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(.quaternary))
                }
            }
        }.padding()
    }
}

@ViewBuilder private func scaffold(for name: String) -> some View {
    let s = previewStyle()
    switch name {
    case "loading":
        CometChatListScaffold(title: "Chats", state: .loading, style: s) { _ in EmptyView() }
    case "empty":
        CometChatListScaffold(title: "Chats",
            state: .empty(.init(icon: "bubble.left.and.bubble.right",
                                title: "No conversations yet",
                                subtitle: "Start a chat to see it here")), style: s) { _ in EmptyView() }
    case "searchEmpty":
        CometChatListScaffold(title: "Chats", state: .searchEmpty(query: "zzz"),
                              style: s, searchText: "zzz") { _ in EmptyView() }
    case "error":
        CometChatListScaffold(title: "Chats",
            state: .error(message: "Check your connection", retry: {}), style: s) { _ in EmptyView() }
    default:
        CometChatListScaffold(title: "Chats", state: .content, style: s) { _ in
            VStack { Text("component content goes here").foregroundStyle(.secondary) }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

#Preview("Scaffold — toolbar variants") {
    let s = previewStyle()
    return VStack(spacing: 12) {
        CometChatListScaffold(title: "Chats", state: .content, style: s,
                              floatingActionIcon: "square.and.pencil") { _ in Spacer() }.frame(height: 130)
        CometChatListScaffold(title: "Members", state: .content, style: s,
                              hideBackIcon: false, hideSearchBox: true) { _ in Spacer() }.frame(height: 90)
        CometChatListScaffold(title: "Chats", state: .content, style: s,
                              searchText: "ali", selectionMode: .multiple,
                              selectionCount: 3) { _ in Spacer() }.frame(height: 130)
        CometChatListScaffold(title: "Chats", state: .content, style: s,
                              hideToolbar: true) { _ in Spacer() }.frame(height: 60)
    }
}

#Preview("Scaffold — connection notice over content") {
    CometChatListScaffold(title: "Chats", state: .content, style: previewStyle()) { _ in
        Spacer()
    }
    .cometChatConnectionNotice(.reconnecting)
}

// MARK: - Search focus

extension EnvironmentValues {
    /// Lets scaffold *content* drop search focus without owning the focus state.
    ///
    /// The scaffold owns `@FocusState` because the field is its own, but only the
    /// content knows what a meaningful "elsewhere" tap is — a row, a gap, a
    /// selection toggle. Passing the action down keeps that knowledge where it
    /// belongs and works for all 24 list screens without each re-implementing it.
    @Entry public var cometChatDismissSearchFocus: () -> Void = {}
}

/// A rectangle at least `minHeight` tall, centred on the shape's frame — a hit and
/// accessibility area that reaches past a short view without moving anything.
struct MinimumHeightShape: Shape {
    let minHeight: CGFloat

    func path(in rect: CGRect) -> Path {
        let height = max(rect.height, minHeight)
        return Path(CGRect(x: rect.minX, y: rect.midY - height / 2, width: rect.width, height: height))
    }
}

/// Which chrome a list screen wears.
///
/// `.inList` is the scrolling title-and-search row every component shipped with, and stays the
/// default so adding a bar for one of them changes none of the others. `.navigationBar` is
/// v5's: a system large-title bar with the search field in it (conversations plan D1,
/// `plans/ios-uikit-v6-conversations/chrome.md`).
public enum ListScaffoldChrome: String, Equatable, Sendable, CaseIterable {
    case inList, navigationBar
}

/// Search's own field: a capsule typed into.
///
/// Not `.searchable`. A screen pushed while a system search is presented keeps the navigation
/// bar its destination hides — `.toolbar(.hidden, for: .navigationBar)` does not apply — so a
/// result opened a chat with the bar's back button above the chat header's own: two back buttons.
/// Ending the presentation on the tap does not help (the push lands in the same transaction) and
/// blanks the field while the results stay filtered. A field that never presents a system search
/// leaves the destination's bar its own, and keeps the query for the way back.
///
/// This one owns its focus; `SearchTextFieldContent` is the same field on a caller's focus.
struct SearchTextField: View {
    let placeholder: String
    let text: String
    let onTextChange: ((String) -> Void)?

    @FocusState private var focused: Bool

    var body: some View {
        SearchTextFieldContent(placeholder: placeholder, text: text, onTextChange: onTextChange,
                               focused: $focused)
    }
}

/// `SearchTextField` on a caller's focus, reported as Android's `onSearchClick` when it is taken.
struct SearchTextFieldContent: View {
    let placeholder: String
    let text: String
    let onTextChange: ((String) -> Void)?
    let focused: FocusState<Bool>.Binding
    var onFocus: (() -> Void)? = nil

    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField(placeholder, text: Binding(get: { text }, set: { onTextChange?($0) }))
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                .focused(focused)
                .accessibilityAddTraits(.isSearchField)
                .accessibilityIdentifier("cometchat.search.field")
            if !text.isEmpty {
                Button { onTextChange?("") } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        // A 44-pt target around the glyph; the negative inset keeps the glyph
                        // where the system field draws its own.
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, -12)
                .accessibilityLabel(CometChatStrings.clearSearch)
                .accessibilityIdentifier("cometchat.search.clear")
            }
        }
        .modifier(SearchFieldCapsule())
        // The capsule's padding is the field too: a tap beside the text focuses it.
        .onTapGesture { focused.wrappedValue = true }
        .onChange(of: focused.wrappedValue) { _, isFocused in
            if isFocused { onFocus?() }
        }
        .padding(.horizontal, sizeClass == .regular ? 20 : 16)
        .padding(.bottom, 8)
    }
}

/// The capsule Search's field wears: 44 pt tall, glass through the gate (`CometChatGlassCapsule`).
private struct SearchFieldCapsule: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.body)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .contentShape(Capsule())
            .modifier(CometChatGlassCapsule())
    }
}

/// The top scroll edge effect under the bar, SOFT on every list screen, named rather than left
/// to the system: under a bar with a stacked field the default is the hard style — a flat band
/// behind the title and field with a hard edge across the rows. Seen on an iPhone on iOS 27 on
/// Users; the UIKit toolkit's list base sets `topEdgeEffect.style = .soft` for the same reason.
private struct SoftTopEdge: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            content
        }
    }
}
