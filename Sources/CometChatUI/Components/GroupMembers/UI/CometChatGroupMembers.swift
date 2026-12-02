import SwiftUI

// The group-members list. A function of a group, a `GroupMembersState`, a
// `GroupMembersDialog` and a viewer — no SDK, no store, no network — so every state renders
// in the storybook. It composes `CometChatListScaffold`.
//
// The parameters are named as Compose's `CometChatGroupMembers` names them (C:218–257); the
// look **and the behaviour** are iOS v5's (`master-v5`): who may do what, what a tap selects,
// how the confirmations read, what a custom view displaces.

public struct CometChatGroupMembers: View {

    // Data
    let group: ChatGroup
    let state: GroupMembersState
    let dialog: GroupMembersDialog
    /// The logged-in user's uid: their row is "You", and with the group's owner and the rows
    /// on screen it decides which actions each row offers.
    let viewerUID: String?
    let selection: Set<String>
    // Style
    let style: CometChatGroupMembersStyle
    // Toolbar
    let title: String?
    let hideToolbar: Bool
    let hideBackButton: Bool
    let overflowMenu: (() -> AnyView)?
    // Search
    let hideSearch: Bool
    let searchText: String
    let searchPlaceholderText: String?
    // Selection
    let selectionMode: SelectionMode
    /// Off: a tap can deselect a member and cannot select another.
    let furtherSelectionEnabled: Bool
    /// A kick, ban or scope change is in flight.
    let isActionInFlight: Bool
    // Visibility
    let hideSeparator: Bool
    let hideUserStatus: Bool
    let disableKick: Bool
    let disableBan: Bool
    let disableChangeScope: Bool
    let hideLoadingState: Bool
    let hideEmptyState: Bool
    let hideErrorState: Bool
    // Slots
    let loadingView: (() -> AnyView)?
    let emptyView: (() -> AnyView)?
    let errorView: ((GroupMembersError) -> AnyView)?
    let listItemView: ((ChatGroupMember, Bool) -> AnyView)?
    let leadingView: ((ChatGroupMember) -> AnyView)?
    let titleView: ((ChatGroupMember) -> AnyView)?
    let subtitleView: ((ChatGroupMember) -> AnyView)?
    let tailView: ((ChatGroupMember) -> AnyView)?
    // Menus
    let options: ((ChatGroupMember) -> [MenuOption])?
    let addOptions: ((ChatGroupMember) -> [MenuOption])?
    // Callbacks
    let onItemClick: ((ChatGroupMember) -> Void)?
    let onItemLongClick: ((ChatGroupMember) -> Void)?
    let onBack: (() -> Void)?
    /// Fires from the selection bar's **Done**, with the whole set — v5's
    /// `onSelectedItemProceed`. Each change is reported through `onSelectionChange`.
    let onSelection: ((Set<String>) -> Void)?
    let onSearchTextChange: ((String) -> Void)?
    // iOS-only: a pure component has no view model to call.
    let onSelectionChange: ((Set<String>) -> Void)?
    /// The selection bar's discard: the owner clears the selection and leaves selection mode.
    let onSelectionDiscard: (() -> Void)?
    let onLoadMore: (() -> Void)?
    let onRetry: (() -> Void)?
    let onRefresh: (@Sendable () async -> Void)?
    /// A default action was chosen from the row's menu or swipe. Each asks a question — the
    /// component renders the answer as `dialog`.
    let onKick: ((ChatGroupMember) -> Void)?
    let onBan: ((ChatGroupMember) -> Void)?
    let onChangeScope: ((ChatGroupMember) -> Void)?
    let onOptionSelected: ((ChatGroupMember, MenuOption) -> Void)?
    /// "Yes" on the kick or ban confirmation.
    let onKickConfirmed: ((ChatGroupMember) -> Void)?
    let onBanConfirmed: ((ChatGroupMember) -> Void)?
    /// Save on the scope sheet, with the scope selected — which may be the member's current
    /// one, unchanged.
    let onScopeSelected: ((ChatGroupMember, GroupMemberScope) -> Void)?
    /// "No", Cancel, or the sheet swiped away.
    let onDialogDismiss: (() -> Void)?

