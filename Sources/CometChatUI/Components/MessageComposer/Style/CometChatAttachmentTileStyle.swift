import SwiftUI
import UIKit

/// A staged attachment tile's style — Compose's `CometChatAttachmentTileStyle`
/// (`messagecomposer/style/CometChatAttachmentTileStyle.kt` at ff3d94b42): its 49
/// properties, its names. The composer's `attachmentTileStyle`. The defaults are v5's tray
/// tile (`CometChatAttachmentTileCell.swift`, origin/master-v5; appearance spec 4.14): its
/// tokens, its sizes, and its literal system fonts scaled on the type scale's curve.
///
/// Three tile shapes share it: the square media tile (image, video), the audio card and
/// the document card. Sparse: every property is optional and resolved at render.
public struct CometChatAttachmentTileStyle: Equatable, Sendable {
    // Media tile
    /// The square media tile's side (image, video). Default 72.
    public var mediaTileSize: CGFloat?
    /// The media tile's corner radius. Default 8.
    public var mediaCornerRadius: CGFloat?
    /// The media tile's border; a failed or rejected tile takes `cardErrorStrokeColor`. Default
    /// `strokeDefault`.
    public var mediaStrokeColor: Color?
    /// The media tile's border width; a failed or rejected tile's is 1.5. Default 0.
    public var mediaStrokeWidth: CGFloat?
    // Cards
    /// Corner radius of the document and audio cards. Default 8.
    public var cardCornerRadius: CGFloat?
    /// The document card's fixed width. Default 200.
    public var cardWidth: CGFloat?
    /// Fill of the document and audio cards. Default `background2`.
    public var cardBackgroundColor: Color?
    /// Border of the document and audio cards; a failed or rejected card takes
    /// `cardErrorStrokeColor`. Default `strokeDefault`.
    public var cardStrokeColor: Color?
    /// Border width of the document and audio cards; a failed or rejected card's is 1.5. Default 1.
    public var cardStrokeWidth: CGFloat?
    /// Behind a media tile's thumbnail. Default `background4`.
    public var placeholderColor: Color?
    // The document card's icon container
    /// The document card's square icon container. Default 40.
    public var fileIconSize: CGFloat?
    /// Fill of the document card's icon container. Default `white`.
    public var fileIconBackgroundColor: Color?
    /// Corner radius of the document card's icon container. Default 12.
    public var fileIconCornerRadius: CGFloat?
    /// Border of the document card's icon container. Default `strokeLight`, drawn only with a width.
    public var fileIconStrokeColor: Color?
    /// Border width of the document card's icon container. Default 0.
    public var fileIconStrokeWidth: CGFloat?
    /// The file-type glyph's side inside the container. Default: v5's box, 55 % × 68 % of the
    /// container, the glyph fitted inside.
    public var fileTypeIconSize: CGFloat?
    // The audio card
    /// The audio card's fixed width. Default 200.
    public var audioCardWidth: CGFloat?
    /// The audio card's minimum height; it grows with its text. Default 72.
    public var audioCardHeight: CGFloat?
    /// The audio card's round play/pause button. Default 44.
    public var audioPlayButtonSize: CGFloat?
    /// Fill of the audio card's play/pause button. Default `primary`.
    public var audioPlayButtonColor: Color?
    /// The audio card's play/pause glyph. Default `white`.
    public var audioPlayIconTint: Color?
    /// The seek bar's track. Default `neutral300`.
    public var audioSeekTrackColor: Color?
    /// The seek bar's played part. Default `primary`.
    public var audioSeekFillColor: Color?
    /// The seek bar's knob. Default `white`.
    public var audioSeekKnobColor: Color?
    /// The seek bar knob's border. Default black at 12 % (v5's thumb).
    public var audioSeekKnobStrokeColor: Color?
    /// The audio card's position / duration text. Default `textSecondary`.
    public var audioTimeTextColor: Color?
    /// Font of the audio card's position / duration text. Default the system font at 11,
    /// scaled with Dynamic Type.
    public var audioTimeTextStyle: Font?
    // Labels
    /// The file name on the document and audio cards. Default `textPrimary`.
    public var fileNameTextColor: Color?
    /// Font of the file name on the document and audio cards. Default the system font at 14
    /// semibold, scaled with Dynamic Type.
    public var fileNameTextStyle: Font?
    /// The document card's second line — extension and size ("PDF · 2.4 MB"). Default
    /// `textSecondary`.
    public var fileMetaTextColor: Color?
    /// Font of the document card's second line, and of its error text. Default the system font
    /// at 12, scaled with Dynamic Type.
    public var fileMetaTextStyle: Font?
    // Video
    /// The round badge behind an uploaded video's play glyph. Default black at 45 %.
    public var videoPlayBadgeColor: Color?
    /// An uploaded video's play glyph. Default `white`.
    public var videoPlayIconTint: Color?
    /// The chip behind an uploaded video's duration. Default black at 55 %.
    public var durationLabelColor: Color?
    /// An uploaded video's duration. Default `white`.
    public var durationTextColor: Color?
    /// Font of an uploaded video's duration. Default the system font at 10 semibold, scaled
    /// with Dynamic Type; at the largest sizes it clips in the fixed tile, as Compose's does.
    /// A font set here is used as given.
    public var durationTextStyle: Font?
    // Upload state
    /// The progress ring while uploading. Default `white`.
    public var loadingIndicatorColor: Color?
    /// The scrim over a card's leading slot while uploading or failed. Default black at 55 %.
    public var stateOverlayColor: Color?
    /// The scrim over a media thumbnail while uploading or failed. Default black at 45 %.
    public var mediaDimColor: Color?
    /// The red badge on a failed tile (↻) or a rejected one (!). Default `error`.
    public var errorBadgeColor: Color?
    /// The error badge's glyph. Default `white`.
    public var errorBadgeIconTint: Color?
    /// The border of a failed or rejected tile. Default `error`.
    public var cardErrorStrokeColor: Color?
    /// "Tap to retry" / "Upload failed" on the document and audio cards. Default `error`.
    public var errorTextColor: Color?
    // The corner ✕
    /// The corner ✕'s diameter; its tap target stays 44. Default 20.
    public var cornerBadgeSize: CGFloat?
    /// How far the ✕ sticks out past the body's top-trailing corner. Default 6.
    public var cornerBadgeOverhang: CGFloat?
    /// Fill of the corner ✕. Default `neutral900`.
    public var cornerBadgeBackgroundColor: Color?
    /// The corner ✕'s ring. Default `white`.
    public var cornerBadgeBorderColor: Color?
    /// Width of the corner ✕'s ring. Default 0 — v5's ✕ has none.
    public var cornerBadgeBorderWidth: CGFloat?
    /// The corner ✕'s glyph. Default `neutral50`.
    public var cornerBadgeIconTint: Color?

