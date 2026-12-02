import SwiftUI

// The second row of the multi-line layout — Compose's public `MultilineButtonRow`
// (`ui/MultilineButtonRow.kt`, public there and never called by Compose's composer, so
// public here — surface.md §2.1). Under E1 the composer calls it (plan D1).
//
// Content and order are Compose's, which are the View toolkit's
// (`cometchat_message_composer.xml:612-680`): attachment, mic, sticker, `Aa`, then a
// spacer and send at the trailing edge. The look is v5's regular composer's bottom row
// (`CometChatMessageComposer.swift:123-127, 222-229, 553-597`, origin/master-v5; appearance
// spec 9.4): 48 pt tall, 12 pt in at each side, 24 pt buttons 16 pt apart, the 32 pt send
// circle trailing, all centred vertically.
//
// One addition to Compose's signature, `isFormattingToggleActive` (android-bugs D-41):
// the View toolkit tints `Aa` with `richTextToggleIconActiveTint` while the toolbar
// shows (KT:5278-5287); Compose's row has no input for it.

/// The multi-line layout's button row: attachment, mic, sticker and `Aa` at the leading
/// edge, send at the trailing edge. Each button is hidden by its flag; `Aa` shows only with
/// `showFormattingToggle`.
public struct MultilineButtonRow: View {
    let style: ResolvedComposerStyle
    let hideAttachmentButton: Bool
    let hideVoiceRecordingButton: Bool
    let hideStickersButton: Bool
    let hideSendButton: Bool
    let showFormattingToggle: Bool
    let isFormattingToggleActive: Bool
    let isStickerKeyboardOpen: Bool
    let isSendButtonActive: Bool
    let isAIGenerating: Bool
    let isAgentChat: Bool
    let isAttachmentPopupExpanded: Bool
    let onAttachmentClick: () -> Void
    let onVoiceRecordClick: () -> Void
    let onStickerClick: () -> Void
    let onFormattingToggleClick: () -> Void
    let onSendClick: () -> Void
    let sendButtonView: ComposerSendButtonView?
    let attachmentButtonContent: (() -> AnyView)?

    /// Compose's parameters, in Compose's order and with Compose's defaults.
    ///
    /// - Parameters:
    ///   - showFormattingToggle: whether `Aa` is shown. Compose's default, `false`; the
    ///     composer passes `true` whatever the hide flags (android-bugs #18).
    ///   - isFormattingToggleActive: `Aa` takes `richTextToggleIconActiveTint`.
    ///   - sendButtonView: replaces the default send button, as the composer's slot.
    ///   - attachmentButtonContent: replaces the attachment button (Compose: for anchoring
    ///     the attachment menu).
    public init(style: ResolvedComposerStyle,
                hideAttachmentButton: Bool = false,
                hideVoiceRecordingButton: Bool = false,
                hideStickersButton: Bool = false,
                hideSendButton: Bool = false,
                showFormattingToggle: Bool = false,
                isFormattingToggleActive: Bool = false,
                isStickerKeyboardOpen: Bool = false,
                isSendButtonActive: Bool = false,
                isAIGenerating: Bool = false,
                isAgentChat: Bool = false,
                isAttachmentPopupExpanded: Bool = false,
                onAttachmentClick: @escaping () -> Void = {},
                onVoiceRecordClick: @escaping () -> Void = {},
                onStickerClick: @escaping () -> Void = {},
                onFormattingToggleClick: @escaping () -> Void = {},
                onSendClick: @escaping () -> Void = {},
                sendButtonView: ComposerSendButtonView? = nil,
                attachmentButtonContent: (() -> AnyView)? = nil) {
        self.style = style
        self.hideAttachmentButton = hideAttachmentButton
        self.hideVoiceRecordingButton = hideVoiceRecordingButton
        self.hideStickersButton = hideStickersButton
        self.hideSendButton = hideSendButton
        self.showFormattingToggle = showFormattingToggle
        self.isFormattingToggleActive = isFormattingToggleActive
        self.isStickerKeyboardOpen = isStickerKeyboardOpen
        self.isSendButtonActive = isSendButtonActive
        self.isAIGenerating = isAIGenerating
        self.isAgentChat = isAgentChat
        self.isAttachmentPopupExpanded = isAttachmentPopupExpanded
        self.onAttachmentClick = onAttachmentClick
        self.onVoiceRecordClick = onVoiceRecordClick
        self.onStickerClick = onStickerClick
        self.onFormattingToggleClick = onFormattingToggleClick
        self.onSendClick = onSendClick
        self.sendButtonView = sendButtonView
        self.attachmentButtonContent = attachmentButtonContent
    }

