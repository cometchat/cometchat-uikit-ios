import SwiftUI
import CometChatCore

// The reply, reactions and thread regions of a row (plan §4 states 18, 19, 20, 45). Sparse
// overrides, resolved at render against v5's defaults (bubbles.md §3) — v5 is the look,
// Android the behaviour. Paddings are v5 literals named after their v5 token.

/// The quoted message inside a bubble — v5's `MessagePreviewStyle` as its bubble styles set it
/// (`MessageBubbleStyle.swift:139-157`), Android's `incomingMessagePreviewStyle` /
/// `outgoingMessagePreviewStyle`.
public struct MessageQuoteStyle: Equatable, Sendable {
    public var backgroundColor: Color?
    public var cornerRadius: CGFloat?
    public var borderColor: Color?
    public var borderWidth: CGFloat?
    /// The 4 pt bar down the leading edge — v5's `indicatorViewBackgroundColor`.
    public var accentColor: Color?
    /// The quoted sender's name.
    public var titleTextColor: Color?
    public var titleFont: Font?
    /// The quoted message's one line.
    public var subtitleTextColor: Color?
    public var subtitleFont: Font?
    /// The type glyph before the line — v5's `subtitleImageTintColor`.
    public var glyphTint: Color?

    public init(backgroundColor: Color? = nil, cornerRadius: CGFloat? = nil, borderColor: Color? = nil,
                borderWidth: CGFloat? = nil, accentColor: Color? = nil, titleTextColor: Color? = nil,
                titleFont: Font? = nil, subtitleTextColor: Color? = nil, subtitleFont: Font? = nil,
                glyphTint: Color? = nil) {
        self.backgroundColor = backgroundColor; self.cornerRadius = cornerRadius
        self.borderColor = borderColor; self.borderWidth = borderWidth; self.accentColor = accentColor
        self.titleTextColor = titleTextColor; self.titleFont = titleFont
        self.subtitleTextColor = subtitleTextColor; self.subtitleFont = subtitleFont; self.glyphTint = glyphTint
    }
}

package struct ResolvedMessageQuoteStyle: Equatable {
    public let backgroundColor: Color
    public let cornerRadius: CGFloat
    public let borderColor: Color
    public let borderWidth: CGFloat
    public let accentColor: Color
    public let titleTextColor: Color
    public let titleFont: Font
    public let subtitleTextColor: Color
    public let subtitleFont: Font
    public let glyphTint: Color

    /// v5's two presets (`MessageBubbleStyle.swift:139-157`, `MessagePreviewStyle.swift:12-25`).
    /// Other people's messages: `neutral400`, a `strokeHighlight` bar, the name in
    /// `textHighlight`, the line in `textSecondary`, the glyph `iconTintSecondary`. My own: white
    /// 20 % with everything else `white`. Corner `r3`; no border; Caption1 medium over Caption1
    /// regular. `own` is the sender rule, not the bubble's side (android-bugs.md L106).
    public init(_ s: MessageQuoteStyle, own: Bool, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme), t = theme.typography
        if own {
            backgroundColor = s.backgroundColor ?? CometChatColorScheme.color(
                CometChatPalette.color(.messageQuoteOutgoingBackground, colorScheme == .dark ? .dark : .light))
            accentColor = s.accentColor ?? c.white
            titleTextColor = s.titleTextColor ?? c.white
            subtitleTextColor = s.subtitleTextColor ?? c.white
            glyphTint = s.glyphTint ?? c.white
        } else {
            backgroundColor = s.backgroundColor ?? c.neutral400
            accentColor = s.accentColor ?? c.strokeHighlight           // v5 borderColorHighlight
            titleTextColor = s.titleTextColor ?? c.textHighlight        // v5 textColorHighlight
            subtitleTextColor = s.subtitleTextColor ?? c.textSecondary
            glyphTint = s.glyphTint ?? c.iconTintSecondary              // v5 iconColorSecondary
        }
        cornerRadius = s.cornerRadius ?? theme.shapes.medium            // v5 r3
        borderColor = s.borderColor ?? .clear
        borderWidth = s.borderWidth ?? 0
        titleFont = s.titleFont ?? t.caption1Medium
        subtitleFont = s.subtitleFont ?? t.caption1Regular
    }
}

