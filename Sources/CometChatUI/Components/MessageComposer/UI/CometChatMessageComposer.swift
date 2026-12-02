import SwiftUI

// The pure message composer (C3). No SDK, no session: it renders values and reports
// taps, so every state renders in the storybook with no login. Behaviour copies
// Compose's `CometChatMessageComposer` (MC, ff3d94b42); the look is v5's compact
// composer (`Components/Compact Message Composer/`, origin/master-v5).
//
// ONE view tree (plan D2). `body` never switches over state: every region sits at a
// fixed position and is empty — zero height — when it has nothing to show. The text
// view is created once for the component's lifetime; a `switch` would recreate it
// and drop the keyboard, the caret and an IME composition mid-typing (traps.md).
//
//   container (chrome — glass on iOS 26, v5's opaque look on 18–25; D7)
//   ├── headerView                      slot
//   ├── suggestion list                 composer/mentions    (state 20)
//   ├── mention-limit info row          composer/mentions    (state 35)
//   ├── compose box                     ComposerBox.swift
//   │   ├── edit preview                composer/previews    (state 6)
//   │   ├── reply preview               composer/previews    (states 7, 8)
//   │   ├── recorder                    composer/recording   (18, 19, 31, 34)
//   │   ├── input row                   ComposerInputRow.swift (states 1–3, 25)
//   │   ├── attachment tray             ComposerAttachments.swift (12–14, 36)
//   │   ├── formatting toolbar          composer/formatting  (9–11, 39)
//   │   └── second row                  composer/multiline   (32, 33)
//   ├── footerView                      slot
//   └── sticker keyboard                composer/stickers    (state 37)
//
// The store's actions are callbacks (`onSendClick`, `onStartTyping`, …): the pure
// layer cannot send. The connected layer supplies them, and the input state, whose
// markdown it sends (CometChatSwiftUI.md §2).

/// The pure message composer: a text input with attachment, voice, sticker and send
/// buttons, edit and reply previews, an attachment tray, mention suggestions, an optional
/// formatting toolbar, an inline audio recorder and a sticker keyboard.
///
/// It imports no SDK and holds no session. It renders the values it is given and reports
/// taps through callbacks, so every state renders without a login. The store's actions —
/// send, typing, recording, staging, stickers, polls — are the `on…` callbacks the
/// connected `CometChatSwiftUI.CometChatMessageComposer` supplies; left `nil`, a tap does
/// nothing beyond the composer's own local state.
///
/// Slots can be passed here or set with the `cometChatMessageComposer…` modifiers; an
/// initialiser argument wins over a modifier.
public struct CometChatMessageComposer: View {

    // MARK: Data — the store's values (plan §3.1)

    let user: ChatUser?
    let group: ChatGroup?
    let inputState: MessageComposerInputState?
    let isAIGenerating: Bool
    let editPreview: ComposerMessagePreview?
    let replyPreview: ComposerMessagePreview?
    let attachmentTiles: [AttachmentUploadTile]
    /// The store's read-only `maxAttachmentCount` — the server's file-count setting, else
    /// 10 (VM:337-341). The pickers' cap and the tray's toasts count against it (MC:528-530).
    let maxAttachmentCount: Int
    let composerMode: ComposerMode
    let idMap: [String: String]
    /// The attachment menu's options, as the store's `getDefaultAttachmentOptions` builds
    /// them — the built-ins its flags allow, then the custom options, appended (D5;
    /// VM:681-783). The composer drops the built-ins its own hide flags hide.
    let attachmentOptions: [ComposerAttachmentOption]
    /// The sticker keyboard's store values (state 37) — `CometChatStickerKeyboardStore`'s
    /// `uiState`, `stickerSets` and `selectedSetIndex`. Compose's composer composes the
    /// connected keyboard, which owns them (MC:1909); here the connected layer passes them.
    let stickerKeyboardUIState: StickerKeyboardUIState
    let stickerSets: [StickerSet]
    let selectedStickerSetIndex: Int

    // MARK: Style

    let style: CometChatMessageComposerStyle
    /// Compose's `attachmentPopupStyle` (MC:235) — the menu's; three fields are forced
    /// (MC:1068-1074; android-bugs #95).
    let attachmentPopupStyle: PopupMenuStyle
    /// Compose's `attachmentTrayStyle` (MC:236).
    let attachmentTrayStyle: CometChatAttachmentTrayStyle
    /// Compose's `attachmentTileStyle` (MC:237).
    let attachmentTileStyle: CometChatAttachmentTileStyle
    /// Compose's `attachmentErrorAlertStyle` (MC:238) — a rejected tile's reason.
    let attachmentErrorAlertStyle: CometChatErrorAlertStyle
    /// Compose's `stickerKeyboardStyle` (MC:326), handed to the keyboard as it is (MC:1913).
    let stickerKeyboardStyle: CometChatStickerKeyboardStyle

    // MARK: Compose parameters (surface.md §2)

