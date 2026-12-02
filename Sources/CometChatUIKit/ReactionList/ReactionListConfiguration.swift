import UIKit
import CometChatSDK

/// v5's `ReactionListConfiguration` (`ReactionListConfiguration.swift:11-65` @ 0ae93423b) — the
/// bundle a host hands the message list for the sheet it opens, and
/// ``CometChatReactionList/set(configuration:)`` takes. All seven are honoured; v5 ignored
/// `style` and `avatarStyle` (RL-V3).
@objc(ReactionListConfiguration)
@MainActor
open class ReactionListConfiguration: NSObject {

    public private(set) var reactionRequestBuilder: ReactionsRequestBuilder?
    public private(set) var avatarStyle: AvatarStyle?
    public private(set) var listItemStyle: ReactionListItemStyle?
    public private(set) var onTappedToRemoveClicked: ((_ messageReaction: CometChatSDK.Reaction, _ messageObject: BaseMessage) -> Void)?
    public private(set) var errorStateView: UIView?
    public private(set) var loadingStateView: UIView?
    public private(set) var style: ReactionListStyle?

    @objc public override init() { super.init() }

    @discardableResult
    @objc public func set(reactionRequestBuilder: ReactionsRequestBuilder?) -> Self {
        self.reactionRequestBuilder = reactionRequestBuilder
        return self
    }

    @discardableResult
    @objc public func set(avatarStyle: AvatarStyle?) -> Self {
        self.avatarStyle = avatarStyle
        return self
    }

    @discardableResult
    @objc public func set(listItemStyle: ReactionListItemStyle?) -> Self {
        self.listItemStyle = listItemStyle
        return self
    }

    /// The row tap — handed to ``CometChatReactionList/set(onClick:)``.
    @discardableResult
    @objc public func set(onTappedToRemoveClicked: ((_ messageReaction: CometChatSDK.Reaction, _ messageObject: BaseMessage) -> Void)?) -> Self {
        self.onTappedToRemoveClicked = onTappedToRemoveClicked
        return self
    }

    @discardableResult
    @objc public func set(errorStateView: UIView?) -> Self {
        self.errorStateView = errorStateView
        return self
    }

    @discardableResult
    @objc public func set(loadingStateView: UIView?) -> Self {
        self.loadingStateView = loadingStateView
        return self
    }

    @discardableResult
    @objc public func set(style: ReactionListStyle?) -> Self {
        self.style = style
        return self
    }
}
