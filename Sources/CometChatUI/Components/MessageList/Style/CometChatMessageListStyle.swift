import SwiftUI
import CometChatCore

// Sparse overrides resolved at render (CometChatUI.md §3): every property Optional, so a style
// carries only deliberate changes and theme changes still flow through everything it did not
// touch — and the gallery can render two themes at once.

public struct CometChatMessageListStyle: Equatable, Sendable {
    // Container
    /// The list's background, on every path: on glass the header and composer float above the
    /// list and sample it, as in the UIKit list and v5 (plan D7, reversed 2026-11-25, ENG-58001).
    public var backgroundColor: Color?
    // Separators
    public var dateSeparatorStyle: DateSeparatorStyle?
    public var unreadSeparatorStyle: UnreadSeparatorStyle?
    // Bubbles — the chain's second tier (plan §5 rule 5)
    public var incomingBubbleStyle: MessageBubbleStyle?
    public var outgoingBubbleStyle: MessageBubbleStyle?
    public var actionBubbleStyle: MessageBubbleStyle?
    // State views
    public var emptyStateStyle: StateViewStyle?
    public var errorStateStyle: StateViewStyle?
    // Reply, reactions and thread (states 18, 19, 20, 45) — Android's names
    /// The quote on other people's messages.
    public var incomingMessagePreviewStyle: MessageQuoteStyle?
    /// The quote on my own messages.
    public var outgoingMessagePreviewStyle: MessageQuoteStyle?
    public var reactionStyle: MessageReactionStyle?
    public var threadIndicatorStyle: ThreadIndicatorStyle?
    // The new-message indicator (state 23) — Compose's `newMessageIndicator*` fields
    public var newMessageIndicatorStyle: NewMessageIndicatorStyle?
    /// The message-information sheet's style — Compose's `messageInformationStyle`
    /// (`CometChatMessageListStyle.kt:233`). **Live**: the connected list hands it to the sheet its
    /// Info option opens (batch plan §6.1 A2; android-bugs.md MI13, a recorded deviation from the
    /// Kotlin list, which never reads it). `nil` is the sheet's own default. A property, not an
    /// initialiser parameter, so the initialiser's symbol stays as it was.
    public var messageInformationStyle: CometChatMessageInformationStyle?

    public init(backgroundColor: Color? = nil,
                dateSeparatorStyle: DateSeparatorStyle? = nil,
                unreadSeparatorStyle: UnreadSeparatorStyle? = nil,
                incomingBubbleStyle: MessageBubbleStyle? = nil,
                outgoingBubbleStyle: MessageBubbleStyle? = nil,
                actionBubbleStyle: MessageBubbleStyle? = nil,
                emptyStateStyle: StateViewStyle? = nil,
                errorStateStyle: StateViewStyle? = nil,
                incomingMessagePreviewStyle: MessageQuoteStyle? = nil,
                outgoingMessagePreviewStyle: MessageQuoteStyle? = nil,
                reactionStyle: MessageReactionStyle? = nil,
                threadIndicatorStyle: ThreadIndicatorStyle? = nil,
                newMessageIndicatorStyle: NewMessageIndicatorStyle? = nil) {
        self.backgroundColor = backgroundColor
        self.dateSeparatorStyle = dateSeparatorStyle
        self.unreadSeparatorStyle = unreadSeparatorStyle
        self.incomingBubbleStyle = incomingBubbleStyle
        self.outgoingBubbleStyle = outgoingBubbleStyle
        self.actionBubbleStyle = actionBubbleStyle
        self.emptyStateStyle = emptyStateStyle
        self.errorStateStyle = errorStateStyle
        self.incomingMessagePreviewStyle = incomingMessagePreviewStyle
        self.outgoingMessagePreviewStyle = outgoingMessagePreviewStyle
        self.reactionStyle = reactionStyle
        self.threadIndicatorStyle = threadIndicatorStyle
        self.newMessageIndicatorStyle = newMessageIndicatorStyle
    }
}

