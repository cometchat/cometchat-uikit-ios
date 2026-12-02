import UIKit
import CometChatSDK
import CometChatCore

/// **The message composer, natively in UIKit.**
///
/// A real `UIView` over the **shared** ``MessageComposerStore`` — the same store, mapper and
/// policy the SwiftUI toolkit uses — with the Android View toolkit's behaviour
/// (`chatuikit-kotlin/…/messagecomposer/ui/CometChatMessageComposer.kt` at ff3d94b42, "KT")
/// and v5's names and look (the compact composer for `.singleLine`, the regular one for
/// `.multiLine`):
///
/// ```swift
/// let composer = CometChatMessageComposer()
///     .set(user: user)
///     .set(onError: { error in log(error) })
/// ```
///
/// ## What changes for a v5 integrator
///
/// v6 ships one composer; `CometChatCompactMessageComposer` has no v6 equivalent by that
/// name. Several v5 names keep the View toolkit's behaviour (surface.md §1):
/// `set(onSendButtonClick:)` is a notification **after** the Kit sends, with the markdown;
/// `set(textFormatter:)` and `set(attachmentOptions:)` **append**; `hideAIButton` and the
/// formatting toolbar are hidden by default; poll, document and whiteboard options are
/// hidden by default; `set(headerView:)` / `set(footerView:)` take closures re-run when
/// the receiver changes; `edit(message:)` takes a `TextMessage`; there is no panel host
/// and no `set(controller:)` — the presenter is found through the responder chain.
///
/// ## Android's bugs, copied
///
/// Behaviour is the View toolkit's line for line, bugs included — each listed in
/// `android-bugs.md` and pinned by a test: `onError` fires twice for a failed send (#14);
/// agent chat never un-hides its buttons (#15); an empty recording leaves the box hidden
/// (#16); after a detach, mentions and state updates stop (#17); in multi-line mode the
/// second row ignores the hide flags (#18); `set(onAttachmentClick:)` is never called (#19);
/// setting any slot re-runs every slot (#23); and the rest of the View rows.
@objc(CometChatMessageComposer)
@MainActor
open class CometChatMessageComposer: UIView {

    // MARK: - Store

    /// The composer's state and actions — shared with the SwiftUI toolkit. Inject one to seed
    /// state or share a session-scoped store (Android's `setViewModel`, KT:6230). Option
    /// visibility and custom options live in it, so replacing it drops them, as on Android.
    /// Not `@objc` (Swift-only types).
    public var messageComposerStore: MessageComposerStore {
        didSet { storeDidChange() }
    }

    // MARK: - Style (v5: the static default, copied per instance)

    /// The default style for every composer created afterwards — v5's static.
    @objc public static var style = MessageComposerStyle()
    /// This composer's style. Applied on assignment — the View toolkit's `setStyle` (KT:5767).
    @objc public var style: MessageComposerStyle = CometChatMessageComposer.style.copyStyle() {
        didSet { setupStyle() }
    }
    /// The mention suggestion list — v5's `suggestionsStyle` (KT:6200).
    @objc public var suggestionsStyle = SuggestionViewStyle() {
        didSet { suggestionListView.style = suggestionsStyle; suggestionListView.applyStyle() }
    }
    /// How a mention looks in the input — v5's `mentionStyle`, the View toolkit's
    /// `setMentionTextStyle` (KT:6178): used for mentions inserted afterwards.
    @objc public var mentionStyle = MentionTextStyle()
    /// Liquid Glass or the opaque look for the container (plan E2, D7). Glass only on iOS 26
    /// with Reduce Transparency off (`GlassRendering`).
    public var renderPath: RenderPath = .glass {
        didSet { setupStyle() }
    }

    // MARK: - Configuration (KT's fields, v5's names)

    /// No typing events are sent while typing (KT:185).
    @objc public var disableTypingEvents = false {
        didSet { messageComposerStore.disableTypingEvents = disableTypingEvents }
    }

    /// Picks stage into a tray and upload up front; `false` sends each pick at once and
    /// clears the tray (KT:395-401). Default `true`.
    @objc public var enableMultipleAttachments = true {
        didSet {
            if !enableMultipleAttachments {
                messageComposerStore.clearAttachments()
                updateAttachmentTray([])
            }
        }
    }

