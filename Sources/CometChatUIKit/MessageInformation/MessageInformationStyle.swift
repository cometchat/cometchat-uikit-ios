import UIKit
import CometChatCore

/// The message-information screen's style — v5's `MessageInformationStyle`
/// (`Components/Message Information/MessageInformationStyle.swift:4-50` on master-v5), all 32 fields,
/// as the `@objc` class every v6 UIKit style is. Unset (`nil`) colours and fonts follow
/// `CometChatUIKitTheme` at render time, so one style serves light and dark; v5's
/// `CometChatCornerStyle` radii are `CGFloat`s.
///
/// `CometChatMessageInformation.style` is the default each new screen copies.
///
/// **Inert, as in v5:** `largeTitleColor` / `largeTitleFont` (large titles are off),
/// `navigationBarItemsTintColor` (the bar has no items), `tableViewSeparator` (no separators), and
/// the five `listItemSelect…` fields (rows are not selectable). The two state-text pairs style
/// only a label a host installs (`MessageInformationConfiguration.set(emptyStateText:)` /
/// `set(errorStateText:)`): empty and error draw nothing by default (MI-D1).
@objc(MessageInformationStyle)
@MainActor
public class MessageInformationStyle: NSObject {
    // The navigation bar — unset leaves the system bar (glass on 26, v5's opaque bar below).
    @objc public var titleColor: UIColor?
    @objc public var titleFont: UIFont?
    /// Inert — large titles are off (v5 `prefersLargeTitles = false`).
    @objc public var largeTitleColor: UIColor?
    /// Inert, as in v5.
    @objc public var largeTitleFont: UIFont?
    @objc public var navigationBarTintColor: UIColor?
    /// Inert — the bar has no items (MI-D10).
    @objc public var navigationBarItemsTintColor: UIColor?
    /// Inert — the receipts table has no separators (v5 `MessageInformationStyle.swift:12-13`).
    @objc public var tableViewSeparator: UIColor?

    // The rows — v5's `ListItemStyle`.
    /// A group row's name and the one-to-one titles. Default `textPrimary` (v5 `.label`).
    @objc public var listItemTitleTextColor: UIColor?
    /// Default `heading4Medium` (v5's 17 pt system font).
    @objc public var listItemTitleFont: UIFont?
    /// Every "Read" / "Delivered" line and date. Default `textSecondary`.
    @objc public var listItemSubTitleTextColor: UIColor?
    /// Default `bodyRegular`.
    @objc public var listItemSubTitleFont: UIFont?
    @objc public var listItemBackground: UIColor?
    @objc public var listItemBorderWidth: CGFloat = 0
    @objc public var listItemBorderColor: UIColor?
    @objc public var listItemCornerRadius: CGFloat = 0
    /// Inert — rows are not selectable (v5 `:25-33`).
    @objc public var listItemSelectionImageTint: UIColor?
    /// Inert.
    @objc public var listItemSelectedBackground: UIColor?
    /// Inert.
    @objc public var listItemDeSelectedImageTint: UIColor?
    /// Inert.
    @objc public var listItemSelectedImage: UIImage?
    /// Inert.
    @objc public var listItemDeSelectedImage: UIImage?

    // The screen.
    /// The sheet's corner — `sheetPresentationController.preferredCornerRadius` when above 0.
    @objc public var cornerRadius: CGFloat = 0
    @objc public var borderWidth: CGFloat = 0
    @objc public var borderColor: UIColor?
    /// Default `background1`.
    @objc public var backgroundColor: UIColor?

    // The bubble container.
    /// Default `background2`.
    @objc public var bubbleContainerBackgroundColor: UIColor?
    @objc public var bubbleContainerBorderWidth: CGFloat = 0
    @objc public var bubbleContainerBorderColor: UIColor?
    @objc public var bubbleContainerCornerRadius: CGFloat = 0

    // The state texts — a host-installed label only.
    @objc public var errorStateTextColor: UIColor?
    @objc public var errorStateTextFont: UIFont?
    @objc public var emptyStateTextColor: UIColor?
    @objc public var emptyStateTextFont: UIFont?

