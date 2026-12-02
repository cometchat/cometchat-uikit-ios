import UIKit
import CometChatSDK
import CometChatCore

/// **The message list, natively in UIKit** — a `UIView`, as v5's is (CometChatUIKit.md §2), over a
/// real `UITableView` and the **shared** `MessageListStore` (`.uiKit` strings), so the two toolkits
/// cannot disagree about what to show.
///
/// Behaviour is Android's **Kotlin View toolkit** (`chatuikit-kotlin/…/messagelist/ui/
/// CometChatMessageList.kt`, "KML", at ff3d94b42), including where it differs from Compose
/// (CometChatUIKit.md §4.2): `hideReceipts` hides receipts (L5); `onLoad` / `onEmpty` / `onError` fire
/// once per state change and not for a hidden state view (L6, L25); a page loads only while the user
/// is touch-scrolling, at the very first or last row (L28); the tapped file opens (L10); the link
/// preview draws (L12); the bubble strings are localised (L19). Names are v5's
/// (`Components/Message List/CometChatMessageList.swift` at origin/master-v5, "v5"); the look is v5's.
///
/// The table is **not** inverted (v5's `-1` y-scale transform is not carried), and the rows are
/// Core's `MessageListEntry` values applied through a diffable data source: a changed row is
/// reconfigured in place, an older page is inserted above with the visible row held still, and a
/// scroll frame re-lays nothing (performance rule of `message-list/uikit`).
///
/// **Override points** (CometChatUIKit.md §3) keep v5's names: ``buildUI()``, ``setupStyle()``,
/// ``reload()``, ``setupViewModel()``, ``showNewMessageIndicator()``, the six state-view methods,
/// ``showTopSpinner()`` / ``hideTopSpinner()``, ``buildMessageFooterView(on:message:)``,
/// ``addMessageReplyPreview(on:message:)``, ``addThreadedRepliesView(on:message:)``,
/// ``addModerationView(on:message:)``, ``handleThemeModeChange()`` and
/// ``addAIActionBarView(on:message:)``.
@objc(CometChatMessageList)
@MainActor
open class CometChatMessageList: UIView {

    // MARK: - Style

    /// The default every new list copies — v5's static `style`, its six siblings now inside it.
    @objc public static var style = MessageListStyle()

    @objc public var style: MessageListStyle = CometChatMessageList.style.makeCopy() {
        didSet { setupStyle(); reload() }
    }

    /// The style every emoji keyboard this list presents starts from — v5's static
    /// `emojiKeyboardStyle` (v5 `CometChatMessageList.swift:141`), dead in v5 and read here (batch plan
    /// §2.4): each keyboard gets ``emojiKeyboardStyle``'s copy.
    @objc public static var emojiKeyboardStyle = EmojiKeyboardStyle()

    /// This list's emoji keyboard style (v5 `:149`), a copy of the static one. Read when the keyboard
    /// is presented — from the menu's add-reaction button and the reactions row's "+N".
    @objc public var emojiKeyboardStyle: EmojiKeyboardStyle = CometChatMessageList.emojiKeyboardStyle.copyStyle()

    /// v5's `reactionListConfiguration` (v5 `CometChatMessageList.swift:135`): handed whole to the
    /// reaction list sheet the list opens on a long press — **live** (batch plan §6.1 A2, RL14).
    @objc public var reactionListConfiguration: ReactionListConfiguration?
    /// v5's `messageInformationConfiguration` (v5 `CometChatMessageList.swift:137`): applied to the
    /// message-information screen the Info option opens — **live**, where v5's was `//TODO: FIX THIS`
    /// (batch plan §6.1 A2; android-bugs.md MI13, MI-V5).
    @objc public var messageInformationConfiguration: MessageInformationConfiguration?
    /// Builds each message-information screen's store; `nil` — the default — leaves the screen its
    /// own. Tests replace it, so no screen reaches the SDK.
    var makeMessageInformationStore: () -> CometChatMessageInformationStore? = { nil }
    /// The builder ``set(reactionsRequestBuilder:)`` stores, handed to the reaction list sheet (RL13).
    var reactionsRequestBuilder: ReactionsRequestBuilder?
    /// Builds each reaction list sheet's store — a fresh one per open (RL-Q01). Tests replace it, so
    /// no sheet reaches the SDK.
    var makeReactionListStore: () -> CometChatReactionListStore = { CometChatReactionListStore() }

    @objc public var theme = CometChatUIKitTheme.shared {
        didSet { setupStyle(); reload() }
    }

    @objc public weak var delegate: CometChatMessageListDelegate?

    // MARK: - Subject and store

    @objc public internal(set) var user: CometChatSDK.User?
    @objc public internal(set) var group: CometChatSDK.Group?
    /// The thread's root, when the list shows a thread (plan D9).
    @objc public internal(set) var parentMessage: BaseMessage?
    /// `parentMessageId` — `-1` in the main list.
    @objc public internal(set) var parentMessageId: Int = -1
    public internal(set) var store: MessageListStore
    var observing = false
    var eventTask: Task<Void, Never>?
    var messagesRequestBuilder: MessagesRequest.MessageRequestBuilder?
    /// Kotlin's `goToMessageId` — consumed by the next `set(user:)` / `set(group:)`.
    var pendingGoToMessageID = 0
    /// Kotlin's `isGoToMessagePending` (`:299-302`).
    var isGoToMessagePending = false
    /// The logged-in user's uid; tests replace it.
    var currentUserID: () -> String? = { CometChat.getLoggedInUser()?.uid }

    // MARK: - Visibility (v5's names, the Kotlin toolkit's rules)