    let enableMultipleAttachments: Bool
    let hideAttachmentButton: Bool
    let hideVoiceRecordingButton: Bool
    let hideSendButton: Bool
    let hideAuxiliaryButton: Bool
    let hideStickersButton: Bool
    let hideMessagePreview: Bool
    let enableRichTextFormatting: Bool
    let layoutMode: ComposerLayoutMode
    /// The storybook's seed for state 33: the second row starts on the formatting
    /// toolbar. Not API — Compose has no such input, and the View toolkit's
    /// `setShowFormattingToolbar` is UIKit's only (surface.md §2.1).
    package var seedsMultilineFormattingToolbar = false
    let disableMentions: Bool
    /// No effect — Compose declares it and never reads it (MC:262; android-bugs #2).
    let maxLines: Int
    let placeholderText: String?
    let enabledFormats: Set<RichTextFormat>
    let hideCameraOption: Bool
    let hideImageOption: Bool
    let hideVideoOption: Bool
    let hideAudioOption: Bool
    let hideFileOption: Bool
    let hidePollOption: Bool
    let hideCollaborativeDocumentOption: Bool
    let hideCollaborativeWhiteboardOption: Bool
    /// `nil` means one mentions formatter; `disableMentions` empties the list, custom
    /// formatters included (MC:575-581; android-bugs #5).
    let textFormatters: [any CometChatTextFormatter]?
    /// The mention suggestion list's style (MC:446).
    let suggestionListStyle: CometChatSuggestionListStyle

    // MARK: Slots

    let headerView: (() -> AnyView)?
    let footerView: (() -> AnyView)?
    let sendButtonView: ComposerSendButtonView?
    let secondaryButtonView: ComposerSecondaryButtonView?
    let auxiliaryButtonView: ComposerAuxiliaryButtonView?
    let editPreviewView: ComposerPreviewView?
    let replyPreviewView: ComposerPreviewView?
    let trailingToolbarContent: ComposerTrailingToolbarContent?

    // MARK: Compose callbacks

    let onTextChanged: ((String) -> Void)?
    let onCameraClick: (() -> Bool)?
    let onImageClick: (() -> Bool)?
    let onVideoClick: (() -> Bool)?
    let onAudioClick: (() -> Bool)?
    let onDocumentClick: (() -> Bool)?
    let onAttachmentClick: (() -> Bool)?
    let onVoiceRecordingClick: (() -> Bool)?
    /// Never fires — Compose hard-hides the AI button and has no default (MC:1626, 2072;
    /// android-bugs #4).
    let onAIClick: (() -> Bool)?
    let onStickerClick: (() -> Bool)?
    let onStickerSelected: ((Sticker) -> Void)?
    let onAttachmentOptionClick: ((ComposerAttachmentOption) -> Void)?
    let onPollClick: (() -> Bool)?
    let onCollaborativeDocumentClick: (() -> Bool)?
    let onCollaborativeWhiteboardClick: (() -> Bool)?
    /// A suggestion was picked — after it is inserted, before `onTextChanged` (MC:1185).
    let onMentionClick: ((SuggestionItem) -> Void)?

    // MARK: Store actions — where Compose calls the view model

    /// The send button was tapped (MC:1703-1725). Not gated on `isActive` when a custom
    /// `sendButtonView` calls it (android-bugs #12).
    let onSendClick: (() -> Void)?
    /// `startTyping()` — on every value change with text (MC:2522-2523; D8).
    let onStartTyping: (() -> Void)?
    /// `endTyping()` — on a value change that leaves the input empty (MC:2524-2525).
    let onEndTyping: (() -> Void)?
    /// `startRecordingMode()` — the mic, unless `onVoiceRecordingClick` returned `true`
    /// (MC:1655-1658).
    let onStartRecording: (() -> Void)?
    /// `clearEditMessage()` — the edit preview's close; the input is cleared too (MC:1254-1256).
    let onEditPreviewClose: (() -> Void)?
    /// `clearReplyMessage()` — the reply preview's close; the input stays (MC:1274-1275).
    let onReplyPreviewClose: (() -> Void)?
    /// `sendStickerMessage(url, name, cometchat_shared_sticker)` — a sticker was picked
    /// (MC:1914-1922). `onStickerSelected` follows it; the keyboard stays open.
    let onSendSticker: ((Sticker) -> Void)?
    /// The sticker keyboard store's `selectStickerSet(_:)` — a tab, or a swipe to a page.
    let onSelectStickerSet: ((Int) -> Void)?
    /// The sticker keyboard store's `retry()` — the error state's Retry.
    let onRetryStickers: (() -> Void)?
    /// The sticker keyboard appeared. Compose composes its keyboard only while it is open,
    /// so its view model — which fetches when created — comes into being on the first open
    /// (MC:1904-1909); the connected layer starts the sticker store here.
    let onStickerKeyboardAppear: (() -> Void)?

    // MARK: The inline audio recorder (composer/recording)

    /// The recorder store's state — what the recorder shows while `composerMode` is
    /// `.recording` (MC:1314-1335). A value, so every recorder state renders with no
    /// microphone.
    let recorderState: InlineAudioRecorderState
    /// What the recorder asks of its engine and store; the connected layer wires them.
    let recorderActions: InlineAudioRecorderActions
    /// Compose's `onError` — here the recorder's failures, as `RECORDING_ERROR`
    /// (MC:1331-1334), and the sticker keyboard's error states while it is shown, or one
    /// it appears in (MC:1925-1927; SKC:114-118).
    let onError: ((CometChatError) -> Void)?
    /// A recorded voice note to send at once — `sendMediaMessage(file, audio,
    /// isVoiceNote = true)` (MC:1323-1326). Recording mode is left right after.
    let onSubmitRecording: ((URL) -> Void)?
    /// `exitRecordingMode()` — after a send, a delete or an error (MC:1326, 1329, 1333).
    let onExitRecording: (() -> Void)?

    // MARK: Attachments (composer/attachments) — the store's actions

