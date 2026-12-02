import Foundation
import Observation
import CometChatSDK

/// The composer's store — a port of Android's `CometChatMessageComposerViewModel`
/// (`chatuikit-core/…/viewmodel/CometChatMessageComposerViewModel.kt`, "VM") and the use
/// cases, repository and data source behind it, at `ff3d94b42`.
///
/// **It mirrors the view model** (plan §3.1): every state flow is an observable property
/// under the same name, and every public function a public method under the same name.
/// Both toolkits take it as `store:` (Android's `viewModel:`), so they cannot disagree
/// about what the view model does. Behaviour is Android's line for line, **bugs included**
/// — each one pinned by a parity test and listed in `android-bugs.md`:
///
/// * `ReplyToMessage(SUCCESS)` after **every** send, replying or not, carrying the sent
///   message (VM:1018-1021; #45).
/// * Thread subscription applied **twice** per send: by the send function and again here,
///   as Android's use cases do (`SendTextMessageUseCase.kt:42`; #25).
/// * An edit goes to the SDK directly with a **fresh** message — no metadata, no
///   `mentionedUsers` (VM:1606-1639; #24).
/// * `ComposeMessage` matched on the receiver id only (VM:1821-1825; #26).
/// * `retryAttachment` has no status guard; a rejection through `onComplete` raises no
///   error; `toggleAttachmentPopup` / `setRecordingState` / `cancelled` are unused by the
///   toolkits (VM:1238-1263, 1447-1449, 811-877; #27-#29).
/// * The stop control cannot interrupt: there is no stop function (#47).
///
/// ## What it owns
///
/// * **The target** — the ``user`` or ``group``, the thread (``setParentMessageId(_:)``)
///   and the ``idMap`` that events addressing this composer must match.
/// * **Sending and editing** — text, media, voice notes, the staged batch, stickers,
///   custom messages and edits, all through the ``MessageComposerDataSource``; drafts
///   become messages in send composition (``composeMessages(from:context:)``). The
///   extension calls (poll, collaborative document and whiteboard) go to the SDK.
/// * **Edit and reply** — ``editMessage`` / ``replyMessage``, at most one at a time, and
///   the ``uiState`` that follows them.
/// * **The attachment tray** — ``attachmentTiles`` and the one upload request behind the
///   current batch, capped at ``maxAttachmentCount``.
/// * **The attachment menu** — the eight built-in option flags and the custom options
///   (``getDefaultAttachmentOptions(cameraTitle:cameraIcon:imageTitle:imageIcon:videoTitle:videoIcon:audioTitle:audioIcon:fileTitle:fileIcon:pollTitle:pollIcon:collaborativeDocumentTitle:collaborativeDocumentIcon:collaborativeWhiteboardTitle:collaborativeWhiteboardIcon:)``).
/// * **Recording mode** — ``composerMode``, ``recordingTime``, ``recordedFilePath`` and
///   ``audioAmplitude``. The recorder itself is ``InlineAudioRecorderStore``'s.
/// * **Typing** — the typing session and its debounce, through ``policy``.
/// * **Generating** — ``isAIGenerating``, the stream callback and the fallback monitor.
/// * **Outputs** — ``panelEvents`` and ``errorEvent``.
///
/// It does not own the editor: the toolkit's input holds the text and its formatting and
/// passes the text in on send. ``composeText`` is the channel for text set from outside
/// (`ComposeMessage`, ``setComposeText(_:)``), which the toolkits apply to their input.
///
/// ## Lifecycle
///
/// Creating a store starts nothing (android-bugs D-16, D-64). ``start()`` subscribes to the
/// Kit's message and UI events and registers the stream callback — Android's
/// `addListeners`, which its constructor runs (VM:361-365, 1738-1746). The SwiftUI
/// composer calls it from `.task`, the UIKit composer when it first moves to a window, so
/// an event emitted between creating an injected store and showing the composer is missed.
/// It is idempotent. ``removeListeners()`` undoes it and a later ``start()`` does not
/// re-subscribe; ``release()`` is Android's `onCleared` (VM:2117-2123).
///
/// ## Seeded
///
/// ``init(seeded:attachmentTiles:isAIGenerating:composerMode:)`` pins the values for the
/// storybook and is **inert**: no send, no typing, no upload, no edit, no extension call,
/// no subscription, and ``maxAttachmentCount`` reads no server setting (the repo's store
/// rule; traps.md). The local setters still change values.
///
/// **Not `final`** — ``ComposerPolicy`` carries the view model's two `open fun` hooks;
/// subclassing stays available for anything they do not cover.
@MainActor
@Observable
public class MessageComposerStore {

    // MARK: - Constants

    /// Android's `DEFAULT_MAX_ATTACHMENT_COUNT` (VM:1381).
    public static let defaultMaxAttachmentCount = 10
    /// Android's `ERROR_MAX_ATTACHMENTS_EXCEEDED` (VM:1384).
    public static let errorMaxAttachmentsExceeded = "MAX_ATTACHMENTS_EXCEEDED"
    /// Android's `TYPING_INDICATOR_DEBOUNCER`, in milliseconds (`UIKitConstants.kt:688`).
    public static let typingIndicatorDebouncer = 1000

    /// The id map's keys — Android's `UIKitConstants.MapId` (`UIKitConstants.kt:397-399`).
    /// Events that address a composer (`ShowPanel`, `HidePanel`) carry a map with these keys.
    public enum MapId {
        /// The parent message's id, as a string — present only inside a thread.
        public static let parentMessageId = "parentMessageID"
        /// The user's uid or the group's guid.
        public static let receiverId = "receiverID"
        /// `"user"` or `"group"`.
        public static let receiverType = "receiverType"
    }

    // MARK: - State (VM:125-337)

    /// `uiState` (VM:126).
    public private(set) var uiState: ComposerUIState = .idle
    /// `user` (VM:134) — the receiver of a one-to-one chat.
    public private(set) var user: User?
    /// `group` (VM:140) — the receiver of a group chat.
    public private(set) var group: Group?
    /// `composeText` (VM:148) — how `ComposeMessage` reaches the input.
    public private(set) var composeText: String = ""
    /// `editMessage` (VM:154) — the message being edited; never set with ``replyMessage``.
    public private(set) var editMessage: BaseMessage?
    /// `replyMessage` (VM:160) — the message being replied to; never set with ``editMessage``.
    public private(set) var replyMessage: BaseMessage?
    /// `sentMessage` (VM:166) — the last message sent or, for a batch, the last of it.
    public private(set) var sentMessage: BaseMessage?
    /// `isAIGenerating` (VM:174).
    public private(set) var isAIGenerating: Bool = false
    /// `composerMode` (VM:182).
    public private(set) var composerMode: ComposerMode = .normal
    /// `isAttachmentPopupExpanded` (VM:188).
    public private(set) var isAttachmentPopupExpanded: Bool = false
    /// `recordingTime` (VM:196), `MM:SS`.
    public private(set) var recordingTime: String = "00:00"
    /// `recordedFilePath` (VM:202).
    public private(set) var recordedFilePath: String?
    /// `audioAmplitude` (VM:208), 0…1.
    public private(set) var audioAmplitude: Float = 0
    /// `idMap` (VM:217) — ``MapId`` keys for the receiver and, in a thread, the parent.
    public private(set) var idMap: [String: String] = [:]

