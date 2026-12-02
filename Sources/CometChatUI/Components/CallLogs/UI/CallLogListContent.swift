import SwiftUI
import CometChatCore

// The scrollable list body: rows, taps, the long press, swipe actions, the context menu,
// the load-more sentinel and the paging footer.

extension CometChatCallLogs {
    /// v5's list-base paging spinner: its `ActivityIndicator`, the v4 palette's `accent600`
    /// (`ActivityIndicator.swift:27-31`, V5 ListBase:210-211) — the message list's same token.
    static func pagingSpinnerTint(_ scheme: ColorScheme) -> Color {
        CometChatColorScheme.color(CometChatPalette.color(.messageListSpinner, scheme == .dark ? .dark : .light))
    }

    @ViewBuilder
    func list(_ header: AnyView, _ logs: [ChatCallLog], showLoadMore: Bool, paginating: Bool,
              _ s: ResolvedCallLogsStyle, dateText: @escaping (ChatCallLog) -> String) -> some View {
        // `List`, not ScrollView + LazyVStack: `.swipeActions` is a List-only modifier, and
        // List gives real cell reuse.
        List {
            header
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .id("cometchat.callLogs.header")

            ForEach(logs) { log in
                let options = menuOptions(for: log)
                row(log, dateText: dateText(log), s)
                    // The long press is the callback or the menu, never both: `.contextMenu`
                    // claims the press outright (traps.md).
                    .modifier(CallLogRowLongPress(
                        behaviour: longPress(for: log),
                        onLongClick: {
                            longPressGate.longPressed(log.id)
                            onItemLongClick?(log)
                        },
                        options: options,
                        onOptionSelected: { onOptionSelected?(log, $0) }))
                    // The same options as trailing swipe actions — the Groups shape (CA54). Not
                    // attached to a row with none: an empty set of swipe actions leaves the list
                    // tracking a swipe that reveals nothing, and the app busy for minutes.
                    .modifier(CallLogRowSwipe(options: options, onOptionSelected: { onOptionSelected?(log, $0) }))
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .overlay(alignment: .bottom) {
                        // Drawn by the Kit so it can be hidden by default (CA52) and never
                        // follows the last row.
                        if !isSeparatorHidden, log.id != logs.last?.id {
                            Rectangle().fill(s.item.separatorColor).frame(height: s.item.separatorHeight)
                        }
                    }
            }

            if paginating {
                // v5's 44-pt footer spinner while the next page loads (CA22).
                ProgressView().tint(Self.pagingSpinnerTint(colorScheme))
                    .frame(maxWidth: .infinity).frame(height: Self.footerHeight)
                    .listRowInsets(EdgeInsets()).listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .accessibilityLabel(CometChatStrings.a11yLoadingCallLogs)   // not "…conversations"
                    .accessibilityIdentifier(CallLogsAccessibilityID.pagingFooter)
            } else if showLoadMore {
                // The Groups sentinel: one point tall, it asks for the next page when the list
                // scrolls it into view (CA53).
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

    /// The paging footer's height — v5's (V5CL:239-248).
    static var footerHeight: CGFloat { 44 }

    @ViewBuilder
    func row(_ log: ChatCallLog, dateText: String, _ s: ResolvedCallLogsStyle) -> some View {
        if let custom = resolvedListItemView {
            // A whole-row replacement is the row's control: a tap on it is a tap on the row.
            Button { tap(log) } label: { custom(log).contentShape(.rect) }
                .buttonStyle(.plain)
        } else {
            CallLogListItem(
                log: log, dateText: dateText, style: s.item,
                showsCallButton: showsCallButton(for: log),
                leadingView: resolvedLeadingView, titleView: resolvedTitleView,
                subtitleView: resolvedSubtitleView, trailingView: resolvedTrailingView,
                icons: resolvedIcons,
                onItemClick: { tap($0) },
                onCallIconClick: { callBack($0) })
        }
    }

    /// A tap on a row: `onItemClick`, with no default — navigation is the host's. Not the tap
    /// that lifting the finger off a long press delivers: the long click consumed that press, as
    /// Android's does.
    func tap(_ log: ChatCallLog) {
        guard !longPressGate.consumesTap(on: log.id) else { return }
        onItemClick?(log)
    }

    /// A tap on the call-back button: `onCallIconClick` when set. Otherwise the pure list
    /// places no call, and the connected list's `defaultCallBack` rings a 1:1 log (plan D6) —
    /// never a group log, whose button only `onCallIconClick` shows (D13).
    func callBack(_ log: ChatCallLog) {
        if let onCallIconClick {
            onCallIconClick(log)
        } else if !log.isGroupCall {
            defaultCallBack?(log)
        }
    }

    /// Plan D13: hidden for a group log unless `onCallIconClick` is set.
    func showsCallButton(for log: ChatCallLog) -> Bool {
        CallLogListItem.showsCallButton(for: log, hasHandler: onCallIconClick != nil)
    }

    /// What a long press on the row does: the handler when one is set — it replaces the
    /// menu — otherwise the options when there are any.
    func longPress(for log: ChatCallLog) -> CallLogLongPress {
        if onItemLongClick != nil { return .callback }
        return menuOptions(for: log).isEmpty ? .nothing : .menu
    }

    /// `options` replaces the row's options; `addOptions` adds to the default, which is empty —
    /// so `options` wins when both are set, as the call log's Kotlin does (K:352-358; CA54). The
    /// Groups rulings (GR15) show both; android-bugs records the difference.
    func menuOptions(for log: ChatCallLog) -> [MenuOption] {
        options?(log) ?? addOptions?(log) ?? []
    }
}

/// What a long press on a call log row does.
enum CallLogLongPress: Equatable { case callback, menu, nothing }

/// Swallows the tap a long press's release delivers. The row's `Button` and the long-click
/// gesture share the touch (`simultaneousGesture`, so a plain tap still reaches the button), and
/// lifting the finger after a long press would click the row too — `longClick | click`, where
/// Android's long click consumes the press. The next tap on the same row, soon after, is that
/// release; any tap clears the mark, so a stale one can swallow at most one tap.
@MainActor
final class CallLogLongPressGate {
    /// How long a long press waits for its release's tap.
    static let window: TimeInterval = 10
    private var pressed: (id: String, at: Date)?

    func longPressed(_ id: String, now: Date = Date()) { pressed = (id, now) }

    /// `true` when this tap is the release of a long press on the same row: swallow it.
    func consumesTap(on id: String, now: Date = Date()) -> Bool {
        defer { pressed = nil }
        guard let pressed, pressed.id == id else { return false }
        return now.timeIntervalSince(pressed.at) < Self.window
    }
}

/// With a long-click handler the long press calls it; without one it opens the options, when
/// there are any. `.contextMenu` claims the press outright, so the two cannot share it.
private struct CallLogRowLongPress: ViewModifier {
    let behaviour: CallLogLongPress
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

/// The row's options as trailing swipe actions, when it has any.
private struct CallLogRowSwipe: ViewModifier {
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
