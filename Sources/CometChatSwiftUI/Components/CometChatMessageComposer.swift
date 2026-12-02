import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif

/// **The connected message composer** — Compose's `CometChatMessageComposer` (MC,
/// `chatuikit-compose/…/messagecomposer/ui/CometChatMessageComposer.kt` at ff3d94b42).
///
/// Owns a ``MessageComposerStore`` (or is given one) and renders the pure
/// `CometChatUI.CometChatMessageComposer` with its values. **All appearance lives in the
/// pure layer**; this layer adds the data, the SDK types and Compose's wiring over the
/// store — the send, the edit prefill, mentions' user and group, the recorder, the sticker
/// keyboard, the attachments and their previews, and errors.
///
/// ```swift
/// CometChatMessageComposer(user: user)
/// CometChatMessageComposer(group: group, parentMessageId: parent.id)
/// ```
///
/// ## The surface rule
///
/// Every parameter of the pure composer that is not the store's data or one of its actions
/// is here, plus Compose's data parameters — `user`, `group`, `parentMessageId`, `store`,
/// `disableTypingEvents`, `disableSoundForMessages`, `attachmentOptions`,
/// `onSendButtonClick` — and `imageSource`. Three slots speak SDK types, as Compose's do
/// (MC:271-273): `editPreviewView` and `replyPreviewView` receive the `BaseMessage`,
/// `auxiliaryButtonView` the `User` / `Group`.
///
/// ## Compose's behaviour, bugs included
///
/// - `onSendButtonClick` replaces the send, even in edit mode, where no edit is made and
///   edit mode stays on; it is not called for a staged-attachment send (android-bugs #1).
/// - The attachment menu's list is rebuilt only when a visibility flag changes, so with the
///   default flags custom options and the thread filter may not appear (android-bugs #8).
/// - `onError` fires once per error the store reports; poll errors stay in the poll sheet
///   (android-bugs #13); a recorder engine error arrives twice (android-bugs #71).
/// - `disableSoundForMessages` has no effect (android-bugs #3); `maxLines` caps only the
///   `.singleLine` input (ENG-57383) — `.multiLine` ignores it, as Compose does (android-bugs #2).
public struct CometChatMessageComposer: View {

    // MARK: State

    @State private var store: MessageComposerStore
    /// The input — Compose remembers its segment controller and mention state in the
    /// composable (MC:545-572, 658); here the pure composer is given one, so the send can
    /// read it.
    @State private var inputState: MessageComposerInputState
    /// The sticker keyboard's store — Compose's keyboard creates its own view model the
    /// first time it opens, scoped to the composer's owner (MC:1909). Started on first open.
    @State private var stickerStore: CometChatStickerKeyboardStore
    /// The recorder's store and engine (CIAR:117-148).
    @State private var recorder: ComposerRecorderSession
    /// Compose's `remember` for the attachment menu (MC:1365-1392). Seeded in the
    /// initialiser like the stores above, not from an initialiser expression here: an
    /// expression is re-evaluated on every read of a `State` that is not installed on a
    /// view, which hands each read a fresh memo and so rebuilds the list every time —
    /// the opposite of what `remember` does.
    @State private var menuMemo: ComposerAttachmentMenuMemo
    @State private var relay = ComposerCallbackRelay()
    /// The cap's toast, from the store's error event (MC:1041-1050).
    @State private var errorToast: CometChatToastMessage?
    /// An uploaded image tile's preview (MC:2966-2980; D-57).
    @State private var imageViewerRequest: MediaViewerRequest?
    /// An uploaded video tile's preview — the system player (MC:2982-3000; D-57).
    @State private var videoURL: URL?

    // MARK: Data

    private let user: User?
    private let group: CometChatSDK.Group?
    private let parentMessageId: Int

    // MARK: Style

