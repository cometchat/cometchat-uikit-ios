import UIKit
import CometChatCore

// The UIKit message list's styles — v5's `MessageListStyle`, `MessageBubbleStyle`,
// `GroupActionBubbleStyle`, `CallActionBubbleStyle`, `DateStyle` and `NewMessageIndicatorStyle`
// (origin/master-v5) in UIKit's currency, `@objc` throughout (CometChatUIKit.md §2, §7).
//
// Sparse: every colour and font is optional and falls back to `CometChatUIKitTheme` when the row
// renders, so a later `setBrandColor` reaches every bubble. The defaults are v5's, named in each
// resolver below; no colour token is added (§7).

/// The list's style — v5's `MessageListStyle`, with the six static siblings v5 kept beside it now
/// properties of this one (surface.md §1). `CometChatMessageList.style` is the default each new list
/// copies.
@objc(CometChatMessageListStyle)
@MainActor
public class MessageListStyle: NSObject {
    // The list
    @objc public var backgroundColor: UIColor?
    @objc public var borderColor: UIColor?
    @objc public var borderWidth: CGFloat = 0
    @objc public var cornerRadius: CGFloat = 0
    // State views (v5 `MessageListStyle.swift:18-29`)
    @objc public var emptyStateTitleColor: UIColor?
    @objc public var emptyStateTitleFont: UIFont?
    @objc public var emptyStateSubtitleColor: UIColor?
    @objc public var emptyStateSubtitleFont: UIFont?
    @objc public var errorStateTitleColor: UIColor?
    @objc public var errorStateTitleFont: UIFont?
    @objc public var errorStateSubtitleColor: UIColor?
    @objc public var errorStateSubtitleFont: UIFont?
    /// The thread indicator's glyph — v5's `threadedMessageImage` (`MessageListStyle.swift:32`).
    @objc public var threadedMessageImage: UIImage?
    // Nested — v5's static siblings
    @objc public var messageBubbleStyle = MessageBubbleStyles()
    @objc public var actionBubbleStyle = CometChatActionBubbleStyle()
    @objc public var callActionBubbleStyle = CallActionBubbleStyle()
    @objc public var dateSeparatorStyle = CometChatDateSeparatorStyle()
    @objc public var unreadSeparatorStyle = CometChatUnreadSeparatorStyle()
    @objc public var newMessageIndicatorStyle = NewMessageIndicatorStyle()
    /// The three AI panels — Android's `aiConversationStarterStyle` / `aiSmartRepliesStyle` /
    /// `aiConversationSummaryStyle` on `MessageListStyle`, which `applyStyle` pushes into the
    /// panels, `nil` meaning the panel's default (KML `:879-887`). The list's own
    /// ``CometChatMessageList/conversationStarterStyle`` and its two siblings are the other way in, and
    /// **they win**: a field here styles only a panel the caller has not styled explicitly
    /// (android-bugs.md L246, owner's decision 2026-10-01 — Kotlin has it the other way round).
    @objc public var aiConversationStarterStyle: AIConversationStarterStyle?
    @objc public var aiSmartRepliesStyle: AISmartRepliesStyle?
    @objc public var aiConversationSummaryStyle: AIConversationSummaryStyle?

    @objc public required override init() { super.init() }

    /// An independent copy — each list starts from the static default without sharing it.
    @objc public func makeCopy() -> MessageListStyle {
        let c = Self()
        c.backgroundColor = backgroundColor; c.borderColor = borderColor
        c.borderWidth = borderWidth; c.cornerRadius = cornerRadius
        c.emptyStateTitleColor = emptyStateTitleColor; c.emptyStateTitleFont = emptyStateTitleFont
        c.emptyStateSubtitleColor = emptyStateSubtitleColor; c.emptyStateSubtitleFont = emptyStateSubtitleFont
        c.errorStateTitleColor = errorStateTitleColor; c.errorStateTitleFont = errorStateTitleFont
        c.errorStateSubtitleColor = errorStateSubtitleColor; c.errorStateSubtitleFont = errorStateSubtitleFont
        c.threadedMessageImage = threadedMessageImage
        c.messageBubbleStyle = messageBubbleStyle.makeCopy()
        c.actionBubbleStyle = actionBubbleStyle
        c.callActionBubbleStyle = callActionBubbleStyle
        c.dateSeparatorStyle = dateSeparatorStyle
        c.unreadSeparatorStyle = unreadSeparatorStyle
        c.newMessageIndicatorStyle = newMessageIndicatorStyle
        c.aiConversationStarterStyle = aiConversationStarterStyle
        c.aiSmartRepliesStyle = aiSmartRepliesStyle
        c.aiConversationSummaryStyle = aiConversationSummaryStyle
        return c
    }

