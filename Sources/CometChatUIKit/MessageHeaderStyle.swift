import UIKit

/// The UIKit message header's style — the View toolkit's style class
/// (`CometChatMessageHeaderStyle.kt` on dev-v6) in UIKit's currency.
///
/// Its 24 properties are the View toolkit's XML attributes (surface.md §2.3), and
/// **every one is applied** — stroke, corner radius and the four call-icon
/// properties included — because the View toolkit applies them, unlike Compose.
/// Unset properties fall back to `CometChatUIKitTheme` at render time.
/// `CometChatMessageHeader.style` is the default each new header copies, standing
/// in for the XML style reference.
@objc(CometChatMessageHeaderStyle)
@MainActor
public class MessageHeaderStyle: NSObject {
    // Elements — the back circle, the identity pill and the trailing pill, each on its own
    // (ENG-57382 §4)
    /// Fills every element. Set, it applies on every iOS version and replaces Liquid Glass on
    /// iOS 26; `nil` is glass on iOS 26 and the theme's `background1` on iOS 18–25.
    @objc public var backgroundColor: UIColor?
    /// The colour of each element's outline. `nil` is the theme's `strokeLight`.
    @objc public var borderColor: UIColor?
    /// The width of each element's outline. Unset, the opaque elements keep their one-pixel
    /// edge (none on glass); set, it is that width on every element, glass included — `0` is
    /// no border.
    @objc public var borderWidth: CGFloat = 0 { didSet { isBorderWidthSet = true } }
    /// Whether `borderWidth` was set, so its `0` can mean "no border" while unset keeps the
    /// hairline — the composer's set-tracking (ENG-57383).
    var isBorderWidthSet = false
    /// Each element's corner radius. Negative means unset: fully round, a circle or a capsule.
    /// `0` is square; a positive value is that radius.
    @objc public var cornerRadius: CGFloat = -1
    // Text
    @objc public var titleTextColor: UIColor?
    @objc public var titleTextFont: UIFont?
    @objc public var subtitleTextColor: UIColor?
    @objc public var subtitleTextFont: UIFont?
    @objc public var typingIndicatorTextColor: UIColor?
    @objc public var typingIndicatorTextFont: UIFont?
    // Controls
    @objc public var backIcon: UIImage?
    @objc public var backIconTint: UIColor?
    @objc public var menuIcon: UIImage?
    @objc public var menuIconTint: UIColor?
    @objc public var newChatIcon: UIImage?
    @objc public var newChatIconTint: UIColor?
    @objc public var chatHistoryIcon: UIImage?
    @objc public var chatHistoryIconTint: UIColor?
    @objc public var videoCallIcon: UIImage?
    @objc public var videoCallIconTint: UIColor?
    @objc public var voiceCallIcon: UIImage?
    @objc public var voiceCallIconTint: UIColor?
    // Nested
    @objc public var avatarStyle = AvatarStyle()
    /// The group badge's look — the header shows no presence dot (plan D1).
    @objc public var statusIndicatorStyle = StatusIndicatorStyle()

    @objc public required override init() { super.init() }

    /// An independent copy — each header starts from the static default without
    /// sharing it.
    func makeCopy() -> Self {
        let c = Self()
        c.backgroundColor = backgroundColor; c.borderColor = borderColor
        c.borderWidth = borderWidth; c.cornerRadius = cornerRadius
        c.titleTextColor = titleTextColor; c.titleTextFont = titleTextFont
        c.subtitleTextColor = subtitleTextColor; c.subtitleTextFont = subtitleTextFont
        c.typingIndicatorTextColor = typingIndicatorTextColor
        c.typingIndicatorTextFont = typingIndicatorTextFont
        c.backIcon = backIcon; c.backIconTint = backIconTint
        c.menuIcon = menuIcon; c.menuIconTint = menuIconTint
        c.newChatIcon = newChatIcon; c.newChatIconTint = newChatIconTint
        c.chatHistoryIcon = chatHistoryIcon; c.chatHistoryIconTint = chatHistoryIconTint
        c.videoCallIcon = videoCallIcon; c.videoCallIconTint = videoCallIconTint
        c.voiceCallIcon = voiceCallIcon; c.voiceCallIconTint = voiceCallIconTint
        c.avatarStyle = avatarStyle.makeCopy()
        c.statusIndicatorStyle = statusIndicatorStyle.makeCopy()
        c.isBorderWidthSet = isBorderWidthSet   // after the copy's own `borderWidth` didSet
        return c
    }
}

/// An avatar's look, for UIKit components. Unset values follow the theme.
@objc(CometChatAvatarStyle)
@MainActor
public class AvatarStyle: NSObject {
    @objc public var size: CGFloat = 0
    @objc public var backgroundColor: UIColor?
    @objc public var textColor: UIColor?
    @objc public var textFont: UIFont?
    /// v5's `AvatarStyle.borderWidth`. Drawn by ``CometChatAvatar``.
    @objc public var borderWidth: CGFloat = 0
    /// v5's `AvatarStyle.borderColor`; clear when unset. Drawn by ``CometChatAvatar``.
    @objc public var borderColor: UIColor?
    /// A negative value is a circle, v5's default. Drawn by ``CometChatAvatar``.
    @objc public var cornerRadius: CGFloat = -1

    @objc public required override init() { super.init() }

    /// An independent copy — each header starts from the static default without
    /// sharing it.
    func makeCopy() -> Self {
        let c = Self()
        c.size = size; c.backgroundColor = backgroundColor
        c.textColor = textColor; c.textFont = textFont
        c.borderWidth = borderWidth; c.borderColor = borderColor; c.cornerRadius = cornerRadius
        return c
    }
}

/// The 13pt disc on the avatar. The header uses it only for a group's private or
/// password badge.
@objc(CometChatStatusIndicatorStyle)
@MainActor
public class StatusIndicatorStyle: NSObject {
    @objc public var size: CGFloat = 0
    @objc public var borderWidth: CGFloat = -1
    @objc public var borderColor: UIColor?
    @objc public var privateGroupColor: UIColor?
    @objc public var protectedGroupColor: UIColor?
    @objc public var privateGroupIcon: UIImage?
    @objc public var protectedGroupIcon: UIImage?
    /// The presence dot's fill — v5's `StatusIndicatorStyle.backgroundColor` (`successColor` by
    /// default). Read by the users list; a group badge takes its own two colours above.
    @objc public var backgroundColor: UIColor?

    @objc public required override init() { super.init() }

    /// An independent copy — each header starts from the static default without
    /// sharing it.
    func makeCopy() -> Self {
        let c = Self()
        c.size = size; c.borderWidth = borderWidth; c.borderColor = borderColor
        c.privateGroupColor = privateGroupColor; c.protectedGroupColor = protectedGroupColor
        c.privateGroupIcon = privateGroupIcon; c.protectedGroupIcon = protectedGroupIcon
        c.backgroundColor = backgroundColor
        return c
    }
}