    /// `showCameraOption` … `showCollaborativeWhiteboardOption` (VM:240-295). Poll,
    /// document and whiteboard are hidden by default.
    public private(set) var showCameraOption: Bool = true
    /// Whether the menu offers the image option. Default `true`.
    public private(set) var showImageOption: Bool = true
    /// Whether the menu offers the video option. Default `true`.
    public private(set) var showVideoOption: Bool = true
    /// Whether the menu offers the audio option. Default `true`.
    public private(set) var showAudioOption: Bool = true
    /// Whether the menu offers the document option. Default `true`.
    public private(set) var showFileOption: Bool = true
    /// Whether the menu offers the poll option, outside a thread. Default `false`.
    public private(set) var showPollOption: Bool = false
    /// Whether the menu offers the collaborative-document option, outside a thread.
    /// Default `false`.
    public private(set) var showCollaborativeDocumentOption: Bool = false
    /// Whether the menu offers the collaborative-whiteboard option, outside a thread.
    /// Default `false`.
    public private(set) var showCollaborativeWhiteboardOption: Bool = false

    /// `attachmentTiles` (VM:311) — the tray, in staging order; identity is the file id.
    public private(set) var attachmentTiles: [AttachmentUploadTile] = []

    /// `hasStagedAttachments` (VM:317).
    public var hasStagedAttachments: Bool { !attachmentTiles.isEmpty }

    /// `attachmentsAllUploaded` (VM:327): at least one tile, and every tile `done`.
    public var attachmentsAllUploaded: Bool {
        !attachmentTiles.isEmpty && attachmentTiles.allSatisfy { $0.status == .done }
    }

    /// `maxAttachmentCount` (VM:337-341): the server's file-count setting
    /// (`CometChat.getMaxFileCount()`) when it is 1…1000, else
    /// ``defaultMaxAttachmentCount``. Read-only (plan D4). A seeded store reads no setting.
    public var maxAttachmentCount: Int {
        guard !isSeeded else { return Self.defaultMaxAttachmentCount }
        let raw = sdk.maxFileCount()
        return (1...1000).contains(raw) ? raw : Self.defaultMaxAttachmentCount
    }

    /// `disableTypingEvents` (VM:1674) — when `true`, no typing event is sent.
    public var disableTypingEvents: Bool = false

    /// The view model's `open fun` hooks (plan D4).
    public var policy: ComposerPolicy

    /// `panelEvents` (VM:225): `ShowPanel` / `HidePanel` for this composer, republished.
    /// Nothing draws them, on either platform (plan §2.3). Each read is a new subscription.
    public var panelEvents: AsyncStream<ComposerPanelEvent> { panelChannel.subscribe() }

    /// `errorEvent` (VM:231): every error the view model reports. Each read is a new
    /// subscription; an error raised with no subscriber is dropped, as a `SharedFlow`
    /// without replay drops it.
    public var errorEvent: AsyncStream<CometChatError> { errorChannel.subscribe() }

    // MARK: - Internals (VM:345-365)

    @ObservationIgnored private var receiverId: String = ""
    @ObservationIgnored private var receiverType: String = ""
    @ObservationIgnored private var parentMessageId: Int = -1
    @ObservationIgnored private var isAgentChat: Bool = false

    /// The batch's upload request, created on the first staged file (VM:354).
    @ObservationIgnored private var uploadRequest: (any ComposerUploadRequest)?
    @ObservationIgnored private var stagedFileIdSeq = 0
    /// Picked files by file id, for retry (VM:360).
    @ObservationIgnored private var stagedFilesById: [String: URL] = [:]
    /// The SDK's `Attachment` behind each uploaded tile, by file id — what a batch sends.
    /// Android keeps it on the tile; here the tile holds an SDK-free value.
    @ObservationIgnored private var uploadedAttachments: [String: Attachment] = [:]
    @ObservationIgnored private var customAttachmentOptions: [ComposerAttachmentOption] = []

    @ObservationIgnored private var isTypingActive = false
    @ObservationIgnored private var typingDebounce: ComposerTimerToken?
    @ObservationIgnored private var streamMonitor: StreamMonitor?

    @ObservationIgnored private let dataSource: any MessageComposerDataSource
    @ObservationIgnored private let events: CometChatEvents
    @ObservationIgnored private let sdk: ComposerSDK
    @ObservationIgnored private let threadSubscription: ThreadSubscriptionEngine
    @ObservationIgnored private let streamService: @MainActor () -> CometChatAIStreamService?
    @ObservationIgnored private let panelChannel = EventChannel<ComposerPanelEvent>(capacity: 64)
    @ObservationIgnored private let errorChannel = EventChannel<CometChatError>(capacity: 64)
    @ObservationIgnored private let listenerTasks = TaskBag()
    @ObservationIgnored private var hasStarted = false
    @ObservationIgnored private var isSeeded = false
    /// Work launched by the store — Android's `viewModelScope.launch`. Kept so tests can
    /// await it; nothing else reads it.
    @ObservationIgnored private var inFlight: [Task<Void, Never>] = []

    // MARK: - Init

    /// The shipping store: sends through the event system's send functions, edits through
    /// the SDK, on the shared event bus.
    ///
    /// - Parameters:
    ///   - policy: the typing hooks (plan D4).
    ///   - events: the bus the store listens and emits on. A test or preview passes an
    ///     isolated `CometChatEvents()`. The send functions always announce `MessageSent`
    ///     on the shared bus.
    public convenience init(policy: ComposerPolicy = .default, events: CometChatEvents = .shared) {
        self.init(dataSource: MessageComposerDataSourceImpl(), policy: policy, events: events)
    }

    /// A store over your own ``MessageComposerDataSource`` — Android's factory with a
    /// custom repository (`CometChatMessageComposerViewModelFactory.kt`).
    public convenience init(dataSource: any MessageComposerDataSource,
                            policy: ComposerPolicy = .default,
                            events: CometChatEvents = .shared) {
        self.init(dataSource: dataSource, policy: policy, events: events, sdk: .live,
                  threadSubscription: CometChatThreadSubscription.engine,
                  streamService: { CometChatAIStreamService.getInstance() })
    }

    /// Every seam — for tests.
    init(dataSource: any MessageComposerDataSource,
         policy: ComposerPolicy,
         events: CometChatEvents,
         sdk: ComposerSDK,
         threadSubscription: ThreadSubscriptionEngine,
         streamService: @escaping @MainActor () -> CometChatAIStreamService?) {
        self.dataSource = dataSource
        self.policy = policy
        self.events = events
        self.sdk = sdk
        self.threadSubscription = threadSubscription
        self.streamService = streamService
    }