    /// The list's background — v5's `background3` (light) / `background2` (dark), as the pure list
    /// resolves it (`CometChatMessageListStyle.swift:94` in CometChatUI).
    func resolvedBackground(_ theme: CometChatUIKitTheme) -> UIColor {
        if let backgroundColor { return backgroundColor }
        // Values, not `self`: the closure runs wherever the colour is resolved (`adaptive`).
        return CometChatUIKitTheme.adaptive(light: theme.background3, dark: theme.background2)
    }
}

/// The incoming and outgoing bubble styles — v5's `CometChatMessageBubble.style` pair
/// (`(incoming:, outgoing:)`), an object so Objective-C can reach both sides.
@objc(CometChatMessageBubbleStyles)
@MainActor
public final class MessageBubbleStyles: NSObject {
    @objc public var incoming = MessageBubbleStyle()
    @objc public var outgoing = MessageBubbleStyle()

    @objc public override init() { super.init() }

    func makeCopy() -> MessageBubbleStyles {
        let c = MessageBubbleStyles()
        c.incoming = incoming.makeCopy()
        c.outgoing = outgoing.makeCopy()
        return c
    }

    func style(for alignment: MessageBubbleAlignment) -> MessageBubbleStyle {
        alignment == .right ? outgoing : incoming
    }
}

/// One side's bubble — v5's `MessageBubbleStyle` (`MessageBubbleStyle.swift:10-40`).
@objc(CometChatMessageBubbleStyle)
@MainActor
public final class MessageBubbleStyle: NSObject {
    @objc public var backgroundColor: UIColor?
    @objc public var borderColor: UIColor?
    @objc public var borderWidth: CGFloat = 0
    /// `-1` takes v5's `r3` (12).
    @objc public var cornerRadius: CGFloat = -1
    /// The sender's name over an incoming bubble in a group — v5's `headerTextColor` / `headerTextFont`.
    @objc public var headerTextColor: UIColor?
    @objc public var headerTextFont: UIFont?
    /// The status line's time — v5's `dateStyle`.
    @objc public var timeTextColor: UIColor?
    @objc public var timeTextFont: UIFont?
    /// The text the built-in bubbles draw.
    @objc public var textColor: UIColor?
    @objc public var textFont: UIFont?
    /// The link colour in text bubbles and link previews.
    @objc public var linkColor: UIColor?
    /// The thread indicator under the bubble — v5's `threadedIndicator…` trio.
    @objc public var threadedIndicatorTextColor: UIColor?
    @objc public var threadedIndicatorTextFont: UIFont?
    @objc public var threadedIndicatorImageTint: UIColor?
    /// The link preview's divider and card stroke — the Kotlin text bubble applies them
    /// (`textbubble/CometChatTextBubble.kt:159`, `:170-171`; android-bugs.md L23).
    @objc public var separatorColor: UIColor?
    @objc public var linkPreviewStrokeColor: UIColor?
    @objc public var linkPreviewStrokeWidth: CGFloat = -1
    /// The tombstone's text and glyph (v5 `DeleteBubbleStyle`).
    @objc public var deleteBubbleTextColor: UIColor?
    @objc public var deleteBubbleTextFont: UIFont?
    @objc public var deleteBubbleIconTint: UIColor?

    @objc public override init() { super.init() }