    public init(
        group: ChatGroup,
        state: GroupMembersState,
        dialog: GroupMembersDialog = .hidden,
        viewerUID: String? = nil,
        selection: Set<String> = [],
        style: CometChatGroupMembersStyle = .init(),
        title: String? = nil,
        hideToolbar: Bool = false,
        // Shown by default, as v5's Cancel is.
        hideBackButton: Bool = false,
        overflowMenu: (() -> AnyView)? = nil,
        hideSearch: Bool = false,
        searchText: String = "",
        searchPlaceholderText: String? = nil,
        selectionMode: SelectionMode = .disabled,
        furtherSelectionEnabled: Bool = true,
        isActionInFlight: Bool = false,
        hideSeparator: Bool = true,
        hideUserStatus: Bool = false,
        disableKick: Bool = false,
        disableBan: Bool = false,
        disableChangeScope: Bool = false,
        hideLoadingState: Bool = false,
        hideEmptyState: Bool = false,
        hideErrorState: Bool = false,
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
        onItemClick: ((ChatGroupMember) -> Void)? = nil,
        onItemLongClick: ((ChatGroupMember) -> Void)? = nil,
        onBack: (() -> Void)? = nil,
        onSelection: ((Set<String>) -> Void)? = nil,
        onSearchTextChange: ((String) -> Void)? = nil,
        onSelectionChange: ((Set<String>) -> Void)? = nil,
        onSelectionDiscard: (() -> Void)? = nil,
        onLoadMore: (() -> Void)? = nil,
        onRetry: (() -> Void)? = nil,
        onRefresh: (@Sendable () async -> Void)? = nil,
        onKick: ((ChatGroupMember) -> Void)? = nil,
        onBan: ((ChatGroupMember) -> Void)? = nil,
        onChangeScope: ((ChatGroupMember) -> Void)? = nil,
        onOptionSelected: ((ChatGroupMember, MenuOption) -> Void)? = nil,
        onKickConfirmed: ((ChatGroupMember) -> Void)? = nil,
        onBanConfirmed: ((ChatGroupMember) -> Void)? = nil,
        onScopeSelected: ((ChatGroupMember, GroupMemberScope) -> Void)? = nil,
        onDialogDismiss: (() -> Void)? = nil
    ) {
        self.group = group; self.state = state; self.dialog = dialog; self.viewerUID = viewerUID
        self.selection = selection; self.style = style
        self.title = title; self.hideToolbar = hideToolbar; self.hideBackButton = hideBackButton
        self.overflowMenu = overflowMenu
        self.hideSearch = hideSearch; self.searchText = searchText
        self.searchPlaceholderText = searchPlaceholderText
        self.selectionMode = selectionMode; self.furtherSelectionEnabled = furtherSelectionEnabled
        self.isActionInFlight = isActionInFlight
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
        self.onBack = onBack; self.onSelection = onSelection
        self.onSearchTextChange = onSearchTextChange
        self.onSelectionChange = onSelectionChange; self.onSelectionDiscard = onSelectionDiscard
        self.onLoadMore = onLoadMore; self.onRetry = onRetry; self.onRefresh = onRefresh
        self.onKick = onKick; self.onBan = onBan; self.onChangeScope = onChangeScope
        self.onOptionSelected = onOptionSelected
        self.onKickConfirmed = onKickConfirmed; self.onBanConfirmed = onBanConfirmed
        self.onScopeSelected = onScopeSelected; self.onDialogDismiss = onDialogDismiss
    }

