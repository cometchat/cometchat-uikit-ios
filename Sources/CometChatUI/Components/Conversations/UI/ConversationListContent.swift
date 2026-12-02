import SwiftUI

// The scrollable list body, its menus and selection handling.
// Mirrors Android's ConversationListContent.kt.

extension CometChatConversations {
    @ViewBuilder
    func list(_ header: AnyView, _ entries: [ConversationListEntry],
              showLoadMore: Bool, paginating: Bool,
              _ s: ResolvedConversationsStyle) -> some View {
        // `List`, not ScrollView + LazyVStack.
        //
        // `.swipeActions` is a List-only modifier: outside one it compiles,
        // attaches and silently does nothing. List also gives real cell reuse,
        // which matters for the long-list performance question (master PRE-2c).
        // The cost is fighting its chrome, which the row modifiers below do.
        List {
            // Title + search scroll WITH the rows, iOS-style.
            header
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                // The explicit id is load-bearing. `header` is an `AnyView`, so
                // SwiftUI cannot derive stable structural identity for it, and
                // it gets recreated whenever the rows below change — which
                // destroys the search field and takes focus with it. Typing a
                // query, pausing past the debounce, then continuing would drop
                // every keystroke after the pause.
                .id("cometchat.conversations.header")

            ForEach(entries) { entry in
                Group {
                    switch entry {
                    case .gap:
                        GapSeparator()
                    case .conversation(let c):
                        ConversationRowButton {
                            // In selection mode a tap only toggles: Android does not call
                            // `onItemClick` there, and neither does the long press reach
                            // `onItemLongClick` (C:358–368, CLC:103–112; android-bugs C9).
                            // v6 fired both, so an integrator's tap handler pushed a chat
                            // screen while the row was being selected.
                            if selectionMode != .disabled {
                                toggle(c)
                            } else {
                                onItemClick?(c)
                            }
                        } label: {
                            resolvedItemView?(c, selection.contains(c.id)) ?? AnyView(ConversationListItem(
                                conversation: c, style: s.item,
                                isSelected: selection.contains(c.id),
                                hideUserStatus: hideUserStatus, hideGroupType: hideGroupType,
                                hideReceipts: hideReceipts,
                                dateTimeFormatter: rowDateText,
                                selectionMode: selectionMode,
                                leadingView: resolvedLeadingView, titleView: resolvedTitleView,
                                subtitleView: resolvedSubtitleView, trailingView: resolvedTrailingView))
                        }
                        // PLATFORM LIMIT, made explicit rather than faked.
                        //
                        // On iOS the context menu **is** the long-press response,
                        // and `.contextMenu` claims the press outright: neither
                        // `.onLongPressGesture` nor `.simultaneousGesture` beside
                        // it ever fires, on the row or on its content. Firing the
                        // callback from the menu's `ViewBuilder` instead caused an
                        // infinite render loop — the callback mutates state, which
                        // rebuilds the menu, which fires the callback.
                        //
                        // So the two are mutually exclusive: when a menu exists,
                        // long press opens it and `onOptionSelected` is the signal;
                        // with menus disabled, `onItemLongClick` fires. Documented
                        // on the parameter, and recorded as an Android divergence
                        // (Android's long-click and its menu are separable).
                        .modifier(RowLongPress(hasMenu: selectionMode == .disabled && hasMenu(for: c),
                                               onLongClick: {
                                                   guard selectionMode == .disabled else { return }
                                                   onItemLongClick?(c)
                                               },
                                               menu: { AnyView(menu(for: c)) }))
                        // Swipe actions are the iOS answer and v5's shape: Delete, then
                        // Pin or Unpin (plan D7, V5:585–650). Android offers only a popup
                        // menu, so keeping just a menu would have smuggled in a Material
                        // affordance (§5.2b) — the same items appear in both places.
                        //
                        // `allowsFullSwipe: false`, as v5 sets
                        // `performsFirstActionWithFullSwipe = false`: a full swipe used to
                        // delete a conversation outright, with no confirmation anywhere (G5).
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            if isDeleteOptionShown(for: c) {
                                Button(role: .destructive) { pendingDelete = c } label: {
                                    Label(CometChatStrings.delete, systemImage: "trash")
                                }
                            }
                            if isPinOptionShown(for: c) {
                                Button { pin(c) } label: {
                                    Label(c.isPinned ? CometChatStrings.unpinConversation
                                                     : CometChatStrings.pinConversation,
                                          systemImage: c.isPinned ? "pin.slash" : "pin")
                                }
                            }
                        }
                    }
                }
                .listRowInsets(EdgeInsets())
                // We draw our own separator so its inset can follow the avatar.
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .overlay(alignment: .bottom) {
                    // Android insets it 72 dp from the leading edge and never draws one after
                    // the last row (CLC:160–170, `ConversationsAdapter.kt:468`). v6 computed
                    // 16 + 48 + 12 = 76 and drew one under every row (G31).
                    if !isSeparatorHidden, case .conversation = entry, entry.id != entries.last?.id {
                        Rectangle().fill(s.item.separatorColor)
                            .frame(height: s.item.separatorHeight)
                            .padding(.leading, 72)
                    }
                }
                // What the scroll-to-top rule reads (`ConversationsScrollToTop`).
                .onAppear { visibleRows.ids.insert(entry.id) }
                .onDisappear { visibleRows.ids.remove(entry.id) }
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
        // Android labels the list itself with how many conversations it holds and declares
        // `collectionInfo` so a screen reader can announce "row 3 of 12" (CLC:146–152). A
        // SwiftUI `List` already supplies the collection semantics; the label is ours.
        .accessibilityLabel(CometChatStrings.conversationListDescription(
            entries.filter { if case .conversation = $0 { true } else { false } }.count))
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
        .modifier(ConversationsScrollToTop(token: scrollToTopToken, entries: entries,
                                           visible: visibleRows))
        .modifier(ConversationConfirmations(pendingDelete: $pendingDelete, pendingUnpin: $pendingUnpin,
                                            onDelete: onDelete, onUnpin: onUnpin))
    }

    /// Pin outright, or ask first before unpinning.
    func pin(_ c: ChatConversation) {
        if c.isPinned { pendingUnpin = c } else { onPin?(c) }
    }

    /// Whether a context menu would have any content. Drives the long-press
    /// exclusivity above.
    func hasMenu(for c: ChatConversation) -> Bool {
        if let options { return !options(c).isEmpty }
        return !defaultOptions(c).isEmpty || !(addOptions?(c).isEmpty ?? true)
    }

    @ViewBuilder func menu(for c: ChatConversation) -> some View {
        // `options` REPLACES the defaults; `addOptions` APPENDS to them —
        // Android's semantics, kept exactly (master §5.2).
        let items = options?(c) ?? (defaultOptions(c) + (addOptions?(c) ?? []))
        ForEach(items) { o in
            Button(role: o.isDestructive ? .destructive : nil) {
                // Both built-in items route through the same confirmations the swipe actions
                // use, so the menu and the swipe cannot disagree about what is safe.
                switch o.id {
                case Self.deleteOptionID: pendingDelete = c
                case Self.pinOptionID:    pin(c)
                default: break
                }
                onOptionSelected?(c, o)
            } label: {
                if let img = o.systemImage { Label(o.title, systemImage: img) } else { Text(o.title) }
            }
        }
    }

    /// Test seams for the two option lists — `menu(for:)` is a `ViewBuilder`, so what it
    /// *contains* cannot be read back off the view.
    func defaultOptionsForTesting(_ c: ChatConversation) -> [MenuOption] { defaultOptions(c) }
    func menuOptionsForTesting(_ c: ChatConversation) -> [MenuOption] {
        options?(c) ?? (defaultOptions(c) + (addOptions?(c) ?? []))
    }

    static let deleteOptionID = "delete"
    /// One id for pin and unpin, as Android keeps one menu item whose label flips
    /// (CLC:338–343, ids `UIKitConstants.ConversationOption.PIN` / `UNPIN`).
    static let pinOptionID = "pin"

    private func defaultOptions(_ c: ChatConversation) -> [MenuOption] {
        var items: [MenuOption] = []
        if isDeleteOptionShown(for: c) {
            items.append(MenuOption(id: Self.deleteOptionID, title: CometChatStrings.delete,
                                    systemImage: "trash", isDestructive: true))
        }
        if isPinOptionShown(for: c) {
            items.append(MenuOption(id: Self.pinOptionID,
                                    title: c.isPinned ? CometChatStrings.unpinConversation
                                                      : CometChatStrings.pinConversation,
                                    systemImage: c.isPinned ? "pin.slash" : "pin"))
        }
        return items
    }

    /// A toggle changes the set and nothing else. Android's `onSelection` is reserved for the
    /// toolbar's submit (plan D8), so this reports the new set to whoever owns it and stops.
    func toggle(_ c: ChatConversation) {
        onSelectionChange?(SelectionLogic.toggled(selection, id: c.id, mode: selectionMode))
    }

    /// The selection toolbar's submit — Android's `onSelection`, fired once with the whole
    /// set (C:273–283).
    func submitSelection() { onSelection?(selection) }

    /// The toolbar's discard icon: Android clears the selection and leaves selection mode's
    /// own flag alone (C:265–271).
    func discardSelection() { onSelectionChange?([]) }
}


/// A row button that drops search focus before running its action.
///
/// The environment read MUST happen here, not in `CometChatConversations`.
/// The component *creates* the scaffold, so it sits ABOVE the
/// `.environment(\.cometChatDismissSearchFocus)` the scaffold applies —
/// environment flows down, and reading it from the parent silently yields the
/// default no-op. That compiled, reviewed clean, and did nothing; only a device
/// UI test caught it.
private struct ConversationRowButton<Label: View>: View {
    @Environment(\.cometChatDismissSearchFocus) private var dismissSearchFocus

