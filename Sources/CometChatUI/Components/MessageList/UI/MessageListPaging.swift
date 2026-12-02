import SwiftUI
import CometChatCore

// `message-list/paging-ui` — plan §4 states 9, 10, 23, 24:
//
// - the older / newer page spinner (the look is v5's `ActivityIndicator`, drawn above the first
//   row for an older page as v5's `showTopSpinner`, below the last row for a newer one);
// - the new-message indicator: shown whenever the list is not at the bottom, with a count of
//   other people's live messages (Compose `CometChatMessageList.kt:1151-1162`, `:1414-1471`,
//   `:2120-2170`); 8 pt from the trailing and bottom edges of the list (v5
//   `CometChatMessageList.swift:791-794`);
// - the auto-scroll when rows arrive (`:1500-1532`) and `scrollToBottomOnNewMessage`;
// - the jump: scroll a message to the top (`:1312-1334`) and highlight it, fading over two
//   seconds (`:1336-1357`) — in v5's colour (`MessageList + GoToMessage.swift:152-158`).
//
// The decisions are pure functions over values, so they are tested without a scroll view; the
// scroll body calls them from its change handlers.

/// Everything the paging UI takes from the list's initialiser.
struct MessageListPaging {
    var hidesIndicator = false
    var indicatorView: ((Int, @escaping () -> Void) -> AnyView)?
    var scrollToBottomOnNewMessage = true
    var unreadCount: Int?
    var scrollToMessageId: MessageID?
    var highlightedMessageId: MessageID?
    var scrollToBottomTrigger = 0
    var onScrollToMessageHandled: ((MessageID) -> Void)?
    var onHighlightFinished: ((MessageID) -> Void)?
    var onLoadLatest: (() -> Void)?
    var onLatestMessageSeen: ((ChatMessage) -> Void)?
    var currentUserID: String?
    /// Every message the list holds, hidden group actions included — what Compose counts
    /// (`messagesFromVm`, `:1427`).
    var allMessages: [ChatMessage] = []
    var seed: MessageListStorySeed?
}

/// Stories only: renders states 23 and 24 from fixtures, with no scrolling and no timer.
package struct MessageListStorySeed: Sendable, Equatable {
    /// Shows the new-message indicator with this count, as if the list were scrolled up.
    package var newMessageCount: Int?
    /// Keeps the highlight at full strength instead of fading it.
    package var holdsHighlight: Bool

    package init(newMessageCount: Int? = nil, holdsHighlight: Bool = false) {
        self.newMessageCount = newMessageCount; self.holdsHighlight = holdsHighlight
    }
}

extension EnvironmentValues {
    @Entry package var cometChatMessageListStorySeed: MessageListStorySeed? = nil
}

/// The paging UI's scroll-driven state. Observable, and read only by the two small views that
/// draw it (the indicator, the highlight), so a scroll that flips "at the bottom" re-renders the
/// indicator, never the list body — per-row state set from scroll callbacks hung iOS 26.5's main
/// thread (`message-list/separators`).
@MainActor @Observable
final class MessageListPagingModel {
    var isAtBottom = true
    var newMessageCount = 0
    var highlightAlpha: Double = 1
    @ObservationIgnored var pendingScrollToBottom = false
}

// MARK: - The rules

/// Compose's `isAtBottom` (`CometChatMessageList.kt:1151-1162`): an empty list is at the bottom;
/// otherwise the last visible item is one of the last two. Items are Compose's: one per message
/// (its separators ride in it) plus the spinner while a page is in flight.
enum MessageListBottom {
    static func isAtBottom(lastVisibleItem: Int?, totalItems: Int) -> Bool {
        guard totalItems > 0 else { return true }
        guard let last = lastVisibleItem else { return false }
        return last >= totalItems - 2
    }