    private let style: CometChatMessageComposerStyle
    private let attachmentPopupStyle: PopupMenuStyle
    private let attachmentTrayStyle: CometChatAttachmentTrayStyle
    private let attachmentTileStyle: CometChatAttachmentTileStyle
    private let attachmentErrorAlertStyle: CometChatErrorAlertStyle
    private let stickerKeyboardStyle: CometChatStickerKeyboardStyle
    private let suggestionListStyle: CometChatSuggestionListStyle

    // MARK: Behaviour

    private let enableMultipleAttachments: Bool
    private let hideAttachmentButton: Bool
    private let hideVoiceRecordingButton: Bool
    private let hideSendButton: Bool
    private let hideAuxiliaryButton: Bool
    private let hideStickersButton: Bool
    private let hideMessagePreview: Bool
    private let enableRichTextFormatting: Bool
    private let layoutMode: ComposerLayoutMode
    private let disableTypingEvents: Bool
    private let disableSoundForMessages: Bool
    private let disableMentions: Bool
    private let maxLines: Int
    private let placeholderText: String?
    private let enabledFormats: Set<RichTextFormat>
    private let hideCameraOption: Bool
    private let hideImageOption: Bool
    private let hideVideoOption: Bool
    private let hideAudioOption: Bool
    private let hideFileOption: Bool
    private let hidePollOption: Bool
    private let hideCollaborativeDocumentOption: Bool
    private let hideCollaborativeWhiteboardOption: Bool
    private let attachmentOptions: [ComposerAttachmentOption]
    private let textFormatters: [any CometChatTextFormatter]?
    private let imageSource: any ImageSource

    // MARK: Slots

    private let headerView: (() -> AnyView)?
    private let footerView: (() -> AnyView)?
    private let sendButtonView: ComposerSendButtonView?
    private let secondaryButtonView: ComposerSecondaryButtonView?
    private let auxiliaryButtonView: ((_ user: User?, _ group: CometChatSDK.Group?,
                                       _ idMap: [String: String]) -> AnyView)?
    private let editPreviewView: ((_ message: BaseMessage, _ onClose: @escaping () -> Void) -> AnyView)?
    private let replyPreviewView: ((_ message: BaseMessage, _ onClose: @escaping () -> Void) -> AnyView)?
    private let trailingToolbarContent: ComposerTrailingToolbarContent?

    // MARK: Callbacks

    private let onSendButtonClick: ((BaseMessage) -> Void)?
    private let onError: ((CometChatError) -> Void)?
    private let onTextChanged: ((String) -> Void)?
    private let onCameraClick: (() -> Bool)?
    private let onImageClick: (() -> Bool)?
    private let onVideoClick: (() -> Bool)?
    private let onAudioClick: (() -> Bool)?
    private let onDocumentClick: (() -> Bool)?
    private let onAttachmentClick: (() -> Bool)?
    private let onVoiceRecordingClick: (() -> Bool)?
    private let onAIClick: (() -> Bool)?
    private let onStickerClick: (() -> Bool)?
    private let onStickerSelected: ((Sticker) -> Void)?
    private let onAttachmentOptionClick: ((ComposerAttachmentOption) -> Void)?
    private let onPollClick: (() -> Bool)?
    private let onCollaborativeDocumentClick: (() -> Bool)?
    private let onCollaborativeWhiteboardClick: (() -> Bool)?
    private let onMentionClick: ((SuggestionItem) -> Void)?

