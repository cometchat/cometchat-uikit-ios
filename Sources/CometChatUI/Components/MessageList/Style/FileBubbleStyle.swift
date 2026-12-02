import SwiftUI
import CometChatCore

// The file bubble's content style (bubbles.md §4.5, B4): sparse, every property Optional, nested
// on `MessageBubbleStyle` so the list's incoming and outgoing styles each carry one — Compose's
// `filesBubbleStyle` / `fileBubbleStyle` (`CometChatMessageBubble.kt:276-279`), one style for both
// layouts, as the media factories take one per kind (B3). Unset values are v5's: the gallery's
// file cards (`GalleryBubbleStyle.swift:103-117`, `CometChatMultiAttachmentBubbles.swift:555-835`)
// for the default layout, the classic `CometChatFileBubble` (`FileBubbleStyle.swift:53-93`) for
// the legacy one. "Download All" has no v5 counterpart and takes Compose's values
// (`CometChatFileBubbleStyle.kt:144-148`).
//
// Not carried: v5's `fileIconTint` (declared, never read — the glyphs draw in their own colours,
// `CometChatMultiAttachmentBubbles.swift:707-708`, `:889-895`) and Compose's icon plate
// (`fileIconBackgroundColor`, `fileIconSize`, `fileIconCornerRadius`), which v5 does not draw.

public struct FileBubbleStyle: Equatable, Sendable {
    /// A card behind each file when there are two or more, and behind the "+N more" toggle.
    /// Default v5's `background2` incoming, white 15 % outgoing (`:104`, MAB `:781-783`). A single
    /// file sits flat on the bubble (MAB `:621-623`; Compose `CometChatFilesBubble.kt:90`).
    public var cardBackground: Color?
    /// The stack's outer corners — the first card's top, the last row's bottom, a lone card's
    /// four. Default v5's `r3` (`containerCornerRadius`, `GalleryBubbleStyle.swift:62`; MAB `:660-675`).
    public var cardCornerLarge: CGFloat?
    /// A middle card's corners. Default v5's `r1` (`fileCardCornerSmall`, `:105`).
    public var cardCornerSmall: CGFloat?
    /// The file name. Default v5's `textPrimary` (gallery) / `neutral900` (classic), `white` outgoing.
    public var nameColor: Color?
    /// Default v5's 15 pt medium (gallery, `:108`) / Body medium (classic, `FileBubbleStyle.swift:56`).
    public var nameFont: Font?
    /// The size line. Default v5's `textSecondary`, white 70 % outgoing (gallery, MAB `:802-804`)
    /// / `neutral600`, `white` outgoing (classic).
    public var metaColor: Color?
    /// Default v5's 13 pt regular (gallery, `:110`) / Caption2 regular (classic, `:62`).
    public var metaFont: Font?
    /// The download glyph. Default v5's `primary`, `white` outgoing (MAB `:813`; `FileBubbleStyle.swift:88-92`).
    public var downloadTint: Color?
    /// The "+N more" / "Show less" toggle's text and chevron. Default v5's `textPrimary`, `white`
    /// outgoing (`:113`, MAB `:644`).
    public var expandColor: Color?
    /// Default v5's 14 pt semibold (`:112`).
    public var expandFont: Font?
    /// The caption under the cards. Default v5's `textPrimary`, `white` outgoing (`:117`, MAB `:1038-1047`).
    public var captionColor: Color?
    /// Default v5's 15 pt regular (`captionFont`, `:116`).
    public var captionFont: Font?
    /// The legacy "Download All" button's fill. Default Compose's `primary` — on an outgoing
    /// bubble the same colour as the bubble (android-bugs.md L137).
    public var downloadAllBackground: Color?
    /// Default Compose's `textColorPrimary`, both sides (L137).
    public var downloadAllTextColor: Color?
    /// Default Compose's Body medium.
    public var downloadAllFont: Font?

    public init(cardBackground: Color? = nil, cardCornerLarge: CGFloat? = nil, cardCornerSmall: CGFloat? = nil,
                nameColor: Color? = nil, nameFont: Font? = nil, metaColor: Color? = nil, metaFont: Font? = nil,
                downloadTint: Color? = nil, expandColor: Color? = nil, expandFont: Font? = nil,
                captionColor: Color? = nil, captionFont: Font? = nil, downloadAllBackground: Color? = nil,
                downloadAllTextColor: Color? = nil, downloadAllFont: Font? = nil) {
        self.cardBackground = cardBackground; self.cardCornerLarge = cardCornerLarge
        self.cardCornerSmall = cardCornerSmall; self.nameColor = nameColor; self.nameFont = nameFont
        self.metaColor = metaColor; self.metaFont = metaFont; self.downloadTint = downloadTint
        self.expandColor = expandColor; self.expandFont = expandFont
        self.captionColor = captionColor; self.captionFont = captionFont
        self.downloadAllBackground = downloadAllBackground; self.downloadAllTextColor = downloadAllTextColor
        self.downloadAllFont = downloadAllFont
    }