    @Environment(\.cometChatTheme) var theme
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.cometChatRenderPath) var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.cometChatHiddenGroupMembersElements) private var hiddenElements

    // Hidden if the initialiser says so OR the environment does. Union, not override.
    var isToolbarHidden: Bool       { hideToolbar        || hiddenElements.contains(.toolbar) }
    var isBackButtonHidden: Bool    { hideBackButton     || hiddenElements.contains(.backButton) }
    var isSearchHidden: Bool        { hideSearch         || hiddenElements.contains(.search) }
    var isUserStatusHidden: Bool    { hideUserStatus     || hiddenElements.contains(.userStatus) }
    var isSeparatorHidden: Bool     { hideSeparator      || hiddenElements.contains(.separator) }
    var isLoadingStateHidden: Bool  { hideLoadingState   || hiddenElements.contains(.loadingState) }
    var isEmptyStateHidden: Bool    { hideEmptyState     || hiddenElements.contains(.emptyState) }
    var isErrorStateHidden: Bool    { hideErrorState     || hiddenElements.contains(.errorState) }
    var isKickDisabled: Bool        { disableKick        || hiddenElements.contains(.kickOption) }
    var isBanDisabled: Bool         { disableBan         || hiddenElements.contains(.banOption) }
    var isChangeScopeDisabled: Bool { disableChangeScope || hiddenElements.contains(.changeScopeOption) }

    @Environment(\.cometChatGroupMemberListItemView) private var envListItemView
    @Environment(\.cometChatGroupMemberLeadingView) private var envLeadingView
    @Environment(\.cometChatGroupMemberTitleView) private var envTitleView
    @Environment(\.cometChatGroupMemberSubtitleView) private var envSubtitleView
    @Environment(\.cometChatGroupMemberTailView) private var envTailView
    @Environment(\.cometChatGroupMembersLoadingView) private var envLoadingView
    @Environment(\.cometChatGroupMembersEmptyView) private var envEmptyView
    @Environment(\.cometChatGroupMembersErrorView) private var envErrorView
    @Environment(\.cometChatGroupMembersOverflowMenu) private var envOverflowMenu

    // An explicit initialiser argument wins over a modifier.
    var resolvedListItemView: ((ChatGroupMember, Bool) -> AnyView)? { listItemView ?? envListItemView }
    var resolvedLeadingView:  ((ChatGroupMember) -> AnyView)? { leadingView ?? envLeadingView }
    var resolvedTitleView:    ((ChatGroupMember) -> AnyView)? { titleView ?? envTitleView }
    var resolvedSubtitleView: ((ChatGroupMember) -> AnyView)? { subtitleView ?? envSubtitleView }
    var resolvedTailView:     ((ChatGroupMember) -> AnyView)? { tailView ?? envTailView }
    var resolvedLoadingView:  (() -> AnyView)? { loadingView ?? envLoadingView }
    var resolvedEmptyView:    (() -> AnyView)? { emptyView ?? envEmptyView }
    var resolvedErrorView:    ((GroupMembersError) -> AnyView)? { errorView ?? envErrorView }
    var resolvedOverflowMenu: (() -> AnyView)? { overflowMenu ?? envOverflowMenu }

    var resolved: ResolvedGroupMembersStyle {
        .init(style, theme: theme, colorScheme: colorScheme, renderPath: renderPath,
              reduceTransparency: reduceTransparency)
    }

    var barTitle: String { title ?? GroupMembersText.title }

    /// `person.fill` at the size v5's 120-pt aspect-fit image view draws it — the users list's, which
    /// draws the same icon (AppearanceParityTests).
    static var emptySymbolSize: CGFloat { CometChatUsers.emptySymbolSize }

    /// The viewer's scope: their own row's, among the rows on screen — a participant when
    /// that row is not loaded (Android's rule).
    var viewerScope: GroupMemberScope {
        GroupMembersPermissions.viewerScope(viewerUID: viewerUID, members: state.members)
    }

    /// The selection bar — the count, the discard and the submit — is up whenever a selection
    /// mode is on, from a count of 0 (Android's Kotlin toolkit).
    var showsSelectionToolbar: Bool { selectionMode != .disabled }

    /// What the back button does: `onBack` when given, otherwise it dismisses — as v5's
    /// Cancel pops or dismisses.
    @Environment(\.dismiss) private var dismiss

    public var body: some View {
        let s = resolved
        CometChatListScaffold(
            title: barTitle,
            state: scaffoldState,
            style: s.scaffold,
            hideToolbar: isToolbarHidden,
            hideBackIcon: isBackButtonHidden,
            onBack: { if let onBack { onBack() } else { dismiss() } },
            overflowMenu: resolvedOverflowMenu,
            onRefresh: onRefresh,
            hideSearchBox: isSearchHidden,
            searchText: searchText,
            searchPlaceholderText: searchPlaceholderText,
            onSearchTextChange: onSearchTextChange,
            selectionMode: selectionMode,
            selectionCount: selection.count,
            // v5's chrome: a system navigation bar with the search field in it (plan D5).
            chrome: .navigationBar,
            // This screen is pushed or presented, never a tab's root: an inline title, as v5.
            titleDisplayMode: .inline,
            searchIsTapThrough: false,
            onSelectionSubmit: { onSelection?(selection) },
            onSelectionDiscard: { onSelectionDiscard?() },
            selectionDiscardLabel: CometChatStrings.discardSelection,
            selectionSubmitLabel: { CometChatStrings.a11ySubmitSelectionOfMembers($0) },
            showsSelectionToolbar: showsSelectionToolbar,
            hideLoadingState: isLoadingStateHidden,
            hideEmptyState: isEmptyStateHidden,
            hideErrorState: isErrorStateHidden,
            loadingView: resolvedLoadingView ?? { AnyView(GroupMembersShimmer(surface: s.shimmerSurface)) },
            emptyView: resolvedEmptyView ?? {
                // v5's empty state has a title and no subtitle.
                AnyView(GroupsStateView(title: CometChatStrings.groupMembersEmptyTitle, subtitle: "",
                                        style: s.emptyState, symbolSize: Self.emptySymbolSize))
            },
            errorView: { retry in
                // A custom error view is handed the error, as Compose's is (C:242).
                if let custom = resolvedErrorView, case .error(let error) = state { return custom(error) }
                // v5's: "Oops!", its sentence, and Retry.
                return AnyView(GroupsStateView(title: CometChatStrings.errorGroupsTitle,
                                               subtitle: CometChatStrings.errorGroupsSubtitle,
                                               style: s.errorState, retry: (s.retry, retry)))
            }
        ) { header in
            // ONE branch for populated + paginating: a branch per state would destroy the
            // subtree between them, and the search field's focus with it.
            if let render = listRenderState {
                list(header, render.members, showLoadMore: render.showLoadMore,
                     paginating: render.paginating, s)
            } else {
                EmptyView()
            }
        }
        .tint(s.navigationBarItemsTintColor)
        .toolbar(isToolbarHidden ? .hidden : .automatic, for: .navigationBar)
        .modifier(GroupMembersBarBackground(color: s.navigationBarBackgroundColor))
        .modifier(GroupMembersContainerBorder(color: s.strokeColor, width: s.strokeWidth, radius: s.cornerRadius))
        .modifier(GroupMembersDialogs(
            dialog: dialog, style: s.scopeChange, viewerScope: viewerScope,
            viewerIsOwner: viewerUID != nil && viewerUID == group.ownerUID,
            onKickConfirmed: onKickConfirmed, onBanConfirmed: onBanConfirmed,
            onScopeSelected: onScopeSelected, onDismiss: onDialogDismiss))
    }

    var listRenderState: (members: [ChatGroupMember], showLoadMore: Bool, paginating: Bool)? {
        switch state {
        case .populated(let members, let hasMore): (members, hasMore, false)
        case .paginating(let members):             (members, true, true)
        case .loading, .empty, .error:             nil
        }
    }

    /// Maps the data state onto the scaffold's. The copy the scaffold is handed is never
    /// drawn — the slots above draw each state — but it is Android's all the same.
    var scaffoldState: ListScaffoldState {
        switch state {
        case .loading: .loading
        case .empty:   .empty(.init(icon: "person.fill", title: CometChatStrings.groupMembersEmptyTitle,
                                    subtitle: ""))
        case .error:   .error(message: CometChatStrings.errorGroupsSubtitle, retry: onRetry)
        case .populated, .paginating: .content
        }
    }

    /// What this component asks the scaffold for — test seams, because the scaffold's
    /// parameters cannot be read back off a built view.
    var scaffoldChromeForTesting: ListScaffoldChrome { .navigationBar }
    var titleDisplayModeForTesting: NavigationBarItem.TitleDisplayMode { .inline }
}

