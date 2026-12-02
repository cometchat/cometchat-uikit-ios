import SwiftUI

// The input row: `[+] [text … sticker] [mic] [send]` (ENG-57720) — Compose's behaviour
// (MC:1338-1729) in the iOS-standard single-line shapes (ENG-57383): four floating shapes 8 pt
// apart, 12 pt from the screen's edges, aligned to the bottom so they stay by the last line as
// the text grows. The sticker button sits inside the input capsule, at its trailing edge.
//
// Multi-line (E1, D1): the row keeps only the text field — the View toolkit hides the
// attachment, sticker, mic and send views and the secondary layout (KT:5118-5126); the
// buttons move to the second row (`ComposerMultiline.swift`). The buttons are dropped
// from around the text, never the text itself, so the text view is not rebuilt (D2).
// The text takes v5's regular composer insets: 12 pt at the sides, 4 pt above and below
// (`CometChatMessageComposer.swift:102-114`, origin/master-v5).

extension CometChatMessageComposer {

    /// The row's height cap, padding included (MC:1349 `heightIn(max = 200.dp)`).
    static let inputRowMaxHeight: CGFloat = 200
    /// Compose's row padding (MC:1350), which the cap includes.
    static let inputRowCapPadding: CGFloat = 12
    /// The text's own cap: 200 less 12 above and below — 176 (MC:1349-1350).
    static let textMaxHeight: CGFloat = inputRowMaxHeight - 2 * inputRowCapPadding

    /// What the input row draws beside the text, in order — Compose's row
    /// (MC:1353-1729), resolved as a value so the agent-chat rule is unit-testable.
    ///
    /// Agent chat's forced hides (MC:539-541) reach only the **default** buttons, through
    /// `ComposerVisibility`. A custom `secondaryButtonView` is drawn whatever the flags say
    /// (MC:1354-1358), and a custom `auxiliaryButtonView` whenever `hideAuxiliaryButton` is
    /// off (MC:1618-1620) — so both still show in agent chat (android-bugs #90). The send
    /// button stays in agent chat and while generating; only `hideSendButton` removes it.
    ///
    /// ENG-57720: the sticker sits in the input capsule and `auxiliaryButtonView` takes the
    /// mic's place only, so the sticker shows beside a custom auxiliary view.
    /// `hideAuxiliaryButton` still hides the sticker, the mic and the slot together.
    enum RowButton: Equatable, Sendable {
        case secondarySlot, attachment, auxiliarySlot, sticker, mic, sendSlot, send
    }

    static func rowButtons(_ v: ComposerVisibility, hasSecondarySlot: Bool, hasAuxiliarySlot: Bool,
                           hasSendSlot: Bool, micVisible: Bool) -> [RowButton] {
        var b: [RowButton] = []
        if hasSecondarySlot { b.append(.secondarySlot) } else if !v.hideAttachmentButton { b.append(.attachment) }
        if !v.hideAuxiliaryButton {
            if !v.hideStickersButton { b.append(.sticker) }
            if hasAuxiliarySlot { b.append(.auxiliarySlot) } else if micVisible { b.append(.mic) }
        }
        if !v.hideSendButton { b.append(hasSendSlot ? .sendSlot : .send) }
        return b
    }