    /// A store pinned to fixed values, with no session and no network. Inert: sends,
    /// typing, uploads, edits, extension calls and ``start()`` do nothing. The local
    /// setters still work — they touch nothing but values.
    public convenience init(seeded uiState: ComposerUIState,
                            attachmentTiles: [AttachmentUploadTile] = [],
                            isAIGenerating: Bool = false,
                            composerMode: ComposerMode = .normal) {
        self.init(dataSource: InertComposerDataSource(), policy: .default, events: CometChatEvents(),
                  sdk: .inert, threadSubscription: ThreadSubscriptionEngine(events: CometChatEvents(),
                                                                             server: .inert, enabled: { false }),
                  streamService: { nil })
        self.uiState = uiState
        self.attachmentTiles = attachmentTiles
        self.isAIGenerating = isAIGenerating
        self.composerMode = composerMode
        self.isSeeded = true
    }

    // MARK: - Lifecycle

    /// Subscribe to the Kit's message and UI events and register the stream callback —
    /// Android's `addListeners` (VM:1738-1746). Idempotent; a no-op on a seeded store and
    /// after ``removeListeners()``, which Android never undoes either.
    public func start() {
        guard !isSeeded, !hasStarted else { return }
        hasStarted = true
        let messageEvents = events.messageEvents
        let uiEvents = events.uiEvents
        listenerTasks.add(Task { [weak self] in
            for await event in messageEvents {
                // A cancelled subscription can still hand over what was buffered.
                guard !Task.isCancelled, let self else { return }
                self.handle(event)
            }
        })
        listenerTasks.add(Task { [weak self] in
            for await event in uiEvents {
                guard !Task.isCancelled, let self else { return }
                self.handle(event)
            }
        })
        addStreamCallback()
    }

    /// Android's `removeListeners` (VM:2110-2115): stop listening, and clear the stream
    /// callback.
    public func removeListeners() {
        listenerTasks.cancelAll()
        streamService()?.setOnStreamCallback(nil)
    }

    /// Android's `onCleared` (VM:2117-2123): end typing, stop the stream monitor, remove
    /// the listeners.
    public func release() {
        endTyping()
        streamMonitor?.cancelled = true
        streamMonitor = nil
        removeListeners()
    }

    // MARK: - Receiver (VM:386-445)

    /// `setUser` (VM:386-396): clears staged attachments when the receiver changes; agent
    /// chat when the user's role is `@agentic`, ignoring case.
    public func setUser(_ user: User) {
        let uid = user.uid ?? ""
        if receiverId != uid || receiverType != "user" { clearAttachments() }
        self.user = user
        self.group = nil
        receiverId = uid
        receiverType = "user"
        isAgentChat = UserMapper.isAgentic(user.role)
        updateIdMap()
    }

    /// `setGroup` (VM:404-414): a group is never agent chat.
    public func setGroup(_ group: Group) {
        if receiverId != group.guid || receiverType != "group" { clearAttachments() }
        self.group = group
        self.user = nil
        receiverId = group.guid
        receiverType = "group"
        isAgentChat = false
        updateIdMap()
    }

    /// `setParentMessageId` (VM:425-431): a new thread clears staged attachments.
    public func setParentMessageId(_ id: Int) {
        if parentMessageId != id { clearAttachments() }
        parentMessageId = id
        updateIdMap()
    }

    private func updateIdMap() {
        var map: [String: String] = [:]
        if parentMessageId > 0 { map[MapId.parentMessageId] = String(parentMessageId) }
        map[MapId.receiverId] = receiverId
        map[MapId.receiverType] = receiverType
        idMap = map
    }

    /// Where a draft goes, for send composition.
    private func context(batchId: String? = nil) -> ComposerContext {
        ComposerContext(receiverId: receiverId, receiverType: receiverType, parentMessageId: parentMessageId,
                        user: user, group: group, batchId: batchId, attachments: uploadedAttachments)
    }

    // MARK: - Compose text (VM:456-463)

    /// `setComposeText`: sets ``composeText``.
    public func setComposeText(_ text: String) { composeText = text }

    /// `clearComposeText`: empties ``composeText``.
    public func clearComposeText() { composeText = "" }

    // MARK: - Edit and reply (VM:475-511)

    /// `setEditMessage`: clears the reply.
    public func setEditMessage(_ message: BaseMessage) {
        editMessage = message
        replyMessage = nil
        uiState = .editing(message)
    }

    /// `clearEditMessage`: no edit, and `uiState = .idle`.
    public func clearEditMessage() {
        editMessage = nil
        uiState = .idle
    }

    /// `setReplyMessage`: clears the edit.
    public func setReplyMessage(_ message: BaseMessage) {
        replyMessage = message
        editMessage = nil
        uiState = .replying(message)
    }

    /// `clearReplyMessage`: no reply, and `uiState = .idle`.
    public func clearReplyMessage() {
        replyMessage = nil
        uiState = .idle
    }

    // MARK: - Generating (VM:524-579)

    /// `setAIGenerating`. On: `uiState = .aiGenerating`, the stream callback re-registered
    /// on the current service, and the fallback monitor started. Off: `uiState = .idle` and
    /// the monitor stopped.
    public func setAIGenerating(_ generating: Bool) {
        isAIGenerating = generating
        if generating {
            uiState = .aiGenerating
            addStreamCallback()
            startStreamMonitor()
        } else {
            uiState = .idle
            streamMonitor?.cancelled = true
            streamMonitor = nil
        }
    }

    /// Android's `addStreamCallback` (VM:1852-1864). Its KDoc says `setUser` registers it;
    /// `setUser` does not (#29) — ``start()`` and ``setAIGenerating(_:)`` do.
    private func addStreamCallback() {
        streamService()?.setOnStreamCallback(StreamCallback(self))
    }

    /// Android's `startStreamMonitor` (VM:553-579): once any run has been seen streaming,
    /// generating ends when every run is completed or interrupted, or none is left.
    private func startStreamMonitor() {
        streamMonitor?.cancelled = true
        let monitor = StreamMonitor()
        streamMonitor = monitor
        guard let service = streamService() else { return }
        observeStreams(service, monitor)
    }

