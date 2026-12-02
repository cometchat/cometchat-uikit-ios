import UIKit
import CometChatSDK
import CometChatCore

/// Delegate — the UIKit way to observe the message header. `@objc` so
/// Objective-C hosts can conform.
@objc(CometChatMessageHeaderDelegate)
@MainActor
public protocol CometChatMessageHeaderDelegate: AnyObject {
    @objc optional func onBack()
    @objc optional func onError(error: NSError)
    @objc optional func onVoiceCallClick(user: CometChatSDK.User?, group: CometChatSDK.Group?)
    @objc optional func onVideoCallClick(user: CometChatSDK.User?, group: CometChatSDK.Group?)
    @objc optional func onNewChatClick(user: CometChatSDK.User)
    @objc optional func onChatHistoryClick(user: CometChatSDK.User)
    @objc optional func onPinnedMessagesClick()
}

/// **The message header, natively in UIKit** — a `UIView`, as v5's is (plan D12).
///
/// Behaviour is Android's **View toolkit**'s (`chatuikit-kotlin/.../messageheader/
/// ui/CometChatMessageHeader.kt` on dev-v6), including where it differs from
/// Compose; names are v5's. It renders the shared `MessageHeaderStore`, so both
/// toolkits read one set of rules.
///
/// The look is the iOS-standard one (ENG-57382), the SwiftUI header's: three separate
/// elements float over the content — a back circle, an identity pill (avatar, title,
/// subtitle) that takes the remaining width, and a trailing pill of 44pt buttons. Each
/// is Liquid Glass on iOS 26 and the theme's opaque fill on iOS 18–25. Sizes: `Metrics`.
///
/// What the View toolkit does that Compose does not, copied:
/// * back is hidden by default;
/// * call buttons show by default when calling is enabled;
/// * the agentic override is applied **once**, in `set(user:)`, and never
///   reverted; while it holds, the call and status setters are ignored and the
///   AI-button setters are not;
/// * a custom subtitle view switches off all built-in subtitle logic;
/// * `set(options:)` shows the ⋯ when non-empty and hides it when empty;
/// * the Pinned Messages entry, and a ⋯ that shows even when pinning is off;
/// * the date formatter's whole ladder, whose answer replaces the line.
///
/// Two deviations (plan §1.0): call buttons render only when something can show
/// the call, and listeners are removed when the header goes away.
@objc(CometChatMessageHeader)
@MainActor
open class CometChatMessageHeader: UIView {

    // MARK: - Style

    /// The default every new header copies — the View toolkit's XML style reference.
    @objc public static var style = MessageHeaderStyle()

    @objc public var style: MessageHeaderStyle = CometChatMessageHeader.style.makeCopy() {
        didSet { setupStyle(); render() }
    }

    @objc public var theme = CometChatUIKitTheme.shared {
        didSet { setupStyle(); render() }
    }

    @objc public weak var delegate: CometChatMessageHeaderDelegate?

    // MARK: - Subject and store

    @objc public private(set) var user: CometChatSDK.User?
    @objc public private(set) var group: CometChatSDK.Group?
    public private(set) var store: MessageHeaderStore?
    private var observing = false

    // MARK: - Visibility — the View toolkit's defaults and guards

    /// The View toolkit hides back by default (`:118`).
    @objc public var hideBackButton = true { didSet { render() } }

    /// Ignored while the subject is an agent (`setUserStatusVisibility`).
    @objc public var hideUserStatus: Bool {
        get { _hideUserStatus }
        set { guard !isAgentChat else { return }; _hideUserStatus = newValue; render() }
    }
    /// Hides the private / password badge only (`:482-493`).
    @objc public var hideGroupStatus = false { didSet { render() } }
    /// No subtitle at all — for a host that shows a placeholder subject (the call log details
    /// screen, until its lookup lands). Internal, as A1's inset and chrome knobs.
    var hidesSubtitle = false { didSet { render() } }

    /// Shown by default when calling is enabled (`:125-126`); ignored while the
    /// subject is an agent.
    @objc public var hideVideoCallButton: Bool {
        get { _hideVideoCallButton }
        set { guard !isAgentChat else { return }; _hideVideoCallButton = newValue; render() }
    }
    @objc public var hideVoiceCallButton: Bool {
        get { _hideVoiceCallButton }
        set { guard !isAgentChat else { return }; _hideVoiceCallButton = newValue; render() }
    }
    /// Hidden by default (`:127-128`). Unguarded — takes effect even for an agent.
    @objc public var hideNewChatButton: Bool {
        get { _hideNewChatButton }
        set { _hideNewChatButton = newValue; render() }
    }
    @objc public var hideChatHistoryButton: Bool {
        get { _hideChatHistoryButton }
        set { _hideChatHistoryButton = newValue; render() }
    }
    /// Sets the ⋯'s visibility directly, as `setMenuIconVisibility` does.
    /// An agent chat never shows it (ENG-40950): the value you set is kept and
    /// applies again once the subject is no longer an agent.
    @objc public var hideMenuIcon: Bool {
        get { menuButton.isHidden }
        set { _hideMenu = newValue; applyMenuVisibility() }
    }

    /// Adds the built-in Pinned Messages entry. Turning it on shows the ⋯ at once —
    /// even when pinning is disabled for the app; the entry itself is added only
    /// when the menu opens and pinning is on (`:562`, `:585-590`).
    @objc public var showPinnedMessagesOption = false {
        didSet { if showPinnedMessagesOption { _hideMenu = false; applyMenuVisibility() } }
    }

    private var _hideUserStatus = false
    private var _hideVideoCallButton = !CallingAvailability.isCallingEnabled
    private var _hideVoiceCallButton = !CallingAvailability.isCallingEnabled
    private var _hideNewChatButton = true
    private var _hideChatHistoryButton = true
    private var isAgentChat = false
    /// What the integrator asked of the ⋯; an agent chat overrides it, see `applyMenuVisibility()`.
    private var _hideMenu = true

    /// The ⋯ is hidden for an AI assistant whatever the integrator passed — Ashfaq's
    /// override of Android parity (ENG-40950) — and returns for a later non-agent subject.
    private func applyMenuVisibility() {
        menuButton.isHidden = _hideMenu || isAgentChat
        updateElements()
    }

    // MARK: - Formatters

    /// The whole nine-bucket ladder is asked; an answer replaces the line (plan D5).
    public var dateTimeFormatter: (any CometChatDateTimeFormatter)? { didSet { render() } }
    private var lastSeenTextFormatter: ((CometChatSDK.User) -> String)?

    // MARK: - Options

    /// The ⋯ menu's items.
    @objc public private(set) var options: [UIAction] = []

    // MARK: - Callbacks

    private var onBack: (() -> Void)?
    private var onError: ((CometChatSDK.CometChatException) -> Void)?
    private var onVideoCallClick: ((CometChatSDK.User?, CometChatSDK.Group?) -> Void)?
    private var onVoiceCallClick: ((CometChatSDK.User?, CometChatSDK.Group?) -> Void)?
    private var onPinnedMessagesClick: (() -> Void)?
    /// v5's names and signatures.
    public var onAiNewChatClicked: ((CometChatSDK.User) -> Void)?
    public var onAiChatHistoryClicked: ((CometChatSDK.User) -> Void)?

    // MARK: - Slots — v5's (User?, Group?) -> UIView

