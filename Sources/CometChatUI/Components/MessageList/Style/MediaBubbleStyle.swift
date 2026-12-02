import SwiftUI
import CometChatCore

// The image and video bubbles' content styles (bubbles.md §4.2, §4.3, B4): sparse, every property
// Optional, nested on `MessageBubbleStyle` so the list's incoming and outgoing styles each carry
// one — Compose's `CometChatImagesBubbleStyle` / `CometChatVideosBubbleStyle` content fields
// (`style/CometChatVideosBubbleStyle.kt`), one style per kind for both of its layouts (B3).
// Unset values are v5's gallery (`GalleryBubbleStyle.swift:37-118`,
// `CometChatMultiAttachmentBubbles.swift:320-390`, `:1025-1063`).

/// The image bubble's content style.
public struct ImageBubbleStyle: Equatable, Sendable {
    /// A tile's corner. Default v5's `r2`, `theme.shapes.small` (`GalleryBubbleStyle.swift:66`).
    public var tileCornerRadius: CGFloat?
    /// The gap between tiles, the bubble's colour showing through. Default 3 (`:59`).
    public var gridSpacing: CGFloat?
    /// A tile before its image loads, and after it fails. Default `neutral300` (`:79`).
    public var placeholderColor: Color?
    /// The scrim over the "+N" tile. Default black 45 % (`:82`).
    public var overflowScrimColor: Color?
    /// "+N". Default `white` (`:87`).
    public var overflowTextColor: Color?
    /// "+N". Default 22 pt semibold, scaled (`:90`).
    public var overflowTextFont: Font?
    /// The caption. Default `textPrimary` incoming, `white` outgoing (`:117`,
    /// `CometChatMultiAttachmentBubbles.swift:1038-1046`).
    public var captionColor: Color?
    /// The caption. Default 15 pt regular, scaled (`GalleryBubbleStyle.swift:116`).
    public var captionFont: Font?

    public init(tileCornerRadius: CGFloat? = nil, gridSpacing: CGFloat? = nil, placeholderColor: Color? = nil,
                overflowScrimColor: Color? = nil, overflowTextColor: Color? = nil, overflowTextFont: Font? = nil,
                captionColor: Color? = nil, captionFont: Font? = nil) {
        self.tileCornerRadius = tileCornerRadius; self.gridSpacing = gridSpacing
        self.placeholderColor = placeholderColor; self.overflowScrimColor = overflowScrimColor
        self.overflowTextColor = overflowTextColor; self.overflowTextFont = overflowTextFont
        self.captionColor = captionColor; self.captionFont = captionFont
    }

    /// `self`'s values over `base`'s, field by field.
    public func merged(over base: ImageBubbleStyle?) -> ImageBubbleStyle {
        guard let base else { return self }
        return ImageBubbleStyle(
            tileCornerRadius: tileCornerRadius ?? base.tileCornerRadius, gridSpacing: gridSpacing ?? base.gridSpacing,
            placeholderColor: placeholderColor ?? base.placeholderColor,
            overflowScrimColor: overflowScrimColor ?? base.overflowScrimColor,
            overflowTextColor: overflowTextColor ?? base.overflowTextColor,
            overflowTextFont: overflowTextFont ?? base.overflowTextFont,
            captionColor: captionColor ?? base.captionColor, captionFont: captionFont ?? base.captionFont)
    }
}

/// The video bubble's content style: the image grid's fields, plus the play badge and the
/// duration pill.
public struct VideoBubbleStyle: Equatable, Sendable {
    public var tileCornerRadius: CGFloat?
    public var gridSpacing: CGFloat?
    public var placeholderColor: Color?
    public var overflowScrimColor: Color?
    public var overflowTextColor: Color?
    public var overflowTextFont: Font?
    public var captionColor: Color?
    public var captionFont: Font?
    /// The play badge's circle. Default black 50 % (`CometChatMultiAttachmentBubbles.swift:322`);
    /// the legacy bubble's play button #141414 60 % (`VideoBubbleStyle.swift`).
    public var playBadgeBackground: Color?
    /// The play glyph. Default `white` (`:327`).
    public var playIconTint: Color?
    /// The duration pill. Default black 60 % (`:352`).
    public var durationPillBackground: Color?
    /// The duration. Default `white` (`:343`).
    public var durationTextColor: Color?
    /// The duration. Default 11 pt medium, scaled (`:344`).
    public var durationTextFont: Font?
    /// Whether a tile shows its duration — Compose's `showVideoDuration`, default `true`
    /// (`CometChatVideosBubbleStyle.kt`).
    public var showVideoDuration: Bool?

    public init(tileCornerRadius: CGFloat? = nil, gridSpacing: CGFloat? = nil, placeholderColor: Color? = nil,
                overflowScrimColor: Color? = nil, overflowTextColor: Color? = nil, overflowTextFont: Font? = nil,
                captionColor: Color? = nil, captionFont: Font? = nil, playBadgeBackground: Color? = nil,
                playIconTint: Color? = nil, durationPillBackground: Color? = nil, durationTextColor: Color? = nil,
                durationTextFont: Font? = nil, showVideoDuration: Bool? = nil) {
        self.tileCornerRadius = tileCornerRadius; self.gridSpacing = gridSpacing
        self.placeholderColor = placeholderColor; self.overflowScrimColor = overflowScrimColor
        self.overflowTextColor = overflowTextColor; self.overflowTextFont = overflowTextFont
        self.captionColor = captionColor; self.captionFont = captionFont
        self.playBadgeBackground = playBadgeBackground; self.playIconTint = playIconTint
        self.durationPillBackground = durationPillBackground; self.durationTextColor = durationTextColor
        self.durationTextFont = durationTextFont; self.showVideoDuration = showVideoDuration
    }

