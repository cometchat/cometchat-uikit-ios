import SwiftUI
import UIKit
import CometChatCore

// Sparse overrides resolved at render (plan §6.3): every property Optional, so a
// style carries only deliberate changes and theme changes still flow through
// everything it didn't touch.
//
// Compose's names (`chatuikit-compose …/messagecomposer/style/CometChatMessageComposerStyle.kt:58-284`
// at ff3d94b42) with iOS v5's look (appearance spec, plans/ios-uikit-v6-appearance): the
// defaults are v5's compact composer's, every one from the theme's tokens and Core's asset
// catalog. 67 of Compose's 75 properties: the eight `linkDialog…` are removed, since the
// link dialog is the system alert, which takes no styling (spec §4.16, §5). The six
// Compose declares and never reads — `separatorColor`, `sendButtonInactiveIcon`,
// `infoIcon`, `infoIconTint`, `infoStrokeColor`, `infoStrokeWidth` — are applied, as v5
// applies them (spec §5). `aiIcon` / `aiIconTint` resolve and draw the AI button, which
// the composer hides, as Compose does (MC:1626).

/// The message composer's style — Compose's `CometChatMessageComposerStyle` names with
/// iOS v5's defaults. The composer's `style` parameter.
///
/// Sparse: every property is optional, and `nil` follows the theme at render, so a style
/// carries only deliberate changes. ``ResolvedComposerStyle`` fills the gaps. The link
/// dialog and popup are the system alert and take no style. The attachment popup, tray,
/// tile, error alert, suggestion list and sticker keyboard each take a style of their own.
public struct CometChatMessageComposerStyle: Equatable, Sendable {

    // MARK: Container — chrome; material-owned on the glass path (plan D7)

    /// Fill of the composer's outer container. Ignored on the glass path, where the
    /// material owns the background.
    public var backgroundColor: Color?
    /// Border colour of the outer container. Applied on the fallback path only.
    public var strokeColor: Color?
    /// Border width of the outer container; 0 draws none. Applied on the fallback path only.
    public var strokeWidth: CGFloat?
    /// Corner radius of the outer container. Applied on the fallback path only.
    public var cornerRadius: CGFloat?

    // MARK: Compose box — chrome since D7 was amended (2026-10-05); the border and corner
    // are style-owned on both paths, the fill on the fallback path only

    /// Fill of the compose box — the rounded box holding the previews, input, tray,
    /// toolbar and button row. Ignored on the glass path, where the container's material
    /// shows through the field (plan D7 as amended; appearance spec §4.25).
    public var composeBoxBackgroundColor: Color?
    /// Border colour of the compose box; also the rich-text toolbar's dividers.
    public var composeBoxStrokeColor: Color?
    /// Border width of the compose box; 0 draws none.
    public var composeBoxStrokeWidth: CGFloat?
    /// Corner radius of the compose box.
    public var composeBoxCornerRadius: CGFloat?

    // MARK: Separator

    /// The multi-line layout's divider above the button row, and the formatting toolbar's
    /// border. Default `strokeLight`.
    public var separatorColor: Color?

    // MARK: Buttons

    /// Glyph of the attachment button, which opens the attachment menu.
    public var attachmentIcon: Image?
    /// Tint of the attachment button's glyph.
    public var attachmentIconTint: Color?
    /// Glyph of the voice-recording (mic) button.
    public var voiceRecordingIcon: Image?
    /// Tint of the voice-recording button's glyph.
    public var voiceRecordingIconTint: Color?
    /// Glyph of the AI button. The composer hides the button, as Compose does (MC:1626);
    /// ``DefaultAuxiliaryButton`` draws it when asked.
    public var aiIcon: Image?
    /// Tint of the AI button's glyph.
    public var aiIconTint: Color?
    /// Glyph of the sticker button while the sticker keyboard is closed.
    public var stickerIcon: Image?
    /// Tint of the sticker button's glyph while the sticker keyboard is closed.
    public var stickerIconTint: Color?
    /// Glyph of the sticker button while the sticker keyboard is open.
    public var stickerActiveIcon: Image?
    /// Tint of the sticker button's glyph while the sticker keyboard is open.
    public var stickerActiveIconTint: Color?
    /// Multi-line `Aa` button (E1; Compose never reaches it — D-2).
    public var richTextToggleIcon: Image?
    /// Tint of the multi-line `Aa` button's glyph (E1; Compose never reaches it).
    public var richTextToggleIconTint: Color?
    /// Tint of the multi-line `Aa` button while the formatting toolbar is shown. The
    /// composer shows the toolbar in place of the row, so this tint is not seen there.
    public var richTextToggleIconActiveTint: Color?

    // MARK: Send button

    /// Glyph of the send button when there is something to send (default v5's `cc-send`).
    /// Agent chat shows a fixed arrow instead.
    public var sendButtonActiveIcon: Image?
    /// Glyph of the send button when there is nothing to send. Default: the active icon.
    public var sendButtonInactiveIcon: Image?
    /// Fill of the send button's circle when there is something to send, and while an
    /// agent is generating (default `primary`); a solid circle, never glass. In agent chat,
    /// unset means v5's `neutral900`.
    public var sendButtonActiveBackgroundColor: Color?
    /// Fill of the send button's circle when there is nothing to send (default `neutral300`,
    /// v5's); a solid circle, never glass. `backgroundColor` does not reach it. In agent chat,
    /// unset means the other shapes' surface in single-line and v5's `neutral300` in multi-line.
    public var sendButtonInactiveBackgroundColor: Color?
    /// Tint of the send button's glyph — send, stop or the agent-chat arrow (default white,
    /// with or without something to send). In agent chat, unset means v5's `neutral50`.
    public var sendButtonIconTint: Color?
    /// Glyph of the send button while an agent is generating.
    public var sendButtonStopIcon: Image?

