import UIKit
import CometChatSDK
import CometChatCore

/// A row action on the groups list, in v5's shape (`CometChatGroupOption`).
///
/// `set(options:)` and `add(options:)` both take these, and both lists are drawn in two
/// places from the one array: as trailing swipe actions, which is where v5 put them, and as
/// the long-press menu, which is where the Kotlin View toolkit puts them (groups plan D5).
/// The groups list has no options of its own.
@objc(CometChatGroupOption)
open class CometChatGroupOption: NSObject {
    @objc public var id: String
    @objc public var title: String?
    @objc public var icon: UIImage?
    @objc public var titleColor: UIColor?
    @objc public var titleFont: UIFont?
    @objc public var iconTint: UIColor?
    @objc public var backgroundColor: UIColor?
    /// A red swipe action and a destructive menu item.
    @objc public var isDestructive: Bool
    @objc public var onClick: ((CometChatSDK.Group?, IndexPath) -> Void)?

    @objc public init(id: String, title: String? = nil, icon: UIImage? = nil,
                      titleColor: UIColor? = nil, titleFont: UIFont? = nil, iconTint: UIColor? = nil,
                      backgroundColor: UIColor? = nil, isDestructive: Bool = false,
                      onClick: ((CometChatSDK.Group?, IndexPath) -> Void)? = nil) {
        self.id = id; self.title = title; self.icon = icon
        self.titleColor = titleColor; self.titleFont = titleFont; self.iconTint = iconTint
        self.backgroundColor = backgroundColor; self.isDestructive = isDestructive
        self.onClick = onClick
        super.init()
    }

    public override func isEqual(_ object: Any?) -> Bool {
        (object as? CometChatGroupOption)?.id == id
    }

    public override var hash: Int { id.hashValue }
}