    /// `stageAttachments(inputs)` — picked, dropped or pasted files, with multiple
    /// attachments on (MC:733-756).
    let onStageAttachments: (([StagedAttachmentInput]) -> Void)?
    /// `sendMediaMessage(file, type)` — a single pick with multiple attachments off, sent at
    /// once with the picker's type (MC:2939-2953).
    let onSendMedia: ((URL, String) -> Void)?
    /// `removeAttachment(tile)` — a tile's ✕, which cancels an upload or removes a file
    /// (MC:1298-1299).
    let onRemoveAttachment: ((AttachmentUploadTile) -> Void)?
    /// `retryAttachment(tile)` — a tap on a failed tile (MC:1300).
    let onRetryAttachment: ((AttachmentUploadTile) -> Void)?
    /// An uploaded image or video was tapped: present the preview (MC:1301, 2963-3009).
    let onAttachmentPreview: ((ComposerAttachmentPreview) -> Void)?
    /// `createPoll(question, options, onSuccess, onError)` — the form's Send. Call the
    /// completion with `nil` on success, or the error (MC:2045-2061).
    let onCreatePoll: ((_ question: String, _ options: [String?],
                        _ completion: @escaping (CometChatError?) -> Void) -> Void)?
    /// `createCollaborativeDocument(onSuccess, onError)` — completion as ``onCreatePoll``
    /// (MC:1443-1455).
    let onCreateCollaborativeDocument: ((_ completion: @escaping (CometChatError?) -> Void) -> Void)?
    /// `createCollaborativeWhiteboard(onSuccess, onError)` (MC:1461-1473).
    let onCreateCollaborativeWhiteboard: ((_ completion: @escaping (CometChatError?) -> Void) -> Void)?

