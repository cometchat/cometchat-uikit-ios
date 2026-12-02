import SwiftUI

// `layoutMode: .multiLine` — states 32 and 33 (plan D1, exception E1).
//
// Compose declares `layoutMode` and never reads it (MC:257), so the behaviour is the
// View toolkit's `MULTI_LINE` (KT:5086-5149, 5251-5287) and the second row is Compose's
// own public, never-called `MultilineButtonRow`:
//
//   compose box
//   ├── …previews, the input row (the text alone — ComposerInputRow.swift), the tray
//   ├── separator                               1 pt, v5's `dividerView`
//   └── second row
//       ├── buttons (default)                    [attachment] [mic] [sticker] [Aa] … [send]
//       └── after `Aa`: [×] + the toolbar        close restores the buttons
//
// What the View toolkit does, and this copies:
//   · the attachment button and `Aa` are always there — they ignore the hide flags and
//     agent chat (KT:5251-5270 sets neither; android-bugs #18);
//   · the mic hides while attachments are staged or when hidden — typed text does not
//     hide it, unlike the single-line row (KT:5267-5268);
//   · the sticker follows its flag, forced in agent chat (KT:5269, 4768-4771);
//   · `Aa` shows the toolbar with no check at all — rich text off or agent chat
//     (KT:1278-1282; android-bugs #80); only `setShowFormattingToolbar` checks, and that
//     setter is UIKit's (KT:5102-5106);
//   · the toolbar replaces the WHOLE buttons group, send included, until × (KT:5257-5264);
//   · the choice outlives a switch to single-line and back (KT:320 is never reset).
//
// Where the View toolkit's answer depends on the order its setters ran — custom slot
// views, the single-line toolbar, the recorder — this layer takes one fixed answer
// (android-bugs D-40, D-42, D-43).
//
// The look is v5's regular composer (`CometChatMessageComposer.swift:43-62, 102-127,
// 558-615`, origin/master-v5): a 1 pt divider in `separatorColor` (`strokeLight`), the
// 48 pt bottom row with 12 pt at the sides. In toolbar mode the row keeps that height and
// padding, and holds the View toolkit's close — `cc-close` at 24 pt in a 40 pt button
// (`cometchat_message_composer.xml:695-701`) — before the toolbar (appearance spec 9.3-9.6).

extension CometChatMessageComposer {

    // MARK: State

    /// The second row shows the toolbar in place of the buttons — the View toolkit's
    /// `isFormattingToolbarVisible` (KT:320), `false` until `Aa` is tapped.
    var isMultilineFormattingToolbarVisible: Bool {
        multilineFormattingToolbarShown ?? seedsMultilineFormattingToolbar
    }

    /// The second row is drawn in multi-line, except while recording: the View toolkit
    /// hides the whole compose box for its recorder (KT:3275), and Compose, whose recorder
    /// replaces only the input row, has no second row (android-bugs D-43).
    var showsMultilineSecondRow: Bool { layoutMode == .multiLine && !isRecording }

    /// Which of the second row's buttons show — KT:5251-5270, as a value.
    struct MultilineRowButtons: Equatable {
        var attachment: Bool
        var mic: Bool
        var sticker: Bool
        var formattingToggle: Bool
        var send: Bool
    }

    /// - Parameters:
    ///   - v: the resolved flags; agent chat has already forced the mic and sticker off.
    ///   - hasStagedAttachments: MC:524's rule, which is the View toolkit's (KT:506-507).
    static func multilineRowButtons(_ v: ComposerVisibility, hasStagedAttachments: Bool) -> MultilineRowButtons {
        MultilineRowButtons(
            attachment: true,                                                   // #18
            mic: !v.hideVoiceRecordingButton && !hasStagedAttachments,          // KT:5267-5268
            sticker: !v.hideStickersButton,                                     // KT:5269
            formattingToggle: true,                                             // #18
            // The View toolkit has no hide flag for send; Compose's row honours its own
            // (MultilineButtonRow.kt:170), which this composer passes on.
            send: !v.hideSendButton)
    }

    // MARK: Actions

    /// `Aa` — KT:1278-1282. No rich-text or agent-chat check (android-bugs #80).
    func multilineFormattingToggleTapped() {
        multilineFormattingToolbarShown = true
    }

    /// × — KT:1291-1295.
    func multilineFormattingToolbarClosed() {
        multilineFormattingToolbarShown = false
    }

    // MARK: Views

    @ViewBuilder
    func multilineSecondRow(_ s: ResolvedComposerStyle, _ v: ComposerVisibility,
                            _ state: MessageComposerInputState, hasContent: Bool) -> some View {
        if showsMultilineSecondRow {
            VStack(spacing: 0) {
                // v5's `dividerView`: 1 pt of `composerSeparatorColor`, whose default is
                // `borderColorLight` (MessageComposerStyle.swift:39) — Compose's
                // `separatorColor` here. Clear on the glass path (spec §4.25a): it is the rule
                // between the input row and the second row, and it went with the box's outline.
                Rectangle()
                    .fill(s.composerRowSeparator)
                    .frame(height: 1)
                    .accessibilityHidden(true)
                if isMultilineFormattingToolbarVisible {
                    multilineToolbarGroup(s, state)
                } else {
                    multilineButtons(s, v, hasContent: hasContent)
                }
            }
        }
    }

