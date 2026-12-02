import UIKit
import CometChatSDK
import CometChatCore

// The fluent surface — surface.md §3: v5's names where v5 has the capability, the View
// toolkit's (in Swift spelling) where it has none. Swift-only where the types are
// (Core's value types and the formatter protocol).

extension CometChatMessageComposer {

    // MARK: - Target (KT:4764-4837)

    /// The one-to-one receiver. An agent (`role == "@agentic"`) hides attachment, voice,
    /// stickers and the toolbar for good (KT:4764-4790).
    @discardableResult
    @objc public func set(user: User) -> Self { applyUser(user); return self }

    /// The group receiver. Does not reset agent chat (KT:4795-4807).
    @discardableResult
    @objc public func set(group: CometChatSDK.Group) -> Self { applyGroup(group); return self }

    /// The thread's parent message — sends go to that thread (KT:4812).
    @discardableResult
    @objc public func set(parentMessageId: Int) -> Self {
        messageComposerStore.setParentMessageId(parentMessageId); return self
    }

    /// The input's placeholder, also its accessibility label (KT:4834). Default
    /// `cometchat_composer_place_holder_text`.
    @discardableResult
    @objc public func set(placeholder: String) -> Self {
        placeholderText = placeholder
        textView.placeholderLabel.text = placeholder
        textView.accessibilityLabel = placeholder
        return self
    }

    /// v5's `disable(typingEvents:)` (KT:185).
    @discardableResult
    @objc public func disable(typingEvents: Bool) -> Self { disableTypingEvents = typingEvents; return self }

    // MARK: - Rich text (KT:5038-5111, 5298-5306, 5728-5760)

    /// v5's `enable(richTextFormatting:)` (KT:5067).
    @discardableResult
    @objc public func enable(richTextFormatting: Bool) -> Self { enableRichTextFormatting = richTextFormatting; return self }

    /// v5's `show(richTextFormattingOptions:)` — the View toolkit's toolbar visibility
    /// (KT:5038-5052).
    @discardableResult
    @objc public func show(richTextFormattingOptions: Bool) -> Self {
        showRichTextFormattingOptions = richTextFormattingOptions; return self
    }

    /// The selection menu's four items (KT:5298).
    @discardableResult
    @objc public func set(showTextSelectionMenuItems: Bool) -> Self {
        self.showTextSelectionMenuItems = showTextSelectionMenuItems
        setupTextSelectionMenu()
        return self
    }

    /// The formats in play (KT:5728-5752). Configuring one turns keyboard suggestions off
    /// for good (android-bugs #21).
    @discardableResult
    public func set(richTextConfiguration: RichTextConfiguration) -> Self {
        setRichTextConfiguration(richTextConfiguration); return self
    }

    /// Whether the toolbar is showing — shown and a format configured (KT:5758).
    @objc public var isRichTextToolbarVisible: Bool {
        richTextToolbarVisibility && richTextConfiguration.hasAnyEnabled()
    }

    /// `.singleLine` or `.multiLine` (KT:5086).
    @discardableResult
    public func set(layoutMode: ComposerLayoutMode) -> Self {
        self.layoutMode = layoutMode
        updateMultilineModeLayout()
        return self
    }

    /// Shows the formatting toolbar in the multi-line row — a no-op unless the layout is
    /// multi-line and rich text is on (KT:5102-5106).
    @discardableResult
    @objc public func set(showFormattingToolbar: Bool) -> Self {
        if layoutMode != .multiLine || !enableRichTextFormatting { return self }
        isFormattingToolbarVisible = showFormattingToolbar
        updateMultilineRow2Visibility()
        return self
    }

    // MARK: - Formatters (KT:6121-6226)

    /// **Appends** to the formatters — the default mentions formatter stays first; `nil`
    /// re-processes them (KT:6121-6136). v5 replaced the list.
    @discardableResult
    public func set(textFormatter: [any CometChatTextFormatter]?) -> Self {
        addTextFormatters(textFormatter); return self
    }

    /// The formatters, the default mentions formatter first (KT:6170).
    public var textFormatters: [any CometChatTextFormatter] { textFormattersList }

    /// The suggestion list's cap (KT:6215). Default 200.
    @discardableResult
    @objc public func set(suggestionListMaxHeight: CGFloat) -> Self {
        suggestionListView.maxHeight = suggestionListMaxHeight; return self
    }

    /// Avatars in the suggestion list (KT:6224).
    @discardableResult
    @objc public func show(suggestionListAvatar: Bool) -> Self {
        suggestionListView.showAvatar = suggestionListAvatar; return self
    }

    // MARK: - Attachment options (KT:5325-5439)

    /// Custom options, **appended** after the built-ins (KT:5416; VM:781). v5's closure
    /// replaced them.
    @discardableResult
    public func set(attachmentOptions: [ComposerAttachmentOption]) -> Self {
        messageComposerStore.setAttachmentOptions(attachmentOptions); return self
    }

    /// One more custom option (KT:5437).
    @discardableResult
    public func add(attachmentOption: ComposerAttachmentOption) -> Self {
        messageComposerStore.addAttachmentOption(attachmentOption); return self
    }