    /// Creates a composer from the store's values, its styles, Compose's parameters and
    /// the callbacks that stand in for the store's actions.
    ///
    /// Parameters not listed keep Compose's name and meaning; every argument is optional.
    ///
    /// - Parameters:
    ///   - user: The receiver in a one-to-one chat. A user whose role is `@agentic` turns
    ///     on agent chat: attachment, voice and sticker buttons and the formatting toolbar
    ///     are hidden.
    ///   - inputState: The text input's editing state. `nil` makes the composer keep its
    ///     own; pass one to read or send the draft from outside.
    ///   - isAIGenerating: An agent reply is streaming; the send button shows its stop icon and
    ///     takes no tap.
    ///   - editPreview: The message being edited, shown above the input.
    ///   - replyPreview: The message being replied to, shown above the input unless
    ///     `hideMessagePreview` is set.
    ///   - attachmentTiles: The staged attachments the tray shows.
    ///   - maxAttachmentCount: How many attachments may be staged at once.
    ///   - composerMode: `.recording` swaps the input row for the inline recorder.
    ///   - idMap: The store's receiver id map, handed to `auxiliaryButtonView`.
    ///   - attachmentOptions: The attachment menu's options before the `hide…Option` flags
    ///     apply.
    ///   - stickerKeyboardUIState: The sticker keyboard's loading, content, empty or error state.
    ///   - selectedStickerSetIndex: The sticker set whose page the keyboard shows.
    ///   - attachmentPopupStyle: The attachment menu's style; corner radius, vertical item
    ///     padding and start-icon tint are forced.
    ///   - enableMultipleAttachments: `true` stages picks in the tray; `false` sends each
    ///     pick at once through `onSendMedia`.
    ///   - hideAuxiliaryButton: Hides the sticker button and the mic with it.
    ///   - hideMessagePreview: Hides the reply preview only; the edit preview always shows.
    ///   - enableRichTextFormatting: Shows the formatting toolbar — only when
    ///     `enabledFormats` is non-empty too.
    ///   - layoutMode: `.multiLine` puts the text on its own row and the buttons, or the
    ///     formatting toolbar, on a second row.
    ///   - disableMentions: Drops every text formatter, custom ones included.
    ///   - maxLines: The `.singleLine` input grows to this many lines, then scrolls (ENG-57383).
    ///     `.multiLine` ignores it and caps at about 200 pt, as Compose does.
    ///   - placeholderText: The input's placeholder; `nil` uses the localized default.
    ///   - enabledFormats: The formats the toolbar offers. Non-empty also turns on the
    ///     selection menu's formats, the ```` ``` ```` fence and mention styling.
    ///   - secondaryButtonView: Replaces the attachment button and its menu.
    ///   - auxiliaryButtonView: Replaces the sticker button and the mic.
    ///   - onCameraClick: Return `true` to skip the default. The same holds for the other
    ///     `() -> Bool` option and button callbacks.
    ///   - onAttachmentClick: Return `true` to keep the attachment menu closed.
    ///   - onVoiceRecordingClick: Return `true` to keep the recorder from starting.
    ///   - onAIClick: Never fires — the AI button is never shown.
    ///   - onStickerClick: Return `true` to keep the sticker keyboard from toggling.
    ///   - onAttachmentOptionClick: A custom option — any id that is not built in — was tapped.
    ///   - hidePollOption: Defaults to `true`, as do the two collaborative options.
    ///   - textFormatters: `nil` means one mentions formatter.
    ///   - trailingToolbarContent: Extra content at the end of the formatting toolbar,
    ///     shown only while the toolbar shows.
    ///   - onSendClick: The send button was tapped. Not gated on the button being active.
    ///   - onStartTyping: The input changed and holds text.
    ///   - onEndTyping: The input changed and is empty.
    ///   - onStartRecording: The mic was tapped and `onVoiceRecordingClick` did not return `true`.
    ///   - onEditPreviewClose: The edit preview's close; the composer also clears the input.
    ///   - onReplyPreviewClose: The reply preview's close; the input stays.
    ///   - recorderState: What the recorder shows while `composerMode` is `.recording`.
    ///   - recorderActions: What the recorder asks of its engine and store.
    ///   - onError: The recorder's failures, as `RECORDING_ERROR`, and the sticker
    ///     keyboard's error states.
    ///   - onSubmitRecording: A recorded voice note to send; recording mode is left right after.
    ///   - onExitRecording: Leave recording mode — after a send, a delete or an error.
    ///   - onSendSticker: A sticker was picked; send it. `onStickerSelected` follows.
    ///   - onStickerKeyboardAppear: The sticker keyboard appeared; start the sticker store.
    ///   - onStageAttachments: Stage picked, dropped or pasted files, with multiple
    ///     attachments on.
    ///   - onSendMedia: Send one picked file at once with its message type, with multiple
    ///     attachments off.
    ///   - onAttachmentPreview: An uploaded image or video tile was tapped.
    ///   - onCreatePoll: The create-poll form's Send. Call the completion with `nil` on
    ///     success, or the error, which the form shows.
    ///   - onCreateCollaborativeDocument: The document option's default action; completion
    ///     as `onCreatePoll`. A failure shows a toast.
    ///   - onCreateCollaborativeWhiteboard: As `onCreateCollaborativeDocument`, for a whiteboard.
    public init(
        user: ChatUser? = nil,
        group: ChatGroup? = nil,
        inputState: MessageComposerInputState? = nil,
        isAIGenerating: Bool = false,
        editPreview: ComposerMessagePreview? = nil,
        replyPreview: ComposerMessagePreview? = nil,
        attachmentTiles: [AttachmentUploadTile] = [],
        maxAttachmentCount: Int = 10,
        composerMode: ComposerMode = .normal,
        idMap: [String: String] = [:],
        attachmentOptions: [ComposerAttachmentOption] = CometChatMessageComposer.builtInAttachmentOptions,
        stickerKeyboardUIState: StickerKeyboardUIState = .loading,
        stickerSets: [StickerSet] = [],
        selectedStickerSetIndex: Int = 0,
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
        disableMentions: Bool = false,
        maxLines: Int = 5,
        placeholderText: String? = nil,
        enabledFormats: Set<RichTextFormat> = [],
        headerView: (() -> AnyView)? = nil,
        footerView: (() -> AnyView)? = nil,
        sendButtonView: ComposerSendButtonView? = nil,
        secondaryButtonView: ComposerSecondaryButtonView? = nil,
        auxiliaryButtonView: ComposerAuxiliaryButtonView? = nil,
        editPreviewView: ComposerPreviewView? = nil,
        replyPreviewView: ComposerPreviewView? = nil,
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
        onAttachmentOptionClick: ((ComposerAttachmentOption) -> Void)? = nil,
        onPollClick: (() -> Bool)? = nil,
        onCollaborativeDocumentClick: (() -> Bool)? = nil,
        onCollaborativeWhiteboardClick: (() -> Bool)? = nil,
        textFormatters: [any CometChatTextFormatter]? = nil,
        suggestionListStyle: CometChatSuggestionListStyle = .init(),
        onMentionClick: ((SuggestionItem) -> Void)? = nil,
        trailingToolbarContent: ComposerTrailingToolbarContent? = nil,
        onSendClick: (() -> Void)? = nil,
        onStartTyping: (() -> Void)? = nil,
        onEndTyping: (() -> Void)? = nil,
        onStartRecording: (() -> Void)? = nil,
        onEditPreviewClose: (() -> Void)? = nil,
        onReplyPreviewClose: (() -> Void)? = nil,
        recorderState: InlineAudioRecorderState = InlineAudioRecorderState(),
        recorderActions: InlineAudioRecorderActions = InlineAudioRecorderActions(),
        onError: ((CometChatError) -> Void)? = nil,
        onSubmitRecording: ((URL) -> Void)? = nil,
        onExitRecording: (() -> Void)? = nil,
        onSendSticker: ((Sticker) -> Void)? = nil,
        onSelectStickerSet: ((Int) -> Void)? = nil,
        onRetryStickers: (() -> Void)? = nil,
        onStickerKeyboardAppear: (() -> Void)? = nil,
        onStageAttachments: (([StagedAttachmentInput]) -> Void)? = nil,
        onSendMedia: ((URL, String) -> Void)? = nil,
        onRemoveAttachment: ((AttachmentUploadTile) -> Void)? = nil,
        onRetryAttachment: ((AttachmentUploadTile) -> Void)? = nil,
        onAttachmentPreview: ((ComposerAttachmentPreview) -> Void)? = nil,
        onCreatePoll: ((_ question: String, _ options: [String?],
                        _ completion: @escaping (CometChatError?) -> Void) -> Void)? = nil,
        onCreateCollaborativeDocument: ((_ completion: @escaping (CometChatError?) -> Void) -> Void)? = nil,
        onCreateCollaborativeWhiteboard: ((_ completion: @escaping (CometChatError?) -> Void) -> Void)? = nil
    ) {
        self.user = user; self.group = group; self.inputState = inputState
        self.isAIGenerating = isAIGenerating
        self.editPreview = editPreview; self.replyPreview = replyPreview
        self.attachmentTiles = attachmentTiles; self.maxAttachmentCount = maxAttachmentCount
        self.composerMode = composerMode
        self.idMap = idMap; self.attachmentOptions = attachmentOptions
        self.stickerKeyboardUIState = stickerKeyboardUIState; self.stickerSets = stickerSets
        self.selectedStickerSetIndex = selectedStickerSetIndex
        self.style = style; self.stickerKeyboardStyle = stickerKeyboardStyle
        self.attachmentPopupStyle = attachmentPopupStyle; self.attachmentTrayStyle = attachmentTrayStyle
        self.attachmentTileStyle = attachmentTileStyle; self.attachmentErrorAlertStyle = attachmentErrorAlertStyle
        self.enableMultipleAttachments = enableMultipleAttachments
        self.hideAttachmentButton = hideAttachmentButton
        self.hideVoiceRecordingButton = hideVoiceRecordingButton
        self.hideSendButton = hideSendButton; self.hideAuxiliaryButton = hideAuxiliaryButton
        self.hideStickersButton = hideStickersButton; self.hideMessagePreview = hideMessagePreview
        self.enableRichTextFormatting = enableRichTextFormatting; self.layoutMode = layoutMode
        self.disableMentions = disableMentions; self.maxLines = maxLines
        self.placeholderText = placeholderText; self.enabledFormats = enabledFormats
        self.headerView = headerView; self.footerView = footerView
        self.sendButtonView = sendButtonView; self.secondaryButtonView = secondaryButtonView
        self.auxiliaryButtonView = auxiliaryButtonView
        self.editPreviewView = editPreviewView; self.replyPreviewView = replyPreviewView
        self.onTextChanged = onTextChanged
        self.onCameraClick = onCameraClick; self.onImageClick = onImageClick
        self.onVideoClick = onVideoClick; self.onAudioClick = onAudioClick
        self.onDocumentClick = onDocumentClick; self.onAttachmentClick = onAttachmentClick
        self.onVoiceRecordingClick = onVoiceRecordingClick; self.onAIClick = onAIClick
        self.onStickerClick = onStickerClick; self.onStickerSelected = onStickerSelected
        self.hideCameraOption = hideCameraOption; self.hideImageOption = hideImageOption
        self.hideVideoOption = hideVideoOption; self.hideAudioOption = hideAudioOption
        self.hideFileOption = hideFileOption; self.hidePollOption = hidePollOption
        self.hideCollaborativeDocumentOption = hideCollaborativeDocumentOption
        self.hideCollaborativeWhiteboardOption = hideCollaborativeWhiteboardOption
        self.onAttachmentOptionClick = onAttachmentOptionClick
        self.onPollClick = onPollClick
        self.onCollaborativeDocumentClick = onCollaborativeDocumentClick
        self.onCollaborativeWhiteboardClick = onCollaborativeWhiteboardClick
        self.textFormatters = textFormatters; self.suggestionListStyle = suggestionListStyle
        self.onMentionClick = onMentionClick
        self.trailingToolbarContent = trailingToolbarContent
        self.onSendClick = onSendClick
        self.onStartTyping = onStartTyping; self.onEndTyping = onEndTyping
        self.onStartRecording = onStartRecording
        self.onEditPreviewClose = onEditPreviewClose; self.onReplyPreviewClose = onReplyPreviewClose
        self.recorderState = recorderState; self.recorderActions = recorderActions
        self.onError = onError
        self.onSubmitRecording = onSubmitRecording; self.onExitRecording = onExitRecording
        self.onSendSticker = onSendSticker; self.onSelectStickerSet = onSelectStickerSet
        self.onRetryStickers = onRetryStickers; self.onStickerKeyboardAppear = onStickerKeyboardAppear
        self.onStageAttachments = onStageAttachments; self.onSendMedia = onSendMedia
        self.onRemoveAttachment = onRemoveAttachment; self.onRetryAttachment = onRetryAttachment
        self.onAttachmentPreview = onAttachmentPreview; self.onCreatePoll = onCreatePoll
        self.onCreateCollaborativeDocument = onCreateCollaborativeDocument
        self.onCreateCollaborativeWhiteboard = onCreateCollaborativeWhiteboard
    }