    // MARK: Edit preview

    /// Colour of the edit preview's title.
    public var editPreviewTitleTextColor: Color?
    /// Font of the edit preview's title.
    public var editPreviewTitleTextStyle: Font?
    /// Colour of the text of the message being edited, in the edit preview.
    public var editPreviewMessageTextColor: Color?
    /// Font of the text of the message being edited, in the edit preview.
    public var editPreviewMessageTextStyle: Font?
    /// Fill of the edit preview.
    public var editPreviewBackgroundColor: Color?
    /// Corner radius of the edit preview.
    public var editPreviewCornerRadius: CGFloat?
    /// Border colour of the edit preview.
    public var editPreviewStrokeColor: Color?
    /// Border width of the edit preview; 0 draws none.
    public var editPreviewStrokeWidth: CGFloat?
    /// Glyph of the edit preview's close button.
    public var editPreviewCloseIcon: Image?
    /// Tint of the edit preview's close button.
    public var editPreviewCloseIconTint: Color?

    // MARK: Reply preview

    /// Colour of the accent bar along the reply preview's leading edge.
    public var messagePreviewSeparatorColor: Color?
    /// Colour of the reply preview's title.
    public var messagePreviewTitleTextColor: Color?
    /// Font of the reply preview's title.
    public var messagePreviewTitleTextStyle: Font?
    /// Colour of the replied-to message's text and media glyph, in the reply preview.
    public var messagePreviewSubtitleTextColor: Color?
    /// Font of the replied-to message's text, in the reply preview.
    public var messagePreviewSubtitleTextStyle: Font?
    /// Fill of the reply preview.
    public var messagePreviewBackgroundColor: Color?
    /// Corner radius of the reply preview.
    public var messagePreviewCornerRadius: CGFloat?
    /// Border colour of the reply preview.
    public var messagePreviewStrokeColor: Color?
    /// Border width of the reply preview; 0 draws none.
    public var messagePreviewStrokeWidth: CGFloat?
    /// Glyph of the reply preview's close button.
    public var messagePreviewCloseIcon: Image?
    /// Tint of the reply preview's close button.
    public var messagePreviewCloseIconTint: Color?

    // MARK: Info row

    /// Glyph at the start of the info row. Default `info.circle`.
    public var infoIcon: Image?
    /// Tint of the info row's glyph. Default `error`.
    public var infoIconTint: Color?
    /// Colour of the info row's message — the mention-limit notice.
    public var infoTextColor: Color?
    /// Font of the info row's message.
    public var infoTextStyle: Font?
    /// Fill of the info row.
    public var infoBackgroundColor: Color?
    /// Corner radius of the info row.
    public var infoCornerRadius: CGFloat?
    /// Border colour of the info row. Default clear.
    public var infoStrokeColor: Color?
    /// Border width of the info row; 0, the default, draws none.
    public var infoStrokeWidth: CGFloat?

    // MARK: Input

    /// Colour of the text typed in the input.
    public var inputTextColor: Color?
    /// Font of the text typed in the input. A `UIFont`, not a `Font`: the input is a
    /// `UITextView` (plan D6), and a SwiftUI `Font` cannot be turned into one. Scaled
    /// with Dynamic Type on the body curve, unless it is already a scaled type-scale font.
    public var inputTextStyle: UIFont?
    /// Colour of the input's placeholder.
    public var inputPlaceholderColor: Color?
    /// Font of the input's placeholder. A `UIFont`, for the same reason as
    /// `inputTextStyle` — the placeholder is drawn by the text view, so its metrics match
    /// the text's.
    public var inputPlaceholderStyle: UIFont?

    // MARK: Rich-text toolbar

    /// Fill of the rich-text formatting toolbar.
    public var richTextToolbarBackgroundColor: Color?
    /// Tint of a formatting button's glyph while its format is off.
    public var richTextToolbarIconTint: Color?
    /// Tint of a formatting button's glyph while its format is on.
    public var richTextToolbarActiveIconTint: Color?
    /// Highlight behind a formatting button while its format is on.
    public var richTextToolbarActiveIconBackgroundColor: Color?
    /// Glyph of the formatting toolbar's close button, shown in the multi-line layout
    /// (E1; Compose never reaches it).
    public var formattingToolbarCloseIcon: Image?
    /// Tint of the formatting toolbar's close button (E1; Compose never reaches it).
    public var formattingToolbarCloseIconTint: Color?

    /// A style that changes nothing — every property `nil`, so the theme applies throughout.
    public init() {}
}

// MARK: - Resolution