    /// Whether the selection menu offers formats (KT:5067). Default **`true`**; the menu does
    /// nothing until a format is configured (KT:1380).
    @objc public var enableRichTextFormatting = true {
        didSet { setupTextSelectionMenu() }
    }

    /// The formatting toolbar under the input — v5's name, the View toolkit's
    /// `setRichTextToolbarVisibility` (KT:5038-5052): hidden by default; showing it enables
    /// every format when none is configured and turns the selection menu's items on. Refused
    /// in agent chat.
    @objc public var showRichTextFormattingOptions: Bool {
        get { richTextToolbarVisibility }
        set { setRichTextToolbarVisibility(newValue) }
    }

    /// The selection menu's four format items (KT:5298-5306).
    @objc public internal(set) var showTextSelectionMenuItems = true

    /// The rich-text formats in play (KT:5728). Default: all off. Internal, like the View
    /// toolkit's `private var` (KT:194): configured through `set(richTextConfiguration:)` only.
    var richTextConfiguration = RichTextConfiguration()

    /// `.singleLine` (v5's compact composer) or `.multiLine` (v5's regular one) — KT:5086.
    public internal(set) var layoutMode: ComposerLayoutMode = .singleLine

    /// Whether the multi-line row shows the formatting toolbar (KT:5111).
    @objc public internal(set) var isFormattingToolbarVisible = false

    /// Hides the attachment button, on the single-line row; refused off in agent chat
    /// (KT:5008-5012). The multi-line row's button ignores it (android-bugs #18).
    @objc public var hideAttachmentButton: Bool {
        get { hideAttachmentButtonValue }
        set { setHideAttachmentButton(newValue) }
    }
    /// Hides the microphone button; refused off in agent chat (KT:5014-5018).
    @objc public var hideVoiceRecordingButton: Bool {
        get { hideVoiceRecordingButtonValue }
        set { setHideVoiceRecordingButton(newValue) }
    }
    /// Hides the AI button. Hidden by default (KT:312). A tap only calls `onAIClick` (KT:1235-1237).
    @objc public var hideAIButton: Bool {
        get { hideAIButtonValue }
        set { hideAIButtonValue = newValue; updateButtonVisibility() }
    }
    /// Hides the sticker button; refused off in agent chat (KT:5025-5029).
    @objc public var hideStickersButton: Bool {
        get { hideStickerButtonValue }
        set { setHideStickerButton(newValue) }
    }

    /// Hides the sheet's image option. The attachment options' visibility is the store's
    /// flags (KT:5334-5388), so replacing ``messageComposerStore`` resets it.
    @objc public var hideImageAttachmentOption: Bool {
        get { !messageComposerStore.showImageOption }
        set { messageComposerStore.setImageOptionVisibility(!newValue) }
    }
    /// Hides the sheet's video option — the store's flag.
    @objc public var hideVideoAttachmentOption: Bool {
        get { !messageComposerStore.showVideoOption }
        set { messageComposerStore.setVideoOptionVisibility(!newValue) }
    }
    /// Hides the sheet's file option — the store's flag.
    @objc public var hideFileAttachmentOption: Bool {
        get { !messageComposerStore.showFileOption }
        set { messageComposerStore.setFileOptionVisibility(!newValue) }
    }
    /// Hides the sheet's poll option. Hidden by default (VM:276).
    @objc public var hidePollsOption: Bool {
        get { !messageComposerStore.showPollOption }
        set { messageComposerStore.setPollOptionVisibility(!newValue) }
    }
    /// Hides the sheet's collaborative-document option. Hidden by default (VM:285).
    @objc public var hideCollaborativeDocumentOption: Bool {
        get { !messageComposerStore.showCollaborativeDocumentOption }
        set { messageComposerStore.setCollaborativeDocumentOptionVisibility(!newValue) }
    }
    /// Hides the sheet's collaborative-whiteboard option. Hidden by default (VM:294).
    @objc public var hideCollaborativeWhiteboardOption: Bool {
        get { !messageComposerStore.showCollaborativeWhiteboardOption }
        set { messageComposerStore.setCollaborativeWhiteboardOptionVisibility(!newValue) }
    }

