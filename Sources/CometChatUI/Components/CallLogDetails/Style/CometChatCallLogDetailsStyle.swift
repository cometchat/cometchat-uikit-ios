import SwiftUI

/// Sparse overrides for the Call Log details screen, resolved at render. Android's Kit has no
/// such screen (plan D11); the look and the defaults are v5's sample-app screen
/// (`uikit-iOS/master-app/View Controllers/CometChat Components/Call Log Details/`, cited
/// `V5D:` by file), less its defects — the yellow header, the one-page history, the
/// error-coloured incoming icon (CometChatUI.md §2).
public struct CometChatCallLogDetailsStyle: Equatable, Sendable {
    // Screen
    public var backgroundColor: Color?
    /// The bar buttons' tint — the back button. v5's `navigationBar.tintColor`.
    public var navigationBarItemsTintColor: Color?

    // The placeholder header (the connected screen draws the message header instead)
    public var headerTitleColor: Color?
    public var headerTitleFont: Font?
    public var headerAvatarStyle: AvatarStyle?

    // The info card
    public var infoCardBackgroundColor: Color?
    public var infoCardCornerRadius: CGFloat?
    public var infoCardTitleColor: Color?
    public var infoCardTitleFont: Font?
    public var infoCardDateColor: Color?
    public var infoCardDateFont: Font?
    public var infoCardDurationColor: Color?
    public var infoCardDurationFont: Font?

    // Direction icons — the info card's 24-pt one and each History row's
    public var incomingCallIcon: Image?
    public var incomingCallIconTint: Color?
    public var outgoingCallIcon: Image?
    public var outgoingCallIconTint: Color?
    public var missedCallIcon: Image?
    public var missedCallIconTint: Color?

    // Tabs
    public var tabTextColor: Color?
    public var tabSelectedTextColor: Color?
    public var tabTextFont: Font?
    /// The 3-pt bar under the selected tab.
    public var tabIndicatorColor: Color?
    /// The 1-pt line under the tab bar.
    public var tabSeparatorColor: Color?

    // Rows — Participants, Recording, History
    public var rowTitleColor: Color?
    public var rowTitleFont: Font?
    public var rowSubtitleColor: Color?
    public var rowSubtitleFont: Font?
    /// A recording's start date — v5 sets it in the button font (`CallRecordingTVC.swift`:25).
    public var recordingDateFont: Font?
    public var rowDurationColor: Color?
    public var rowDurationFont: Font?
    public var rowAvatarStyle: AvatarStyle?
    /// The recording row's play and download glyphs.
    public var recordingActionTint: Color?

    // State views — the empty Recording tab, and History's empty and error screens
    public var emptyStateTitleColor: Color?
    public var emptyStateTitleFont: Font?
    public var emptyStateSubtitleColor: Color?
    public var emptyStateSubtitleFont: Font?
    public var emptyStateIconTint: Color?
    public var errorStateTitleColor: Color?
    public var errorStateTitleFont: Font?
    public var errorStateSubtitleColor: Color?
    public var errorStateSubtitleFont: Font?
    public var retryButtonTextColor: Color?
    public var retryButtonBackgroundColor: Color?
    public var retryButtonCornerRadius: CGFloat?

    public init() {}
}

// MARK: - Resolution