    /// The row; its text column is a view of its own, over `reference` (ENG-57715).
    @ViewBuilder
    func inputRow(_ s: ResolvedComposerStyle, _ v: ComposerVisibility,
                  _ state: MessageComposerInputState, hasContent: Bool,
                  reference: ComposerReference) -> some View {
        let multiLine = layoutMode == .multiLine
        // `.singleLine` keeps the mic while typing (ENG-57383); `.multiLine` slides it out, as before.
        let micVisible = multiLine
            ? Self.micIsVisible(hideVoiceRecordingButton: v.hideVoiceRecordingButton,
                                hasContent: hasContent, hasStagedAttachments: hasStagedAttachments)
            : ComposerSingleLineRules.micIsVisible(hideVoiceRecordingButton: v.hideVoiceRecordingButton)
        let sendActive = Self.sendButtonIsActive(hasContent: hasContent,
                                                 enableMultipleAttachments: enableMultipleAttachments,
                                                 tiles: attachmentTiles)
        let buttons = Self.rowButtons(v, hasSecondarySlot: resolvedSecondaryButtonView != nil,
                                      hasAuxiliarySlot: resolvedAuxiliaryButtonView != nil,
                                      hasSendSlot: resolvedSendButtonView != nil, micVisible: micVisible)
        // ENG-57720: `[+] [text … sticker] [mic] [send]`, four floating shapes 8 pt apart, 12 pt
        // from the edges, aligned to the bottom so they stay by the last line as the text grows.
        // `.multiLine` keeps the text alone in its row (E1, D1). Only the shapes around the text
        // come and go — the text view keeps its place in the tree (D2).
        HStack(alignment: multiLine ? .center : .bottom, spacing: multiLine ? 0 : ComposerMetrics.shapeSpacing) {
            if !multiLine {
                // [+] — or the secondary slot, which replaces it AND its menu; its lambdas
                // bypass `onAttachmentClick` / `onVoiceRecordingClick` (MC:1354-1358;
                // android-bugs #11) and agent chat (#90).
                if buttons.contains(.secondarySlot), let slot = resolvedSecondaryButtonView {
                    slot({ showAttachmentPopup.toggle() }, { onStartRecording?() })
                } else if buttons.contains(.attachment) {
                    ComposerAttachmentCircle(style: s, isExpanded: showAttachmentPopup, onClick: attachmentTapped)
                }
            }

            // [text … sticker] — one text view per rich-text segment, by POSITION (MC:1521 has
            // no keys), so a clear hands the same view its new segment. Code segments are drawn
            // by `composer/formatting`. In `.singleLine`, inside its capsule, the sticker button
            // after it: flush with the capsule's trailing edge, by the last line as it grows.
            let showsSticker = !multiLine && buttons.contains(.sticker)
            HStack(alignment: .bottom, spacing: 0) {
                ComposerSegmentColumn(reference: reference, state: state)
                    .padding(.leading, multiLine ? 0 : ComposerMetrics.inputLeadingInset)
                    .padding(.trailing, multiLine ? 0 : Self.inputTrailingInset(showsSticker: showsSticker))
                    .frame(maxWidth: .infinity, minHeight: multiLine ? 0 : ComposerMetrics.inputMinHeight)
                if showsSticker {
                    ComposerStickerButton(style: s, isStickerKeyboardOpen: showStickerKeyboard,
                                          onClick: stickerTapped)
                }
            }
            .background {
                if !multiLine { InputCapsuleSurface(style: s) }
            }
            // The capsule as one container, UIKit's `cometchat.composer.shape.input`, so a UI test
            // can find the shape round the text and the sticker. Applied in both layouts — a
            // modifier that came and went with the layout would rebuild the text view (D2).
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(multiLine ? "" : "cometchat.composer.shape.input")

            if !multiLine {
                // [mic] — or the auxiliary slot, in the mic's circle in its place (MC:1618-1663).
                if buttons.contains(.auxiliarySlot), let slot = resolvedAuxiliaryButtonView {
                    AuxiliarySlotCircle(style: s) { slot(user, group, idMap) }
                } else if buttons.contains(.mic) {
                    ComposerMicCircle(style: s, onClick: micTapped)
                }

                // [send] — always shown unless `hideSendButton`. The send slot's content goes in
                // the circle; its `onClick` is gated on neither `isActive` (android-bugs #12) nor
                // `isAIGenerating` (#91): it calls the send whatever the stop icon says
                // (MC:1668-1695).
                if buttons.contains(.sendSlot), let slot = resolvedSendButtonView {
                    ComposerSendCircle(style: s, isActive: sendActive, isAIGenerating: isAIGenerating,
                                       isAgentChat: isAgentChat, onClick: {},
                                       content: slot({ onSendClick?() }, sendActive, isAIGenerating))
                } else if buttons.contains(.send) {
                    ComposerSendCircle<EmptyView>(style: s, isActive: sendActive, isAIGenerating: isAIGenerating,
                                                  isAgentChat: isAgentChat, onClick: { onSendClick?() },
                                                  content: nil)
                }
            }
        }
        .padding(.horizontal, multiLine ? 12 : ComposerMetrics.sideMargin)
        .padding(.vertical, multiLine ? 4 : ComposerMetrics.shapeSpacing)
    }

    /// The text's inset from the input capsule's trailing edge: 4 pt before the sticker button,
    /// else the capsule's 14 (ENG-57720).
    static func inputTrailingInset(showsSticker: Bool) -> CGFloat {
        showsSticker ? ComposerMetrics.inputStickerSpacing : ComposerMetrics.inputTrailingInset
    }