    /// v5's property slot for the attachment button — `(user, group) -> UIView`, the View
    /// toolkit's `setSecondaryButtonViewListener` (KT:5665). Setting it re-runs every slot
    /// (KT:4985-5003; android-bugs #23).
    @objc public var secondaryButtonView: ((_ user: User?, _ group: CometChatSDK.Group?) -> UIView)? {
        didSet { invokeViewCallbacks() }
    }

    /// The panel below the footer that hosts the sticker keyboard (KT:6403).
    @objc public var bottomPanelLayout: UIView { bottomPanel }

    // MARK: - State (KT's private fields)

    var user: User?
    var group: CometChatSDK.Group?
    var hideAttachmentButtonValue = false
    var hideVoiceRecordingButtonValue = false
    var hideAIButtonValue = true
    var hideStickerButtonValue = false
    var hideEditPreviewValue = false
    var hideMessagePreviewValue = false
    var isAgentChat = false
    /// Set only by ``reply(message:)`` — the send's reply branch (KT:297, 3483).
    var replyingToMessageId: Int?
    var richTextToolbarVisibility = false
    var placeholderText = CometChatStrings.composerPlaceholder

    // Rich text (KT:192-218)
    var formatSpanWatcher: FormatSpanWatcher?
    var activeFormats: Set<RichTextFormat> = []
    var disabledFormats: Set<RichTextFormat> = []
    var isApplyingRichTextStyling = false
    var suppressMentionDetection = false
    var isTextChanging = false
    var lastCursorAfterTextChange = -1
    /// `onTextChanged`'s change, for `afterTextChanged` (KT:3613-3616).
    var changeStart = 0, changeBefore = 0, changeCount = 0

    // Callbacks (KT:221-280)
    var onSendButtonClick: ((String) -> Void)?
    var onAttachmentClick: (() -> Void)?
    var onCameraClick: (() -> Bool)?
    var onImageClick: (() -> Bool)?
    var onVideoClick: (() -> Bool)?
    var onAudioClick: (() -> Bool)?
    var onDocumentClick: (() -> Bool)?
    var onPollClick: (() -> Bool)?
    var onCollaborativeDocumentClick: (() -> Bool)?
    var onCollaborativeWhiteboardClick: (() -> Bool)?
    var onAttachmentOptionClick: ((ComposerAttachmentOption) -> Void)?
    var onVoiceRecordingClick: (() -> Void)?
    var onAIClick: (() -> Void)?
    var onStickerClick: (() -> Void)?
    var onErrorHandler: ((CometChatException) -> Void)?
    var onTextChanged: ((String) -> Void)?
    var onStickerSelected: ((Sticker) -> Void)?

    // Slots (KT:283-291)
    var headerViewListener: ((User?, CometChatSDK.Group?) -> UIView)?
    var footerViewListener: ((User?, CometChatSDK.Group?) -> UIView)?
    var sendButtonViewListener: ((User?, CometChatSDK.Group?) -> UIView)?
    var auxiliaryButtonViewListener: ((User?, CometChatSDK.Group?) -> UIView)?
    var richTextToolbarTrailingViewListener: ((User?, CometChatSDK.Group?, ComposerInputController) -> UIView)?
    var richTextToolbarTrailingViews: [UIView] = []

    // Attachments (KT:326-329, 2831)
    var isAttachmentPopupOpen = false
    var pendingStagingCount = 0
    weak var presentedAttachmentSheet: ComposerAttachmentSheet?
    /// The open picker's delegate — pickers hold theirs weakly.
    var pickerDelegate: ComposerPickerDelegate?

    // Recorder (KT:333-334)
    var inlineAudioRecorder: ComposerInlineAudioRecorder?
    var isInRecordingMode = false
    /// Makes the recorder's engine — tests swap it.
    var makeRecorderEngine: () -> any InlineAudioRecording = { AVInlineAudioRecorder() }
    /// Asks for the microphone — tests swap it.
    var requestMicrophone: () async -> Bool = { await ComposerInlineAudioRecorder.microphonePermission() }
    /// Closes the create-poll sheet — tests swap it (a test host has no scene, so UIKit
    /// never finishes a transition).
    var closePollSheet: (UIViewController) -> Void = { $0.dismiss(animated: true) }