    /// Each row's Compose item: a message's own index, and a separator the index of the message
    /// it sits above (Compose draws both in the message's item, `:1872-1897`).
    static func itemIndexes(_ entries: [MessageListEntry]) -> [String: Int] {
        var result: [String: Int] = [:]
        var pending: [String] = []
        var ordinal = 0
        for entry in entries {
            if entry.message != nil {
                for id in pending { result[id] = ordinal }
                pending.removeAll()
                result[entry.id] = ordinal
                ordinal += 1
            } else {
                pending.append(entry.id)
            }
        }
        for id in pending { result[id] = max(ordinal - 1, 0) }
        return result
    }
}

/// Compose's new-message count (`CometChatMessageList.kt:1414-1471`). It rises only for other
/// people's messages newer than the last one known, arriving while the list is not at the
/// bottom and not as a page landing; it clears whenever the rows change at the bottom, on a tap,
/// and when the unread count reaches zero.
///
/// It is not cleared by scrolling to the bottom by hand: nothing runs until the rows change, so
/// the badge comes back with the old count when the list is scrolled up again (android-bugs.md L86).
struct NewMessageIndicatorCounter: Equatable {
    private(set) var count = 0
    private(set) var lastKnownMessageID: MessageID = 0
    private(set) var wasInProgress = false

    /// Runs Compose's effect for one change of the rows or of the in-flight flag. Returns true
    /// when the list is at the bottom — the caller then reports the newest message as seen.
    @discardableResult
    mutating func update(messages: [ChatMessage], inProgress: Bool, isAtBottom: Bool,
                         currentUserID: String?) -> Bool {
        let currentLast = messages.last?.id ?? 0
        let paginationComplete = wasInProgress && !inProgress
        if currentLast > lastKnownMessageID, lastKnownMessageID > 0, !isAtBottom, !paginationComplete {
            let known = lastKnownMessageID
            count += messages.filter { $0.id > known && $0.sender.id != currentUserID }.count
        }
        if isAtBottom { count = 0 }
        if currentLast > 0 { lastKnownMessageID = currentLast }
        wasInProgress = inProgress
        return isAtBottom
    }

    mutating func reset() { count = 0 }
}

/// Compose's auto-scroll when rows arrive (`CometChatMessageList.kt:1500-1532`), run when the
/// message count grows — an older page included.
enum MessageListAutoScroll {
    /// Whether a growth of the rows is an append at the end: the newest message changed, and the
    /// one that was newest before is still in the list, above it. An older page landing keeps the
    /// newest message, so it is never an append.
    static func isAppend(previousNewestID: String?, newestID: String?, rowIDs: some Sequence<String>) -> Bool {
        guard let previousNewestID, let newestID, newestID != previousNewestID else { return false }
        return rowIDs.contains(previousNewestID)
    }

    /// - The first rows of a list that had none: scroll — there is nothing to keep in view, so the
    ///   newest row shows, as the UIKit toolkit's `afterMessagesUpdate` (`previousCount == 0`) and
    ///   unlike Compose, which leaves an empty list's first rows where the layout puts them (ENG-58004).
    /// - At the bottom before the change: scroll — with `scrollToBottomOnNewMessage`, or without
    ///   it when the last visible item is within five of the end. Being at the bottom already
    ///   means within two, so the flag changes nothing (android-bugs.md L85).
    /// - Otherwise, scroll when the growth is an append and the newest message is the logged-in
    ///   user's: my own message sent while scrolled up. An older page landing above never scrolls,
    ///   whoever sent the newest message — the prepend hold keeps the row being read, as v5 does
    ///   (android-bugs.md L89, reversed 2026-11-25).
    static func shouldScrollToBottom(previousCount: Int, newCount: Int, wasAtBottom: Bool,
                                     scrollToBottomOnNewMessage: Bool, lastVisibleItem: Int,
                                     newestIsOwn: Bool, isAppend: Bool) -> Bool {
        guard newCount > previousCount else { return false }
        if previousCount == 0 { return true }
        if wasAtBottom {
            return scrollToBottomOnNewMessage || (previousCount - 1) - lastVisibleItem < 5
        }
        return isAppend && newestIsOwn
    }
}