package struct ResolvedCallLogDetailsStyle {
    public let backgroundColor: Color
    public let navigationBarItemsTintColor: Color
    public let headerTitleColor: Color, headerTitleFont: Font
    public let headerAvatarSize: CGFloat, headerAvatarBackground: Color
    public let headerAvatarTextColor: Color, headerAvatarFont: Font
    public let infoCardBackgroundColor: Color, infoCardCornerRadius: CGFloat
    public let infoCardTitleColor: Color, infoCardTitleFont: Font
    public let infoCardDateColor: Color, infoCardDateFont: Font
    public let infoCardDurationColor: Color, infoCardDurationFont: Font
    public let incomingCallIcon: Image, incomingCallIconTint: Color
    public let outgoingCallIcon: Image, outgoingCallIconTint: Color
    public let missedCallIcon: Image, missedCallIconTint: Color
    public let incomingIconIsSymbol: Bool, outgoingIconIsSymbol: Bool, missedIconIsSymbol: Bool
    public let tabTextColor: Color, tabSelectedTextColor: Color, tabTextFont: Font
    public let tabIndicatorColor: Color, tabSeparatorColor: Color
    public let rowTitleColor: Color, rowTitleFont: Font
    public let rowSubtitleColor: Color, rowSubtitleFont: Font
    public let recordingDateFont: Font
    public let rowDurationColor: Color, rowDurationFont: Font
    public let rowAvatarSize: CGFloat, rowAvatarBackground: Color, rowAvatarTextColor: Color, rowAvatarFont: Font
    public let recordingActionTint: Color
    public let emptyState: ResolvedGroupsStateStyle
    public let errorState: ResolvedGroupsStateStyle
    public let retry: ResolvedGroupsRetryStyle
    /// The header's subtitle and its call buttons' stroke — v5 dresses the message header for
    /// this screen alone (`headerStyle`, `callButtonsStyle`).
    package let headerSubtitleColor: Color, headerSubtitleFont: Font
    package let callButtonStrokeColor: Color
    /// A duration v5 writes as a stand-in ("0s", "----") is in `textTertiary`.
    package let rowDurationEmptyColor: Color

    public init(_ s: CometChatCallLogDetailsStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme); let t = theme.typography
        backgroundColor = s.backgroundColor ?? c.background1                       // CallLogDetailsVC:267
        navigationBarItemsTintColor = s.navigationBarItemsTintColor ?? c.iconTintPrimary  // :271
        headerTitleColor = s.headerTitleColor ?? c.textPrimary
        headerTitleFont = s.headerTitleFont ?? t.heading4Medium                     // :31
        let ha = s.headerAvatarStyle ?? .init()
        headerAvatarSize = ha.size ?? 60                                            // :283-284
        headerAvatarBackground = ha.backgroundColor ?? c.extendedPrimary500
        headerAvatarTextColor = ha.textColor ?? c.white
        headerAvatarFont = ha.font ?? t.heading2Bold
        headerSubtitleColor = c.textSecondary
        headerSubtitleFont = t.bodyRegular                                          // :32
        callButtonStrokeColor = c.strokeDefault                                     // :50, :70 borderColorDefault
        rowDurationEmptyColor = c.textTertiary                    // CallLogParticipantsVC:77, CallLogHistoryVC
        infoCardBackgroundColor = s.infoCardBackgroundColor ?? c.background3       // :97
        infoCardCornerRadius = s.infoCardCornerRadius ?? 4                          // :98
        infoCardTitleColor = s.infoCardTitleColor ?? c.textPrimary                  // :124
        infoCardTitleFont = s.infoCardTitleFont ?? t.heading4Medium                 // :123
        infoCardDateColor = s.infoCardDateColor ?? c.textSecondary                  // :132
        infoCardDateFont = s.infoCardDateFont ?? t.bodyRegular                      // :131
        infoCardDurationColor = s.infoCardDurationColor ?? c.textPrimary            // :140
        infoCardDurationFont = s.infoCardDurationFont ?? t.caption1Medium           // :139
        incomingCallIcon = s.incomingCallIcon ?? Image(systemName: "arrow.down.left")
        incomingIconIsSymbol = s.incomingCallIcon == nil
            incomingCallIconTint = s.incomingCallIconTint ?? c.success                  // :348-349
        outgoingCallIcon = s.outgoingCallIcon ?? Image(systemName: "arrow.up.right")
        outgoingIconIsSymbol = s.outgoingCallIcon == nil
        outgoingCallIconTint = s.outgoingCallIconTint ?? c.success                  // :344-345
        missedCallIcon = s.missedCallIcon ?? Image(.callMissed)                     // :339 (v5's own `missed_call_image`)
        missedIconIsSymbol = false
        missedCallIconTint = s.missedCallIconTint ?? c.error                        // :340
        tabTextColor = s.tabTextColor ?? c.textPrimary                              // :432
        tabSelectedTextColor = s.tabSelectedTextColor ?? c.textHighlight            // :429
        tabTextFont = s.tabTextFont ?? t.heading4Medium                             // :427
        tabIndicatorColor = s.tabIndicatorColor ?? c.primary                        // :492-494
        tabSeparatorColor = s.tabSeparatorColor ?? c.strokeDefault                  // :167
        rowTitleColor = s.rowTitleColor ?? c.textPrimary                            // CallLogParticipantsVC:56
        rowTitleFont = s.rowTitleFont ?? t.heading4Medium                           // :57
        rowSubtitleColor = s.rowSubtitleColor ?? c.textSecondary                    // :64
        rowSubtitleFont = s.rowSubtitleFont ?? t.bodyRegular                        // :65
        recordingDateFont = s.recordingDateFont ?? t.buttonRegular                  // CallRecordingTVC:25
        rowDurationColor = s.rowDurationColor ?? c.textPrimary                      // CallLogParticipantsVC:80
        rowDurationFont = s.rowDurationFont ?? t.caption1Medium                     // :76
        let ra = s.rowAvatarStyle ?? .init()
        rowAvatarSize = ra.size ?? 48                                               // :58-59
        rowAvatarBackground = ra.backgroundColor ?? c.extendedPrimary500
        rowAvatarTextColor = ra.textColor ?? c.white
        rowAvatarFont = ra.font ?? t.heading2Bold
        recordingActionTint = s.recordingActionTint ?? c.iconTintHighlight          // CallRecordingTVC:33, 40
        emptyState = ResolvedGroupsStateStyle(
            titleColor: s.emptyStateTitleColor ?? c.textPrimary,                    // CallLogRecordingsVC:70
            titleFont: s.emptyStateTitleFont ?? t.heading3Bold,                     // :69
            subtitleColor: s.emptyStateSubtitleColor ?? c.textSecondary,            // :72
            subtitleFont: s.emptyStateSubtitleFont ?? t.bodyRegular,                // :71
            icon: Image(systemName: "phone.fill"),                                  // :37
            iconTint: s.emptyStateIconTint ?? c.neutral300)                         // :73
        errorState = ResolvedGroupsStateStyle(
            titleColor: s.errorStateTitleColor ?? c.textPrimary,
            titleFont: s.errorStateTitleFont ?? t.heading3Bold,
            subtitleColor: s.errorStateSubtitleColor ?? c.textSecondary,
            subtitleFont: s.errorStateSubtitleFont ?? t.bodyRegular,
            icon: Image(.errorState), iconTint: nil)
        retry = ResolvedGroupsRetryStyle(
            textColor: s.retryButtonTextColor ?? c.white, textFont: t.buttonMedium,
            backgroundColor: s.retryButtonBackgroundColor ?? c.primary,
            strokeColor: .clear, strokeWidth: 0,
            cornerRadius: s.retryButtonCornerRadius ?? 8)
    }
}