    /// `self`'s values over `base`'s, field by field.
    public func merged(over base: FileBubbleStyle?) -> FileBubbleStyle {
        guard let base else { return self }
        return FileBubbleStyle(
            cardBackground: cardBackground ?? base.cardBackground,
            cardCornerLarge: cardCornerLarge ?? base.cardCornerLarge,
            cardCornerSmall: cardCornerSmall ?? base.cardCornerSmall,
            nameColor: nameColor ?? base.nameColor, nameFont: nameFont ?? base.nameFont,
            metaColor: metaColor ?? base.metaColor, metaFont: metaFont ?? base.metaFont,
            downloadTint: downloadTint ?? base.downloadTint,
            expandColor: expandColor ?? base.expandColor, expandFont: expandFont ?? base.expandFont,
            captionColor: captionColor ?? base.captionColor, captionFont: captionFont ?? base.captionFont,
            downloadAllBackground: downloadAllBackground ?? base.downloadAllBackground,
            downloadAllTextColor: downloadAllTextColor ?? base.downloadAllTextColor,
            downloadAllFont: downloadAllFont ?? base.downloadAllFont)
    }
}

/// The file bubble's style with every drawn value decided.
struct ResolvedFileBubbleStyle {
    let cardBackground: Color
    let cardCornerLarge: CGFloat
    let cardCornerSmall: CGFloat
    let nameColor: Color
    let nameFont: Font
    let metaColor: Color
    let metaFont: Font
    let downloadTint: Color
    let expandColor: Color
    let expandFont: Font
    let captionColor: Color
    let captionFont: Font
    let downloadAllBackground: Color
    let downloadAllTextColor: Color
    let downloadAllFont: Font

    /// `s` over v5's default for `alignment` and `layout`. Anything but an outgoing row takes the
    /// incoming palette, as Compose's `else -> incoming()` (`CometChatFilesBubble.kt:66-69`).
    init(_ s: FileBubbleStyle, alignment: MessageAlignment, layout: FileBubbleContent.Layout,
         theme: CometChatTheme, colorScheme: ColorScheme, dynamicTypeSize: DynamicTypeSize) {
        let c = theme.colors(for: colorScheme), t = theme.typography
        let out = alignment == .outgoing
        func constant(_ k: CometChatPalette.Constant) -> Color {
            CometChatColorScheme.color(CometChatPalette.color(k, colorScheme == .dark ? .dark : .light))
        }
        func literal(_ size: CGFloat, _ weight: UIFont.Weight) -> Font {
            ResolvedAttachmentTileStyle.literalFont(size: size, weight: weight, dynamicTypeSize: dynamicTypeSize)
        }
        let legacy = layout == .legacy
        cardBackground = s.cardBackground ?? (out ? constant(.bubbleFileCardOutgoing) : c.background2)
        cardCornerLarge = s.cardCornerLarge ?? theme.shapes.medium        // r3
        cardCornerSmall = s.cardCornerSmall ?? theme.shapes.extraSmall    // r1
        nameColor = s.nameColor ?? (out ? c.white : (legacy ? c.neutral900 : c.textPrimary))
        nameFont = s.nameFont ?? (legacy ? t.bodyMedium : literal(15, .medium))
        metaColor = s.metaColor ?? (out ? (legacy ? c.white : constant(.bubbleFileMetaOutgoing))
                                        : (legacy ? c.neutral600 : c.textSecondary))
        metaFont = s.metaFont ?? (legacy ? t.caption2Regular : literal(13, .regular))
        downloadTint = s.downloadTint ?? (out ? c.white : c.primary)
        expandColor = s.expandColor ?? (out ? c.white : c.textPrimary)
        expandFont = s.expandFont ?? literal(14, .semibold)
        captionColor = s.captionColor ?? (out ? c.white : c.textPrimary)
        captionFont = s.captionFont ?? literal(15, .regular)
        downloadAllBackground = s.downloadAllBackground ?? c.primary
        downloadAllTextColor = s.downloadAllTextColor ?? c.textPrimary
        downloadAllFont = s.downloadAllFont ?? t.bodyMedium
    }
}