    /// The text's height cap: `.multiLine` keeps Compose's 176; `.singleLine` grows to
    /// `maxLines` lines, then scrolls (ENG-57383 §3).
    func textMaxHeight(_ s: ResolvedComposerStyle) -> CGFloat {
        guard layoutMode == .singleLine else { return Self.textMaxHeight }
        return Self.singleLineTextMaxHeight(lineHeight: s.inputTextStyle.lineHeight, maxLines: maxLines)
    }

    /// `maxLines` lines of text and the text view's 8-pt insets above and below — at least one line.
    static func singleLineTextMaxHeight(lineHeight: CGFloat, maxLines: Int) -> CGFloat {
        ceil(lineHeight * CGFloat(max(maxLines, 1))) + 16
    }

    @ViewBuilder
    func segmentColumn(_ s: ResolvedComposerStyle, _ state: MessageComposerInputState) -> some View {
        let segments = state.segmentController.segments
        let hasContent = state.segmentController.hasContent
        let appearance = textAppearance(s)
        let placeholder = placeholderText ?? CometChatStrings.composerPlaceholder
        let formatsOn = !enabledFormats.isEmpty
        VStack(spacing: 0) {
            ForEach(Array(segments.enumerated()), id: \.offset) { index, segment in
                // Position 0 is always a rich-text segment (every code block has one
                // before it), so the first text view is never rebuilt (D2).
                if let normal = segment as? ComposerSegment.Normal {
                    ComposerTextView(
                        segment: normal,
                        segmentController: state.segmentController,
                        version: state.version,
                        appearance: appearance,
                        placeholder: placeholder,
                        showPlaceholder: index == 0 && !hasContent,           // MC:1540
                        maxHeight: textMaxHeight(s),
                        onValueChange: { text in valueChanged(text, state) },
                        onFocused: { textFocused(state) },
                        onBlurred: { textBlurred() },
                        // Mentions (composer/mentions): drawn in every rich-text segment,
                        // detected on every value change, deleted whole by backspace.
                        mentionRanges: { text in state.mentionInsertionState.drawableRanges(in: text) },
                        selfMentionRanges: { text in state.mentionInsertionState.drawableSelfRanges(in: text) },
                        onMentionInput: { text, cursor in mentionInput(text, cursor, state) },
                        onSingleCharacterDeletion: { previous, cursor in
                            mentionBackspace(previous, cursor, normal, state)
                        },
                        resignsFocus: isRecording,
                        // composer/formatting (MC:2385-2398, 2447, 2543-2572, 2575)
                        onSelectionMoved: formatsOn ? { caretMoved(in: normal) } : nil,
                        onDeleteBackward: { Self.normalSegmentBackspace(normal, state.segmentController) },
                        onSelectionMenuFormat: formatsOn
                            ? { format in selectionMenuFormat(format, in: normal, state) } : nil,
                        formatters: composerTextFormatters,
                        // composer/attachments — media paste into the tray (MC:1573-1574).
                        onMediaPaste: { stageClipboardMedia() },
                        hasClipboardMedia: { hasClipboardMedia() })
                        .padding(.top, Self.segmentSpacing(segments, index))
                } else if let code = segment as? ComposerSegment.Code {
                    ComposerCodeTextView(
                        segment: code,
                        segmentController: state.segmentController,
                        version: state.version,
                        appearance: codeAppearance(s),
                        maxHeight: textMaxHeight(s),
                        onValueChange: { previous, text, selectionStart in
                            codeValueChanged(code, previous: previous, new: text,
                                             selectionStart: selectionStart, state)
                        },
                        onDeleteBackward: {
                            guard code.text.isEmpty else { return false }
                            _ = state.segmentController.handleBackspaceOnEmptyCodeBlock(code)
                            return true
                        },
                        onFocused: { textFocused(state) },
                        onBlurred: { textBlurred() },
                        resignsFocus: isRecording)
                        .padding(.top, Self.segmentSpacing(segments, index))
                }
            }
        }
    }

    /// 6 pt between a rich-text segment with text and a code block, either way round
    /// (MC:1522-1530).
    static func segmentSpacing(_ segments: [ComposerSegment], _ index: Int) -> CGFloat {
        guard index > 0 else { return 0 }
        let prev = segments[index - 1]
        let segment = segments[index]
        if let p = prev as? ComposerSegment.Normal, segment is ComposerSegment.Code,
           !p.controller.state.text.isEmpty { return 6 }
        if prev is ComposerSegment.Code, let n = segment as? ComposerSegment.Normal,
           !n.controller.state.text.isEmpty { return 6 }
        return 0
    }