    public typealias Slot = (CometChatSDK.User?, CometChatSDK.Group?) -> UIView
    private var leadingViewSlot: Slot?
    private var titleViewSlot: Slot?
    private var subtitleViewSlot: Slot?
    private var trailViewSlot: Slot?
    private var auxiliaryViewSlot: Slot?
    private var listItemViewSlot: Slot?
    private var installedSlotViews: [UIView] = []

    // MARK: - Subviews (not public — v5's were an implementation detail)

    /// The iOS-standard sizes (ENG-57382 §3) — the SwiftUI header's `MessageHeaderMetrics`,
    /// kept here because this toolkit cannot import `CometChatUI`. Both are checked against
    /// `Tests/AppearanceSpec/appearance-spec.json` (`messageHeader`), so they cannot drift.
    enum Metrics {
        static let sideMargin: CGFloat = 16
        static let elementSpacing: CGFloat = 8
        static let verticalPadding: CGFloat = 8
        static let elementHeight: CGFloat = 44
        static let headerHeight: CGFloat = elementHeight + 2 * verticalPadding
        static let backDiameter: CGFloat = 44
        static let backGlyphPointSize: CGFloat = 17
        static let identityLeadingInset: CGFloat = 6
        static let identityTrailingInset: CGFloat = 16
        static let identityVerticalInset: CGFloat = 4
        static let avatarSize: CGFloat = 32
        static let avatarToText: CGFloat = 8
        static let titleToSubtitle: CGFloat = 2
        static let trailingButtonWidth: CGFloat = 44
        static let trailingGlyphPointSize: CGFloat = 20
        static let badgeSize: CGFloat = 13
        static let badgeRing: CGFloat = 2
        static let badgeInset: CGFloat = 1

        /// The one-row layout the call log details screen keeps — v5's measurements
        /// (`CometChatMessageHeader.swift:390-449` on master-v5).
        enum Row {
            static let minHeight: CGFloat = 50
            static let verticalInset: CGFloat = 5
            static let edgeInset: CGFloat = 16
            static let backGlyphWidth: CGFloat = 20
            static let backToAvatar: CGFloat = 12
            static let avatarSize: CGFloat = 40
            static let avatarToTitle: CGFloat = 12
            static let trailingSpacing: CGFloat = 16
            static let trailingMaxWidth: CGFloat = 120
            static let aiButtonSize: CGFloat = 30
            static let aiButtonSpacing: CGFloat = 8
            static let menuButtonSize: CGFloat = 24
            static let callButtonSpacing: CGFloat = 8
            static let glyphPointSize: CGFloat = 17
        }
    }

    /// The elements the header draws (ENG-57382 §3).
    enum Element: CaseIterable { case back, identity, trailing }

    /// Whether the header keeps v5's one-row layout on a bar instead of the three elements.
    /// Internal: only the call log details screen sets it, where the header is page content
    /// rather than the screen's bar (ENG-57382, decision 4).
    var usesRowLayout = false {
        didSet {
            guard usesRowLayout != oldValue else { return }
            applyLayoutMode()
            setupStyle()
            render()
        }
    }