    /// Hides the receipt on every status line — the Kotlin toolkit forwards it
    /// (`:2852-2855` → `MessageAdapter.kt:926`; android-bugs.md L5).
    @objc public var hideReceipts = false { didSet { reload() } }
    /// The Kotlin toolkit's `setHideAvatar` (`:3449-3451`, `:2808-2812`): it sets the adapter's
    /// **global override**, so `false` puts an avatar on every incoming row — 1:1 chats included — and
    /// `true` only clears the override, leaving a group's avatars in place (android-bugs.md L205).
    @objc public var hideAvatar = false {
        didSet { showsAvatarOverride = !hideAvatar; reload() }
    }
    /// The adapter's `showAvatar` — `false` until `hideAvatar` is first set (`MessageAdapter.kt:424`).
    var showsAvatarOverride = false
    /// Hides the date separators and the sticky date (`setStickyDateVisibility`, `:3014-3040`).
    @objc public var hideDateSeparator = false { didSet { reload() } }
    /// Hides the "New" separator before the first unread message — v5's `hideUnreadSeparator`.
    @objc public var hideUnreadSeparator = false { didSet { reload() } }
    @objc public var hideLoadingView = false
    @objc public var hideEmptyView = false
    @objc public var hideErrorView = false
    @objc public var hideHeaderView = false { didSet { headerViewContainer.isHidden = hideHeaderView || headerViewContainer.subviews.isEmpty } }
    @objc public var hideFooterView = false { didSet { footerViewContainer.isHidden = hideFooterView || footerViewContainer.subviews.isEmpty } }
    /// Every `action` message — never a call (`MessageAdapter.kt:645-660`). A hidden row keeps its
    /// place and its day's separator (android-bugs.md L208).
    @objc public var hideGroupActionMessages = false { didSet { reload() } }
    @objc public var hideNewMessageIndicator = false { didSet { updateNewMessageIndicator() } }
    /// The reactions under every bubble — Kotlin's `setReactionVisibility` (`:2896`); v5 has none.
    @objc public var hideReactions = false { didSet { reload() } }
    /// v5's `hideModerationStatus` — the warning under a disapproved message.
    @objc public var hideModerationStatus = false { didSet { reload() } }

    // MARK: - Menu (v5's eleven + thread subscription + mark unread)

    @objc public var hideReplyInThreadOption = false
    @objc public var hideThreadSubscriptionOption = false
    @objc public var hideReplyMessageOption = false
    @objc public var hideCopyMessageOption = false
    @objc public var hideEditMessageOption = false
    @objc public var hideDeleteMessageOption = false
    @objc public var hideReactionOption = false
    @objc public var hideMessageInfoOption = false
    @objc public var hideTranslateMessageOption = false
    @objc public var hideShareMessageOption = false
    @objc public var hideMessagePrivatelyOption = false
    @objc public var hideFlagMessageOption = false
    /// Off by default, as Kotlin's `markAsUnreadOptionVisible` (`:392`).
    @objc public var showMarkAsUnreadOption = false
    /// v5's spelling. **Live** — handed to the report dialog the Report option opens, as v5's list
    /// did (V5L `:2472`): a recorded deviation, dead on the Kotlin toolkit (batch plan §6.1 A2;
    /// android-bugs.md RP B-7, L74 re-verdicted).
    @objc public var hideFlagRemarkFeild = false
    /// Localises a flag reason by its lower-cased id — v5's list member (V5L `:403`), handed to the
    /// report dialog (``CometChatFlagMessage/flagReasonLocalizer``). The one thing the list forwards
    /// that Kotlin's does not (android-bugs.md RP B-9).
    public var flagReasonLocalizer: ((String) -> String)?
    /// The report dialog on screen — Kotlin's `currentFlagDialog` (KML `:4170`); weak, so a dialog
    /// dismissed by a scrim tap, which the list never hears about (K-11), goes away.
    weak var currentFlagMessage: CometChatFlagMessage?
    /// Builds each report dialog's store for a message id; `nil` — the default — leaves the dialog
    /// its own. Tests replace it, so no dialog reaches the SDK.
    var makeFlagMessageStore: (Int) -> CometChatFlagMessageStore? = { _ in nil }
    /// Dismisses the report dialog — v5's `animated: false`. Tests replace it: a unit-test host never
    /// finishes a modal transition.
    var dismissFlagMessage: (UIViewController) -> Void = { $0.dismiss(animated: false) }
    /// The quick reactions above the menu — Kotlin's `setQuickReactions` (`:3347`). An empty list shows
    /// the popup's own five (android-bugs.md L99).
    public var quickReactions: [String] = ["👍", "❤️", "😂", "😮", "😢", "🙏"]
    /// The glyph on the quick-reaction bar's add button — Kotlin's `setAddReactionIcon` (`:3373-3375`),
    /// handed to the popup when it opens (`:4443`); `nil` keeps the Kit's `cc-add-reaction`, as
    /// Kotlin's `0` keeps `cometchat_add_reaction` (`CometChatMessagePopupMenu.kt:620`). The menu
    /// already open is not redrawn, as Kotlin's is not.
    @objc public var addReactionIcon: UIImage?

    // MARK: - Behaviour