    @objc public required override init() { super.init() }

    /// An independent copy — each screen starts from the static default without sharing it.
    @objc public func copyStyle() -> MessageInformationStyle {
        let c = MessageInformationStyle()
        c.titleColor = titleColor; c.titleFont = titleFont
        c.largeTitleColor = largeTitleColor; c.largeTitleFont = largeTitleFont
        c.navigationBarTintColor = navigationBarTintColor
        c.navigationBarItemsTintColor = navigationBarItemsTintColor
        c.tableViewSeparator = tableViewSeparator
        c.listItemTitleTextColor = listItemTitleTextColor; c.listItemTitleFont = listItemTitleFont
        c.listItemSubTitleTextColor = listItemSubTitleTextColor; c.listItemSubTitleFont = listItemSubTitleFont
        c.listItemBackground = listItemBackground
        c.listItemBorderWidth = listItemBorderWidth; c.listItemBorderColor = listItemBorderColor
        c.listItemCornerRadius = listItemCornerRadius
        c.listItemSelectionImageTint = listItemSelectionImageTint
        c.listItemSelectedBackground = listItemSelectedBackground
        c.listItemDeSelectedImageTint = listItemDeSelectedImageTint
        c.listItemSelectedImage = listItemSelectedImage; c.listItemDeSelectedImage = listItemDeSelectedImage
        c.cornerRadius = cornerRadius; c.borderWidth = borderWidth; c.borderColor = borderColor
        c.backgroundColor = backgroundColor
        c.bubbleContainerBackgroundColor = bubbleContainerBackgroundColor
        c.bubbleContainerBorderWidth = bubbleContainerBorderWidth
        c.bubbleContainerBorderColor = bubbleContainerBorderColor
        c.bubbleContainerCornerRadius = bubbleContainerCornerRadius
        c.errorStateTextColor = errorStateTextColor; c.errorStateTextFont = errorStateTextFont
        c.emptyStateTextColor = emptyStateTextColor; c.emptyStateTextFont = emptyStateTextFont
        return c
    }
}

/// A receipt tick's images and tints — v5's `ReceiptStyle`
/// (`Shared/Views/Receipt/ReceiptStyle.swift` on master-v5). The images default to the Kit's
/// receipt art; an unset tint follows the theme — `iconTintSecondary` for wait, sent and
/// delivered, `messageRead` for read (message information's screen default is `info`, as v5's).
/// The error image draws in its own colours.
public struct ReceiptStyle {
    public var waitImage: UIImage = CometChatAsset.messagesWait.uiImage
    public var sentImage: UIImage = CometChatAsset.messagesSent.uiImage
    public var deliveredImage: UIImage = CometChatAsset.messagesDelivered.uiImage
    public var readImage: UIImage = CometChatAsset.messagesRead.uiImage
    public var errorImage: UIImage = CometChatAsset.messagesError.uiImage
    public var waitImageTintColor: UIColor?
    public var sentImageTintColor: UIColor?
    public var deliveredImageTintColor: UIColor?
    public var readImageTintColor: UIColor?
    public var errorImageTintColor: UIColor?

    public init() {}
}

/// v5's geometry (`CometChatMessageInformation.swift`, `CometChatListItem.swift` on master-v5) — the
/// pure layer's numbers, restated: the toolkits never import each other.
enum MessageInformationMetrics {
    /// The bubble container's inset on every side — `Padding.p5`.
    static let bubbleInset: CGFloat = 20
    /// A row's top and bottom margin — `Spacing.s3`.
    static let rowVertical: CGFloat = 12
    /// A row's leading and trailing margin — `Spacing.s4`.
    static let rowHorizontal: CGFloat = 16
    static let avatarSize: CGFloat = 40
    static let avatarGap: CGFloat = 12
    static let titleGap: CGFloat = 5
    /// The one-to-one tick, an `NSTextAttachment` at y −2.3.
    static let tickSize: CGFloat = 16
    /// The Kotlin toolkit's thirty loading rows.
    static let shimmerRows = 30
}