// MARK: - The header v5 draws on this screen

extension ResolvedCallLogDetailsStyle {

    /// The message header as v5 dresses it here (`CallLogDetailsVC.swift`:30-32, 283-284): a
    /// 60-pt avatar, the name in Heading4 medium, the status in Body regular. Only this screen's
    /// header — the chat's keeps its own defaults.
    package var headerStyle: CometChatMessageHeaderStyle {
        var header = CometChatMessageHeaderStyle()
        header.titleTextColor = headerTitleColor
        header.titleTextStyle = headerTitleFont
        header.subtitleTextColor = headerSubtitleColor
        header.subtitleTextStyle = headerSubtitleFont
        header.avatarStyle = AvatarStyle(size: headerAvatarSize, backgroundColor: headerAvatarBackground,
                                         textColor: headerAvatarTextColor, font: headerAvatarFont)
        return header
    }

    /// v5 boxes each of this header's call buttons (`:42-52`, `:66-80`): a 1-pt
    /// `borderColorDefault` stroke, radius 8, 8 inside, 8 apart.
    package var callButtonsStyle: CometChatCallButtonsStyle {
        let box = CallButtonStyle(cornerRadius: CallLogDetailsHeaderMetrics.callButtonCornerRadius,
                                  strokeWidth: CallLogDetailsHeaderMetrics.callButtonStrokeWidth,
                                  strokeColor: callButtonStrokeColor,
                                  buttonPadding: CallLogDetailsHeaderMetrics.callButtonPadding)
        return CometChatCallButtonsStyle(voiceCallButtonStyle: box, videoCallButtonStyle: box,
                                         marginBetweenButtons: CallLogDetailsHeaderMetrics.callButtonSpacing)
    }
}

/// v5's History row (`CallLogHistoryVC.swift` `heightForRowAt`).
package enum CallLogDetailsHistoryMetrics {
    package static let rowHeight: CGFloat = 72
}

/// v5's numbers for the details header (`CallLogDetailsVC.swift`), shared by both toolkits' tests.
package enum CallLogDetailsHeaderMetrics {
    /// The header's height, 7 below the safe area (`:280`, `:286`).
    package static let height: CGFloat = 65
    package static let callButtonStrokeWidth: CGFloat = 1
    package static let callButtonCornerRadius: CGFloat = 8
    package static let callButtonPadding: CGFloat = 8
    package static let callButtonSpacing: CGFloat = 8
}