    /// v5's name; the Kotlin toolkit's default, `true` (`:282`).
    @objc public var scrollToBottomOnNewMessages = true
    /// v5's name for Kotlin's `setSwipeToReplyEnabled(false)`.
    @objc public var disableSwipeToReply = false { didSet { reload() } }
    @objc public var startFromUnreadMessages = false { didSet { store.startFromUnreadMessages = startFromUnreadMessages } }
    @objc public var disableSoundForMessages = false { didSet { store.disableSoundForMessages = disableSoundForMessages } }
    @objc public internal(set) var customSoundForMessages: URL?
    /// Android's `enableMultipleAttachments`, on by default (bubbles.md B3).
    @objc public internal(set) var enableMultipleAttachments = true
    @objc public var messageAlignment: MessageListAlignment = .standard { didSet { reload() } }
    /// Kotlin's `setDisableMentionAll` (`:2153`).
    @objc public var disableMentionAll = false {
        didSet { store.mentionAllID = disableMentionAll ? nil : (mentionAllLabelID ?? "all") }
    }
    var mentionAllLabelID: String?
    var mentionAllLabel: String?
    /// Kotlin's `autoFetch`, `true` by default (`:282`, `setAutoFetch` `:2030-2032`): with it off,
    /// `set(user:)` / `set(group:)` configure the store and fetch nothing — the integrator calls
    /// `store.fetchMessages()`, or a jump, itself. As Kotlin, an **agent** chat's main list ignores it:
    /// its greeting / last-conversation branch runs whatever this says (`:1657-1681`).
    @objc public var autoFetch = true
    /// Kotlin's `unreadMessageThreshold`, 30 by default (`:284`, `:2054-2057`): the conversation
    /// summary is fetched only with **more** unread than this (VM `:1968-1971`). Forwarded to the store
    /// at once, as Kotlin forwards it to the view model.
    @objc public var unreadMessageThreshold = 30 { didSet { store.unreadThreshold = unreadMessageThreshold } }
    /// Kotlin's `disableReceipt` (`:285`, `:2059-2062`) — **not** ``hideReceipts``: this stops the list
    /// *sending* delivery and read receipts and *applying* the ones that arrive (VM `:3091`, `:3114`,
    /// `:3165`, `:3297`, `:4909`), while `hideReceipts` only takes the tick off the status line
    /// (`:2852-2855` → `MessageAdapter.kt:926`; android-bugs.md L5). Forwarded to the store at once.
    @objc public var disableReceipt = false { didSet { store.disableReceipt = disableReceipt } }
    /// Kotlin's `messagesTypes` (`:273`, `setMessagesTypes` `:1821-1823`) — **inert**: the field has no
    /// reader, so the request keeps the Kit's default types. `set(messagesRequestBuilder:)` is the
    /// working way (android-bugs.md L240).
    @objc public internal(set) var messagesTypes: [String]?
    /// Kotlin's `messagesCategories` (`:274`, `:1830-1832`) — inert, as ``messagesTypes``.
    @objc public internal(set) var messagesCategories: [String]?
    /// The bubble margins for incoming rows — Kotlin's `leftBubbleMargins` (`MessageAdapter.kt:380`).
    var leftBubbleMargins: BubbleMargins?
    /// The bubble margins for outgoing rows — Kotlin's `rightBubbleMargins` (`MessageAdapter.kt:386`).
    var rightBubbleMargins: BubbleMargins?

    // MARK: - Formatting

    /// v5's three pattern closures, each over the message's `sentAt` in seconds.
    public internal(set) var datePattern: ((_ timestamp: Int?) -> String)?
    public internal(set) var timePattern: ((_ timestamp: Int?) -> String)?
    public internal(set) var dateSeparatorPattern: ((_ timestamp: Int?) -> String)?
    /// Asked for the time on each status line and the label of each separator.
    public var dateTimeFormatter: (any CometChatDateTimeFormatter)? { didSet { reload() } }

    // MARK: - AI

    @objc public var enableConversationStarters = false { didSet { store.enableConversationStarter = enableConversationStarters } }
    @objc public var enableSmartReplies = false { didSet { store.enableSmartReplies = enableSmartReplies } }
    /// Kotlin's `enableConversationSummary` (`CometChatMessageList.kt:300`): **on** by default, unlike the
    /// starters and smart replies. It still asks for nothing until the list opens at the first unread
    /// message (`startFromUnreadMessages`, off by default) with more unread than `unreadMessageThreshold`,
    /// so a list left at its defaults never calls the AI. An agent chat turns it off (`set(user:)`).
    @objc public var enableConversationSummary = true { didSet { store.enableConversationSummary = enableConversationSummary } }
    @objc public var loadLastAgentConversation = false { didSet { store.loadLastAgentConversation = loadLastAgentConversation } }
    /// Kotlin's `streamingSpeed` — kept, applied only through `set(streamingSpeed:)` (L211).
    public internal(set) var streamingSpeed: Int?

    /// v5's `set(suggestedMessages:)` / Kotlin's `setAIAssistantSuggestedMessages`: the agent's chips;
    /// empty takes the agent's metadata (`:2424-2436`, `:1583-1597`).
    var suggestedMessages: [String] = []
    /// v5's `hideSuggestedMessages` — Kotlin's `setAiAssistantSuggestedMessagesVisibility`.
    @objc public var hideSuggestedMessages = false
    /// v5's `set(emptyChatAIGreetingView:)` — Kotlin's greeting view, which outranks the empty view in
    /// an agent chat (`:1505-1512`).
    var emptyChatAIGreetingView: UIView?

    /// The conversation starter panel's look — Kotlin's `conversationStarterStyle` (`:291`) through
    /// `setAIConversationStarterStyle` / `getAIConversationStarterStyle` (`:2202-2212`, `:2353-2355`).
    /// Kotlin has two overloads, an XML style id it stores and a style object it does not; iOS has no
    /// style resource, so the two become this one property: stored, readable, and pushed into the panel
    /// at once (`aiConversationStarterView?.setStyle(…)`).
    ///
    /// **Deliberate deviation — owner's decision 2026-10-01 (android-bugs.md L246).** Kotlin's
    /// `applyStyle` pushes `style.aiConversationStarterStyle`, or the panel's default, over whatever this
    /// setter put there (`:879-887`), so the dedicated setter is order-dependent and silently lost. iOS
    /// does not: a style set here **wins** over ``style`` and survives every later `style` / `theme`
    /// change, until the caller changes it again. v5 cannot lose a panel style — each panel class holds
    /// its own `static style`, read in the panel's own `setupStyle()`, and `MessageListStyle` has no AI
    /// fields for a list-level call to reach in through
    /// (`Components/AI/AI Conversation Starter/CometChatAIConversationStarter.swift:35`, `:85`;
    /// `MessageListStyle.swift:10-68` at origin/master-v5).
    ///
    /// Precedence per panel: this property, else ``MessageListStyle/aiConversationStarterStyle``,
    /// else the panel's v5 default. `nil` is the deliberate clear — it hands the panel back to the list
    /// style, not to the default.
    @objc public var conversationStarterStyle: AIConversationStarterStyle? {
        didSet { restyleAIPanels() }
    }
    /// The smart replies panel's look — Kotlin `setAISmartRepliesStyle` / `get…` (`:2321-2331`,
    /// `:2341-2343`), as ``conversationStarterStyle``, same precedence and same deviation
    /// (v5 `CometChatAISmartReply.swift:49`, `:113`).
    @objc public var smartRepliesStyle: AISmartRepliesStyle? {
        didSet { restyleAIPanels() }
    }
    /// The conversation summary panel's look — Kotlin `setAIConversationSummaryStyle` / `get…`
    /// (`:2240-2250`, `:2365-2367`), as ``conversationStarterStyle``, same precedence and same deviation
    /// (v5 `CometChatAIConversationSummary.swift:51`, `:107`).
    @objc public var conversationSummaryStyle: AIConversationSummaryStyle? {
        didSet { restyleAIPanels() }
    }