    // MARK: Environment

    @Environment(\.cometChatTheme) var theme
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.cometChatRenderPath) var renderPath
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.dynamicTypeSize) var dynamicTypeSize
    @Environment(\.layoutDirection) var layoutDirection
    @Environment(\.openURL) var openURL
    @Environment(\.cometChatHiddenMessageComposerElements) var hiddenElements
    /// Where the keyboard-frame notifications come from — `.default`; tests give each
    /// composer its own centre so a parallel suite's real keyboard cannot reach it.
    @Environment(\.composerKeyboardNotificationCenter) var keyboardNotificationCenter

    // Modifier-supplied slots (E3). An explicit initialiser argument wins.
    @Environment(\.cometChatMessageComposerHeaderView) var envHeaderView
    @Environment(\.cometChatMessageComposerFooterView) var envFooterView
    @Environment(\.cometChatMessageComposerSendButtonView) var envSendButtonView
    @Environment(\.cometChatMessageComposerSecondaryButtonView) var envSecondaryButtonView
    @Environment(\.cometChatMessageComposerAuxiliaryButtonView) var envAuxiliaryButtonView
    @Environment(\.cometChatMessageComposerEditPreviewView) var envEditPreviewView
    @Environment(\.cometChatMessageComposerReplyPreviewView) var envReplyPreviewView
    @Environment(\.cometChatMessageComposerTrailingToolbarContent) var envTrailingToolbarContent

    // MARK: Local state — what Compose `remember`s (MC:545-555)

    /// Used when no `inputState` is given.
    @State var ownInputState = MessageComposerInputState()
    /// The multi-line row's `Aa` / close state — the View toolkit's
    /// `isFormattingToolbarVisible` (KT:320). `nil` until tapped, then the seed no longer
    /// applies. Kept across layout switches, as there (`composer/multiline`).
    @State var multilineFormattingToolbarShown: Bool?
    /// The attachment menu is open (MC:545). A plain `State` so the storybook can start it
    /// open.
    var attachmentPopupState = State(initialValue: false)
    var showAttachmentPopup: Bool {
        get { attachmentPopupState.wrappedValue }
        nonmutating set { attachmentPopupState.wrappedValue = newValue }
    }
    /// The option chosen in the menu, run once the menu's sheet has gone (D-56).
    @State var pendingAttachmentOptionId: String?
    /// The picker or the create-poll form in the sheet (MC:554, 818-855).
    @State var attachmentSheet: ComposerAttachmentSheet?
    /// The camera is up.
    @State var cameraShown = false
    /// The toast — the cap's, and the collaborative calls' failures (MC:864-879, 1448-1470).
    @State var attachmentToast: CometChatToastMessage?
    /// A rejected tile's reason, shown above the composer (MC:1079).
    var attachmentErrorState = State<String?>(initialValue: nil)
    var attachmentErrorMessage: String? {
        get { attachmentErrorState.wrappedValue }
        nonmutating set { attachmentErrorState.wrappedValue = newValue }
    }
    /// How long the reason stays up — Compose's 4 s; the storybook holds it longer.
    var attachmentErrorDisplayDuration = CometChatErrorAlert.defaultDisplayDuration
    /// The create-poll form's submitting flag and error (MC:2024-2025).
    @State var pollSubmitting = false
    @State var pollErrorMessage: String?
    /// `false` only in the storybook, which draws the menu in place (a presented sheet is not
    /// part of a snapshot).
    package var presentsAttachmentSheets = true
    /// The sticker keyboard is open (MC:553). A plain `State` rather than the wrapper, so
    /// the storybook can start it open (`showingStickerKeyboard()`).
    var stickerKeyboardOpenState = State(initialValue: false)
    var showStickerKeyboard: Bool {
        get { stickerKeyboardOpenState.wrappedValue }
        nonmutating set { stickerKeyboardOpenState.wrappedValue = newValue }
    }
    /// The last software keyboard's height; the sticker keyboard takes it, at least 296
    /// (MC:646-655, 1912). Compose starts it at 296 too.
    var lastKeyboardHeightState = State(initialValue: CometChatMessageComposer.stickerKeyboardMinHeight)
    var lastKeyboardHeight: CGFloat {
        get { lastKeyboardHeightState.wrappedValue }
        nonmutating set { lastKeyboardHeightState.wrappedValue = newValue }
    }
    /// Hides the software keyboard as the sticker keyboard opens (MC:1632-1635).
    @State var keyboardDismisser = ComposerKeyboardDismisser()
    /// A text view of the input has focus — the `.singleLine` toolbar shows with it (ENG-57383).
    /// A plain `State` so the storybook can start it focused (`showingFocusedToolbar()`).
    var inputFocusedState = State(initialValue: false)
    var isInputFocused: Bool {
        get { inputFocusedState.wrappedValue }
        nonmutating set { inputFocusedState.wrappedValue = newValue }
    }
    /// The last keyboard animation's duration and curve — the toolbar moves on it (ENG-57383).
    var keyboardAnimationState = State(initialValue: ComposerKeyboardAnimation())
    var keyboardAnimation: ComposerKeyboardAnimation {
        get { keyboardAnimationState.wrappedValue }
        nonmutating set { keyboardAnimationState.wrappedValue = newValue }
    }
    /// The link dialog and popup (MC:551-561) — `composer/formatting`. A plain `State` so
    /// the storybook can start an alert up (`showingLinkAlert(_:)`).
    var linkEditorState = State(initialValue: ComposerLinkEditorState())
    var linkEditor: ComposerLinkEditorState {
        get { linkEditorState.wrappedValue }
        nonmutating set { linkEditorState.wrappedValue = newValue }
    }

    // MARK: Resolution

    var resolvedHeaderView: (() -> AnyView)? { headerView ?? envHeaderView }
    var resolvedFooterView: (() -> AnyView)? { footerView ?? envFooterView }
    var resolvedSendButtonView: ComposerSendButtonView? { sendButtonView ?? envSendButtonView }
    var resolvedSecondaryButtonView: ComposerSecondaryButtonView? { secondaryButtonView ?? envSecondaryButtonView }
    var resolvedAuxiliaryButtonView: ComposerAuxiliaryButtonView? { auxiliaryButtonView ?? envAuxiliaryButtonView }
    var resolvedEditPreviewView: ComposerPreviewView? { editPreviewView ?? envEditPreviewView }
    var resolvedReplyPreviewView: ComposerPreviewView? { replyPreviewView ?? envReplyPreviewView }
    var resolvedTrailingToolbarContent: ComposerTrailingToolbarContent? {
        trailingToolbarContent ?? envTrailingToolbarContent
    }

    var input: MessageComposerInputState { inputState ?? ownInputState }

    var resolved: ResolvedComposerStyle {
        ResolvedComposerStyle(style, theme: theme, colorScheme: colorScheme, renderPath: renderPath,
                              reduceTransparency: reduceTransparency,
                              contentSizeCategory: UIContentSizeCategory(dynamicTypeSize))
    }

    /// The initialiser's `hide*` flags as elements.
    var hideFlags: ComposerElement {
        var e: ComposerElement = []
        if hideAttachmentButton { e.insert(.attachmentButton) }
        if hideVoiceRecordingButton { e.insert(.voiceRecordingButton) }
        if hideSendButton { e.insert(.sendButton) }
        if hideAuxiliaryButton { e.insert(.auxiliaryButton) }
        if hideStickersButton { e.insert(.stickersButton) }
        if hideMessagePreview { e.insert(.messagePreview) }
        if hideCameraOption { e.insert(.cameraOption) }
        if hideImageOption { e.insert(.imageOption) }
        if hideVideoOption { e.insert(.videoOption) }
        if hideAudioOption { e.insert(.audioOption) }
        if hideFileOption { e.insert(.fileOption) }
        if hidePollOption { e.insert(.pollOption) }
        if hideCollaborativeDocumentOption { e.insert(.collaborativeDocumentOption) }
        if hideCollaborativeWhiteboardOption { e.insert(.collaborativeWhiteboardOption) }
        return e
    }

    var visibility: ComposerVisibility {
        ComposerVisibility(flags: hideFlags, environment: hiddenElements, isAgentChat: isAgentChat)
    }

    // MARK: Derived state — Compose's, line for line

    /// A user whose role is `@agentic` (MC:533-535).
    var isAgentChat: Bool { user?.isAgentic ?? false }

    /// Agent chat turns the formatting toolbar off (MC:542).
    var effectiveEnableRichTextFormatting: Bool { isAgentChat ? false : enableRichTextFormatting }

    /// The toolbar needs the flag **and** a format (MC:722) — and the single-line layout:
    /// in multi-line the toolbar lives in the second row, behind `Aa` (D1; android-bugs
    /// D-42).
    var showRichTextToolbar: Bool {
        layoutMode == .singleLine && effectiveEnableRichTextFormatting && !enabledFormats.isEmpty
    }

    /// The `.singleLine` toolbar below the input: `showRichTextToolbar` and the text input's
    /// focus, never while recording or with the sticker keyboard open; it stays while the link
    /// dialog it opened is up (ENG-57383 §3).
    var showsFocusedToolbar: Bool {
        guard showRichTextToolbar else { return false }
        return ComposerSingleLineRules.showsToolbar(
            enableRichTextFormatting: effectiveEnableRichTextFormatting, hasEnabledFormats: !enabledFormats.isEmpty,
            isAgentChat: isAgentChat, isInputFocused: isInputFocused, isRecording: isRecording,
            isStickerKeyboardOpen: showStickerKeyboard,
            isLinkEditorOpen: linkEditor.showLinkDialog || linkEditor.showLinkPopup)
    }

    var isRecording: Bool {
        if case .recording = composerMode { return true }
        return false
    }

    var hasStagedAttachments: Bool {
        Self.hasStagedAttachments(enableMultipleAttachments: enableMultipleAttachments, tiles: attachmentTiles)
    }

    /// MC:524.
    static func hasStagedAttachments(enableMultipleAttachments: Bool, tiles: [AttachmentUploadTile]) -> Bool {
        enableMultipleAttachments && !tiles.isEmpty
    }

    /// With staged attachments, send waits for every upload; otherwise it follows the
    /// text (MC:1058-1063; VM:327-329).
    static func sendButtonIsActive(hasContent: Bool, enableMultipleAttachments: Bool,
                                   tiles: [AttachmentUploadTile]) -> Bool {
        if hasStagedAttachments(enableMultipleAttachments: enableMultipleAttachments, tiles: tiles) {
            return tiles.allSatisfy { $0.status == .done }
        }
        return hasContent
    }

    /// The mic slides out while there is text or a staged attachment (MC:1645).
    static func micIsVisible(hideVoiceRecordingButton: Bool, hasContent: Bool, hasStagedAttachments: Bool) -> Bool {
        !hideVoiceRecordingButton && !hasContent && !hasStagedAttachments
    }

    // MARK: Body

    /// Header, suggestions, mention-limit row, compose box, footer and sticker keyboard,
    /// top to bottom — one tree whose empty regions take no height.
    ///
    /// Each region is a view of its own (ENG-57715), so SwiftUI builds its body as its own
    /// graph node, not as one more builder nested in this one; they share this pass's values
    /// through one ``ComposerReference`` and read the style resolved here from the environment.
    public var body: some View {
        let s = resolved
        let v = visibility
        let state = input
        let hasContent = state.hasContent
        let reference = ComposerReference(self)
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                resolvedHeaderView?()
                ComposerSuggestionListRegion(reference: reference)
                ComposerMentionInfoRegion(reference: reference)
                ComposerComposeBox(reference: reference, visibility: v, state: state, hasContent: hasContent)
                resolvedFooterView?()
            }
            // `.multiLine` keeps its card and bar; `.singleLine` has none — its shapes float
            // over the conversation (ENG-57383 §3).
            .background { if s.chromeBackgroundIsMaterial && layoutMode == .multiLine { ComposerGlassCard(style: s) } }
            ComposerStickerKeyboardRegion(reference: reference)
        }
        .modifier(ComposerAttachmentPresentations(reference: reference))
        .environment(\.resolvedComposerStyle, s)
        .frame(maxWidth: .infinity)
        .background {
            if !s.chromeBackgroundIsMaterial && layoutMode == .multiLine { ComposerContainerBackground(style: s) }
        }
        .background { ComposerKeyboardDismisser.Anchor(dismisser: keyboardDismisser) }
        // MC:646-655 — remember the software keyboard's height whenever one shows.
        .onReceive(keyboardNotificationCenter.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) {
            keyboardFrameWillChange($0)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(CometChatStrings.composerA11yLabel)
        .accessibilityIdentifier("cometchat.composer")
    }

    // MARK: Actions — Compose's handlers

    /// MC:1491-1495.
    func attachmentTapped() {
        if onAttachmentClick?() != true { showAttachmentPopup.toggle() }
    }

    /// MC:1655-1659.
    func micTapped() {
        if onVoiceRecordingClick?() != true { onStartRecording?() }
    }

    /// The recorder's `onSubmit`: send the voice note, leave recording mode (MC:1323-1327).
    func recordingSubmitted(_ file: URL) {
        onSubmitRecording?(file)
        onExitRecording?()
    }

    /// The recorder's `onCancel`: leave recording mode (MC:1328-1330).
    func recordingCancelled() {
        onExitRecording?()
    }

    /// The recorder's `onError`: `onError(RECORDING_ERROR)`, then leave recording mode
    /// (MC:1331-1334) — once per report, so an engine error does both twice
    /// (android-bugs #71).
    func recordingFailed(_ message: String) {
        onError?(CometChatError(code: Self.recordingErrorCode, message: message))
        onExitRecording?()
    }

    /// MC:1332.
    static let recordingErrorCode = "RECORDING_ERROR"

    /// What `NormalSegmentTextField` does after the controller took a value change
    /// (MC:2478-2528): with a format enabled, a fence becomes a code segment and nothing
    /// else runs (MC:2492-2505); otherwise typing and `onTextChanged`.
    func valueChanged(_ text: String, _ state: MessageComposerInputState) {
        state.noteChanged()
        if !enabledFormats.isEmpty && Self.convertFences(state.segmentController) {
            state.stagedMentionInput = nil
            return
        }
        // Mention detection comes after the fence check and before typing (MC:2507-2519).
        detectStagedMention(state)
        if !text.isEmpty {
            onStartTyping?()
        } else if !state.segmentController.hasContent {
            onEndTyping?()
        }
        onTextChanged?(text)
    }

    /// MC:1542-1547, 1583-1585 — focusing the text closes the sticker keyboard. The
    /// `.singleLine` toolbar rises with the keyboard (ENG-57383).
    func textFocused(_ state: MessageComposerInputState) {
        if showStickerKeyboard { setStickerKeyboardOpen(false) }
        setInputFocused(true)
        state.noteChanged()
    }

    /// The text gave up focus — the toolbar falls with the keyboard. Focus moving from one
    /// segment's text view to the next ends and begins in the same update, so it never flickers.
    func textBlurred() {
        setInputFocused(false)
    }

    func setInputFocused(_ focused: Bool) {
        guard focused != isInputFocused else { return }
        withAnimation(keyboardAnimation.animation) { isInputFocused = focused }
    }

    /// The storybook's and the snapshots' "focused with the toolbar" state: the composer starts
    /// as if the text had focus (a snapshot has no first responder). Not API.
    package func showingFocusedToolbar() -> CometChatMessageComposer {
        var copy = self
        copy.inputFocusedState = State(initialValue: true)
        return copy
    }
}

