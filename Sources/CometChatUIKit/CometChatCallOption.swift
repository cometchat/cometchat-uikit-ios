import UIKit
import CometChatCore

/// A row action on the call log, in v5's shape (`CometChatCallOption`).
///
/// `set(options:)` and `add(options:)` both take these, and both lists are drawn in two places
/// from the one array, as on the groups list: trailing swipe actions, where v5 put them, and the
/// long-press menu (ledger CA54). Neither appears on a row that has no options. The call log has
/// none of its own.
///
/// v5's `onClick` received a `BaseMessage?` that was always `nil`; this one receives the row's
/// log. `ChatCallLog` is a Swift value, so `onClick` is Swift-only — the rest is `@objc`.
@objc(CometChatCallOption)
open class CometChatCallOption: NSObject {
    @objc public var id: String
    @objc public var title: String?
    @objc public var icon: UIImage?
    @objc public var titleColor: UIColor?
    @objc public var titleFont: UIFont?
    @objc public var iconTint: UIColor?
    @objc public var backgroundColor: UIColor?
    /// A red swipe action and a destructive menu item.
    @objc public var isDestructive: Bool
    public var onClick: ((ChatCallLog, IndexPath) -> Void)?

    @objc public init(id: String, title: String? = nil, icon: UIImage? = nil,
                      titleColor: UIColor? = nil, titleFont: UIFont? = nil, iconTint: UIColor? = nil,
                      backgroundColor: UIColor? = nil, isDestructive: Bool = false) {
        self.id = id; self.title = title; self.icon = icon
        self.titleColor = titleColor; self.titleFont = titleFont; self.iconTint = iconTint
        self.backgroundColor = backgroundColor; self.isDestructive = isDestructive
        super.init()
    }

    public convenience init(id: String, title: String? = nil, icon: UIImage? = nil,
                            titleColor: UIColor? = nil, titleFont: UIFont? = nil, iconTint: UIColor? = nil,
                            backgroundColor: UIColor? = nil, isDestructive: Bool = false,
                            onClick: ((ChatCallLog, IndexPath) -> Void)?) {
        self.init(id: id, title: title, icon: icon, titleColor: titleColor, titleFont: titleFont,
                  iconTint: iconTint, backgroundColor: backgroundColor, isDestructive: isDestructive)
        self.onClick = onClick
    }

    public override func isEqual(_ object: Any?) -> Bool {
        (object as? CometChatCallOption)?.id == id
    }

    public override var hash: Int { id.hashValue }
}