    /// State 32 — `MultilineButtonRow`, wired to the composer's own handlers, which are
    /// the single-line row's (KT:1222-1250 and 1268-1290 call the same functions).
    /// The send slot moves here with the send button; the secondary and auxiliary slots
    /// are not drawn in multi-line (android-bugs D-40).
    func multilineButtons(_ s: ResolvedComposerStyle, _ v: ComposerVisibility,
                          hasContent: Bool) -> some View {
        let b = Self.multilineRowButtons(v, hasStagedAttachments: hasStagedAttachments)
        return MultilineButtonRow(
            style: s,
            hideAttachmentButton: !b.attachment,
            hideVoiceRecordingButton: !b.mic,
            hideStickersButton: !b.sticker,
            hideSendButton: !b.send,
            showFormattingToggle: b.formattingToggle,
            isFormattingToggleActive: isMultilineFormattingToolbarVisible,          // KT:5278-5287
            isStickerKeyboardOpen: showStickerKeyboard,
            isSendButtonActive: Self.sendButtonIsActive(hasContent: hasContent,
                                                        enableMultipleAttachments: enableMultipleAttachments,
                                                        tiles: attachmentTiles),
            isAIGenerating: isAIGenerating,
            isAgentChat: isAgentChat,
            isAttachmentPopupExpanded: showAttachmentPopup,
            onAttachmentClick: attachmentTapped,
            onVoiceRecordClick: micTapped,
            onStickerClick: stickerTapped,
            onFormattingToggleClick: multilineFormattingToggleTapped,
            onSendClick: { onSendClick?() },
            sendButtonView: resolvedSendButtonView)
    }

    /// The toolbar-mode close button: a 24 pt glyph in 40 × 40 (8 pt padding) — the View
    /// toolkit's (`cometchat_message_composer.xml:695-701`; spec 9.5).
    static let multilineCloseButtonSize: CGFloat = 40

    /// State 33 — the close button, then the formatting toolbar
    /// (`cometchat_message_composer.xml:682-723`), in the row's 48 pt height and 12 pt side
    /// padding (spec 9.6). The close button is the row's own, as in the View toolkit's
    /// layout (`:694-701`), and takes the two properties Compose never reaches
    /// (android-bugs D-2). The group's background is `richTextToolbarBackgroundColor`,
    /// `background2` by default — both Androids' default (Kotlin style :410-413 via
    /// KT:966-968; `CometChatRichTextToolbar.kt:65`).
    func multilineToolbarGroup(_ s: ResolvedComposerStyle, _ state: MessageComposerInputState) -> some View {
        HStack(spacing: 0) {
            Button(action: multilineFormattingToolbarClosed) {
                ComposerGlyph(image: s.formattingToolbarCloseIcon, tint: s.formattingToolbarCloseIconTint,
                              fill: true)
                    .frame(width: Self.multilineCloseButtonSize, height: Self.multilineCloseButtonSize)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(CometChatStrings.composerHideFormatting)
            .accessibilityIdentifier("cometchat.composer.multilineToolbar.close")

            multilineFormattingToolbar(s, state)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, MultilineButtonRow.leadingPadding)
        .padding(.trailing, MultilineButtonRow.trailingPadding)
        .frame(maxWidth: .infinity, minHeight: MultilineButtonRow.height)
        .background(s.richTextToolbarFill)                      // glass: cleared (spec §4.25)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cometchat.composer.multilineToolbar")
    }

    /// The formats the multi-line row's toolbar shows: all ten, whatever
    /// `enabledFormats` says — `populateMultilineToolbar` builds every button
    /// unconditionally (KT:5144-5245), in Compose's order.
    static let multilineToolbarFormats = Set(RichTextFormat.allCases)

    /// Whether a format button in the multi-line row does anything: `toggleFormat`
    /// returns at once with no format configured (KT:1379-1380). Link is not a toggle —
    /// `showLinkDialog` has no such check (KT:5179, 2349-2350),
    /// so it always opens (android-bugs #80).
    var multilineFormatButtonsAct: Bool { !enabledFormats.isEmpty }

    /// The formatting toolbar in the multi-line row — `composer/formatting`'s
    /// `CometChatRichTextToolbar`, as the View toolkit's row builds it (KT:5144-5245):
    ///   · all ten formats (`multilineToolbarFormats`);
    ///   · no close button of its own — the row's × is before it;
    ///   · the single-line toolbar's active and disabled states and handlers
    ///     (KT:1816-1818 updates both toolbars together);
    ///   · no `trailingToolbarContent` — "not shown in the multiline selection row"
    ///     (KT:5685);
    ///   · Link opens the link dialog, which `richTextToolbarRegion` presents whether or
    ///     not the single-line toolbar shows (D-42).
    @ViewBuilder
    func multilineFormattingToolbar(_ s: ResolvedComposerStyle, _ state: MessageComposerInputState) -> some View {
        let segments = state.segmentController
        let _ = state.version                        // re-read the formats on every edit
        CometChatRichTextToolbar(
            style: s,
            activeFormats: Self.effectiveActiveFormats(segments),
            disabledFormats: Self.effectiveDisabledFormats(segments),
            enabledFormats: Self.multilineToolbarFormats,
            onFormatClick: { format in
                guard multilineFormatButtonsAct else { return }        // KT:1380
                Self.formatClicked(format, segments)
                state.noteChanged()
            },
            onLinkClick: { presentLinkEditor { $0.linkButtonTapped(segments) } })
    }
}

extension CometChatMessageComposer {
    /// The storybook's state 33: the second row starts on the formatting toolbar.
    package func showingMultilineFormattingToolbar() -> CometChatMessageComposer {
        var copy = self
        copy.seedsMultilineFormattingToolbar = true
        return copy
    }
}
