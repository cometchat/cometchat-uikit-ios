import SwiftUI
import CometChatCore

// The collaborative bubble's content style (bubbles.md §4.12, B4): sparse, nested on
// `MessageBubbleStyle` as `collaborativeBubbleStyle`, so the list's incoming and outgoing styles each
// carry one — Compose's `CometChatMessageBubbleStyle.collaborativeBubbleStyle` (read at
// `InternalContentRenderer.kt:1527`). Android's names (`style/CometChatCollaborativeBubbleStyle.kt:61-71`,
// a `TextStyle` as a `Font`), every one read by Compose's bubble (`CometChatCollaborativeBubble.kt:168-278`);
// v5's values (`CollaborativeBubbleStyle.swift:34-78`, `CometChatCollaborativeBubble.swift:15-56`). The
// container — background, corner, border — is the row's.

public struct CollaborativeBubbleStyle: Equatable, Sendable {
    /// Default v5's `neutral900` incoming, `white` outgoing (`CollaborativeBubbleStyle.swift:66`, `:73`).
    public var titleTextColor: Color?
    /// Default v5's Body medium (`:34`).
    public var titleTextFont: Font?
    /// Default v5's `neutral600` incoming, `white` outgoing (`:67`, `:74`).
    public var subtitleTextColor: Color?
    /// Default v5's Caption2 regular (`:36`).
    public var subtitleTextFont: Font?
    /// The 32 pt glyph beside the title. Default v5's `primary` incoming, `white` outgoing (`:40-43`, `:76`).
    public var iconTint: Color?
    /// Open's text. Default v5's `primary` incoming, `white` outgoing (`:48-51`, `:75`).
    public var buttonTextColor: Color?
    /// Default v5's Body medium (`:45`).
    public var buttonTextFont: Font?
    /// The line above Open. Default v5's black 40 % on both sides — the colour v5 draws, not its
    /// never-read `dividerTint` (`CometChatCollaborativeBubble.swift:53`).
    public var separatorColor: Color?
    /// The banner's border. Default none — Compose's `0.dp` (`CometChatCollaborativeBubbleStyle.kt:137`);
    /// v5 draws none.
    public var imageStrokeWidth: CGFloat?
    /// Default clear (`CometChatCollaborativeBubbleStyle.kt:138`).
    public var imageStrokeColor: Color?
    /// The banner's corner. Default v5's `r2` (`CometChatCollaborativeBubble.swift:16`).
    public var imageCornerRadius: CGFloat?

    public init(titleTextColor: Color? = nil, titleTextFont: Font? = nil, subtitleTextColor: Color? = nil,
                subtitleTextFont: Font? = nil, iconTint: Color? = nil, buttonTextColor: Color? = nil,
                buttonTextFont: Font? = nil, separatorColor: Color? = nil, imageStrokeWidth: CGFloat? = nil,
                imageStrokeColor: Color? = nil, imageCornerRadius: CGFloat? = nil) {
        self.titleTextColor = titleTextColor; self.titleTextFont = titleTextFont
        self.subtitleTextColor = subtitleTextColor; self.subtitleTextFont = subtitleTextFont
        self.iconTint = iconTint
        self.buttonTextColor = buttonTextColor; self.buttonTextFont = buttonTextFont
        self.separatorColor = separatorColor
        self.imageStrokeWidth = imageStrokeWidth; self.imageStrokeColor = imageStrokeColor
        self.imageCornerRadius = imageCornerRadius
    }

    /// `self`'s values over `base`'s, field by field.
    public func merged(over base: CollaborativeBubbleStyle?) -> CollaborativeBubbleStyle {
        guard let base else { return self }
        return CollaborativeBubbleStyle(
            titleTextColor: titleTextColor ?? base.titleTextColor, titleTextFont: titleTextFont ?? base.titleTextFont,
            subtitleTextColor: subtitleTextColor ?? base.subtitleTextColor,
            subtitleTextFont: subtitleTextFont ?? base.subtitleTextFont,
            iconTint: iconTint ?? base.iconTint,
            buttonTextColor: buttonTextColor ?? base.buttonTextColor,
            buttonTextFont: buttonTextFont ?? base.buttonTextFont,
            separatorColor: separatorColor ?? base.separatorColor,
            imageStrokeWidth: imageStrokeWidth ?? base.imageStrokeWidth,
            imageStrokeColor: imageStrokeColor ?? base.imageStrokeColor,
            imageCornerRadius: imageCornerRadius ?? base.imageCornerRadius)
    }
}

/// The collaborative bubble's style with every value decided, for one side.
package struct ResolvedCollaborativeBubbleStyle: Equatable {
    public let titleTextColor: Color
    public let titleTextFont: Font
    public let subtitleTextColor: Color
    public let subtitleTextFont: Font
    public let iconTint: Color
    public let buttonTextColor: Color
    public let buttonTextFont: Font
    public let separatorColor: Color
    public let imageStrokeWidth: CGFloat
    public let imageStrokeColor: Color
    public let imageCornerRadius: CGFloat

    /// v5's `CollaborativeBubbleStyle(styleType:)` (`CollaborativeBubbleStyle.swift:61-78`). A centred
    /// row has no v5 style — a collaborative message is never centred by default (`MessageAlignment.of`)
    /// — and takes the incoming values.
    public init(_ s: CollaborativeBubbleStyle, alignment: MessageAlignment, theme: CometChatTheme,
                colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme), t = theme.typography
        let outgoing = alignment == .outgoing
        titleTextColor = s.titleTextColor ?? (outgoing ? c.white : c.neutral900)
        titleTextFont = s.titleTextFont ?? t.bodyMedium
        subtitleTextColor = s.subtitleTextColor ?? (outgoing ? c.white : c.neutral600)
        subtitleTextFont = s.subtitleTextFont ?? t.caption2Regular
        iconTint = s.iconTint ?? (outgoing ? c.white : c.primary)
        buttonTextColor = s.buttonTextColor ?? (outgoing ? c.white : c.primary)
        buttonTextFont = s.buttonTextFont ?? t.bodyMedium
        separatorColor = s.separatorColor ?? CometChatColorScheme.color(
            CometChatPalette.color(.bubbleCollaborativeSeparator, colorScheme == .dark ? .dark : .light))
        imageStrokeWidth = s.imageStrokeWidth ?? 0
        imageStrokeColor = s.imageStrokeColor ?? .clear
        imageCornerRadius = s.imageCornerRadius ?? theme.shapes.small     // r2
    }
}
