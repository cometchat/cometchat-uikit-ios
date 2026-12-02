import UIKit

/// One call button's style — the View toolkit's `CallButtonItemStyle`
/// (`callbuttons/style/CometChatCallButtonsStyle.kt` on dev-v6) in UIKit's currency.
/// Unset values follow the theme; `0` sizes mean "the default", as Android's do.
@objc(CometChatCallButtonStyle)
@MainActor
public class CallButtonItemStyle: NSObject {
    @objc public var icon: UIImage?
    @objc public var iconTint: UIColor?
    /// `0` draws v5's glyph at its natural size.
    @objc public var iconSize: CGFloat = 0
    @objc public var textColor: UIColor?
    /// The View toolkit's `textAppearance`.
    @objc public var textFont: UIFont?
    @objc public var backgroundColor: UIColor?
    @objc public var cornerRadius: CGFloat = 0
    @objc public var strokeWidth: CGFloat = 0
    @objc public var strokeColor: UIColor?
    @objc public var buttonPadding: CGFloat = 0

    @objc public required override init() { super.init() }

    func makeCopy() -> Self {
        let c = Self()
        c.icon = icon; c.iconTint = iconTint; c.iconSize = iconSize
        c.textColor = textColor; c.textFont = textFont; c.backgroundColor = backgroundColor
        c.cornerRadius = cornerRadius; c.strokeWidth = strokeWidth; c.strokeColor = strokeColor
        c.buttonPadding = buttonPadding
        return c
    }
}

/// The call buttons' style — the View toolkit's `CallButtonStyle`: one
/// `CallButtonItemStyle` per button and the gap between them.
@objc(CometChatCallButtonsStyle)
@MainActor
public class CallButtonStyle: NSObject {
    @objc public var voiceCallButtonStyle = CallButtonItemStyle()
    @objc public var videoCallButtonStyle = CallButtonItemStyle()
    /// `0` is v5's 8pt.
    @objc public var marginBetweenButtons: CGFloat = 0

    @objc public required override init() { super.init() }

    func makeCopy() -> Self {
        let c = Self()
        c.voiceCallButtonStyle = voiceCallButtonStyle.makeCopy()
        c.videoCallButtonStyle = videoCallButtonStyle.makeCopy()
        c.marginBetweenButtons = marginBetweenButtons
        return c
    }
}
