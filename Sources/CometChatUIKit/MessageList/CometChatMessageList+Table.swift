import UIKit
import CometChatSDK
import CometChatCore

// The table: Core's entries applied through a diffable data source, each row configured from the
// template or the built-in views, and the Kotlin toolkit's scroll rules — paging, read-on-scroll,
// the new-message indicator, the auto-scroll and the jump (KML `:538-841`, `:1114-1166`,
// `:4559-4770`).

extension CometChatMessageList: UITableViewDelegate {

    func setupTableView() {
        tableView.separatorStyle = .none
        tableView.allowsSelection = false
        tableView.estimatedRowHeight = 72
        tableView.rowHeight = UITableView.automaticDimension
        tableView.keyboardDismissMode = .interactive
        tableView.alwaysBounceVertical = true
        // The bars' heights reach the list as its safe area; the table turns them into content
        // inset, so the rows scroll under the header and the composer while the first and last
        // still come to rest clear of them. `.scrollableAxes` rather than the default
        // `.automatic`, which only adjusts when a scroll view is a view controller's own: the
        // vertical axis always scrolls (`alwaysBounceVertical`), so the top and bottom always
        // adjust; the horizontal one never does, so the leading and trailing safe area — an iPad
        // split's floating sidebar, iPhone landscape's notch — stays with the rows, whose
        // content views inset by it (`insetsContentViewsToSafeArea`). `.always` spent it on a
        // content inset the table never scrolls by, and the rows ran under the sidebar (ENG-57547).
        tableView.contentInsetAdjustmentBehavior = .scrollableAxes
        if #available(iOS 26.0, *) {
            // SOFT at both ends, as the SwiftUI toolkit's list sets it: the rows fade behind the
            // header and the composer that float over them. Left to the system, a list under bars
            // a screen hosts as safe area gets the hard style, a flat band with a hard edge
            // (ENG-57718). A screen extends the effect under its bars with a
            // `UIScrollEdgeElementContainerInteraction` on each.
            tableView.topEdgeEffect.style = .soft
            tableView.bottomEdgeEffect.style = .soft
        }
        tableView.register(CometChatMessageBubble.self, forCellReuseIdentifier: CometChatMessageBubble.identifier)
        tableView.register(DateSeparatorCell.self, forCellReuseIdentifier: DateSeparatorCell.identifier)
        tableView.register(UnreadMessageSeparatorCell.self, forCellReuseIdentifier: UnreadMessageSeparatorCell.identifier)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "CometChatHiddenRow")
        tableView.accessibilityIdentifier = "cometchat.messageList.table"
        dataSource = UITableViewDiffableDataSource<Int, String>(tableView: tableView) { [weak self] table, indexPath, id in
            self?.cell(for: id, in: table, at: indexPath) ?? UITableViewCell()
        }
        dataSource.defaultRowAnimation = .none
        tableView.dataSource = dataSource
        tableView.delegate = self
        (tableView as? MessageListTableView)?.onWidthChange = { [weak self] in self?.widthChanged() }
    }

    /// The rows were configured at another width: their bubbles' caps (``listBubbleContext``) and
    /// the heights measured at it are stale, so the rows on screen are configured again — v5's caps
    /// were the screen's and never followed a window either.
    func widthChanged() {
        heightCache.removeAll()
        guard dataSource != nil else { return }
        var snapshot = dataSource.snapshot()
        let ids = snapshot.itemIdentifiers
        guard !ids.isEmpty else { return }
        snapshot.reconfigureItems(ids)
        UIView.performWithoutAnimation { dataSource.apply(snapshot, animatingDifferences: false) }
    }

    // MARK: - Applying the entries

    /// Applies `entries` to the table. A row whose value changed is reconfigured in place; an older
    /// page is inserted above with the top visible row held still; nothing is re-laid when nothing
    /// changed — the Kotlin adapter's diff (`MessageAdapter.kt:1650-1735`).
    func applyEntries(_ entries: [MessageListEntry], force: Bool) {
        guard dataSource != nil else { return }
        let previousMessageCount = rows.values.reduce(0) { $0 + ($1.message == nil ? 0 : 1) }
        let wasAtBottom = isUserAtBottom || previousMessageCount == 0
        let lastVisibleBefore = lastVisibleMessageOrdinal()
        let previousNewestID = newestMessageRowID(in: rowOrder, rows: rows)

        var next: [String: MessageListEntry] = [:]
        var order: [String] = []
        for entry in entries where include(entry) {
            next[entry.id] = entry
            order.append(entry.id)
        }
        let changed = order.filter { id in force || rows[id].map { $0 != next[id] } ?? false }
        let orderChanged = order != rowOrder
        guard orderChanged || !changed.isEmpty else { return }

        // A reader resting at the bottom stays there; one scrolled up, or reading as an older page
        // lands above, keeps the top visible row still.
        let holdsBottom = orderChanged && holdsBottomOnReorder(to: order, rows: next)
        let anchor = orderChanged && !holdsBottom ? topVisibleAnchor() : nil
        let previous = rows
        rows = next
        rowOrder = order
        var snapshot = NSDiffableDataSourceSnapshot<Int, String>()
        snapshot.appendSections([0])
        snapshot.appendItems(order)
        let onScreen = changed.filter { dataSource.snapshot().itemIdentifiers.contains($0) }
        let reload = Self.rowsToReload(onScreen, previous: previous, next: next)
        let reconfigure = onScreen.filter { !reload.contains($0) }
        if !reload.isEmpty { snapshot.reloadItems(reload) }
        if !reconfigure.isEmpty { snapshot.reconfigureItems(reconfigure) }
        UIView.performWithoutAnimation {
            dataSource.apply(snapshot, animatingDifferences: false)
            if let anchor { restore(anchor) }
            if holdsBottom { (tableView as? MessageListTableView)?.settleAtBottom() }
        }
        updateStickyDate()

        let messageCount = order.reduce(0) { $0 + (next[$1]?.message == nil ? 0 : 1) }
        let isAppend = Self.isAppend(previousNewestID: previousNewestID,
                                     newestID: newestMessageRowID(in: order, rows: next), order: order)
        afterMessagesUpdate(previousCount: previousMessageCount, newCount: messageCount, wasAtBottom: wasAtBottom,
                            lastVisibleBefore: lastVisibleBefore, isAppend: isAppend)
    }

    /// Whether an order change keeps the newest row on the composer rather than the top visible row
    /// where it was (ENG-58515): the table rests at the bottom, no one is scrolling it, and the
    /// change is not an older page landing above or a jump. Holding the top row there pushed the
    /// newest rows under the composer whenever a row arrived or went between the rows on screen —
    /// the "New" separator of a chat opened with unread messages among them — and the table, moved
    /// off the bottom by the hold, no longer counted as resting there, so nothing brought them back.
    func holdsBottomOnReorder(to order: [String], rows next: [String: MessageListEntry]) -> Bool {
        guard let table = tableView as? MessageListTableView, table.isPinnedToBottom,
              !table.isDragging, !table.isDecelerating,
              !isGoToMessagePending, store.scrollToMessageID == nil else { return false }
        return !Self.isPrepend(previousOldestID: oldestMessageRowID(in: rowOrder, rows: rows),
                               order: order, rows: next)
    }

    /// The id of the oldest message row in `order`.
    func oldestMessageRowID(in order: [String], rows: [String: MessageListEntry]) -> String? {
        order.first { rows[$0]?.message != nil }
    }

    /// Whether message rows arrived above the oldest one there was: an older page. A separator
    /// moving or appearing above it is not one — the day's date separator goes to the top of a day
    /// a page extends (ENG-58005).
    static func isPrepend(previousOldestID: String?, order: [String], rows: [String: MessageListEntry]) -> Bool {
        guard let previousOldestID, let index = order.firstIndex(of: previousOldestID) else { return false }
        return order[..<index].contains { rows[$0]?.message != nil }
    }

    /// The id of the newest message row in `order`.
    func newestMessageRowID(in order: [String], rows: [String: MessageListEntry]) -> String? {
        order.last { rows[$0]?.message != nil }
    }

    /// Whether the update appended at the end: the newest message row changed, and the one that was
    /// newest before is still in the list, above it. An older page inserted above keeps the newest
    /// row, so it is never an append.
    static func isAppend(previousNewestID: String?, newestID: String?, order: [String]) -> Bool {
        guard let previousNewestID, let newestID, newestID != previousNewestID else { return false }
        return order.contains(previousNewestID)
    }

    /// The changed rows reloaded rather than reconfigured: those whose last reaction went. A
    /// reconfigured cell keeps UIKit's accessibility summary of its children, which went on listing
    /// the removed chip after the chip itself had left the hierarchy (ENG-40948).
    static func rowsToReload(_ ids: [String], previous: [String: MessageListEntry],
                             next: [String: MessageListEntry]) -> [String] {
        ids.filter { previous[$0]?.message?.showsReactions == true && next[$0]?.message?.showsReactions != true }
    }

    /// Kotlin keeps every entry; a separator hidden by a flag drops out here.
    func include(_ entry: MessageListEntry) -> Bool {
        switch entry {
        case .dateSeparator: return !hideDateSeparator
        case .unreadSeparator: return !hideUnreadSeparator
        case .message: return true
        }
    }

    /// Kotlin's `handleMessagesUpdate` (`:1114-1166`): after a jump replaced the list, position on its
    /// target; else scroll to the bottom on growth when the user was there (always, or within five
    /// rows with `scrollToBottomOnNewMessages` off), and on an append whose newest message is mine.
    /// An older page landing is not an append: the anchor restored by `applyEntries` keeps the row
    /// being read, as v5 does (android-bugs.md L89, reversed 2026-11-25).
    func afterMessagesUpdate(previousCount: Int, newCount: Int, wasAtBottom: Bool, lastVisibleBefore: Int,
                             isAppend: Bool) {
        if isGoToMessagePending || store.scrollToMessageID != nil {
            if let target = store.scrollToMessageID { scrollToMessage(target) }
            handleScroll()
            return
        }
        if newCount > previousCount && wasAtBottom {
            if scrollToBottomOnNewMessages || previousCount == 0 || (previousCount - 1) - lastVisibleBefore < 5 {
                scrollToLastItem()
            }
        } else if newCount > previousCount, isAppend, let last = store.messages.last, let me = currentUserID(),
                  last.sender.id == me {
            scrollToLastItem()
        }
        handleScroll()
    }

    // MARK: - Cells

    func cell(for id: String, in table: UITableView, at indexPath: IndexPath) -> UITableViewCell {
        guard let entry = rows[id] else { return UITableViewCell() }
        switch entry {
        case .dateSeparator(let separator):
            let cell = table.dequeueReusableCell(withIdentifier: DateSeparatorCell.identifier, for: indexPath) as! DateSeparatorCell
            cell.pill.configure(dateLabel(for: separator), style: style.dateSeparatorStyle, theme: theme)
            return cell
        case .unreadSeparator:
            let cell = table.dequeueReusableCell(withIdentifier: UnreadMessageSeparatorCell.identifier,
                                                 for: indexPath) as! UnreadMessageSeparatorCell
            cell.configure(style: style.unreadSeparatorStyle, theme: theme)
            return cell
        case .message(let message):
            // A hidden group action keeps its row, empty (Kotlin's `IGNORE_MESSAGE`, `:645-660`).
            if hideGroupActionMessages && message.kind.category == "action" {
                let cell = table.dequeueReusableCell(withIdentifier: "CometChatHiddenRow", for: indexPath)
                cell.backgroundColor = .clear
                cell.contentView.subviews.forEach { $0.removeFromSuperview() }
                cell.accessibilityIdentifier = "cometchat.message.hidden"
                return cell
            }
            let cell = table.dequeueReusableCell(withIdentifier: CometChatMessageBubble.identifier,
                                                 for: indexPath) as! CometChatMessageBubble
            configure(cell, with: message)
            return cell
        }
    }

    /// The label a separator shows — the list's own formatters over the store's label.
    func dateLabel(for separator: DateSeparator) -> String {
        let seconds = Int(separator.day.timeIntervalSince1970)
        if let pattern = dateSeparatorPattern ?? datePattern { return pattern(seconds) }
        guard let formatter = dateTimeFormatter else { return separator.label }
        return DateSeparatorLabels(dateTimeFormatter: formatter).label(for: separator.day, calendar: store.calendar)
    }

    /// The status line's time: `dateTimeFormatter.time`, then v5's `timePattern`, then the device's
    /// 12- or 24-hour time (Kotlin `CometChatDate.setDate(…, TIME)`; `CometChatDate.kt:280-290`).
    func timeText(for message: ChatMessage) -> String {
        if let custom = dateTimeFormatter?.time(message.sentAt) { return custom }
        if let timePattern { return timePattern(Int(message.sentAt.timeIntervalSince1970)) }
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = DateFormatter.dateFormat(fromTemplate: "jmm", options: 0, locale: .current) ?? "h:mm a"
        return formatter.string(from: message.sentAt)
    }

    // MARK: - Row configuration

    /// The row's side — Kotlin's `calculateAlignmentSuffix` (`MessageAdapter.kt:645-660`): action and
    /// call centred; `leftAligned` puts every other row on the left; else mine on the right.
    func bubbleAlignment(for message: ChatMessage) -> MessageBubbleAlignment {
        if message.kind.isCentred { return .center }
        if messageAlignment == .leftAligned { return .left }
        return message.sender.id == currentUserID() ? .right : .left
    }

    /// Where the row sits in a multi-attachment batch (Kotlin `bind`, `:970-977`); `.none` with
    /// `enableMultipleAttachments` off.
    func batchPosition(of message: ChatMessage) -> MessageBatchPosition {
        guard enableMultipleAttachments, let index = store.messages.firstIndex(where: { $0.id == message.id && $0.muid == message.muid }) else {
            return .none
        }
        return MessageListEntries.batchPosition(at: index, in: store.messages)
    }

    /// Configures `cell` for `message` through the shared ``MessageBubbleConfigurator`` — each slot
    /// the template's closure when it answers, else the built-in view (plan §5 rule 4; batch plan
    /// §2.1: the same configurator fills MessageInformation's and ThreadHeader's bubble).
    func configure(_ cell: CometChatMessageBubble, with message: ChatMessage) {
        configuredRows += 1
        configuredIDs.append(message.id)
        if configuredIDs.count > 256 { configuredIDs.removeFirst(128) }
        bubbleConfigurator.configure(cell, with: message)
    }

    /// The configurator over the list's values.
    var bubbleConfigurator: MessageBubbleConfigurator { MessageBubbleConfigurator(listBubbleContext) }

    /// What a row is filled from — the list's templates, style, rules and wiring, its `open` slot
    /// builders among them so a subclass's override still runs.
    var listBubbleContext: BubbleContext {
        // The room the rows get: their content views sit inside the table's leading and trailing
        // safe area, so a bubble's cap is a fraction of what is left beside a sidebar or a notch.
        let measured: UIView = tableView.bounds.width > 0 ? tableView : self
        let width = measured.bounds.width - measured.safeAreaInsets.left - measured.safeAreaInsets.right
        let store = store
        let isAgentChat = store.isAgentChat
        let showsAvatarOverride = showsAvatarOverride
        let messageAlignment = messageAlignment
        let disableSwipeToReply = disableSwipeToReply
        var context = BubbleContext(
            templates: templates, style: style, theme: theme,
            alignment: { [weak self] in self?.bubbleAlignment(for: $0) ?? .left },
            maxBubbleWidth: max((width - 2 * MessageListMetrics.p4) / MessageListMetrics.bubbleWidthDivisor, 120),
            hostController: { [weak self] in self?.hostController },
            presenter: { [weak self] in self?.presentingController },
            services: services,
            sdkMessage: { store.sdkMessage(for: $0) },
            timeText: { [weak self] in self?.timeText(for: $0) ?? "" })
        context.showsAvatar = { message, alignment in
            alignment == .left && (showsAvatarOverride || isAgentChat || message.isGroupMessage)
        }
        context.showsSenderName = { message, alignment in
            alignment == .left && !isAgentChat && (messageAlignment == .leftAligned || message.isGroupMessage)
        }
        context.hideReceipts = hideReceipts
        context.hideReactions = hideReactions
        context.hideModerationStatus = hideModerationStatus
        context.isAgentChat = isAgentChat
        context.bubbleMargins = { [weak self] in self?.bubbleMargins(for: $0) }
        context.currentUserID = currentUserID()
        context.enableMultipleAttachments = enableMultipleAttachments
        context.batchPosition = { [weak self] in self?.batchPosition(of: $0) ?? .none }
        var interactions = BubbleInteractions()
        interactions.onLongPress = { [weak self] message, cell in self?.openMenu(for: message, from: cell) }
        interactions.onTap = { [weak self] message in
            guard let self, let raw = self.store.sdkMessage(for: message) else { return }
            self.onItemClick?(raw, self.store.messages.firstIndex(of: message) ?? -1)
        }
        interactions.swipeToReply = { message in
            !disableSwipeToReply && !isAgentChat && store.policy.swipeToReplyEligible(message)
        }
        interactions.onSwipeToReply = { message in store.onMessageReply(message) }
        interactions.onQuoteTap = { [weak self] id in self?.navigateToMessage(id) }
        interactions.onThreadTap = { [weak self] raw, kind in self?.threadRepliesTapped(raw, kind: kind) }
        interactions.onReactionClick = { [weak self] emoji, message in self?.reactionTapped(emoji, on: message) }
        // Kotlin `:620-625`: the callback replaces the default — the reaction list's `.medium` sheet
        // (`:4391-4421`).
        interactions.onReactionLongClick = { [weak self] emoji, message in
            guard let self, let raw = self.store.sdkMessage(for: message) else { return }
            if let handler = self.onReactionLongClick { handler(raw, emoji) }
            else { self.presentSatellite(.reactionList(raw, emoji)) }
        }
        // Kotlin `:627-633`: the callback replaces the default — the emoji keyboard's 400 pt sheet
        // (`openEmojiKeyboardForReaction`, `:4425-4440`).
        interactions.onAddMoreReactionsClick = { [weak self] message in
            guard let self else { return }
            if let handler = self.onAddMoreReactionsClick {
                guard let raw = self.store.sdkMessage(for: message) else { return }
                handler(raw)
            } else {
                self.presentSatellite(.emojiKeyboard(message))
            }
        }
        let highlighted = highlightedMessageID, color = highlightColor
        interactions.highlight = { $0.id == highlighted ? color : nil }
        context.interactions = interactions
        context.slotBuilders = BubbleSlotBuilders(
            statusInfo: { [weak self] in self?.buildMessageFooterView(on: $0, message: $1) },
            replyPreview: { [weak self] in self?.addMessageReplyPreview(on: $0, message: $1) },
            threadedReplies: { [weak self] in self?.addThreadedRepliesView(on: $0, message: $1) },
            moderation: { [weak self] in self?.addModerationView(on: $0, message: $1) },
            aiActionBar: { [weak self] in self?.addAIActionBarView(on: $0, message: $1) })
        return context
    }

    /// The jump highlight — v5's `primary` at 25 %, as the pure list draws it (`CometChatMessageListStyle.swift:131` in CometChatUI).
    var highlightColor: UIColor { theme.primary.withAlphaComponent(0.25) }

    /// The bubble's resolved values for the row's side — the list's style, centred rows the action style.
    func resolvedStyle(for message: ChatMessage, alignment: MessageBubbleAlignment) -> ResolvedBubbleStyle {
        bubbleConfigurator.resolvedStyle(for: message, alignment: alignment)
    }

    func bubbleContext(for message: ChatMessage, alignment: MessageBubbleAlignment, style: ResolvedBubbleStyle,
                       raw: BaseMessage?, maxWidth: CGFloat) -> MessageBubbleContext {
        bubbleConfigurator.contentContext(for: message, alignment: alignment, style: style, raw: raw, maxWidth: maxWidth)
    }

    /// The built-in view for the message's kind (``MessageBubbleConfigurator``).
    func installBuiltInContent(in cell: CometChatMessageBubble, message: ChatMessage, context: MessageBubbleContext) {
        bubbleConfigurator.installBuiltInContent(in: cell, message: message, context: context)
    }

    /// Installs the built-in view for an extended kind; `false` when the kind has none.
    @discardableResult
    func installExtendedContent(in cell: CometChatMessageBubble, message: ChatMessage,
                                context: MessageBubbleContext) -> Bool {
        bubbleConfigurator.installExtendedContent(in: cell, message: message, context: context)
    }

    // MARK: - Default slot builders (override points, v5 `:1452-1553`)

    /// **Override point** — the status line (v5 `buildMessageFooterView`, `:1476-1493`).
    @objc open func buildMessageFooterView(on cell: CometChatMessageBubble, message: BaseMessage?) {
        bubbleConfigurator.addStatusLine(on: cell)
    }

    /// **Override point** — the quote (v5 `addMessageReplyPreview`, `:1495-1517`): shown when the
    /// message carries one and is not deleted; not on the agent's own replies in a 1:1 chat
    /// (`CometChatMessageBubble.kt:611-622`). A tap jumps to the quoted message.
    @objc open func addMessageReplyPreview(on cell: CometChatMessageBubble, message: BaseMessage?) {
        bubbleConfigurator.addReplyPreview(on: cell)
    }

    /// **Override point** — "N replies" (v5 `addThreadedRepliesView`, `:1520-1553`).
    @objc open func addThreadedRepliesView(on cell: CometChatMessageBubble, message: BaseMessage?) {
        bubbleConfigurator.addThreadIndicator(on: cell)
    }

    /// **Override point** — the moderation warning (v5 `addModerationView`, `:1452-1462`).
    @objc open func addModerationView(on cell: CometChatMessageBubble, message: BaseMessage?) {
        bubbleConfigurator.addModerationView(on: cell)
    }

    /// **Override point** — the AI reply's copy bar (v5 `addAIActionBarView`, `:1464-1474`; plan §2.3).
    @objc open func addAIActionBarView(on cell: CometChatMessageBubble, message: BaseMessage?) {
        bubbleConfigurator.addAIActionBar(on: cell)
    }

    /// The reactions under the bubble — Kotlin's `bindFooterView` (`InternalContentRenderer.kt:1257-1273`).
    func addReactionsView(on cell: CometChatMessageBubble, message: ChatMessage) {
        bubbleConfigurator.addReactions(on: cell, message: message)
    }

    // MARK: - Taps

    /// A chip: the integrator's `onReactionClick`, else Kotlin's default toggle (`:586-601`).
    func reactionTapped(_ emoji: String, on message: ChatMessage) {
        guard let raw = store.sdkMessage(for: message) else { return }
        if onReactionClick != nil || delegate?.onReactionClick != nil {
            let count = raw.reactions.first { $0.reaction == emoji } ?? ReactionCount()
            onReactionClick?(count, raw)
            delegate?.onReactionClick?(reaction: count, message: raw)
            return
        }
        if message.reactions.contains(where: { $0.emoji == emoji && $0.reactedByMe }) {
            store.removeReaction(message, emoji: emoji)
        } else {
            store.addReaction(message, emoji: emoji)
        }
    }

    func threadRepliesTapped(_ raw: BaseMessage, kind: MessageKind) {
        let template = templates[CometChatMessageTemplate.key(for: kind)]
            ?? CometChatMessageTemplate(category: kind.category, type: kind.type)
        onThreadRepliesClick?(raw, template)
        delegate?.onThreadRepliesClick?(message: raw)
    }

    @objc func newMessageIndicatorTapped() { scrollToBottom(isAnimated: true) }

    // MARK: - Scroll (KML `:774-841`)

    public func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        // `SCROLL_STATE_TOUCH_SCROLL`.
        isScrolling = true
        hasUserScrolled = true
    }

    public func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate { isScrolling = false }
    }

    public func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        // `SCROLL_STATE_IDLE`.
        isScrolling = false
    }

    public func scrollViewDidScroll(_ scrollView: UIScrollView) {
        handleScroll()
        updateStickyDate()
    }

    /// Kotlin's `handleScroll` (`:786-841`): the new-message indicator, read-on-scroll, and a page
    /// only while touch-scrolling, at the very first or last row (L28).
    func handleScroll() {
        let visible = tableView.indexPathsForVisibleRows ?? []
        let total = rowOrder.count
        let first = visible.map(\.row).min() ?? 0
        let last = visible.map(\.row).max() ?? -1
        isUserAtBottom = total == 0 || last >= total - 2
        updateNewMessageIndicator()

        let atEnd = last == total - 1 || !canScroll(down: true)
        if atEnd, let newest = store.messages.last { store.markLastMessageAsRead(newest) }

        let inProgress = store.isInProgress
        if store.hasMorePreviousMessages, isScrolling, !inProgress, total > 0,
           first == 0 || !canScroll(down: false) {
            isPaginatingPrevious = true
            isScrolling = false
            showTopSpinner()
            store.fetchMessages()
        }
        if store.hasMoreNewMessages, isScrolling, !store.isInProgress, total > 0, atEnd {
            isPaginatingNext = true
            isScrolling = false
            bottomSpinner.startAnimating()
            store.fetchNextMessages()
        }
    }

    /// The row crossing the top of what a reader sees — the safe area's edge, which under a
    /// header is lower than the table's own. The same row the SwiftUI toolkit's sticky date reads
    /// (`MessageListContent.swift`, `tracker.visibleTop` = offset + top content inset). Without
    /// the inset the pill named the day of a row hidden behind the header.
    func topRowBelowChrome() -> IndexPath? {
        let edge = tableView.contentOffset.y + tableView.adjustedContentInset.top + 0.5
        return tableView.indexPathsForVisibleRows?.sorted().first {
            tableView.rectForRow(at: $0).maxY > edge
        } ?? tableView.indexPathsForVisibleRows?.min()
    }

    func canScroll(down: Bool) -> Bool {
        let inset = tableView.adjustedContentInset
        if down {
            return tableView.contentOffset.y + tableView.bounds.height - inset.bottom < tableView.contentSize.height - 1
        }
        return tableView.contentOffset.y > -inset.top + 1
    }

    /// Kotlin shows the indicator whenever the user has scrolled and is not at the bottom, the badge
    /// only with a count — which nothing ever raises (`:786-800`; android-bugs.md L206).
    func updateNewMessageIndicator() {
        guard !hideNewMessageIndicator, hasUserScrolled, !isUserAtBottom else {
            if isUserAtBottom { newMessageCount = 0 }
            newMessageIndicator.isHidden = true
            return
        }
        showNewMessageIndicator()
    }

    /// **Override point** — v5 `showNewMessageIndicator()` (`:787-816`).
    @objc open func showNewMessageIndicator() {
        newMessageIndicator.isHidden = false
        newMessageBadge.isHidden = newMessageCount <= 0
        newMessageBadge.text = CometChatStrings.newMessageIndicatorBadge(count: newMessageCount)
        newMessageIndicator.accessibilityLabel = CometChatStrings.newMessageIndicatorAccessibilityLabel(count: newMessageCount)
    }

    // MARK: - Sticky date

    /// Kotlin's `StickyHeaderDecoration`: the top row's day stays pinned while its own separator is
    /// scrolled away. Off with `hideDateSeparator` and in an agent chat (`:1665-1667`).
    func updateStickyDate() {
        guard !hideDateSeparator, !store.isAgentChat, let top = topRowBelowChrome(),
              top.row < rowOrder.count, canScroll(down: false) else {
            stickyDate.isHidden = true
            return
        }
        var index = top.row
        var separator: DateSeparator?
        while index >= 0 {
            if case .dateSeparator(let d)? = rows[rowOrder[index]] { separator = d; break }
            index -= 1
        }
        guard let separator else { stickyDate.isHidden = true; return }
        let ownVisible = index == top.row && tableView.rectForRow(at: IndexPath(row: index, section: 0)).minY
            >= tableView.contentOffset.y + tableView.adjustedContentInset.top
        stickyDate.isHidden = ownVisible
        stickyDate.configure(dateLabel(for: separator), style: style.dateSeparatorStyle, theme: theme)
    }

    // MARK: - Heights

    public func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        guard indexPath.row < rowOrder.count else { return }
        heightCache[rowOrder[indexPath.row]] = cell.bounds.height
    }

    public func tableView(_ tableView: UITableView, estimatedHeightForRowAt indexPath: IndexPath) -> CGFloat {
        guard indexPath.row < rowOrder.count else { return 72 }
        return heightCache[rowOrder[indexPath.row]] ?? 72
    }

    public func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        guard indexPath.row < rowOrder.count, let entry = rows[rowOrder[indexPath.row]] else {
            return UITableView.automaticDimension
        }
        if hideGroupActionMessages, entry.message?.kind.category == "action" { return 0 }
        return UITableView.automaticDimension
    }

    // MARK: - Anchoring

    struct Anchor { let id: String; let offset: CGFloat }

    /// The top visible message row — or, with none, the top visible row — and how far it sits below
    /// the table's top. A message row, because a separator can move when a page lands above: the
    /// day's date separator goes to the top of the day, and holding it would leave the reader at
    /// the page's first row (ENG-58005).
    func topVisibleAnchor() -> Anchor? {
        guard let visible = tableView.indexPathsForVisibleRows?.sorted().filter({ $0.row < rowOrder.count }),
              let top = visible.first(where: { rows[rowOrder[$0.row]]?.message != nil }) ?? visible.first else { return nil }
        let rect = tableView.rectForRow(at: top)
        return Anchor(id: rowOrder[top.row], offset: rect.minY - tableView.contentOffset.y)
    }

    /// Puts the anchor row back where it was. The rows a layout builds at the new offset replace
    /// their estimated heights with measured ones, which moves the anchor row's rect; so the offset
    /// is measured again after each layout until the row stays put, up to four times (as the
    /// SwiftUI toolkit's `correctHold`).
    func restore(_ anchor: Anchor) {
        guard let index = rowOrder.firstIndex(of: anchor.id), index > 0 else { return }
        let indexPath = IndexPath(row: index, section: 0)
        for _ in 0..<4 {
            tableView.layoutIfNeeded()
            let target = tableView.rectForRow(at: indexPath).minY - anchor.offset
            guard abs(tableView.contentOffset.y - target) >= 0.5 else { return }
            tableView.contentOffset.y = target
        }
        tableView.layoutIfNeeded()
    }

    /// The ordinal among message rows of the last visible message row.
    func lastVisibleMessageOrdinal() -> Int {
        guard let last = tableView.indexPathsForVisibleRows?.max(), last.row < rowOrder.count else { return -1 }
        return rowOrder[...last.row].reduce(-1) { $0 + (rows[$1]?.message == nil ? 0 : 1) }
    }

    // MARK: - Scrolling to rows

    /// Kotlin `scrollToLastItem` (`:4755-4770`): the newest row's bottom into view, after layout.
    func scrollToLastItem(animated: Bool = false) {
        guard !rowOrder.isEmpty else { return }
        let indexPath = IndexPath(row: rowOrder.count - 1, section: 0)
        tableView.layoutIfNeeded()
        tableView.scrollToRow(at: indexPath, at: .bottom, animated: animated)
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.rowOrder.isEmpty else { return }
            let path = IndexPath(row: self.rowOrder.count - 1, section: 0)
            self.tableView.scrollToRow(at: path, at: .bottom, animated: false)
            self.handleScroll()
        }
    }

    /// Kotlin `scrollToMessage` (`:4622-4657`): centre the message, then highlight it when asked.
    func scrollToMessage(_ id: MessageID) {
        guard id != 0 else { return }
        isGoToMessagePending = false
        guard let index = rowOrder.firstIndex(where: { rows[$0]?.message?.id == id }) else { return }
        tableView.layoutIfNeeded()
        tableView.scrollToRow(at: IndexPath(row: index, section: 0), at: .middle, animated: false)
        store.clearScrollToMessage()
        if store.highlightScroll {
            store.clearHighlightScroll()
            highlight(id)
        }
        updateNewMessageIndicator()
    }

    /// Kotlin `navigateToMessage` (`:4575-4589`): scroll and highlight when held, else a jump fetch.
    func navigateToMessage(_ id: MessageID) {
        if let index = rowOrder.firstIndex(where: { rows[$0]?.message?.id == id }) {
            tableView.scrollToRow(at: IndexPath(row: index, section: 0), at: .middle, animated: false)
            highlight(id)
        } else {
            isGoToMessagePending = true
            store.goToMessage(id, highlight: true)
        }
    }

    /// The jump highlight — Kotlin's 2 s fade from full strength (`:4672-4750`), in v5's colour.
    func highlight(_ id: MessageID) {
        highlightTask?.cancel()
        highlightedMessageID = id
        let cellFor: () -> CometChatMessageBubble? = { [weak self] in
            guard let self, let index = self.rowOrder.firstIndex(where: { self.rows[$0]?.message?.id == id }) else { return nil }
            return self.tableView.cellForRow(at: IndexPath(row: index, section: 0)) as? CometChatMessageBubble
        }
        cellFor()?.setHighlight(highlightColor)
        highlightTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled, let self else { return }
            UIView.animate(withDuration: 2) { cellFor()?.highlightOverlay.backgroundColor = .clear }
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            self.highlightedMessageID = nil
        }
    }
}
