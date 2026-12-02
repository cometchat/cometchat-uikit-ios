import UIKit
import CometChatSDK
import CometChatCore

// The fluent surface — v5's `CometChatAIAssistanceChatHistory + Properties` (V5P), then the
// Kotlin View toolkit's setters v5 lacks under their own names. Every setter writes its field
// first and only then touches the view (traps.md: a setter that touches `self.view` forces
// `viewDidLoad`).

extension CometChatAIAssistantChatHistory {

    /// v5's (V5P `:14`): the agent. `parentMessage` and `withParent` are accepted so a v5 call
    /// compiles and **not applied** — Android scopes the history to top-level conversations only
    /// (`hideReplies(true)`, VM `:258`), which a parent scope contradicts.
    @discardableResult
    @objc public func set(user: CometChatSDK.User, parentMessage: BaseMessage? = nil, withParent: Bool = false) -> Self {
        self.user = user
        return self
    }

    /// v5's (V5P `:21`): a group scope — built, **not fetched** (H1). `parentMessage` as above.
    @discardableResult
    @objc public func set(group: CometChatSDK.Group, parentMessage: BaseMessage? = nil) -> Self {
        self.group = group
        return self
    }

    /// v5's (V5P `:34`): the builder the request is made from; the agent's uid still applies. Set it
    /// before the agent — the request is built once (H2).
    @discardableResult
    @objc public func set(messagesRequestBuilder: MessagesRequest.MessageRequestBuilder) -> Self {
        viewModel.setMessagesRequestBuilder(messagesRequestBuilder)
        return self
    }

    /// v5's (V5P `:29`): the close item. Unset, the screen dismisses.
    @discardableResult
    @objc public func set(onClose: @escaping () -> Void) -> Self {
        onCloseHandler = onClose
        return self
    }

    /// v5's: a row was tapped.
    @discardableResult
    @objc public func set(onMessageClicked: @escaping (BaseMessage) -> Void) -> Self {
        self.onMessageClicked = onMessageClicked
        return self
    }

    /// Kotlin's `setOnNewChatClickListener` — every tap, agent or not.
    @discardableResult
    @objc public func set(onNewChatClick: @escaping () -> Void) -> Self {
        onNewChatHandler = onNewChatClick
        return self
    }

    /// Kotlin's `setOnItemLongClickListener`: set, it **replaces** the menu and the swipe (H11).
    @discardableResult
    @objc public func set(onItemLongClick: @escaping (BaseMessage) -> Void) -> Self {
        onItemLongClickHandler = onItemLongClick
        if isViewLoaded { longPress.isEnabled = true }
        return self
    }

    /// Kotlin's `options`: replaces the option list, swipe and menu alike.
    @discardableResult
    public func set(options: @escaping (BaseMessage) -> [CometChatAIAssistantChatHistoryOption]) -> Self {
        optionsProvider = options
        return self
    }

    /// Kotlin's `addOptions`: appended after Delete.
    @discardableResult
    public func set(addOptions: @escaping (BaseMessage) -> [CometChatAIAssistantChatHistoryOption]) -> Self {
        addOptionsProvider = addOptions
        return self
    }

    /// v5's (V5P `:41`): a page failed, as v5's exception type.
    @discardableResult
    @objc public func set(onError: @escaping (CometChatException) -> Void) -> Self {
        onErrorHandler = onError
        return self
    }

    /// v5's (V5P `:47`): the rows once loaded — `[]` on an empty load.
    @discardableResult
    @objc public func set(onLoad: @escaping ([BaseMessage]) -> Void) -> Self {
        onLoadHandler = onLoad
        return self
    }

    /// v5's (V5P `:53`).
    @discardableResult
    @objc public func set(onEmpty: @escaping () -> Void) -> Self {
        onEmptyHandler = onEmpty
        return self
    }

    /// v5's style setter.
    @discardableResult
    @objc public func set(style: AiAssistantChatHistoryStyle) -> Self {
        self.style = style
        if isViewLoaded { setupStyle() }
        return self
    }

    /// Kotlin's `setEmptyStateVisibility` / `setErrorStateVisibility`, as flags.
    @discardableResult
    @objc public func set(hideEmptyState: Bool) -> Self {
        self.hideEmptyState = hideEmptyState
        return self
    }

    @discardableResult
    @objc public func set(hideErrorState: Bool) -> Self {
        self.hideErrorState = hideErrorState
        return self
    }

    /// v5's `hideDateSeparator`.
    @discardableResult
    @objc public func set(hideDateSeparator: Bool) -> Self {
        self.hideDateSeparator = hideDateSeparator
        return self
    }
}