    /// Compose's 63 parameters (surface.md §2), less `modifier`, plus `imageSource`.
    ///
    /// - Parameters:
    ///   - user: the one-to-one receiver. Set on the store when the view appears and when its
    ///     uid changes — never here — and handed to every text formatter (MC:468-473, 595-601).
    ///   - group: the group receiver, as `user`.
    ///   - parentMessageId: the thread; applied only when > -1 (MC:471-472).
    ///   - store: inject one to seed state, share it, or supply a subclass — Compose's
    ///     `viewModel`. It is started when the composer appears.
    ///   - attachmentPopupStyle: the attachment menu's style; its corner radius, vertical
    ///     item padding and start-icon tint are forced.
    ///   - enableMultipleAttachments: `true` stages picks in the tray and sends them together;
    ///     `false` sends each pick at once.
    ///   - hideAuxiliaryButton: hides the sticker button and the mic with it.
    ///   - hideMessagePreview: hides the reply preview only; the edit preview always shows.
    ///   - enableRichTextFormatting: shows the formatting toolbar — only with a non-empty
    ///     `enabledFormats`, and never in agent chat.
    ///   - layoutMode: `.multiLine` puts the text on its own row and the buttons, or the
    ///     formatting toolbar, on a second row.
    ///   - disableTypingEvents: no typing events are sent (MC:503-505).
    ///   - disableSoundForMessages: **no effect** — Compose never reads it (android-bugs #3).
    ///   - disableMentions: drops every text formatter, custom ones included.
    ///   - maxLines: the `.singleLine` input grows to this many lines, then scrolls (ENG-57383);
    ///     `.multiLine` ignores it and caps at about 200 pt, as Compose does (android-bugs #2).
    ///   - placeholderText: the input's placeholder; `nil` uses the localized default.
    ///   - enabledFormats: the formats the toolbar offers. Non-empty also turns on the
    ///     selection menu's formats, the code-fence shortcut and mention styling.
    ///   - sendButtonView: replaces the send button; its `onClick` is not gated on `isActive`.
    ///   - secondaryButtonView: replaces the attachment button and its menu.
    ///   - onCameraClick: return `true` to skip the default. The same holds for the other
    ///     option callbacks that return `Bool`.
    ///   - onAttachmentClick: return `true` to keep the attachment menu closed.
    ///   - onVoiceRecordingClick: return `true` to keep the recorder from starting.
    ///   - onAIClick: never fires — the AI button is never shown.
    ///   - onStickerClick: return `true` to keep the sticker keyboard from toggling.
    ///   - onStickerSelected: a sticker was picked, after its send started.
    ///   - hidePollOption: defaults to `true`, as do the two collaborative options; all three
    ///     are also dropped inside a thread.
    ///   - attachmentOptions: custom options, appended after the built-ins (D5). Pushed into
    ///     the store; the menu may not pick them up (android-bugs #8).
    ///   - onAttachmentOptionClick: a custom option — any id that is not built in — was tapped.
    ///   - onPollClick: return `true` to skip the default, the create-poll sheet.
    ///   - textFormatters: `nil` means one mentions formatter.
    ///   - onMentionClick: a suggestion was picked, after it is inserted.
    ///   - trailingToolbarContent: extra content at the end of the formatting toolbar,
    ///     shown only while the toolbar shows.
    ///   - onSendButtonClick: replaces the send — given the prepared message, and nothing is
    ///     sent or edited (android-bugs #1).
    ///   - onError: every error the store reports, once, and the toolkit's own —
    ///     recording, media selection, stickers, collaborative calls.
    ///   - editPreviewView: replaces the edit preview; given the SDK message.
    ///   - replyPreviewView: replaces the reply preview; given the SDK message.
    ///   - auxiliaryButtonView: replaces the sticker and mic buttons; given the store's SDK
    ///     user and group and its id map (MC:1619-1620).
    ///   - imageSource: loads the sticker images and previews; defaults to the Kit's shared
    ///     cached loader.
    public init(
        user: User? = nil,
        group: CometChatSDK.Group? = nil,
        parentMessageId: Int = -1,
        store: MessageComposerStore? = nil,
        style: CometChatMessageComposerStyle = .init(),
        attachmentPopupStyle: PopupMenuStyle = .init(),
        attachmentTrayStyle: CometChatAttachmentTrayStyle = .init(),
        attachmentTileStyle: CometChatAttachmentTileStyle = .init(),
        attachmentErrorAlertStyle: CometChatErrorAlertStyle = .init(),
        enableMultipleAttachments: Bool = true,
        hideAttachmentButton: Bool = false,
        hideVoiceRecordingButton: Bool = false,
        hideSendButton: Bool = false,
        hideAuxiliaryButton: Bool = false,
        hideStickersButton: Bool = false,
        hideMessagePreview: Bool = false,
        enableRichTextFormatting: Bool = false,
        layoutMode: ComposerLayoutMode = .singleLine,
        disableTypingEvents: Bool = false,
        disableSoundForMessages: Bool = false,
        disableMentions: Bool = false,
        maxLines: Int = 5,
        placeholderText: String? = nil,
        enabledFormats: Set<RichTextFormat> = [],
        headerView: (() -> AnyView)? = nil,
        footerView: (() -> AnyView)? = nil,
        sendButtonView: ComposerSendButtonView? = nil,
        secondaryButtonView: ComposerSecondaryButtonView? = nil,
        auxiliaryButtonView: ((_ user: User?, _ group: CometChatSDK.Group?,
                               _ idMap: [String: String]) -> AnyView)? = nil,
        editPreviewView: ((_ message: BaseMessage, _ onClose: @escaping () -> Void) -> AnyView)? = nil,
        replyPreviewView: ((_ message: BaseMessage, _ onClose: @escaping () -> Void) -> AnyView)? = nil,
        onSendButtonClick: ((BaseMessage) -> Void)? = nil,
        onError: ((CometChatError) -> Void)? = nil,
        onTextChanged: ((String) -> Void)? = nil,
        onCameraClick: (() -> Bool)? = nil,
        onImageClick: (() -> Bool)? = nil,
        onVideoClick: (() -> Bool)? = nil,
        onAudioClick: (() -> Bool)? = nil,
        onDocumentClick: (() -> Bool)? = nil,
        onAttachmentClick: (() -> Bool)? = nil,
        onVoiceRecordingClick: (() -> Bool)? = nil,
        onAIClick: (() -> Bool)? = nil,
        onStickerClick: (() -> Bool)? = nil,
        stickerKeyboardStyle: CometChatStickerKeyboardStyle = .init(),
        onStickerSelected: ((Sticker) -> Void)? = nil,
        hideCameraOption: Bool = false,
        hideImageOption: Bool = false,
        hideVideoOption: Bool = false,
        hideAudioOption: Bool = false,
        hideFileOption: Bool = false,
        hidePollOption: Bool = true,
        hideCollaborativeDocumentOption: Bool = true,
        hideCollaborativeWhiteboardOption: Bool = true,
        attachmentOptions: [ComposerAttachmentOption] = [],
        onAttachmentOptionClick: ((ComposerAttachmentOption) -> Void)? = nil,
        onPollClick: (() -> Bool)? = nil,
        onCollaborativeDocumentClick: (() -> Bool)? = nil,
        onCollaborativeWhiteboardClick: (() -> Bool)? = nil,
        textFormatters: [any CometChatTextFormatter]? = nil,
        suggestionListStyle: CometChatSuggestionListStyle = .init(),
        onMentionClick: ((SuggestionItem) -> Void)? = nil,
        trailingToolbarContent: ComposerTrailingToolbarContent? = nil,
        imageSource: any ImageSource = CometChatSharedImageSource()
    ) {
        // Nothing starts here: `State(wrappedValue:)` keeps only the first initialiser's
        // values, so the target, the flags and the listeners are applied in `body`.
        _store = State(wrappedValue: store ?? MessageComposerStore())
        _inputState = State(wrappedValue: MessageComposerInputState())
        _stickerStore = State(wrappedValue: CometChatStickerKeyboardStore())
        _recorder = State(wrappedValue: ComposerRecorderSession())
        _menuMemo = State(wrappedValue: ComposerAttachmentMenuMemo())
        self.user = user; self.group = group; self.parentMessageId = parentMessageId
        self.style = style
        self.attachmentPopupStyle = attachmentPopupStyle
        self.attachmentTrayStyle = attachmentTrayStyle
        self.attachmentTileStyle = attachmentTileStyle
        self.attachmentErrorAlertStyle = attachmentErrorAlertStyle
        self.enableMultipleAttachments = enableMultipleAttachments
        self.hideAttachmentButton = hideAttachmentButton
        self.hideVoiceRecordingButton = hideVoiceRecordingButton
        self.hideSendButton = hideSendButton
        self.hideAuxiliaryButton = hideAuxiliaryButton
        self.hideStickersButton = hideStickersButton
        self.hideMessagePreview = hideMessagePreview
        self.enableRichTextFormatting = enableRichTextFormatting
        self.layoutMode = layoutMode
        self.disableTypingEvents = disableTypingEvents
        self.disableSoundForMessages = disableSoundForMessages
        self.disableMentions = disableMentions
        self.maxLines = maxLines
        self.placeholderText = placeholderText
        self.enabledFormats = enabledFormats
        self.headerView = headerView; self.footerView = footerView
        self.sendButtonView = sendButtonView
        self.secondaryButtonView = secondaryButtonView
        self.auxiliaryButtonView = auxiliaryButtonView
        self.editPreviewView = editPreviewView
        self.replyPreviewView = replyPreviewView
        self.onSendButtonClick = onSendButtonClick
        self.onError = onError
        self.onTextChanged = onTextChanged
        self.onCameraClick = onCameraClick; self.onImageClick = onImageClick
        self.onVideoClick = onVideoClick; self.onAudioClick = onAudioClick
        self.onDocumentClick = onDocumentClick; self.onAttachmentClick = onAttachmentClick
        self.onVoiceRecordingClick = onVoiceRecordingClick; self.onAIClick = onAIClick
        self.onStickerClick = onStickerClick
        self.stickerKeyboardStyle = stickerKeyboardStyle
        self.onStickerSelected = onStickerSelected
        self.hideCameraOption = hideCameraOption; self.hideImageOption = hideImageOption
        self.hideVideoOption = hideVideoOption; self.hideAudioOption = hideAudioOption
        self.hideFileOption = hideFileOption; self.hidePollOption = hidePollOption
        self.hideCollaborativeDocumentOption = hideCollaborativeDocumentOption
        self.hideCollaborativeWhiteboardOption = hideCollaborativeWhiteboardOption
        self.attachmentOptions = attachmentOptions
        self.onAttachmentOptionClick = onAttachmentOptionClick
        self.onPollClick = onPollClick
        self.onCollaborativeDocumentClick = onCollaborativeDocumentClick
        self.onCollaborativeWhiteboardClick = onCollaborativeWhiteboardClick
        self.textFormatters = textFormatters
        self.suggestionListStyle = suggestionListStyle
        self.onMentionClick = onMentionClick
        self.trailingToolbarContent = trailingToolbarContent
        self.imageSource = imageSource
    }