    let action: () -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        Button {
            // Tapping a row is the commonest "elsewhere" tap.
            dismissSearchFocus()
            action()
        } label: {
            label()
        }
        .buttonStyle(.plain)
    }
}


/// Long press is either a context menu or a callback — never both (see the note
/// at the call site).
private struct RowLongPress: ViewModifier {
    let hasMenu: Bool
    let onLongClick: () -> Void
    let menu: () -> AnyView

    func body(content: Content) -> some View {
        if hasMenu {
            content.contextMenu { menu() }
        } else {
            content.simultaneousGesture(
                LongPressGesture(minimumDuration: 0.4).onEnded { _ in onLongClick() })
        }
    }
}

/// The scroll-to-top token, applied the way Android applies it.
///
/// Android's list collects `scrollToTopEvent` and **acts only when the top visible item is
/// within the first three** (`ConversationListContent.kt:133–139`). Without that test the list
/// yanks itself to the top whenever any row anywhere receives a message, which is what v6 did:
/// a reader forty rows down lost their place every time a chat they were not looking at moved
/// (G3). The store's half of the rule is that the token is bumped only for an update it
/// actually applied.
///
/// A `ScrollViewReader`, not `ScrollPosition`: on a `List` the position's `viewID` is never
/// set and `scrollTo(edge:)` does nothing — so the rule always said "near the top" and the list
/// never moved, both unseen until the Storybook test drove a real scroll. Which rows are on
/// screen comes from the rows themselves (`VisibleConversationRows`).
struct ConversationsScrollToTop: ViewModifier {
    let token: Int
    let entries: [ConversationListEntry]
    let visible: VisibleConversationRows

