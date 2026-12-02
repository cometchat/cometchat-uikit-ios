import UIKit
import CometChatSDK
import CometChatCore

/// A row action, in the shape the other v6 lists use (`CometChatConversationOption`): one list
/// feeds both v5's trailing swipe and the long-press menu (plan D5). Android's `MenuItem`
/// (`CometChatPopupMenu.MenuItem`), with `onClick` handed the row's SDK message.
@objc(CometChatAIAssistantChatHistoryOption)
open class CometChatAIAssistantChatHistoryOption: NSObject {

    /// The built-in Delete's id (`UIKitConstants.ConversationOption.DELETE`), so an app can find it
    /// in `options` and replace it.
    @objc public static let deleteID = "delete"

    @objc public var id: String
    @objc public var title: String?
    @objc public var icon: UIImage?
    @objc public var titleColor: UIColor?
    @objc public var titleFont: UIFont?
    @objc public var iconTint: UIColor?
    /// The swipe action's fill.
    @objc public var backgroundColor: UIColor?
    /// A destructive swipe action and menu item.
    @objc public var isDestructive: Bool
    /// What the option does. `nil` on the built-in Delete, which confirms first.
    @objc public var onClick: ((BaseMessage, IndexPath) -> Void)?

    @objc public init(id: String,
                      title: String? = nil,
                      icon: UIImage? = nil,
                      titleColor: UIColor? = nil,
                      titleFont: UIFont? = nil,
                      iconTint: UIColor? = nil,
                      backgroundColor: UIColor? = nil,
                      isDestructive: Bool = false,
                      onClick: ((BaseMessage, IndexPath) -> Void)? = nil) {
        self.id = id
        self.title = title
        self.icon = icon
        self.titleColor = titleColor
        self.titleFont = titleFont
        self.iconTint = iconTint
        self.backgroundColor = backgroundColor
        self.isDestructive = isDestructive
        self.onClick = onClick
    }
}
