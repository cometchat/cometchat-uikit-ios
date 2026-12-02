import SwiftUI
import CometChatCore

// The scroll body (plan D1, revised by `message-list/spike` — spike-report.md):
//
// - `ScrollView` + `LazyVStack`, bottom-anchored by the framework at first paint.
// - Flat rows: every message and separator is a direct child of `.scrollTargetLayout()`,
//   because `scrollPosition` tracks only direct targets.
// - The sticky date is an overlay showing the day of the topmost visible row, by Compose's rule
//   (`MessageListStickyDate.swift`).
// - An older page is held explicitly: SwiftUI keeps the tracked row on screen, then the row's
//   geometry callback moves it back to the viewport y it had.
// - Pagination is Core's `PaginationRule`, fed the visible row indexes after Compose's 100 ms
//   debounce.

extension CometChatMessageList {

    func list(_ entries: [MessageListEntry], hasOlder: Bool, hasNewer: Bool,
              paginating: PaginationDirection?, _ s: ResolvedMessageListStyle) -> some View {
        let rows = relabeled(entries)
        let visible = visibleEntries(rows)
        // State 27: batch runs, from the rows on screen (Core, bubbles.md §5).
        let batches = MessageListEntries.batchPositions(visible, enableMultipleAttachments: enableMultipleAttachments)
        return MessageListScrollBody(
            entries: visible,
            hasOlder: hasOlder, hasNewer: hasNewer, paginating: paginating,
            olderSuppressed: olderPaginationSuppressed,
            showStickyDate: !isStickyDateHidden,
            style: s,
            row: { entry, maxWidth in
                AnyView(rowView(entry, maxWidth: maxWidth, s, batch: batches[entry.id] ?? .none))
            },
            onLoadMore: onLoadMore,
            allEntries: rows,
            stickyLabels: separatorLabels,
            paging: paging(entries),
            topPanel: summaryPanel,
            bottomPanel: smartRepliesPanel,
            // The row an open menu follows measures again when the list scrolls under it (ENG-57991).
            onScroll: { menuSource.refresh() })
    }

    /// The list's own date labels, when it was given a `dateFormat` or a `dateTimeFormatter`:
    /// Compose resolves separator text at render from the list's parameters (ML `:1881-1888`,
    /// `:2032-2038`). Otherwise the entries' labels — the builder's — stand.
    var separatorLabels: DateSeparatorLabels? {
        guard dateFormat != nil || dateTimeFormatter != nil else { return nil }
        return DateSeparatorLabels(dateTimeFormatter: dateTimeFormatter, dateFormat: dateFormat)
    }

    /// `entries` with their date labels resolved through ``separatorLabels``, when there are any.
    func relabeled(_ entries: [MessageListEntry]) -> [MessageListEntry] {
        guard let labels = separatorLabels else { return entries }
        return MessageListEntries.relabel(entries, labels: labels, calendar: .current)
    }

    /// Entries after the visibility flags: date separators, the unread separator and group
    /// actions can each be hidden. `hideGroupActionMessages` drops every `action`-category row
    /// and never a call row — Compose's `MessageListItem.kt:239-242`, the Kotlin adapter's
    /// `MessageAdapter.kt:647-649`.
    func visibleEntries(_ entries: [MessageListEntry]) -> [MessageListEntry] {
        entries.filter { entry in
            switch entry {
            case .dateSeparator: !isDateSeparatorHidden
            case .unreadSeparator: !isUnreadSeparatorHidden
            case .message(let m): !(areGroupActionsHidden && m.kind.category == MessageKind.groupAction.category)
            }
        }
    }

