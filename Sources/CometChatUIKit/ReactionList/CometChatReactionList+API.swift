import UIKit
import CometChatSDK
import CometChatCore

// The fluent surface — v5's names (`CometChatReactionList.swift:435-510` @ 0ae93423b), the View
// toolkit's setters (`KRL:446-740`). Every setter writes its field and re-renders if the view is
// loaded — never the reverse, so no setter forces `viewDidLoad` (traps.md).

extension CometChatReactionList {

    // MARK: Data

    /// The message whose reactions to list. An already-set builder is pointed at it, as v5
    /// (V5RL:441-447).
    @discardableResult
    @objc public func set(message: BaseMessage) -> Self {
        if let reactionRequestBuilder { _ = reactionRequestBuilder.set(messageId: message.id) }
        self.message = message
        return self
    }

    /// The builder each tab's request starts from — v5's singular spelling. Pointed at an
    /// already-set message, as v5 (V5RL:450-456).
    @discardableResult
    @objc public func set(reactionRequestBuilder: ReactionsRequestBuilder) -> Self {
        if let id = message?.id { _ = reactionRequestBuilder.set(messageId: id) }
        self.reactionRequestBuilder = reactionRequestBuilder
        return self
    }

    /// The tab to select once the message is set — honoured, because it is applied after it
    /// (RL-Q03). An emoji that is not a tab leaves All selected.
    @discardableResult
    @objc public func set(defaultReaction: String) -> Self {
        self.defaultReaction = defaultReaction
        return self
    }

    /// Uses `store` instead of the controller's own — Kotlin's `setViewModel`. Set it before the
    /// list is presented.
    @discardableResult
    public func set(store: CometChatReactionListStore) -> Self {
        replaceStore(store)
        return self
    }

    // MARK: Style

    /// The rows' style, winning over ``style``'s row fields — v5's setter; the type is
    /// ``ReactionListItemStyle`` (v5's `ListItemStyle` is not in v6 UIKit).
    @discardableResult
    @objc public func set(listItemStyle: ReactionListItemStyle) -> Self {
        self.listItemStyle = listItemStyle
        reloadData()
        return self
    }

    /// v5's bundle — all seven honoured, `style` and `avatarStyle` included (v5 ignored both,
    /// RL-V3).
    @discardableResult
    @objc public func set(configuration: ReactionListConfiguration?) -> Self {
        guard let configuration else { return self }
        if let builder = configuration.reactionRequestBuilder { set(reactionRequestBuilder: builder) }
        if let avatarStyle = configuration.avatarStyle { self.avatarStyle = avatarStyle }
        if let listItemStyle = configuration.listItemStyle { set(listItemStyle: listItemStyle) }
        if let onTapped = configuration.onTappedToRemoveClicked { set(onClick: onTapped) }
        if let errorStateView = configuration.errorStateView { set(errorStateView: errorStateView) }
        if let loadingStateView = configuration.loadingStateView { set(loadingStateView: loadingStateView) }
        if let style = configuration.style { self.style = style }
        return self
    }

    // MARK: State views and text

    /// Shown instead of the shimmer, from the next loading state on.
    @discardableResult
    @objc public func set(loadingStateView: UIView?) -> Self {
        self.loadingStateView = loadingStateView
        return self
    }

    /// Shown instead of the error text, from the next error on.
    @discardableResult
    @objc public func set(errorStateView: UIView?) -> Self {
        self.errorStateView = errorStateView
        return self
    }

    /// Replaces Android's `cometchat_reaction_list_error`; `nil` restores it.
    @discardableResult
    @objc public func set(errorStateText: String?) -> Self {
        self.errorStateText = errorStateText
        return self
    }

    // MARK: Callbacks

    /// A row was tapped — **additive**: my row is removed and this fires (v5's `onClick`
    /// replaced the removal; Kotlin's does not).
    @discardableResult
    @objc public func set(onClick: ((_ reaction: CometChatSDK.Reaction, _ message: BaseMessage) -> Void)?) -> Self {
        self.onClick = onClick
        return self
    }

    /// The last reaction is gone; dismiss the sheet.
    @discardableResult
    @objc public func set(onEmpty: (() -> Void)?) -> Self {
        self.onEmptyHandler = onEmpty
        return self
    }

    /// A fetch failed.
    @discardableResult
    @objc public func set(onError: ((NSError) -> Void)?) -> Self {
        self.onErrorHandler = onError
        return self
    }

    // MARK: Row slots

    /// Replaces a whole row; the row stays tappable.
    @discardableResult
    @objc public func set(listItemView: ((CometChatSDK.Reaction) -> UIView)?) -> Self {
        self.listItemView = listItemView
        reloadData()
        return self
    }

    /// Replaces the avatar.
    @discardableResult
    @objc public func set(leadingView: ((CometChatSDK.Reaction) -> UIView)?) -> Self {
        self.leadingView = leadingView
        reloadData()
        return self
    }

    /// Replaces "You" or the name.
    @discardableResult
    @objc public func set(titleView: ((CometChatSDK.Reaction) -> UIView)?) -> Self {
        self.titleView = titleView
        reloadData()
        return self
    }

    /// Replaces the line under the name — consulted for every row, mine or not.
    @discardableResult
    @objc public func set(subtitleView: ((CometChatSDK.Reaction) -> UIView)?) -> Self {
        self.subtitleView = subtitleView
        reloadData()
        return self
    }

    /// Replaces the emoji — v5's "tail".
    @discardableResult
    @objc public func set(tailView: ((CometChatSDK.Reaction) -> UIView)?) -> Self {
        self.tailView = tailView
        reloadData()
        return self
    }
}