    let chromeView = UIView()
    private var glassView: UIVisualEffectView?
    private var chromeTop: NSLayoutConstraint?
    private lazy var avatarWidth = avatarContainer.widthAnchor.constraint(equalToConstant: Metrics.avatarSize)
    private lazy var avatarHeight = avatarContainer.heightAnchor.constraint(equalToConstant: Metrics.avatarSize)
    private lazy var avatarTop = avatarContainer.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor,
                                                                      constant: Metrics.Row.verticalInset)
    private lazy var titleTop = titleStack.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor,
                                                                constant: Metrics.Row.verticalInset)
    /// The row layout's top and bottom inset. Internal: the call log details screen sets v5's
    /// 2.5 there, where a 60-pt avatar sits in a 65-pt row (WS-07 CLD-2); otherwise 5.
    var verticalInset: CGFloat = Metrics.Row.verticalInset {
        didSet { avatarTop.constant = verticalInset; titleTop.constant = verticalInset }
    }
    let contentView = UIView()

    let backButton = HitAreaButton(type: .system)
    let avatarContainer = UIView()
    let avatarLabel = UILabel()
    let avatarImageView = UIImageView()
    let groupBadge = UIView()
    let groupBadgeGlyph = UIImageView()

    let titleLabel = UILabel()
    let subtitleLabel = UILabel()
    let typingLabel = UILabel()
    lazy var titleStack: UIStackView = {
        let s = UIStackView(arrangedSubviews: [titleLabel, subtitleContainer])
        s.axis = .vertical; s.alignment = .leading; s.spacing = Metrics.titleToSubtitle
        return s
    }()
    /// Holds the built-in subtitle and typing lines — or, once set, the custom
    /// subtitle view instead of both.
    let subtitleContainer = UIStackView()

    let trailingStack = UIStackView()
    let auxiliaryContainer = UIStackView()
    let callButtons = CometChatCallButtons()
    let aiStack = UIStackView()
    let newChatButton = HitAreaButton(type: .system)
    let chatHistoryButton = HitAreaButton(type: .system)
    let menuButton = HitAreaButton(type: .system)
    let trailContainer = UIStackView()

    /// The three elements' surfaces, behind the controls they hold.
    let backElement = MessageHeaderElementView()
    let identityElement = MessageHeaderElementView()
    let trailingElement = MessageHeaderElementView()

    private var avatarLeadingToBack: NSLayoutConstraint!
    private var avatarLeadingToEdge: NSLayoutConstraint!
    /// The row layout's constraints, and the three elements'; one set is active.
    private var rowConstraints: [NSLayoutConstraint] = []
    private var elementConstraints: [NSLayoutConstraint] = []
    private var identityLeadingToBack: NSLayoutConstraint!
    private var identityLeadingToEdge: NSLayoutConstraint!
    private var identityTrailingToPill: NSLayoutConstraint!
    private var identityTrailingToEdge: NSLayoutConstraint!
    /// The AI and menu buttons' squares: 44 × 44 in the pill, v5's 30 and 24 in the row.
    private var buttonSizes: [(button: UIButton, width: NSLayoutConstraint, height: NSLayoutConstraint)] = []
    private var imageTask: Task<Void, Never>?
    private var loadedAvatarURL: URL?

    // MARK: - Init

    public override init(frame: CGRect) {
        super.init(frame: frame)
        buildUI()
        setupStyle()
        render()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        buildUI()
        setupStyle()
        render()
    }

    // MARK: - Subject

    /// The View toolkit's `setUser` (`:293-315`): the group goes; for an agent the
    /// calls and status turn off and the AI buttons on — and stay so, even for a
    /// later non-agentic user.
    @discardableResult
    @objc public func set(user: CometChatSDK.User) -> Self {
        self.user = user
        self.group = nil
        isAgentChat = UserMapper.map(user).isAgentic
        if isAgentChat {
            _hideVideoCallButton = true
            _hideVoiceCallButton = true
            _hideUserStatus = true
            _hideNewChatButton = false
            _hideChatHistoryButton = false
        }
        if let store { store.setUser(user) } else { attach(MessageHeaderStore(user: user)) }
        callButtons.set(user: user)
        invokeViewCallbacks()
        render()
        return self
    }

    /// The View toolkit's `setGroup`: the user goes.
    @discardableResult
    @objc public func set(group: CometChatSDK.Group) -> Self {
        self.group = group
        self.user = nil
        if let store { store.setGroup(group) } else { attach(MessageHeaderStore(group: group)) }
        callButtons.set(group: group)
        invokeViewCallbacks()
        render()
        return self
    }

    /// Android's `setViewModel` (plan D13): render this store instead of the
    /// header's own.
    @discardableResult
    public func set(store: MessageHeaderStore) -> Self {
        self.store = nil
        observing = false
        attach(store)
        if let user { store.setUser(user) }
        if let group { store.setGroup(group) }
        render()
        return self
    }

    private func attach(_ store: MessageHeaderStore) {
        self.store = store
        store.onError = { [weak self] error in self?.report(error) }
        store.start()
        observing = true
        observeStore(store)
    }

    /// Bridges `@Observable` into UIKit — re-armed after every change, because
    /// `withObservationTracking` fires once.
    private func observeStore(_ observed: MessageHeaderStore) {
        guard observing, observed === store else { return }
        withObservationTracking {
            _ = observed.state
        } onChange: { [weak self, weak observed] in
            Task { @MainActor in
                guard let self, let observed else { return }
                self.render()
                self.observeStore(observed)
            }
        }
    }

    private func report(_ error: CometChatError) {
        onError?(CometChatException(errorCode: error.code, errorDescription: error.message))
        delegate?.onError?(error: NSError(domain: error.code, code: 0,
                                          userInfo: [NSLocalizedDescriptionKey: error.message]))
    }

    // MARK: - Callbacks (v5's names)

    @discardableResult
    @objc public func set(onBack: @escaping () -> Void) -> Self { self.onBack = onBack; return self }

    @discardableResult
    @objc public func set(onError: @escaping (CometChatSDK.CometChatException) -> Void) -> Self {
        self.onError = onError; return self
    }

    @discardableResult
    @objc public func set(onVideoCallClick: @escaping (CometChatSDK.User?, CometChatSDK.Group?) -> Void) -> Self {
        self.onVideoCallClick = onVideoCallClick; render(); return self
    }

    @discardableResult
    @objc public func set(onVoiceCallClick: @escaping (CometChatSDK.User?, CometChatSDK.Group?) -> Void) -> Self {
        self.onVoiceCallClick = onVoiceCallClick; render(); return self
    }

    /// Takes no arguments, as the View toolkit's does (`:594`).
    @discardableResult
    @objc public func set(onPinnedMessagesClick: @escaping () -> Void) -> Self {
        self.onPinnedMessagesClick = onPinnedMessagesClick; return self
    }

    @discardableResult
    @objc public func set(lastSeenTextFormatter: @escaping (CometChatSDK.User) -> String) -> Self {
        self.lastSeenTextFormatter = lastSeenTextFormatter; render(); return self
    }

    /// Shows the ⋯ when non-empty and **hides it when empty** — even with the
    /// Pinned Messages option on (`:730`).
    @discardableResult
    @objc public func set(options: [UIAction]) -> Self {
        self.options = options
        _hideMenu = options.isEmpty
        applyMenuVisibility()
        return self
    }

    @discardableResult
    @objc public func set(style: MessageHeaderStyle) -> Self {
        self.style = style; return self
    }

    // MARK: - Slots (v5's names and signatures)

    @discardableResult
    @objc public func set(leadingView: @escaping Slot) -> Self { leadingViewSlot = leadingView; reinstall(); return self }
    @discardableResult
    @objc public func set(titleView: @escaping Slot) -> Self { titleViewSlot = titleView; reinstall(); return self }
    /// Switches off all built-in subtitle logic — status, last seen, member count
    /// and typing — as the View toolkit's subtitle listener does.
    @discardableResult
    @objc public func set(subtitleView: @escaping Slot) -> Self { subtitleViewSlot = subtitleView; reinstall(); return self }
    @discardableResult
    @objc public func set(trailView: @escaping Slot) -> Self { trailViewSlot = trailView; reinstall(); return self }
    /// Replaces the call **and** the AI buttons.
    @discardableResult
    @objc public func set(auxiliaryView: @escaping Slot) -> Self { auxiliaryViewSlot = auxiliaryView; reinstall(); return self }
    /// Replaces the bar's content; the chrome stays.
    @discardableResult
    @objc public func set(listItemView: @escaping Slot) -> Self { listItemViewSlot = listItemView; reinstall(); return self }

    /// A slot set after the subject would otherwise never appear — the View toolkit
    /// builds slot views only in `setUser` / `setGroup`.
    private func reinstall() {
        if user != nil || group != nil { invokeViewCallbacks() }
        render()
    }

    /// The View toolkit's `invokeViewCallbacks` (`:519-540`): each slot's view is
    /// built once per subject.
    private func invokeViewCallbacks() {
        installedSlotViews.forEach { $0.removeFromSuperview() }
        installedSlotViews.removeAll()
        [avatarContainer, titleLabel, subtitleLabel, typingLabel].forEach { $0.alpha = 1 }

        if let listItemViewSlot {
            contentView.isHidden = true
            let custom = listItemViewSlot(user, group)
            custom.translatesAutoresizingMaskIntoConstraints = false
            addSubview(custom)
            NSLayoutConstraint.activate([
                custom.leadingAnchor.constraint(equalTo: leadingAnchor),
                custom.trailingAnchor.constraint(equalTo: trailingAnchor),
                custom.topAnchor.constraint(equalTo: topAnchor),
                custom.bottomAnchor.constraint(equalTo: bottomAnchor),
            ])
            installedSlotViews.append(custom)
            return
        }
        contentView.isHidden = false
        // With a custom title or subtitle the stack stops being one element, so
        // the custom views stay reachable — as the SwiftUI header combines them.
        titleStack.isAccessibilityElement = titleViewSlot == nil && subtitleViewSlot == nil
        if let leadingViewSlot {
            let custom = leadingViewSlot(user, group)
            avatarContainer.alpha = 0
            custom.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview(custom)
            NSLayoutConstraint.activate([
                custom.centerXAnchor.constraint(equalTo: avatarContainer.centerXAnchor),
                custom.centerYAnchor.constraint(equalTo: avatarContainer.centerYAnchor),
            ])
            installedSlotViews.append(custom)
        }
        if let titleViewSlot {
            let custom = titleViewSlot(user, group)
            titleLabel.isHidden = true
            titleStack.insertArrangedSubview(custom, at: 0)
            installedSlotViews.append(custom)
        }
        if let subtitleViewSlot {
            let custom = subtitleViewSlot(user, group)
            subtitleLabel.isHidden = true
            typingLabel.isHidden = true
            subtitleContainer.addArrangedSubview(custom)
            installedSlotViews.append(custom)
        }
        if let trailViewSlot {
            let custom = trailViewSlot(user, group)
            trailContainer.addArrangedSubview(custom)
            installedSlotViews.append(custom)
            fitToPill(custom)
        }
        if let auxiliaryViewSlot {
            let custom = auxiliaryViewSlot(user, group)
            auxiliaryContainer.addArrangedSubview(custom)
            installedSlotViews.append(custom)
            fitToPill(custom)
        }
    }

    /// A slot view in the trailing pill takes at least one button's 44pt; the row keeps its size.
    private func fitToPill(_ view: UIView) {
        guard !usesRowLayout else { return }
        view.translatesAutoresizingMaskIntoConstraints = false
        view.widthAnchor.constraint(greaterThanOrEqualToConstant: Metrics.trailingButtonWidth).isActive = true
    }

    // MARK: - Build (override point)

    /// **Override point** — builds the subview tree. v5 `buildUI()`.
    @objc open func buildUI() {
        clipsToBounds = false

        chromeView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(chromeView)
        contentView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(contentView)

        [backElement, identityElement, trailingElement].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            $0.isUserInteractionEnabled = false
        }

        backButton.translatesAutoresizingMaskIntoConstraints = false
        backButton.addTarget(self, action: #selector(backTapped), for: .touchUpInside)
        backButton.accessibilityLabel = CometChatStrings.back
        backButton.accessibilityIdentifier = "cometchat.back"

        // Avatar
        avatarContainer.translatesAutoresizingMaskIntoConstraints = false
        avatarContainer.layer.cornerRadius = Metrics.avatarSize / 2
        avatarContainer.clipsToBounds = true
        [avatarLabel, avatarImageView].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            avatarContainer.addSubview($0)
            NSLayoutConstraint.activate([
                $0.leadingAnchor.constraint(equalTo: avatarContainer.leadingAnchor),
                $0.trailingAnchor.constraint(equalTo: avatarContainer.trailingAnchor),
                $0.topAnchor.constraint(equalTo: avatarContainer.topAnchor),
                $0.bottomAnchor.constraint(equalTo: avatarContainer.bottomAnchor),
            ])
        }
        avatarLabel.textAlignment = .center
        // Fixed circle, Dynamic Type font: shrink rather than truncate to "…".
        avatarLabel.adjustsFontSizeToFitWidth = true
        avatarLabel.minimumScaleFactor = 0.3
        avatarImageView.contentMode = .scaleAspectFill
        avatarImageView.isHidden = true
        avatarContainer.isAccessibilityElement = false

        // Group badge — bottom-right of the avatar, never a presence dot (plan D1)
        groupBadge.translatesAutoresizingMaskIntoConstraints = false
        groupBadge.isHidden = true
        groupBadgeGlyph.translatesAutoresizingMaskIntoConstraints = false
        groupBadgeGlyph.contentMode = .scaleAspectFit
        groupBadge.addSubview(groupBadgeGlyph)

        // Title stack
        [titleLabel, subtitleLabel, typingLabel].forEach {
            $0.adjustsFontForContentSizeCategory = true
            $0.lineBreakMode = .byTruncatingTail
            $0.numberOfLines = 1
            $0.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }
        typingLabel.isHidden = true
        subtitleContainer.axis = .vertical
        subtitleContainer.alignment = .leading
        subtitleContainer.addArrangedSubview(subtitleLabel)
        subtitleContainer.addArrangedSubview(typingLabel)
        titleStack.translatesAutoresizingMaskIntoConstraints = false
        titleStack.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        titleStack.isAccessibilityElement = true
        titleStack.accessibilityTraits = .header
        titleStack.accessibilityIdentifier = "cometchat.messageHeader.title"

        // Trailing: auxiliary, ⋯, then the trailing slot — v5's order
        trailingStack.translatesAutoresizingMaskIntoConstraints = false
        trailingStack.axis = .horizontal
        trailingStack.alignment = .center
        trailingStack.setContentCompressionResistancePriority(.required, for: .horizontal)
        trailingStack.setContentHuggingPriority(.required, for: .horizontal)

        auxiliaryContainer.axis = .horizontal
        auxiliaryContainer.alignment = .center
        callButtons.set(onError: { [weak self] error in
            self?.onError?(error)
            self?.delegate?.onError?(error: NSError(domain: error.errorCode, code: 0,
                                                    userInfo: [NSLocalizedDescriptionKey: error.errorDescription]))
        })
        aiStack.axis = .horizontal
        aiStack.alignment = .center
        for (button, action, label, id) in [
            (newChatButton, #selector(newChatTapped), CometChatStrings.newChat, "cometchat.messageHeader.newChat"),
            (chatHistoryButton, #selector(chatHistoryTapped), CometChatStrings.chatHistory, "cometchat.messageHeader.chatHistory"),
        ] {
            button.translatesAutoresizingMaskIntoConstraints = false
            button.addTarget(self, action: action, for: .touchUpInside)
            button.accessibilityLabel = label
            button.accessibilityIdentifier = id
            aiStack.addArrangedSubview(button)
        }
        auxiliaryContainer.addArrangedSubview(callButtons)
        auxiliaryContainer.addArrangedSubview(aiStack)

        menuButton.translatesAutoresizingMaskIntoConstraints = false
        menuButton.showsMenuAsPrimaryAction = true
        menuButton.menu = UIMenu(children: [UIDeferredMenuElement.uncached { [weak self] completion in
            completion(self?.menuItems() ?? [])
        }])
        menuButton.isHidden = true
        menuButton.accessibilityLabel = CometChatStrings.menu
        menuButton.accessibilityIdentifier = "cometchat.messageHeader.menu"

        trailContainer.axis = .horizontal
        trailContainer.alignment = .center

        trailingStack.addArrangedSubview(auxiliaryContainer)
        trailingStack.addArrangedSubview(menuButton)
        trailingStack.addArrangedSubview(trailContainer)

        // The surfaces first, so every control draws over its element.
        [backElement, identityElement, trailingElement,
         backButton, avatarContainer, groupBadge, titleStack, trailingStack].forEach(contentView.addSubview)

        buttonSizes = [(newChatButton, Metrics.Row.aiButtonSize), (chatHistoryButton, Metrics.Row.aiButtonSize),
                       (menuButton, Metrics.Row.menuButtonSize)].map { button, side in
            (button, button.widthAnchor.constraint(equalToConstant: side),
             button.heightAnchor.constraint(equalToConstant: side))
        }
        NSLayoutConstraint.activate(buttonSizes.flatMap { [$0.width, $0.height] })

        let top = chromeView.topAnchor.constraint(equalTo: topAnchor)
        chromeTop = top
        NSLayoutConstraint.activate([
            top,
            chromeView.leadingAnchor.constraint(equalTo: leadingAnchor),
            chromeView.trailingAnchor.constraint(equalTo: trailingAnchor),
            chromeView.bottomAnchor.constraint(equalTo: bottomAnchor),

            contentView.leadingAnchor.constraint(equalTo: leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: trailingAnchor),
            contentView.topAnchor.constraint(equalTo: topAnchor),
            contentView.bottomAnchor.constraint(equalTo: bottomAnchor),

            avatarWidth,
            avatarHeight,

            groupBadge.widthAnchor.constraint(equalToConstant: Metrics.badgeSize),
            groupBadge.heightAnchor.constraint(equalToConstant: Metrics.badgeSize),
            groupBadge.trailingAnchor.constraint(equalTo: avatarContainer.trailingAnchor, constant: -Metrics.badgeInset),
            groupBadge.bottomAnchor.constraint(equalTo: avatarContainer.bottomAnchor, constant: -Metrics.badgeInset),
            groupBadgeGlyph.centerXAnchor.constraint(equalTo: groupBadge.centerXAnchor),
            groupBadgeGlyph.centerYAnchor.constraint(equalTo: groupBadge.centerYAnchor),
            groupBadgeGlyph.widthAnchor.constraint(equalTo: groupBadge.widthAnchor, multiplier: 0.55),
            groupBadgeGlyph.heightAnchor.constraint(equalTo: groupBadge.heightAnchor, multiplier: 0.55),
        ])
        buildRowConstraints()
        buildElementConstraints()
        applyLayoutMode()
    }

    /// v5's one row: back · avatar · title, then the trailing region, on a bar at least 50pt tall.
    private func buildRowConstraints() {
        avatarLeadingToBack = avatarContainer.leadingAnchor.constraint(equalTo: backButton.trailingAnchor)
        avatarLeadingToEdge = avatarContainer.leadingAnchor.constraint(equalTo: contentView.leadingAnchor,
                                                                        constant: Metrics.Row.edgeInset)
        let trailingMax = trailingStack.widthAnchor.constraint(lessThanOrEqualToConstant: Metrics.Row.trailingMaxWidth)
        trailingMax.priority = .defaultHigh
        rowConstraints = [
            contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: Metrics.Row.minHeight),

            backButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            backButton.topAnchor.constraint(equalTo: contentView.topAnchor),
            backButton.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            backButton.widthAnchor.constraint(equalToConstant:
                Metrics.Row.edgeInset + Metrics.Row.backGlyphWidth + Metrics.Row.backToAvatar),

            avatarContainer.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            avatarTop,

            titleStack.leadingAnchor.constraint(equalTo: avatarContainer.trailingAnchor, constant: Metrics.Row.avatarToTitle),
            titleStack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            titleTop,

            trailingStack.leadingAnchor.constraint(greaterThanOrEqualTo: titleStack.trailingAnchor,
                                                   constant: Metrics.Row.avatarToTitle),
            trailingStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -Metrics.Row.edgeInset),
            trailingStack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            trailingMax,
        ]
    }

    /// The three elements (ENG-57382 §3): `[ ‹ ]  [ avatar · name / status ]  [ buttons ]`, 16
    /// from each edge and 8 apart; leading and trailing mirror in a right-to-left layout.
    private func buildElementConstraints() {
        let m = Metrics.self
        identityLeadingToBack = identityElement.leadingAnchor.constraint(equalTo: backElement.trailingAnchor,
                                                                         constant: m.elementSpacing)
        identityLeadingToEdge = identityElement.leadingAnchor.constraint(equalTo: contentView.leadingAnchor,
                                                                         constant: m.sideMargin)
        identityTrailingToPill = identityElement.trailingAnchor.constraint(equalTo: trailingElement.leadingAnchor,
                                                                           constant: -m.elementSpacing)
        identityTrailingToEdge = identityElement.trailingAnchor.constraint(equalTo: contentView.trailingAnchor,
                                                                           constant: -m.sideMargin)
        // As short as the content allows: 44 + 8 above and below at the default text size.
        let hug = contentView.heightAnchor.constraint(equalToConstant: m.headerHeight)
        hug.priority = .fittingSizeLevel
        let titleEnd = titleStack.trailingAnchor.constraint(lessThanOrEqualTo: identityElement.trailingAnchor,
                                                            constant: -m.identityTrailingInset)
        elementConstraints = [
            contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: m.headerHeight),
            hug,

            backElement.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: m.sideMargin),
            backElement.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            backElement.widthAnchor.constraint(equalToConstant: m.backDiameter),
            backElement.heightAnchor.constraint(equalToConstant: m.backDiameter),
            backButton.leadingAnchor.constraint(equalTo: backElement.leadingAnchor),
            backButton.trailingAnchor.constraint(equalTo: backElement.trailingAnchor),
            backButton.topAnchor.constraint(equalTo: backElement.topAnchor),
            backButton.bottomAnchor.constraint(equalTo: backElement.bottomAnchor),

            // The identity pill takes the remaining width and grows with its text, never clips.
            identityElement.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            identityElement.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor, constant: m.verticalPadding),
            identityElement.heightAnchor.constraint(greaterThanOrEqualToConstant: m.elementHeight),
            avatarContainer.leadingAnchor.constraint(equalTo: identityElement.leadingAnchor,
                                                     constant: m.identityLeadingInset),
            avatarContainer.centerYAnchor.constraint(equalTo: identityElement.centerYAnchor),
            avatarContainer.topAnchor.constraint(greaterThanOrEqualTo: identityElement.topAnchor,
                                                 constant: m.identityVerticalInset),
            titleStack.leadingAnchor.constraint(equalTo: avatarContainer.trailingAnchor, constant: m.avatarToText),
            titleEnd,
            titleStack.centerYAnchor.constraint(equalTo: identityElement.centerYAnchor),
            titleStack.topAnchor.constraint(greaterThanOrEqualTo: identityElement.topAnchor,
                                            constant: m.identityVerticalInset),

            // The trailing pill is as wide as its buttons and never shrinks.
            trailingElement.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -m.sideMargin),
            trailingElement.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            trailingStack.leadingAnchor.constraint(equalTo: trailingElement.leadingAnchor),
            trailingStack.trailingAnchor.constraint(equalTo: trailingElement.trailingAnchor),
            trailingStack.topAnchor.constraint(equalTo: trailingElement.topAnchor),
            trailingStack.bottomAnchor.constraint(equalTo: trailingElement.bottomAnchor),
            trailingStack.heightAnchor.constraint(greaterThanOrEqualToConstant: m.elementHeight),
        ]
    }

    /// Activates the row layout's constraints or the three elements', and sizes the parts that
    /// differ between them.
    private func applyLayoutMode() {
        let row = usesRowLayout
        NSLayoutConstraint.deactivate(row ? elementConstraints : rowConstraints)
        NSLayoutConstraint.deactivate([avatarLeadingToBack, avatarLeadingToEdge, identityLeadingToBack,
                                       identityLeadingToEdge, identityTrailingToPill, identityTrailingToEdge])
        NSLayoutConstraint.activate(row ? rowConstraints : elementConstraints)
        chromeView.isHidden = !row
        titleStack.spacing = Metrics.titleToSubtitle
        trailingStack.spacing = row ? Metrics.Row.trailingSpacing : 0
        auxiliaryContainer.spacing = row ? Metrics.Row.aiButtonSpacing : 0
        aiStack.spacing = row ? Metrics.Row.aiButtonSpacing : 0
        for b in buttonSizes {
            let side = row ? (b.button === menuButton ? Metrics.Row.menuButtonSize : Metrics.Row.aiButtonSize)
                           : Metrics.trailingButtonWidth
            b.width.constant = side
            b.height.constant = row ? side : Metrics.elementHeight
        }
        // Row: v5's whole 48pt leading column is the tap target — 16 · glyph · 12. Element:
        // the circle is the button.
        backButton.contentEdgeInsetsCompat = row
            ? UIEdgeInsets(top: 0, left: Metrics.Row.edgeInset, bottom: 0, right: Metrics.Row.backToAvatar) : .zero
        backButton.contentHorizontalAlignment = row ? .leading : .center
        if !row {
            // The pill's call buttons are on its 44pt grid; the row keeps the buttons' own style
            // (the call log details screen boxes them, WS-07 CLD-3).
            callButtons.style.voiceCallButtonStyle.iconSize = Metrics.trailingGlyphPointSize
            callButtons.style.videoCallButtonStyle.iconSize = Metrics.trailingGlyphPointSize
            let padding = (Metrics.trailingButtonWidth - Metrics.trailingGlyphPointSize) / 2
            callButtons.style.voiceCallButtonStyle.buttonPadding = padding
            callButtons.style.videoCallButtonStyle.buttonPadding = padding
        } else {
            for b in [callButtons.style.voiceCallButtonStyle, callButtons.style.videoCallButtonStyle] {
                b.iconSize = 0
                b.buttonPadding = 0
            }
        }
    }

    /// Which elements show, and the identity pill's ends: beside the back circle and the trailing
    /// pill when they show, at the margins when they don't.
    private func updateElements() {
        guard !usesRowLayout, identityLeadingToBack != nil else {
            [backElement, identityElement, trailingElement].forEach { $0.isHidden = true }
            return
        }
        let back = !hideBackButton
        let trailing = trailingHasContent
        backElement.isHidden = !back
        identityElement.isHidden = false
        trailingElement.isHidden = !trailing
        identityLeadingToBack.isActive = back
        identityLeadingToEdge.isActive = !back
        identityTrailingToPill.isActive = trailing
        identityTrailingToEdge.isActive = !trailing
    }

    /// Whether anything in the trailing pill shows; with nothing, the pill is not drawn.
    private var trailingHasContent: Bool {
        auxiliaryViewSlot != nil || trailViewSlot != nil || !menuButton.isHidden
            || !callButtons.isHidden || !aiStack.isHidden
    }

    /// The elements drawn, leading to trailing. For tests.
    var visibleElements: [Element] {
        // The row has no elements, and a list item view replaces the content they are part of.
        guard !usesRowLayout, !contentView.isHidden else { return [] }
        return [(Element.back, backElement), (.identity, identityElement), (.trailing, trailingElement)]
            .filter { !$0.1.isHidden }.map(\.0)
    }

    /// One element's surface. For tests.
    func elementView(_ element: Element) -> MessageHeaderElementView {
        switch element {
        case .back: backElement
        case .identity: identityElement
        case .trailing: trailingElement
        }
    }

    // MARK: - Style (override point)

    /// **Override point** — applies the style. v5 `setupStyle()`. Every property
    /// is applied, as the View toolkit's `applyStyle` does (`:170-210`).
    @objc open func setupStyle() {
        let s = style, t = theme

        installChrome()
        applyElementStyle()
        if usesRowLayout {
            // The row is one bar: stroke and radius are the bar's, as the View toolkit's are.
            layer.borderWidth = s.borderWidth
            layer.borderColor = s.borderColor?.cgColor
            layer.cornerRadius = max(0, s.cornerRadius)
        } else {
            layer.borderWidth = 0
            layer.borderColor = nil
            layer.cornerRadius = 0
        }

        titleLabel.font = s.titleTextFont ?? t.heading4Bold              // v5 Heading4.bold
        titleLabel.textColor = s.titleTextColor ?? t.textPrimary
        subtitleLabel.font = s.subtitleTextFont ?? t.caption1Regular     // v5 Caption1.regular
        subtitleLabel.textColor = s.subtitleTextColor ?? t.textSecondary
        typingLabel.font = s.typingIndicatorTextFont ?? t.caption1Regular
        typingLabel.textColor = s.typingIndicatorTextColor ?? t.textHighlight

        let glyphSize = usesRowLayout ? Metrics.Row.glyphPointSize : Metrics.trailingGlyphPointSize
        backButton.setImage(s.backIcon ?? Self.glyph("chevron.backward", size: Metrics.backGlyphPointSize,
                                                     weight: .semibold), for: .normal)
        backButton.tintColor = s.backIconTint ?? t.iconTintPrimary
        menuButton.setImage(s.menuIcon ?? Self.glyph("ellipsis", size: glyphSize), for: .normal)
        menuButton.tintColor = s.menuIconTint ?? t.iconTintPrimary
        newChatButton.setImage(s.newChatIcon ?? Self.glyph("square.and.pencil", size: glyphSize), for: .normal)
        newChatButton.tintColor = s.newChatIconTint ?? t.iconTintPrimary
        chatHistoryButton.setImage(s.chatHistoryIcon ?? Self.glyph("clock.arrow.circlepath", size: glyphSize), for: .normal)
        chatHistoryButton.tintColor = s.chatHistoryIconTint ?? t.iconTintPrimary
        // The View toolkit applies the header's four call-icon properties to its call
        // buttons (`:200-203`).
        let buttons = callButtons.style
        buttons.voiceCallButtonStyle.icon = s.voiceCallIcon
        buttons.voiceCallButtonStyle.iconTint = s.voiceCallIconTint
        buttons.videoCallButtonStyle.icon = s.videoCallIcon
        buttons.videoCallButtonStyle.iconTint = s.videoCallIconTint
        callButtons.theme = t
        callButtons.style = buttons
        // The View toolkit's `0 = 8pt` gap cannot say "none"; the pill's buttons touch.
        if !usesRowLayout { callButtons.spacing = 0 }

        let a = s.avatarStyle
        // `size` above zero sizes the avatar (v5's `AvatarStyle` has none; the call log details
        // screen sets v5's 60 there); unset, 32 in the identity pill and v5's 40 in the row.
        let avatarSize = a.size > 0 ? a.size : (usesRowLayout ? Metrics.Row.avatarSize : Metrics.avatarSize)
        avatarWidth.constant = avatarSize
        avatarHeight.constant = avatarSize
        avatarContainer.layer.cornerRadius = avatarSize / 2
        // v5's header takes the default `AvatarStyle` (`CometChatMessageHeader.swift:155-158`), for
        // a user and a group alike; Android's header reads `cometchatAvatarStyle` too.
        avatarLabel.backgroundColor = a.backgroundColor ?? t.avatarFallbackBackground
        avatarLabel.textColor = a.textColor ?? t.avatarFallbackText
        // The initials keep v5's 1:2 ratio to the disc: heading2 (20pt) in the row's 40pt avatar,
        // heading4 (16pt) in the identity pill's 32pt one.
        avatarLabel.font = a.textFont ?? (usesRowLayout ? t.heading2Bold : t.heading4Bold)

        let b = s.statusIndicatorStyle
        groupBadge.layer.cornerRadius = Metrics.badgeSize / 2
        groupBadge.layer.borderWidth = b.borderWidth >= 0 ? b.borderWidth : Metrics.badgeRing
        groupBadge.layer.borderColor = (b.borderColor ?? t.background1).cgColor
        groupBadgeGlyph.tintColor = t.background1
        configureGroupStatusIndicatorStyling()
    }

    /// The bar's background: Liquid Glass where Core's one rule says so, v5's
    /// opaque `background1` everywhere else (plan D3).
    /// Overrides the theme's render path for this header's background. Not public: the call
    /// log details screen sets `.fallback`, where the header is page content rather than the
    /// screen's bar (WS-07 CLD-14). `nil`, the theme's.
    var chromeRenderPath: RenderPath? { didSet { installChrome(); applyElementStyle() } }

    private func installChrome() {
        let material = GlassRendering.isMaterial(renderPath: chromeRenderPath ?? theme.renderPath,
                                                 reduceTransparency: UIAccessibility.isReduceTransparencyEnabled)
        glassView?.removeFromSuperview()
        glassView = nil
        if usesRowLayout, material, #available(iOS 26.0, *) {
            chromeView.backgroundColor = .clear
            let glass = UIVisualEffectView(effect: UIGlassEffect())
            glass.translatesAutoresizingMaskIntoConstraints = false
            chromeView.addSubview(glass)
            NSLayoutConstraint.activate([
                glass.leadingAnchor.constraint(equalTo: chromeView.leadingAnchor),
                glass.trailingAnchor.constraint(equalTo: chromeView.trailingAnchor),
                glass.topAnchor.constraint(equalTo: chromeView.topAnchor),
                glass.bottomAnchor.constraint(equalTo: chromeView.bottomAnchor),
            ])
            glassView = glass
        } else {
            chromeView.backgroundColor = style.backgroundColor ?? theme.background1
        }
    }

    /// Whether the header's surface is Liquid Glass right now — the row's bar, or the elements.
    /// For tests.
    var chromeIsMaterial: Bool { usesRowLayout ? glassView != nil : identityElement.isMaterial }

    /// Each element's surface (ENG-57382 §4): `backgroundColor` fills it and replaces the glass;
    /// unset, glass where Core's one rule says so and `background1` elsewhere. The opaque surface
    /// has a hairline `strokeLight` edge until `borderWidth` is set: then that width, `0` none. A negative
    /// `cornerRadius` is fully round.
    private func applyElementStyle() {
        let s = style, t = theme
        let material = s.backgroundColor == nil
            && GlassRendering.isMaterial(renderPath: chromeRenderPath ?? t.renderPath,
                                         reduceTransparency: UIAccessibility.isReduceTransparencyEnabled)
        let scale = traitCollection.displayScale > 0 ? traitCollection.displayScale : 1
        let width = s.isBorderWidthSet ? max(0, s.borderWidth) : (material ? 0 : 1 / scale)
        let radius: CGFloat? = s.cornerRadius < 0 ? nil : s.cornerRadius
        for element in [backElement, identityElement, trailingElement] {
            // A `CGColor` does not follow the appearance, so the outline is resolved for this
            // header's traits; `setupStyle` runs again when they change.
            element.apply(material: material, fill: s.backgroundColor ?? t.background1,
                          strokeColor: (s.borderColor ?? t.strokeLight).resolvedColor(with: traitCollection),
                          strokeWidth: width, cornerRadius: radius)
        }
    }

    /// The bar's background reaches under the status bar when the header sits at
    /// the top of the window; its content does not (plan D2).
    open override func layoutSubviews() {
        super.layoutSubviews()
        guard usesRowLayout, let window else { return }
        let y = convert(bounds.origin, to: window).y
        let reach = y <= window.safeAreaInsets.top + 0.5 ? y : 0
        if chromeTop?.constant != -reach { chromeTop?.constant = -reach }
    }

    open override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle {
            setupStyle()
        }
    }

    private static func glyph(_ name: String, size: CGFloat, weight: UIImage.SymbolWeight = .regular) -> UIImage? {
        UIImage(systemName: name, withConfiguration: UIImage.SymbolConfiguration(pointSize: size, weight: weight))
    }

    // MARK: - Render

    /// The store's state, rendered. Every region is set from values Core resolved,
    /// so an override changes presentation, never what is shown.
    func render() {
        backButton.isHidden = hideBackButton
        if usesRowLayout {
            avatarLeadingToBack.isActive = !hideBackButton
            avatarLeadingToEdge.isActive = hideBackButton
        }
        updateCallButtonsVisibility()
        applyMenuVisibility()
        newChatButton.isHidden = _hideNewChatButton
        chatHistoryButton.isHidden = _hideChatHistoryButton
        aiStack.isHidden = _hideNewChatButton && _hideChatHistoryButton
        callButtons.isHidden = auxiliaryViewSlot != nil || callButtons.isHidden
        aiStack.isHidden = auxiliaryViewSlot != nil || aiStack.isHidden
        updateElements()

        guard let state = store?.state else { return }
        switch state.subject {
        case .user:
            if let raw = store?.sdkUser ?? user { configure(user: raw) } else { configureTitle(state); applySubtitle(state) }
        case .group:
            if let raw = store?.sdkGroup ?? group { configure(group: raw) } else {
                configureTitle(state); configureGroupStatusIndicatorStyling(); applySubtitle(state)
            }
        }
    }

    /// **Override point** — renders a user subject. v5 `configure(user:)`.
    @objc open func configure(user: CometChatSDK.User) {
        guard let state = store?.state else { return }
        configureTitle(state)
        groupBadge.isHidden = true
        if subtitleViewSlot == nil { updateUserStatus(store?.state.user?.isOnline ?? false) }
    }

    /// **Override point** — renders a group subject. v5 `configure(group:)`.
    @objc open func configure(group: CometChatSDK.Group) {
        guard let state = store?.state else { return }
        configureTitle(state)
        configureGroupStatusIndicatorStyling()
        if subtitleViewSlot == nil { configureGroupSubtitleStyling() }
    }

    /// **Override point** — the member-count line (or the typing line over it).
    /// v5 `configureGroupSubtitleStyling()`.
    @objc open func configureGroupSubtitleStyling() {
        guard let state = store?.state else { return }
        applySubtitle(state)
    }

    /// **Override point** — the private / password badge. v5
    /// `configureGroupStatusIndicatorStyling()`.
    @objc open func configureGroupStatusIndicatorStyling() {
        guard let g = store?.state.group, !hideGroupStatus, g.type != .public else {
            groupBadge.isHidden = true
            return
        }
        let b = style.statusIndicatorStyle
        groupBadge.isHidden = false
        if g.type == .private {
            groupBadge.backgroundColor = b.privateGroupColor ?? theme.success
            groupBadgeGlyph.image = b.privateGroupIcon ?? UIImage(systemName: "shield.fill")
        } else {
            groupBadge.backgroundColor = b.protectedGroupColor ?? theme.warning
            groupBadgeGlyph.image = b.protectedGroupIcon ?? UIImage(systemName: "lock.fill")
        }
    }

    /// **Override point** — the presence / last-seen line, with v5's signature
    /// (`updateUserStatus(_ isOnline: Bool)`, `CometChatMessageHeader.swift:657` on
    /// master-v5).
    @objc open func updateUserStatus(_ isOnline: Bool) {
        guard let state = store?.state else { return }
        applySubtitle(state)
    }

    private func configureTitle(_ state: MessageHeaderState) {
        let name = state.user?.name ?? state.group?.name ?? ""
        titleLabel.text = name
        avatarLabel.text = Self.initials(for: name)
        loadAvatar(state.user?.avatarURL ?? state.group?.avatarURL)
    }

    /// One line, decided by Core: typing first, then agent, blocked, hidden,
    /// online, last seen (the View toolkit's ladder), offline; a group's count.
    private func applySubtitle(_ state: MessageHeaderState) {
        let resolved = HeaderSubtitleResolver.resolve(state, hideUserStatus: _hideUserStatus)
        let formatter = lastSeenTextFormatter.flatMap { f -> ((ChatUser) -> String)? in
            guard let raw = user else { return nil }
            return { _ in f(raw) }
        }
        let text = MessageHeaderText.subtitle(resolved, state: state, ladder: .viewToolkit,
                                              formatter: dateTimeFormatter,
                                              lastSeenTextFormatter: formatter)
        if hidesSubtitle {
            subtitleLabel.isHidden = true
            typingLabel.isHidden = true
        } else if case .typing = resolved {
            subtitleLabel.isHidden = true
            typingLabel.isHidden = false
            typingLabel.text = text
        } else {
            typingLabel.isHidden = true
            subtitleLabel.isHidden = text == nil
            subtitleLabel.text = text
        }
        titleStack.accessibilityLabel = accessibilityName(state)
        titleStack.accessibilityValue = hidesSubtitle ? nil : text
    }

    private func accessibilityName(_ state: MessageHeaderState) -> String {
        let name = state.user?.name ?? state.group?.name ?? ""
        guard let g = state.group, !hideGroupStatus else { return name }
        switch g.type {
        case .private:  return "\(name), \(CometChatStrings.privateGroup)"
        case .password: return "\(name), \(CometChatStrings.passwordGroup)"
        case .public:   return name
        }
    }

    /// The View toolkit's `updateCallButtonsVisibility` (`:340-351`), plus
    /// deviation 1: something must be able to show the call.
    private func updateCallButtonsVisibility() {
        let calling = CallingAvailability.isCallingEnabled
        let hostVoice = onVoiceCallClick != nil || delegate?.onVoiceCallClick != nil
        let hostVideo = onVideoCallClick != nil || delegate?.onVideoCallClick != nil
        let canShow = CallingAvailability.isCallScreenAvailable || hostVoice || hostVideo
        let showVideo = !_hideVideoCallButton && calling && canShow
        let showVoice = !_hideVoiceCallButton && calling && canShow
        // The View toolkit hands its click callbacks to the buttons (`:236-240`); a
        // delegate method counts as one.
        callButtons.onVoiceCallClick = hostVoice ? { [weak self] _, _ in self?.voiceTapped() } : nil
        callButtons.onVideoCallClick = hostVideo ? { [weak self] _, _ in self?.videoTapped() } : nil
        callButtons.hideVoiceCallButton = !showVoice
        callButtons.hideVideoCallButton = !showVideo
        callButtons.isHidden = !((showVideo || showVoice) && (user != nil || group != nil))
    }

    /// Visible call buttons, for tests.
    var visibleCallButtons: (voice: Bool, video: Bool) {
        (!callButtons.isHidden && !callButtons.voice.isHidden, !callButtons.isHidden && !callButtons.video.isHidden)
    }

    // MARK: - Menu

    /// The View toolkit's `showPopupMenu` (`:548-570`): the Pinned Messages entry
    /// first, and only when pinning is on; then the options.
    private func menuItems() -> [UIMenuElement] {
        var items: [UIMenuElement] = []
        if showPinnedMessagesOption, CometChat.isPinMessageEnabled() {
            items.append(UIAction(title: CometChatStrings.pinnedMessages,
                                  image: UIImage(systemName: "pin")) { [weak self] _ in
                self?.onPinnedMessagesClick?()
                self?.delegate?.onPinnedMessagesClick?()
            })
        }
        return items + options
    }

    // MARK: - Actions

    @objc private func backTapped() {
        onBack?()
        delegate?.onBack?()
    }

    private func voiceTapped() {
        onVoiceCallClick?(store?.sdkUser, store?.sdkGroup)
        delegate?.onVoiceCallClick?(user: store?.sdkUser, group: store?.sdkGroup)
    }

    private func videoTapped() {
        onVideoCallClick?(store?.sdkUser, store?.sdkGroup)
        delegate?.onVideoCallClick?(user: store?.sdkUser, group: store?.sdkGroup)
    }

    @objc private func newChatTapped() {
        guard let user = store?.sdkUser ?? user else { return }
        onAiNewChatClicked?(user)
        delegate?.onNewChatClick?(user: user)
    }

    @objc private func chatHistoryTapped() {
        guard let user = store?.sdkUser ?? user else { return }
        onAiChatHistoryClicked?(user)
        delegate?.onChatHistoryClick?(user: user)
    }

    // MARK: - Avatar

    /// Loads through Core's shared cache. **Override point** for Kingfisher/Nuke.
    @objc open func loadAvatar(_ url: URL?) {
        guard url != loadedAvatarURL else { return }
        loadedAvatarURL = url
        imageTask?.cancel()
        avatarImageView.isHidden = true
        avatarImageView.image = nil
        guard let url else { return }
        imageTask = Task { [weak self] in
            let image = await CometChatImageLoader.shared.image(for: url)
            guard !Task.isCancelled, let self, let image else { return }
            self.avatarImageView.image = image
            self.avatarImageView.isHidden = false
        }
    }

    /// Same rule as the SwiftUI avatar, so a name renders identically in both.
    static func initials(for title: String) -> String {
        let letters = title.split(separator: " ").prefix(2).compactMap { word in
            word.first(where: \.isLetter)
        }
        return letters.isEmpty ? "#" : String(letters).uppercased()
    }
}