    @ViewBuilder
    func rowView(_ entry: MessageListEntry, maxWidth: CGFloat, _ s: ResolvedMessageListStyle,
                 batch: MessageBatchPosition = .none) -> some View {
        switch entry {
        case .dateSeparator(let d):
            DateSeparatorView(label: d.label, style: s.dateSeparator,
                              accessibilityText: CometChatStrings.dateSeparatorAccessibilityLabel(d.label),
                              material: s.chromeBackgroundIsMaterial)
                .accessibilityIdentifier("cometchat.messageList.dateSeparator")
        case .unreadSeparator:
            // Compose: the integrator's view as it is, else the default (ML `:1894-1898`).
            if let custom = resolvedNewMessagesSeparatorView { custom() }
            else {
                UnreadSeparatorView(style: s.unreadSeparator)
                    .accessibilityIdentifier("cometchat.messageList.newMessagesSeparator")
            }
        case .message(let m):
            let alignment = rowAlignment(m)
            let map = factoryMap
            // The long press and swipe to reply (`MessageRowGestures.swift`, `CometChatMessageList+Menu.swift`).
            MessageRowInteractions(
                onLongPress: hasLongPress(m) ? { anchor in openMenu(for: m, anchor: anchor) } : nil,
                swipeEnabled: canSwipeToReply(m),
                onSwipeToReply: { onSwipeToReply?(m) }
            ) { longPress in
            MessageRow(message: m, alignment: alignment, factory: map.factory(for: m),
                       style: s, slots: rowSlots,
                       // Android's `shouldShowAvatar`: incoming, in a group or an agent chat (state 38).
                       showAvatar: AgentChatChrome.showsAvatar(alignment: alignment, hideAvatar: isAvatarHidden,
                                                               isGroupConversation: isGroupConversation,
                                                               isAgentChat: isAgentChat),
                       // Compose names any sender but an outgoing one in a group — a centred row
                       // shows it only with an integrator's factory (L15).
                       showSenderName: alignment != .outgoing && isGroupConversation,
                       maxBubbleWidth: maxWidth, timeText: timeText(for:),
                       timeStampAlignment: timeStampAlignment, social: rowSocial,
                       customFactory: map.isCustom(m), batch: batch, hideModerationView: hideModerationView,
                       longPress: longPress)
            }
                .accessibilityElement(children: .combine)
                // Compose gives every row's node a description of its own, "<Incoming|Outgoing|System>
                // message from <name>" (`MessageListItem.kt:271-278`, `:351`). `.combine` already reads
                // the bubble's own text into the row's label, which says more, so the description is the
                // fallback for the one row that combines to nothing: the AI streaming placeholder, whose
                // bubble is a container (`cometchat.message.ai`, `children: .contain`) — states 35–37
                // were an element with an identifier and no label at all (appearance spec §6.3).
                .modifier(MessageRowFallbackLabel(
                    label: m.assistant?.stream != nil
                        ? CometChatStrings.messageRowAccessibilityLabel(alignment: alignment,
                                                                       sender: m.sender.name)
                        : nil))
                .accessibilityIdentifier("cometchat.message.\(m.id != 0 ? String(m.id) : (m.muid ?? ""))")
                // Who "self" is for the text bubble's mentions (bubbles.md §4.1).
                .environment(\.cometChatLoggedInUserID, currentUserID)
                // Which layout the media bubbles draw (B3) — Compose's `LocalEnableMultipleAttachments`.
                .environment(\.cometChatEnableMultipleAttachments, enableMultipleAttachments)
                // `onMessageClick` on the whole row (`MessageListItem.kt:343-346`).
                .modifier(MessageClickModifier(action: onMessageClick.map { tap in { tap(m) } }))
                // The row the open menu redraws is not drawn twice.
                .modifier(MenuSourceHidden(source: menuSource, rowID: entry.id))
        }
    }
}

/// A scroll request for ``MessageListScrollPositionHost``: the list writes it, only the host reads it.
@MainActor @Observable
final class MessageListScroller {
    enum Target: Equatable {
        case id(String, UnitPoint)
        case y(CGFloat)
        /// The bottom of the content, naming no row.
        case bottomEdge
    }

    struct Request: Equatable {
        let target: Target
        let sequence: Int
    }

    private(set) var request: Request?
    @ObservationIgnored private var sequence = 0

    func scrollTo(id: String, anchor: UnitPoint) { post(.id(id, anchor)) }
    func scrollTo(y: CGFloat) { post(.y(y)) }
    func scrollToBottomEdge() { post(.bottomEdge) }

    private func post(_ target: Target) {
        sequence += 1
        request = Request(target: target, sequence: sequence)
    }
}

/// Owns the scroll view's `ScrollPosition`, so the frame-by-frame writes SwiftUI makes to it
/// re-run only this modifier, never the rows.
struct MessageListScrollPositionHost: ViewModifier {
    let scroller: MessageListScroller
    @State private var position: ScrollPosition
    /// The list was built asked to scroll to a row: its position starts there and has no default anchor.
    @State private var opensAtTarget: Bool