    private func observeStreams(_ service: CometChatAIStreamService, _ monitor: StreamMonitor) {
        guard !monitor.cancelled else { return }
        let states = withObservationTracking {
            service.streamingStates
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeStreams(service, monitor) }
        }
        guard isAIGenerating else { return }
        if states.values.contains(.streaming) { monitor.hasSeenStreaming = true }
        guard monitor.hasSeenStreaming else { return }
        let allDone = states.isEmpty || states.values.allSatisfy { state in
            switch state {
            case .completed, .interrupted: true
            default: false
            }
        }
        if allDone { setAIGenerating(false) }
    }

    // MARK: - Attachment options (VM:588-800)

    /// Sets ``showCameraOption``.
    public func setCameraOptionVisibility(_ visible: Bool) { showCameraOption = visible }
    /// Sets ``showImageOption``.
    public func setImageOptionVisibility(_ visible: Bool) { showImageOption = visible }
    /// Sets ``showVideoOption``.
    public func setVideoOptionVisibility(_ visible: Bool) { showVideoOption = visible }
    /// Sets ``showAudioOption``.
    public func setAudioOptionVisibility(_ visible: Bool) { showAudioOption = visible }
    /// Sets ``showFileOption``.
    public func setFileOptionVisibility(_ visible: Bool) { showFileOption = visible }
    /// Sets ``showPollOption``.
    public func setPollOptionVisibility(_ visible: Bool) { showPollOption = visible }
    /// Sets ``showCollaborativeDocumentOption``.
    public func setCollaborativeDocumentOptionVisibility(_ visible: Bool) { showCollaborativeDocumentOption = visible }
    /// Sets ``showCollaborativeWhiteboardOption``.
    public func setCollaborativeWhiteboardOptionVisibility(_ visible: Bool) { showCollaborativeWhiteboardOption = visible }

    /// `getDefaultAttachmentOptions` (VM:681-783): the eight built-ins the flags allow, in
    /// Android's order — poll, document and whiteboard dropped inside a thread — then the
    /// custom options. Icons are image names the toolkit resolves.
    public func getDefaultAttachmentOptions(
        cameraTitle: String, cameraIcon: String?,
        imageTitle: String, imageIcon: String?,
        videoTitle: String, videoIcon: String?,
        audioTitle: String, audioIcon: String?,
        fileTitle: String, fileIcon: String?,
        pollTitle: String, pollIcon: String?,
        collaborativeDocumentTitle: String, collaborativeDocumentIcon: String?,
        collaborativeWhiteboardTitle: String, collaborativeWhiteboardIcon: String?
    ) -> [ComposerAttachmentOption] {
        let isThreaded = parentMessageId > 0
        var options: [ComposerAttachmentOption] = []
        if showCameraOption {
            options.append(.init(id: ComposerAttachmentOption.idCamera, title: cameraTitle, icon: cameraIcon))
        }
        if showImageOption {
            options.append(.init(id: ComposerAttachmentOption.idImage, title: imageTitle, icon: imageIcon))
        }
        if showVideoOption {
            options.append(.init(id: ComposerAttachmentOption.idVideo, title: videoTitle, icon: videoIcon))
        }
        if showAudioOption {
            options.append(.init(id: ComposerAttachmentOption.idAudio, title: audioTitle, icon: audioIcon))
        }
        if showFileOption {
            options.append(.init(id: ComposerAttachmentOption.idDocument, title: fileTitle, icon: fileIcon))
        }
        if !isThreaded {
            if showPollOption {
                options.append(.init(id: ComposerAttachmentOption.idPoll, title: pollTitle, icon: pollIcon))
            }
            if showCollaborativeDocumentOption {
                options.append(.init(id: ComposerAttachmentOption.idCollaborativeDocument,
                                     title: collaborativeDocumentTitle, icon: collaborativeDocumentIcon))
            }
            if showCollaborativeWhiteboardOption {
                options.append(.init(id: ComposerAttachmentOption.idCollaborativeWhiteboard,
                                     title: collaborativeWhiteboardTitle, icon: collaborativeWhiteboardIcon))
            }
        }
        options.append(contentsOf: customAttachmentOptions)
        return options
    }

    /// `setAttachmentOptions`: replaces the custom options.
    public func setAttachmentOptions(_ options: [ComposerAttachmentOption]) {
        customAttachmentOptions = options
    }

    /// `addAttachmentOption`: appends one custom option.
    public func addAttachmentOption(_ option: ComposerAttachmentOption) {
        customAttachmentOptions.append(option)
    }

    // MARK: - Mode (VM:811-931)

    /// `toggleAttachmentPopup` (VM:811-825) — a no-op while recording; no toolkit calls it.
    public func toggleAttachmentPopup() {
        switch composerMode {
        case .normal:
            composerMode = .attachmentPopupOpen
            isAttachmentPopupExpanded = true
        case .attachmentPopupOpen:
            composerMode = .normal
            isAttachmentPopupExpanded = false
        case .recording:
            break // Cannot toggle popup while recording
        }
    }

    /// `setAttachmentPopupExpanded` (VM:832-839).
    public func setAttachmentPopupExpanded(_ expanded: Bool) {
        isAttachmentPopupExpanded = expanded
        composerMode = expanded ? .attachmentPopupOpen : .normal
    }

    /// `startRecordingMode` (VM:845-854).
    public func startRecordingMode() {
        if composerMode == .attachmentPopupOpen { isAttachmentPopupExpanded = false }
        composerMode = .recording(.start)
        recordingTime = "00:00"
        recordedFilePath = nil
        audioAmplitude = 0
    }

    /// `setRecordingState` (VM:862-877) — only inside recording mode, only along
    /// ``RecordingState/isValidTransition(from:to:)``. No toolkit calls it.
    public func setRecordingState(_ state: RecordingState) {
        guard case .recording(let current) = composerMode else { return }
        if RecordingState.isValidTransition(from: current, to: state) {
            composerMode = .recording(state)
        }
    }

    /// `updateRecordingTime`: sets ``recordingTime``, as given.
    public func updateRecordingTime(_ time: String) { recordingTime = time }

    /// `setRecordedFilePath`: sets ``recordedFilePath``.
    public func setRecordedFilePath(_ path: String?) { recordedFilePath = path }

    /// `updateAudioAmplitude`: clamped to 0…1.
    public func updateAudioAmplitude(_ amplitude: Float) {
        audioAmplitude = min(max(amplitude, 0), 1)
    }

    /// `exitRecordingMode` (VM:910-915).
    public func exitRecordingMode() {
        composerMode = .normal
        recordingTime = "00:00"
        recordedFilePath = nil
        audioAmplitude = 0
    }

    /// `getCurrentRecordingState`: the recording state inside recording mode, else `nil`.
    public func getCurrentRecordingState() -> RecordingState? {
        if case .recording(let state) = composerMode { return state }
        return nil
    }

    /// `isInRecordingMode`: whether ``composerMode`` is `.recording`.
    public func isInRecordingMode() -> Bool {
        if case .recording = composerMode { return true }
        return false
    }

    // MARK: - Message creation (VM:944-973)

    /// `createTextMessage`: `nil` when blank; trimmed; the thread when > -1.
    public func createTextMessage(_ text: String) -> TextMessage? {
        ComposeMessages.textMessage(text, context: context())
    }

    /// `createMediaMessage`: `nil` when the file is missing or empty; the thread when > -1.
    public func createMediaMessage(_ file: URL, contentType: String) -> MediaMessage? {
        ComposeMessages.mediaMessage(file, contentType: contentType, context: context())
    }

    // MARK: - Sending (VM:983-1161)
    //
    // Android launches every send on `Dispatchers.Main.immediate`: the view model runs
    // synchronously up to the data source's first suspension, so `MessageSent(IN_PROGRESS)`
    // is out before the caller continues (the View toolkit's `onSendButtonClick` comes after
    // it, KT:3512-3514). A task cannot start inline before iOS 26, so each path does that
    // part — the message, the state, ``MessageComposerDataSource/beginSend(_:)`` — on the
    // caller's turn, and launches only the awaited rest.

    /// `sendTextMessage` (VM:983-1033): the text through send composition, quoted when
    /// replying.
    public func sendTextMessage(_ text: String) {
        guard !isSeeded else { return }
        let draft = ComposerDraft(content: .text(text), replyTo: replyMessage)
        guard case .text(let message)? = composeMessages(from: draft, context: context()).first else { return }
        send(text: message)
    }

    /// `sendTextMessageWithMentions` (VM:1042-1092) — the path both toolkits use: a message
    /// from ``createTextMessage(_:)`` the formatters have prepared, quoted when replying.
    public func sendTextMessageWithMentions(_ message: TextMessage) {
        guard !isSeeded else { return }
        ComposeMessages.quote(replyMessage, on: message)
        send(text: message)
    }

    /// Both text paths: agent chat turns generating on before the call; success clears
    /// the reply, returns to idle — except agent chat, which stays `success` and takes the
    /// first sent message as its thread — and emits `ReplyToMessage(sent, SUCCESS)`.
    private func send(text message: TextMessage) {
        if isAgentChat { setAIGenerating(true) }
        uiState = .sending
        dataSource.beginSend(message)
        launch { [self] in
            do {
                let sent = try await dataSource.sendTextMessage(message)
                threadSubscription.applyOwnMessageSent(sent)
                sentMessage = sent
                replyMessage = nil
                uiState = .success(sent)
                if isAgentChat {
                    if parentMessageId == -1 {
                        parentMessageId = sent.id
                        updateIdMap()
                    }
                } else {
                    uiState = .idle
                }
                // Android's comment says "if was replying"; it emits after every send (#45).
                events.emitMessageEvent(.replyToMessage(message: sent, status: .success))
            } catch {
                if isAgentChat { setAIGenerating(false) }
                fail(Self.wrap(error, code: "SEND_ERROR"))
            }
        }
    }

    /// `sendMediaMessage` (VM:1102-1161). A missing or empty file raises `FILE_ERROR`; a
    /// voice note is marked `audioType = "voice_note"`; the reply is quoted either way.
    public func sendMediaMessage(_ file: URL, contentType: String, isVoiceNote: Bool = false) {
        guard !isSeeded else { return }
        let message: MediaMessage?
        if isVoiceNote {
            let draft = ComposerDraft(content: .voiceNote(file: file, contentType: contentType), replyTo: replyMessage)
            if case .media(let voiceNote)? = composeMessages(from: draft, context: context()).first {
                message = voiceNote
            } else {
                message = nil
            }
        } else {
            message = createMediaMessage(file, contentType: contentType)
            if let message { ComposeMessages.quote(replyMessage, on: message) }
        }
        guard let message else {
            fail(CometChatError(code: "FILE_ERROR", message: "File does not exist or is empty: \(file.path)"))
            return
        }
        uiState = .sending
        dataSource.beginSend(message)
        launch { [self] in
            do {
                let sent = try await dataSource.sendMediaMessage(message)
                threadSubscription.applyOwnMessageSent(sent)
                sentMessage = sent
                replyMessage = nil
                uiState = .success(sent)
                uiState = .idle
                events.emitMessageEvent(.replyToMessage(message: sent, status: .success))
            } catch {
                fail(Self.wrap(error, code: "SEND_ERROR"))
            }
        }
    }

    // MARK: - Attachments (VM:1173-1457)

    /// `stageAttachments` (VM:1173-1227): refuses picks beyond ``maxAttachmentCount`` with
    /// `MAX_ATTACHMENTS_EXCEEDED`, then uploads the rest at once through the batch's
    /// upload request, one tile each, `uploading`. Starting the upload failing raises
    /// `UPLOAD_ERROR` (or the SDK's code) and adds no tile.
    public func stageAttachments(_ inputs: [StagedAttachmentInput]) {
        guard !isSeeded, !inputs.isEmpty else { return }

        let maxCount = maxAttachmentCount
        let available = max(maxCount - attachmentTiles.count, 0)
        if available <= 0 {
            emitMaxAttachmentsError(maxCount)
            return
        }
        let accepted = Array(inputs.prefix(available))
        if accepted.count < inputs.count { emitMaxAttachmentsError(maxCount) }

        let request: any ComposerUploadRequest
        if let existing = uploadRequest {
            request = existing
        } else {
            request = sdk.createUploadRequest(receiverId, receiverType, sdk.makeBatchId(),
                                              parentMessageId > -1 ? parentMessageId : nil)
            uploadRequest = request
            stagedFileIdSeq = 0
        }
        // App-minted file ids, unique within the batch, known before any byte moves.
        let items: [(fileId: String, file: URL)] = accepted.map { input in
            defer { stagedFileIdSeq += 1 }
            return ("\(request.batchId)_\(stagedFileIdSeq)", input.file)
        }
        for (index, item) in items.enumerated() { stagedFilesById[item.fileId] = accepted[index].file }
        do {
            try request.uploadAttachments(items, listener: uploadListener)
        } catch {
            emitError(Self.wrap(error, code: "UPLOAD_ERROR"))
            return
        }

        let newTiles = accepted.enumerated().map { index, input in
            AttachmentUploadTile(fileId: items[index].fileId, name: input.name, size: input.size,
                                 mimeType: input.mimeType, category: input.category, total: input.size,
                                 status: .uploading, source: input.source,
                                 localUri: input.localUri ?? input.file.path,
                                 durationMillis: input.durationMillis)
        }
        attachmentTiles += newTiles
    }

    /// `removeAttachment` (VM:1229-1235): the SDK aborts an in-flight upload or drops an
    /// uploaded file; the tile goes.
    public func removeAttachment(_ tile: AttachmentUploadTile) {
        stagedFilesById[tile.fileId] = nil
        uploadedAttachments[tile.fileId] = nil
        uploadRequest?.removeAttachment(fileId: tile.fileId)
        attachmentTiles.removeAll { $0.fileId == tile.fileId }
    }

    /// `retryAttachment` (VM:1241-1263) — **no status guard**, although Android's KDoc says
    /// rejected tiles are ignored (#27). The tile restarts `uploading`; a file no longer
    /// held, or a re-upload that throws, fails it with `RETRY_ERROR` (or the SDK's code) on
    /// the tile only — no error event.
    public func retryAttachment(_ tile: AttachmentUploadTile) {
        guard !isSeeded, let request = uploadRequest else { return }
        updateTile(tile.fileId) { $0.copy(percent: 0, loaded: 0, status: .uploading, error: .some(nil)) }
        guard let file = stagedFilesById[tile.fileId] else {
            updateTile(tile.fileId) {
                $0.copy(status: .failed,
                        error: .some(CometChatError(code: "RETRY_ERROR", message: "Original file no longer available")))
            }
            return
        }
        do {
            try request.uploadAttachment(fileId: tile.fileId, file: file, listener: uploadListener)
        } catch {
            let exception = Self.wrap(error, code: "RETRY_ERROR")
            updateTile(tile.fileId) { $0.copy(status: .failed, error: .some(exception)) }
        }
    }

    /// `clearAttachments` (VM:1268-1274): aborts in-flight uploads, releases the batch and
    /// empties the tray.
    public func clearAttachments() {
        uploadRequest?.clearAll()
        uploadRequest = nil
        stagedFilesById = [:]
        uploadedAttachments = [:]
        attachmentTiles = []
    }

    /// `sendStagedAttachments` (VM:1286-1362): only when every tile is `done` and one has
    /// uploaded. One media message per kind (send composition, plan D3); the tray clears
    /// **before** sending and is not restored; the messages go one after another and stop
    /// at the first failure; `ReplyToMessage(SUCCESS)` once, for the last.
    ///
    /// - Parameter caption: the input's text; trimmed, and omitted when blank.
    public func sendStagedAttachments(caption: String? = nil) {
        guard !isSeeded else { return }
        let tiles = attachmentTiles
        if tiles.isEmpty || tiles.contains(where: { $0.status != .done }) { return }
        if !tiles.contains(where: { $0.attachment != nil }) { return }

        let draft = ComposerDraft(content: .attachments(tiles, caption: caption), replyTo: replyMessage)
        let messages = composeMessages(from: draft, context: context(batchId: uploadRequest?.batchId))
            .compactMap { outgoing -> MediaMessage? in
                if case .media(let message) = outgoing { return message }
                return nil
            }

        // Bytes are already on storage — release the batch, then clear the tray.
        uploadRequest?.clearAll()
        uploadRequest = nil
        stagedFilesById = [:]
        uploadedAttachments = [:]
        attachmentTiles = []

        uiState = .sending
        // The first message starts on this turn; each later one once the one before it has
        // gone (VM:1333-1348).
        if let first = messages.first { dataSource.beginSend(first) }
        launch { [self] in
            var lastSent: BaseMessage?
            var failure: CometChatError?
            // Sequentially, so the batch's order is its delivery order.
            for (index, message) in messages.enumerated() {
                if index > 0 { dataSource.beginSend(message) }
                do {
                    let sent = try await dataSource.sendMediaMessage(message)
                    threadSubscription.applyOwnMessageSent(sent)
                    lastSent = sent
                    sentMessage = sent
                } catch {
                    failure = Self.wrap(error, code: "SEND_ERROR")
                }
                if failure != nil { break }
            }
            if let failure {
                fail(failure)
                return
            }
            replyMessage = nil
            if let lastSent {
                uiState = .success(lastSent)
                events.emitMessageEvent(.replyToMessage(message: lastSent, status: .success))
            }
            uiState = .idle
        }
    }

    private func updateTile(_ fileId: String, _ transform: (AttachmentUploadTile) -> AttachmentUploadTile) {
        attachmentTiles = attachmentTiles.map { $0.fileId == fileId ? transform($0) : $0 }
    }

    private func emitMaxAttachmentsError(_ maxCount: Int) {
        emitError(CometChatError(code: Self.errorMaxAttachmentsExceeded,
                                 message: "You can attach up to \(maxCount) files at a time."))
    }

    /// Android's shared `UploadFileListener` (VM:1413-1457).
    @ObservationIgnored private lazy var uploadListener = ComposerUploadListener(
        onFileProgress: { [weak self] fileId, loaded, total, percent in
            self?.updateTile(fileId) {
                $0.copy(percent: min(max(percent, 0), 100), loaded: loaded,
                        total: total > 0 ? total : $0.total, status: .uploading)
            }
        },
        onFileUploaded: { [weak self] fileId, attachment in
            guard let self else { return }
            // Kept only for a tile still in the tray: a removed tile's late event is dropped
            // by `updateTile` too.
            if self.attachmentTiles.contains(where: { $0.fileId == fileId }) {
                self.uploadedAttachments[fileId] = attachment
            }
            self.updateTile(fileId) {
                $0.copy(mimeType: attachment.fileMimeType, percent: 100, status: .done,
                        attachment: .some(UploadedAttachment(fileName: attachment.fileName,
                                                             fileExtension: attachment.fileExtension,
                                                             fileSize: attachment.fileSize,
                                                             fileMimeType: attachment.fileMimeType,
                                                             fileUrl: attachment.fileUrl)),
                        error: .some(nil))
            }
        },
        onFileFailure: { [weak self] fileId, error in
            self?.updateTile(fileId) { $0.copy(status: .failed, error: .some(error)) }
        },
        onFileError: { [weak self] fileId, error in
            self?.updateTile(fileId) { $0.copy(status: .rejected, error: .some(error)) }
            self?.emitError(error)
        },
        onComplete: { [weak self] rejected, failed in
            // A rejection reported here raises no error (#28).
            for failure in rejected {
                self?.updateTile(failure.fileId) { $0.copy(status: .rejected, error: .some(failure.error)) }
            }
            for failure in failed {
                self?.updateTile(failure.fileId) {
                    $0.status == .done ? $0 : $0.copy(status: .failed, error: .some(failure.error))
                }
            }
        })

    // MARK: - Custom and sticker (VM:1464-1568)

    /// `sendCustomMessage` (VM:1464-1481): emits nothing and leaves the reply alone.
    public func sendCustomMessage(_ message: CustomMessage) {
        guard !isSeeded else { return }
        uiState = .sending
        dataSource.beginSend(message)
        launch { [self] in
            do {
                let sent = try await dataSource.sendCustomMessage(message)
                threadSubscription.applyOwnMessageSent(sent)
                sentMessage = sent
                uiState = .success(sent)
                uiState = .idle
            } catch {
                fail(Self.wrap(error, code: "SEND_ERROR"))
            }
        }
    }

    /// `sendStickerMessage` (VM:1497-1568): nothing without a receiver; the quote only when
    /// it belongs to this conversation and this thread; `ReplyToMessage(sent, SUCCESS)`
    /// always.
    ///
    /// Android raises `STICKER_ERROR` when building the message throws (VM:1561-1565);
    /// building it cannot throw here, so that code is never raised.
    public func sendStickerMessage(stickerUrl: String, stickerName: String, pushNotificationMessage: String) {
        guard !isSeeded, !receiverId.isEmpty else { return }
        let draft = ComposerDraft(content: .sticker(url: stickerUrl, name: stickerName,
                                                    pushNotificationMessage: pushNotificationMessage),
                                  replyTo: replyMessage)
        guard case .custom(let message)? = composeMessages(from: draft, context: context()).first else { return }
        uiState = .sending
        dataSource.beginSend(message)
        launch { [self] in
            do {
                let sent = try await dataSource.sendCustomMessage(message)
                threadSubscription.applyOwnMessageSent(sent)
                sentMessage = sent
                replyMessage = nil
                uiState = .success(sent)
                uiState = .idle
                events.emitMessageEvent(.replyToMessage(message: sent, status: .success))
            } catch {
                fail(Self.wrap(error, code: "SEND_ERROR"))
            }
        }
    }

    // MARK: - Edit (VM:1606-1667)

    /// `editMessage` (VM:1606-1667): through the SDK directly, with a **fresh** message —
    /// a text message's trimmed text, or a media message's attachments and new caption —
    /// carrying the original id and nothing else: no metadata, no `mentionedUsers` (#24).
    /// Nothing without an edit in progress, for blank text, or for another message type.
    /// `MessageEdited(edited, SUCCESS)`, or `(original, ERROR)` with `EDIT_ERROR` (or the
    /// SDK's code).
    public func editMessage(_ newText: String) {
        guard !isSeeded, let original = editMessage else { return }
        if KotlinText.isBlank(newText) { return }

        let edited: BaseMessage
        if let media = original as? MediaMessage {
            let message = MediaMessage(receiverUid: media.receiverUid, fileurl: nil,
                                       messageType: media.messageType, receiverType: media.receiverType)
            if let attachments = media.attachments, !attachments.isEmpty {
                message.attachments = attachments
            } else if let attachment = media.attachment {
                message.attachment = attachment
            }
            message.caption = KotlinText.trim(newText)
            edited = message
        } else if let text = original as? TextMessage {
            edited = TextMessage(receiverUid: text.receiverUid, text: KotlinText.trim(newText),
                                 receiverType: text.receiverType)
        } else {
            return
        }
        edited.id = original.id

        uiState = .sending
        launch { [self] in
            do {
                let result = try await dataSource.editMessage(edited)
                editMessage = nil
                uiState = .success(result)
                uiState = .idle
                events.emitMessageEvent(.messageEdited(message: result, status: .success))
            } catch {
                fail(Self.wrap(error, code: "EDIT_ERROR"))
                events.emitMessageEvent(.messageEdited(message: original, status: .error))
            }
        }
    }

    // MARK: - Typing (VM:1688-1730)

    /// Android's `open fun startTyping()` — runs ``policy``'s hook, whose default is
    /// ``defaultStartTyping()``.
    public func startTyping() { policy.startTyping(self) }

    /// Android's `open fun endTyping()` — runs ``policy``'s hook, whose default is
    /// ``defaultEndTyping()``.
    public func endTyping() { policy.endTyping(self) }

    /// The shipping `startTyping` (VM:1695-1706): nothing when typing events are disabled
    /// or the user is blocked either way; the first call sends `startTyping`; every call
    /// re-arms a 1,000 ms debounce that ends the session through ``endTyping()``.
    public func defaultStartTyping() {
        guard !isSeeded else { return }
        if disableTypingEvents || isUserBlocked() { return }
        if !isTypingActive {
            isTypingActive = true
            sdk.startTyping(receiverId, receiverType)
        }
        typingDebounce?.cancel()
        typingDebounce = sdk.schedule(Self.typingIndicatorDebouncer) { [weak self] in
            self?.endTyping()
        }
    }

    /// The shipping `endTyping` (VM:1713-1721): cancels the debounce and ends an active
    /// session — sending `endTyping` only when enabled and not blocked.
    public func defaultEndTyping() {
        typingDebounce?.cancel()
        typingDebounce = nil
        guard isTypingActive else { return }
        isTypingActive = false
        if !disableTypingEvents && !isUserBlocked() {
            sdk.endTyping(receiverId, receiverType)
        }
    }

    /// `isUserBlocked` (VM:1728-1730): the user value's two flags (plan D9).
    private func isUserBlocked() -> Bool {
        guard let user else { return false }
        return user.blockedByMe || user.hasBlockedMe
    }

    // MARK: - Events (VM:1752-1839)

    /// Message events for this composer's id map (VM:1752-1777).
    func handle(_ event: CometChatMessageEvent) {
        switch event {
        case .messageEdited(let message, let status):
            if status == .inProgress, message is TextMessage || message is MediaMessage, matchesIdMap(message) {
                setEditMessage(message)
            }
        case .replyToMessage(let message, let status):
            if status == .inProgress, matchesIdMap(message) {
                setReplyMessage(message)
            } else if status == .success, matchesIdMap(message) {
                clearReplyMessage()
            }
        default:
            break
        }
    }

    /// UI events (VM:1784-1839).
    func handle(_ event: CometChatUIEvent) {
        switch event {
        case .showPanel(let id, let position, let content):
            // Android drops content that is not a view provider; Core cannot name a view
            // type, so it is republished unchecked (D-3).
            guard matchesIdMap(id) else { return }
            switch position {
            case .composerTop: panelChannel.deliver(.showTopPanel(content: content))
            case .composerBottom: panelChannel.deliver(.showBottomPanel(content: content))
            default: break
            }
        case .hidePanel(let id, let position):
            guard matchesIdMap(id) else { return }
            switch position {
            case .composerTop: panelChannel.deliver(.closeTopPanel)
            case .composerBottom: panelChannel.deliver(.closeBottomPanel)
            default: break
            }
        case .composeMessage(let id, let text):
            // The receiver id only — no type, no thread (#26).
            if id == receiverId { composeText = text }
        case .agentChatThreadResolved(let resolvedReceiverId, let resolvedParentMessageId):
            if isAgentChat && resolvedReceiverId == receiverId {
                parentMessageId = resolvedParentMessageId
                updateIdMap()
            }
        default:
            break
        }
    }

    private func matchesIdMap(_ id: [String: String]) -> Bool { idMap == id }

    /// Android's `matchesIdMap(message)` (VM:1890-1909): in a one-to-one chat a received
    /// message's partner is its sender.
    private func matchesIdMap(_ message: BaseMessage) -> Bool {
        let loggedInUID = sdk.loggedInUser()?.uid
        let partner: String
        if let loggedInUID, message.receiverUid.caseInsensitiveCompare(loggedInUID) == .orderedSame {
            partner = message.sender?.uid ?? message.receiverUid
        } else {
            partner = message.receiverUid
        }
        var map: [String: String] = [
            MapId.receiverId: partner,
            MapId.receiverType: message.receiverType == .group ? "group" : "user",
        ]
        if message.parentMessageId > 0 { map[MapId.parentMessageId] = String(message.parentMessageId) }
        return idMap == map
    }

    // MARK: - Extensions (VM:1924-2102)

    /// `createPoll` (VM:1924-1980): `polls` `v2/create` with the question, the options,
    /// the receiver and — when replying within this conversation — `quotedMessageId`. On
    /// success, when a reply is active, `ReplyToMessage(<replied-to>, SUCCESS)` and the
    /// reply cleared. Errors reach `onError` only: `ERR_NO_RECEIVER`, the SDK's, or
    /// `ERR_POLL_CREATION` when the SDK reports none.
    ///
    /// `options` is Android's `JSONArray`: a `nil` entry — the create-poll form's blank row
    /// between filled ones (android-bugs #35) — goes out as JSON `null` at its index.
    public func createPoll(question: String, options: [String?],
                           onSuccess: (() -> Void)? = nil,
                           onError: ((CometChatError) -> Void)? = nil) {
        guard !isSeeded else { return }
        var body: [String: Any] = ["question": question, "options": Self.jsonArray(options)]
        callExtension(slug: "polls", endPoint: "v2/create", body: &body,
                      fallback: CometChatError(code: "ERR_POLL_CREATION", message: "Failed to create poll"),
                      onSuccess: onSuccess, onError: onError)
    }

    /// Android's `JSONArray` of the options: `nil` is `JSONObject.NULL`, which the SDK's JSON
    /// encoding writes as `null`.
    static func jsonArray(_ options: [String?]) -> [Any] {
        options.map { $0.map { $0 as Any } ?? NSNull() }
    }

    /// `createCollaborativeWhiteboard` (VM:1989-2041): `whiteboard` `v1/create`, as
    /// ``createPoll(question:options:onSuccess:onError:)``; `ERR_WHITEBOARD_CREATION`.
    public func createCollaborativeWhiteboard(onSuccess: (() -> Void)? = nil,
                                              onError: ((CometChatError) -> Void)? = nil) {
        guard !isSeeded else { return }
        var body: [String: Any] = [:]
        callExtension(slug: "whiteboard", endPoint: "v1/create", body: &body,
                      fallback: CometChatError(code: "ERR_WHITEBOARD_CREATION", message: "Failed to create whiteboard"),
                      onSuccess: onSuccess, onError: onError)
    }

    /// `createCollaborativeDocument` (VM:2050-2102): `document` `v1/create`, as
    /// ``createPoll(question:options:onSuccess:onError:)``; `ERR_DOCUMENT_CREATION`.
    public func createCollaborativeDocument(onSuccess: (() -> Void)? = nil,
                                            onError: ((CometChatError) -> Void)? = nil) {
        guard !isSeeded else { return }
        var body: [String: Any] = [:]
        callExtension(slug: "document", endPoint: "v1/create", body: &body,
                      fallback: CometChatError(code: "ERR_DOCUMENT_CREATION", message: "Failed to create document"),
                      onSuccess: onSuccess, onError: onError)
    }

    /// The three extension calls' shared shape. The iOS SDK prefixes the endpoint's `/`
    /// itself (`ExtensionAPI.swift:63`), so the paths drop Android's leading slash. No
    /// thread id is sent, as on Android.
    private func callExtension(slug: String, endPoint: String, body: inout [String: Any],
                               fallback: CometChatError,
                               onSuccess: (() -> Void)?, onError: ((CometChatError) -> Void)?) {
        if receiverId.isEmpty {
            onError?(CometChatError(code: "ERR_NO_RECEIVER", message: "No receiver set"))
            return
        }
        let quotedMessageId = replyMessage.map { ComposeMessages.quotedMessageId($0, user: user, group: group) }
        body["receiver"] = receiverId
        body["receiverType"] = receiverType
        if let quotedMessageId, quotedMessageId > -1 { body["quotedMessageId"] = quotedMessageId }
        sdk.callExtension(slug, endPoint, body, { [self] in
            // The reply at the time of the result, as Android reads it.
            if let replied = replyMessage {
                events.emitMessageEvent(.replyToMessage(message: replied, status: .success))
            }
            replyMessage = nil
            onSuccess?()
        }, { error in
            onError?(error ?? fallback)
        })
    }

    // MARK: - Errors

    /// `_errorEvent.emit` then `_uiState.value = Error` — every send, sticker, edit and
    /// file error (CometChatCore.md §3.2).
    private func fail(_ error: CometChatError) {
        emitError(error)
        uiState = .error(error)
    }

    private func emitError(_ error: CometChatError) {
        errorChannel.deliver(error)
    }

    /// Android keeps a `CometChatException` and wraps anything else under `code`
    /// (VM:1029). The send functions surface a missing SDK code as `ERR_UNKNOWN`
    /// (`CometChatSession+Send.swift:160-161`); that is Android's "anything else", so it
    /// becomes `code` too.
    static func wrap(_ error: Error, code: String) -> CometChatError {
        if let error = error as? CometChatError {
            return error.code == CometChatError.unknown.code ? CometChatError(code: code, message: error.message) : error
        }
        return CometChatError(code: code, message: (error as? LocalizedError)?.errorDescription ?? "Unknown error")
    }

    // MARK: - Work

    private func launch(_ work: @escaping @MainActor () async -> Void) {
        inFlight.append(Task { await work() })
    }

    /// Awaits every task the store has launched, including ones launched meanwhile. For
    /// tests.
    func settle() async {
        while !inFlight.isEmpty {
            let tasks = inFlight
            inFlight = []
            for task in tasks { await task.value }
        }
    }
}