/// What `messageCountChanged` compares: the message rows' count and the newest message row's id.
struct MessageListGrowth: Equatable {
    var count: Int
    var newestID: String?
}

/// The jump's highlight (`CometChatMessageList.kt:1336-1357`): full strength, held 100 ms, then
/// linear to nothing over two seconds.
enum MessageListHighlight {
    static let hold: Duration = .milliseconds(100)
    static let fade: Double = 2
}

// MARK: - The indicator

/// The default new-message indicator — v5's `CometChatNewMessageIndicator` look over Compose's
/// `DefaultNewMessageIndicator` behaviour (`MessageListHelpers.kt:360-408`): the count above the
/// arrow only when there is one; the whole thing a button.
struct NewMessageIndicator: View {
    let count: Int
    let style: ResolvedNewMessageIndicatorStyle
    let onClick: () -> Void
    /// Glass on the glass path: the indicator is chrome and follows the container (plan D7), as
    /// the separators do.
    var material = false

    /// v5's stack: 4 between badge and arrow, at least 40 × 40; the badge at least 32 × 32
    /// (`CometChatNewMessageIndicator.swift:125-137`).
    enum Metrics {
        static let spacing: CGFloat = 4
        static let minSide: CGFloat = 40
        static let badgeMinSide: CGFloat = 32
    }

    var body: some View {
        let shape = style.cornerRadius.map { AnyShape(RoundedRectangle(cornerRadius: $0)) } ?? AnyShape(Capsule())
        Button(action: onClick) {
            VStack(spacing: Metrics.spacing) {
                if count > 0 {
                    Text(verbatim: CometChatStrings.newMessageIndicatorBadge(count: count))
                        .font(style.badgeFont)
                        .foregroundStyle(style.badgeTextColor)
                        .lineLimit(1)
                        .fixedSize()
                        .frame(minWidth: Metrics.badgeMinSide, minHeight: Metrics.badgeMinSide)
                        .background(style.badgeBackgroundColor, in: Capsule())
                }
                Image(systemName: "chevron.down")
                    .resizable()
                    .scaledToFit()
                    .frame(width: style.iconSize, height: style.iconSize)
                    .foregroundStyle(style.iconTint)
            }
            .padding(style.padding)
            .frame(minWidth: Metrics.minSide, minHeight: Metrics.minSide)
            .background { surface(shape) }
            .clipShape(shape)
            .shadow(radius: style.elevation)
            // The whole box takes the tap, corners included — v5's view is a `UIStackView`,
            // which clipping does not shrink for touches.
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(CometChatStrings.newMessageIndicatorAccessibilityLabel(count: count))
        .accessibilityIdentifier("cometchat.messageList.newMessageIndicator")
    }

    /// Glass where `GlassRendering` says so; otherwise v5's filled, stroked box.
    @ViewBuilder private func surface(_ shape: AnyShape) -> some View {
        if material, #available(iOS 26.0, *) {
            shape.fill(.clear).glassEffect(.regular.interactive(), in: shape)
        } else {
            shape.fill(style.backgroundColor)
                .overlay { shape.stroke(style.strokeColor, lineWidth: style.strokeWidth) }
        }
    }
}

// MARK: - The scroll body's paging behaviour

extension MessageListScrollBody {

    /// 8 from the list's trailing and bottom edges — the list's, not the container's, so it
    /// clears the footer slot (v5 `CometChatMessageList.swift:791-794`; Compose `:2124-2128`).
    var newMessageIndicatorOverlay: some View {
        NewMessageIndicatorOverlay(model: pagingModel, paging: paging, style: style.newMessageIndicator,
                                   material: style.chromeBackgroundIsMaterial, onTap: tapIndicator)
    }