    // Sticker keyboard (KT:345-348)
    var stickerKeyboard: CometChatStickerKeyboard?
    /// Whether the sticker keyboard is open in ``bottomPanelLayout``.
    @objc public internal(set) var isStickerKeyboardVisible = false
    var stickerKeyboardStyle: StickerKeyboardStyle?
    /// Makes the keyboard — tests swap it.
    var makeStickerKeyboard: () -> CometChatStickerKeyboard = { CometChatStickerKeyboard() }

    // Mentions (KT:351-367)
    var textFormattersList: [any CometChatTextFormatter] = []
    var cometchatMentionsFormatter: CometChatMentionsFormatter?
    var mentionHelper: MessageComposerMentionHelper?
    var currentMentionDetectionResult: MentionDetectionResult?
    var searchQueryTask: Task<Void, Never>?
    /// KT:364.
    var searchQueryInterval: Duration = .milliseconds(300)
    var isWaitingForFreshResults = false
    var formatterObservationActive = false
    var formatterObservationGeneration = 0

    // Flows (KT:176, 4514-4570)
    var isCollectingFlows = false
    var renderedUIState: ComposerUIState?
    var renderedEditMessage: BaseMessage??
    var renderedReplyMessage: BaseMessage??
    var renderedAIGenerating: Bool?
    var renderedTiles: [AttachmentUploadTile]?
    var renderedComposeText: String?
    var errorTask: Task<Void, Never>?
    var hasStartedStore = false

    // MARK: - Views

    /// The composer's one surface on the glass path (ENG-40950, Ashfaq 2026-10-29): a floating
    /// Liquid Glass card in the compose box's place — v5's box inset, 8 pt left, right and bottom
    /// (`CometChatCompactMessageComposer.swift:694-697`, origin/master-v5), the box's corner — over
    /// the regions above the sticker keyboard and nothing else. It never reaches into the bottom
    /// safe area. SwiftUI's `ComposerGlassCard` is the same card.
    let glassView = UIVisualEffectView(effect: nil)
    /// The composer's background **below its own bottom edge** — the bottom safe area it reaches
    /// into when it is pinned to the safe area's edge (``bottomSafeAreaReach``). Only the fallback
    /// path draws there: v5's opaque bar runs to the screen's edge. On the glass path the floating
    /// card stops 8 pt above the composer's bottom, so this is clear and of no height, as it is
    /// whenever there is nothing to reach into.
    let bottomEdgeView = UIView()
    /// ``bottomEdgeView``'s height — ``bottomSafeAreaReach`` on the fallback path, else 0.
    var bottomEdgeHeight: NSLayoutConstraint!
    /// The regions above the sticker keyboard, then the keyboard (spec 18.1).
    let rootStack = UIStackView()
    let containerStack = UIStackView()
    let headerViewContainer = UIView()
    let suggestionListContainer = UIView()
    let suggestionListView = ComposerSuggestionListView()
    let infoPanel = ComposerInfoPanel()
    /// The info row with v5's 4 above and below (spec 17.5); shown and hidden with it.
    let infoPanelContainer = UIView()
    let composeBox = UIView()
    let composeBoxStack = UIStackView()
    let editPreviewView = ComposerMessagePreviewView(kind: .edit)
    let messagePreviewView = ComposerMessagePreviewView(kind: .reply)
    let inputRow = UIView()
    /// The single-line row's 48-pt minimum (CCMC:626-640; spec 2.4). The multi-line row's
    /// text area has none — v5's regular composer pads its text view 4 above and below
    /// (MC5:100-111) — so multi-line mode turns it off.
    lazy var inputRowMinHeight = inputRow.heightAnchor.constraint(
        greaterThanOrEqualToConstant: CometChatMessageComposer.Metrics.rowMinHeight)
    let inputRowStack = UIStackView()
    let secondaryButtonContainer = UIStackView()
    // The icon buttons are v5's plain `UIButton()` (CCMC:164-189): a system button draws an
    // SF Symbol at its own, larger configuration, where v5 draws it at its natural size
    // (spec 4.2, 6.2 — found by the P3 render test).
    let attachmentButton = ComposerFittedGlyphButton(glyphSide: nil)
    let separatorView = UIView()
    let textView = ComposerTextView()
    /// The input capsule's content in both layouts: the text view, then the sticker button —
    /// shown in `.singleLine` only, flush with the capsule's trailing edge (ENG-57724).
    let inputContentStack = ComposerInputContentStack()
    /// The mic circle's group: the AI button, then the mic — or the custom auxiliary view.
    let auxiliaryButtonContainer = UIStackView()
    let stickersButton = ComposerFittedGlyphButton(glyphSide: nil)
    let aiButton = ComposerFittedGlyphButton(glyphSide: nil)
    let microphoneButton = ComposerFittedGlyphButton(glyphSide: nil)
    let sendButtonContainer = UIStackView()
    let sendButton = ComposerFittedGlyphButton(glyphSide: nil)
    /// The send disc's Liquid Glass, behind the glyph and hidden on every other path.
    ///
    /// Ashfaq, 2026-10-05: the send button is glass on iOS 26 too. It is the one composer
    /// element treated as a **control** rather than as a surface, so it does not drop its fill
    /// the way the box, the toolbar, the previews, the info row, the card and the recorder panel
    /// do — a disc with no fill is a bare glyph with no tap target. It takes a glass circle
    /// instead, `isInteractive` while the button is enabled (spec §4.25, §6.3 row 33), as the
    /// message list's new-message indicator does (`CometChatMessageList.swift:528-550`).
    ///
    /// A kept view, behind the button and never taking a touch — `UIButton` re-inserts its own
    /// `imageView` as it lays out, so glass added *inside* it would be drawn over the glyph.
    let sendButtonGlass = UIVisualEffectView(effect: nil)
    let attachmentTray = ComposerAttachmentTray()
    let toolbarInputSeparator = UIView()
    let richTextToolbar = ComposerFormatToolbar(showsClose: false)
    let multilineRow2Separator = UIView()
    let multilineRow2 = UIView()
    let multilineButtonsGroup = UIStackView()
    let multilineAttachmentButton = UIButton(type: .custom)
    let multilineMicrophoneButton = UIButton(type: .custom)
    let multilineStickerButton = UIButton(type: .custom)
    let multilineFormattingToggle = UIButton(type: .custom)
    let multilineSendButton = UIButton(type: .custom)
    /// The multi-line row's send disc glass — `sendButtonGlass`'s twin.
    let multilineSendButtonGlass = UIVisualEffectView(effect: nil)
    let multilineToolbar = ComposerFormatToolbar(showsClose: true)
    let recorderContainer = UIView()
    let footerViewContainer = UIView()
    let bottomPanel = UIView()
    var bottomPanelHeight: NSLayoutConstraint!