    func body(content: Content) -> some View {
        ScrollViewReader { proxy in
            content.onChange(of: token) { _, _ in
                guard let first = entries.first?.id, isNearTop else { return }
                withAnimation { proxy.scrollTo(first, anchor: .top) }
            }
        }
    }

    /// The rule itself is `ScrollRules.returnsToTop`, shared with the UIKit toolkit so the two
    /// cannot drift apart and testable without a view.
    private var isNearTop: Bool {
        ScrollRules.returnsToTop(topVisibleID: visible.topID(in: entries), entries: entries)
    }
}

/// The rows on screen, as the rows report it. A reference, not `@State` values: a row coming
/// and going on every scroll frame must not re-render the list.
final class VisibleConversationRows {
    var ids: Set<String> = []

    /// The topmost row on screen, in list order; `nil` before any row has appeared.
    func topID(in entries: [ConversationListEntry]) -> String? {
        entries.first { ids.contains($0.id) }?.id
    }
}

/// The delete and unpin confirmations. System alerts, both of them (glass.md CG9, CG10): Apple
/// draws them, and on iOS 26 draws them as glass, so there is nothing here for the Kit to gate.
/// They hang on their own presenter, so their non-destructive buttons are drawn in `textPrimary`
/// and the list keeps the host's tint (`cometChatAlertTint`, ENG-57722).
struct ConversationConfirmations: ViewModifier {
    @Binding var pendingDelete: ChatConversation?
    @Binding var pendingUnpin: ChatConversation?
    let onDelete: ((ChatConversation) -> Void)?
    let onUnpin: ((ChatConversation) -> Void)?

    func body(content: Content) -> some View {
        content.background {
            Color.clear
                // Deleting had no confirmation at all, which is what made the full swipe
                // dangerous (G5). Android confirms with `CometChatDialog` (C:400–420) and so does v5.
                .alert(CometChatStrings.deleteConversationTitle,
                       isPresented: Binding(get: { pendingDelete != nil },
                                            set: { if !$0 { pendingDelete = nil } })) {
                    Button(CometChatStrings.cancel, role: .cancel) { pendingDelete = nil }
                    Button(CometChatStrings.delete, role: .destructive) {
                        if let c = pendingDelete { onDelete?(c) }
                        pendingDelete = nil
                    }
                } message: {
                    Text(CometChatStrings.deleteConversationMessage)
                }
                // Pinning is immediate; **unpinning confirms** — Android's asymmetry, kept
                // (C:424–450, and v5's `PinSaveConfirmation`).
                .alert(CometChatStrings.unpinConversationConfirmTitle,
                       isPresented: Binding(get: { pendingUnpin != nil },
                                            set: { if !$0 { pendingUnpin = nil } })) {
                    Button(CometChatStrings.cancel, role: .cancel) { pendingUnpin = nil }
                    Button(CometChatStrings.unpin) {
                        if let c = pendingUnpin { onUnpin?(c) }
                        pendingUnpin = nil
                    }
                } message: {
                    Text(CometChatStrings.unpinConversationConfirmBody)
                }
                .cometChatAlertTint()
        }
    }
}