    /// Compose's tap (`:2129-2146`): the count clears; with newer messages still unfetched the
    /// connected list reloads the newest page and the list scrolls down once it lands, otherwise
    /// it scrolls to the newest row.
    func tapIndicator() {
        tracker.counter.reset()
        pagingModel.newMessageCount = 0
        if hasNewer, let onLoadLatest = paging.onLoadLatest {
            pagingModel.pendingScrollToBottom = true
            onLoadLatest()
        } else {
            scrollToBottom()
        }
    }

    /// Instant, as Compose's `scrollToItem(lastIndex, Int.MAX_VALUE)`: the newest row's bottom at
    /// the list's bottom. By the row's id, not `scrollTo(edge:)` (spike-report.md) — while there is
    /// something to scroll.
    ///
    /// Rows that fit the viewport are scrolled to the content's bottom edge instead, naming no row
    /// (ENG-58004). On iOS 27 a position that names a row with a bottom anchor, in a list shorter
    /// than its viewport, is resolved again on every later layout — and without the padding that
    /// bottom-anchors such a list: the rows dropped by their own empty space, behind the composer
    /// and the keyboard. A sent message taking its server id is one such layout, and so is anything
    /// else that lays the screen out afterwards. The edge is exact here, every row being built, and a
    /// position on it has no row to lose.
    func scrollToBottom() {
        guard let last = entries.last else { return }
        tracker.hold = nil
        if tracker.rowsFit {
            scroller.scrollToBottomEdge()
        } else {
            scroller.scrollTo(id: last.id, anchor: .bottom)
        }
    }

    /// The row highlighted by a jump draws v5's overlay over its whole width.
    @ViewBuilder func highlightOverlay(_ entry: MessageListEntry) -> some View {
        if let id = paging.highlightedMessageId, entry.message?.id == id {
            MessageHighlightOverlay(model: pagingModel, color: style.highlightColor)
        }
    }

    // MARK: Change handlers

    func pagingAppeared() {
        tracker.itemIndexes = MessageListBottom.itemIndexes(entries)
        tracker.messageCount = messageCount
        updateCounter()
        scrollToRequestedMessage()
    }

    func entriesChanged() {
        tracker.itemIndexes = MessageListBottom.itemIndexes(entries)
        tracker.messageCount = messageCount
        scrollToRequestedMessage()
        if pagingModel.pendingScrollToBottom, !entries.isEmpty {
            pagingModel.pendingScrollToBottom = false
            scrollToBottom()
        }
    }

    var messageCount: Int { entries.reduce(0) { $0 + ($1.message == nil ? 0 : 1) } }

    /// The low-threshold visibility report: any sliver of a row counts, as Compose's
    /// `visibleItemsInfo`.
    func bottomVisibilityChanged(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        let last = ids.compactMap { tracker.itemIndexes[$0] }.max()
        tracker.lastVisibleItem = last
        let total = tracker.messageCount + (paginating != nil ? 1 : 0)
        let atBottom = MessageListBottom.isAtBottom(lastVisibleItem: last, totalItems: total)
        if atBottom != pagingModel.isAtBottom { pagingModel.isAtBottom = atBottom }
    }

    /// Compose's `LaunchedEffect(messagesFromVm, isInProgress)` (`:1427-1464`).
    func updateCounter() {
        let atBottom = tracker.counter.update(messages: paging.allMessages, inProgress: paginating != nil,
                                              isAtBottom: pagingModel.isAtBottom, currentUserID: paging.currentUserID)
        if atBottom, let newest = paging.allMessages.last { paging.onLatestMessageSeen?(newest) }
        if pagingModel.newMessageCount != tracker.counter.count { pagingModel.newMessageCount = tracker.counter.count }
    }

    /// `LaunchedEffect(unreadCount)` (`:1468-1472`): the conversation was marked read.
    func unreadCountChanged(_ count: Int?) {
        guard count == 0 else { return }
        tracker.counter.reset()
        if pagingModel.newMessageCount != 0 { pagingModel.newMessageCount = 0 }
    }

    /// The message rows' count and the newest message row, observed as one value so a count change
    /// also says which row was newest before it.
    var messageGrowth: MessageListGrowth {
        MessageListGrowth(count: messageCount, newestID: entries.last(where: { $0.message != nil })?.id)
    }