    /// The tools the AI assistant may call, by name — Kotlin's `aiAssistantTools` (`:376`) through
    /// `setAiAssistantTools` / `getAiAssistantTools` (`:2502-2513`).
    ///
    /// **Inert**, as Kotlin's: the field is stored and never handed to the stream service, so no
    /// registered tool is ever called. Core's ``CometChatAIStreamService/setAiAssistantTools(_:)``
    /// exists and would work; the Kotlin View list simply never calls its equivalent
    /// (`CometChatAIStreamService.kt:178`), and Compose has no such parameter at all
    /// (android-bugs.md L245).
    public var aiAssistantTools: [String: CometChatAIStreamService.ToolCallListener] = [:]

    // MARK: - State copy (v5's names)

    public var emptyTitleText: String? { didSet { renderState(force: true) } }
    public var emptySubtitleText: String? { didSet { renderState(force: true) } }
    /// Now works — v5's `didSet` assigned the empty copy (surface.md §1).
    public var errorTitleText: String = CometChatStrings.messageListErrorTitle { didSet { renderState(force: true) } }
    public var errorSubtitleText: String = CometChatStrings.messageListErrorSubtitle { didSet { renderState(force: true) } }

    // MARK: - Templates and options

    /// The list's own templates, by kind — v5's `viewModel.templates`, no `DataSource` chain.
    var templates: [MessageKind: CometChatMessageTemplate] = [:]
    var optionsOverride: ((BaseMessage?) -> [CometChatMessageOption]?)?
    var addOptionsProvider: ((BaseMessage?) -> [CometChatMessageOption])?

    // MARK: - Callbacks

    var onThreadRepliesClick: ((BaseMessage, CometChatMessageTemplate) -> Void)?
    var onReactionClick: ((ReactionCount, BaseMessage?) -> Void)?
    var onReactionListItemClick: ((CometChatSDK.Reaction, BaseMessage?) -> Void)?
    var onError: ((CometChatException) -> Void)?
    var onLoad: (([BaseMessage]) -> Void)?
    var onEmpty: (() -> Void)?
    // The Kotlin toolkit's, beyond v5's six.
    var onItemClick: ((BaseMessage, Int) -> Void)?
    var onItemLongClick: ((BaseMessage, Int) -> Void)?
    var onMessagePrivately: ((CometChatSDK.User) -> Void)?
    var onReactionLongClick: ((BaseMessage, String) -> Void)?
    var onAddMoreReactionsClick: ((BaseMessage) -> Void)?
    var onMessageOptionClick: ((BaseMessage, String, String) -> Void)?
    var onQuickReactionClick: ((BaseMessage, String) -> Void)?
    var onEmojiPickerClick: (() -> Void)?

    // MARK: - Views

    let container = UIStackView()
    public let headerViewContainer = UIStackView()
    public let footerViewContainer = UIStackView()
    /// v5's `open lazy var tableView`. A ``MessageListTableView``: anchored to the bottom.
    public let tableView: UITableView = MessageListTableView(frame: .zero, style: .plain)
    let stateContainer = UIView()
    let topSpinner = UIActivityIndicatorView(style: .medium)
    let bottomSpinner = UIActivityIndicatorView(style: .medium)
    let stickyDate = DateSeparatorPill()
    let newMessageIndicator = MessageListIndicatorButton(type: .custom)
    /// The indicator's Liquid Glass, behind the chevron and hidden on every other path
    /// (``applyNewMessageIndicatorChrome(reduceTransparency:)``). A kept view rather than one
    /// made and thrown away per restyle, as the composer's container does
    /// (`CometChatMessageComposer+Layout.swift:272-280`).
    let newMessageIndicatorGlass = UIVisualEffectView()
    let newMessageBadge = UILabel()
    /// The default state views — v5's `StateView`s.
    let defaultEmptyView = MessageListStateView()
    let defaultErrorView = MessageListStateView()
    private(set) lazy var defaultLoadingView = MessageListShimmerView(theme: theme)
    var customLoadingView: UIView?
    var customEmptyView: UIView?
    var customErrorView: UIView?
    /// Kotlin stores it and never shows it (`setNewMessageIndicatorView`, `:3774-3777`; L209).
    var customNewMessageIndicatorView: UIView?
    /// The list's AI panels — starter, smart replies, summary — in a region of their own above the footer.
    let aiPanelContainer = UIStackView()

    // MARK: - Table state

