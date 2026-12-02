import UIKit
import CometChatSDK
import CometChatCore

/// A row action on the members list, in v5's shape (`CometChatGroupMemberOption`).
///
/// `set(options:)` **replaces** the three stock actions and `add(options:)`; `add(options:)`
/// follows the stock ones (K:659–684). Either list is drawn in two places from the one array:
/// as trailing swipe actions, where v5 put them, and as the long-press menu, where the Kotlin
/// View toolkit puts them (plan D5).
@objc(CometChatGroupMemberOption)
open class CometChatGroupMemberOption: NSObject {
    @objc public var id: String?
    @objc public var title: String?
    @objc public var icon: UIImage?
    @objc public var titleColor: UIColor?
    @objc public var titleFont: UIFont?
    @objc public var backgroundColor: UIColor?
    /// v5's five-argument handler: the member, the group, the row's section, this option and
    /// the list's controller.
    public var onClick: ((_ groupMember: CometChatSDK.GroupMember?, _ group: CometChatSDK.Group?, _ section: Int,
                          _ option: CometChatGroupMemberOption, _ controller: UIViewController?) -> Void)?

    public init(id: String?, title: String?, icon: UIImage?, backgroundColor: UIColor?,
                onClick: ((_ groupMember: CometChatSDK.GroupMember?, _ group: CometChatSDK.Group?, _ section: Int,
                           _ option: CometChatGroupMemberOption, _ controller: UIViewController?) -> Void)?) {
        self.id = id; self.title = title; self.icon = icon
        self.backgroundColor = backgroundColor; self.onClick = onClick
        super.init()
    }

    /// Objective-C's initialiser; set `onClickHandler` afterwards.
    @objc public convenience init(id: String?, title: String?, icon: UIImage?, backgroundColor: UIColor?) {
        self.init(id: id, title: title, icon: icon, backgroundColor: backgroundColor, onClick: nil)
    }

    /// `onClick` for Objective-C, which cannot spell a five-argument Swift closure type with
    /// labels: the member and the group.
    @objc public var onClickHandler: ((CometChatSDK.GroupMember?, CometChatSDK.Group?) -> Void)? {
        didSet {
            guard let handler = onClickHandler else { return }
            onClick = { member, group, _, _, _ in handler(member, group) }
        }
    }
}