    // The `.singleLine` shapes (ENG-57383; `ComposerShapes.swift`): each wraps the region it is
    // drawn behind, so the text view and the buttons keep their places in the tree (plan D2).
    // `.multiLine` draws none of them.
    /// The `+` circle, round the attachment button (or the custom secondary view, which draws
    /// no circle).
    lazy var attachmentShape = ComposerShapeView(content: secondaryButtonContainer,
                                                 identifier: "cometchat.composer.shape.attachment")
    /// The input capsule, round the text view and the sticker button at its trailing edge
    /// (ENG-57724).
    lazy var inputShape = ComposerShapeView(content: inputContentStack, identifier: "cometchat.composer.shape.input")
    /// The mic circle, round the auxiliary group: the mic, a pill while the AI button shows
    /// before it (or the custom auxiliary view, in the mic's place).
    lazy var pillShape = ComposerShapeView(content: auxiliaryButtonContainer,
                                           identifier: "cometchat.composer.shape.pill")
    /// The send circle, round the send button (or the custom send view).
    lazy var sendShape = ComposerShapeView(content: sendButtonContainer, identifier: "cometchat.composer.shape.send")
    /// The toolbar capsule, round the formatting toolbar; shown while the input has focus.
    lazy var toolbarShape = ComposerShapeView(content: richTextToolbar, identifier: "cometchat.composer.shape.toolbar")
    /// The `.singleLine` toolbar's holder: the capsule 12 from the sides and 8 below; it collapses
    /// while the toolbar is hidden.
    let toolbarRegion = UIView()
    /// Whether the composer's surfaces are Liquid Glass — `applyStyle`'s one answer from
    /// `GlassRendering`, which every surface made later reads back (``chromeIsMaterial``).
    var isChromeMaterial = false
    /// The text view has focus — the `.singleLine` toolbar shows with it (ENG-57383).
    var isInputFocused = false
    /// The last keyboard animation's duration and curve — the toolbar moves on it (ENG-57383).
    var keyboardAnimation = ComposerKeyboardAnimation()
    /// A link alert the toolbar opened is being presented — the toolbar stays up under it.
    var isLinkEditorPresenting = false
    /// The single-line row's button sizes, which `.multiLine` puts back to v5's: `(constraint,
    /// single-line, multi-line)`.
    var rowButtonSizes: [(NSLayoutConstraint, CGFloat, CGFloat)] = []
    /// The `.singleLine` geometry's constraints, on only in that layout.
    var singleLineConstraints: [NSLayoutConstraint] = []
    /// The default send button's 40-pt circle width — off for a custom `sendButtonView`, which
    /// keeps its own width (at least 40) (Ashfaq, 2026-11-18).
    var sendCircleWidthConstraint: NSLayoutConstraint?
    /// A custom send view without a width of its own takes the circle's: weaker than its content's
    /// compression resistance, stronger than the input's hugging.
    var sendCustomWidthConstraint: NSLayoutConstraint?
    /// The suggestions' and the info row's sides, which `.singleLine` sets (no container margin).
    var regionSideConstraints: [NSLayoutConstraint] = []

