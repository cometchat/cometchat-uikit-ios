import SwiftUI

// The scrollable list body: rows, taps, the long press, swipe actions and the context menu.

/// One thing a member's row offers: one of the three stock actions, or an integrator's.
enum GroupMemberRowOption: Identifiable, Equatable {
    case action(GroupMemberAction)
    case custom(MenuOption)

    var id: String {
        switch self {
        case .action(let action): "cometchat.\(action.rawValue)"
        case .custom(let option): option.id
        }
    }

    var title: String {
        switch self {
        case .action(let action): GroupMembersText.actionName(action)
        case .custom(let option): option.title
        }
    }
}

extension CometChatGroupMembers {
    @ViewBuilder
    func list(_ header: AnyView, _ members: [ChatGroupMember], showLoadMore: Bool, paginating: Bool,
              _ s: ResolvedGroupMembersStyle) -> some View {
        // `List`, not ScrollView + LazyVStack: `.swipeActions` is a List-only modifier.
        List {
            header
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)

            ForEach(members) { member in
                // Built for this member, when its row renders — there is no shared "current
                // member" to go stale (Android's N1).
                let rowOptions = rowOptions(for: member)
                let isSelected = selection.contains(member.id)
                GroupMemberRowButton {
                    tap(member)
                } label: {
                    resolvedListItemView?(member, isSelected) ?? AnyView(GroupMemberListItem(
                        member: member, isOwner: member.id == group.ownerUID, viewerUID: viewerUID,
                        style: s.item, isSelected: isSelected,
                        hideUserStatus: isUserStatusHidden, selectionMode: selectionMode,
                        leadingView: resolvedLeadingView, titleView: resolvedTitleView,
                        subtitleView: resolvedSubtitleView, tailView: resolvedTailView))
                }
                // The long press is the callback or the menu, never both (CLI:424–430,
                // K:377–380).
                .modifier(GroupMemberRowLongPress(
                    behaviour: longPress(for: member), onLongClick: { onItemLongClick?(member) },
                    options: rowOptions, choose: { choose($0, for: member) }))
                // The same options as trailing swipe actions — v5's shape for them, in v5's
                // colours. A full swipe never fires the first one. Not attached at all to a
                // row with nothing to offer: an empty set of swipe actions leaves the list
                // tracking a swipe that reveals nothing.
                .modifier(GroupMemberRowSwipe(options: rowOptions, tint: { swipeTint($0, s) },
                                              choose: { choose($0, for: member) }))
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .overlay(alignment: .bottom) {
                    if !isSeparatorHidden, member.id != members.last?.id {
                        Rectangle().fill(s.item.separatorColor).frame(height: s.item.separatorHeight)
                    }
                }
            }

            if paginating {
                ProgressView().frame(maxWidth: .infinity).padding(.vertical, 16)
                    .listRowInsets(EdgeInsets()).listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .accessibilityLabel(CometChatStrings.audioLoadingAccessibility)
            } else if showLoadMore {
                Color.clear.frame(height: 1)
                    .listRowInsets(EdgeInsets()).listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .onAppear { onLoadMore?() }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
    }

    /// A tap: with a click handler set, the handler is called and nothing is selected; with
    /// none, a selection mode decides. A tap on a selected member deselects it, in single
    /// mode too; with `furtherSelectionEnabled` off, that is all a tap can do.
    func tap(_ member: ChatGroupMember) {
        if let onItemClick {
            onItemClick(member)
        } else if selectionMode != .disabled {
            onSelectionChange?(GroupMembersSelection.tapped(selection, id: member.id, mode: selectionMode,
                                                            furtherSelectionEnabled: furtherSelectionEnabled))
        }
    }

    /// What a long press on the row does: the handler when one is set — it replaces the menu
    /// — otherwise the options when there are any.
    func longPress(for member: ChatGroupMember) -> GroupLongPress {
        if onItemLongClick != nil { return .callback }
        return rowOptions(for: member).isEmpty ? .nothing : .menu
    }

    /// v5's rule (`trailingSwipeActionsConfigurationForRowAt`): a non-empty `options` takes
    /// the stock actions' place; otherwise the stock actions this viewer may take on this
    /// member. **`addOptions` follows either.**
    func rowOptions(for member: ChatGroupMember) -> [GroupMemberRowOption] {
        let added = (addOptions?(member) ?? []).map(GroupMemberRowOption.custom)
        if let custom = options?(member), !custom.isEmpty {
            return custom.map(GroupMemberRowOption.custom) + added
        }
        let stock = GroupMembersPermissions.options(
            for: member, ownerUID: group.ownerUID, viewerUID: viewerUID, viewerScope: viewerScope,
            disableKick: isKickDisabled, disableBan: isBanDisabled,
            disableChangeScope: isChangeScopeDisabled)
        return stock.map(GroupMemberRowOption.action) + added
    }

    func choose(_ option: GroupMemberRowOption, for member: ChatGroupMember) {
        switch option {
        case .action(.kick):        onKick?(member)
        case .action(.ban):         onBan?(member)
        case .action(.changeScope): onChangeScope?(member)
        // v5: an option of your own whose id is "kick" or "ban" does that, with no question.
        case .custom(let custom) where custom.id == GroupMemberAction.kick.rawValue: onKickConfirmed?(member)
        case .custom(let custom) where custom.id == GroupMemberAction.ban.rawValue:  onBanConfirmed?(member)
        case .custom(let custom):   onOptionSelected?(member, custom)
        }
    }

    /// v5's fills: Scope primary, Ban warning, Kick error (V5:283, 318, 349). An
    /// integrator's option takes the system's — red when destructive.
    func swipeTint(_ option: GroupMemberRowOption, _ s: ResolvedGroupMembersStyle) -> Color? {
        switch option {
        case .action(.changeScope): s.scopeActionColor
        case .action(.ban):         s.banActionColor
        case .action(.kick):        s.kickActionColor
        case .custom(let custom):   custom.isDestructive ? s.kickActionColor : nil
        }
    }
}

/// An option's title and glyph: v5's for the three stock actions — the Ban glyph is the
/// library's own art — and the integrator's SF Symbol for theirs.
struct GroupMemberOptionLabel: View {
    let option: GroupMemberRowOption