    /// The camera option (KT:5325) — v5 has no flag, so the View toolkit's name.
    @discardableResult
    @objc public func set(cameraOptionVisibility: Bool) -> Self {
        messageComposerStore.setCameraOptionVisibility(cameraOptionVisibility); return self
    }

    /// The audio option (KT:5352).
    @discardableResult
    @objc public func set(audioOptionVisibility: Bool) -> Self {
        messageComposerStore.setAudioOptionVisibility(audioOptionVisibility); return self
    }

    // MARK: - Previews (KT:5308-5316)

    /// Hides the edit preview. A fluent setter only: a `hideEditPreview` property would
    /// share its selector with v5's ``hideEditPreview()`` override point.
    @discardableResult
    @objc public func set(hideEditPreview: Bool) -> Self {
        hideEditPreviewValue = hideEditPreview
        updateEditPreview(messageComposerStore.editMessage)
        return self
    }

    /// Hides the reply preview — the reply stays set (KT:5313).
    @discardableResult
    @objc public func set(hideMessagePreview: Bool) -> Self {
        hideMessagePreviewValue = hideMessagePreview
        updateMessagePreview(messageComposerStore.replyMessage)
        return self
    }

    // MARK: - Callbacks (KT:5443-5651, 6385)

    /// After the Kit sends, with the markdown text — not called for edits (KT:3407-3514).
    /// The send has started by then: its `ccMessageSent` in progress is already out, and
    /// the result comes later. v5's replaced the send and received the message.
    @discardableResult
    @objc public func set(onSendButtonClick: @escaping (String) -> Void) -> Self {
        self.onSendButtonClick = onSendButtonClick; return self
    }

    /// Every error — twice for a failed send, edit or sticker: from the error event and
    /// from the error state (android-bugs #14).
    @discardableResult
    @objc public func set(onError: @escaping (CometChatException) -> Void) -> Self {
        onErrorHandler = onError; return self
    }

    /// Every edit, with the whole text (KT:3635).
    @discardableResult
    @objc public func set(onTextChangedListener: @escaping (String) -> Void) -> Self {
        onTextChanged = onTextChangedListener; return self
    }

    /// The sheet's camera option was chosen; return `true` to skip the camera (KT:5466).
    @discardableResult
    @objc public func set(onCameraClick: @escaping () -> Bool) -> Self { self.onCameraClick = onCameraClick; return self }
    /// The sheet's image option was chosen; return `true` to skip the photo picker.
    @discardableResult
    @objc public func set(onImageClick: @escaping () -> Bool) -> Self { self.onImageClick = onImageClick; return self }
    /// The sheet's video option was chosen; return `true` to skip the photo picker.
    @discardableResult
    @objc public func set(onVideoClick: @escaping () -> Bool) -> Self { self.onVideoClick = onVideoClick; return self }
    /// The sheet's audio option was chosen; return `true` to skip the document picker.
    @discardableResult
    @objc public func set(onAudioClick: @escaping () -> Bool) -> Self { self.onAudioClick = onAudioClick; return self }
    /// The sheet's document option was chosen; return `true` to skip the document picker.
    @discardableResult
    @objc public func set(onDocumentClick: @escaping () -> Bool) -> Self { self.onDocumentClick = onDocumentClick; return self }
    /// The sheet's poll option was chosen; return `true` to skip the create-poll sheet.
    @discardableResult
    @objc public func set(onPollClick: @escaping () -> Bool) -> Self { self.onPollClick = onPollClick; return self }
    /// The sheet's collaborative-document option was chosen; return `true` to skip creating one.
    @discardableResult
    @objc public func set(onCollaborativeDocumentClick: @escaping () -> Bool) -> Self {
        self.onCollaborativeDocumentClick = onCollaborativeDocumentClick; return self
    }
    /// The sheet's collaborative-whiteboard option was chosen; return `true` to skip creating one.
    @discardableResult
    @objc public func set(onCollaborativeWhiteboardClick: @escaping () -> Bool) -> Self {
        self.onCollaborativeWhiteboardClick = onCollaborativeWhiteboardClick; return self
    }

    /// A custom option was chosen (KT:5629).
    @discardableResult
    public func set(onAttachmentOptionClick: @escaping (ComposerAttachmentOption) -> Void) -> Self {
        self.onAttachmentOptionClick = onAttachmentOptionClick; return self
    }

    /// After the recorder was asked to start — which may only have asked for the
    /// microphone (KT:3344-3347).
    @discardableResult
    @objc public func set(onVoiceRecordingClick: @escaping () -> Void) -> Self {
        self.onVoiceRecordingClick = onVoiceRecordingClick; return self
    }

    /// The AI button's only effect (KT:1236).
    @discardableResult
    @objc public func set(onAIClick: @escaping () -> Void) -> Self { self.onAIClick = onAIClick; return self }

    /// After the sticker keyboard toggled (KT:1242).
    @discardableResult
    @objc public func set(onStickerClick: @escaping () -> Void) -> Self { self.onStickerClick = onStickerClick; return self }