/// A reaction chip under a bubble — v5's `ReactionsStyle` (`ReactionsStyle.swift:14-50`),
/// Android's `reactionStyle`. "Active" is a chip I reacted with, and the "+N" chip when a
/// hidden reaction is mine.
public struct MessageReactionStyle: Equatable, Sendable {
    public var backgroundColor: Color?
    public var borderColor: Color?
    public var borderWidth: CGFloat?
    public var cornerRadius: CGFloat?
    public var emojiFont: Font?
    public var countTextColor: Color?
    public var countFont: Font?
    public var activeBackgroundColor: Color?
    public var activeBorderColor: Color?
    public var activeBorderWidth: CGFloat?
    /// The add-reaction button's glyph — Compose's `iconTintSecondary` (`InternalContentRenderer.kt:2313`).
    public var addReactionIconTint: Color?

    public init(backgroundColor: Color? = nil, borderColor: Color? = nil, borderWidth: CGFloat? = nil,
                cornerRadius: CGFloat? = nil, emojiFont: Font? = nil, countTextColor: Color? = nil,
                countFont: Font? = nil, activeBackgroundColor: Color? = nil, activeBorderColor: Color? = nil,
                activeBorderWidth: CGFloat? = nil, addReactionIconTint: Color? = nil) {
        self.backgroundColor = backgroundColor; self.borderColor = borderColor; self.borderWidth = borderWidth
        self.cornerRadius = cornerRadius; self.emojiFont = emojiFont; self.countTextColor = countTextColor
        self.countFont = countFont; self.activeBackgroundColor = activeBackgroundColor
        self.activeBorderColor = activeBorderColor; self.activeBorderWidth = activeBorderWidth
        self.addReactionIconTint = addReactionIconTint
    }
}

package struct ResolvedMessageReactionStyle: Equatable {
    public let backgroundColor: Color
    public let borderColor: Color
    public let borderWidth: CGFloat
    public let cornerRadius: CGFloat
    public let emojiFont: Font
    public let countTextColor: Color
    public let countFont: Font
    public let activeBackgroundColor: Color
    public let activeBorderColor: Color
    public let activeBorderWidth: CGFloat
    public let addReactionIconTint: Color

    /// v5's defaults: `background1` with a 1.5 pt `background2` border, corner `r3`; mine
    /// `extendedPrimary100` with a 1 pt `extendedPrimary300` border; emoji and count Caption1
    /// regular, the count `textPrimary` (`ReactionsStyle.swift:14-50`, `ReactionsButton.swift:66-78`).
    public init(_ s: MessageReactionStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme), t = theme.typography
        backgroundColor = s.backgroundColor ?? c.background1
        borderColor = s.borderColor ?? c.background2
        borderWidth = s.borderWidth ?? 1.5
        cornerRadius = s.cornerRadius ?? theme.shapes.medium            // v5 r3
        emojiFont = s.emojiFont ?? t.caption1Regular
        countTextColor = s.countTextColor ?? c.textPrimary
        countFont = s.countFont ?? t.caption1Regular
        activeBackgroundColor = s.activeBackgroundColor ?? c.extendedPrimary100
        activeBorderColor = s.activeBorderColor ?? c.extendedPrimary300
        activeBorderWidth = s.activeBorderWidth ?? 1
        addReactionIconTint = s.addReactionIconTint ?? c.iconTintSecondary
    }
}

/// The "N replies" row under a bubble — v5's `threadedIndicator…` on `MessageBubbleStyle`
/// (`MessageBubbleStyle.swift:31-33`), Android's `threadIndicator…` on its bubble style.
public struct ThreadIndicatorStyle: Equatable, Sendable {
    public var textColor: Color?
    public var font: Font?
    public var iconTint: Color?

    public init(textColor: Color? = nil, font: Font? = nil, iconTint: Color? = nil) {
        self.textColor = textColor; self.font = font; self.iconTint = iconTint
    }
}

package struct ResolvedThreadIndicatorStyle: Equatable {
    public let textColor: Color
    public let font: Font
    public let iconTint: Color

    /// v5: Caption1 regular in `textPrimary`, the glyph `iconTintSecondary`
    /// (`MessageBubbleStyle.swift:31-33`).
    public init(_ s: ThreadIndicatorStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme)
        textColor = s.textColor ?? c.textPrimary
        font = s.font ?? theme.typography.caption1Regular
        iconTint = s.iconTint ?? c.iconTintSecondary
    }
}
