import UIKit
import CometChatSDK
import CometChatCore

/// A row action on the users list, in v5's shape (`CometChatUserOption`).
///
/// `set(options:)` and `add(options:)` both take these, and the list draws them in two places
/// from the one array: as trailing swipe actions, which is where v5 put them, and as the
/// long-press menu, which is where the Kotlin View toolkit puts them (K:424–428). The users
/// list has no options of its own.
@objc(CometChatUserOption)
open class CometChatUserOption: NSObject {
    @objc public var id: String
    @objc public var title: String?
    @objc public var icon: UIImage?
    @objc public var titleColor: UIColor?
    @objc public var titleFont: UIFont?
    @objc public var iconTint: UIColor?
    @objc public var backgroundColor: UIColor?
    /// A red swipe action and a destructive menu item.
    @objc public var isDestructive: Bool
    /// What a tap on the action does, with the row's user and index path.
    @objc public var onClick: ((CometChatSDK.User?, IndexPath) -> Void)?

    /// v5's callback: the user, the row, the option and the list. Kept so a v5 option compiles;
    /// v5 passed the *section* where it meant the row, which this does not copy.
    private var v5OnClick: ((CometChatSDK.User?, Int, CometChatUserOption, UIViewController?) -> Void)?

    @objc public init(id: String, title: String? = nil, icon: UIImage? = nil,
                      titleColor: UIColor? = nil, titleFont: UIFont? = nil, iconTint: UIColor? = nil,
                      backgroundColor: UIColor? = nil, isDestructive: Bool = false,
                      onClick: ((CometChatSDK.User?, IndexPath) -> Void)? = nil) {
        self.id = id; self.title = title; self.icon = icon
        self.titleColor = titleColor; self.titleFont = titleFont; self.iconTint = iconTint
        self.backgroundColor = backgroundColor; self.isDestructive = isDestructive
        self.onClick = onClick
        super.init()
    }

    /// v5's initialiser (`CometChatGroupMemberOption.swift`:20–26). The id, title and icon are set
    /// afterwards, as v5's `CometChatOption` has them.
    public convenience init(titleColor: UIColor?, titleFont: UIFont?, iconTint: UIColor?,
                            backgroundColor: UIColor?,
                            onClick: ((CometChatSDK.User?, Int, CometChatUserOption, UIViewController?) -> Void)?) {
        self.init(id: UUID().uuidString, titleColor: titleColor, titleFont: titleFont,
                  iconTint: iconTint, backgroundColor: backgroundColor)
        self.v5OnClick = onClick
    }

    /// Runs the action for the row at `indexPath` of `list`.
    func perform(for user: CometChatSDK.User?, at indexPath: IndexPath, in list: UIViewController?) {
        onClick?(user, indexPath)
        v5OnClick?(user, indexPath.row, self, list)
    }

    public override func isEqual(_ object: Any?) -> Bool {
        (object as? CometChatUserOption)?.id == id
    }

    public override var hash: Int { id.hashValue }
}