    // MARK: Body

    /// The pure composer over the store's values, with the toast, the image viewer and the
    /// video player it presents.
    public var body: some View {
        relay.onError = onError
        return pureComposer
            .cometChatImageSource(imageSource)
            .cometChatToast($errorToast)
            .cometChatImageViewer(request: $imageViewerRequest)
            .cometChatSystemVideoPlayer(url: $videoURL)
            // MC:468-473 — the receiver and thread, keyed on the ids.
            .task(id: TargetKey(uid: user?.uid, guid: group?.guid, parentMessageId: parentMessageId)) {
                applyTarget()
            }
            // MC:476-495.
            .onChange(of: optionVisibility, initial: true) { _, flags in flags.apply(to: store) }
            // MC:498-500.
            .onChange(of: attachmentOptions, initial: true) { _, options in store.setAttachmentOptions(options) }
            // MC:503-505.
            .onChange(of: disableTypingEvents, initial: true) { _, disabled in store.disableTypingEvents = disabled }
            // MC:685-693 — `ComposeMessage` text into the first segment, then cleared.
            .onChange(of: store.composeText, initial: true) { _, text in applyComposeText(text) }
            // Android's view model adds its listeners when it is created (VM:361-365).
            .task { store.start() }
            // MC:595-601 — the formatters' user and group.
            .task(id: FormatterKey(uid: user?.uid, guid: group?.guid,
                                   formatterIDs: textFormatters?.map { ObjectIdentifier($0) },
                                   disableMentions: disableMentions)) {
                syncFormatters()
            }
            // MC:906-1035 — the edit prefill.
            .task(id: EditKey(message: store.editMessage.map { ObjectIdentifier($0) },
                              formatterIDs: textFormatters?.map { ObjectIdentifier($0) },
                              disableMentions: disableMentions)) {
                prefillEdit()
            }
            // MC:1038-1053 — each error the store reports.
            .task(id: ObjectIdentifier(store)) { await collectErrors() }
            // MC:507-509.
            .onDisappear { store.endTyping() }
    }