    /// Creates a tile style; every `nil` property takes its theme default at render.
    public init(mediaTileSize: CGFloat? = nil, mediaCornerRadius: CGFloat? = nil, mediaStrokeColor: Color? = nil,
                mediaStrokeWidth: CGFloat? = nil, cardCornerRadius: CGFloat? = nil, cardWidth: CGFloat? = nil,
                cardBackgroundColor: Color? = nil, cardStrokeColor: Color? = nil, cardStrokeWidth: CGFloat? = nil,
                placeholderColor: Color? = nil, fileIconSize: CGFloat? = nil, fileIconBackgroundColor: Color? = nil,
                fileIconCornerRadius: CGFloat? = nil, fileIconStrokeColor: Color? = nil,
                fileIconStrokeWidth: CGFloat? = nil, fileTypeIconSize: CGFloat? = nil,
                audioCardWidth: CGFloat? = nil, audioCardHeight: CGFloat? = nil,
                audioPlayButtonSize: CGFloat? = nil, audioPlayButtonColor: Color? = nil,
                audioPlayIconTint: Color? = nil, audioSeekTrackColor: Color? = nil,
                audioSeekFillColor: Color? = nil, audioSeekKnobColor: Color? = nil,
                audioSeekKnobStrokeColor: Color? = nil, audioTimeTextColor: Color? = nil,
                audioTimeTextStyle: Font? = nil, fileNameTextColor: Color? = nil, fileNameTextStyle: Font? = nil,
                fileMetaTextColor: Color? = nil, fileMetaTextStyle: Font? = nil, videoPlayBadgeColor: Color? = nil,
                videoPlayIconTint: Color? = nil, durationLabelColor: Color? = nil, durationTextColor: Color? = nil,
                durationTextStyle: Font? = nil, loadingIndicatorColor: Color? = nil,
                stateOverlayColor: Color? = nil, mediaDimColor: Color? = nil, errorBadgeColor: Color? = nil,
                errorBadgeIconTint: Color? = nil, cardErrorStrokeColor: Color? = nil, errorTextColor: Color? = nil,
                cornerBadgeSize: CGFloat? = nil, cornerBadgeOverhang: CGFloat? = nil,
                cornerBadgeBackgroundColor: Color? = nil, cornerBadgeBorderColor: Color? = nil,
                cornerBadgeBorderWidth: CGFloat? = nil, cornerBadgeIconTint: Color? = nil) {
        self.mediaTileSize = mediaTileSize; self.mediaCornerRadius = mediaCornerRadius
        self.mediaStrokeColor = mediaStrokeColor; self.mediaStrokeWidth = mediaStrokeWidth
        self.cardCornerRadius = cardCornerRadius; self.cardWidth = cardWidth
        self.cardBackgroundColor = cardBackgroundColor; self.cardStrokeColor = cardStrokeColor
        self.cardStrokeWidth = cardStrokeWidth; self.placeholderColor = placeholderColor
        self.fileIconSize = fileIconSize; self.fileIconBackgroundColor = fileIconBackgroundColor
        self.fileIconCornerRadius = fileIconCornerRadius; self.fileIconStrokeColor = fileIconStrokeColor
        self.fileIconStrokeWidth = fileIconStrokeWidth; self.fileTypeIconSize = fileTypeIconSize
        self.audioCardWidth = audioCardWidth; self.audioCardHeight = audioCardHeight
        self.audioPlayButtonSize = audioPlayButtonSize; self.audioPlayButtonColor = audioPlayButtonColor
        self.audioPlayIconTint = audioPlayIconTint; self.audioSeekTrackColor = audioSeekTrackColor
        self.audioSeekFillColor = audioSeekFillColor; self.audioSeekKnobColor = audioSeekKnobColor
        self.audioSeekKnobStrokeColor = audioSeekKnobStrokeColor; self.audioTimeTextColor = audioTimeTextColor
        self.audioTimeTextStyle = audioTimeTextStyle; self.fileNameTextColor = fileNameTextColor
        self.fileNameTextStyle = fileNameTextStyle; self.fileMetaTextColor = fileMetaTextColor
        self.fileMetaTextStyle = fileMetaTextStyle; self.videoPlayBadgeColor = videoPlayBadgeColor
        self.videoPlayIconTint = videoPlayIconTint; self.durationLabelColor = durationLabelColor
        self.durationTextColor = durationTextColor; self.durationTextStyle = durationTextStyle
        self.loadingIndicatorColor = loadingIndicatorColor; self.stateOverlayColor = stateOverlayColor
        self.mediaDimColor = mediaDimColor; self.errorBadgeColor = errorBadgeColor
        self.errorBadgeIconTint = errorBadgeIconTint; self.cardErrorStrokeColor = cardErrorStrokeColor
        self.errorTextColor = errorTextColor; self.cornerBadgeSize = cornerBadgeSize
        self.cornerBadgeOverhang = cornerBadgeOverhang; self.cornerBadgeBackgroundColor = cornerBadgeBackgroundColor
        self.cornerBadgeBorderColor = cornerBadgeBorderColor; self.cornerBadgeBorderWidth = cornerBadgeBorderWidth
        self.cornerBadgeIconTint = cornerBadgeIconTint
    }
}

