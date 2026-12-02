import UIKit
import CometChatSDK
import CometChatCore

// The inline recorder (KT:3269-3379) and the sticker keyboard (KT:6264-6398).

extension CometChatMessageComposer {

    /// KT:3305.
    static let recordingErrorCode = "RECORDING_ERROR"

    // MARK: - Recorder (KT:3269-3379)

    /// `showInlineRecorder`: the whole box hides — previews and tray included — a fresh
    /// recorder takes its place and starts, **then** `onVoiceRecordingClick` (KT:3269-3348).
    ///
    /// `.multiLine` shows the recorder as one panel. `.singleLine` shows it as three of the row's
    /// floating shapes, `[bin] [recorder capsule] [send]` (ENG-57726; ``ComposerRecorderShapes``).
    func showInlineRecorder() {
        if isInRecordingMode { return }
        isInRecordingMode = true
        composeBox.isHidden = true
        let recorder = ComposerInlineAudioRecorder(engine: makeRecorderEngine(), theme: theme, layout: layoutMode)
        // The panel is a surface inside the composer: cleared on the glass path so the
        // container's one material shows through it (spec §4.25). `chromeIsMaterial` is the
        // container's own answer — `glassView`'s visibility, set by `applyStyle` — not a second
        // call to the gate, so the panel and the container can never disagree.
        // `.singleLine` has no container and no panel: its shapes take the composer's surfaces.
        recorder.chromeIsMaterial = chromeIsMaterial && layoutMode == .multiLine
        recorder.requestPermission = requestMicrophone
        recorder.onSubmit = { [weak self] file in
            // A recorded voice note (KT:3292-3298).
            self?.messageComposerStore.sendMediaMessage(file, contentType: "audio", isVoiceNote: true)
            self?.hideInlineRecorder()
        }
        recorder.onCancel = { [weak self] in self?.hideInlineRecorder() }
        recorder.onError = { [weak self] message in
            self?.reportError(CometChatError(code: Self.recordingErrorCode, message: message))
            self?.hideInlineRecorder()
        }
        inlineAudioRecorder?.presenceView.removeFromSuperview()
        inlineAudioRecorder = recorder
        if layoutMode == .singleLine {
            // In the input row's place: 12 from the sides, 8 above and below (ENG-57383 §3).
            recorderContainer.subviews.forEach { $0.removeFromSuperview() }
            let shapes = ComposerRecorderShapes(recorder: recorder)
            applyRecorderShapes(shapes)
            recorderContainer.addSubview(shapes)
            let side = ComposerShapeMetrics.sideMargin, gap = ComposerShapeMetrics.shapeSpacing
            NSLayoutConstraint.activate([
                shapes.topAnchor.constraint(equalTo: recorderContainer.topAnchor, constant: gap),
                shapes.leadingAnchor.constraint(equalTo: recorderContainer.leadingAnchor, constant: side),
                shapes.trailingAnchor.constraint(equalTo: recorderContainer.trailingAnchor, constant: -side),
                shapes.bottomAnchor.constraint(equalTo: recorderContainer.bottomAnchor, constant: -gap),
            ])
        } else {
            Self.handleView(recorderContainer, recorder)
        }
        recorderContainer.isHidden = false
        recorder.startRecording()
        onVoiceRecordingClick?()
        updateToolbarVisibility(animated: false)
        invalidateIntrinsicContentSize()
    }

    /// The `.singleLine` recorder's surfaces (ENG-57726) — the composer's own, as every shape's
    /// (R3): Liquid Glass on iOS 26 unless Reduce Transparency, else `background1` in a
    /// `strokeDefault` hairline.
    ///
    /// - The bin circle and the recorder capsule take the shapes' surface — `.attachment`'s, which
    ///   no shape-specific style overrides: `backgroundColor` (replacing the glass), `borderColor`,
    ///   `borderWidth` and `cornerRadius`, as they reach every shape. The bin is interactive glass.
    /// - The send circle is the row's send circle with something to send, drawn from the same
    ///   values as `applySingleLineSend`'s active state: solid `activeSendButtonBackgroundColor`
    ///   (`primary`), never glass, `sendButtonImage` (the Kit's send) at 20 pt in
    ///   `sendButtonImageTint` (white). It is always enabled while shown, as the panel's send is.
    func applyRecorderShapes(_ shapes: ComposerRecorderShapes) {
        shapes.bin.surface = shapeSurface(.attachment)
        shapes.capsule.surface = shapeSurface(.attachment)
        shapes.send.surface = shapeSurface(.sendActive)
        let s = style
        let send = shapes.recorder.sendButton
        send.setImage((s.sendButtonImage ?? CometChatAsset.send.uiImage).withRenderingMode(.alwaysTemplate),
                      for: .normal)
        send.tintColor = s.sendButtonImageTint ?? theme.white
    }

    /// `hideInlineRecorder` (KT:3353-3379): the recorder goes (and releases its engine), the
    /// box comes back.
    func hideInlineRecorder() {
        isInRecordingMode = false
        inlineAudioRecorder?.presenceView.removeFromSuperview()
        inlineAudioRecorder = nil
        recorderContainer.isHidden = true
        composeBox.isHidden = false
        updateToolbarVisibility(animated: false)
        invalidateIntrinsicContentSize()
    }

    // MARK: - Sticker keyboard (KT:6294-6398)

    /// `showStickerKeyboard` (KT:6306-6343): the software keyboard goes, and a fresh sticker
    /// keyboard, 296 pt tall, fills the bottom panel.
    func showStickerKeyboardInternal() {
        if isStickerKeyboardVisible { return }
        _ = textView.resignFirstResponder()
        bottomPanel.subviews.forEach { $0.removeFromSuperview() }
        let keyboard = makeStickerKeyboard()
        if let style = stickerKeyboardStyle { keyboard.style = style }
        keyboard.setOnStickerTap(onStickerTap: { [weak self] sticker in self?.stickerTapped(sticker) })
        keyboard.set(onError: { [weak self] error in self?.onErrorHandler?(error) })
        stickerKeyboard = keyboard
        Self.handleView(bottomPanel as UIView, keyboard)
        bottomPanel.isHidden = false
        isStickerKeyboardVisible = true
        updateStickerButtonVisualState()
        updateToolbarVisibility(animated: true)
        invalidateIntrinsicContentSize()
    }

    /// `hideStickerKeyboard` (KT:6349-6363): the panel collapses; the keyboard is removed
    /// 300 ms later.
    func hideStickerKeyboardInternal() {
        if !isStickerKeyboardVisible { return }
        bottomPanel.isHidden = true
        let panel = bottomPanel
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            panel.subviews.forEach { $0.removeFromSuperview() }
            self?.stickerKeyboard = nil
        }
        isStickerKeyboardVisible = false
        updateStickerButtonVisualState()
        updateToolbarVisibility(animated: true)
        invalidateIntrinsicContentSize()
    }

    /// The sticker is sent, **then** `onStickerSelected` (KT:6322-6332).
    func stickerTapped(_ sticker: Sticker) {
        messageComposerStore.sendStickerMessage(stickerUrl: sticker.url, stickerName: sticker.name,
                                                pushNotificationMessage: CometChatStrings.composerSharedSticker)
        onStickerSelected?(sticker)
    }
}