    /// The pure composer with the store's values and Compose's wiring.
    var pureComposer: CometChatUI.CometChatMessageComposer {
        let store = store
        let state = inputState
        let editMessage = store.editMessage
        let replyMessage = store.replyMessage
        let formatters = state.effectiveTextFormatters
        let sdkUser = store.user
        let sdkGroup = store.group
        let idMap = store.idMap
        return CometChatUI.CometChatMessageComposer(
            user: sdkUser.map(UserMapper.map),
            group: sdkGroup.map(ConversationMapper.map),
            inputState: state,
            isAIGenerating: store.isAIGenerating,
            editPreview: editMessage.map { ComposerMapper.editPreview(for: $0, formatters: formatters) },
            replyPreview: replyMessage.map { ComposerMapper.replyPreview(for: $0, formatters: formatters) },
            attachmentTiles: store.attachmentTiles,
            maxAttachmentCount: store.maxAttachmentCount,
            composerMode: store.composerMode,
            idMap: idMap,
            attachmentOptions: menuMemo.options(for: store),
            stickerKeyboardUIState: stickerStore.uiState,
            stickerSets: stickerStore.stickerSets,
            selectedStickerSetIndex: stickerStore.selectedSetIndex,
            style: style,
            attachmentPopupStyle: attachmentPopupStyle,
            attachmentTrayStyle: attachmentTrayStyle,
            attachmentTileStyle: attachmentTileStyle,
            attachmentErrorAlertStyle: attachmentErrorAlertStyle,
            enableMultipleAttachments: enableMultipleAttachments,
            hideAttachmentButton: hideAttachmentButton,
            hideVoiceRecordingButton: hideVoiceRecordingButton,
            hideSendButton: hideSendButton,
            hideAuxiliaryButton: hideAuxiliaryButton,
            hideStickersButton: hideStickersButton,
            hideMessagePreview: hideMessagePreview,
            enableRichTextFormatting: enableRichTextFormatting,
            layoutMode: layoutMode,
            disableMentions: disableMentions,
            maxLines: maxLines,
            placeholderText: placeholderText,
            enabledFormats: enabledFormats,
            headerView: headerView,
            footerView: footerView,
            sendButtonView: sendButtonView,
            secondaryButtonView: secondaryButtonView,
            // The SDK-typed slots — the store's user, group and messages (MC:1253-1287, 1619).
            auxiliaryButtonView: auxiliaryButtonView.map { slot in
                { _, _, _ in slot(sdkUser, sdkGroup, idMap) }
            },
            editPreviewView: editPreviewView.map { slot in
                { _, onClose in editMessage.map { slot($0, onClose) } ?? AnyView(EmptyView()) }
            },
            replyPreviewView: replyPreviewView.map { slot in
                { _, onClose in replyMessage.map { slot($0, onClose) } ?? AnyView(EmptyView()) }
            },
            onTextChanged: onTextChanged,
            onCameraClick: onCameraClick,
            onImageClick: onImageClick,
            onVideoClick: onVideoClick,
            onAudioClick: onAudioClick,
            onDocumentClick: onDocumentClick,
            onAttachmentClick: onAttachmentClick,
            onVoiceRecordingClick: onVoiceRecordingClick,
            onAIClick: onAIClick,
            onStickerClick: onStickerClick,
            stickerKeyboardStyle: stickerKeyboardStyle,
            onStickerSelected: onStickerSelected,
            hideCameraOption: hideCameraOption,
            hideImageOption: hideImageOption,
            hideVideoOption: hideVideoOption,
            hideAudioOption: hideAudioOption,
            hideFileOption: hideFileOption,
            hidePollOption: hidePollOption,
            hideCollaborativeDocumentOption: hideCollaborativeDocumentOption,
            hideCollaborativeWhiteboardOption: hideCollaborativeWhiteboardOption,
            onAttachmentOptionClick: onAttachmentOptionClick,
            onPollClick: onPollClick,
            onCollaborativeDocumentClick: onCollaborativeDocumentClick,
            onCollaborativeWhiteboardClick: onCollaborativeWhiteboardClick,
            textFormatters: textFormatters,
            suggestionListStyle: suggestionListStyle,
            onMentionClick: onMentionClick,
            trailingToolbarContent: trailingToolbarContent,
            // The store's actions (MC:1254-1335, 1655-1729, 1914-1922).
            onSendClick: { [onSendButtonClick, enableMultipleAttachments] in
                ComposerSend.handleSend(store: store, state: state,
                                        enableMultipleAttachments: enableMultipleAttachments,
                                        onSendButtonClick: onSendButtonClick)
            },
            onStartTyping: { store.startTyping() },
            onEndTyping: { store.endTyping() },
            onStartRecording: { store.startRecordingMode() },
            onEditPreviewClose: { store.clearEditMessage() },
            onReplyPreviewClose: { store.clearReplyMessage() },
            recorderState: recorder.store.state,
            recorderActions: recorder.actions,
            onError: onError,
            onSubmitRecording: { file in
                // A recorded voice note — marked so the receiver shows a voice-note bubble.
                store.sendMediaMessage(file, contentType: "audio", isVoiceNote: true)
            },
            onExitRecording: { store.exitRecordingMode() },
            onSendSticker: { sticker in
                store.sendStickerMessage(stickerUrl: sticker.url, stickerName: sticker.name,
                                         pushNotificationMessage: CometChatStrings.composerSharedSticker)
            },
            onSelectStickerSet: { [stickerStore] in stickerStore.selectStickerSet($0) },
            onRetryStickers: { [stickerStore] in stickerStore.retry() },
            onStickerKeyboardAppear: { [stickerStore] in stickerStore.start() },
            onStageAttachments: { store.stageAttachments($0) },
            onSendMedia: { file, type in store.sendMediaMessage(file, contentType: type) },
            onRemoveAttachment: { store.removeAttachment($0) },
            onRetryAttachment: { store.retryAttachment($0) },
            onAttachmentPreview: { preview in presentPreview(preview) },
            onCreatePoll: { question, options, completion in
                store.createPoll(question: question, options: options,
                                 onSuccess: { completion(nil) }, onError: { completion($0) })
            },
            onCreateCollaborativeDocument: { completion in
                store.createCollaborativeDocument(onSuccess: { completion(nil) }, onError: { completion($0) })
            },
            onCreateCollaborativeWhiteboard: { completion in
                store.createCollaborativeWhiteboard(onSuccess: { completion(nil) }, onError: { completion($0) })
            })
    }

