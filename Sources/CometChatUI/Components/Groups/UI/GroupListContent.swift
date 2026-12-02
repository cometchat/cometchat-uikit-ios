import SwiftUI

// The scrollable list body: rows, taps, the long press, swipe actions and the context menu.

extension CometChatGroups {
    @ViewBuilder
    func list(_ header: AnyView, _ groups: [ChatGroup], showLoadMore: Bool, paginating: Bool,
              _ s: ResolvedGroupsStyle) -> some View {
        // `List`, not ScrollView + LazyVStack: `.swipeActions` is a List-only modifier, and
        // List gives real cell reuse.
        List {
            header
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .id("cometchat.groups.header")

            ForEach(groups) { group in
                let options = menuOptions(for: group)
                GroupRowButton {
                    tap(group)
                } label: {
                    resolvedItemView?(group, selection.contains(group.id)) ?? AnyView(GroupListItem(
                        group: group, style: s.item,
                        isSelected: selection.contains(group.id),
                        hideGroupType: isGroupTypeHidden,
                        selectionMode: selectionMode,
                        leadingView: resolvedLeadingView, titleView: resolvedTitleView,
                        subtitleView: resolvedSubtitleView, trailingView: resolvedTrailingView))
                }
                // The long press is the callback or the menu, never both — which is also the
                // Kotlin View toolkit's rule: a long-click listener replaces its popup, and
                // with none set the popup opens in selection mode too (ledger GR14).
                .modifier(GroupRowLongPress(
                    behaviour: longPress(for: group),
                    onLongClick: { onItemLongClick?(group) },
                    options: options,
                    onOptionSelected: { onOptionSelected?(group, $0) }))
                // The same options as trailing swipe actions — v5's shape for them. A full
                // swipe never fires the first one. Not attached to a row with no options: an
                // empty set of swipe actions leaves the list tracking a swipe that reveals
                // nothing, and the app busy for minutes (found by the members list's UI tests).
                .modifier(GroupRowSwipe(options: options, onOptionSelected: { onOptionSelected?(group, $0) }))
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .overlay(alignment: .bottom) {
                    // Drawn by the Kit so it can be hidden by default (GR16) and never
                    // follows the last row.
                    if !isSeparatorHidden, group.id != groups.last?.id {
                        Rectangle().fill(s.item.separatorColor).frame(height: s.item.separatorHeight)
                    }
                }
            }

            if paginating {
                ProgressView().frame(maxWidth: .infinity).padding(.vertical, 16)
                    .listRowInsets(EdgeInsets()).listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .accessibilityLabel(CometChatStrings.loadingMore)
            } else if showLoadMore {
                Color.clear.frame(height: 1)
                    .listRowInsets(EdgeInsets()).listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .onAppear { onLoadMore?() }
            }
        }
        .listStyle(.plain)
        .accessibilityLabel(CometChatStrings.groupsListDescription(groups.count))
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
        .modifier(GroupsScrollToTop(token: scrollToTopToken, ids: groups.map(\.id)))
    }

    /// A tap. Outside selection mode it is `onItemClick`, for a joined and an unjoined group
    /// alike — the component joins nothing (ledger GR11). In selection mode the Kotlin View
    /// toolkit's rule applies: with a click handler set, the handler is called and **nothing
    /// is selected**; the selection toggles only when there is no handler (GR13).
    /// In selection mode a tap calls the click handler, when there is one, **and** selects or
    /// deselects, reporting the new set. Outside it a tap opens a joined group or a password
    /// one (the app asks the password) and joins a public one.
    func tap(_ group: ChatGroup) {
        guard selectionMode == .disabled else {
            onItemClick?(group)
            let next = GroupsInteraction.tapped(selection, id: group.id, mode: selectionMode)
            onSelectionChange?(next)
            onSelection?(next)
            return
        }
        switch GroupsInteraction.tap(on: group) {
        case .open:    onItemClick?(group)
        case .join:    onJoinGroup?(group)
        case .nothing: break
        }
    }

    /// What a long press on the row does: the handler when one is set — it replaces the menu,
    /// in selection mode too — otherwise the options when there are any (GR14).
    func longPress(for group: ChatGroup) -> GroupLongPress {
        if onItemLongClick != nil { return .callback }
        return menuOptions(for: group).isEmpty ? .nothing : .menu
    }

    /// `options` then `addOptions`, both shown (GR15). The groups list has no options of its
    /// own, so with neither set a row has no menu and no swipe actions.
    func menuOptions(for group: ChatGroup) -> [MenuOption] {
        (options?(group) ?? []) + (addOptions?(group) ?? [])
    }
}

/// A row button that drops search focus before running its action. The environment read
/// must happen here, below the scaffold that supplies it.
private struct GroupRowButton<Label: View>: View {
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
private struct GroupRowLongPress: ViewModifier {
    let behaviour: GroupLongPress
    let onLongClick: () -> Void
    let options: [MenuOption]
    let onOptionSelected: (MenuOption) -> Void

    func body(content: Content) -> some View {
        switch behaviour {
        case .callback:
            content.simultaneousGesture(
                LongPressGesture(minimumDuration: 0.4).onEnded { _ in onLongClick() })
        case .menu:
            content.contextMenu {
                ForEach(options) { option in
                    Button(role: option.isDestructive ? .destructive : nil) {
                        onOptionSelected(option)
                    } label: {
                        if let image = option.systemImage {
                            Label(option.title, systemImage: image)
                        } else {
                            Text(option.title)
                        }
                    }
                }
            }
        case .nothing:
            content
        }
    }
}

/// What a long press on a group row does.
enum GroupLongPress: Equatable { case callback, menu, nothing }

/// The scroll-to-top token — Android's `scrollToTopEvent`. Its list returns to the top only
/// when the first visible row is within the first three (K:566–572, C:490–497), so a reader
/// further down keeps their place when a group is created elsewhere. In a modifier of its own
/// so the scroll position, which SwiftUI writes on every frame, does not re-run the rows.
private struct GroupsScrollToTop: ViewModifier {
    let token: Int
    let ids: [String]
    @State private var position = ScrollPosition(idType: String.self)

    func body(content: Content) -> some View {
        content
            .scrollPosition($position, anchor: .top)
            .onChange(of: token) { _, _ in
                let top = position.viewID(type: String.self).flatMap { ids.firstIndex(of: $0) }
                guard ScrollRules.returnsToTop(firstVisibleRow: top) else { return }
                withAnimation { position.scrollTo(edge: .top) }
            }
    }
}

/// The row's options as trailing swipe actions, when it has any.
private struct GroupRowSwipe: ViewModifier {
    let options: [MenuOption]
    let onOptionSelected: (MenuOption) -> Void

    func body(content: Content) -> some View {
        if options.isEmpty {
            content
        } else {
            content.swipeActions(edge: .trailing, allowsFullSwipe: false) {
                ForEach(options) { option in
                    Button(role: option.isDestructive ? .destructive : nil) {
                        onOptionSelected(option)
                    } label: {
                        if let image = option.systemImage {
                            Label(option.title, systemImage: image)
                        } else {
                            Text(option.title)
                        }
                    }
                }
            }
        }
    }
}