/// ``CometChatMessageComposerStyle`` resolved: every `nil` filled from the theme for one
/// colour scheme, render path and Dynamic Type size. The composer's public sub-views —
/// the send, attachment and auxiliary buttons, the multi-line button row, the edit and
/// reply previews and the formatting toolbar — take this.
///
/// Resolved once per `body`, so call sites never repeat `??` chains. Every style property
/// has a field, and so does every colour the composer draws that the style does not name
/// (the draft's inline code, code block, link, blockquote bar and mentions; the agent-chat
/// send button; the toolbar's border and dividers; the info row's divider) — each v5's
/// (appearance spec §4).
public struct ResolvedComposerStyle {
    // Container
    /// Fill of the outer container (default v5's: `background3` light, `background2` dark);
    /// not drawn when `chromeBackgroundIsMaterial`.
    public let backgroundColor: Color
    /// Border colour of the outer container (default clear); not drawn when `chromeBackgroundIsMaterial`.
    public let strokeColor: Color
    /// Border width of the outer container (default 0, no border); not drawn when `chromeBackgroundIsMaterial`.
    public let strokeWidth: CGFloat
    /// Corner radius of the outer container (default 0); not applied when `chromeBackgroundIsMaterial`.
    public let cornerRadius: CGFloat
    // Compose box
    /// Fill of the compose box (default `background1`).
    public let composeBoxBackgroundColor: Color
    /// Border colour of the compose box (default `strokeDefault`).
    public let composeBoxStrokeColor: Color
    /// Border width of the compose box (default 1); 0 draws none.
    public let composeBoxStrokeWidth: CGFloat
    /// Corner radius of the compose box (default 8).
    public let composeBoxCornerRadius: CGFloat
    // Separator
    /// The multi-line divider above the button row, and the formatting toolbar's border
    /// (default `strokeLight`).
    public let separatorColor: Color
    // Buttons
    /// Glyph of the attachment button (default `plus.circle`).
    public let attachmentIcon: Image
    /// Tint of the attachment button's glyph (default `iconTintSecondary`).
    public let attachmentIconTint: Color
    /// Glyph of the voice-recording button (default `mic`).
    public let voiceRecordingIcon: Image
    /// Tint of the voice-recording button's glyph (default `iconTintSecondary`).
    public let voiceRecordingIconTint: Color
    /// Glyph of the AI button (default v5's `cc-ai`). The composer hides the button.
    public let aiIcon: Image
    /// Tint of the AI button's glyph (default `iconTintSecondary`).
    public let aiIconTint: Color
    /// Glyph of the sticker button while the keyboard is closed (default v5's `cc-sticker`).
    public let stickerIcon: Image
    /// Tint of the sticker button while the keyboard is closed (default `iconTintSecondary`).
    public let stickerIconTint: Color
    /// Glyph of the sticker button while the keyboard is open (default `cc-sticker`, as v5 —
    /// only the tint changes).
    public let stickerActiveIcon: Image
    /// Tint of the sticker button while the keyboard is open (default `primary`).
    public let stickerActiveIconTint: Color
    /// Glyph of the multi-line `Aa` button (default `cc-rich-text-toggle`).
    public let richTextToggleIcon: Image
    /// Tint of the `Aa` button while the formatting toolbar is hidden (default `iconTintSecondary`).
    public let richTextToggleIconTint: Color
    /// Tint of the `Aa` button while the formatting toolbar is shown (default `primary`).
    public let richTextToggleIconActiveTint: Color
    // Send
    /// Glyph of the send button when active, outside agent chat (default v5's `cc-send`).
    public let sendButtonActiveIcon: Image
    /// Glyph of the send button when inactive, outside agent chat (default the active icon).
    public let sendButtonInactiveIcon: Image
    /// Fill of the send button's circle when active or generating (default `primary`).
    public let sendButtonActiveBackgroundColor: Color
    /// Fill of the multi-line send disc when there is nothing to send (default `background4`).
    /// The single-line circle defaults to `neutral300`, v5's.
    public let sendButtonInactiveBackgroundColor: Color
    /// Tint of the send and stop glyphs (default `primaryButtonIconTint`).
    public let sendButtonIconTint: Color
    /// Glyph of the send button while an agent is generating (default `cc-ai-stop`).
    public let sendButtonStopIcon: Image
    /// The agent-chat send icon — fixed, not a style property (SEND:68): v5's `arrow.up`.
    public let agentSendIcon: Image
    /// Tint of the agent-chat arrow: `sendButtonIconTint` if set, else v5's `neutral50`
    /// (CMCS:127-130).
    public let agentSendIconTint: Color
    /// The agent-chat send circle with something to send: `sendButtonActiveBackgroundColor`
    /// if set, else v5's `neutral900`.
    public let agentSendActiveBackgroundColor: Color
    /// The agent-chat send circle with nothing to send: `sendButtonInactiveBackgroundColor`
    /// if set, else v5's `neutral300`.
    public let agentSendInactiveBackgroundColor: Color
    // Edit preview
    /// Colour of the edit preview's title (default `textPrimary`).
    public let editPreviewTitleTextColor: Color
    /// Font of the edit preview's title (default `bodyRegular`).
    public let editPreviewTitleTextStyle: Font
    /// Colour of the edited message's text in the edit preview (default `textSecondary`).
    public let editPreviewMessageTextColor: Color
    /// Font of the edited message's text in the edit preview (default `caption1Regular`).
    public let editPreviewMessageTextStyle: Font
    /// Fill of the edit preview (default `background3`).
    public let editPreviewBackgroundColor: Color
    /// Corner radius of the edit preview (default 4).
    public let editPreviewCornerRadius: CGFloat
    /// Border colour of the edit preview (default `strokeLight`).
    public let editPreviewStrokeColor: Color
    /// Border width of the edit preview (default 0, no border).
    public let editPreviewStrokeWidth: CGFloat
    /// Glyph of the edit preview's close button (default `xmark`).
    public let editPreviewCloseIcon: Image
    /// Tint of the edit preview's close button (default `iconTintHighlight`).
    public let editPreviewCloseIconTint: Color
    // Reply preview
    /// Colour of the reply preview's leading accent bar (default `primary`).
    public let messagePreviewSeparatorColor: Color
    /// Colour of the reply preview's title (default `textHighlight`).
    public let messagePreviewTitleTextColor: Color
    /// Font of the reply preview's title (default `caption1Medium`).
    public let messagePreviewTitleTextStyle: Font
    /// Colour of the replied-to message's text and media glyph (default `textSecondary`).
    public let messagePreviewSubtitleTextColor: Color
    /// Font of the replied-to message's text (default `caption1Regular`).
    public let messagePreviewSubtitleTextStyle: Font
    /// Fill of the reply preview (default `background3`).
    public let messagePreviewBackgroundColor: Color
    /// Corner radius of the reply preview (default 4).
    public let messagePreviewCornerRadius: CGFloat
    /// Border colour of the reply preview (default `strokeLight`).
    public let messagePreviewStrokeColor: Color
    /// Border width of the reply preview (default 0, no border).
    public let messagePreviewStrokeWidth: CGFloat
    /// Glyph of the reply preview's close button (default `xmark`).
    public let messagePreviewCloseIcon: Image
    /// Tint of the reply preview's close button (default `iconTintSecondary`).
    public let messagePreviewCloseIconTint: Color
    /// Tint of the reply preview's type glyph — v5's `iconTintSecondary` (appearance spec
    /// 12.15). Not a style property: Compose's preview has no glyph.
    public let messagePreviewTypeIconTint: Color
    // Info row
    /// Glyph of the mention-limit info row (default `info.circle`).
    public let infoIcon: Image
    /// Tint of the info row's glyph (default `error`).
    public let infoIconTint: Color
    /// Colour of the mention-limit info row's message (default `error`).
    public let infoTextColor: Color
    /// Font of the mention-limit info row's message (default `caption1Regular`).
    public let infoTextStyle: Font
    /// Fill of the mention-limit info row (default `background2`).
    public let infoBackgroundColor: Color
    /// Corner radius of the mention-limit info row (default 0).
    public let infoCornerRadius: CGFloat
    /// Border colour of the info row (default clear).
    public let infoStrokeColor: Color
    /// Border width of the info row (default 0, no border).
    public let infoStrokeWidth: CGFloat
    /// The info row's top divider — v5's `neutral900` (LFV:30-36); not a style property.
    public let infoDividerColor: Color
    // Input
    /// Colour of the typed text (default `textPrimary`).
    public let inputTextColor: Color
    /// Font of the typed text, scaled to `contentSizeCategory` (default the type scale's
    /// `bodyRegular`, 14). A code block takes a monospaced font at its point size.
    public let inputTextStyle: UIFont
    /// Colour of the input's placeholder (default `textTertiary`).
    public let inputPlaceholderColor: Color
    /// Font of the input's placeholder, scaled to `contentSizeCategory` (default `bodyRegular`).
    public let inputPlaceholderStyle: UIFont
    // The draft's formats — v5's composer (not style properties)
    /// Inline code's text (`extendedPrimary700`, RTFM:176-181).
    public let inlineCodeTextColor: Color
    /// Inline code's character background (`neutral300`).
    public let inlineCodeBackgroundColor: Color
    /// Inline code's border — none in v5 (clear).
    public let inlineCodeBorderColor: Color
    /// A code block's text (`neutral900`).
    public let codeBlockTextColor: Color
    /// A code block's box (v5's fixed #F5F5F5 / #2C2C2E, CMCS:36-66).
    public let codeBlockBackgroundColor: Color
    /// A code block's 1-pt border (v5's fixed #E8E8E8 / #3A3A3C).
    public let codeBlockBorderColor: Color
    /// A link in the draft — v5's system blue (CCMC:2868-2869).
    public let draftLinkColor: Color
    /// The blockquote bar (`primary`, CCMC:68-74).
    public let blockquoteBarColor: Color
    /// A mention of someone else in the draft (`primary`, MENT:26-35).
    public let mentionColor: Color
    /// A mention of the logged-in user, or of everyone, in the draft (`warning`, MENT:26-35).
    public let selfMentionColor: Color
    // Toolbar
    /// Fill of the rich-text formatting toolbar (default `background2`).
    public let richTextToolbarBackgroundColor: Color
    /// The formatting toolbar's 1-pt border, all round — `separatorColor` (RTTS:15-16).
    public let richTextToolbarStrokeColor: Color
    /// Width of the formatting toolbar's border (1).
    public let richTextToolbarStrokeWidth: CGFloat
    /// The formatting toolbar's group dividers (`neutral400`, RTTS:34-36).
    public let richTextToolbarDividerColor: Color
    /// Tint of a formatting button while its format is off (default `iconTintSecondary`).
    public let richTextToolbarIconTint: Color
    /// Tint of a formatting button while its format is on (default `textPrimary`).
    public let richTextToolbarActiveIconTint: Color
    /// Highlight behind a formatting button while its format is on (default `background4`).
    public let richTextToolbarActiveIconBackgroundColor: Color
    /// Glyph of the formatting toolbar's close button (default `cc-close`).
    public let formattingToolbarCloseIcon: Image
    /// Tint of the formatting toolbar's close button (default `iconTintSecondary`).
    public let formattingToolbarCloseIconTint: Color
    /// Whether the container's background is Liquid Glass — `GlassRendering`'s answer
    /// (plan D7), so on iOS 18–25 it is `false` whatever the render path says. When
    /// true, `backgroundColor`, `strokeColor`, `strokeWidth` and `cornerRadius` are
    /// not applied: the material owns the container.
    public let chromeBackgroundIsMaterial: Bool
    // The `.singleLine` shapes (ENG-57383; `ComposerSingleLineLayout.swift`) — not API.
    /// What the style set for the shapes, and only that.
    package let surfaceStyle: ComposerSurfaceStyle<Color>
    /// The theme's fill and hairline for a shape on the fallback path, and the toolbar's border.
    package let surfaceFill: Color
    package let surfaceStroke: Color
    package let surfaceToolbarStroke: Color
    /// The edit and reply cards' own `editPreview…` / `messagePreview…` fill, outline and corner.
    package let editCardOverride: ComposerSurfaceStyle<Color>.Override
    package let replyCardOverride: ComposerSurfaceStyle<Color>.Override
    /// The `+` glyph — `attachmentIcon`, else `plus`.
    package let shapeAttachmentIcon: Image
    /// The send glyph — `sendButtonActiveIcon` / `sendButtonInactiveIcon`, else v5's `cc-send`
    /// (ENG-57720).
    package let shapeSendActiveIcon: Image
    package let shapeSendInactiveIcon: Image
    /// The send circle's fill with nothing to send: `sendButtonInactiveBackgroundColor`, else
    /// v5's `neutral300` (ENG-57720).
    package let shapeSendInactiveFill: Color
    /// The send glyph's tint, with or without something to send: `sendButtonIconTint`, else
    /// v5's white (ENG-57720).
    package let shapeSendIconTint: Color
    /// Agent chat's inactive arrow tint: `sendButtonIconTint`, else white on a custom fill,
    /// else the other shapes' `iconTintSecondary`.
    package let agentSendInactiveIconTint: Color