/// v5's container border and rounding (`borderColor` / `borderWidth` / `cornerRadius`), none by
/// default — resolved on the style and, until now, drawn by nothing.
private struct GroupMembersContainerBorder: ViewModifier {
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

/// v5 paints this screen's navigation bar; the resolver decides whether v6 does (plan D2).
private struct GroupMembersBarBackground: ViewModifier {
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

/// The dialog: an alert for the two confirmations — "Yes" and "No" — and the scope sheet for
/// a scope change.
private struct GroupMembersDialogs: ViewModifier {
    let dialog: GroupMembersDialog
    let style: ResolvedScopeChangeStyle
    let viewerScope: GroupMemberScope
    let viewerIsOwner: Bool
    let onKickConfirmed: ((ChatGroupMember) -> Void)?
    let onBanConfirmed: ((ChatGroupMember) -> Void)?
    let onScopeSelected: ((ChatGroupMember, GroupMemberScope) -> Void)?
    let onDismiss: (() -> Void)?
    /// An answer closes the alert or the sheet, and closing either reports a dismissal; one
    /// that follows an answer is not reported. A reference, not a value: the button's action
    /// and the binding's setter run in one update, and a `@State` value written by the first
    /// is not yet readable by the second.
    @State private var answer = Answer()

    private final class Answer { var given = false }