// MARK: - Regions

/// The composer as its region views hold it (ENG-57715).
///
/// The composer is a large value — its parameters, slots, callbacks and six style structs,
/// about 5 KB — so a region view storing a copy of it would make every body that builds
/// regions, and in a debug build every stack slot of their builders, that much larger. The
/// regions of one `body` pass share this reference to that pass's composer instead. A new one
/// is made on every pass, so a region renders whenever the composer does, from the same
/// values, as it did when it was built inside `body`.
@MainActor
final class ComposerReference {
    let composer: CometChatMessageComposer

    init(_ composer: CometChatMessageComposer) {
        self.composer = composer
    }
}

// MARK: - Container

/// The composer's outer container on the fallback path — v5's bar (`CometChatCompactMessageComposer`
/// `:566-571`, origin/master-v5): the opaque background with Compose's stroke and corner, edge to edge
/// and into the bottom safe area, with the compose box inset 8 pt inside it.
struct ComposerContainerBackground: View {
    let style: ResolvedComposerStyle

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: style.cornerRadius)
        shape
            .fill(style.backgroundColor)
            .overlay {
                if style.strokeWidth > 0 {
                    shape.strokeBorder(style.strokeColor, lineWidth: style.strokeWidth)
                }
            }
            .ignoresSafeArea(.container, edges: .bottom)
    }
}