    /// `initialTargetID`: the row the list is already asked to scroll to when it is built (a chat opened at
    /// its first unread message). The position starts on it, so the first frame shows it. Without that
    /// the scroll view showed the bottom (the default anchor), built the newest rows, and only then
    /// jumped to the target, the lazy stack re-estimating its height and moving the offset back and
    /// forth for a few frames (ENG-41365). A default anchor at the bottom would still win on iOS 18 and
    /// show the newest rows first, so a list that opens at a target has none, for as long as it lives: the
    /// bottom pin and the new-message scroll are the list's own (`MessageListBottomPin`, `messageCountChanged`).
    init(scroller: MessageListScroller, initialTargetID: String? = nil) {
        self.scroller = scroller
        _position = State(initialValue: initialTargetID.map { ScrollPosition(id: $0, anchor: .top) }
                          ?? ScrollPosition(idType: String.self))
        _opensAtTarget = State(initialValue: initialTargetID != nil)
    }

    func body(content: Content) -> some View {
        content
            .defaultScrollAnchor(opensAtTarget ? nil : .bottom)
            .scrollPosition($position, anchor: .top)
            .onChange(of: scroller.request) { _, request in
                switch request?.target {
                case .id(let id, let anchor): position.scrollTo(id: id, anchor: anchor)
                case .y(let y): position.scrollTo(y: y)
                case .bottomEdge: position.scrollTo(edge: .bottom)
                case nil: break
                }
            }
    }
}

/// The list's scroll edge effect, SOFT at both ends on iOS 26: the rows fade behind the header
/// and the composer that float over them. Left to the system, a list under bars a screen hosts as
/// safe area gets the hard style, a flat band with a hard top edge above the composer
/// (ENG-57718). A screen extends the effect under its bars by hosting them with `safeAreaBar`.
/// The UIKit toolkit sets the table's `topEdgeEffect` / `bottomEdgeEffect` the same way.
struct MessageListSoftScrollEdges: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.scrollEdgeEffectStyle(.soft, for: [.top, .bottom])
        } else {
            content
        }
    }
}

/// Row frames in the scroll view's visible space, kept outside SwiftUI state so recording them
/// never re-renders the list. Only built rows report, so it stays small.
@MainActor
final class MessageListScrollTracker {
    var frames: [String: CGRect] = [:]
    var visible: [String] = []
    var offset: CGFloat = 0
    var viewport: CGFloat = 0
    /// After a prepend: the row to hold and the viewport y its top must return to.
    var hold: (id: String, target: CGFloat, tries: Int)?
    /// The first row before the last update — a change means an older page landed.
    var firstID: String?
    var debounce: Task<Void, Never>?
    // Paging UI (MessageListPaging.swift)
    var counter = NewMessageIndicatorCounter()
    var itemIndexes: [String: Int] = [:]
    var messageCount = 0
    var lastVisibleItem: Int?
    var handledScrollID: MessageID?
    /// Built rows' frames in the content (`MessageListScrollBody.content`), for the sticky date's
    /// top row. A row's content frame moves only when the layout does, so a scroll never leaves
    /// one stale — iOS 18 stops reporting screen-space frames before the list settles, and its
    /// visibility callback then names the row below the one on screen.
    var contentFrames: [String: CGRect] = [:]
    /// The top of what a reader sees, in content coordinates: the offset plus the top inset —
    /// the bar the rows scroll under. (A short list's inset also carries the padding that
    /// bottom-anchors it, but a short list is not scrollable and shows no sticky date.)
    var visibleTop: CGFloat = 0
    /// The reader is scrolling the list, or it is still moving from a scroll — a reader the list must not move.
    var isUserScrolling = false
    /// Whether the newest row rests at the bottom, through a composer or keyboard change.
    var bottomPin = MessageListBottomPin()
    /// The re-pin waiting for the change to settle.
    var repin: Task<Void, Never>?
    /// The rows fit what a reader sees, at the last geometry report (`MessageListBottomEdge.rowsFit`).
    /// A list with no report yet has no row.
    var rowsFit = true
}