    /// v5's bottom row (`CometChatMessageComposer.swift:123-127`).
    static let height: CGFloat = 48
    /// v5's buttons (`:222-229`).
    static let buttonSize: CGFloat = 24
    /// v5's `CometChatSpacing.Padding.p4` between buttons and between the groups (`:225, 559, 591`).
    static let buttonSpacing: CGFloat = 16
    /// v5's 12 pt to the first button (`:558`).
    static let leadingPadding: CGFloat = 12
    /// v5's 12 pt after send (`:596-598`).
    static let trailingPadding: CGFloat = 12

    /// The buttons in a row at least 48 pt tall.
    public var body: some View {
        HStack(spacing: Self.buttonSpacing) {
            // 1. Attachment
            if !hideAttachmentButton {
                Group {
                    if let attachmentButtonContent {
                        attachmentButtonContent()
                    } else {
                        AnimatedAttachmentButton(isExpanded: isAttachmentPopupExpanded, style: style,
                                                 onClick: onAttachmentClick)
                    }
                }
                .frame(width: Self.buttonSize, height: Self.buttonSize)
            }

            // 2. Mic
            if !hideVoiceRecordingButton {
                glyphButton(style.voiceRecordingIcon, tint: style.voiceRecordingIconTint,
                            label: CometChatStrings.composerRecordVoiceMessage,
                            id: "cometchat.composer.mic", action: onVoiceRecordClick)
            }

            // 3. Sticker
            if !hideStickersButton {
                let active = resolveStickerVisualState(isStickerKeyboardOpen) == .active
                glyphButton(active ? style.stickerActiveIcon : style.stickerIcon,
                            tint: active ? style.stickerActiveIconTint : style.stickerIconTint,
                            label: isStickerKeyboardOpen ? CometChatStrings.composerCloseStickers
                                                         : CometChatStrings.composerOpenStickers,
                            id: "cometchat.composer.sticker", action: onStickerClick)
            }

            // 4. Aa
            if showFormattingToggle {
                glyphButton(style.richTextToggleIcon,
                            tint: isFormattingToggleActive ? style.richTextToggleIconActiveTint
                                                           : style.richTextToggleIconTint,
                            label: isFormattingToggleActive ? CometChatStrings.composerHideFormatting
                                                            : CometChatStrings.composerShowFormatting,
                            id: "cometchat.composer.richTextToggle", action: onFormattingToggleClick)
            }

            Spacer(minLength: 0)

            // 5. Send, trailing
            if !hideSendButton {
                if let sendButtonView {
                    sendButtonView(onSendClick, isSendButtonActive, isAIGenerating)
                } else {
                    DefaultSendButton(isActive: isSendButtonActive, isAIGenerating: isAIGenerating,
                                      isAgentChat: isAgentChat, style: style, onClick: onSendClick)
                }
            }
        }
        .padding(.leading, Self.leadingPadding)
        .padding(.trailing, Self.trailingPadding)
        .frame(maxWidth: .infinity, minHeight: Self.height)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(CometChatStrings.composerActionButtons)
        .accessibilityIdentifier("cometchat.composer.multilineRow")
    }

    private func glyphButton(_ image: Image, tint: Color, label: String, id: String,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ComposerGlyph(image: image, tint: tint, box: Self.buttonSize)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }
}
