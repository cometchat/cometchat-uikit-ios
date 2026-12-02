import UIKit
import CometChatCore

/// The scope sheet's style — **v5's `ScopeChangeStyle`, name for name**, all 22 properties,
/// `cancelButonTintColor`'s spelling included. Each is optional and falls back to v5's
/// default, resolved from the theme when the sheet draws.
@objc(CometChatScopeChangeStyle)
public class ScopeChangeStyle: NSObject {
    @objc public var backgroundColor: UIColor?
    @objc public var borderColor: UIColor?
    @objc public var borderWidth: CGFloat = 0
    @objc public var cornerRadius: CGFloat = 0

    @objc public var changeImage: UIImage?
    @objc public var changeImageTintColor: UIColor?

    @objc public var titleTextColor: UIColor?
    @objc public var titleFont: UIFont?
    @objc public var subtitleTextColor: UIColor?
    @objc public var subtitleFont: UIFont?

    /// Save's fill.
    @objc public var saveButtonTintColor: UIColor?
    /// Cancel's fill. v5's spelling.
    @objc public var cancelButonTintColor: UIColor?

    @objc public var optionContainerBorderColor: UIColor?
    @objc public var optionContainerBorderWidth: CGFloat = 1
    @objc public var optionsContainerCornerRadius: CGFloat = 8
    @objc public var selectedOptionBackgroundColor: UIColor?
    @objc public var optionBackgroundColor: UIColor?
    @objc public var optionTextColor: UIColor?
    @objc public var selectedOptionTextColor: UIColor?
    @objc public var optionFont: UIFont?
    @objc public var selectedOptionImage: UIImage?
    @objc public var optionImage: UIImage?

    @objc public override init() { super.init() }

    @objc public func copied() -> ScopeChangeStyle {
        let copy = ScopeChangeStyle()
        var count: UInt32 = 0
        guard let properties = class_copyPropertyList(ScopeChangeStyle.self, &count) else { return copy }
        defer { free(properties) }
        for i in 0..<Int(count) {
            let name = String(cString: property_getName(properties[i]))
            copy.setValue(value(forKey: name), forKey: name)
        }
        return copy
    }
}