    // MARK: Effects

    struct TargetKey: Equatable {
        let uid: String?
        let guid: String?
        let parentMessageId: Int
    }

    struct FormatterKey: Equatable {
        let uid: String?
        let guid: String?
        let formatterIDs: [ObjectIdentifier]?
        let disableMentions: Bool
    }

    struct EditKey: Equatable {
        let message: ObjectIdentifier?
        let formatterIDs: [ObjectIdentifier]?
        let disableMentions: Bool
    }

    /// The eight `hide…Option` flags, pushed into the store as its `show…` flags (MC:476-495).
    struct OptionVisibility: Equatable {
        let camera, image, video, audio, file, poll, document, whiteboard: Bool

        @MainActor func apply(to store: MessageComposerStore) {
            store.setCameraOptionVisibility(!camera)
            store.setImageOptionVisibility(!image)
            store.setVideoOptionVisibility(!video)
            store.setAudioOptionVisibility(!audio)
            store.setFileOptionVisibility(!file)
            store.setPollOptionVisibility(!poll)
            store.setCollaborativeDocumentOptionVisibility(!document)
            store.setCollaborativeWhiteboardOptionVisibility(!whiteboard)
        }
    }

    var optionVisibility: OptionVisibility {
        OptionVisibility(camera: hideCameraOption, image: hideImageOption, video: hideVideoOption,
                         audio: hideAudioOption, file: hideFileOption, poll: hidePollOption,
                         document: hideCollaborativeDocumentOption,
                         whiteboard: hideCollaborativeWhiteboardOption)
    }