/// What bounds a reader's view of the rows from below: the visible height and the bottom inset —
/// the composer's height and the keyboard's, which reach the list as safe area. With how far the
/// newest row's bottom sits below that edge, and how tall the rows are.
struct MessageListBottomEdge: Equatable {
    var viewport: CGFloat
    var insetBottom: CGFloat
    var distance: CGFloat
    /// The rows' height: a row growing in place — an image replacing its placeholder, a reaction
    /// chip under the bubble — or a row arriving changes it.
    var contentHeight: CGFloat

    /// From the scroll geometry. `containerSize` leaves out the insets, so what a reader sees ends
    /// at the offset plus the top inset plus the container's height.
    init(_ g: ScrollGeometry) {
        viewport = g.containerSize.height
        insetBottom = g.contentInsets.bottom
        distance = g.contentSize.height - (g.contentOffset.y + g.contentInsets.top + g.containerSize.height)
        contentHeight = g.contentSize.height
    }

    init(viewport: CGFloat, insetBottom: CGFloat, distance: CGFloat, contentHeight: CGFloat = 0) {
        self.viewport = viewport; self.insetBottom = insetBottom; self.distance = distance
        self.contentHeight = contentHeight
    }

    /// The viewport or the bottom inset moved — not just the offset or the content.
    func viewportDiffers(from other: Self) -> Bool {
        abs(viewport - other.viewport) > 0.5 || abs(insetBottom - other.insetBottom) > 0.5
    }

    /// The rows grew or shrank.
    func contentDiffers(from other: Self) -> Bool {
        abs(contentHeight - other.contentHeight) > 0.5
    }

    /// The rows are no taller than what a reader sees: nothing can scroll.
    var rowsFit: Bool { contentHeight <= viewport + 0.5 }
}

/// QA bug bash 1, bug 7: the composer grew (a reply preview, its toolbar) or the keyboard came up,
/// and a list that was resting at the bottom must stay there — the scroll position holds its top row
/// (`anchor: .top`, for the prepend hold), so nothing else would.
///
/// Such a change is a **transition**, not one report: the container shrinks, then the inset grows,
/// a frame or several apart (every frame of the keyboard's animation), and while it lasts the lazy
/// stack re-estimates its content and the offset jumps with it. Scrolling in the middle of that
/// landed on a transient layout and left the sticky date naming a row from it. So whether the list
/// is pinned is measured only outside a transition, a viewport change while pinned opens one, and
/// the re-pin runs once when it has gone quiet (``settled()``). A reader dragging is never moved and
/// ends any transition.
///
/// ENG-40643, ENG-40649: the rows growing under a pinned reader keep it pinned too. The newest row
/// grows in place — an image replacing its grey placeholder, a reaction chip laid out under the
/// bubble — and, held by its top row, the list left the growth below the composer. Measured, that
/// read as "scrolled up", so the keyboard coming up next (the composer refocuses after a send) left
/// the new message behind it. v5's inverted table kept the bottom still for free. A content change
/// while pinned is a transition of its own: the list re-pins at once and again when it goes quiet,
/// and the offset the lazy stack re-anchors in between is not measured as the reader leaving (on
/// device it moved 18 pt the frame after a reaction chip landed). During a viewport transition it
/// only restarts the wait. Where the list moves the reader on purpose (a jump, an older page held
/// in place) it ``release()``s the pin, and measuring resumes from where that lands.
///
/// ENG-58004: the newest row changing its id keeps a pinned reader pinned as well. A sent message is
/// the row `u<muid>` until the server answers and `m<id>` after, so a scroll position that names the
/// newest row names one that leaves the list. ``newestRowChanged()`` is that change: the list scrolls
/// to the bottom again at once and again when it goes quiet, and whatever offset the scroll view
/// reports in between is not measured as the reader leaving. (Where the rows fit the viewport the
/// scroll names no row at all — `MessageListScrollBody.scrollToBottom`.)
struct MessageListBottomPin: Equatable {
    private(set) var isPinned = true
    private(set) var isInTransition = false
    /// The running transition is the viewport's (the composer, the keyboard), not the rows'.
    private(set) var isViewportTransition = false
    /// Released by the list and not measured since: the rows the jump or page brings arrive before
    /// the offset moves to them, so only a report that moves the offset alone measures again.
    private(set) var isReleased = false

    /// What one report asks of the list.
    enum Repin: Equatable {
        /// Nothing to do.
        case notDue
        /// Put the newest row back at the bottom now, and again once the change goes quiet: the rows
        /// changed under a reader at rest.
        case now
        /// Put it back once the change goes quiet (restart the wait): the viewport is changing.
        case whenSettled
    }