// MARK: - Supporting views

/// A button whose tap target is at least 44 × 44 while what it draws keeps its
/// size and place (plan D10).
@MainActor
final class HitAreaButton: UIButton {
    var contentEdgeInsetsCompat: UIEdgeInsets = .zero {
        didSet {
            var c = configuration ?? .plain()
            c.contentInsets = NSDirectionalEdgeInsets(top: contentEdgeInsetsCompat.top,
                                                      leading: contentEdgeInsetsCompat.left,
                                                      bottom: contentEdgeInsetsCompat.bottom,
                                                      trailing: contentEdgeInsetsCompat.right)
            configuration = c
        }
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        let dx = min(0, (bounds.width - 44) / 2), dy = min(0, (bounds.height - 44) / 2)
        return bounds.insetBy(dx: dx, dy: dy).contains(point)
    }
}

/// One header element's surface — the back circle, the identity pill or the trailing pill:
/// Liquid Glass, or a solid fill; an outline; fully round unless given a radius. The SwiftUI
/// header's `MessageHeaderElementBackground`, in UIKit.
@MainActor
final class MessageHeaderElementView: UIView {
    private(set) var glassView: UIVisualEffectView?
    /// `nil` is fully round — a circle or a capsule.
    private(set) var cornerRadius: CGFloat?