/// The composer's one surface on the glass path (ENG-40950, Ashfaq 2026-10-29): a floating
/// Liquid Glass card in the compose box's place — v5's box inset, 8 pt left, right and bottom
/// (`CometChatCompactMessageComposer.swift:694-697`), and the box's corner. It covers the
/// regions above the sticker keyboard, which sit inside the same inset, and nothing outside
/// it: no bar behind it and no reach into the bottom safe area, so the conversation shows
/// around the card. Its bottom is the composer's bottom less 8 — the safe area's plus 8 where
/// the host pins it there (messagecomposer android-bugs.md D-83).
struct ComposerGlassCard: View {
    let style: ResolvedComposerStyle

    /// v5's box inset (`CometChatSpacing.Margin.m2`) — the same 8 the box pads itself by.
    static let inset: CGFloat = 8

    var body: some View {
        if #available(iOS 26.0, *) {
            let radius = style.composeBoxCornerRadius
            Rectangle()
                .fill(.clear)
                .glassEffect(.regular, in: .rect(cornerRadius: radius))
                .padding(.horizontal, Self.inset)
                .padding(.bottom, Self.inset)
        }
    }
}

// MARK: - Previews

#Preview("Composer — idle") {
    VStack {
        Spacer()
        CometChatMessageComposer()
    }
}

#Preview("Composer — typing, dark") {
    VStack {
        Spacer()
        CometChatMessageComposer(inputState: MessageComposerInputState(text: "See you at 10 then"))
    }
    .environment(\.colorScheme, .dark)
}
