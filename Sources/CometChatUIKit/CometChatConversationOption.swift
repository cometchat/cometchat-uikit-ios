import UIKit
import CometChatSDK
import CometChatCore

/// A row action, in v5's shape (plan D7, G14).
///
/// v5's `set(options:)` / `add(options:)` took `[CometChatConversationOption]` and rendered
/// them as **trailing swipe actions** (`CometChatConversations.swift:551–603`); v6 took
/// `[UIAction]` and put them in a context menu only, so a v5 app's options did not compile and,
/// once they did, appeared somewhere else. Both affordances now draw from this one list:
/// the swipe and the long-press menu show the same items, as plan D7 asks.
///
/// `id`, `title` and `icon` are v5's three fields on `CometChatOption`; the rest are the ones
/// v5 added on the conversation subclass. `onClick` receives the SDK's `Conversation`, which is
/// what a v5 handler is written against.
@objc(CometChatConversationOption)
open class CometChatConversationOption: NSObject {

    /// v5's ids for the two built-ins, so an app can find them in `options` and replace one.
    @objc public static let deleteID = "delete"
    @objc public static let pinID = "pin"
    @objc public static let unpinID = "unpin"

    @objc public var id: String
    @objc public var title: String?
    @objc public var icon: UIImage?
    @objc public var titleColor: UIColor?
    @objc public var titleFont: UIFont?
    @objc public var iconTint: UIColor?
    @objc public var backgroundColor: UIColor?
    /// Marks the action destructive: a red swipe action and a destructive menu item.
    @objc public var isDestructive: Bool
    @objc public var onClick: ((CometChatSDK.Conversation?, IndexPath) -> Void)?

    @objc public init(id: String,
                      title: String? = nil,
                      icon: UIImage? = nil,
                      titleColor: UIColor? = nil,
                      titleFont: UIFont? = nil,
                      iconTint: UIColor? = nil,
                      backgroundColor: UIColor? = nil,
                      isDestructive: Bool = false,
                      onClick: ((CometChatSDK.Conversation?, IndexPath) -> Void)? = nil) {
        self.id = id
        self.title = title
        self.icon = icon
        self.titleColor = titleColor
        self.titleFont = titleFont
        self.iconTint = iconTint
        self.backgroundColor = backgroundColor
        self.isDestructive = isDestructive
        self.onClick = onClick
        super.init()
    }

    public override func isEqual(_ object: Any?) -> Bool {
        (object as? CometChatConversationOption)?.id == id
    }

    public override var hash: Int { id.hashValue }
}