    /// MC:468-473.
    func applyTarget() {
        if let user { store.setUser(user) }
        if let group { store.setGroup(group) }
        if parentMessageId > -1 { store.setParentMessageId(parentMessageId) }
    }

    /// MC:685-693: non-empty text replaces the first segment's, then the store forgets it.
    func applyComposeText(_ text: String) {
        guard !text.isEmpty else { return }
        inputState.setComposeText(text)
        store.clearComposeText()
    }

    /// MC:595-601 — the parameters' user and group, `nil` included, into every formatter.
    func syncFormatters() {
        for formatter in inputState.effectiveTextFormatters {
            formatter.setUser(user)
            formatter.setGroup(group)
        }
    }

    /// MC:906-1035.
    func prefillEdit() {
        guard let message = store.editMessage else { return }
        ComposerEditPrefill.apply(message, to: inputState, formatters: inputState.effectiveTextFormatters,
                                  disableMentions: disableMentions)
    }

    /// MC:1038-1053.
    func collectErrors() async {
        let store = store
        for await error in store.errorEvent {
            ComposerErrors.handle(error, maxAttachmentCount: store.maxAttachmentCount,
                                  toast: { errorToast = $0 }, onError: relay.onError)
        }
    }

    /// MC:2963-3009 (D-57): images in the Kit's viewer, video in the system player.
    func presentPreview(_ preview: ComposerAttachmentPreview) {
        let route = Self.route(preview)
        if let image = route.image { imageViewerRequest = image }
        if let video = route.video { videoURL = video }
    }

    /// Which presentation a tile's preview takes.
    static func route(_ preview: ComposerAttachmentPreview) -> (image: MediaViewerRequest?, video: URL?) {
        switch preview {
        case .imageViewer(let request): (request, nil)
        case .systemVideoPlayer(let url, _): (nil, url)
        }
    }

    // MARK: Test seams

    /// The composer over this sticker keyboard store — tests.
    func stickerKeyboardStore(_ stickerStore: CometChatStickerKeyboardStore) -> Self {
        var copy = self
        copy._stickerStore = State(wrappedValue: stickerStore)
        return copy
    }

    /// The composer over this recorder session — tests.
    func recorderSession(_ session: ComposerRecorderSession) -> Self {
        var copy = self
        copy._recorder = State(wrappedValue: session)
        return copy
    }

    /// The composer over this input — tests.
    func inputState(_ state: MessageComposerInputState) -> Self {
        var copy = self
        copy._inputState = State(wrappedValue: state)
        return copy
    }
}