    /// Whether this element is Liquid Glass right now.
    var isMaterial: Bool { glassView != nil }

    /// The radius drawn: never more than half the shorter side.
    var resolvedCornerRadius: CGFloat {
        let round = max(0, min(bounds.width, bounds.height) / 2)
        return min(cornerRadius ?? round, round)
    }

    func apply(material: Bool, fill: UIColor, strokeColor: UIColor, strokeWidth: CGFloat, cornerRadius: CGFloat?) {
        self.cornerRadius = cornerRadius
        glassView?.removeFromSuperview()
        glassView = nil
        if material, #available(iOS 26.0, *) {
            backgroundColor = .clear
            // The shape is the glass's own, not a clip: glass draws its rim just outside its
            // bounds, and `masksToBounds` would cut it off (as `SearchChipCell` notes).
            let glass = UIVisualEffectView(effect: UIGlassEffect())
            glass.isUserInteractionEnabled = false
            glass.frame = bounds
            glass.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            insertSubview(glass, at: 0)
            glassView = glass
        } else {
            backgroundColor = fill
        }
        layer.borderColor = strokeColor.cgColor
        layer.borderWidth = strokeWidth
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let radius = resolvedCornerRadius
        layer.cornerRadius = radius
        if #available(iOS 26.0, *), let glassView {
            glassView.cornerConfiguration = .corners(radius: .fixed(radius))
        }
    }
}