    var body: some View {
        switch option {
        case .action(.changeScope):
            Label(option.title, systemImage: "arrow.triangle.2.circlepath.circle")
        case .action(.ban):
            Label { Text(option.title) } icon: { Image(.groupsBan) }
        case .action(.kick):
            Label(option.title, systemImage: "minus.circle")
        case .custom(let custom):
            if let image = custom.systemImage { Label(custom.title, systemImage: image) } else { Text(custom.title) }
        }
    }
}

/// A row button that drops search focus before running its action. The environment read
/// must happen here, below the scaffold that supplies it.
private struct GroupMemberRowButton<Label: View>: View {
    @Environment(\.cometChatDismissSearchFocus) private var dismissSearchFocus

    let action: () -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        Button {
            dismissSearchFocus()
            action()
        } label: {
            label()
        }
        .buttonStyle(.plain)
    }
}

/// With a long-click handler the long press calls it; without one it opens the options, when
/// there are any. `.contextMenu` claims the press outright, so the two cannot share it.
private struct GroupMemberRowLongPress: ViewModifier {
    let behaviour: GroupLongPress
    let onLongClick: () -> Void
    let options: [GroupMemberRowOption]
    let choose: (GroupMemberRowOption) -> Void

    func body(content: Content) -> some View {
        switch behaviour {
        case .callback:
            content.simultaneousGesture(
                LongPressGesture(minimumDuration: 0.4).onEnded { _ in onLongClick() })
        case .menu:
            content.contextMenu {
                ForEach(options) { option in
                    Button(role: isDestructive(option) ? .destructive : nil) {
                        choose(option)
                    } label: {
                        GroupMemberOptionLabel(option: option)
                    }
                }
            }
        case .nothing:
            content
        }
    }

    private func isDestructive(_ option: GroupMemberRowOption) -> Bool {
        switch option {
        case .action(.kick), .action(.ban): true
        case .action(.changeScope):         false
        case .custom(let custom):           custom.isDestructive
        }
    }
}

/// The row's options as trailing swipe actions, when it has any.
private struct GroupMemberRowSwipe: ViewModifier {
    let options: [GroupMemberRowOption]
    let tint: (GroupMemberRowOption) -> Color?
    let choose: (GroupMemberRowOption) -> Void

    func body(content: Content) -> some View {
        if options.isEmpty {
            content
        } else {
            content.swipeActions(edge: .trailing, allowsFullSwipe: false) {
                ForEach(options) { option in
                    Button { choose(option) } label: { GroupMemberOptionLabel(option: option) }
                        // v5's glyphs are the outline ones; a swipe action fills them otherwise.
                        .symbolVariant(.none)
                        .tint(tint(option))
                        .accessibilityIdentifier("cometchat.groupmembers.swipe.\(option.id)")
                }
            }
        }
    }
}
