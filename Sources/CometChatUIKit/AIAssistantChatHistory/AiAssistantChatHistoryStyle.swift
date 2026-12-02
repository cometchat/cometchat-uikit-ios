import UIKit
import CometChatCore

/// The AI assistant chat history's style, in UIKit's currency — **v5's `AiAssistantChatHistoryStyle`,
/// name for name** (all 21, V5S), then the Kotlin View toolkit's ten that v5 lacks under Kotlin's
/// names (`CometChatAIAssistantChatHistoryStyle.kt`, KS `:22-52`).
///
/// Each colour and font is optional and falls back to v5's default, resolved from
/// `CometChatUIKitTheme` when the screen draws. **31 members, 30 live.** `headerBackgroundColor`
/// is the one v5 declared and never read; it fills the bar here on the fallback path. The three
/// `newChat*` values v5 applied to an invisible button (V5 `:178-180`) style the visible row here.
/// `headerTitleFont`, `headerTitleTextColor` and `headerBackgroundColor` apply on the fallback path
/// only — on Liquid Glass the bar is the system's.
@objc(CometChatAIAssistantChatHistoryStyle)
public class AiAssistantChatHistoryStyle: NSObject {

    // MARK: v5 — container
    /// Default `background1` (v5 `backgroundColor01`).
    @objc public var backgroundColor: UIColor?
    /// Default `neutral200`.
    @objc public var borderColor: UIColor?
    @objc public var borderWidth: CGFloat = 0
    /// v5's optional `CometChatCornerStyle`, as a radius; 0 is none.
    @objc public var cornerRadius: CGFloat = 0

    // MARK: v5 — empty state
    /// Default `bodyRegular`.
    @objc public var emptyStateTextFont: UIFont?
    /// Default `neutral600`.
    @objc public var emptyStateTextColor: UIColor?
    /// Default `caption1Regular`.
    @objc public var emptyStateSubtitleFont: UIFont?
    /// Default `neutral400`.
    @objc public var emptyStateSubtitleColor: UIColor?

    // MARK: v5 — error state
    /// Default `bodyMedium`.
    @objc public var errorStateTextFont: UIFont?
    /// Default `error`.
    @objc public var errorStateTextColor: UIColor?
    /// Default `caption1Regular`.
    @objc public var errorStateSubtitleFont: UIFont?
    /// Default `textSecondary` — v5's `errorColor100` has no v6 token and is unreadable (N7).
    @objc public var errorStateSubtitleColor: UIColor?

    // MARK: v5 — the New Chat row
    /// Default `iconTintSecondary`.
    @objc public var newChatImageTintColor: UIColor?
    /// Default `buttonRegular`.
    @objc public var newChatTitleFont: UIFont?
    /// Default `textPrimary`.
    @objc public var newChatTextColor: UIColor?

    // MARK: v5 — the row
    /// Default `bodyRegular`.
    @objc public var itemTextFont: UIFont?
    /// Default `textPrimary` (v5 `neutralColor900`).
    @objc public var itemTextColor: UIColor?

    // MARK: v5 — the bar
    /// The bar's fill, fallback path only. Default: the system's.
    @objc public var headerBackgroundColor: UIColor?
    /// The large title's font, fallback path only. Default `heading1Regular`.
    @objc public var headerTitleFont: UIFont?
    /// The large title's colour, fallback path only. Default `textPrimary` (v5 `neutralColor900`).
    @objc public var headerTitleTextColor: UIColor?
    /// The close item. Default `neutral800`.
    @objc public var closeIconColor: UIColor?

    // MARK: Kotlin's — what v5 lacks
    /// Default `xmark`.
    @objc public var chatHistoryHeaderCloseIcon: UIImage?
    /// Default `plus`.
    @objc public var newChatIcon: UIImage?
    /// Default clear.
    @objc public var newChatBackgroundColor: UIColor?
    /// Default: the page's colour, so a pinned header hides the rows beneath it.
    @objc public var dateSeparatorBackgroundColor: UIColor?
    /// Default `textTertiary`.
    @objc public var dateSeparatorTextColor: UIColor?
    /// Default `caption1Medium`.
    @objc public var dateSeparatorTextFont: UIFont?
    /// Default clear.
    @objc public var itemBackgroundColor: UIColor?
    /// The Delete action's glyph. Default `trash`.
    @objc public var deleteOptionIcon: UIImage?
    /// The swipe action's fill. Default `error`.
    @objc public var deleteOptionIconTint: UIColor?
    /// The swipe action's title colour. Default `textWhite`.
    @objc public var deleteOptionTextColor: UIColor?
    /// The swipe action's title font. Default `bodyRegular`.
    @objc public var deleteOptionTextFont: UIFont?

    @objc public override init() {}

    /// An independent copy — what each new screen takes from the static default.
    @objc public func copied() -> AiAssistantChatHistoryStyle {
        let c = AiAssistantChatHistoryStyle()
        c.backgroundColor = backgroundColor; c.borderColor = borderColor
        c.borderWidth = borderWidth; c.cornerRadius = cornerRadius
        c.emptyStateTextFont = emptyStateTextFont; c.emptyStateTextColor = emptyStateTextColor
        c.emptyStateSubtitleFont = emptyStateSubtitleFont; c.emptyStateSubtitleColor = emptyStateSubtitleColor
        c.errorStateTextFont = errorStateTextFont; c.errorStateTextColor = errorStateTextColor
        c.errorStateSubtitleFont = errorStateSubtitleFont; c.errorStateSubtitleColor = errorStateSubtitleColor
        c.newChatImageTintColor = newChatImageTintColor; c.newChatTitleFont = newChatTitleFont
        c.newChatTextColor = newChatTextColor
        c.itemTextFont = itemTextFont; c.itemTextColor = itemTextColor
        c.headerBackgroundColor = headerBackgroundColor; c.headerTitleFont = headerTitleFont
        c.headerTitleTextColor = headerTitleTextColor; c.closeIconColor = closeIconColor
        c.chatHistoryHeaderCloseIcon = chatHistoryHeaderCloseIcon; c.newChatIcon = newChatIcon
        c.newChatBackgroundColor = newChatBackgroundColor
        c.dateSeparatorBackgroundColor = dateSeparatorBackgroundColor
        c.dateSeparatorTextColor = dateSeparatorTextColor; c.dateSeparatorTextFont = dateSeparatorTextFont
        c.itemBackgroundColor = itemBackgroundColor
        c.deleteOptionIcon = deleteOptionIcon; c.deleteOptionIconTint = deleteOptionIconTint
        c.deleteOptionTextColor = deleteOptionTextColor; c.deleteOptionTextFont = deleteOptionTextFont
        return c
    }
}