    var theme: CometChatUIKitTheme { .shared }

    // MARK: - Init

    /// A composer over `messageComposerStore`, or a fresh store.
    public init(messageComposerStore: MessageComposerStore? = nil) {
        self.messageComposerStore = messageComposerStore ?? MessageComposerStore()
        super.init(frame: .zero)
        commonInit()
    }

    /// Objective-C and the common Swift case.
    @objc public convenience init() {
        self.init(messageComposerStore: nil)
    }

    /// A composer over a fresh store, at `frame`.
    @objc public override convenience init(frame: CGRect) {
        self.init(messageComposerStore: nil)
        self.frame = frame
    }

    /// Storyboard support.
    public required init?(coder: NSCoder) {
        self.messageComposerStore = MessageComposerStore()
        super.init(coder: coder)
        commonInit()
    }

    /// KT's `init` block (KT:375-389), in its order.
    private func commonInit() {
        accessibilityIdentifier = "cometchat.composer"
        buildUI()
        setupStyle()
        setupClickListeners()
        setupTextWatcher()
        setupReceiveContent()
        setupAttachmentTray()
        initViewModel()
        initRichTextFormatter()
        setupTextSelectionMenu()
        initSuggestionList()
        processMentionsFormatter()
        handleThemeModeChange()
        NotificationCenter.default.addObserver(self, selector: #selector(reduceTransparencyChanged),
                                               name: UIAccessibility.reduceTransparencyStatusDidChangeNotification,
                                               object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillChangeFrame(_:)),
                                               name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
    }

    // MARK: - Override points (v5's `open` members, surface.md §3.6)

    /// **Override point.** Builds the view hierarchy — v5's compact composer, with the
    /// multi-line row of v5's regular one. Call `super`.
    @objc open func buildUI() {
        buildComposerUI()
    }

    /// **Override point.** Applies ``style`` over the theme — the View toolkit's
    /// `applyStyle` (KT:880-977). Call `super`.
    @objc open func setupStyle() {
        applyStyle()
    }

