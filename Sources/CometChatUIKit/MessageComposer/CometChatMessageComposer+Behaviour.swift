import UIKit
import CometChatSDK
import CometChatCore

// The View toolkit's composer behaviour over the store: the click listeners, the text
// watcher, the flow collectors, button visibility, the send button, the send, and the
// target — KT at ff3d94b42, function by function.

// MARK: - The text watcher

/// The composer's `TextWatcher` (KT:3612-3723), added to the text before the mention
/// helper's — so it runs first, as there.
@MainActor
final class ComposerInputWatcher: ComposerTextWatcher {
    weak var composer: CometChatMessageComposer?
    init(_ composer: CometChatMessageComposer) { self.composer = composer }
    func beforeTextChanged(_ s: ComposerEditable, start: Int, count: Int, after: Int) {}
    func onTextChanged(_ s: ComposerEditable, start: Int, before: Int, count: Int) {
        composer?.inputOnTextChanged(s, start: start, before: before, count: count)
    }
    func afterTextChanged(_ s: ComposerEditable) { composer?.inputAfterTextChanged(s) }
}

extension CometChatMessageComposer {

    // MARK: - Click listeners (KT:1222-1302)

    func setupClickListeners() {
        attachmentButton.addTarget(self, action: #selector(attachmentButtonClicked), for: .touchUpInside)
        microphoneButton.addTarget(self, action: #selector(didMicrophoneButtonClicked), for: .touchUpInside)
        aiButton.addTarget(self, action: #selector(aiButtonTapped), for: .touchUpInside)
        stickersButton.addTarget(self, action: #selector(didStickersButtonClicked), for: .touchUpInside)
        sendButton.addTarget(self, action: #selector(didSendButtonClicked), for: .touchUpInside)
        // Multi-line row (KT:1268-1295).
        multilineAttachmentButton.addTarget(self, action: #selector(attachmentButtonClicked), for: .touchUpInside)
        multilineMicrophoneButton.addTarget(self, action: #selector(didMicrophoneButtonClicked), for: .touchUpInside)
        multilineStickerButton.addTarget(self, action: #selector(didStickersButtonClicked), for: .touchUpInside)
        multilineFormattingToggle.addTarget(self, action: #selector(formattingToggleTapped), for: .touchUpInside)
        multilineSendButton.addTarget(self, action: #selector(didSendButtonClicked), for: .touchUpInside)
        multilineToolbar.onClose = { [weak self] in self?.formattingToolbarCloseTapped() }
        // Format buttons (KT:1307-1318).
        for toolbar in [richTextToolbar, multilineToolbar] {
            toolbar.onFormat = { [weak self] format in
                if format == .link { self?.showLinkDialog() } else { self?.toggleFormat(format) }
            }
        }
        setupLinkClickDetection()

        attachmentButton.accessibilityLabel = CometChatStrings.composerOpenAttachments
        multilineAttachmentButton.accessibilityLabel = CometChatStrings.composerOpenAttachments
        microphoneButton.accessibilityLabel = CometChatStrings.composerRecordVoiceMessage
        multilineMicrophoneButton.accessibilityLabel = CometChatStrings.composerRecordVoiceMessage
        aiButton.accessibilityLabel = CometChatStrings.composerAIAssistant
        multilineFormattingToggle.accessibilityLabel = CometChatStrings.composerShowFormatting
    }

    /// KT:1235-1237 — the AI button's only effect.
    @objc func aiButtonTapped() { onAIClick?() }

    /// `Aa` (KT:1278-1282): the toolbar replaces the row — with no check (android-bugs #80).
    @objc func formattingToggleTapped() {
        isFormattingToolbarVisible = true
        updateMultilineRow2Visibility()
        updateFormattingToggleTint()
    }

    /// The multi-line toolbar's close (KT:1291-1295).
    func formattingToolbarCloseTapped() {
        isFormattingToolbarVisible = false
        updateMultilineRow2Visibility()
        updateFormattingToggleTint()
    }

    // MARK: - Text watcher (KT:3593-3724)

    func setupTextWatcher() {
        textView.onModelSelectionChanged = { [weak self] start, end in self?.inputSelectionChanged(start, end) }
        textView.onFocusChange = { [weak self] focused in
            guard let self else { return }
            // Focusing the input closes the sticker keyboard (KT:2542-2544).
            if focused, self.isStickerKeyboardVisible { self.hideStickerKeyboard() }
            // The `.singleLine` toolbar rises and falls with the keyboard (ENG-57383).
            self.isInputFocused = focused
            if focused { self.isLinkEditorPresenting = false }
            self.updateToolbarVisibility(animated: true)
        }
        textView.composerSpanFormatters = { [weak self] in self?.textFormattersList ?? [] }
        textView.model.addTextChangedListener(ComposerInputWatcher(self))
    }

    /// KT:3595-3610.
    func inputSelectionChanged(_ selStart: Int, _ selEnd: Int) {
        let e = textView.model
        suppressMentionDetection = isInsideCodeFormat(e, selStart)
        if isApplyingRichTextStyling { return }
        if richTextConfiguration.hasAnyEnabled() {
            let isTypingCursorMove = isTextChanging || selStart == lastCursorAfterTextChange
            if !isTypingCursorMove { formatSpanWatcher?.clearPendingFormats() }
            updateActiveFormatsFromCursor()
        }
    }

    /// KT:3622-3651.
    func inputOnTextChanged(_ s: ComposerEditable, start: Int, before: Int, count: Int) {
        isTextChanging = true
        if isApplyingRichTextStyling { return }
        changeStart = start
        changeBefore = before
        changeCount = count
        let text = s.string
        messageComposerStore.setComposeText(text)
        onTextChanged?(text)
        updateSendButtonState(KotlinString.isNotBlank(text))
        updateButtonVisibility()
        updateButtonAlignment()
        if !text.isEmpty {
            messageComposerStore.startTyping()
        } else {
            messageComposerStore.endTyping()
        }
    }

    /// KT:3653-3722.
    func inputAfterTextChanged(_ s: ComposerEditable) {
        if isApplyingRichTextStyling {
            lastCursorAfterTextChange = s.selectionStart
            isTextChanging = false
            return
        }
        if richTextConfiguration.hasAnyEnabled() {
            formatSpanWatcher?.handleTextChanged(s, start: changeStart, before: changeBefore, count: changeCount)

            // Enter: a single newline typed.
            if changeCount == 1 && changeBefore == 0 {
                let insertPos = changeStart
                if insertPos < s.length && s.isChar(insertPos, "\n") {
                    isApplyingRichTextStyling = true
                    handleNewlineForBlockFormats(s, insertPos)
                    isApplyingRichTextStyling = false
                    messageComposerStore.setComposeText(s.string)
                }
            }
            // Paste: several characters at once — its inline markdown (KT: links only; ENG-40695).
            if changeCount > 1 && changeBefore == 0 {
                convertPastedMarkdown(s, changeStart, changeStart + changeCount)
            }
            // Markdown shortcuts: one character typed.
            if changeCount == 1 && changeBefore == 0 && changeStart < s.length {
                let inserted = s.unit(at: changeStart)
                isApplyingRichTextStyling = true
                switch inserted {
                case 0x60: handleBacktickAutoTrigger(s, changeStart)          // `
                case 0x20: handleListSyntaxAutoTrigger(s, changeStart)        // space
                case 0x2A, 0x7E: handleInlineFormatAutoTrigger(s, changeStart) // * ~
                case 0x5F: handleItalicAutoTrigger(s, changeStart)            // _
                case 0x3E: handleUnderlineAutoTrigger(s, changeStart)         // >
                case 0x29: handleLinkAutoTrigger(s, changeStart)              // )
                default: break
                }
                isApplyingRichTextStyling = false
                messageComposerStore.setComposeText(s.string)
            }
            updateActiveFormatsFromCursor()
        }
        // Custom formatters' composer styling is drawn from the text when it renders
        // (`applyCustomComposerSpans`, KT:3731-3745).
        lastCursorAfterTextChange = s.selectionStart
        isTextChanging = false
    }

    // MARK: - Flows (KT:4474-4570)

    /// `initViewModel` (KT:4474-4493).
    func initViewModel() {
        messageComposerStore.disableTypingEvents = disableTypingEvents
        startCollectingFlows()
    }

    /// `setViewModel` (KT:6230-6235) — a new store; its flows collected from here on.
    func storeDidChange() {
        messageComposerStore.disableTypingEvents = disableTypingEvents
        hasStartedStore = window != nil
        if window != nil { messageComposerStore.start() }
        startCollectingFlows()
    }

    /// `startCollectingFlows` (KT:4514-4570): each value handled once per change, in the
    /// collectors' order — the StateFlows hand a collector the current value first.
    func startCollectingFlows() {
        isCollectingFlows = true
        renderedUIState = nil
        renderedEditMessage = nil
        renderedReplyMessage = nil
        renderedAIGenerating = nil
        renderedTiles = nil
        renderedComposeText = nil
        errorTask?.cancel()
        let store = messageComposerStore
        errorTask = Task { [weak self] in
            for await error in store.errorEvent {
                guard !Task.isCancelled, let self, self.isCollectingFlows else { return }
                // Gate B's backstop: picks beyond the cap were dropped (KT:4544-4547).
                if error.code == MessageComposerStore.errorMaxAttachmentsExceeded {
                    self.showAttachmentLimitToast(self.messageComposerStore.maxAttachmentCount)
                }
                self.reportError(error)
            }
        }
        observeStore()
    }

    /// Stops collecting — `viewScope.cancel()` (KT:6248).
    func stopCollectingFlows() {
        isCollectingFlows = false
        errorTask?.cancel()
        errorTask = nil
    }

    /// Bridges `@Observable` into UIKit, re-armed after every change.
    func observeStore() {
        guard isCollectingFlows else { return }
        let store = messageComposerStore
        collectFlows()
        withObservationTracking {
            _ = store.uiState
            _ = store.editMessage
            _ = store.replyMessage
            _ = store.isAIGenerating
            _ = store.attachmentTiles
            _ = store.composeText
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self, self.messageComposerStore === store else { return }
                self.observeStore()
            }
        }
    }

    /// The six collectors, each acting only on a new value (KT:4518-4569).
    func collectFlows() {
        let store = messageComposerStore
        if renderedUIState == nil || renderedUIState != store.uiState {
            renderedUIState = store.uiState
            handleUIState(store.uiState)
        }
        if renderedEditMessage == nil || renderedEditMessage! !== store.editMessage {
            renderedEditMessage = .some(store.editMessage)
            updateEditPreview(store.editMessage)
        }
        if renderedReplyMessage == nil || renderedReplyMessage! !== store.replyMessage {
            renderedReplyMessage = .some(store.replyMessage)
            updateMessagePreview(store.replyMessage)
        }
        if renderedAIGenerating != store.isAIGenerating {
            renderedAIGenerating = store.isAIGenerating
            updateSendButtonState(KotlinString.isNotBlank(textView.model.string))
        }
        if renderedTiles != store.attachmentTiles {
            renderedTiles = store.attachmentTiles
            updateAttachmentTray(store.attachmentTiles)
        }
        if renderedComposeText != store.composeText {
            renderedComposeText = store.composeText
            // Only when it differs from the input — the loop guard (KT:4558-4569).
            let text = store.composeText
            if !text.isEmpty && text != textView.model.string {
                textView.model.setText(text)
                textView.model.setSelection(KotlinString.length(text))
            }
        }
    }

    /// `handleUIState` (KT:4575-4643).
    func handleUIState(_ state: ComposerUIState) {
        switch state {
        case .editing(let message):
            let markdown: String
            if let text = message as? TextMessage {
                markdown = text.text
            } else if let media = message as? MediaMessage {
                markdown = media.caption ?? ""
            } else {
                return
            }
            let prefill: ComposerEditable
            if richTextConfiguration.hasAnyEnabled() && !markdown.isEmpty {
                prefill = applyComposerFormatters(message, to: MarkdownConverter.fromMarkdown(markdown))
                textView.model.setText(prefill)
                textView.model.setSelection(prefill.length)
                formatSpanWatcher?.clearPendingFormats()
                formatSpanWatcher?.attachTo(textView.model)
            } else {
                prefill = applyComposerFormatters(message, to: ComposerEditable(markdown))
                textView.model.setText(prefill)
                textView.model.setSelection(prefill.length)
            }
        case .aiGenerating:
            updateSendButtonState(false)
        case .error(let error):
            // The error state as well as the error event: twice per failure (android-bugs #14).
            reportError(error)
        case .idle, .sending, .replying, .success:
            break
        }
    }

    // MARK: - Button visibility (KT:1002-1166)

    func hasStagedAttachments() -> Bool {
        enableMultipleAttachments && !messageComposerStore.attachmentTiles.isEmpty
    }

    func updateButtonVisibility() {
        if layoutMode == .multiLine { return }
        secondaryButtonContainer.isHidden = hideAttachmentButtonValue
        attachmentButton.isHidden = hideAttachmentButtonValue
        // The View toolkit's separator is drawn 0 wide (v5 has none — spec 1.4); shown, the
        // stack would put a second 12-pt gap before the input (spec 2.4). Kept hidden.
        separatorView.isHidden = true
        // The mic stays while typing — only its flag removes it (ENG-57383, Ashfaq 2026-11-17).
        setMicrophoneHidden(hideVoiceRecordingButtonValue)
        // The sticker sits in the input capsule (ENG-57724); hidden, the text takes its place.
        stickersButton.isHidden = hideStickerButtonValue
        aiButton.isHidden = hideAIButtonValue
        // No mic (and no AI button): no mic circle. A custom auxiliary view keeps it.
        auxiliaryButtonContainer.isHidden = auxiliaryButtonContainer.arrangedSubviews.allSatisfy(\.isHidden)
        syncShapeVisibility()
        updateToolbarVisibility(animated: false)
        // The toolbar's own border replaces the hairline above it (spec 10.2).
        toolbarInputSeparator.isHidden = true
        invalidateIntrinsicContentSize()
    }

    /// The `.singleLine` toolbar: below the input while it has focus, with the toolbar on, a
    /// format enabled and outside agent chat — never while recording or with the sticker keyboard
    /// open; it stays while a link alert it opened is up (ENG-57383 §3).
    var showsFocusedToolbar: Bool {
        guard layoutMode == .singleLine else { return false }
        return ComposerShapeRules.showsToolbar(
            toolbarEnabled: richTextToolbarVisibility, hasEnabledFormats: richTextConfiguration.hasAnyEnabled(),
            isAgentChat: isAgentChat, isInputFocused: isInputFocused, isRecording: isInRecordingMode,
            isStickerKeyboardOpen: isStickerKeyboardVisible,
            isLinkEditorOpen: isLinkEditorPresenting && presentingController is UIAlertController)
    }

    /// Shows or hides the `.singleLine` toolbar capsule. Animated, it slides up from the bottom with
    /// a fade as the keyboard rises, and back down as it falls, on the keyboard's own duration and
    /// curve; with Reduce Motion it only fades. Off screen it changes at once.
    func updateToolbarVisibility(animated: Bool) {
        let show = showsFocusedToolbar
        guard toolbarRegion.isHidden == show else { return }
        let slide = UIAccessibility.isReduceMotionEnabled
            ? CGAffineTransform.identity
            : CGAffineTransform(translationX: 0, y: ComposerShapeMetrics.toolbarHeight + ComposerShapeMetrics.shapeSpacing)
        guard animated, window != nil, keyboardAnimation.duration > 0 else {
            toolbarRegion.isHidden = !show
            toolbarShape.alpha = 1
            toolbarShape.transform = .identity
            invalidateIntrinsicContentSize()
            return
        }
        if show {
            toolbarShape.alpha = 0
            toolbarShape.transform = slide
        }
        UIView.animate(withDuration: keyboardAnimation.duration, delay: 0,
                       options: [keyboardAnimation.options, .beginFromCurrentState, .allowUserInteraction]) {
            self.toolbarRegion.isHidden = !show
            self.toolbarShape.alpha = show ? 1 : 0
            self.toolbarShape.transform = show ? .identity : slide
            self.invalidateIntrinsicContentSize()
            self.superview?.layoutIfNeeded()
        } completion: { _ in
            self.toolbarShape.alpha = 1
            self.toolbarShape.transform = .identity
        }
    }

    /// The microphone slides and fades out as text arrives, and back when it goes — v5's
    /// 0.25 s (CCMC:868-924; spec 6.3). The state changes at once; only the look animates.
    func setMicrophoneHidden(_ hidden: Bool) {
        guard microphoneButton.isHidden != hidden else { return }
        guard window != nil else {
            microphoneButton.isHidden = hidden
            microphoneButton.alpha = 1
            return
        }
        microphoneButton.alpha = hidden ? 1 : 0
        UIView.animate(withDuration: Self.microphoneAnimationDuration, delay: 0, options: [.beginFromCurrentState]) {
            self.microphoneButton.isHidden = hidden
            self.microphoneButton.alpha = hidden ? 0 : 1
            self.inputRowStack.layoutIfNeeded()
        } completion: { _ in
            self.microphoneButton.alpha = 1
        }
    }

    /// v5's hide / show duration for the microphone (CCMC:868-924).
    static let microphoneAnimationDuration: TimeInterval = 0.25

    /// `updateButtonAlignment` (KT:1173-1216): buttons centred on one line, bottom-aligned
    /// on several.
    func updateButtonAlignment() {
        // `.singleLine`'s shapes are always bottom-aligned, by the last line (ENG-57383 §3).
        guard layoutMode == .multiLine else { return }
        let lines = textView.lineCount
        inputRowStack.alignment = lines > 1 ? .bottom : .center
    }

    // MARK: - Send button (KT:4360-4469)

    /// The send button's look in one state — v5's (CMCS:72-80, 127-130; spec 8.2-8.6): `cc-send`
    /// on `primary` / `background4` tinted `primaryButtonIconTint`; `cc-ai-stop` while an AI
    /// reply generates; in agent chat an `arrow.up` in `neutral50` on `neutral900` with text,
    /// `neutral300` without — each the default only while the style's colour is unset.
    struct SendButtonLook {
        var image: UIImage?
        var background: UIColor
        var tint: UIColor
        var enabled: Bool
    }

    func sendButtonLook(hasText: Bool, isAIGenerating: Bool) -> SendButtonLook {
        let s = style
        let t = theme
        let icon = s.sendButtonImage ?? CometChatAsset.send.uiImage
        let activeBackground = s.activeSendButtonBackgroundColor ?? t.primary
        let inactiveBackground = s.inactiveSendButtonBackgroundColor ?? t.background4
        let tint = s.sendButtonImageTint ?? t.primaryButtonIconTint
        if isAIGenerating {
            return SendButtonLook(image: s.sendButtonStopIcon ?? CometChatAsset.aiStop.uiImage,
                                  background: activeBackground, tint: tint, enabled: false)
        }
        if isAgentChat {
            return SendButtonLook(image: UIImage(systemName: "arrow.up"),
                                  background: hasText ? (s.activeSendButtonBackgroundColor ?? t.neutral900)
                                                      : (s.inactiveSendButtonBackgroundColor ?? t.neutral300),
                                  tint: s.sendButtonImageTint ?? t.neutral50, enabled: hasText)
        }
        return SendButtonLook(image: icon, background: hasText ? activeBackground : inactiveBackground,
                              tint: tint, enabled: hasText)
    }

    func updateSendButtonState(_ hasText: Bool) {
        let isAIGenerating = messageComposerStore.isAIGenerating
        let active = hasStagedAttachments() ? messageComposerStore.attachmentsAllUploaded : hasText
        // Agent chat enables on text alone (android-bugs #20); otherwise on `active`.
        let look = sendButtonLook(hasText: isAgentChat ? hasText : active, isAIGenerating: isAIGenerating)
        if layoutMode == .singleLine {
            applySingleLineSend(isActive: isAgentChat ? hasText : active, isAIGenerating: isAIGenerating,
                                enabled: look.enabled)
        } else {
            apply(look, to: sendButton, glass: sendButtonGlass)
        }
        sendButton.accessibilityLabel = isAIGenerating ? CometChatStrings.composerAIGenerating
            : look.enabled ? CometChatStrings.composerSendMessage : CometChatStrings.composerSendDisabled
        updateMultilineSendButtonState(active, isAIGenerating)
    }

    /// KT:4416-4458 — the multi-line send button follows, with `active` as its text flag.
    func updateMultilineSendButtonState(_ hasText: Bool, _ isAIGenerating: Bool) {
        apply(sendButtonLook(hasText: hasText, isAIGenerating: isAIGenerating), to: multilineSendButton,
              glass: multilineSendButtonGlass)
        multilineSendButton.accessibilityLabel = sendButton.accessibilityLabel
    }

    /// Applies a send look to one disc.
    ///
    /// The disc is a **control**, so on the glass path it does not drop its fill the way the
    /// composer's surfaces do — a disc with no fill is a glyph with no tap target. It takes a
    /// glass circle instead, `isInteractive` while the button is enabled and plain while it is
    /// not, so the stop state and the inactive state do not respond to touch (spec §4.25).
    ///
    /// **Tinted since 2026-10-06** (§4.25a; §6.3 row 33 resolved), **in both states since
    /// ENG-40642**: the disc's glass takes `look.background` — the very fill the opaque v5 disc
    /// draws, `primary` / `background4` or, in an agent chat, `neutral900` / `neutral300`, and
    /// whatever a customer set instead — as its `UIGlassEffect.tintColor`. Untinted, the white
    /// glyph was not legible over a pale conversation: the inactive disc, left plain until
    /// ENG-40642, read in light mode as a white glyph on a clear circle. v5 separates the two
    /// states by their fills, and each fill as the tint carries that onto glass. Master plan §4
    /// allows the tint and nothing else — "glass can be tinted, not restyled" — and no metric or
    /// shape moved.
    ///
    /// `chromeIsMaterial` is the container's own answer — `glassView`'s visibility, set by
    /// `applyStyle` — never a second call to the gate. On every other path this is exactly v5's
    /// filled disc, `primary` or `background4`, as before.
    private func apply(_ look: SendButtonLook, to button: UIButton, glass: UIVisualEffectView) {
        let image = look.image?.withRenderingMode(.alwaysTemplate)
        button.setImage(image, for: .normal)
        // The same glyph when disabled: a custom button dims a disabled image by default, and v5's
        // inactive send and the generating stop are the full `primaryButtonIconTint` (spec 8.3, 8.5).
        button.setImage(image, for: .disabled)
        if chromeIsMaterial, #available(iOS 26.0, *) {
            let effect = UIGlassEffect(style: .regular)
            effect.isInteractive = look.enabled
            effect.tintColor = look.background
            glass.effect = effect
            glass.isHidden = false
            button.backgroundColor = .clear
        } else {
            glass.effect = nil
            glass.isHidden = true
            button.backgroundColor = look.background
        }
        button.isEnabled = look.enabled
        button.tintColor = look.tint
    }

    /// The `.singleLine` send circle (ENG-57383 §3), always shown — v5's send button (ENG-57724):
    /// the `cc-send` glyph, 20 pt, in white on a solid circle, `activeSendButtonBackgroundColor`
    /// (`primary`) with something to send and `inactiveSendButtonBackgroundColor` (`neutral300`)
    /// without, never glass and with no outline of its own; or stop while an AI reply generates,
    /// which takes no tap. Agent chat keeps its arrow, the shapes' surface while inactive and its
    /// `neutral900` active fill; its stop keeps the `primary` fill, as v5's (a white stop square
    /// on `neutral900` vanished in dark mode, where that token is white).
    func applySingleLineSend(isActive: Bool, isAIGenerating: Bool, enabled: Bool) {
        let s = style
        let t = theme
        let state = ComposerShapeRules.sendState(isActive: isActive, isAIGenerating: isAIGenerating)
        var surface: ComposerShapeSurface
        switch state {
        case .inactive:
            surface = shapeSurface(isAgentChat ? .agentSendInactive : .sendInactive)
        case .active:
            surface = shapeSurface(.sendActive)
            if isAgentChat { surface.fill = s.activeSendButtonBackgroundColor ?? t.neutral900 }
        case .stop:
            surface = shapeSurface(.sendActive)
        }
        // v5's glyph and tint (`MessageComposerStyle.swift:24-33`, origin/dev-v5): `custom-send` in
        // white, with or without something to send.
        let activeIcon = s.sendButtonImage ?? CometChatAsset.send.uiImage
        let sendTint = s.sendButtonImageTint ?? t.white
        let image: UIImage?
        let tint: UIColor
        switch state {
        case .stop:
            // The stop square fills the circle; the asset carries its own margin.
            image = s.sendButtonStopIcon ?? CometChatAsset.aiStop.uiImage
            tint = s.sendButtonImageTint ?? t.primaryButtonIconTint
        case .inactive where isAgentChat:
            image = UIImage(systemName: "arrow.up")
            tint = ComposerShapeRules.inactiveSendGlyphTint(
                explicit: s.sendButtonImageTint,
                hasCustomFill: (s.inactiveSendButtonBackgroundColor ?? s.backgroundColor) != nil,
                onCustomFill: t.primaryButtonIconTint, onShape: t.iconTintSecondary)
        case .inactive:
            image = s.sendButtonInactiveIcon ?? activeIcon
            tint = sendTint
        case .active:
            image = isAgentChat ? UIImage(systemName: "arrow.up") : activeIcon
            tint = isAgentChat ? (s.sendButtonImageTint ?? t.neutral50) : sendTint
        }
        sendButton.glyphSide = state == .stop ? ComposerShapeMetrics.circleSize : ComposerShapeMetrics.glyphSize
        let template = image?.withRenderingMode(.alwaysTemplate)
        sendButton.setImage(template, for: .normal)
        sendButton.setImage(template, for: .disabled)
        sendButton.backgroundColor = .clear
        sendButtonGlass.effect = nil
        sendButtonGlass.isHidden = true
        sendShape.isInteractiveGlass = enabled
        // A custom `sendButtonView` is drawn bare at its own width (Ashfaq, 2026-11-18).
        sendShape.surface = sendButtonViewListener == nil ? surface : nil
        sendButton.isEnabled = enabled
        sendButton.tintColor = tint
    }

    // MARK: - Send (KT:3400-3547)

    /// `attachConsumedMentionMetadata` (KT:3400-3405).
    func attachConsumedMentionMetadata(_ message: BaseMessage, _ consumed: [[String: Any]]?) {
        guard let consumed, !consumed.isEmpty else { return }
        var metadata = message.metaData ?? [:]
        metadata[MentionCodeBlockHandler.consumedMentionsKey] = consumed
        message.metaData = metadata
    }

    /// `handleSendClick` (KT:3407-3519).
    func handleSendClick(_ text: String) {
        let processedText = mentionHelper?.getProcessedText() ?? text
        let markdownText: String
        if richTextConfiguration.hasAnyEnabled() {
            let e = textView.model
            if !e.isEmpty {
                let mentionSpans = e.allSpans(NonEditableSpan.self)
                if !mentionSpans.isEmpty {
                    let copy = ComposerEditable(copying: e)
                    let sorted = copy.allSpans(NonEditableSpan.self).sorted { copy.spanStart($0) > copy.spanStart($1) }
                    for span in sorted {
                        let start = copy.spanStart(span), end = copy.spanEnd(span)
                        if start >= 0, end > start, let underlying = span.suggestionItem?.underlyingText {
                            copy.replace(start, end, underlying)
                        }
                    }
                    markdownText = MarkdownConverter.toMarkdown(copy)
                } else {
                    markdownText = MarkdownConverter.toMarkdown(e)
                }
            } else {
                markdownText = processedText
            }
        } else {
            markdownText = processedText
        }

        let consumed: [[String: Any]]? = richTextConfiguration.hasAnyEnabled()
            ? MentionCodeBlockHandler.extractConsumedMentionMetadata(textView.model) : nil

        // Staged attachments first: the batch, then the callback (KT:3457-3464). In agent
        // chat Send is on with text alone, so this can be reached with uploads still
        // running — and then nothing happens (android-bugs #20).
        if hasStagedAttachments() {
            if messageComposerStore.attachmentsAllUploaded {
                messageComposerStore.sendStagedAttachments(caption: KotlinString.isBlank(markdownText) ? nil : markdownText)
                onSendButtonClick?(markdownText)
                resetComposerAfterSend()
            }
            return
        }

        if let editMessage = messageComposerStore.editMessage {
            // Edit: the formatters and the consumed mentions go to the ORIGINAL — not the
            // message sent (android-bugs #22); no callback.
            for formatter in textFormattersList { formatter.handlePreMessageSend(editMessage) }
            attachConsumedMentionMetadata(editMessage, consumed)
            messageComposerStore.editMessage(markdownText)
            exitEditMode()
        } else if replyingToMessageId != nil {
            if let message = messageComposerStore.createTextMessage(markdownText) {
                for formatter in textFormattersList { formatter.handlePreMessageSend(message) }
                attachConsumedMentionMetadata(message, consumed)
                messageComposerStore.sendTextMessageWithMentions(message)
            }
            onSendButtonClick?(markdownText)
            // Cleared at tap time, whatever the result (plan D10).
            exitReplyMode()
        } else {
            if let message = messageComposerStore.createTextMessage(markdownText) {
                for formatter in textFormattersList { formatter.handlePreMessageSend(message) }
                attachConsumedMentionMetadata(message, consumed)
                messageComposerStore.sendTextMessageWithMentions(message)
            }
            onSendButtonClick?(markdownText)
        }
        resetComposerAfterSend()
    }

    /// `resetComposerAfterSend` (KT:3525-3547).
    func resetComposerAfterSend() {
        textView.model.setText("")
        if richTextConfiguration.hasAnyEnabled() {
            formatSpanWatcher?.clearPendingFormats()
            formatSpanWatcher?.attachTo(textView.model)
        }
        activeFormats = []
        disabledFormats = []
        updateToolbarButtonStates()
        mentionHelper?.clear()
        for formatter in textFormattersList { formatter.setSelectedList([]) }
    }

    // MARK: - Target (KT:4764-4814)

    /// `AgentChatDetector.isAgentChat` (`AgentChatDetector.kt:25-28`): the role, ignoring case.
    static func isAgentic(_ user: User) -> Bool {
        user.role?.caseInsensitiveCompare("@agentic") == .orderedSame
    }

    /// `setUser` (KT:4764-4790): agent chat hides attachment, voice, stickers and the
    /// toolbar — and nothing un-hides them later (android-bugs #15).
    func applyUser(_ user: User) {
        self.user = user
        self.group = nil
        isAgentChat = Self.isAgentic(user)
        if isAgentChat {
            hideAttachmentButtonValue = true
            hideVoiceRecordingButtonValue = true
            hideStickerButtonValue = true
            richTextToolbarVisibility = false
            microphoneButton.isHidden = true
            stickersButton.isHidden = true
            attachmentButton.isHidden = true
            secondaryButtonContainer.isHidden = true
            separatorView.isHidden = true
            updateButtonVisibility()
        }
        messageComposerStore.setUser(user)
        for formatter in textFormattersList {
            formatter.setUser(user)
            formatter.setGroup(nil)
        }
        invokeViewCallbacks()
    }

    /// `setGroup` (KT:4795-4807): agent chat is not reset (android-bugs #15).
    func applyGroup(_ group: CometChatSDK.Group) {
        self.group = group
        self.user = nil
        messageComposerStore.setGroup(group)
        for formatter in textFormattersList {
            formatter.setGroup(group)
            formatter.setUser(nil)
        }
        invokeViewCallbacks()
    }

    /// `invokeViewCallbacks` (KT:4985-5003) — every slot, whichever was set (android-bugs #23).
    func invokeViewCallbacks() {
        if let listener = headerViewListener {
            Self.handleView(headerViewContainer, listener(user, group))
            headerViewContainer.isHidden = false
        }
        if let listener = footerViewListener {
            Self.handleView(footerViewContainer, listener(user, group))
            footerViewContainer.isHidden = false
        }
        if let listener = secondaryButtonView {
            Self.handleView(secondaryButtonContainer, listener(user, group))
        }
        if let listener = sendButtonViewListener {
            Self.handleView(sendButtonContainer, listener(user, group))
        }
        setupAuxiliaryButton()
        // A slot changes what its shape draws (ENG-57383 §4).
        applyRowGeometry()
        applyShapeSurfaces()
        // A custom send view is drawn bare from the moment it is set (the default's surface
        // follows its state, `applySingleLineSend`).
        if sendButtonViewListener != nil, layoutMode == .singleLine { sendShape.surface = nil }
        syncShapeVisibility()
        invalidateIntrinsicContentSize()
    }

    // MARK: - Visibility setters (KT:5008-5029)

    func setHideAttachmentButton(_ hide: Bool) {
        if isAgentChat && !hide { return }
        hideAttachmentButtonValue = hide
        updateButtonVisibility()
    }

    func setHideVoiceRecordingButton(_ hide: Bool) {
        if isAgentChat && !hide { return }
        hideVoiceRecordingButtonValue = hide
        updateButtonVisibility()
    }

    func setHideStickerButton(_ hide: Bool) {
        if isAgentChat && !hide { return }
        hideStickerButtonValue = hide
        updateButtonVisibility()
    }

    /// `setRichTextToolbarVisibility` (KT:5038-5052).
    func setRichTextToolbarVisibility(_ visible: Bool) {
        if isAgentChat && visible { return }
        richTextToolbarVisibility = visible
        if visible && !richTextConfiguration.hasAnyEnabled() {
            setRichTextConfiguration(.allEnabled())
        }
        if visible {
            showTextSelectionMenuItems = true
            setupTextSelectionMenu()
        }
        updateButtonVisibility()
    }

    /// `setRichTextConfiguration` (KT:5728-5752): keyboard suggestions go off with the first
    /// format and never come back (android-bugs #21).
    func setRichTextConfiguration(_ configuration: RichTextConfiguration) {
        richTextConfiguration = configuration
        if configuration.hasAnyEnabled() && formatSpanWatcher == nil {
            formatSpanWatcher = FormatSpanWatcher()
            formatSpanWatcher?.attachTo(textView.model)
        }
        if configuration.hasAnyEnabled() {
            textView.autocorrectionType = .no
            textView.spellCheckingType = .no
            textView.autocapitalizationType = .none
            textView.inlinePredictionType = .no
            textView.smartQuotesType = .no
            textView.smartDashesType = .no
            textView.smartInsertDeleteType = .no
        }
        updateButtonVisibility()
    }

    // MARK: - Edit and reply (KT:4849-4980)

    /// `enterEditMode` (KT:4868-4916): the markdown into spans, the formatters, the consumed
    /// mentions from the metadata — then the `Editing` state sets the text again without
    /// them (android-bugs #46).
    func enterEditMode(_ message: TextMessage) {
        messageComposerStore.setEditMessage(message)
        let markdown = message.text
        if richTextConfiguration.hasAnyEnabled() && !markdown.isEmpty {
            let prefill = applyComposerFormatters(message, to: MarkdownConverter.fromMarkdown(markdown))
            MentionCodeBlockHandler.restoreConsumedMentionsFromMetadata(prefill, message.metaData)
            textView.model.setText(prefill)
            textView.model.setSelection(prefill.length)
            formatSpanWatcher?.clearPendingFormats()
            formatSpanWatcher?.attachTo(textView.model)
        } else {
            let prefill = applyComposerFormatters(message, to: ComposerEditable(markdown))
            textView.model.setText(prefill)
            textView.model.setSelection(prefill.length)
        }
    }

    /// `exitEditMode` (KT:4924-4938).
    func exitEditModeInternal() {
        messageComposerStore.clearEditMessage()
        textView.model.setText("")
        if richTextConfiguration.hasAnyEnabled() {
            formatSpanWatcher?.clearPendingFormats()
            formatSpanWatcher?.attachTo(textView.model)
        }
        activeFormats = []
        disabledFormats = []
        updateToolbarButtonStates()
    }

    // MARK: - Multi-line (KT:5086-5288)

    func updateMultilineModeLayout() {
        if layoutMode == .multiLine {
            attachmentButton.isHidden = true
            secondaryButtonContainer.isHidden = true
            separatorView.isHidden = true
            microphoneButton.isHidden = true
            stickersButton.isHidden = true
            sendButton.isHidden = true
            multilineRow2Separator.isHidden = false
            multilineRow2.isHidden = false
            inputRowMinHeight.isActive = false
            applyRowGeometry()
            updateMultilineRow2Visibility()
        } else {
            multilineRow2Separator.isHidden = true
            multilineRow2.isHidden = true
            inputRowMinHeight.isActive = true
            applyRowGeometry()
            updateButtonVisibility()
        }
        syncShapeVisibility()
        // The two layouts draw differently (ENG-57383): the container, the box and the shapes.
        setupStyle()
        invalidateIntrinsicContentSize()
    }

    /// `updateMultilineRow2Visibility` (KT:5251-5270) — the hide flags and agent chat reach
    /// only the mic and the sticker button (android-bugs #18).
    func updateMultilineRow2Visibility() {
        guard layoutMode == .multiLine else { return }
        multilineButtonsGroup.isHidden = isFormattingToolbarVisible
        multilineToolbar.isHidden = !isFormattingToolbarVisible
        multilineMicrophoneButton.isHidden = hideVoiceRecordingButtonValue || hasStagedAttachments()
        multilineStickerButton.isHidden = hideStickerButtonValue
        invalidateIntrinsicContentSize()
    }

    /// `updateFormattingToggleTint` (KT:5278-5288).
    func updateFormattingToggleTint() {
        multilineFormattingToggle.tintColor = isFormattingToolbarVisible
            ? (style.richTextToggleIconActiveTint ?? theme.primary)
            : (style.richTextToolbarToggleIconTint ?? theme.iconTintSecondary)
        multilineFormattingToggle.accessibilityLabel = isFormattingToolbarVisible
            ? CometChatStrings.composerHideFormatting : CometChatStrings.composerShowFormatting
    }

    // MARK: - Lifecycle (KT:6239-6262)

    func onAttachedToWindow() {
        if let user { messageComposerStore.setUser(user) }
        if let group { messageComposerStore.setGroup(group) }
    }

    func onDetachedFromWindow() {
        stopCollectingFlows()
        messageComposerStore.endTyping()
        hideStickerKeyboard()
        searchQueryTask?.cancel()
        searchQueryTask = nil
        removeFormatterObservers()
        mentionHelper?.cleanup()
        mentionHelper = nil
    }
}

extension ComposerTextView {
    /// The number of laid-out lines — Android's `lineCount`.
    var lineCount: Int {
        layoutManager.ensureLayout(for: textContainer)
        var lines = 0
        var index = 0
        let glyphs = layoutManager.numberOfGlyphs
        while index < glyphs {
            var range = NSRange()
            layoutManager.lineFragmentRect(forGlyphAt: index, effectiveRange: &range)
            index = NSMaxRange(range)
            lines += 1
        }
        if layoutManager.extraLineFragmentTextContainer != nil { lines += 1 }
        return max(lines, 1)
    }
}