    /// `LaunchedEffect(messages.size)` (`:1500-1532`). An older page landing is not an append, so it
    /// never scrolls here when scrolled up: the prepend hold the same change set places the reader.
    func messageCountChanged(from old: MessageListGrowth, to new: MessageListGrowth) {
        guard new.count != old.count else { return }
        let newest = entries.last(where: { $0.message != nil })?.message
        let own = paging.currentUserID != nil && newest?.sender.id == paging.currentUserID
        let append = MessageListAutoScroll.isAppend(previousNewestID: old.newestID, newestID: new.newestID,
                                                    rowIDs: entries.lazy.map(\.id))
        guard MessageListAutoScroll.shouldScrollToBottom(
            previousCount: old.count, newCount: new.count, wasAtBottom: pagingModel.isAtBottom,
            scrollToBottomOnNewMessage: paging.scrollToBottomOnNewMessage,
            lastVisibleItem: tracker.lastVisibleItem ?? 0, newestIsOwn: own, isAppend: append),
            // A list asked to open at a message opens there, not on the newest of its first rows.
            old.count > 0 || paging.scrollToMessageId == nil else { return }
        Task { @MainActor in scrollToBottom() }
    }

    /// Compose's scroll-to-message (`:1312-1334`): once the row is present, its item goes to the
    /// top — the item carries the row's separators, so they show above it.
    func scrollToRequestedMessage() {
        guard let id = paging.scrollToMessageId else { tracker.handledScrollID = nil; return }
        guard tracker.handledScrollID != id,
              var target = entries.firstIndex(where: { $0.message?.id == id }) else { return }
        while target > 0, entries[target - 1].message == nil { target -= 1 }
        tracker.handledScrollID = id
        tracker.hold = nil
        releaseBottomPin()
        scroller.scrollTo(id: entries[target].id, anchor: .top)
        paging.onScrollToMessageHandled?(id)
    }

    /// Full strength at once, then Compose's fade; a story seed holds it.
    func runHighlight() async {
        guard let id = paging.highlightedMessageId else { return }
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) { pagingModel.highlightAlpha = 1 }
        guard paging.seed?.holdsHighlight != true else { return }
        try? await Task.sleep(for: MessageListHighlight.hold)
        guard !Task.isCancelled else { return }
        withAnimation(.linear(duration: MessageListHighlight.fade)) { pagingModel.highlightAlpha = 0 }
        try? await Task.sleep(for: .seconds(MessageListHighlight.fade))
        guard !Task.isCancelled else { return }
        paging.onHighlightFinished?(id)
    }
}

/// Draws the indicator from the observable model; the only view that re-renders when the list
/// reaches or leaves the bottom, or the count changes. It shows whenever the list is not at the
/// bottom, whatever the count (Compose `:2120-2123`); a story seed shows it without scrolling.
struct NewMessageIndicatorOverlay: View {
    let model: MessageListPagingModel
    let paging: MessageListPaging
    let style: ResolvedNewMessageIndicatorStyle
    let material: Bool
    let onTap: () -> Void

    var body: some View {
        if !paging.hidesIndicator, paging.seed?.newMessageCount != nil || !model.isAtBottom {
            let count = paging.seed?.newMessageCount ?? model.newMessageCount
            Group {
                if let custom = paging.indicatorView {
                    custom(count, onTap)
                } else {
                    NewMessageIndicator(count: count, style: style, onClick: onTap, material: material)
                }
            }
            .padding(.trailing, 8)
            .padding(.bottom, 8)
        }
    }
}

/// The jumped-to row's overlay — v5's `primary` at 25 % over the whole row, at the model's
/// strength (`MessageList + GoToMessage.swift:145-173`).
struct MessageHighlightOverlay: View {
    let model: MessageListPagingModel
    let color: Color

    var body: some View {
        Rectangle()
            .fill(color)
            .opacity(model.highlightAlpha)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
