import UIKit
import CometChatCore

/// The Call Log details screen's style, in UIKit's currency. Android's Kit has no such screen
/// (plan D11), and v5's was sample-app code with no style object, so the properties are the
/// SwiftUI toolkit's `CometChatCallLogDetailsStyle`, read off v5's sample screen (`V5D:`), with
/// its defaults. Each is optional and falls back to the theme when the screen draws.
@objc(CometChatCallLogDetailsStyle)
@MainActor
public class CometChatCallLogDetailsStyle: NSObject {
    // Screen
    @objc public var backgroundColor: UIColor?
    /// The bar buttons' tint — the back button. v5's `navigationBar.tintColor`.
    @objc public var navigationBarItemsTintColor: UIColor?

    // The info card
    @objc public var infoCardBackgroundColor: UIColor?
    /// Negative means "unset" — v5's 4.
    @objc public var infoCardCornerRadius: CGFloat = -1
    @objc public var infoCardTitleColor: UIColor?
    @objc public var infoCardTitleFont: UIFont?
    @objc public var infoCardDateColor: UIColor?
    @objc public var infoCardDateFont: UIFont?
    @objc public var infoCardDurationColor: UIColor?
    @objc public var infoCardDurationFont: UIFont?

    // Direction icons — the info card's 24-pt one and each History row's
    @objc public var incomingCallIcon: UIImage?
    @objc public var incomingCallIconTint: UIColor?
    @objc public var outgoingCallIcon: UIImage?
    @objc public var outgoingCallIconTint: UIColor?
    @objc public var missedCallIcon: UIImage?
    @objc public var missedCallIconTint: UIColor?

    // Tabs
    @objc public var tabTextColor: UIColor?
    @objc public var tabSelectedTextColor: UIColor?
    @objc public var tabTextFont: UIFont?
    /// The 3-pt bar under the selected tab.
    @objc public var tabIndicatorColor: UIColor?
    /// The 1-pt line under the tab bar.
    @objc public var tabSeparatorColor: UIColor?

    // Rows — Participants, Recording, History
    @objc public var rowTitleColor: UIColor?
    @objc public var rowTitleFont: UIFont?
    @objc public var rowSubtitleColor: UIColor?
    @objc public var rowSubtitleFont: UIFont?
    /// A recording's start date — v5 sets it in the button font (`CallRecordingTVC.swift`:25).
    @objc public var recordingDateFont: UIFont?
    @objc public var rowDurationColor: UIColor?
    @objc public var rowDurationFont: UIFont?
    /// The participant row's avatar.
    @objc public var rowAvatarStyle = AvatarStyle()
    /// The recording row's play and download glyphs.
    @objc public var recordingActionTint: UIColor?

    // State views — the empty Recording tab, and History's empty and error screens
    @objc public var emptyStateTitleColor: UIColor?
    @objc public var emptyStateTitleFont: UIFont?
    @objc public var emptyStateSubtitleColor: UIColor?
    @objc public var emptyStateSubtitleFont: UIFont?
    @objc public var emptyStateIconTint: UIColor?
    @objc public var errorStateTitleColor: UIColor?
    @objc public var errorStateTitleFont: UIFont?
    @objc public var errorStateSubtitleColor: UIColor?
    @objc public var errorStateSubtitleFont: UIFont?
    @objc public var retryButtonTextColor: UIColor?
    @objc public var retryButtonBackgroundColor: UIColor?
    /// Negative means "unset" — 8, as on the call log (gaps.md CX10).
    @objc public var retryButtonCornerRadius: CGFloat = -1

    @objc public override init() { super.init() }

    /// A style with the same values. Every screen starts from a copy of
    /// `CometChatCallLogDetails.style`.
    @objc public func copied() -> CometChatCallLogDetailsStyle {
        let copy = CometChatCallLogDetailsStyle()
        var count: UInt32 = 0
        guard let properties = class_copyPropertyList(CometChatCallLogDetailsStyle.self, &count) else { return copy }
        defer { free(properties) }
        for i in 0..<Int(count) {
            let name = String(cString: property_getName(properties[i]))
            copy.setValue(value(forKey: name), forKey: name)
        }
        copy.rowAvatarStyle = rowAvatarStyle.makeCopy()
        return copy
    }
}