    /// **Override point.** Re-applies the style when the appearance changes (v5 CMC:491).
    @objc open func handleThemeModeChange() {
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _: UITraitCollection) in
            self.setupStyle()
        }
    }

    /// **Override point.** The send button was tapped — KT:1246-1253: sends when the text is
    /// not blank or attachments are staged.
    @objc open func didSendButtonClicked() {
        let text = textView.model.string
        if !KotlinString.isBlank(text) || hasStagedAttachments() {
            didDefaultSendButtonClicked()
        }
    }

    /// **Override point.** The default send — KT's `handleSendClick` (KT:3407-3519).
    @objc open func didDefaultSendButtonClicked() {
        handleSendClick(textView.model.string)
    }

    /// **Override point.** The microphone was tapped — KT's `showInlineRecorder` (KT:3269).
    @objc open func didMicrophoneButtonClicked() {
        showInlineRecorder()
    }

    /// **Override point.** The attachment button was tapped — KT's `toggleAttachmentPopup`
    /// (KT:2577), as v5's sheet.
    @objc open func attachmentButtonClicked() {
        toggleAttachmentPopup()
    }

    /// **Override point.** The sticker button was tapped: the keyboard toggles, **then**
    /// `onStickerClick` (KT:1240-1243).
    @objc open func didStickersButtonClicked() {
        toggleStickerKeyboard()
        onStickerClick?()
    }

    /// **Override point.** Shows the edit preview for `message` — the View toolkit's
    /// `updateEditPreview` (KT:4650-4684).
    @objc open func presentEditPreview(for message: BaseMessage) {
        showEditPreview(message)
    }

    /// **Override point.** Hides the edit preview (v5's name; KT:4682).
    @objc open func hideEditPreview() {
        editPreviewView.isHidden = true
    }

    /// **Override point.** Builds the AI / microphone group, or embeds the custom auxiliary view
    /// in its place — the mic's (v5 MC5:733; KT:5000-5002). The sticker button stays in the input
    /// capsule (ENG-57724).
    @objc open func setupAuxiliaryButton() {
        if let listener = auxiliaryButtonViewListener {
            Self.handleView(auxiliaryButtonContainer, listener(user, group))
        }
    }

    /// **Override point.** Relays out for an iPad window resize (v5 MC5:659).
    @objc open func handleWindowSizeTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator?) {
        coordinator?.animate(alongsideTransition: { [weak self] _ in
            self?.invalidateIntrinsicContentSize()
            self?.setNeedsLayout()
            self?.layoutIfNeeded()
        })
    }

    /// **Override point.** The container's fitted height at the current width (the window's
    /// before the first layout); no intrinsic width.
    open override var intrinsicContentSize: CGSize {
        let width = bounds.width > 0 ? bounds.width : (window?.bounds.width ?? 390)
        let height = rootStack.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel).height
        return CGSize(width: UIView.noIntrinsicMetric, height: height)
    }

    /// **Override point.** On the fallback path the composer's **background** reaches into the
    /// bottom safe area; its **controls** do not. Call `super`.
    ///
    /// The same split SwiftUI makes: `ComposerContainerBackground` draws the fallback fill with
    /// `.ignoresSafeArea(.container, edges: .bottom)` while the rows inside stay in the safe area
    /// (CometChatUI). It is also what the header does at the other edge, in this toolkit: its
    /// chrome reaches under the status bar when the bar sits at the top of the window
    /// (`CometChatMessageHeader.swift:688-696`, plan D2). A composer pinned to the safe area's
    /// bottom — `keyboardLayoutGuide.topAnchor` with the keyboard down, or
    /// `safeAreaLayoutGuide.bottomAnchor` — would otherwise stop a home indicator short of the
    /// screen and leave the host's own background showing in the band below it. On the glass path
    /// nothing reaches: the floating card sits 8 pt above the composer's bottom (``glassView``).
    ///
    /// Recomputed on every layout pass, so a rotation, a split-screen resize or the keyboard
    /// cannot strand a stale one.
    open override func layoutSubviews() {
        super.layoutSubviews()
        // `.singleLine`'s shapes float: nothing reaches into the safe area (ENG-57383).
        let reach = (chromeIsMaterial || layoutMode == .singleLine) ? 0 : bottomSafeAreaReach
        if bottomEdgeHeight.constant != reach {
            bottomEdgeHeight.constant = reach
        }
    }

    /// A move asks for ``bottomSafeAreaReach`` again — `center` is how Auto Layout moves a view.
    ///
    /// The reach is measured from where the composer *sits* in its host, and a host moves it
    /// without resizing it all the time: the keyboard raises and lowers it, and a safe area
    /// appears under it as the screen is first laid out. UIKit calls `layoutSubviews` when a
    /// view's **bounds** change, not when it is merely moved, so a move has to ask for the reach
    /// itself — otherwise the composer keeps whatever reach it had when it was last *resized*,
    /// which is nothing at all for a host that sizes it before it positions it.
    /// A host that lays the composer out by hand sets `frame`, which UIKit expresses as this
    /// same `center`, so both ways of moving it are covered here. Call `super`.
    open override var center: CGPoint {
        get { super.center }
        set {
            let moved = newValue != super.center
            super.center = newValue
            if moved { setNeedsLayout() }
        }
    }

    /// How much of the host's bottom safe area lies directly below the composer.
    ///
    /// Nothing unless the composer's bottom edge sits **inside** that band: with the keyboard up
    /// its bottom is the keyboard's top, far above the safe area, and nothing of the composer is
    /// drawn under the keyboard. Nothing either when the composer already spans the band itself —
    /// an integrator who pinned it to the raw bottom edge has put their own controls over the home
    /// indicator, and that is their layout to make, not ours to inset twice.
    var bottomSafeAreaReach: CGFloat {
        guard let host = superview else { return 0 }
        let inset = host.safeAreaInsets.bottom
        guard inset > 0 else { return 0 }
        let bottom = convert(CGPoint(x: 0, y: bounds.maxY), to: host).y
        guard bottom >= host.bounds.maxY - inset - 0.5, bottom <= host.bounds.maxY + 0.5 else { return 0 }
        return max(0, host.bounds.maxY - bottom)
    }

    /// **Override point.** Re-applies the style when the Dynamic Type size changes. Call `super`.
    open override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.preferredContentSizeCategory != previousTraitCollection?.preferredContentSizeCategory {
            setupStyle()
        }
    }

    /// Attach: the target is pushed to the store again (KT:6239-6245), which is started the
    /// first time. Losing the window is not a detach — a push or a full-screen presentation
    /// (the camera) takes the covered controller's view out of its window, where Android
    /// keeps an Activity's views attached (android-bugs D-81).
    open override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow != nil {
            if !hasStartedStore {
                hasStartedStore = true
                messageComposerStore.start()
            }
            setupStyle()
            onAttachedToWindow()
        }
    }

    /// Detach, on a real removal: collection stops, typing ends, the sticker keyboard hides
    /// and the mention machinery goes — none of it comes back (KT:6247-6262; android-bugs
    /// #17, D-81).
    open override func willMove(toSuperview newSuperview: UIView?) {
        super.willMove(toSuperview: newSuperview)
        if newSuperview == nil, superview != nil {
            onDetachedFromWindow()
        }
    }

    @objc private func reduceTransparencyChanged() { setupStyle() }

    /// The keyboard's next animation — the `.singleLine` toolbar moves on it (ENG-57383).
    @objc private func keyboardWillChangeFrame(_ note: Notification) {
        if let animation = ComposerKeyboardAnimation(note.userInfo) { keyboardAnimation = animation }
    }
}