    /// A code segment's text change, after Compose's rules (MC:2199-2235) — then what
    /// its `onTextChanged` does: report, re-read, typing (MC:1589-1598).
    func codeValueChanged(_ code: ComposerSegment.Code, previous: String, new: String,
                          selectionStart: Int, _ state: MessageComposerInputState) {
        let reported = Self.codeValueChanged(code, previous: previous, new: new,
                                             selectionStart: selectionStart, state.segmentController)
        state.noteChanged()
        guard let text = reported else { return }
        onTextChanged?(text)
        if !text.isEmpty {
            onStartTyping?()
        } else if !state.segmentController.hasContent {
            onEndTyping?()
        }
    }

    /// A code block's look — v5's: monospace in the input's size, `neutral900` on v5's fixed
    /// code-block fill with its 1-pt border (CMCS:36-66; RTFM:186-188).
    func codeAppearance(_ s: ResolvedComposerStyle) -> ComposerCodeAppearance {
        ComposerCodeAppearance(
            font: UIFont.monospacedSystemFont(ofSize: s.inputTextStyle.pointSize, weight: .regular),
            textColor: UIColor(s.codeBlockTextColor),
            placeholderColor: UIColor(theme.colors(for: colorScheme).textTertiary),   // v5's codeBlockPlaceholderLabel
            background: s.codeBlockBackgroundColor,
            border: s.codeBlockBorderColor,
            layoutDirection: layoutDirection)
    }

    func textAppearance(_ s: ResolvedComposerStyle) -> ComposerTextAppearance {
        ComposerTextAppearance(
            font: s.inputTextStyle,
            textColor: UIColor(s.inputTextColor),
            placeholderFont: s.inputPlaceholderStyle,
            placeholderColor: UIColor(s.inputPlaceholderColor),
            renderFormats: !enabledFormats.isEmpty,
            inlineCodeTextColor: UIColor(s.inlineCodeTextColor),
            inlineCodeBackgroundColor: UIColor(s.inlineCodeBackgroundColor),
            linkColor: UIColor(s.draftLinkColor),
            layoutDirection: layoutDirection,
            mentionColor: UIColor(s.mentionColor),
            selfMentionColor: UIColor(s.selfMentionColor),
            inlineCodeBorderColor: UIColor(s.inlineCodeBorderColor),
            blockquoteBarColor: UIColor(s.blockquoteBarColor))
    }
}

// MARK: - The row and its text as views (ENG-57715) — see `ComposerBox.swift`

/// The input row (``CometChatMessageComposer/inputRow(_:_:_:hasContent:reference:)``).
struct ComposerInputRow: View {
    let reference: ComposerReference
    let visibility: ComposerVisibility
    let state: MessageComposerInputState
    let hasContent: Bool
    @Environment(\.resolvedComposerStyle) private var style

    var body: some View {
        reference.composer.inputRow(style, visibility, state, hasContent: hasContent, reference: reference)
    }
}

/// The text — one text view per segment (``CometChatMessageComposer/segmentColumn(_:_:)``).
private struct ComposerSegmentColumn: View {
    let reference: ComposerReference
    let state: MessageComposerInputState
    @Environment(\.resolvedComposerStyle) private var style

    var body: some View {
        reference.composer.segmentColumn(style, state)
    }
}

/// The input capsule's surface, at the screen's scale.
private struct InputCapsuleSurface: View {
    let style: ResolvedComposerStyle
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Color.clear.composerSurface(style.surface(.input, displayScale: displayScale))
    }
}

/// `auxiliaryButtonView`'s content in the mic's circle, in the mic's place (ENG-57720): at least
/// the circle, 40 high, wider content keeping 8 pt from the shape's ends.
struct AuxiliarySlotCircle<Content: View>: View {
    let style: ResolvedComposerStyle
    @ViewBuilder let content: () -> Content
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        content()
            .frame(minHeight: ComposerMetrics.circleSize)
            .padding(.horizontal, ComposerMetrics.shapeSpacing)
            .frame(minWidth: ComposerMetrics.circleSize)
            .composerSurface(style.surface(.mic, displayScale: displayScale))
    }
}