    /// After the Kit sent the sticker (KT:6385).
    @discardableResult
    public func set(onStickerSelected: ((Sticker) -> Void)?) -> Self {
        self.onStickerSelected = onStickerSelected; return self
    }

    /// Stored and **never called**, as the View toolkit's (KT:222, 5447; android-bugs #19).
    @discardableResult
    @objc public func set(onAttachmentClick: @escaping () -> Void) -> Self {
        self.onAttachmentClick = onAttachmentClick; return self
    }

    // MARK: - Slots (KT:5655-5690)

    /// Above the composer, re-run whenever the receiver changes. Setting any slot re-runs
    /// every slot (android-bugs #23). v5 took a view.
    @discardableResult
    @objc public func set(headerView: @escaping (_ user: User?, _ group: CometChatSDK.Group?) -> UIView) -> Self {
        headerViewListener = headerView
        invokeViewCallbacks()
        return self
    }

    /// Below the compose box, as ``set(headerView:)``.
    @discardableResult
    @objc public func set(footerView: @escaping (_ user: User?, _ group: CometChatSDK.Group?) -> UIView) -> Self {
        footerViewListener = footerView
        invokeViewCallbacks()
        return self
    }

    /// Replaces the send button (KT:5670).
    @discardableResult
    @objc public func set(sendButtonView: @escaping (_ user: User?, _ group: CometChatSDK.Group?) -> UIView) -> Self {
        sendButtonViewListener = sendButtonView
        invokeViewCallbacks()
        return self
    }

    /// Replaces the sticker, AI and microphone buttons — v5's spelling (KT:5675).
    @discardableResult
    @objc public func set(auxillaryButtonView: @escaping (_ user: User?, _ group: CometChatSDK.Group?) -> UIView) -> Self {
        auxiliaryButtonViewListener = auxillaryButtonView
        invokeViewCallbacks()
        return self
    }

    /// A view after the toolbar's buttons, given a live input handle (KT:5687-5724). Shown
    /// only with the single-line toolbar.
    @discardableResult
    public func set(richTextToolbarTrailingView: @escaping (_ user: User?, _ group: CometChatSDK.Group?,
                                                            _ input: ComposerInputController) -> UIView) -> Self {
        richTextToolbarTrailingViewListener = richTextToolbarTrailingView
        applyRichTextToolbarTrailingView()
        return self
    }

    // MARK: - Style

    /// This composer's style, applied at once — sets ``style``.
    @discardableResult
    @objc public func set(style: MessageComposerStyle) -> Self { self.style = style; return self }

    /// The sticker keyboard's style (KT:6375).
    @discardableResult
    @objc public func set(stickerKeyboardStyle: StickerKeyboardStyle) -> Self {
        self.stickerKeyboardStyle = stickerKeyboardStyle
        stickerKeyboard?.style = stickerKeyboardStyle
        return self
    }

    // MARK: - Imperative (KT:4819-4980, 6294-6368)

    /// Replaces the text (KT:4819-4822).
    @discardableResult
    @objc public func set(text: String) -> Self {
        textView.model.setText(text)
        messageComposerStore.setComposeText(text)
        return self
    }

    /// The input's plain text (KT:4827).
    @objc public var text: String { textView.model.string }

    /// Sends a file at once (KT:4842).
    @objc public func sendMediaMessage(url: URL, contentType: String) {
        messageComposerStore.sendMediaMessage(url, contentType: contentType)
    }

    /// Enters edit mode — the View toolkit's `enterEditMode` (KT:4868): the markdown into
    /// formats, mentions and the consumed mentions from its metadata (lost again a moment
    /// later, android-bugs #46). v5 took any message.
    @objc public func edit(message: TextMessage) { enterEditMode(message) }

    /// `setEditMessage` (KT:4849): through the store's `Editing` state only.
    @discardableResult
    @objc public func set(editMessage: TextMessage) -> Self {
        messageComposerStore.setEditMessage(editMessage); return self
    }

    /// Leaves edit mode and clears the input (KT:4924).
    @objc public func exitEditMode() { exitEditModeInternal() }

    /// Enters reply mode (KT:4966) — the send's reply branch, which clears it at tap time.
    @objc public func reply(message: BaseMessage) {
        messageComposerStore.setReplyMessage(message)
        replyingToMessageId = message.id
    }

    /// Leaves reply mode (KT:4977).
    @objc public func exitReplyMode() {
        messageComposerStore.clearReplyMessage()
        replyingToMessageId = nil
    }

    /// Opens the sticker keyboard, or closes it if open (KT:6294).
    @objc public func toggleStickerKeyboard() {
        if isStickerKeyboardVisible { hideStickerKeyboard() } else { showStickerKeyboard() }
    }

    /// Dismisses the software keyboard and opens a fresh sticker keyboard, 296 pt tall, in
    /// ``bottomPanelLayout``. A no-op if it is open.
    @objc public func showStickerKeyboard() { showStickerKeyboardInternal() }

    /// Collapses the bottom panel; the keyboard is removed 300 ms later. A no-op if it is closed.
    @objc public func hideStickerKeyboard() { hideStickerKeyboardInternal() }
}
