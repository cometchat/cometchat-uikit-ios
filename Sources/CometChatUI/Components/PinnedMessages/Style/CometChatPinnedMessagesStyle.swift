import SwiftUI
import CometChatCore

/// The pinned-messages screen's look — sparse, resolved at render, defaults from iOS v5's
/// `PinnedMessagesStyle` ("V5S", `Pinned Messages/PinnedMessagesStyle.swift` at master-v5) and,
/// for the date v5 does not draw, Android's Kotlin header (`cometchat_pinned_message_header.xml`).
///
/// Android's Kotlin screen has no style object at all; this one is ruling D1. The bubbles take
/// ``messageListStyle`` — the message list's own styles — so a pinned bubble matches the chat.
public struct CometChatPinnedMessagesStyle {
    public var backgroundColor: Color?
    public var titleColor: Color?
    public var titleFont: Font?
    /// The header's name.
    public var senderNameColor: Color?
    public var senderNameFont: Font?
    /// The header's bullet and date.
    public var dateColor: Color?
    public var dateFont: Font?
    public var emptyStateTitleColor: Color?
    public var emptyStateTitleFont: Font?
    public var emptyStateSubtitleColor: Color?
    public var emptyStateSubtitleFont: Font?
    /// Replaces v5's pin art.
    public var emptyStateIcon: Image?
    public var errorStateTitleColor: Color?
    public var errorStateTitleFont: Font?
    public var errorStateSubtitleColor: Color?
    public var errorStateSubtitleFont: Font?
    public var errorStateIcon: Image?
    public var retryButtonTextColor: Color?
    public var retryButtonTextFont: Font?
    public var retryButtonBackgroundColor: Color?
    public var retryButtonCornerRadius: CGFloat?
    /// The shimmer's blocks.
    public var loadingStateSurfaceColor: Color?
    /// The swipe action's fill.
    public var unpinActionBackgroundColor: Color?
    /// The bubbles' styles — the message list's.
    public var messageListStyle: CometChatMessageListStyle?

    public init(backgroundColor: Color? = nil, titleColor: Color? = nil, titleFont: Font? = nil,
                senderNameColor: Color? = nil, senderNameFont: Font? = nil,
                dateColor: Color? = nil, dateFont: Font? = nil,
                emptyStateTitleColor: Color? = nil, emptyStateTitleFont: Font? = nil,
                emptyStateSubtitleColor: Color? = nil, emptyStateSubtitleFont: Font? = nil,
                emptyStateIcon: Image? = nil,
                errorStateTitleColor: Color? = nil, errorStateTitleFont: Font? = nil,
                errorStateSubtitleColor: Color? = nil, errorStateSubtitleFont: Font? = nil,
                errorStateIcon: Image? = nil,
                retryButtonTextColor: Color? = nil, retryButtonTextFont: Font? = nil,
                retryButtonBackgroundColor: Color? = nil, retryButtonCornerRadius: CGFloat? = nil,
                loadingStateSurfaceColor: Color? = nil, unpinActionBackgroundColor: Color? = nil,
                messageListStyle: CometChatMessageListStyle? = nil) {
        self.backgroundColor = backgroundColor; self.titleColor = titleColor; self.titleFont = titleFont
        self.senderNameColor = senderNameColor; self.senderNameFont = senderNameFont
        self.dateColor = dateColor; self.dateFont = dateFont
        self.emptyStateTitleColor = emptyStateTitleColor; self.emptyStateTitleFont = emptyStateTitleFont
        self.emptyStateSubtitleColor = emptyStateSubtitleColor; self.emptyStateSubtitleFont = emptyStateSubtitleFont
        self.emptyStateIcon = emptyStateIcon
        self.errorStateTitleColor = errorStateTitleColor; self.errorStateTitleFont = errorStateTitleFont
        self.errorStateSubtitleColor = errorStateSubtitleColor; self.errorStateSubtitleFont = errorStateSubtitleFont
        self.errorStateIcon = errorStateIcon
        self.retryButtonTextColor = retryButtonTextColor; self.retryButtonTextFont = retryButtonTextFont
        self.retryButtonBackgroundColor = retryButtonBackgroundColor
        self.retryButtonCornerRadius = retryButtonCornerRadius
        self.loadingStateSurfaceColor = loadingStateSurfaceColor
        self.unpinActionBackgroundColor = unpinActionBackgroundColor
        self.messageListStyle = messageListStyle
    }
}