// MARK: - Helpers

extension CometChatMessageComposer {

    /// Android's `Utils.handleView(layout, view, true)`: the container's views replaced by `view`.
    static func handleView(_ container: UIStackView, _ view: UIView) {
        for sub in container.arrangedSubviews {
            container.removeArrangedSubview(sub)
            sub.removeFromSuperview()
        }
        view.removeFromSuperview()
        container.addArrangedSubview(view)
    }

    static func handleView(_ container: UIView, _ view: UIView) {
        container.subviews.forEach { $0.removeFromSuperview() }
        view.removeFromSuperview()
        view.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(view)
        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: container.topAnchor),
            view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            view.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
    }

    /// The controller that presents the composer's sheets — the responder chain's, in place
    /// of v5's `set(controller:)`.
    var presentingController: UIViewController? {
        var next: UIResponder? = self
        while let r = next, !(r is UIViewController) { next = r.next }
        guard var top = next as? UIViewController else { return nil }
        while let presented = top.presentedViewController, !presented.isBeingDismissed { top = presented }
        return top
    }

    /// Reports an error to `onError` — the View toolkit's `CometChatException`.
    func reportError(_ error: CometChatError) {
        onErrorHandler?(CometChatException(errorCode: error.code, errorDescription: error.message))
    }

    /// A short toast over the host screen — Android's `Toast.makeText(…, LENGTH_SHORT)`.
    func showToast(_ message: String) {
        CometChatToast.show(message: message, on: presentingController)
    }
}