    /// One geometry report.
    mutating func report(from old: MessageListBottomEdge, to new: MessageListBottomEdge,
                         isUserScrolling: Bool) -> Repin {
        if isUserScrolling {
            isInTransition = false
            isViewportTransition = false
            isReleased = false
            isPinned = new.distance <= 2
            return .notDue
        }
        if new.viewportDiffers(from: old) {
            guard isPinned else { return .notDue }
            isInTransition = true
            isViewportTransition = true
            return .whenSettled
        }
        if new.contentDiffers(from: old) {
            if isPinned {
                // Mid keyboard animation, a scroll would land on the lazy stack's transient layout.
                if isViewportTransition { return .whenSettled }
                // The rows' own transition: the offset the stack re-anchors before the re-pin lands
                // is not the reader leaving, so nothing is measured until it goes quiet.
                isInTransition = true
                return .now
            }
            if isReleased { return .notDue }
        }
        if !isInTransition {
            isPinned = new.distance <= 2
            isReleased = false
        }
        return .notDue
    }

    /// The newest row has another id — a sent message took its server id, or another row is the
    /// newest now. Pinned, the list names the new row at once, in the middle of a viewport transition
    /// too: the row the position held is gone, and nothing else puts the rows back.
    mutating func newestRowChanged() -> Repin {
        guard isPinned else { return .notDue }
        isInTransition = true
        return .now
    }

    /// The change went quiet: the re-pin runs, and measuring resumes.
    mutating func settled() {
        isInTransition = false
        isViewportTransition = false
    }

    /// The list moved the reader on purpose — a jump, an older page held in place: no longer pinned,
    /// and the next report that moves the offset alone measures where it landed.
    mutating func release() {
        isPinned = false
        isInTransition = false
        isViewportTransition = false
        isReleased = true
    }
}

struct MessageListScrollBody: View {
    let entries: [MessageListEntry]
    let hasOlder: Bool
    let hasNewer: Bool
    let paginating: PaginationDirection?
    let olderSuppressed: Bool
    let showStickyDate: Bool
    let style: ResolvedMessageListStyle
    let row: (MessageListEntry, CGFloat) -> AnyView
    let onLoadMore: ((PaginationDirection) -> Void)?
    /// Every row before the visibility flags: the sticky date reads its day from these, so
    /// `hideDateSeparator` leaves it (Compose gates it on `hideStickyDate` alone, ML `:2031`).
    let allEntries: [MessageListEntry]
    /// The list's own `dateFormat` / `dateTimeFormatter`, when given (`StickyDate.label`).
    let stickyLabels: DateSeparatorLabels?
    var paging = MessageListPaging()
    /// The conversation summary (state 34), over the top of the rows — above the sticky date, as
    /// Compose draws it after (`CometChatMessageList.kt:2041-2069`).
    var topPanel: AnyView? = nil
    /// Smart replies (state 33), over the bottom of the rows — under the new-message indicator, as
    /// Compose draws it before (`:2071-2118`). Neither insets the rows (android-bugs.md L118).
    var bottomPanel: AnyView? = nil
    /// The list's offset changed. A row's own geometry is not reported for a scroll, so whoever follows
    /// a row's place on screen — the open option menu — is told here (ENG-57991).
    let onScroll: () -> Void

    /// Where the list is asked to scroll. The position itself lives in `MessageListScrollPositionHost`:
    /// SwiftUI writes it on every scroll frame, and held here it re-ran this body — every row —
    /// each frame, which kept a fast fling's main thread busy until XCUITest gave up
    /// (`MessageListScrollTests.testFastFlingsDoNotHangTheList`).
    @State var scroller = MessageListScroller()
    @State var tracker = MessageListScrollTracker()
    @State private var width: CGFloat = 0
    /// The sticky date's inputs, observed only by the overlay and each row's opacity — never
    /// by this body, so a new top row does not rebuild every row. Rebuilding them while the
    /// list scrolled hung iOS 26.5's main thread in the storybook UI test.
    @State private var sticky = StickyDateState()
    // Paging UI (MessageListPaging.swift) — scroll-driven, so observable, read by small views only
    @State var pagingModel = MessageListPagingModel()