    /// Resolves `s` against `theme`.
    ///
    /// - Parameters:
    ///   - s: The sparse style; each `nil` takes the theme's default.
    ///   - colorScheme: Which of the theme's palettes the colours come from.
    ///   - renderPath: With `reduceTransparency`, decides `chromeBackgroundIsMaterial`.
    ///   - reduceTransparency: When true, the container is never Liquid Glass.
    ///   - contentSizeCategory: The Dynamic Type size `inputTextStyle` and
    ///     `inputPlaceholderStyle` are scaled to.
    public init(_ s: CometChatMessageComposerStyle, theme: CometChatTheme, colorScheme: ColorScheme,
                renderPath: RenderPath, reduceTransparency: Bool = false,
                contentSizeCategory: UIContentSizeCategory = .large) {
        let c = theme.colors(for: colorScheme)
        let t = theme.typography
        let isDark = colorScheme == .dark
        func constant(_ k: CometChatPalette.Constant) -> Color {
            CometChatColorScheme.color(CometChatPalette.color(k, isDark ? .dark : .light))
        }
        // Container — v5 (CMCS:14-20): backgroundColor03 light, backgroundColor02 dark; no
        // border, no corner.
        backgroundColor = s.backgroundColor ?? (isDark ? c.background2 : c.background3)
        strokeColor = s.strokeColor ?? .clear
        strokeWidth = s.strokeWidth ?? 0
        cornerRadius = s.cornerRadius ?? 0
        // Compose box — background1, strokeDefault, 1, 8 (CMCS:23-26).
        composeBoxBackgroundColor = s.composeBoxBackgroundColor ?? c.background1
        composeBoxStrokeColor = s.composeBoxStrokeColor ?? c.strokeDefault
        composeBoxStrokeWidth = s.composeBoxStrokeWidth ?? 1
        composeBoxCornerRadius = s.composeBoxCornerRadius ?? 8
        separatorColor = s.separatorColor ?? c.strokeLight                     // R:39
        // Buttons — v5's glyphs (CMCS:83-92; R:47-48), tinted iconTintSecondary.
        attachmentIcon = s.attachmentIcon ?? Image(systemName: "plus.circle")
        attachmentIconTint = s.attachmentIconTint ?? c.iconTintSecondary
        voiceRecordingIcon = s.voiceRecordingIcon ?? Image(systemName: "mic")
        voiceRecordingIconTint = s.voiceRecordingIconTint ?? c.iconTintSecondary
        aiIcon = s.aiIcon ?? Image(.ai)
        aiIconTint = s.aiIconTint ?? c.iconTintSecondary
        stickerIcon = s.stickerIcon ?? Image(.sticker)
        stickerIconTint = s.stickerIconTint ?? c.iconTintSecondary
        stickerActiveIcon = s.stickerActiveIcon ?? Image(.sticker)            // CCMC:3802, no swap
        stickerActiveIconTint = s.stickerActiveIconTint ?? c.primary
        richTextToggleIcon = s.richTextToggleIcon ?? Image(.richTextToggle)
        richTextToggleIconTint = s.richTextToggleIconTint ?? c.iconTintSecondary
        richTextToggleIconActiveTint = s.richTextToggleIconActiveTint ?? c.primary
        // Send — `cc-send` on primary / background4, white (CMCS:72-80); the stop is
        // Android's (CSend:59).
        sendButtonActiveIcon = s.sendButtonActiveIcon ?? Image(.send)
        sendButtonInactiveIcon = s.sendButtonInactiveIcon ?? sendButtonActiveIcon
        sendButtonActiveBackgroundColor = s.sendButtonActiveBackgroundColor ?? c.primary
        sendButtonInactiveBackgroundColor = s.sendButtonInactiveBackgroundColor ?? c.background4
        sendButtonIconTint = s.sendButtonIconTint ?? c.primaryButtonIconTint
        sendButtonStopIcon = s.sendButtonStopIcon ?? Image(.aiStop)
        // Agent chat — v5's agentic send button (CMCS:127-130; CCMC:850-864).
        agentSendIcon = Image(systemName: "arrow.up")
        agentSendIconTint = s.sendButtonIconTint ?? c.neutral50
        agentSendActiveBackgroundColor = s.sendButtonActiveBackgroundColor ?? c.neutral900
        agentSendInactiveBackgroundColor = s.sendButtonInactiveBackgroundColor ?? c.neutral300
        // Edit preview — v5's regular composer (MCS:53-73).
        editPreviewTitleTextColor = s.editPreviewTitleTextColor ?? c.textPrimary
        editPreviewTitleTextStyle = s.editPreviewTitleTextStyle ?? t.bodyRegular
        editPreviewMessageTextColor = s.editPreviewMessageTextColor ?? c.textSecondary
        editPreviewMessageTextStyle = s.editPreviewMessageTextStyle ?? t.caption1Regular
        editPreviewBackgroundColor = s.editPreviewBackgroundColor ?? c.background3
        editPreviewCornerRadius = s.editPreviewCornerRadius ?? 4
        editPreviewStrokeColor = s.editPreviewStrokeColor ?? c.strokeLight
        editPreviewStrokeWidth = s.editPreviewStrokeWidth ?? 0
        editPreviewCloseIcon = s.editPreviewCloseIcon ?? Image(systemName: "xmark")
        editPreviewCloseIconTint = s.editPreviewCloseIconTint ?? c.iconTintHighlight
        // Reply preview — v5's message preview (MPS:12-29; CMP:198).
        messagePreviewSeparatorColor = s.messagePreviewSeparatorColor ?? c.primary
        messagePreviewTitleTextColor = s.messagePreviewTitleTextColor ?? c.textHighlight
        messagePreviewTitleTextStyle = s.messagePreviewTitleTextStyle ?? t.caption1Medium
        messagePreviewSubtitleTextColor = s.messagePreviewSubtitleTextColor ?? c.textSecondary
        messagePreviewSubtitleTextStyle = s.messagePreviewSubtitleTextStyle ?? t.caption1Regular
        messagePreviewBackgroundColor = s.messagePreviewBackgroundColor ?? c.background3
        messagePreviewCornerRadius = s.messagePreviewCornerRadius ?? 4
        messagePreviewStrokeColor = s.messagePreviewStrokeColor ?? c.strokeLight
        messagePreviewStrokeWidth = s.messagePreviewStrokeWidth ?? 0
        messagePreviewCloseIcon = s.messagePreviewCloseIcon ?? Image(systemName: "xmark")
        messagePreviewCloseIconTint = s.messagePreviewCloseIconTint ?? c.iconTintSecondary
        messagePreviewTypeIconTint = c.iconTintSecondary
        // Info row — v5 (CMCS:117-121; R:81-83; LFV:30-62).
        infoIcon = s.infoIcon ?? Image(systemName: "info.circle")
        infoIconTint = s.infoIconTint ?? c.error
        infoTextColor = s.infoTextColor ?? c.error
        infoTextStyle = s.infoTextStyle ?? t.caption1Regular
        infoBackgroundColor = s.infoBackgroundColor ?? c.background2
        infoCornerRadius = s.infoCornerRadius ?? 0
        infoStrokeColor = s.infoStrokeColor ?? .clear
        infoStrokeWidth = s.infoStrokeWidth ?? 0
        infoDividerColor = c.neutral900
        // Input — textPrimary / bodyRegular; placeholder textTertiary / bodyRegular (CMCS:30-33),
        // on the type scale's curve (uncapped). A custom font is scaled unless it is
        // already one of the scale's (scaling a scaled font throws).
        let traits = UITraitCollection(preferredContentSizeCategory: contentSizeCategory)
        let body = CometChatTypeScale.scaledFont(.bodyRegular, family: t.family, traits: traits)
        inputTextColor = s.inputTextColor ?? c.textPrimary
        inputTextStyle = s.inputTextStyle.map { CometChatTypeScale.scaledIfNeeded($0, traits: traits) } ?? body
        inputPlaceholderColor = s.inputPlaceholderColor ?? c.textTertiary
        inputPlaceholderStyle = s.inputPlaceholderStyle.map { CometChatTypeScale.scaledIfNeeded($0, traits: traits) }
            ?? body
        // The draft's formats — v5's (RTFM:176-188; CMCS:36-66; CCMC:68-74, 2868; MENT:26-35).
        inlineCodeTextColor = c.extendedPrimary700
        inlineCodeBackgroundColor = c.neutral300
        inlineCodeBorderColor = .clear
        codeBlockTextColor = c.neutral900
        codeBlockBackgroundColor = constant(.composerCodeBlockBackground)
        codeBlockBorderColor = constant(.composerCodeBlockBorder)
        draftLinkColor = constant(.composerDraftLink)
        blockquoteBarColor = c.primary
        mentionColor = c.primary
        selfMentionColor = c.warning
        // Toolbar — v5's (RTTS:14-36).
        richTextToolbarBackgroundColor = s.richTextToolbarBackgroundColor ?? c.background2
        richTextToolbarStrokeColor = separatorColor
        richTextToolbarStrokeWidth = 1
        richTextToolbarDividerColor = c.neutral400
        richTextToolbarIconTint = s.richTextToolbarIconTint ?? c.iconTintSecondary
        richTextToolbarActiveIconTint = s.richTextToolbarActiveIconTint ?? c.textPrimary
        richTextToolbarActiveIconBackgroundColor = s.richTextToolbarActiveIconBackgroundColor ?? c.background4
        formattingToolbarCloseIcon = s.formattingToolbarCloseIcon ?? Image(.close)
        formattingToolbarCloseIconTint = s.formattingToolbarCloseIconTint ?? c.iconTintSecondary
        chromeBackgroundIsMaterial = GlassRendering.isMaterial(renderPath: renderPath,
                                                               reduceTransparency: reduceTransparency)
        // The `.singleLine` shapes: only the values set, so the rule can tell a choice from a
        // default (an explicit fill replaces glass; ENG-57383 §4).
        typealias O = ComposerSurfaceStyle<Color>.Override
        surfaceStyle = ComposerSurfaceStyle(
            backgroundColor: s.backgroundColor, strokeColor: s.strokeColor, strokeWidth: s.strokeWidth,
            cornerRadius: s.cornerRadius, separatorColor: s.separatorColor,
            overrides: [
                .input: O(fill: s.composeBoxBackgroundColor, strokeColor: s.composeBoxStrokeColor,
                          strokeWidth: s.composeBoxStrokeWidth, cornerRadius: s.composeBoxCornerRadius),
                .sendInactive: O(fill: s.sendButtonInactiveBackgroundColor),
                .sendActive: O(fill: s.sendButtonActiveBackgroundColor),
                .agentSendInactive: O(fill: s.sendButtonInactiveBackgroundColor),
                .toolbar: O(fill: s.richTextToolbarBackgroundColor),
            ])
        editCardOverride = O(fill: s.editPreviewBackgroundColor, strokeColor: s.editPreviewStrokeColor,
                             strokeWidth: s.editPreviewStrokeWidth, cornerRadius: s.editPreviewCornerRadius)
        replyCardOverride = O(fill: s.messagePreviewBackgroundColor, strokeColor: s.messagePreviewStrokeColor,
                              strokeWidth: s.messagePreviewStrokeWidth, cornerRadius: s.messagePreviewCornerRadius)
        surfaceFill = c.background1
        surfaceStroke = c.strokeDefault
        surfaceToolbarStroke = separatorColor
        shapeAttachmentIcon = s.attachmentIcon ?? Image(systemName: "plus")
        // v5's send button (`MessageComposerStyle.swift:24-33`, origin/dev-v5): `custom-send`,
        // white, on `primaryColor` / `neutralColor300` (ENG-57720).
        shapeSendActiveIcon = s.sendButtonActiveIcon ?? Image(.send)
        shapeSendInactiveIcon = s.sendButtonInactiveIcon ?? shapeSendActiveIcon
        shapeSendInactiveFill = s.sendButtonInactiveBackgroundColor ?? c.neutral300
        shapeSendIconTint = s.sendButtonIconTint ?? c.white
        agentSendInactiveIconTint = ComposerSingleLineRules.inactiveSendGlyphTint(
            explicit: s.sendButtonIconTint,
            hasCustomFill: (s.sendButtonInactiveBackgroundColor ?? s.backgroundColor) != nil,
            onCustomFill: c.primaryButtonIconTint, onShape: c.iconTintSecondary)
    }
}