    func makeCopy() -> MessageBubbleStyle {
        let c = MessageBubbleStyle()
        c.backgroundColor = backgroundColor; c.borderColor = borderColor
        c.borderWidth = borderWidth; c.cornerRadius = cornerRadius
        c.headerTextColor = headerTextColor; c.headerTextFont = headerTextFont
        c.timeTextColor = timeTextColor; c.timeTextFont = timeTextFont
        c.textColor = textColor; c.textFont = textFont; c.linkColor = linkColor
        c.threadedIndicatorTextColor = threadedIndicatorTextColor
        c.threadedIndicatorTextFont = threadedIndicatorTextFont
        c.threadedIndicatorImageTint = threadedIndicatorImageTint
        c.separatorColor = separatorColor; c.linkPreviewStrokeColor = linkPreviewStrokeColor
        c.linkPreviewStrokeWidth = linkPreviewStrokeWidth
        c.deleteBubbleTextColor = deleteBubbleTextColor; c.deleteBubbleTextFont = deleteBubbleTextFont
        c.deleteBubbleIconTint = deleteBubbleIconTint
        return c
    }
}

/// A group action's pill — v5's `GroupActionBubbleStyle` (`GroupActionBubbleStyle.swift:17-35`).
@objc(CometChatActionBubbleStyle)
@MainActor
public final class CometChatActionBubbleStyle: NSObject {
    @objc public var backgroundColor: UIColor?
    @objc public var borderColor: UIColor?
    /// `-1` takes v5's 1 pt.
    @objc public var borderWidth: CGFloat = -1
    /// `-1` takes v5's 11.
    @objc public var cornerRadius: CGFloat = -1
    @objc public var textColor: UIColor?
    @objc public var textFont: UIFont?
    @objc public override init() { super.init() }
}

/// A call's row — v5's `CallActionBubbleStyle` (`CallActionBubbleStyle.swift`).
@objc(CometChatCallActionBubbleStyle)
@MainActor
public final class CallActionBubbleStyle: NSObject {
    @objc public var backgroundColor: UIColor?
    @objc public var borderColor: UIColor?
    @objc public var borderWidth: CGFloat = -1
    @objc public var cornerRadius: CGFloat = -1
    @objc public var textColor: UIColor?
    @objc public var textFont: UIFont?
    @objc public var iconTint: UIColor?
    @objc public var missedCallTextColor: UIColor?
    @objc public var missedCallIconTint: UIColor?
    @objc public var missedCallBackgroundColor: UIColor?
    @objc public override init() { super.init() }
}

/// The date between days and the sticky date — v5's `CometChatDate.style` (`DateStyle.swift:13-18`).
@objc(CometChatDateSeparatorStyle)
@MainActor
public final class CometChatDateSeparatorStyle: NSObject {
    @objc public var textColor: UIColor?
    @objc public var textFont: UIFont?
    @objc public var backgroundColor: UIColor?
    @objc public var borderColor: UIColor?
    @objc public var borderWidth: CGFloat = -1
    @objc public var cornerRadius: CGFloat = -1
    @objc public override init() { super.init() }
}

/// The "New" separator — v5's `UnreadSeparatorCell` colours (`MessageListStyle.swift:62-66`).
@objc(CometChatUnreadSeparatorStyle)
@MainActor
public final class CometChatUnreadSeparatorStyle: NSObject {
    @objc public var textColor: UIColor?
    @objc public var textFont: UIFont?
    @objc public var lineColor: UIColor?
    @objc public override init() { super.init() }
}

/// The new-message indicator — v5's `NewMessageIndicatorStyle`.
@objc(CometChatNewMessageIndicatorStyle)
@MainActor
public final class NewMessageIndicatorStyle: NSObject {
    @objc public var backgroundColor: UIColor?
    @objc public var borderColor: UIColor?
    @objc public var iconTint: UIColor?
    @objc public var badgeBackgroundColor: UIColor?
    @objc public var badgeTextColor: UIColor?
    @objc public var badgeTextFont: UIFont?
    @objc public override init() { super.init() }
}

// MARK: - The AI panels