/// ``CometChatAttachmentTileStyle`` resolved against a theme — v5's tray tile's values
/// (appearance spec 4.14) wherever the style is unset.
package struct ResolvedAttachmentTileStyle {
    /// The square media tile's side (image, video).
    public let mediaTileSize: CGFloat
    /// The media tile's corner radius.
    public let mediaCornerRadius: CGFloat
    /// The media tile's border; a failed or rejected tile takes `cardErrorStrokeColor`.
    public let mediaStrokeColor: Color
    /// The media tile's border width.
    public let mediaStrokeWidth: CGFloat
    /// Corner radius of the document and audio cards.
    public let cardCornerRadius: CGFloat
    /// The document card's fixed width.
    public let cardWidth: CGFloat
    /// Fill of the document and audio cards.
    public let cardBackgroundColor: Color
    /// Border of the document and audio cards; a failed or rejected card takes
    /// `cardErrorStrokeColor`.
    public let cardStrokeColor: Color
    /// Border width of the document and audio cards.
    public let cardStrokeWidth: CGFloat
    /// Border width of a failed or rejected tile, media or card — v5's 1.5 (TILE:452-459).
    public let cardErrorStrokeWidth: CGFloat
    /// Behind a media tile's thumbnail.
    public let placeholderColor: Color
    /// The document card's square icon container.
    public let fileIconSize: CGFloat
    /// Fill of the document card's icon container.
    public let fileIconBackgroundColor: Color
    /// Corner radius of the document card's icon container.
    public let fileIconCornerRadius: CGFloat
    /// Border of the document card's icon container.
    public let fileIconStrokeColor: Color
    /// Border width of the document card's icon container.
    public let fileIconStrokeWidth: CGFloat
    /// The width of the file-type glyph's box inside the container.
    public let fileTypeIconSize: CGFloat
    /// The height of the file-type glyph's box — `fileTypeIconSize` when that is set, else
    /// v5's 68 % of the container.
    public let fileTypeIconHeight: CGFloat
    /// The audio card's fixed width.
    public let audioCardWidth: CGFloat
    /// The audio card's minimum height; it grows with its text.
    public let audioCardHeight: CGFloat
    /// The audio card's round play/pause button.
    public let audioPlayButtonSize: CGFloat
    /// Fill of the audio card's play/pause button.
    public let audioPlayButtonColor: Color
    /// The audio card's play/pause glyph.
    public let audioPlayIconTint: Color
    /// The seek bar's track.
    public let audioSeekTrackColor: Color
    /// The seek bar's played part.
    public let audioSeekFillColor: Color
    /// The seek bar's knob.
    public let audioSeekKnobColor: Color
    /// The seek bar knob's border.
    public let audioSeekKnobStrokeColor: Color
    /// The audio card's position / duration text.
    public let audioTimeTextColor: Color
    /// Font of the audio card's position / duration text.
    public let audioTimeTextStyle: Font
    /// The file name on the document and audio cards.
    public let fileNameTextColor: Color
    /// Font of the file name on the document card.
    public let fileNameTextStyle: Font
    /// Font of the file name on the audio card — `fileNameTextStyle`'s value.
    public let audioNameTextStyle: Font
    /// The document card's second line — extension and size ("PDF · 2.4 MB").
    public let fileMetaTextColor: Color
    /// Font of the document card's second line, and of its error text.
    public let fileMetaTextStyle: Font
    /// The round badge behind an uploaded video's play glyph.
    public let videoPlayBadgeColor: Color
    /// An uploaded video's play glyph.
    public let videoPlayIconTint: Color
    /// The chip behind an uploaded video's duration.
    public let durationLabelColor: Color
    /// An uploaded video's duration.
    public let durationTextColor: Color
    /// The chip's font.
    public let durationTextStyle: Font
    /// The progress ring while uploading.
    public let loadingIndicatorColor: Color
    /// The scrim over a card's leading slot while uploading or failed.
    public let stateOverlayColor: Color
    /// The scrim over a media thumbnail while uploading or failed.
    public let mediaDimColor: Color
    /// The red badge on a failed tile (↻) or a rejected one (!).
    public let errorBadgeColor: Color
    /// The error badge's glyph.
    public let errorBadgeIconTint: Color
    /// The error badge's diameter — v5's 24 (TILE:246-252).
    public let errorBadgeSize: CGFloat
    /// The border of a failed or rejected tile.
    public let cardErrorStrokeColor: Color
    /// "Tap to retry" / "Upload failed" on the document and audio cards.
    public let errorTextColor: Color
    /// The corner ✕'s diameter; its tap target stays 44.
    public let cornerBadgeSize: CGFloat
    /// How far the ✕ sticks out past the body's top-trailing corner.
    public let cornerBadgeOverhang: CGFloat
    /// Fill of the corner ✕.
    public let cornerBadgeBackgroundColor: Color
    /// The corner ✕'s ring.
    public let cornerBadgeBorderColor: Color
    /// Width of the corner ✕'s ring.
    public let cornerBadgeBorderWidth: CGFloat
    /// The corner ✕'s glyph.
    public let cornerBadgeIconTint: Color

    /// Resolves `s` against `theme` in `colorScheme`: each `nil` property takes its default.
    public init(_ s: CometChatAttachmentTileStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme)
        let mode: CometChatPalette.Mode = colorScheme == .dark ? .dark : .light
        func constant(_ k: CometChatPalette.Constant) -> Color {
            CometChatColorScheme.color(CometChatPalette.color(k, mode))
        }
        // v5 draws the tile's text in literal system fonts (TILE:62-200), not tokens; each is
        // scaled on the type scale's curve at the theme's Dynamic Type size (spec 4.14).
        let dynamicTypeSize = theme.typography.dynamicTypeSize
        func literal(_ size: CGFloat, _ weight: UIFont.Weight) -> Font {
            Self.literalFont(size: size, weight: weight, dynamicTypeSize: dynamicTypeSize)
        }
        mediaTileSize = s.mediaTileSize ?? 72
        mediaCornerRadius = s.mediaCornerRadius ?? 8
        mediaStrokeColor = s.mediaStrokeColor ?? c.strokeDefault
        mediaStrokeWidth = s.mediaStrokeWidth ?? 0
        cardCornerRadius = s.cardCornerRadius ?? 8
        cardWidth = s.cardWidth ?? 200
        cardBackgroundColor = s.cardBackgroundColor ?? c.background2
        cardStrokeColor = s.cardStrokeColor ?? c.strokeDefault
        cardStrokeWidth = s.cardStrokeWidth ?? 1
        cardErrorStrokeWidth = 1.5
        placeholderColor = s.placeholderColor ?? c.background4
        fileIconSize = s.fileIconSize ?? 40
        fileIconBackgroundColor = s.fileIconBackgroundColor ?? c.white
        fileIconCornerRadius = s.fileIconCornerRadius ?? 12
        fileIconStrokeColor = s.fileIconStrokeColor ?? c.strokeLight
        fileIconStrokeWidth = s.fileIconStrokeWidth ?? 0
        // v5's `FileTypeIconView`: the glyph fitted in 55 % × 68 % of the container (MAB:925-930).
        fileTypeIconSize = s.fileTypeIconSize ?? fileIconSize * 0.55
        fileTypeIconHeight = s.fileTypeIconSize ?? fileIconSize * 0.68
        audioCardWidth = s.audioCardWidth ?? 200
        audioCardHeight = s.audioCardHeight ?? 72
        audioPlayButtonSize = s.audioPlayButtonSize ?? 44
        audioPlayButtonColor = s.audioPlayButtonColor ?? c.primary
        audioPlayIconTint = s.audioPlayIconTint ?? c.white
        audioSeekTrackColor = s.audioSeekTrackColor ?? c.neutral300
        audioSeekFillColor = s.audioSeekFillColor ?? c.primary
        audioSeekKnobColor = s.audioSeekKnobColor ?? c.white
        audioSeekKnobStrokeColor = s.audioSeekKnobStrokeColor ?? Color.black.opacity(0.12)
        audioTimeTextColor = s.audioTimeTextColor ?? c.textSecondary
        audioTimeTextStyle = s.audioTimeTextStyle ?? literal(11, .regular)
        fileNameTextColor = s.fileNameTextColor ?? c.textPrimary
        fileNameTextStyle = s.fileNameTextStyle ?? literal(14, .semibold)
        audioNameTextStyle = fileNameTextStyle
        fileMetaTextColor = s.fileMetaTextColor ?? c.textSecondary
        fileMetaTextStyle = s.fileMetaTextStyle ?? literal(12, .regular)
        videoPlayBadgeColor = s.videoPlayBadgeColor ?? constant(.overlayVideoBadge)
        videoPlayIconTint = s.videoPlayIconTint ?? c.white
        durationLabelColor = s.durationLabelColor ?? constant(.overlayDurationChip)
        durationTextColor = s.durationTextColor ?? c.white
        durationTextStyle = s.durationTextStyle ?? literal(10, .semibold)
        loadingIndicatorColor = s.loadingIndicatorColor ?? c.white
        stateOverlayColor = s.stateOverlayColor ?? constant(.overlayChipDim)
        mediaDimColor = s.mediaDimColor ?? constant(.overlayMediaDim)
        errorBadgeColor = s.errorBadgeColor ?? c.error
        errorBadgeIconTint = s.errorBadgeIconTint ?? c.white
        errorBadgeSize = 24
        cardErrorStrokeColor = s.cardErrorStrokeColor ?? c.error
        errorTextColor = s.errorTextColor ?? c.error
        cornerBadgeSize = s.cornerBadgeSize ?? 20
        cornerBadgeOverhang = s.cornerBadgeOverhang ?? 6
        cornerBadgeBackgroundColor = s.cornerBadgeBackgroundColor ?? c.neutral900
        cornerBadgeBorderColor = s.cornerBadgeBorderColor ?? c.white
        cornerBadgeBorderWidth = s.cornerBadgeBorderWidth ?? 0
        cornerBadgeIconTint = s.cornerBadgeIconTint ?? c.neutral50
    }

    /// The system font at `size` and `weight`, scaled as the type scale scales its tokens —
    /// `UIFontMetrics.default`, uncapped (spec §2) — for `dynamicTypeSize`.
    static func literalFont(size: CGFloat, weight: UIFont.Weight, dynamicTypeSize: DynamicTypeSize) -> Font {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        return Font(UIFontMetrics.default.scaledFont(for: base, compatibleWith: traits))
    }
}