extension ResolvedComposerStyle {
    /// A `.singleLine` shape's surface at a screen scale (`ComposerSurfaceStyle.surface`).
    package func surface(_ shape: ComposerShape, displayScale: CGFloat) -> ComposerSurface<Color> {
        surfaceStyle.surface(shape, isMaterial: chromeBackgroundIsMaterial, defaults: surfaceDefaults(displayScale))
    }

    /// The preview cards' surface: their own fill, outline and corner first, then the shapes'.
    package func cardSurface(edit: Bool, displayScale: CGFloat) -> ComposerSurface<Color> {
        var style = surfaceStyle
        style.overrides[.card] = edit ? editCardOverride : replyCardOverride
        return style.surface(.card, isMaterial: chromeBackgroundIsMaterial, defaults: surfaceDefaults(displayScale))
    }

    private func surfaceDefaults(_ displayScale: CGFloat) -> ComposerSurfaceStyle<Color>.Defaults {
        .init(fill: surfaceFill, stroke: surfaceStroke, toolbarStroke: surfaceToolbarStroke,
              activeSendFill: sendButtonActiveBackgroundColor, inactiveSendFill: shapeSendInactiveFill,
              hairline: ComposerMetrics.hairline(scale: displayScale))
    }

    /// The compose box's own fill.
    ///
    /// Plan D7 as amended (Ashfaq, 2026-10-05): the **whole** composer is glass on iOS 26, so
    /// the compose box is chrome too. It does not take a material of its own — the composer is
    /// **one** glass surface, the container's, and a second one over it would be glass on glass
    /// (spec §4.24's own reasoning). The box instead drops its fill, which is what a glass
    /// surface owes (§4.22, §4.23), and the container's material shows through the field: that
    /// is what makes the message content visible behind the text view. Appearance spec §4.25.
    ///
    /// It is the container's flag, not a second gate — `chromeBackgroundIsMaterial` is
    /// `GlassRendering.isMaterial(renderPath:reduceTransparency:)` and nothing else — so the
    /// two can never disagree. On the `.fallback` path, under Reduce Transparency and on every
    /// iOS 18–25 device this is `composeBoxBackgroundColor`, v5's `background1`, unchanged.
    var composeBoxFill: Color {
        chromeBackgroundIsMaterial ? .clear : composeBoxBackgroundColor
    }

