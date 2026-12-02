import SwiftUI

// The input row's default buttons — Compose's `DefaultSecondaryButton`,
// `AnimatedAttachmentButton`, `DefaultAuxiliaryButton` and `StickerButtonVisualState`
// (public in Compose, so public here — surface.md §2.1), drawn as v5 draws them: 24 pt
// buttons holding the glyph at its natural size (`CometChatCompactMessageComposer.swift:167-199`),
// the AI button 32 pt (`CometChatMessageComposer.swift:237-243`).

/// The sticker button's two looks — Compose's `StickerButtonVisualState`.
public enum StickerButtonVisualState: Sendable {
    /// The sticker keyboard is open: the active icon and tint.
    case active
    /// The sticker keyboard is closed: the icon and the secondary tint.
    case inactive
}

/// Compose's `resolveStickerVisualState` — open → active, closed → inactive.
public func resolveStickerVisualState(_ isStickerKeyboardOpen: Bool) -> StickerButtonVisualState {
    isStickerKeyboardOpen ? .active : .inactive
}

/// The attachment button — Compose's `AnimatedAttachmentButton` with v5's look: the icon
/// stays as it is while the menu is open (CCMC:1121-1159; Compose turns it 45°). Only its
/// accessibility label follows the menu.
public struct AnimatedAttachmentButton: View {
    let isExpanded: Bool
    let style: ResolvedComposerStyle
    let onClick: () -> Void

    /// Creates the attachment button.
    ///
    /// - Parameter isExpanded: The attachment menu is open; VoiceOver offers to close it.
    public init(isExpanded: Bool = false, style: ResolvedComposerStyle, onClick: @escaping () -> Void = {}) {
        self.isExpanded = isExpanded; self.style = style; self.onClick = onClick
    }

    /// The 24 pt button holding `attachmentIcon`, tinted `attachmentIconTint`.
    public var body: some View {
        Button(action: onClick) {
            ComposerGlyph(image: style.attachmentIcon, tint: style.attachmentIconTint)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isExpanded ? CometChatStrings.composerCloseAttachments
                                       : CometChatStrings.composerOpenAttachments)
        .accessibilityIdentifier("cometchat.composer.attachment")
    }
}

/// The leading button area — the attachment button only; the mic lives in the
/// auxiliary area (Compose `DefaultSecondaryButton`).
public struct DefaultSecondaryButton: View {
    let hideAttachmentButton: Bool
    let isAttachmentPopupExpanded: Bool
    let style: ResolvedComposerStyle
    let onAttachmentClick: () -> Void

    /// Creates the leading button area.
    ///
    /// - Parameter isAttachmentPopupExpanded: The attachment menu is open; the button
    ///   shows `×`.
    public init(hideAttachmentButton: Bool = false, isAttachmentPopupExpanded: Bool = false,
                style: ResolvedComposerStyle, onAttachmentClick: @escaping () -> Void = {}) {
        self.hideAttachmentButton = hideAttachmentButton
        self.isAttachmentPopupExpanded = isAttachmentPopupExpanded
        self.style = style; self.onAttachmentClick = onAttachmentClick
    }

    /// The attachment button, or nothing when it is hidden.
    public var body: some View {
        if !hideAttachmentButton {
            AnimatedAttachmentButton(isExpanded: isAttachmentPopupExpanded, style: style,
                                     onClick: onAttachmentClick)
        }
    }
}

/// The trailing button area — Compose's `DefaultAuxiliaryButton`: in order, the
/// rich-text toggle, the sticker button, the AI button and the mic. The composer hides
/// the toggle and the AI button always (MC:1624-1627), and shows the mic from a second
/// instance so it can slide out on its own (MC:1644-1661).
public struct DefaultAuxiliaryButton: View {
    let hideRichTextToggle: Bool
    let hideStickersButton: Bool
    let hideAIButton: Bool
    let hideVoiceRecordingButton: Bool
    let isRichTextToolbarExpanded: Bool
    let isStickerKeyboardOpen: Bool
    let style: ResolvedComposerStyle
    let onRichTextToggleClick: () -> Void
    let onStickerClick: () -> Void
    let onAIClick: () -> Void
    let onVoiceRecordClick: () -> Void

