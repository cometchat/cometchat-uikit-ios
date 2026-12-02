import SwiftUI

// The scrollable list body: the letter sections, taps, the long press, swipe actions and the
// context menu.

extension CometChatUsers {
    @ViewBuilder
    func list(_ sections: [UserListSection],
              showLoadMore: Bool, paginating: Bool,
              _ s: ResolvedUsersStyle) -> some View {
        // `List`, not ScrollView + LazyVStack: `.swipeActions` is a List-only modifier, List
        // gives real cell reuse, and a plain List pins section headers — the sticky header.
        // No scaffold header row: under `.navigationBar` chrome — the only one Users has — it is
        // always empty, and an empty row ahead of the letters is a section of its own.
        let lastID = sections.last?.users.last?.id
        List {
            ForEach(sections) { section in
                Section {
                    ForEach(section.users) { user in
                        row(user, s)
                            .listRowInsets(EdgeInsets())
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                            .overlay(alignment: .bottom) {
                                // Drawn by the Kit so it can be hidden by default (K:158) and
                                // never follows the last row (KA:217). Inset to the text.
                                if !isSeparatorHidden, user.id != lastID {
                                    Rectangle().fill(s.item.separatorColor)
                                        .frame(height: s.item.separatorHeight)
                                        .padding(.leading, s.item.separatorInset)
                                }
                            }
                    }
                } header: {
                    // Kept while searching: Android sections the results too (KA:240–298).
                    if !isStickyHeaderHidden {
                        UserSectionHeader(title: section.title, style: s)
                            .listRowInsets(EdgeInsets())
                    }
                }
                .listSectionSeparator(.hidden)
            }

            if paginating {
                ProgressView().frame(maxWidth: .infinity).padding(.vertical, 16)
                    .listRowInsets(EdgeInsets()).listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .accessibilityLabel(CometChatStrings.loadingMoreUsers)
            } else if showLoadMore {
                // The very bottom asks for more — the Kotlin list's trigger (K:170–176).
                Color.clear.frame(height: 1)
                    .listRowInsets(EdgeInsets()).listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .onAppear { onLoadMore?() }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
        // v5 turns off the plain table's 22-pt padding above each section header
        // (`sectionHeaderTopPadding = 0`, V5:97–99); the header is its own height, as on UIKit.
        .environment(\.defaultMinListHeaderHeight, 0)
        .listSectionSpacing(0)
        // …and its plain-style top margin, which sat "A" 22 pt below UIKit's first header.
        .contentMargins(.top, 0, for: .scrollContent)
        // The Kotlin list never acts on the view model's scroll-to-top event: an online user
        // moves to the top without the list moving (ledger US9).
    }

    @ViewBuilder private func row(_ user: ChatUser, _ s: ResolvedUsersStyle) -> some View {
        let options = menuOptions(for: user)
        let isSelected = selection.contains(user.id)
        if let custom = resolvedItemView {
            // A custom row gets no tap, long press or selection from the Kit — both Android
            // toolkits leave it to the row's own view (ledger US4; KVH:193–196, C:530–531).
            custom(user, isSelected)
        } else {
            UserRowButton {
                tap(user)
            } label: {
                UserListItem(
                    user: user, style: s.item,
                    isSelected: isSelected,
                    hideStatusIndicator: isStatusIndicatorHidden,
                    selectionMode: selectionMode,
                    leadingView: resolvedLeadingView, titleView: resolvedTitleView,
                    subtitleView: resolvedSubtitleView, trailingView: resolvedTrailingView)
            }
            // The long press is the callback or the menu, never both: `.contextMenu` claims the
            // press outright on SwiftUI. Kotlin calls both (K:420–428); the callback wins here
            // when one is set, as on the groups list — the same rule on both iOS toolkits.
            .modifier(UserRowLongPress(
                behaviour: longPress(for: user, options: options),
                onLongClick: { onItemLongClick?(user) },
                options: options,
                onOptionSelected: { onOptionSelected?(user, $0) }))
            // The same options as trailing swipe actions — v5's shape for them. Not attached to
            // a row with none: an empty set of swipe actions leaves the list tracking a swipe
            // that reveals nothing, and the app busy for minutes (traps.md).
            .modifier(UserRowSwipe(options: options, onOptionSelected: { onOptionSelected?(user, $0) }))
        }
    }

    /// A tap. Outside selection mode it is `onItemClick`; in a selection mode it selects or
    /// deselects by the store's rule and nothing else (K:412–418).
    func tap(_ user: ChatUser) {
        guard selectionMode != .disabled else {
            onItemClick?(user)
            return
        }
        onSelectionChange?(UsersSelectionRule.tapped(selection, id: user.id, mode: selectionMode))
    }

    /// What a long press on the row does: the handler when one is set, otherwise the options
    /// when there are any.
    func longPress(for user: ChatUser, options: [MenuOption]) -> UserLongPress {
        if onItemLongClick != nil { return .callback }
        return options.isEmpty ? .nothing : .menu
    }

    /// `options` replaces the (empty) default; otherwise `addOptions` is added to it
    /// (K:431–441). The users list has no options of its own.
    func menuOptions(for user: ChatUser) -> [MenuOption] {
        if let options { return options(user) }
        return addOptions?(user) ?? []
    }
}

/// A row button that drops search focus before running its action. The environment read must
/// happen here, below the scaffold that supplies it.
private struct UserRowButton<Label: View>: View {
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

/// What a long press on a user row does.
enum UserLongPress: Equatable { case callback, menu, nothing }

/// With a long-click handler the long press calls it; without one it opens the options, when
/// there are any.
private struct UserRowLongPress: ViewModifier {
    let behaviour: UserLongPress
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
                    UserOptionButton(option: option, onOptionSelected: onOptionSelected)
                }
            }
        case .nothing:
            content
        }
    }
}

/// The row's options as trailing swipe actions, when it has any. A full swipe never fires the
/// first one.
private struct UserRowSwipe: ViewModifier {
    let options: [MenuOption]
    let onOptionSelected: (MenuOption) -> Void

    func body(content: Content) -> some View {
        if options.isEmpty {
            content
        } else {
            content.swipeActions(edge: .trailing, allowsFullSwipe: false) {
                ForEach(options) { option in
                    UserOptionButton(option: option, onOptionSelected: onOptionSelected)
                }
            }
        }
    }
}

private struct UserOptionButton: View {
    let option: MenuOption
    let onOptionSelected: (MenuOption) -> Void

    var body: some View {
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