    /// The compose box's outline width, and ``composeBoxShapeRadius`` its corner — **both
    /// dropped on the glass path** (spec §4.25a, 2026-10-05).
    ///
    /// Row 25.3 kept them: the box takes no material, so there is no new edge to carry its own,
    /// and without the outline the field was judged invisible. **Ashfaq overruled that twice**
    /// on seeing it on device — in dark mode the 1-pt `strokeDefault` outline and r8 read as a
    /// rounded, bordered plate inset from the screen edges with the composer's glass behind it,
    /// which is the layer he asked to have removed: "the composer's own glass should be the
    /// only surface, running edge to edge, with nothing drawn beneath it".
    ///
    /// Measured before the change, iPhone 17 Pro / iOS 26.5, dark, both toolkits: the box's
    /// interior and the container's margin sample the **same** colour (#1A1A1A), so no fill had
    /// survived — the plate was the outline and the radius alone.
    ///
    /// Gated on the container's own flag, like every row above, so the box and the container
    /// can never disagree. On the `.fallback` path, under Reduce Transparency and on every
    /// iOS 18–25 device these are v5's 1-pt `strokeDefault` and r8, unchanged.
    var composeBoxOutlineWidth: CGFloat {
        chromeBackgroundIsMaterial ? 0 : composeBoxStrokeWidth
    }