/// The conversation starter's chips — v5's `AIConversationStarterStyle`
/// (`Components/AI/AI Conversation Starter/AIConversationStarterStyle.swift` at origin/master-v5) and
/// Android's `CometChatAIConversationStarterStyle`. Sparse, as every style here: `nil` takes the
/// theme's value and `-1` the panel's own literal.
@objc(CometChatAIConversationStarterStyle)
@MainActor
public final class AIConversationStarterStyle: NSObject {
    @objc public var textFont: UIFont?
    @objc public var textColor: UIColor?
    @objc public var backgroundColor: UIColor?
    @objc public var borderColor: UIColor?
    @objc public var borderWidth: CGFloat = -1
    /// `-1` takes v5's 15 pt pill (`AIConversationStarterCell.swift`).
    @objc public var cornerRadius: CGFloat = -1
    @objc public var errorViewTextFont: UIFont?
    @objc public var errorViewTextColor: UIColor?
    @objc public override init() { super.init() }
}

/// The smart replies panel — v5's `AISmartRepliesStyle`
/// (`Components/AI/AI Smart Replies/AISmartRepliesStyle.swift`) and Android's
/// `CometChatAISmartRepliesStyle`.
@objc(CometChatAISmartRepliesStyle)
@MainActor
public final class AISmartRepliesStyle: NSObject {
    @objc public var titleTextFont: UIFont?
    @objc public var titleTextColor: UIColor?
    @objc public var cancelButtonImage: UIImage?
    @objc public var cancelButtonImageTintColor: UIColor?
    @objc public var repliesTextFont: UIFont?
    @objc public var repliesTextColor: UIColor?
    @objc public var repliesViewBackgroundColor: UIColor?
    @objc public var repliesViewBorderColor: UIColor?
    @objc public var repliesViewBorderWidth: CGFloat = -1
    @objc public var repliesViewCornerRadius: CGFloat = -1
    @objc public var backgroundColor: UIColor?
    @objc public var borderColor: UIColor?
    @objc public var borderWidth: CGFloat = -1
    /// `-1` takes v5's r4 (16).
    @objc public var cornerRadius: CGFloat = -1
    @objc public var errorViewTextFont: UIFont?
    @objc public var errorViewTextColor: UIColor?
    @objc public override init() { super.init() }
}

/// The conversation summary panel — v5's `AIConversationSummaryStyle`
/// (`Components/AI/AI Summarizer/AIConversationSummaryStyle.swift`) and Android's
/// `CometChatAIConversationSummaryStyle`.
@objc(CometChatAIConversationSummaryStyle)
@MainActor
public final class AIConversationSummaryStyle: NSObject {
    @objc public var titleTextFont: UIFont?
    @objc public var titleTextColor: UIColor?
    @objc public var cancelButtonImage: UIImage?
    @objc public var cancelButtonImageTintColor: UIColor?
    @objc public var summaryTextFont: UIFont?
    @objc public var summaryTextColor: UIColor?
    @objc public var backgroundColor: UIColor?
    @objc public var borderColor: UIColor?
    @objc public var borderWidth: CGFloat = -1
    /// `-1` takes v5's r2 (8).
    @objc public var cornerRadius: CGFloat = -1
    @objc public var errorViewTextFont: UIFont?
    @objc public var errorViewTextColor: UIColor?
    @objc public override init() { super.init() }
}

// MARK: - Resolution

