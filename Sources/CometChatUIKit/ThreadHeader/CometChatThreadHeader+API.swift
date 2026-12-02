import UIKit
import CometChatSDK
import CometChatCore

// v5's fluent setters (`CometChatThreadedMessageHeader + Properties.swift`), less the dead
// `set(datePattern:)` (TH-V2), plus the View toolkit's margins, store and toggle callback.

extension CometChatThreadHeader {

    // MARK: - Data

    /// The thread's root: the count and the bell re-seed from it; the bubble is rebuilt.
    @discardableResult
    @objc public func set(parentMessage: BaseMessage) -> Self {
        store.setParentMessage(parentMessage)
        setupMessageBubbleView()
        setupThreadCountIndicator()
        updateThreadSubscriptionState()
        return self
    }

    /// The templates the parent is drawn with, replacing any set before — picked by category and type.
    @discardableResult
    @objc public func set(templates: [CometChatMessageTemplate]) -> Self {
        templateMap = [:]
        for template in templates { templateMap[template.kind] = template }
        setupMessageBubbleView()
        return self
    }

    /// One template, added — the last for a kind wins.
    @discardableResult
    @objc public func add(template: CometChatMessageTemplate) -> Self {
        templateMap[template.kind] = template
        setupMessageBubbleView()
        return self
    }

    /// The templates set, one per kind.
    public var templates: [CometChatMessageTemplate] { Array(templateMap.values) }

    // MARK: - Configuration

    @discardableResult
    @objc public func set(maxHeight: CGFloat) -> Self {
        self.maxHeight = maxHeight
        return self
    }

    @discardableResult
    @objc public func set(messageAlignment: MessageListAlignment) -> Self {
        self.messageAlignment = messageAlignment
        return self
    }

    /// The parent's text formatters; they replace the default mentions formatter.
    @discardableResult
    public func set(textFormatters: [any CometChatTextFormatter]) -> Self {
        store.textFormatters = textFormatters
        return self
    }

    /// Extra space around an incoming parent, inside the row's own 16 pt — the View toolkit's
    /// `setLeftBubbleMargin`.
    @discardableResult
    @objc public func set(leftBubbleMargin: UIEdgeInsets) -> Self {
        self.leftBubbleMargin = leftBubbleMargin
        setupMessageBubbleView()
        return self
    }

    /// Extra space around an outgoing parent — the View toolkit's `setRightBubbleMargin`.
    @discardableResult
    @objc public func set(rightBubbleMargin: UIEdgeInsets) -> Self {
        self.rightBubbleMargin = rightBubbleMargin
        setupMessageBubbleView()
        return self
    }

    @discardableResult
    @objc public func set(style: ThreadedMessageHeaderStyle) -> Self {
        self.style = style
        return self
    }

    // MARK: - The count (v5's imperative twins)

    /// Writes the count's text — `singleNewMessageText` for one, else "N Replies". The store's
    /// count is the authority: its next change writes it again.
    @discardableResult
    @objc public func set(count: Int) -> Self {
        self.count = count
        threadCountLabel.text = count == 1 ? singleNewMessageText : ThreadHeaderState(replyCount: count).replyCountText
        return self
    }

    @discardableResult
    @objc public func incrementCount() -> Self {
        set(count: count + 1)
    }

    @discardableResult
    @objc public func reset() -> Self {
        set(count: 0)
    }

    // MARK: - The bell

    @discardableResult
    @objc public func set(hideThreadSubscriptionButton: Bool) -> Self {
        self.hideThreadSubscriptionButton = hideThreadSubscriptionButton
        return self
    }

    /// Called after a toggle the server accepted, with the new state — the View toolkit's
    /// `setOnThreadSubscriptionChange`. Not on a failure or a refused tap.
    @discardableResult
    public func set(onThreadSubscriptionToggle: ((Bool) -> Void)?) -> Self {
        store.onSubscriptionToggle = onThreadSubscriptionToggle
        return self
    }

    // MARK: - Plumbing

    /// The controller the toast and the bubble present from.
    @discardableResult
    @objc public func set(controller: UIViewController?) -> Self {
        self.controller = controller
        return self
    }

    /// Replaces the store — the View toolkit's `setViewModel`. The header's parent, formatters,
    /// reaction flag and toggle callback move to it, and the header observes it instead.
    @discardableResult
    public func set(store newStore: CometChatThreadHeaderStore) -> Self {
        guard newStore !== store else { return self }
        let old = store
        let wasConnected = isConnected
        if wasConnected { disconnect() }
        newStore.toolkit = .uiKit
        if newStore.textFormatters == nil { newStore.textFormatters = old.textFormatters }
        if newStore.onSubscriptionToggle == nil { newStore.onSubscriptionToggle = old.onSubscriptionToggle }
        newStore.hideReaction = hideReactions
        if newStore.parent == nil, let parent = old.parent { newStore.setParentMessage(parent) }
        store = newStore
        observeStore(newStore)
        if wasConnected { connect() }
        render()
        return self
    }
}