    /// The compose box's corner radius — 0 on the glass path; see ``composeBoxOutlineWidth``.
    var composeBoxShapeRadius: CGFloat {
        chromeBackgroundIsMaterial ? 0 : composeBoxCornerRadius
    }

    // MARK: - The rest of the composer's surfaces (spec §4.25 as extended, 2026-10-05)

    /// Ashfaq, 2026-10-05, on the compose box's branch: "when I say the entire composer I mean
    /// THE ENTIRE COMPOSER. THE STATES and all everything." So every *surface* drawn inside the
    /// container drops its fill on the glass path, exactly as `composeBoxFill` does and for the
    /// same reason — the composer is **one** material, the container's, and an opaque plate laid
    /// over it hides the glass the container just drew. Each of these is derived from
    /// `chromeBackgroundIsMaterial` and nothing else, so no surface can disagree with the
    /// container and no second gate exists.
    ///
    /// What is *not* here, and why (spec §4.25):
    ///   · the send disc and the recorder's send disc — **controls**, not surfaces, so they do
    ///     not drop their fill: a cleared disc is a bare glyph with no tap target. They take an
    ///     interactive glass circle instead (`SendDiscSurface`, `RecorderSendDisc`);
    ///   · the `error` recording dot — a status indicator, solid on both paths;
    ///   · the staged attachment tiles and their badges — content, in the sense the sticker
    ///     keyboard is content: clearing them puts a file name over scrolling bubbles;
    ///   · the active format chip — the owner's call, pending three photographs (§6.3 row 32).
    ///
    /// Borders, separators and dividers are kept on both paths throughout, for the reason
    /// row 25.3 gives for the box's outline: these surfaces take no material, so there is no
    /// new edge to carry their own.