/// A bubble's container and text values with every default decided — v5's defaults per side
/// (bubbles.md §3): incoming `neutral300` with `neutral600` time and `neutral900` text; outgoing
/// `primary` with `white` time and text; corner `r3` (12); sender name `primary` Caption1 medium;
/// time Caption2 regular; text Body regular (`MessageBubbleStyle.swift:135-157`). Centred rows
/// take v5's group-action pill: `background2`, 1 pt `strokeDefault`, corner 11, `textSecondary`
/// Caption1 regular (`GroupActionBubbleStyle.swift:17-35`).
@MainActor
struct ResolvedBubbleStyle {
    var backgroundColor: UIColor
    var borderColor: UIColor
    var borderWidth: CGFloat
    var cornerRadius: CGFloat
    var headerTextColor: UIColor
    var headerTextFont: UIFont
    var timeTextColor: UIColor
    var timeTextFont: UIFont
    var textColor: UIColor
    var textFont: UIFont
    var linkColor: UIColor
    var threadTextColor: UIColor
    var threadTextFont: UIFont
    var threadImageTint: UIColor
    var separatorColor: UIColor
    var linkPreviewStrokeColor: UIColor
    var linkPreviewStrokeWidth: CGFloat
    var deleteTextColor: UIColor
    var deleteTextFont: UIFont
    var deleteIconTint: UIColor
    /// A sticker's black 60 % pill behind the time (bubbles.md §4.10); `nil` elsewhere.
    var timePillBackground: UIColor?
    let alignment: MessageBubbleAlignment

    init(_ s: MessageBubbleStyle?, action: CometChatActionBubbleStyle? = nil, alignment: MessageBubbleAlignment,
         theme t: CometChatUIKitTheme) {
        self.alignment = alignment
        switch alignment {
        case .right:
            backgroundColor = s?.backgroundColor ?? t.primary
            timeTextColor = s?.timeTextColor ?? t.white
            textColor = s?.textColor ?? t.white
            deleteTextColor = s?.deleteBubbleTextColor ?? t.white
            deleteIconTint = s?.deleteBubbleIconTint ?? t.white
            linkColor = s?.linkColor ?? t.white
        case .left:
            backgroundColor = s?.backgroundColor ?? t.neutral300
            timeTextColor = s?.timeTextColor ?? t.neutral600
            textColor = s?.textColor ?? t.neutral900
            deleteTextColor = s?.deleteBubbleTextColor ?? t.neutral600
            deleteIconTint = s?.deleteBubbleIconTint ?? t.neutral600
            linkColor = s?.linkColor ?? t.info
        case .center:
            backgroundColor = action?.backgroundColor ?? t.background2
            timeTextColor = t.textSecondary
            textColor = action?.textColor ?? t.textSecondary
            deleteTextColor = s?.deleteBubbleTextColor ?? t.neutral600
            deleteIconTint = s?.deleteBubbleIconTint ?? t.neutral600
            linkColor = t.info
        }
        if alignment == .center {
            borderColor = action?.borderColor ?? t.strokeDefault
            borderWidth = (action?.borderWidth ?? -1) >= 0 ? action!.borderWidth : 1
            cornerRadius = (action?.cornerRadius ?? -1) >= 0 ? action!.cornerRadius : 11
            textFont = action?.textFont ?? t.caption1Regular
        } else {
            borderColor = s?.borderColor ?? .clear
            borderWidth = s?.borderWidth ?? 0
            cornerRadius = (s?.cornerRadius ?? -1) >= 0 ? s!.cornerRadius : 12     // r3
            textFont = s?.textFont ?? t.bodyRegular
        }
        headerTextColor = s?.headerTextColor ?? t.primary
        headerTextFont = s?.headerTextFont ?? t.caption1Medium
        timeTextFont = s?.timeTextFont ?? t.caption2Regular
        threadTextColor = s?.threadedIndicatorTextColor ?? t.textPrimary
        threadTextFont = s?.threadedIndicatorTextFont ?? t.caption1Regular
        threadImageTint = s?.threadedIndicatorImageTint ?? t.iconTintSecondary
        // Incoming: v5's `neutral400` (`CometChatMessageTranslationStyle.swift:98`). `strokeDefault` is
        // `neutral300`, the incoming bubble's own background, so the line could not be seen (ENG-58015).
        separatorColor = s?.separatorColor ?? (alignment == .right ? t.composerConstant(.messageQuoteOutgoingBackground)
                                                                    : t.neutral400)
        linkPreviewStrokeColor = s?.linkPreviewStrokeColor ?? .clear
        linkPreviewStrokeWidth = (s?.linkPreviewStrokeWidth ?? -1) >= 0 ? s!.linkPreviewStrokeWidth : 0
        deleteTextFont = s?.deleteBubbleTextFont ?? t.bodyRegular
    }
}