    var dataSource: UITableViewDiffableDataSource<Int, String>!
    /// The rows on screen, by id.
    var rows: [String: MessageListEntry] = [:]
    var rowOrder: [String] = []
    var heightCache: [String: CGFloat] = [:]
    let services = MessageBubbleServices()
    /// The coordinator a meeting Join goes through — `CallCoordinator.shared` unless a test
    /// injects one.
    var callCoordinator: CallCoordinator?
    /// The last state the phase handlers saw — Kotlin's `collectLatest` on a `StateFlow`.
    var lastPhase: Phase?
    /// Kotlin's scroll bookkeeping (`:424-428`).
    var isScrolling = false
    var hasUserScrolled = false
    var isUserAtBottom = true
    /// Kotlin's `newMessageCount` — never raised (android-bugs.md L206).
    var newMessageCount = 0
    var isPaginatingPrevious = false
    var isPaginatingNext = false
    var highlightedMessageID: MessageID?
    var highlightTask: Task<Void, Never>?
    weak var menu: MessagePopupViewController?
    /// v5's feedback on an emoji keyboard pick (`UIImpactFeedbackGenerator(.medium)`, V5X `:165-171`).
    /// Tests replace it.
    var emojiPickHaptic: () -> Void = { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
    /// Dismisses the menu or the emoji sheet, then runs the completion. Tests replace it: a unit-test
    /// host never finishes a modal transition, so a real dismissal's completion never runs there.
    var dismissPresented: (UIViewController, @escaping () -> Void) -> Void = { controller, completion in
        controller.dismiss(animated: true, completion: completion)
    }
    /// Rows configured so far — the performance tests' probe that a scroll frame re-lays nothing.
    var configuredRows = 0
    /// The most recent rows configured, by id (at most 256) — the same probe, per row.
    var configuredIDs: [MessageID] = []

    enum Phase: Equatable {
        case loading, loaded, empty
        case error(MessageListError)
    }

    // MARK: - Init

    public override init(frame: CGRect) {
        store = MessageListStore(toolkit: .uiKit)
        super.init(frame: frame)
        commonInit()
    }

    public required init?(coder: NSCoder) {
        store = MessageListStore(toolkit: .uiKit)
        super.init(coder: coder)
        commonInit()
    }

    private func commonInit() {
        // A vote goes through the store's bridge, as the SwiftUI list's does (`MessageListStore.vote`).
        // The SDK answers on its own queue, so the request must not be made from here: a callback
        // written in this main-actor view is main-actor isolated, and Swift 6 traps when the SDK
        // calls it (ENG-40719; traps.md).
        services.onPollVote = { [weak self] _, vote in self?.store.vote(vote) }
        // The meeting bubble's Join: the conference (ICR `:1452-1457`). A host's own meeting
        // template replaces the bubble, Join and all, so the host's always wins.
        services.onMeetingJoin = { [weak self] message, _ in self?.joinMeeting(message) }
        // The collaborative bubble's Open: the link in the Kit's web view, as v5 (L308).
        services.onCollaborativeOpen = { [weak self] message, link in self?.openCollaborative(message, link: link) }
        // A tapped mention: the formatter's callbacks, then a user's chat opens (GA plan D5; L313).
        services.onMentionClick = { [weak self] message, mention in self?.mentionTapped(mention, in: message) }
        buildUI()
        setupTableView()
        setupStyle()
        setupViewModel()
        // v5 reacted in `traitCollectionDidChange` (`:1423-1440`); the trait registration replaces it.
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: CometChatMessageList, _: UITraitCollection) in
            self.handleThemeModeChange()
        }
    }

    isolated deinit {
        eventTask?.cancel()
        highlightTask?.cancel()
        services.audio.stopAll()
        store.release()
    }

    // MARK: - Build (override points)

    /// **Override point** — v5 `buildUI()` (`:463-484`): the header container, the table between the
    /// spinners, the footer container; the state views and the indicator over the table.
    @objc open func buildUI() {
        container.axis = .vertical
        container.alignment = .fill
        cometChatEmbed(container)
        headerViewContainer.axis = .vertical
        headerViewContainer.isHidden = true
        footerViewContainer.axis = .vertical
        footerViewContainer.isHidden = true
        // Everything but the table follows the list's safe area, as the SwiftUI toolkit's
        // `VStack` around the scaffold does: placed edge to edge under the header and the
        // composer, only the rows travel beneath them (plan D7, §7 contract 5). A zero
        // `layoutMargins` with `insetsLayoutMarginsFromSafeArea` on means the margin IS the
        // safe area — nothing is added where there is none, so a list inside the safe area
        // lays out exactly as before.
        for stack in [headerViewContainer, footerViewContainer] {
            stack.isLayoutMarginsRelativeArrangement = true
            stack.layoutMargins = .zero
        }
        let middle = UIView()
        container.addArrangedSubview(headerViewContainer)
        container.addArrangedSubview(middle)
        aiPanelContainer.axis = .vertical
        aiPanelContainer.isHidden = true
        aiPanelContainer.isLayoutMarginsRelativeArrangement = true
        aiPanelContainer.layoutMargins = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        container.addArrangedSubview(aiPanelContainer)
        container.addArrangedSubview(footerViewContainer)

        // The table alone is edge to edge; the bars' heights reach it as the safe area, which
        // `contentInsetAdjustmentBehavior` turns into content inset — so the first and last rows
        // still come to rest clear of the chrome while the rows between pass under it.
        middle.cometChatEmbed(tableView)
        stateContainer.translatesAutoresizingMaskIntoConstraints = false
        middle.addSubview(stateContainer)
        NSLayoutConstraint.activate([
            stateContainer.topAnchor.constraint(equalTo: middle.safeAreaLayoutGuide.topAnchor),
            stateContainer.leadingAnchor.constraint(equalTo: middle.leadingAnchor),
            stateContainer.trailingAnchor.constraint(equalTo: middle.trailingAnchor),
            stateContainer.bottomAnchor.constraint(equalTo: middle.safeAreaLayoutGuide.bottomAnchor),
        ])
        stateContainer.isHidden = true

        for spinner in [topSpinner, bottomSpinner] {
            spinner.hidesWhenStopped = true
            spinner.translatesAutoresizingMaskIntoConstraints = false
            middle.addSubview(spinner)
            spinner.centerXAnchor.constraint(equalTo: middle.centerXAnchor).isActive = true
        }
        topSpinner.accessibilityIdentifier = "cometchat.messageList.spinner.older"
        bottomSpinner.accessibilityIdentifier = "cometchat.messageList.spinner.newer"
        NSLayoutConstraint.activate([
            topSpinner.topAnchor.constraint(equalTo: middle.safeAreaLayoutGuide.topAnchor, constant: 8),
            bottomSpinner.bottomAnchor.constraint(equalTo: middle.safeAreaLayoutGuide.bottomAnchor, constant: -8),
        ])

        // The sticky date rides the top of what a reader sees — the safe area's edge, not the
        // table's, or the header's glass would swallow it (the SwiftUI overlay is laid out in
        // the safe area for the same reason).
        stickyDate.translatesAutoresizingMaskIntoConstraints = false
        stickyDate.isHidden = true
        stickyDate.isUserInteractionEnabled = false
        middle.addSubview(stickyDate)
        NSLayoutConstraint.activate([
            stickyDate.topAnchor.constraint(equalTo: middle.safeAreaLayoutGuide.topAnchor),
            stickyDate.leadingAnchor.constraint(equalTo: middle.leadingAnchor),
            stickyDate.trailingAnchor.constraint(equalTo: middle.trailingAnchor),
        ])

        // The new-message indicator — Kotlin's card over the list's bottom-trailing corner, v5's look
        // (`NewMessageIndicatorStyle`): a 40 pt circle, a chevron, the badge above it.
        newMessageIndicator.translatesAutoresizingMaskIntoConstraints = false
        newMessageIndicator.isHidden = true
        newMessageIndicator.setImage(UIImage(systemName: "chevron.down"), for: .normal)
        newMessageIndicator.layer.cornerRadius = 20
        newMessageIndicator.layer.borderWidth = 1
        newMessageIndicator.accessibilityIdentifier = "cometchat.messageList.newMessageIndicator"
        newMessageIndicator.addTarget(self, action: #selector(newMessageIndicatorTapped), for: .touchUpInside)
        // The glass sits behind the button, not inside it, and never takes a touch: the button
        // does, as it does on the opaque path. A sibling rather than a subview because `UIButton`
        // owns its own subview order — it re-inserts `imageView` as it lays out, so a glass view
        // added at index 0 ends up over the chevron.
        newMessageIndicatorGlass.translatesAutoresizingMaskIntoConstraints = false
        newMessageIndicatorGlass.isUserInteractionEnabled = false
        newMessageIndicatorGlass.isHidden = true
        newMessageIndicatorGlass.layer.cornerRadius = 20
        newMessageIndicatorGlass.clipsToBounds = true
        newMessageIndicator.backingView = newMessageIndicatorGlass
        middle.addSubview(newMessageIndicatorGlass)
        middle.addSubview(newMessageIndicator)
        NSLayoutConstraint.activate([
            newMessageIndicatorGlass.leadingAnchor.constraint(equalTo: newMessageIndicator.leadingAnchor),
            newMessageIndicatorGlass.trailingAnchor.constraint(equalTo: newMessageIndicator.trailingAnchor),
            newMessageIndicatorGlass.topAnchor.constraint(equalTo: newMessageIndicator.topAnchor),
            newMessageIndicatorGlass.bottomAnchor.constraint(equalTo: newMessageIndicator.bottomAnchor),
        ])
        newMessageBadge.translatesAutoresizingMaskIntoConstraints = false
        newMessageBadge.textAlignment = .center
        newMessageBadge.clipsToBounds = true
        newMessageBadge.layer.cornerRadius = 10
        newMessageBadge.isHidden = true
        newMessageIndicator.addSubview(newMessageBadge)
        NSLayoutConstraint.activate([
            // Against the safe area, not the table's edge: under the composer's glass the
            // indicator cannot be tapped (the SwiftUI overlay sits in the safe area too).
            newMessageIndicator.trailingAnchor.constraint(equalTo: middle.safeAreaLayoutGuide.trailingAnchor,
                                                          constant: -16),
            newMessageIndicator.bottomAnchor.constraint(equalTo: middle.safeAreaLayoutGuide.bottomAnchor,
                                                        constant: -16),
            newMessageIndicator.widthAnchor.constraint(equalToConstant: 40),
            newMessageIndicator.heightAnchor.constraint(equalToConstant: 40),
            newMessageBadge.centerXAnchor.constraint(equalTo: newMessageIndicator.centerXAnchor),
            newMessageBadge.bottomAnchor.constraint(equalTo: newMessageIndicator.topAnchor, constant: 8),
            newMessageBadge.heightAnchor.constraint(equalToConstant: 20),
            newMessageBadge.widthAnchor.constraint(greaterThanOrEqualToConstant: 20),
        ])
        accessibilityIdentifier = "cometchat.messageList"
    }

    /// **Override point** — v5 `setupStyle()` (`:587-629`).
    @objc open func setupStyle() {
        let t = theme, s = style
        backgroundColor = s.resolvedBackground(t)
        tableView.backgroundColor = .clear
        layer.borderWidth = s.borderWidth
        layer.borderColor = (s.borderColor ?? .clear).resolvedColor(with: traitCollection).cgColor
        layer.cornerRadius = s.cornerRadius
        clipsToBounds = s.cornerRadius > 0
        for spinner in [topSpinner, bottomSpinner] { spinner.color = t.composerConstant(.messageListSpinner) }
        defaultEmptyView.titleLabel.font = s.emptyStateTitleFont ?? t.heading3Bold
        defaultEmptyView.titleLabel.textColor = s.emptyStateTitleColor ?? t.textPrimary
        defaultEmptyView.subtitleLabel.font = s.emptyStateSubtitleFont ?? t.bodyRegular
        defaultEmptyView.subtitleLabel.textColor = s.emptyStateSubtitleColor ?? t.textSecondary
        defaultErrorView.titleLabel.font = s.errorStateTitleFont ?? t.heading3Bold
        defaultErrorView.titleLabel.textColor = s.errorStateTitleColor ?? t.textPrimary
        defaultErrorView.subtitleLabel.font = s.errorStateSubtitleFont ?? t.bodyRegular
        defaultErrorView.subtitleLabel.textColor = s.errorStateSubtitleColor ?? t.textSecondary
        let n = s.newMessageIndicatorStyle
        applyNewMessageIndicatorChrome()
        newMessageIndicator.tintColor = n.iconTint ?? t.iconTintSecondary
        newMessageBadge.backgroundColor = n.badgeBackgroundColor ?? t.primary
        newMessageBadge.textColor = n.badgeTextColor ?? t.white
        newMessageBadge.font = n.badgeTextFont ?? t.caption1Medium
        // Kotlin's `applyStyle` ends by pushing the three AI panel styles from the list style, or each
        // panel's default, over whatever `setAIConversationStarterStyle` and friends put there
        // (`:879-887`). **Not copied** (android-bugs.md L246, owner's decision 2026-10-01): the restyle
        // re-resolves each panel, and ``aiPanelStyle(_:)`` lets a dedicated setter outrank `s`, so a
        // panel the caller styled keeps its style and only the unstyled panels follow `s`.
        restyleAIPanels()
    }

    /// The new-message indicator's surface. It floats over the rows, so it is chrome and follows
    /// Core's one gate (`GlassRendering.isMaterial` — glass on the `.glass` path, iOS 26+, Reduce
    /// Transparency off); everywhere else v5's filled, stroked box
    /// (`NewMessageIndicatorStyle.swift`: `background3`, 1 pt `strokeDefault`). The glass is
    /// **interactive** — `UIGlassEffect.isInteractive`, the UIKit counterpart of the pure list's
    /// `.regular.interactive()` (`MessageListPaging.swift:216`), so the two toolkits' indicators
    /// react to touch the same way.
    func applyNewMessageIndicatorChrome(
        reduceTransparency: Bool = UIAccessibility.isReduceTransparencyEnabled
    ) {
        let n = style.newMessageIndicatorStyle
        let material = GlassRendering.isMaterial(renderPath: theme.renderPath,
                                                 reduceTransparency: reduceTransparency)
        if material, #available(iOS 26.0, *) {
            let effect = UIGlassEffect(style: .regular)
            effect.isInteractive = true
            newMessageIndicatorGlass.effect = effect
            // The glass follows the button's own visibility, so it never floats alone over the
            // rows while the indicator is hidden (`MessageListIndicatorButton`).
            newMessageIndicator.backingIsMaterial = true
            newMessageIndicator.backgroundColor = .clear
            newMessageIndicator.layer.borderColor = UIColor.clear.cgColor
        } else {
            newMessageIndicatorGlass.effect = nil
            newMessageIndicator.backingIsMaterial = false
            newMessageIndicator.backgroundColor = n.backgroundColor ?? theme.background3
            newMessageIndicator.layer.borderColor = (n.borderColor ?? theme.strokeDefault)
                .resolvedColor(with: traitCollection).cgColor
        }
    }

    /// Whether the indicator is Liquid Glass right now. For tests, as the header's
    /// `chromeIsMaterial` is. The decision, not the glass view's visibility: the glass is also
    /// hidden while the indicator itself is.
    var newMessageIndicatorIsMaterial: Bool { newMessageIndicator.backingIsMaterial }

    /// **Override point** — v5 `reload()` (`:639-650`): re-renders every visible row after a setting
    /// changed, without touching the data.
    @objc open func reload() {
        guard dataSource != nil else { return }
        applyEntries(store.state.entries, force: true)
    }

    /// **Override point** — v5 `setupViewModel()` (`:948`): here it binds the store — every published
    /// change reaches ``render()``, and the store's one-shot events their handlers.
    @objc open func setupViewModel() {
        observing = true
        observeStore(store)
        eventTask?.cancel()
        eventTask = Task { [weak self, store] in
            for await event in store.events {
                guard let self else { return }
                self.handle(event)
            }
        }
        render()
    }

    /// **Override point** — v5 `handleThemeModeChange()` (`:1414-1421`).
    @objc open func handleThemeModeChange() {
        setupStyle()
        reload()
    }


    // MARK: - Store binding

    /// Bridges `@Observable` into UIKit — re-armed after every change, as `withObservationTracking`
    /// fires once.
    func observeStore(_ observed: MessageListStore) {
        guard observing, observed === store else { return }
        withObservationTracking {
            _ = observed.state
            _ = observed.isInProgress
            _ = observed.scrollToMessageID
            _ = observed.toast
            _ = observed.pinSaveConfirmation
            _ = observed.flagState
            _ = observed.smartRepliesUIState
            _ = observed.conversationStarterUIState
            _ = observed.conversationSummaryUIState
        } onChange: { [weak self, weak observed] in
            Task { @MainActor in
                guard let self, let observed else { return }
                self.render()
                self.observeStore(observed)
            }
        }
    }

    /// Everything the store publishes, drawn.
    func render() {
        renderState(force: false)
        applyEntries(store.state.entries, force: false)
        handleProgress(store.isInProgress)
        if let target = store.scrollToMessageID { scrollToMessage(target) }
        if let toast = store.toast {
            CometChatToast.show(toast, on: presentingController)
            store.clearToast()
        }
        if let confirmation = store.pinSaveConfirmation, presentedPinSave != confirmation {
            presentPinSaveConfirmation(confirmation)
        }
        handleFlagState(store.flagState)
        renderAI()
    }

    /// The store's state as Kotlin's `MessageListUIState`: the handlers run once per change.
    static func phase(_ state: MessageListState) -> Phase {
        switch state {
        case .loading: .loading
        case .populated, .paginating: .loaded
        case .empty: .empty
        case .error(let e): .error(e)
        }
    }

    /// Kotlin's `handleUIState` (`:1085-1112`) — each branch once per change of state.
    func renderState(force: Bool) {
        let phase = Self.phase(store.state)
        guard force || phase != lastPhase else { return }
        let changed = phase != lastPhase
        lastPhase = phase
        // An agent's main chat without `loadLastAgentConversation` skips Loading (`:1088-1094`).
        if phase == .loading, store.isAgentChat, parentMessageId == -1, !loadLastAgentConversation { return }
        switch phase {
        case .loading:
            showLoadingView()
        case .loaded:
            showLoadedList()
            if changed {
                let messages = store.items
                onLoad?(messages)
                delegate?.onLoad?(messages: messages)
            }
        case .empty:
            // Kotlin `showEmptyState` (`:1490-1530`): with `hideEmptyState` the list shows and nothing
            // is called.
            if hideEmptyView {
                showLoadedList()
                return
            }
            showEmptyView()
            if changed {
                onEmpty?()
                delegate?.onEmpty?()
            }
        case .error(let error):
            isGoToMessagePending = false
            // Kotlin `showErrorState` (`:1531-1552`): with `hideErrorState` nothing changes and
            // `onError` is not called (android-bugs.md L25).
            if hideErrorView { return }
            showErrorView()
            if changed { report(error.error) }
        }
    }

    func showLoadedList() {
        removeLoadingView()
        removeEmptyView()
        removeErrorView()
        tableView.isHidden = false
    }

    func report(_ error: CometChatError) {
        onError?(CometChatException(errorCode: error.code, errorDescription: error.message))
        delegate?.onError?(error: NSError(domain: error.code, code: 0,
                                          userInfo: [NSLocalizedDescriptionKey: error.message]))
    }

    /// Kotlin `handleProgressState` (`:1167-1180`): the indicators the scroll showed go when the
    /// fetch ends.
    func handleProgress(_ inProgress: Bool) {
        guard !inProgress else { return }
        if isPaginatingPrevious { hideTopSpinner(); isPaginatingPrevious = false }
        if isPaginatingNext { bottomSpinner.stopAnimating(); isPaginatingNext = false }
    }

    // MARK: - State views (override points, v5 `:873-923`)

    @objc open func showLoadingView() {
        guard !hideLoadingView else { return }
        removeEmptyView()
        removeErrorView()
        tableView.isHidden = true
        install(customLoadingView ?? defaultLoadingView)
    }

    @objc open func removeLoadingView() { uninstall(customLoadingView ?? defaultLoadingView) }

    /// Kotlin `showEmptyState` (`:1490-1530`): the agent's greeting view, else the custom empty view,
    /// else the default copy with, in an agent chat, its suggested messages.
    @objc open func showEmptyView() {
        removeLoadingView()
        removeErrorView()
        tableView.isHidden = true
        let copy = emptyCopy()
        defaultEmptyView.titleLabel.text = emptyTitleText ?? copy.title
        defaultEmptyView.subtitleLabel.text = emptySubtitleText ?? copy.subtitle
        defaultEmptyView.accessibilityIdentifier = "cometchat.messageList.empty"
        let chips = suggestedMessages.isEmpty ? copy.suggestedMessages : suggestedMessages
        renderSuggestions(hideSuggestedMessages ? [] : chips)
        install(activeEmptyView)
    }

    @objc open func removeEmptyView() { uninstall(activeEmptyView) }

    /// The greeting view in an agent chat, then the custom empty view, then the default.
    var activeEmptyView: UIView {
        if store.isAgentChat, let emptyChatAIGreetingView { return emptyChatAIGreetingView }
        return customEmptyView ?? defaultEmptyView
    }

    /// Kotlin `createSuggestedMessageChip` (`:2717-2770`): a tap emits `ComposeMessage`.
    func renderSuggestions(_ chips: [String]) {
        let stack = defaultEmptyView.suggestions
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        stack.isHidden = chips.isEmpty
        let id = user?.uid ?? group?.guid ?? ""
        for text in chips {
            let chip = UIButton(type: .system)
            var config = UIButton.Configuration.plain()
            config.title = text
            config.baseForegroundColor = theme.textPrimary
            config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
            let font = theme.bodyRegular
            config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { a in
                var out = a
                out.font = font
                return out
            }
            chip.configuration = config
            chip.layer.cornerRadius = 15
            chip.layer.borderWidth = 1
            chip.layer.borderColor = theme.strokeLight.resolvedColor(with: traitCollection).cgColor
            chip.accessibilityIdentifier = "cometchat.messageList.suggestion"
            chip.addAction(UIAction { _ in CometChatEvents.emitUIEvent(.composeMessage(id: id, text: text)) },
                           for: .touchUpInside)
            stack.addArrangedSubview(chip)
        }
    }

    @objc open func showErrorView() {
        removeLoadingView()
        removeEmptyView()
        tableView.isHidden = true
        if customErrorView == nil {
            defaultErrorView.titleLabel.text = errorTitleText
            defaultErrorView.subtitleLabel.text = errorSubtitleText
            defaultErrorView.accessibilityIdentifier = "cometchat.messageList.error"
        }
        install(customErrorView ?? defaultErrorView)
    }

    @objc open func removeErrorView() { uninstall(customErrorView ?? defaultErrorView) }

    /// v5's older-page spinner, above the first row.
    @objc open func showTopSpinner() { topSpinner.startAnimating() }
    @objc open func hideTopSpinner() { topSpinner.stopAnimating() }

    /// The Kotlin empty state's copy (`updateEmptyStateContent`, `:1561-1582`): a user — "Say Hello to
    /// <name> 👋" over "Start a conversation"; a group — "No Messages Yet" over "Be the first to send a
    /// message"; an agent — its greeting (Core's `MessageListEmptyCopy`).
    func emptyCopy() -> MessageListEmptyCopy {
        if store.isAgentChat {
            return MessageListEmptyCopy.resolve(chatName: user?.name, isAgentChat: true, greeting: store.agentGreeting)
        }
        if let user { return MessageListEmptyCopy(title: CometChatStrings.sayHello(user.name ?? ""),
                                                  subtitle: CometChatStrings.startConversation) }
        if group != nil { return MessageListEmptyCopy(title: CometChatStrings.noMessagesYet,
                                                      subtitle: CometChatStrings.beFirstToSendMessage) }
        return MessageListEmptyCopy(title: CometChatStrings.noMessagesYet, subtitle: "")
    }

    private func install(_ view: UIView) {
        stateContainer.subviews.forEach { if $0 !== view { $0.removeFromSuperview() } }
        if view.superview !== stateContainer { stateContainer.cometChatEmbed(view) }
        stateContainer.isHidden = false
    }

    private func uninstall(_ view: UIView) {
        guard view.superview === stateContainer else { return }
        view.removeFromSuperview()
        stateContainer.isHidden = stateContainer.subviews.isEmpty
    }

    // MARK: - Presenter

    /// The controller that presents the list's sheets and toasts — the responder chain's, in place of
    /// v5's `set(controller:)`.
    var presentingController: UIViewController? {
        var next: UIResponder? = self
        while let r = next, !(r is UIViewController) { next = r.next }
        guard var top = next as? UIViewController else { return nil }
        while let presented = top.presentedViewController, !presented.isBeingDismissed { top = presented }
        return top
    }

    /// The controller the list sits in — what a template closure is handed.
    var hostController: UIViewController? {
        var next: UIResponder? = self
        while let r = next, !(r is UIViewController) { next = r.next }
        return next as? UIViewController
    }

    var presentedPinSave: PinSaveConfirmation?
}