// MARK: - Stream helpers

/// The composer's `OnStreamCallback` (VM:1852-1864): both ends turn generating off. A new
/// one each registration, as Android's anonymous object.
@MainActor
private final class StreamCallback: CometChatAIStreamService.OnStreamCallback {
    private weak var store: MessageComposerStore?

    init(_ store: MessageComposerStore) { self.store = store }

    func onStreamCompleted() { store?.setAIGenerating(false) }
    func onStreamInterrupted() { store?.setAIGenerating(false) }
}

/// One run of the fallback monitor — Android's `streamMonitorJob`.
@MainActor
private final class StreamMonitor {
    var cancelled = false
    var hasSeenStreaming = false
}

// MARK: - Seeded seams

/// The data source of a seeded store. Never called — a seeded store sends nothing.
@MainActor
private final class InertComposerDataSource: MessageComposerDataSource {
    func sendTextMessage(_ message: TextMessage) async throws -> TextMessage { throw CometChatError.unknown }
    func sendMediaMessage(_ message: MediaMessage) async throws -> MediaMessage { throw CometChatError.unknown }
    func sendCustomMessage(_ message: CustomMessage) async throws -> CustomMessage { throw CometChatError.unknown }
    func editMessage(_ message: BaseMessage) async throws -> BaseMessage { throw CometChatError.unknown }
}
