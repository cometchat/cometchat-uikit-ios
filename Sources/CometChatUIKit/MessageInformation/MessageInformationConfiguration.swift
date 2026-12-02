import UIKit
import CometChatSDK
import CometChatCore

/// v5's `MessageInformationConfiguration` (`Components/Message Information/MessageInformationConfiguration.swift:12-110`
/// on master-v5): the message list's hand-off to the message-information screen it opens. v5's list
/// stored one and never applied it (`//TODO: FIX THIS`, MI-V5); v6 applies it — batch plan §6.1 A2,
/// a recorded deviation from the Kotlin list (android-bugs.md MI13).
///
/// Eleven setters are live; three are inert for v5's own reasons: `set(backIcon:)` (there is no
/// back button — MI-D10), `set(loadingIcon:)` (the loading look is the shimmer — MI-D3) and
/// `setOnBack(onBack:)` (v5's own setter never stored the closure; kept so a v5 call compiles).
@objc(MessageInformationConfiguration)
@MainActor
public class MessageInformationConfiguration: NSObject {

    public private(set) var titleText: String?
    public private(set) var backIcon: UIImage?
    public private(set) var readIcon: UIImage?
    public private(set) var deliveredIcon: UIImage?
    public private(set) var emptyStateText: String?
    public private(set) var emptyStateView: UIView?
    public private(set) var loadingIcon: UIImage?
    public private(set) var loadingStateView: UIView?
    public private(set) var errorStateText: String?
    public private(set) var errorStateView: UIView?
    public private(set) var listItemView: ((_ message: BaseMessage, _ receipt: MessageReceipt) -> UIView)?
    public private(set) var onError: ((_ error: CometChatException) -> Void)?
    public private(set) var onBack: (() -> Void)?
    public private(set) var messageInformationStyle: MessageInformationStyle?

    @objc public override init() { super.init() }

    /// Inert — the screen has no back button (MI-D10).
    @discardableResult @objc public func set(backIcon: UIImage) -> Self { self.backIcon = backIcon; return self }
    /// The one-to-one Read tick.
    @discardableResult @objc public func set(readIcon: UIImage) -> Self { self.readIcon = readIcon; return self }
    /// The one-to-one Delivered tick.
    @discardableResult @objc public func set(deliveredIcon: UIImage) -> Self {
        self.deliveredIcon = deliveredIcon; return self
    }
    /// A centred label shown for an empty group, in the style's `emptyStateText*`.
    @discardableResult @objc public func set(emptyStateText: String) -> Self {
        self.emptyStateText = emptyStateText; return self
    }
    @discardableResult @objc public func set(emptyStateView: UIView) -> Self {
        self.emptyStateView = emptyStateView; return self
    }
    @discardableResult @objc public func set(loadingStateView: UIView) -> Self {
        self.loadingStateView = loadingStateView; return self
    }
    /// Inert — the loading look is the shimmer (MI-D3; v5 never added its indicator either).
    @discardableResult @objc public func set(loadingIcon: UIImage) -> Self { self.loadingIcon = loadingIcon; return self }
    /// A centred label shown when the receipts fail, in the style's `errorStateText*`.
    @discardableResult @objc public func set(errorStateText: String) -> Self {
        self.errorStateText = errorStateText; return self
    }
    @discardableResult @objc public func set(errorStateView: UIView) -> Self {
        self.errorStateView = errorStateView; return self
    }
    @discardableResult
    public func setListItemView(listItemView: ((_ message: BaseMessage, _ receipt: MessageReceipt) -> UIView)?) -> Self {
        self.listItemView = listItemView; return self
    }
    /// Inert — v5's setter assigned the stored value to itself (VCFG `:92-95`); there is no back.
    @discardableResult
    public func setOnBack(onBack: () -> Void) -> Self { return self }
    /// Called after the list's own error forward.
    @discardableResult
    public func setOnError(onError: @escaping (_ error: CometChatException) -> Void) -> Self {
        self.onError = onError; return self
    }
    @discardableResult @objc public func setStyle(messageInformationStyle: MessageInformationStyle) -> Self {
        self.messageInformationStyle = messageInformationStyle; return self
    }
    @discardableResult @objc public func set(titleText: String) -> Self { self.titleText = titleText; return self }

    /// Applies every live member to `screen` — what the message list does before presenting it.
    @objc public func apply(to screen: CometChatMessageInformation) {
        if let messageInformationStyle { screen.style = messageInformationStyle }
        if let titleText { screen.set(title: titleText) }
        if let readIcon { screen.receiptStyle.readImage = readIcon }
        if let deliveredIcon { screen.receiptStyle.deliveredImage = deliveredIcon }
        if let emptyStateView {
            screen.set(emptyView: emptyStateView)
        } else if let emptyStateText {
            screen.set(emptyView: Self.stateLabel(emptyStateText, font: screen.style.emptyStateTextFont,
                                                  color: screen.style.emptyStateTextColor, theme: screen.theme))
        }
        if let errorStateView {
            screen.set(errorView: errorStateView)
        } else if let errorStateText {
            screen.set(errorView: Self.stateLabel(errorStateText, font: screen.style.errorStateTextFont,
                                                  color: screen.style.errorStateTextColor, theme: screen.theme))
        }
        if let loadingStateView { screen.set(loadingView: loadingStateView) }
        if let listItemView { screen.setListItemView(listItemView: listItemView) }
        if let onError { screen.chain(onError: onError) }
    }

    /// v5's `StateView` text: centred, up to three lines, two-thirds of the screen wide
    /// (`StateView.swift:109`).
    static func stateLabel(_ text: String, font: UIFont?, color: UIColor?, theme: CometChatUIKitTheme) -> UIView {
        let label = UILabel()
        label.text = text
        label.font = font ?? theme.bodyRegular
        label.textColor = color ?? theme.textSecondary
        label.textAlignment = .center
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        label.translatesAutoresizingMaskIntoConstraints = false
        label.widthAnchor.constraint(lessThanOrEqualToConstant: UIScreen.main.bounds.width / 1.5).isActive = true
        return label
    }
}