    /// The content's coordinate space, for the sticky date's top row.
    static let content = "cometchat.messageList.content"

    /// The row ``paging``'s scroll request names, with the separators that travel with it above it — where
    /// `scrollToRequestedMessage` will put the top of the list. The list is built there.
    private var initialScrollTargetID: String? {
        guard let id = paging.scrollToMessageId,
              var index = entries.firstIndex(where: { $0.message?.id == id }) else { return nil }
        while index > 0, entries[index - 1].message == nil { index -= 1 }
        return entries[index].id
    }

    /// v5's text bubble: at most the screen ÷ 1.2 (bubbles.md §4.1). Rows are built only once the
    /// width is known.
    private var maxBubbleWidth: CGFloat { width / 1.2 }

    /// The rows' scroll view, with the soft edges the bars fade the rows under (ENG-57718). Its own
    /// property so the type checker takes `body`'s long chain of scroll observers on its own.
    private var scrollView: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                if paginating == .older { spinner }
                // Rows are built only once the list knows its width (ENG-57768). Built first at no
                // width (unwrapped text, no media grid width) and rebuilt when the width arrived, the
                // bottom-anchored lazy stack placed the rebuild differently depending on how long the
                // process had run, so two renders of the same state drew the rows ⅔ pt apart.
                if width > 0 {
                    ForEach(entries) { entry in
                        row(entry, maxBubbleWidth)
                            .overlay { highlightOverlay(entry) }
                            .modifier(CoveredBySticky(id: entry.id, sticky: sticky))
                            // The media grid's width is a share of the list's (bubbles.md §4.2).
                            .environment(\.cometChatMessageListWidth, width)
                            .id(entry.id)
                            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .scrollView) }) { frame in
                                tracker.frames[entry.id] = frame
                                correctHold(entry.id, frame)
                            }
                            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .named(Self.content)) }) { frame in
                                tracker.contentFrames[entry.id] = frame
                                updateTopRow()
                            }
                            .onDisappear { tracker.contentFrames[entry.id] = nil }
                    }
                }
                if paginating == .newer { spinner }
            }
            .scrollTargetLayout()
            .coordinateSpace(.named(Self.content))
            // Inside the scroll view, so its probe finds it above itself: a chat does not return
            // to its top on a status-bar tap (ENG-58002).
            .background(ScrollsToTopDisabled())
        }
        // A scroll inside the rows leaves the keyboard up; it follows the finger, and dismisses,
        // only once the drag reaches it — as UIKit's table (`keyboardDismissMode = .interactive`)
        // and Messages (ENG-57721). On the scroll view itself, so it wins over the scaffold's
        // `.immediately` (`CometChatListScaffold`), which the search lists keep.
        .scrollDismissesKeyboard(.interactively)
        .modifier(MessageListSoftScrollEdges())
    }

    /// The scroll view with its position and what keeps a reader at the bottom there. Its own
    /// property, as ``scrollView``: the type checker takes `body`'s chain in two parts.
    private var pinnedScrollView: some View {
        scrollView
        .modifier(MessageListScrollPositionHost(scroller: scroller, initialTargetID: initialScrollTargetID))
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { width = $0 }
        .onScrollGeometryChange(for: CGRect.self, of: {
            CGRect(x: 0, y: $0.contentOffset.y, width: 0, height: $0.containerSize.height)
        }) { _, new in
            tracker.offset = new.minY
            tracker.viewport = new.height
            onScroll()
        }
        // A reader at the bottom stays there when the composer or the keyboard changes the
        // viewport (QA bug bash 1, bug 7) — UIKit's `MessageListTableView` keeps the same rule.
        // …and when the newest row grows under it (ENG-40643, ENG-40649).
        .onScrollGeometryChange(for: MessageListBottomEdge.self, of: { MessageListBottomEdge($0) }) { old, new in
            tracker.rowsFit = new.rowsFit
            let repin = tracker.bottomPin.report(from: old, to: new, isUserScrolling: tracker.isUserScrolling)
            schedule(repin)
        }
        // …and when the newest row's id changes under it: a sent message taking its server id (ENG-58004).
        .onChange(of: entries.last?.id) { newestRowChanged() }
    }

    var body: some View {
        pinnedScrollView
        .onScrollPhaseChange { _, phase in
            // Scrolling, not touching (`.tracking`): a swipe to reply holds a finger on the list
            // while its reply preview grows the composer, and that reader is at rest.
            tracker.isUserScrolling = phase == .interacting || phase == .decelerating
        }
        .onScrollTargetVisibilityChange(idType: String.self) { ids in
            tracker.visible = ids
            keepHeldRowOnScreen(ids)
            schedulePagination(ids)
        }
        // Compose's `isListScrollable` (ML `:1799-1803`): the content is taller than the part of
        // the scroll view a reader sees — `containerSize` already leaves out the bars' insets.
        .onScrollGeometryChange(for: Bool.self, of: { $0.contentSize.height > $0.containerSize.height + 0.5 }) { _, s in
            guard sticky.scrollable != s else { return }
            sticky.scrollable = s
            updateCovered()
        }
        // Offset and inset as a pair: observing only their sum missed the navigation bar's last
        // settle on iOS 18.2, leaving the sticky date on the row below the one on screen.
        .onScrollGeometryChange(for: CGPoint.self, of: { CGPoint(x: $0.contentInsets.top, y: $0.contentOffset.y) }) { _, g in
            tracker.visibleTop = g.y + g.x
            updateTopRow()
        }
        .onChange(of: allEntries.count) { updateCovered() }
        .onChange(of: entries.first(where: { $0.message != nil })?.id) { old, new in
            // An older page landed above: hold the first fully visible message row where it was. Both
            // by message rows, because a separator can move: an older page of the same day leaves the
            // day's date separator first, so the first row's id does not change, and holding the
            // separator would leave the reader at the page's first row — at the very top of the list,
            // where the scroll position keeps the top edge and nothing else holds the reader (ENG-58005).
            guard let old, new != old, entries.contains(where: { $0.id == old }) else { return }
            let messageIDs = Set(entries.lazy.filter { $0.message != nil }.map(\.id))
            let shown = tracker.visible.filter { (tracker.frames[$0]?.minY ?? -1) >= 0 }
            if let id = shown.first(where: messageIDs.contains) ?? shown.first,
               let frame = tracker.frames[id] {
                tracker.hold = (id, frame.minY, 0)
                // The page grew the rows above; the hold, not the bottom pin, places the reader.
                releaseBottomPin()
            }
        }
        .onScrollTargetVisibilityChange(idType: String.self, threshold: 0.01) { bottomVisibilityChanged($0) }
        .onAppear { pagingAppeared() }
        .onChange(of: entries) { entriesChanged() }
        .onChange(of: paging.allMessages) { updateCounter() }
        .onChange(of: paginating != nil) { updateCounter() }
        .onChange(of: messageGrowth) { old, new in messageCountChanged(from: old, to: new) }
        .onChange(of: paging.unreadCount, initial: true) { _, count in unreadCountChanged(count) }
        .onChange(of: paging.scrollToMessageId) { scrollToRequestedMessage() }
        .onChange(of: paging.scrollToBottomTrigger) { scrollToBottom() }
        .task(id: paging.highlightedMessageId) { await runHighlight() }
        .accessibilityIdentifier("cometchat.messageList")
        // After the identifier, so the sticky date keeps its own.
        .overlay(alignment: .top) {
            StickyDateOverlay(sticky: sticky, show: showStickyDate, entries: allEntries,
                              labels: stickyLabels, style: style.dateSeparator,
                              material: style.chromeBackgroundIsMaterial)
        }
        .overlay(alignment: .top) { topPanel }
        .overlay(alignment: .bottom) { bottomPanel }
        // After the identifier too, so the indicator keeps its own.
        .overlay(alignment: .bottomTrailing) { newMessageIndicatorOverlay }
    }

    /// v5's page spinner, `ActivityIndicator.show()`: the medium spinner in the v4 palette's
    /// `accent600`, centred in a 44 pt row (`ActivityIndicator.swift:25-30`). Above the first row
    /// for an older page, as v5's `showTopSpinner` (`CometChatMessageList.swift:918-921`); below
    /// the last for a newer one (v5 declares `showBottomSpinner` and never shows it; Compose draws
    /// one spinner below the last row for both, `CometChatMessageList.kt:2004-2019`).
    private var spinner: some View {
        ProgressView()
            .progressViewStyle(.circular)
            .controlSize(.regular)
            .tint(style.paginationSpinnerColor)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .accessibilityLabel(CometChatStrings.loadingMessages)
            .accessibilityIdentifier("cometchat.messageList.pageSpinner")
    }

    // MARK: Sticky date

    /// The row crossing the top of what a reader sees — the first with a visible point, Compose's
    /// `visibleItemsInfo.firstOrNull()` (ML `:1777`). Only built rows hold a frame, so this
    /// walks a screenful, not the list.
    private func updateTopRow() {
        let edge = tracker.visibleTop + 0.5
        guard let top = tracker.contentFrames.first(where: { $0.value.minY <= edge && $0.value.maxY > edge })?.key,
              top != sticky.topID else { return }
        sticky.topID = top
        updateCovered()
    }

    /// The date separator drawn at zero opacity (`StickyDate.coveredSeparatorID`).
    private func updateCovered() {
        let covered = StickyDate.coveredSeparatorID(entries: allEntries, topID: sticky.topID,
                                                    scrollable: sticky.scrollable)
        if covered != sticky.coveredID { sticky.coveredID = covered }
    }

    // MARK: Prepend hold

    /// Runs what a pin report asks: the re-pin now (`.now`), and the one after the change's quiet
    /// period, which a report every frame restarts.
    func schedule(_ repin: MessageListBottomPin.Repin) {
        guard repin != .notDue else { return }
        tracker.repin?.cancel()
        tracker.repin = Task { @MainActor in
            if repin == .now { repinToBottom() }
            await repinWhenQuiet()
        }
    }

    /// The newest row's id changed. Pinned, the list scrolls to the new row in this same update — the
    /// row the scroll position named is gone, and a frame drawn from it shows the rows where iOS 27
    /// puts them without one — and again once the change has gone quiet.
    func newestRowChanged() {
        guard tracker.bottomPin.newestRowChanged() == .now else { return }
        tracker.repin?.cancel()
        repinToBottom()
        tracker.repin = Task { @MainActor in await repinWhenQuiet() }
    }

    /// The change's quiet period, then the re-pin; measuring resumes.
    private func repinWhenQuiet() async {
        try? await Task.sleep(for: .milliseconds(120))
        guard !Task.isCancelled else { return }
        tracker.bottomPin.settled()
        repinToBottom()
    }

    /// Puts the newest row back at the bottom, unless the reader or the list's own rules moved it
    /// elsewhere meanwhile.
    func repinToBottom() {
        guard tracker.bottomPin.isPinned, !tracker.isUserScrolling, tracker.hold == nil,
              paging.scrollToMessageId == nil else { return }
        scrollToBottom()
    }

    /// The list is moving the reader on purpose: no re-pin may undo it.
    func releaseBottomPin() {
        tracker.bottomPin.release()
        tracker.repin?.cancel()
        tracker.repin = nil
    }

    private func correctHold(_ id: String, _ frame: CGRect) {
        guard let hold = tracker.hold, hold.id == id else { return }
        let error = frame.minY - hold.target
        // A frame further than a viewport away is the layout before SwiftUI re-anchored.
        guard abs(error) <= max(tracker.viewport, 1) else { return }
        if abs(error) < 0.5 || hold.tries >= 4 { tracker.hold = nil; return }
        tracker.hold = (hold.id, hold.target, hold.tries + 1)
        scroller.scrollTo(y: tracker.offset + error)
    }

    private func keepHeldRowOnScreen(_ ids: [String]) {
        guard let hold = tracker.hold, !ids.contains(hold.id) else { return }
        scroller.scrollTo(id: hold.id, anchor: .top)
    }

    // MARK: Pagination

    private func schedulePagination(_ ids: [String]) {
        guard let onLoadMore else { return }
        tracker.debounce?.cancel()
        let total = entries.count
        let indexes = ids.compactMap { id in entries.firstIndex { $0.id == id } }
        guard let first = indexes.min(), let last = indexes.max() else { return }
        let hasOlder = hasOlder, hasNewer = hasNewer, suppressed = olderSuppressed, inFlight = paginating != nil
        tracker.debounce = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled else { return }
            if let direction = PaginationRule.decide(firstVisibleIndex: first, lastVisibleIndex: last, total: total,
                                                     hasOlder: hasOlder, hasNewer: hasNewer,
                                                     olderSuppressed: suppressed, inFlight: inFlight) {
                onLoadMore(direction)
            }
        }
    }
}