    /// The formatting toolbar's fill — `CometChatRichTextToolbar.swift`, and the multi-line
    /// row's group (`ComposerMultiline.swift`). The 1-pt border and the `neutral400` group
    /// dividers stay: without them the toolbar's glyph row has no edge at all.
    var richTextToolbarFill: Color {
        chromeBackgroundIsMaterial ? .clear : richTextToolbarBackgroundColor
    }

    /// The formatting toolbar's own 1-pt outline, and ``composerRowSeparator`` the 1-pt rule
    /// above the multi-line second row — **both dropped on the glass path** (spec §4.25a).
    ///
    /// These are the "divider line between the input row and the rich-text toolbar" named in
    /// the same instruction that removed the box's outline: the toolbar's border is a full
    /// rectangle drawn *inside* the box, so once the box's outline goes it is the only thing
    /// still ruling a line across the glass. The toolbar's `neutral400` **group** dividers stay
    /// — they separate B/I/U from the link and list groups and carry no plate of their own.
    var richTextToolbarOutlineWidth: CGFloat {
        chromeBackgroundIsMaterial ? 0 : richTextToolbarStrokeWidth
    }

    /// The 1-pt rule above the multi-line second row — clear on the glass path; see
    /// ``richTextToolbarOutlineWidth``. `separatorColor` itself is untouched, so every other
    /// consumer of it is unchanged.
    var composerRowSeparator: Color {
        chromeBackgroundIsMaterial ? .clear : separatorColor
    }

    /// The edit preview's card fill (state 6) — `DefaultEditPreview.swift`. Border kept.
    var editPreviewFill: Color {
        chromeBackgroundIsMaterial ? .clear : editPreviewBackgroundColor
    }

    /// The reply preview's card fill (states 7, 8) — `DefaultReplyPreview.swift`. Border and
    /// the `strokeHighlight` quote bar kept.
    var replyPreviewFill: Color {
        chromeBackgroundIsMaterial ? .clear : messagePreviewBackgroundColor
    }

    /// The mention-limit info row's fill (state 35) — `ComposerMentions.swift`. Its 0.2-pt
    /// `neutral900` top divider is what separates it from the box, so it stays.
    var mentionInfoFill: Color {
        chromeBackgroundIsMaterial ? .clear : infoBackgroundColor
    }

    /// The mention suggestion card's fill (state 20), or `nil` to leave
    /// ``CometChatSuggestionList`` its own resolved fill.
    ///
    /// The card is drawn **inside** the container — `CometChatMessageComposer.body` puts
    /// `suggestionListRegion` in the same `VStack` the container's material backs — so it is a
    /// cleared cut-out, not a second glass surface. It is overridden here rather than through
    /// `CometChatSuggestionListStyle.backgroundColor` on purpose: that property also feeds
    /// `statusIndicatorRingColor`, and clearing it would take the ring off every online user's
    /// avatar dot. The border, the r16 and v5's black-10 % shadow all stay.
    var suggestionCardFill: Color? {
        chromeBackgroundIsMaterial ? .clear : nil
    }
}

// MARK: - The composer's regions read it from the environment (ENG-57715)

/// The style the pure composer resolved in its `body`, for its region views. The composer
/// resolves it once and its regions read that one value where they draw, rather than each
/// level of the view tree taking it, and keeping a copy, as an argument: the copies, kept
/// along one long chain of builders, overflowed a device's main-thread stack in a debug build.
private struct ResolvedComposerStyleKey: EnvironmentKey {
    /// Only a region drawn outside a composer sees this — the default style on the theme's
    /// light palette. The composer always sets the key.
    static var defaultValue: ResolvedComposerStyle {
        ResolvedComposerStyle(.init(), theme: CometChatTheme(), colorScheme: .light, renderPath: .fallback)
    }
}

extension EnvironmentValues {
    /// The resolved style of the composer a region is drawn in (ENG-57715).
    var resolvedComposerStyle: ResolvedComposerStyle {
        get { self[ResolvedComposerStyleKey.self] }
        set { self[ResolvedComposerStyleKey.self] = newValue }
    }
}

extension UIContentSizeCategory {
    /// SwiftUI's `DynamicTypeSize` as UIKit's category — the text view is UIKit, so the
    /// environment's size (which the gallery pins) reaches its font through this.
    init(_ size: DynamicTypeSize) {
        switch size {
        case .xSmall: self = .extraSmall
        case .small: self = .small
        case .medium: self = .medium
        case .large: self = .large
        case .xLarge: self = .extraLarge
        case .xxLarge: self = .extraExtraLarge
        case .xxxLarge: self = .extraExtraExtraLarge
        case .accessibility1: self = .accessibilityMedium
        case .accessibility2: self = .accessibilityLarge
        case .accessibility3: self = .accessibilityExtraLarge
        case .accessibility4: self = .accessibilityExtraExtraLarge
        case .accessibility5: self = .accessibilityExtraExtraExtraLarge
        @unknown default: self = .large
        }
    }
}