/// ``CometChatPinnedMessagesStyle`` with every value decided.
package struct ResolvedPinnedMessagesStyle {
    public let scaffold: ResolvedScaffoldStyle
    public let backgroundColor: Color
    public let senderNameColor: Color, senderNameFont: Font
    public let dateColor: Color, dateFont: Font
    public let emptyState: ResolvedGroupsStateStyle
    public let errorState: ResolvedGroupsStateStyle
    public let retry: ResolvedGroupsRetryStyle
    public let shimmerSurface: Color
    public let unpinActionBackgroundColor: Color
    /// The bubbles' — the message list's styles, which the standalone bubble resolves.
    public let messageListStyle: CometChatMessageListStyle

    public init(_ s: CometChatPinnedMessagesStyle, theme: CometChatTheme, colorScheme: ColorScheme,
                renderPath: RenderPath, reduceTransparency: Bool = false) {
        let c = theme.colors(for: colorScheme); let t = theme.typography
        backgroundColor = s.backgroundColor ?? c.background1                          // V5S:14
        senderNameColor = s.senderNameColor ?? c.primary                              // V5S:91
        senderNameFont = s.senderNameFont ?? t.caption1Medium                         // V5S:94
        dateColor = s.dateColor ?? c.textSecondary                                    // Kotlin header :35-36
        dateFont = s.dateFont ?? t.caption1Regular                                    // :35
        emptyState = ResolvedGroupsStateStyle(
            titleColor: s.emptyStateTitleColor ?? c.textPrimary,                      // V5S:77
            titleFont: s.emptyStateTitleFont ?? t.heading3Bold,                       // V5S:74
            subtitleColor: s.emptyStateSubtitleColor ?? c.textSecondary,              // V5S:83
            subtitleFont: s.emptyStateSubtitleFont ?? t.bodyRegular,                  // V5S:80
            // v5's pin art, in its own colours (v5 `CometChatPinnedMessages.swift`:171).
            icon: s.emptyStateIcon ?? Image(.pinnedEmpty), iconTint: nil)
        errorState = ResolvedGroupsStateStyle(
            titleColor: s.errorStateTitleColor ?? c.textPrimary,                      // V5S:47
            titleFont: s.errorStateTitleFont ?? t.heading3Bold,                       // V5S:44
            subtitleColor: s.errorStateSubtitleColor ?? c.textSecondary,              // V5S:53
            subtitleFont: s.errorStateSubtitleFont ?? t.bodyRegular,                  // V5S:50
            icon: s.errorStateIcon ?? Image(.errorState), iconTint: nil)
        retry = ResolvedGroupsRetryStyle(
            textColor: s.retryButtonTextColor ?? c.primaryButtonText,                 // V5S:56
            textFont: s.retryButtonTextFont ?? t.buttonMedium,                        // V5S:59
            backgroundColor: s.retryButtonBackgroundColor ?? c.primaryButtonBackground,  // V5S:62
            strokeColor: .clear, strokeWidth: 0,                                      // V5S:65-68
            cornerRadius: s.retryButtonCornerRadius ?? 8)                             // V5S:71 (r2)
        shimmerSurface = s.loadingStateSurfaceColor ?? c.background3
        unpinActionBackgroundColor = s.unpinActionBackgroundColor ?? c.error          // V5S:108
        messageListStyle = s.messageListStyle ?? .init()
        let empty = StateViewStyle(), error = StateViewStyle()
        scaffold = ResolvedScaffoldStyle(
            backgroundColor: backgroundColor,
            titleColor: s.titleColor ?? c.textPrimary,                                // V5S:26
            titleFont: s.titleFont ?? t.heading2Bold,
            toolbarSeparatorColor: c.strokeLight, showToolbarSeparator: false,
            searchBackgroundColor: c.background3, searchTextColor: c.textPrimary,
            searchPlaceholderColor: c.textTertiary, searchCornerRadius: theme.shapes.extraLarge,
            emptyState: ResolvedStateViewStyle(empty, theme: theme, colorScheme: colorScheme),
            errorState: ResolvedStateViewStyle(error, theme: theme, colorScheme: colorScheme),
            shimmer: ResolvedShimmerStyle(surface: shimmerSurface, avatarSize: 32),
            chromeBackgroundIsMaterial: GlassRendering.isMaterial(renderPath: renderPath,
                                                                  reduceTransparency: reduceTransparency))
    }
}