    /// `self`'s values over `base`'s, field by field.
    public func merged(over base: VideoBubbleStyle?) -> VideoBubbleStyle {
        guard let base else { return self }
        return VideoBubbleStyle(
            tileCornerRadius: tileCornerRadius ?? base.tileCornerRadius, gridSpacing: gridSpacing ?? base.gridSpacing,
            placeholderColor: placeholderColor ?? base.placeholderColor,
            overflowScrimColor: overflowScrimColor ?? base.overflowScrimColor,
            overflowTextColor: overflowTextColor ?? base.overflowTextColor,
            overflowTextFont: overflowTextFont ?? base.overflowTextFont,
            captionColor: captionColor ?? base.captionColor, captionFont: captionFont ?? base.captionFont,
            playBadgeBackground: playBadgeBackground ?? base.playBadgeBackground,
            playIconTint: playIconTint ?? base.playIconTint,
            durationPillBackground: durationPillBackground ?? base.durationPillBackground,
            durationTextColor: durationTextColor ?? base.durationTextColor,
            durationTextFont: durationTextFont ?? base.durationTextFont,
            showVideoDuration: showVideoDuration ?? base.showVideoDuration)
    }

    /// The image grid's fields — the part both kinds share.
    var imageFields: ImageBubbleStyle {
        ImageBubbleStyle(tileCornerRadius: tileCornerRadius, gridSpacing: gridSpacing, placeholderColor: placeholderColor,
                         overflowScrimColor: overflowScrimColor, overflowTextColor: overflowTextColor,
                         overflowTextFont: overflowTextFont, captionColor: captionColor, captionFont: captionFont)
    }
}

/// A media bubble's style with every drawn value decided — Compose's `MediaGridAppearance`, the
/// type-erased style both grids draw with; an image bubble's video fields are inert
/// (`MultiAttachmentBubbleUtils.kt:188-238`).
struct ResolvedMediaBubbleStyle {
    let tileCornerRadius: CGFloat
    let gridSpacing: CGFloat
    let placeholderColor: Color
    let overflowScrimColor: Color
    let overflowTextColor: Color
    let overflowTextFont: Font
    let captionColor: Color
    let captionFont: Font
    let playBadgeBackground: Color
    let legacyPlayBackground: Color
    let playIconTint: Color
    let durationPillBackground: Color
    let durationTextColor: Color
    let durationTextFont: Font
    let showVideoDuration: Bool
    /// The loading spinner — v5's `iconColorSecondary` (`CometChatMultiAttachmentBubbles.swift:316`).
    let spinnerTint: Color
    /// Behind the legacy bubble's spinner — v5's `neutralColor100` (`CometChatImageBubble.swift:22`).
    let legacyLoadingBackground: Color
    /// The legacy bubble's failed tile — Compose's `backgroundColor3` and `textColorTertiary`
    /// (`CometChatImageBubble.kt:372-383`); v5's classic bubble has no failed state.
    let failedBackground: Color
    let failedTextColor: Color
    let failedTextFont: Font
    let failedMarkFont: Font

    init(image: ImageBubbleStyle?, video: VideoBubbleStyle?, alignment: MessageAlignment,
         theme: CometChatTheme, colorScheme: ColorScheme, dynamicTypeSize: DynamicTypeSize) {
        let c = theme.colors(for: colorScheme)
        func constant(_ k: CometChatPalette.Constant) -> Color {
            CometChatColorScheme.color(CometChatPalette.color(k, colorScheme == .dark ? .dark : .light))
        }
        func literal(_ size: CGFloat, _ weight: UIFont.Weight) -> Font {
            ResolvedAttachmentTileStyle.literalFont(size: size, weight: weight, dynamicTypeSize: dynamicTypeSize)
        }
        let s = image ?? video?.imageFields ?? ImageBubbleStyle()
        tileCornerRadius = s.tileCornerRadius ?? theme.shapes.small                   // r2
        gridSpacing = s.gridSpacing ?? 3
        placeholderColor = s.placeholderColor ?? c.neutral300
        overflowScrimColor = s.overflowScrimColor ?? constant(.bubbleMediaOverflowScrim)
        overflowTextColor = s.overflowTextColor ?? c.white
        overflowTextFont = s.overflowTextFont ?? literal(22, .semibold)
        captionColor = s.captionColor ?? (alignment == .outgoing ? c.white : c.textPrimary)
        captionFont = s.captionFont ?? literal(15, .regular)
        playBadgeBackground = video?.playBadgeBackground ?? constant(.bubbleMediaPlayBadge)
        legacyPlayBackground = video?.playBadgeBackground ?? constant(.bubbleLegacyVideoPlayButton)
        playIconTint = video?.playIconTint ?? c.white
        durationPillBackground = video?.durationPillBackground ?? constant(.bubbleMediaDurationPill)
        durationTextColor = video?.durationTextColor ?? c.white
        durationTextFont = video?.durationTextFont ?? literal(11, .medium)
        // An image grid never draws a duration (`toGridAppearance`, `:218`).
        showVideoDuration = image == nil ? (video?.showVideoDuration ?? true) : false
        spinnerTint = c.iconTintSecondary
        legacyLoadingBackground = c.neutral100
        failedBackground = c.background3
        failedTextColor = c.textTertiary
        failedTextFont = theme.typography.caption1Regular
        failedMarkFont = theme.typography.bodyMedium
    }
}