    private var confirmation: (action: GroupMemberAction, member: ChatGroupMember)? {
        switch dialog {
        case .confirmKick(let member): (.kick, member)
        case .confirmBan(let member):  (.ban, member)
        case .hidden, .selectScope:    nil
        }
    }

    private var scopeSelection: (member: ChatGroupMember, current: GroupMemberScope)? {
        if case .selectScope(let member, let current) = dialog { (member, current) } else { nil }
    }

    private func dismissed() {
        if !answer.given { onDismiss?() }
    }

    func body(content: Content) -> some View {
        content
            // Android's confirmation: an alert, with Yes and No. On its own presenter, so No is
            // drawn in `textPrimary` and the screen keeps its bar tint and the host's
            // (`cometChatAlertTint`, ENG-57722).
            .background {
                Color.clear
                    .alert(
                        confirmation.map { GroupMembersText.confirmTitle($0.action, member: $0.member) } ?? "",
                        isPresented: Binding(get: { confirmation != nil },
                                             set: { if !$0, confirmation != nil { dismissed() } }),
                        presenting: confirmation) { asked in
                        Button(CometChatStrings.yes, role: .destructive) {
                            answer.given = true
                            if asked.action == .kick { onKickConfirmed?(asked.member) } else { onBanConfirmed?(asked.member) }
                        }
                        Button(CometChatStrings.no, role: .cancel) { answer.given = true; onDismiss?() }
                    } message: { asked in
                        Text(GroupMembersText.confirmMessage(asked.action, member: asked.member))
                    }
                    .cometChatAlertTint()
            }
            // A new question has not been answered. Not reset when the dialog closes: the
            // setter that reports the closing arrives after it, from a binding made earlier.
            .onChange(of: dialog) { _, new in if new != .hidden { answer.given = false } }
            .sheet(isPresented: Binding(get: { scopeSelection != nil },
                                        set: { if !$0, scopeSelection != nil { dismissed() } })) {
                if let asked = scopeSelection {
                    // All three scopes, the member's own selected; a moderator cannot pick Admin.
                    let scopes = GroupMembersPermissions.scopeOptions
                    CometChatScopeChange(
                        member: asked.member, scopes: scopes, current: asked.current,
                        enabledScopes: scopes.filter {
                            GroupMembersPermissions.canAssign($0, viewerScope: viewerScope,
                                                              viewerIsOwner: viewerIsOwner)
                        },
                        style: style,
                        // Save answers: the sheet closes, and the request follows.
                        onScopeSelected: { answer.given = true; onScopeSelected?(asked.member, $0) },
                        onDismiss: { answer.given = true; onDismiss?() })
                    .presentationDetents([.height(CometChatScopeChange.height(options: scopes.count))])
                    .presentationDragIndicator(.visible)
                }
            }
    }
}

// MARK: - Previews

#Preview("Members — the owner's view") {
    NavigationStack {
        CometChatGroupMembers(group: .sampleForMembers, state: .populated(ChatGroupMember.samples, hasMore: false),
                              viewerUID: ChatGroupMember.sampleOwnerID)
    }
}

#Preview("Members — selection") {
    NavigationStack {
        CometChatGroupMembers(group: .sampleForMembers, state: .populated(ChatGroupMember.samples, hasMore: false),
                              viewerUID: ChatGroupMember.sampleViewerID,
                              selection: ["bob", "carla"], selectionMode: .multiple)
    }
}

#Preview("Members — loading, empty, error") {
    TabView {
        NavigationStack { CometChatGroupMembers(group: .sampleForMembers, state: .loading) }
            .tabItem { Text(verbatim: "Loading") }
        NavigationStack { CometChatGroupMembers(group: .sampleForMembers, state: .empty) }
            .tabItem { Text(verbatim: "Empty") }
        NavigationStack { CometChatGroupMembers(group: .sampleForMembers, state: .error(.init("x")), onRetry: {}) }
            .tabItem { Text(verbatim: "Error") }
    }
}