/// Resolved once per `body`, so call sites never repeat `??` chains.
package struct ResolvedMessageListStyle {
    /// The scaffold's slice, passed straight to `CometChatListScaffold`.
    public let scaffold: ResolvedScaffoldStyle
    public let backgroundColor: Color
    public let incoming: ResolvedMessageBubbleStyle
    public let outgoing: ResolvedMessageBubbleStyle
    public let centred: ResolvedMessageBubbleStyle
    public let dateSeparator: ResolvedDateSeparatorStyle
    public let unreadSeparator: ResolvedUnreadSeparatorStyle
    /// True on the glass path (`GlassRendering.isMaterial`): the list's chrome — separators, the
    /// new-message indicator, the AI panels — is material rather than the style's fill (plan D7).
    /// The container keeps `backgroundColor` on both paths, and bubbles are style-owned on both.
    public let chromeBackgroundIsMaterial: Bool
    /// The quote on other people's messages, and on my own (android-bugs.md L106).
    public let incomingQuote: ResolvedMessageQuoteStyle
    public let outgoingQuote: ResolvedMessageQuoteStyle
    public let reaction: ResolvedMessageReactionStyle
    public let threadIndicator: ResolvedThreadIndicatorStyle
    /// The new-message indicator (state 23).
    public let newMessageIndicator: ResolvedNewMessageIndicatorStyle
    /// The older / newer page spinner (states 9, 10): v5's `ActivityIndicator` tint, the v4
    /// palette's `accent600` (`ActivityIndicator.swift:27`). Compose has no style field for it.
    public let paginationSpinnerColor: Color
    /// The jumped-to row's highlight at full strength (state 24): v5's `primary` at 25 % over the
    /// whole row (`MessageList + GoToMessage.swift:152-158`). Compose has no style field for it.
    public let highlightColor: Color

    public init(_ s: CometChatMessageListStyle, theme: CometChatTheme, colorScheme: ColorScheme,
                renderPath: RenderPath, reduceTransparency: Bool = false) {
        let c = theme.colors(for: colorScheme)
        // v5: `background3` in light mode, `background2` in dark (`MessageListStyle.swift:12-15`).
        backgroundColor = s.backgroundColor ?? (colorScheme == .dark ? c.background2 : c.background3)
        incoming = ResolvedMessageBubbleStyle(s.incomingBubbleStyle ?? .init(), alignment: .incoming,
                                              theme: theme, colorScheme: colorScheme)
        outgoing = ResolvedMessageBubbleStyle(s.outgoingBubbleStyle ?? .init(), alignment: .outgoing,
                                              theme: theme, colorScheme: colorScheme)
        centred = ResolvedMessageBubbleStyle(s.actionBubbleStyle ?? .init(), alignment: .centred,
                                             theme: theme, colorScheme: colorScheme)
        dateSeparator = ResolvedDateSeparatorStyle(s.dateSeparatorStyle ?? .init(), theme: theme,
                                                   colorScheme: colorScheme)
        unreadSeparator = ResolvedUnreadSeparatorStyle(s.unreadSeparatorStyle ?? .init(), theme: theme,
                                                       colorScheme: colorScheme)
        let material = GlassRendering.isMaterial(renderPath: renderPath, reduceTransparency: reduceTransparency)
        chromeBackgroundIsMaterial = material
        let t = theme.typography
        // Clear on glass: the list paints `backgroundColor` behind the scaffold on every path.
        scaffold = ResolvedScaffoldStyle(
            backgroundColor: material ? .clear : backgroundColor, titleColor: c.textPrimary, titleFont: t.heading2Bold,
            toolbarSeparatorColor: c.strokeLight, showToolbarSeparator: false,
            searchBackgroundColor: c.background3, searchTextColor: c.textPrimary,
            searchPlaceholderColor: c.textTertiary, searchCornerRadius: theme.shapes.extraLarge,
            emptyState: ResolvedStateViewStyle(s.emptyStateStyle ?? .init(), theme: theme, colorScheme: colorScheme),
            errorState: ResolvedStateViewStyle(s.errorStateStyle ?? .init(), theme: theme, colorScheme: colorScheme),
            // `background4`, the UIKit skeleton's `neutral300`: visible on the list's `background3` /
            // `background2`, where `background3` vanished in light mode (ENG-58001).
            shimmer: ResolvedShimmerStyle(surface: c.background4, avatarSize: 32),
            chromeBackgroundIsMaterial: material)
        incomingQuote = ResolvedMessageQuoteStyle(s.incomingMessagePreviewStyle ?? .init(), own: false,
                                                  theme: theme, colorScheme: colorScheme)
        outgoingQuote = ResolvedMessageQuoteStyle(s.outgoingMessagePreviewStyle ?? .init(), own: true,
                                                  theme: theme, colorScheme: colorScheme)
        reaction = ResolvedMessageReactionStyle(s.reactionStyle ?? .init(), theme: theme, colorScheme: colorScheme)
        threadIndicator = ResolvedThreadIndicatorStyle(s.threadIndicatorStyle ?? .init(), theme: theme,
                                                       colorScheme: colorScheme)
        newMessageIndicator = ResolvedNewMessageIndicatorStyle(s.newMessageIndicatorStyle ?? .init(), theme: theme,
                                                               colorScheme: colorScheme)
        paginationSpinnerColor = CometChatColorScheme.color(
            CometChatPalette.color(.messageListSpinner, colorScheme == .dark ? .dark : .light))
        // `primary` follows the brand, so the alpha stays on the token rather than in a palette
        // constant (the constants are fixed colours).
        highlightColor = c.primary.opacity(0.25)
    }

    /// The bubble container's style for `alignment`.
    public func bubble(_ alignment: MessageAlignment) -> ResolvedMessageBubbleStyle {
        switch alignment {
        case .incoming: incoming
        case .outgoing: outgoing
        case .centred: centred
        }
    }
}