    /// Creates the trailing button area. Each button is hidden by its flag; the rich-text
    /// toggle, the AI button and the mic are hidden by default.
    ///
    /// - Parameters:
    ///   - isRichTextToolbarExpanded: The formatting toolbar is shown; the toggle takes
    ///     `richTextToggleIconActiveTint`.
    ///   - isStickerKeyboardOpen: The sticker keyboard is open; the sticker button takes
    ///     its active icon and tint.
    public init(hideRichTextToggle: Bool = true, hideStickersButton: Bool = false,
                hideAIButton: Bool = true, hideVoiceRecordingButton: Bool = true,
                isRichTextToolbarExpanded: Bool = false, isStickerKeyboardOpen: Bool = false,
                style: ResolvedComposerStyle,
                onRichTextToggleClick: @escaping () -> Void = {}, onStickerClick: @escaping () -> Void = {},
                onAIClick: @escaping () -> Void = {}, onVoiceRecordClick: @escaping () -> Void = {}) {
        self.hideRichTextToggle = hideRichTextToggle; self.hideStickersButton = hideStickersButton
        self.hideAIButton = hideAIButton; self.hideVoiceRecordingButton = hideVoiceRecordingButton
        self.isRichTextToolbarExpanded = isRichTextToolbarExpanded
        self.isStickerKeyboardOpen = isStickerKeyboardOpen; self.style = style
        self.onRichTextToggleClick = onRichTextToggleClick; self.onStickerClick = onStickerClick
        self.onAIClick = onAIClick; self.onVoiceRecordClick = onVoiceRecordClick
    }

    /// The visible buttons in a row, 12 pt apart.
    public var body: some View {
        HStack(spacing: 12) {                                   // v5 secondaryStackView: p3
            if !hideRichTextToggle {
                Button(action: onRichTextToggleClick) {
                    ComposerGlyph(image: style.richTextToggleIcon,
                                  tint: isRichTextToolbarExpanded ? style.richTextToggleIconActiveTint
                                                                  : style.richTextToggleIconTint)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isRichTextToolbarExpanded ? CometChatStrings.composerHideFormatting
                                                              : CometChatStrings.composerShowFormatting)
                .accessibilityIdentifier("cometchat.composer.richTextToggle")
            }
            if !hideStickersButton {
                let active = resolveStickerVisualState(isStickerKeyboardOpen) == .active
                Button(action: onStickerClick) {
                    ComposerGlyph(image: active ? style.stickerActiveIcon : style.stickerIcon,
                                  tint: active ? style.stickerActiveIconTint : style.stickerIconTint)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isStickerKeyboardOpen ? CometChatStrings.composerCloseStickers
                                                          : CometChatStrings.composerOpenStickers)
                .accessibilityIdentifier("cometchat.composer.sticker")
            }
            if !hideAIButton {
                Button(action: onAIClick) {
                    ComposerGlyph(image: style.aiIcon, tint: style.aiIconTint, box: ComposerGlyph.aiButtonSize)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(CometChatStrings.composerAIAssistant)
                .accessibilityIdentifier("cometchat.composer.ai")
            }
            if !hideVoiceRecordingButton {
                Button(action: onVoiceRecordClick) {
                    ComposerGlyph(image: style.voiceRecordingIcon, tint: style.voiceRecordingIconTint)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(CometChatStrings.composerRecordVoiceMessage)
                .accessibilityIdentifier("cometchat.composer.mic")
            }
        }
    }
}

/// A glyph in a `box`-pt button, drawn as a `UIButton` draws its image (v5): at its
/// natural size — an asset at its own size, a symbol unconfigured, `symbolFont` (17 pt,
/// not scaled with Dynamic Type) — and shrunk to fit only when it is larger than the box.
/// `fill` draws it at the box's size instead (the toolbar-mode close, spec 9.5).
struct ComposerGlyph: View {
    let image: Image
    let tint: Color
    var box: CGFloat = 24
    var symbolFont: Font = ComposerGlyph.symbolFont
    var fill = false

    /// An unconfigured symbol's size in a v5 `UIButton` — 17 pt, fixed.
    static let symbolFont: Font = .system(size: 17)
    /// v5's AI button (`CometChatMessageComposer.swift:237-243`).
    static let aiButtonSize: CGFloat = 32

    var body: some View {
        Group {
            if fill {
                image.resizable().scaledToFit()
            } else {
                ViewThatFits {
                    image
                    image.resizable().scaledToFit()
                }
            }
        }
        .font(symbolFont)
        .foregroundStyle(tint)
        .frame(width: box, height: box)
        .contentShape(Rectangle())
    }
}
