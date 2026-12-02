import UIKit
import CometChatSDK
import CometChatCore

/// **The outgoing-call screen, natively in UIKit** — v5's `CometChatOutgoingCall`, over Core's
/// `OutgoingCallStore`: the coordinator's when it is ringing this call, otherwise one registered
/// through `CallCoordinator.showOutgoing(_:)` — so the ring timer, the withdrawal and the answer
/// are the coordinator's, whichever screen shows them.
///
/// ```swift
/// let ringing = CometChatOutgoingCall().set(call: call)
/// ringing.modalPresentationStyle = .fullScreen
/// present(ringing, animated: true)
/// ```
///
/// * **The end button** cancels the call; `set(onCancelClick:)` replaces that entirely (ledger
///   CA34) — the call keeps ringing until you end it. `set(cancelView:)` is still the end button.
///   It is live only while the callee rings (CA58).
/// * **When the callee answers**, this screen becomes the call: `CometChatOngoingCall` is
///   embedded as a child, in place — not a second modal (CA56).
/// * **When it is over** — cancelled, rejected, unanswered, failed, or the call it became has
///   ended — `set(onBack:)`'s closure runs; with none, the screen dismisses itself (CA57). A
///   screen that goes away while the call still rings withdraws it (CA32).
/// * **`set(user:)` alone** places a voice call to that user from this screen — the only case in
///   which `set(callSettingsBuilder:)` still applies (surface.md §6). With a call, the user only
///   names the callee, as on v5, and a settings builder is reported through `onError` (CA35).
///
/// No ring-back tone in this cut (plan D15): the two sound setters are kept for v5 source
/// compatibility, and do nothing.
@objc(CometChatOutgoingCall)
open class CometChatOutgoingCall: UIViewController {

    // MARK: - Style

    /// The default every new screen copies — v5's static default.
    @objc public static var style = OutgoingCallStyle()
    @objc public var style = CometChatOutgoingCall.style.copied() { didSet { if isViewLoaded { setupStyle() } } }
    /// v5's avatar style. Unset values follow the theme.
    @objc public static var avatarStyle = AvatarStyle()
    @objc public var avatarStyle = CometChatOutgoingCall.avatarStyle.makeCopy() {
        didSet { if isViewLoaded { render() } }
    }
    @objc public var theme = CometChatUIKitTheme.shared { didSet { if isViewLoaded { setupStyle(); render() } } }

    // MARK: - Views (v5's)

    /// The 150-pt box the avatar is centred in.
    @objc public let avatarTopView = UIView()
    @objc public let titleContainerView = UIView()
    @objc public let subtitleContainerView = UIView()
    @objc public let nameLabel = UILabel()
    /// The status line — "Calling…", "Ringing…", then how it ended.
    @objc public let callingLabel = UILabel()
    /// The 100-pt box the end button is centred in.
    @objc public let declineButtonView = UIView()
    @objc public let declineButton = UIButton(type: .custom)
    let avatar = CallAvatarView()
    /// The avatar's side: `avatarStyle.size`, else v5's 120 (OC-2).
    private lazy var avatarWidth = avatar.widthAnchor.constraint(equalToConstant: 120)
    private lazy var avatarHeight = avatar.heightAnchor.constraint(equalToConstant: 120)
    /// The call the end button was tapped for: a second tap does nothing (OC-1, KO:394-399).
    private var endTappedSession: String?
    /// The screen kept on while the call is placed and rings (OC-6).
    private let keepAwake = CallKeepAwake.Hold()
    private var isOnScreen = false
    /// Every view of the ringing screen, hidden once the call is embedded.
    private let ringingContent = UIView()

    // MARK: - Data (v5's)

    /// The placed call — `CallButtonsEvent.callInitiated`'s, or `onCallInitiated`'s.
    @objc public private(set) var call: Call?
    /// Names the callee; alone, the user to call.
    @objc public private(set) var user: CometChatSDK.User?

    /// The store this screen shows: given by a presenter, found, or registered.
    private(set) var ringing: OutgoingCallStore?
    /// The call this screen became when the callee answered (CA56).
    private(set) var answered: CometChatOngoingCall?
    private var callSettingsBuilder: Any?
    private var reportedSettings = false
    private var isFinished = false
    /// The screen loaded and took the call on.
    private var isConnected = false
    private var slotsApplied = false
    private var observation = 0
    private let claim = CallScreenClaimHolder()
    private var declineBottom: NSLayoutConstraint!

    private var onCancelClick: ((Call?, UIViewController?) -> Void)?
    private var onErrorHandler: ((NSError) -> Void)?
    private var onBackHandler: (() -> Void)?
    private var titleView: ((Call) -> UIView)?
    private var subtitleView: ((Call) -> UIView)?
    private var avatarView: ((Call) -> UIView)?
    private var cancelView: ((Call) -> UIView)?

    /// `CometChatCallPresenter`'s: the screen came down, so the next call can be shown.
    var onDismissed: (() -> Void)?
    /// Takes the screen down when it is done with and nobody else does. Replaced by tests: a
    /// test host has no window scene, so UIKit never finishes a dismissal there.
    lazy var closeScreen: () -> Void = { [weak self] in
        guard let self, self.presentingViewController != nil else { return }
        self.dismiss(animated: CallScreenPresentation.animated)
    }
    /// The coordinator the call rings through — `CallCoordinator.shared` unless a test injects one.
    var callCoordinator: CallCoordinator?
    var coordinator: CallCoordinator { callCoordinator ?? .shared }

    /// The end button's circle — v5's 54 pt (V5OC:65-66) — and its glyph's point size: an
    /// unconfigured symbol on a `UIButton` draws at its natural 17 pt.
    static let declineButtonDiameter: CGFloat = 54
    static let declineGlyphPointSize: CGFloat = 17

    // MARK: - Init

    /// Also `init()`, inherited: set the call with `set(call:)` before showing the screen.
    public override init(nibName: String?, bundle: Bundle?) {
        super.init(nibName: nibName, bundle: bundle)
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    /// A screen for the coordinator's ringing call — the call buttons', the call log's call-back
    /// (which has no `Call` until it is placed), the presenter's.
    convenience init(ringing: OutgoingCallStore, coordinator: CallCoordinator) {
        self.init(nibName: nil, bundle: nil)
        self.ringing = ringing
        self.callCoordinator = coordinator
        self.call = ringing.call
    }

    isolated deinit {
        // Gone while it still rings, without ever disappearing: the callee must not ring for
        // nobody. Only a screen that took the call on: one never shown leaves it alone.
        if isConnected, let ringing, ringing.canCancel, answered == nil { withdraw(ringing) }
    }

    // MARK: - Lifecycle

    open override func viewDidLoad() {
        super.viewDidLoad()
        buildUI()
        setupStyle()
        connect()
        registerForTraitChanges([UITraitVerticalSizeClass.self]) { (self: CometChatOutgoingCall, _: UITraitCollection) in
            self.updateDeclineButtonBottom()
        }
    }

    open override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        claim.hold(ringing?.state.sessionID, on: coordinator)
        isOnScreen = true
        render()
    }

    open override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        claim.hold(nil, on: coordinator)
        isOnScreen = false
        keepAwake.set(false, handingOff: answered != nil || ringing?.state.isAnswered == true)
        let leaving = isBeingDismissed || isMovingFromParent || navigationController?.isBeingDismissed == true
        guard leaving else { return }
        // Gone while it still rings: the callee must not ring for nobody (CA32).
        if let ringing, ringing.canCancel { withdraw(ringing) }
        onDismissed?()
    }

    /// **Override point** (v5's): the name 80 below the safe area, the status line 5 under it, a
    /// 120-pt avatar centred in a 150-pt box 40 lower, and a 54-pt round end button centred in a
    /// 100-pt box 80 above the screen's bottom — 10 in a compact height (V5OC:150-210).
    @objc open func buildUI() {
        nameLabel.textAlignment = .center
        nameLabel.numberOfLines = 2
        // Two lines, then smaller rather than cut: a long name at AX5 still reads whole.
        nameLabel.adjustsFontSizeToFitWidth = true
        nameLabel.minimumScaleFactor = 0.5
        nameLabel.adjustsFontForContentSizeCategory = true
        nameLabel.accessibilityTraits = .header
        nameLabel.accessibilityIdentifier = "cometchat.outgoingCall.title"
        callingLabel.textAlignment = .center
        callingLabel.numberOfLines = 0
        callingLabel.adjustsFontForContentSizeCategory = true
        callingLabel.accessibilityIdentifier = "cometchat.outgoingCall.status"
        declineButton.accessibilityLabel = CometChatStrings.a11yEndCall
        declineButton.accessibilityIdentifier = "cometchat.outgoingCall.end"
        declineButton.addTarget(self, action: #selector(onDeclineButtonTapped), for: .touchUpInside)
        declineButton.clipsToBounds = true
        view.accessibilityIdentifier = "cometchat.outgoingCall"

        let all: [UIView] = [ringingContent, titleContainerView, subtitleContainerView, nameLabel, callingLabel,
                             avatarTopView, avatar, declineButtonView, declineButton]
        all.forEach { $0.translatesAutoresizingMaskIntoConstraints = false }
        view.addSubview(ringingContent)
        [titleContainerView, subtitleContainerView, avatarTopView, declineButtonView].forEach(ringingContent.addSubview)
        titleContainerView.addSubview(nameLabel)
        subtitleContainerView.addSubview(callingLabel)
        avatarTopView.addSubview(avatar)
        declineButtonView.addSubview(declineButton)

        declineBottom = declineButtonView.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -80)
        NSLayoutConstraint.activate([
            ringingContent.topAnchor.constraint(equalTo: view.topAnchor),
            ringingContent.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            ringingContent.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            ringingContent.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            titleContainerView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 80),
            titleContainerView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            titleContainerView.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 16),
            nameLabel.topAnchor.constraint(equalTo: titleContainerView.topAnchor),
            nameLabel.bottomAnchor.constraint(equalTo: titleContainerView.bottomAnchor),
            nameLabel.leadingAnchor.constraint(equalTo: titleContainerView.leadingAnchor),
            nameLabel.trailingAnchor.constraint(equalTo: titleContainerView.trailingAnchor),

            subtitleContainerView.topAnchor.constraint(equalTo: titleContainerView.bottomAnchor, constant: 5),
            subtitleContainerView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            subtitleContainerView.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 16),
            callingLabel.topAnchor.constraint(equalTo: subtitleContainerView.topAnchor),
            callingLabel.bottomAnchor.constraint(equalTo: subtitleContainerView.bottomAnchor),
            callingLabel.leadingAnchor.constraint(equalTo: subtitleContainerView.leadingAnchor),
            callingLabel.trailingAnchor.constraint(equalTo: subtitleContainerView.trailingAnchor),

            avatarTopView.topAnchor.constraint(equalTo: subtitleContainerView.bottomAnchor, constant: 40),
            avatarTopView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            avatarTopView.widthAnchor.constraint(equalToConstant: 150),
            avatarTopView.heightAnchor.constraint(equalToConstant: 150),
            avatar.centerXAnchor.constraint(equalTo: avatarTopView.centerXAnchor),
            avatar.centerYAnchor.constraint(equalTo: avatarTopView.centerYAnchor),
            avatarWidth,
            avatarHeight,

            declineButtonView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            declineButtonView.widthAnchor.constraint(equalToConstant: 100),
            declineButtonView.heightAnchor.constraint(equalToConstant: 100),
            declineBottom,
            declineButton.centerXAnchor.constraint(equalTo: declineButtonView.centerXAnchor),
            declineButton.centerYAnchor.constraint(equalTo: declineButtonView.centerYAnchor),
            declineButton.widthAnchor.constraint(equalToConstant: Self.declineButtonDiameter),
            declineButton.heightAnchor.constraint(equalToConstant: Self.declineButtonDiameter),
        ])
        updateDeclineButtonBottom()
    }

    /// v5's smaller bottom padding in a compact height.
    private func updateDeclineButtonBottom() {
        declineBottom?.constant = traitCollection.verticalSizeClass == .compact ? -10 : -80
    }

    /// **Override point** (v5's): applies the style. No bar, no glass — a call screen is not list
    /// chrome.
    @objc open func setupStyle() {
        view.backgroundColor = style.backgroundColor ?? theme.background3                // V5OCS:11
        view.layer.cornerRadius = style.cornerRadius
        view.layer.borderWidth = style.borderWidth
        view.layer.borderColor = (style.borderColor ?? .clear).cgColor
        view.clipsToBounds = style.cornerRadius > 0
        nameLabel.textColor = style.nameTextColor ?? theme.textPrimary                    // V5OCS:15
        nameLabel.font = style.nameTextFont ?? theme.heading1Bold                         // V5OCS:16
        callingLabel.textColor = style.callTextColor ?? theme.textSecondary               // V5OCS:17
        callingLabel.font = style.callTextFont ?? theme.bodyRegular                       // V5OCS:18
        let glyph = style.declineButtonIcon
            ?? UIImage(systemName: "phone.down.fill",
                       withConfiguration: UIImage.SymbolConfiguration(pointSize: Self.declineGlyphPointSize))
        declineButton.setImage(glyph?.withRenderingMode(.alwaysTemplate), for: .normal)
        declineButton.tintColor = style.declineButtonIconTint ?? theme.white              // V5OCS:20
        declineButton.backgroundColor = style.declineButtonBackgroundColor ?? theme.error // V5OCS:19
        declineButton.layer.cornerRadius = style.declineButtonCornerRadius >= 0
            ? style.declineButtonCornerRadius : Self.declineButtonDiameter / 2
        declineButton.layer.borderWidth = style.declineButtonBorderWidth
        declineButton.layer.borderColor = (style.declineButtonBorderColor ?? .clear).cgColor
    }

    // MARK: - The call

    /// Finds the store, or registers one through the coordinator, and wires `onError`.
    private func connect() {
        let coordinator = self.coordinator
        let store: RingingSource
        if let ringing {
            store = .found(ringing)
        } else if let call {
            if let outgoing = coordinator.outgoing, outgoing.state.sessionID == call.sessionID {
                store = .found(outgoing)
            } else {
                store = .found(coordinator.showOutgoing(call))
            }
        } else if let user {
            // This screen places the call itself, so its settings still apply (surface §6).
            store = .placed(coordinator.placeCall(to: user, kind: .voice, settings: callSettingsBuilder))
        } else {
            report(.missingCallSession)
            render()
            return
        }
        if case .found = store, callSettingsBuilder != nil, !reportedSettings {
            reportedSettings = true
            report(.callSettingsTooLate)
        }
        let ringing = store.value
        self.ringing = ringing
        isConnected = true
        if onErrorHandler != nil { ringing.onError = { [weak self] in self?.report($0) } }
        if viewIfLoaded?.window != nil { claim.hold(ringing.state.sessionID, on: coordinator) }
        observe(ringing)
    }

    /// Where the ringing store came from: a placed call's is found or registered; a call this
    /// screen places itself still takes its settings.
    private enum RingingSource {
        case found(OutgoingCallStore), placed(OutgoingCallStore)
        var value: OutgoingCallStore {
            switch self { case .found(let s), .placed(let s): s }
        }
    }

    /// Bridges `@Observable` into UIKit — re-armed after every change, because
    /// `withObservationTracking` fires once.
    private func observe(_ store: OutgoingCallStore) {
        observation += 1
        let generation = observation
        // A call this screen places has its session id only once it is placed.
        if viewIfLoaded?.window != nil { claim.hold(store.state.sessionID, on: coordinator) }
        render()
        if case .joined(let sessionID) = store.state { accepted(store, sessionID: sessionID) }
        if store.shouldDismiss { over(store) }
        withObservationTracking {
            _ = store.state
            _ = store.shouldDismiss
        } onChange: { [weak self, weak store] in
            Task { @MainActor in
                guard let self, let store, self.observation == generation else { return }
                self.observe(store)
            }
        }
    }

    /// The name, the avatar, the status line from Core's mapper, and the end button — live only
    /// while the callee rings (CA58).
    private func render() {
        guard isViewLoaded else { return }
        let callee = ringing?.callee
        let name = user?.name ?? callee?.name ?? (call?.receiver as? CometChatSDK.User)?.name ?? ""
        nameLabel.text = name
        nameLabel.accessibilityValue = ringing?.kind == .video ? CometChatStrings.videoCallLabel
                                                               : CometChatStrings.voiceCallLabel
        let url = user?.avatar.flatMap(URL.init(string:)) ?? callee?.avatarURL
        avatar.configure(name: name, url: url,
                         background: avatarStyle.backgroundColor ?? theme.extendedPrimary500,
                         textColor: avatarStyle.textColor ?? theme.white,
                         font: avatarStyle.textFont ?? theme.heading2Bold)
        // The rest of v5's `avatar.style = avatarStyle` (V5OC:264): size, border, corners.
        let side = avatarStyle.size > 0 ? avatarStyle.size : 120
        avatarWidth.constant = side
        avatarHeight.constant = side
        avatar.cornerRadius = avatarStyle.cornerRadius
        avatar.layer.borderWidth = avatarStyle.borderWidth
        avatar.layer.borderColor = (avatarStyle.borderColor ?? .clear).cgColor
        let status: String?
        if let ringing { status = CallLogsText.outgoingStatus(ringing.statusText) } else {
            status = CometChatStrings.outgoingCallCalling
        }
        callingLabel.text = status
        callingLabel.isHidden = status == nil
        let live = (ringing?.canCancel ?? false) && endTappedSession != ringing?.state.sessionID
        declineButton.isEnabled = live
        declineButtonView.accessibilityTraits = live ? .button : [.button, .notEnabled]
        if !slotsApplied, let shown = ringing?.call ?? call { addCustomViews(shown) }
        keepAwake.set(isOnScreen && answered == nil && ringing?.state.keepsScreenOn == true,
                      handingOff: answered != nil || ringing?.state.isAnswered == true)
    }

    /// v5's slots, applied once there is a call to hand them. The cancel view stays the end
    /// button: a tap on it ends the call (CA34).
    private func addCustomViews(_ call: Call) {
        slotsApplied = true
        if let titleView = titleView?(call) { replace(nameLabel, in: titleContainerView, with: titleView) }
        if let subtitleView = subtitleView?(call) { replace(callingLabel, in: subtitleContainerView, with: subtitleView) }
        if let avatarView = avatarView?(call) { replace(avatar, in: avatarTopView, with: avatarView) }
        if let cancelView = cancelView?(call) {
            replace(declineButton, in: declineButtonView, with: cancelView)
            cancelView.isUserInteractionEnabled = false
            declineButtonView.isAccessibilityElement = true
            declineButtonView.accessibilityLabel = CometChatStrings.a11yEndCall
            declineButtonView.accessibilityIdentifier = "cometchat.outgoingCall.end"
            declineButtonView.addGestureRecognizer(
                UITapGestureRecognizer(target: self, action: #selector(onDeclineButtonTapped)))
        }
    }

    private func replace(_ existing: UIView, in container: UIView, with custom: UIView) {
        existing.isHidden = true
        custom.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(custom)
        NSLayoutConstraint.activate([
            custom.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            custom.centerYAnchor.constraint(equalTo: container.centerYAnchor),
            custom.widthAnchor.constraint(lessThanOrEqualTo: container.widthAnchor),
            custom.heightAnchor.constraint(lessThanOrEqualTo: container.heightAnchor),
        ])
        // A slot in a label's place gives the container its size.
        if existing is UILabel {
            NSLayoutConstraint.activate([
                custom.topAnchor.constraint(equalTo: container.topAnchor),
                custom.bottomAnchor.constraint(equalTo: container.bottomAnchor),
                custom.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                custom.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            ])
        }
    }

    /// The end button (v5's): `set(onCancelClick:)` instead of the cancel when set (CA34). Live
    /// only while the callee rings, so a second tap after a cancel does nothing (CA58), and only
    /// until its first tap for this call, so a host's handler runs once (OC-1, KO:394-399).
    @objc open func onDeclineButtonTapped() {
        guard let ringing, ringing.canCancel, endTappedSession != ringing.state.sessionID else { return }
        endTappedSession = ringing.state.sessionID
        render()
        if let onCancelClick {
            onCancelClick(ringing.call ?? call, self)
            return
        }
        ringing.cancel()
    }

    /// The callee answered: this screen becomes the call (CA56). The coordinator has joined its
    /// own store's call already; any other is joined here, through it.
    private func accepted(_ store: OutgoingCallStore, sessionID: String) {
        guard answered == nil else { return }
        let ongoing: OngoingCallStore
        if let current = coordinator.ongoing, current.call.sessionID == sessionID {
            ongoing = current
        } else {
            ongoing = coordinator.join(sessionID: sessionID, kind: store.kind, workflow: .defaultCalling,
                                       title: store.callee.name, avatarURL: store.callee.avatarURL)
        }
        let screen = CometChatOngoingCall(store: ongoing, call: store.call ?? call, coordinator: coordinator)
        screen.onEmbeddedCallEnded = { [weak self] in self?.done() }
        if let onErrorHandler { screen.set(onError: onErrorHandler) }
        addChild(screen)
        screen.view.frame = view.bounds
        screen.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(screen.view)
        screen.didMove(toParent: self)
        ringingContent.isHidden = true
        answered = screen
    }

    /// `shouldDismiss`: the ringing call is over. The coordinator lets it go, and so does the
    /// screen.
    private func over(_ store: OutgoingCallStore) {
        guard !isFinished, answered == nil else { return }
        isFinished = true
        withdraw(store)
        done()
    }

    private func withdraw(_ store: OutgoingCallStore) {
        if coordinator.outgoing === store {
            coordinator.outgoingDismissed()
        } else {
            store.screenGone()
        }
    }

    /// The screen is done with: `onBack`, else it dismisses itself (CA57).
    private func done() {
        if let onBackHandler { onBackHandler() } else { closeScreen() }
    }

    private func report(_ error: CometChatError) {
        onErrorHandler?(error.callNSError)
    }
}

// MARK: - Fluent configuration (v5's names, with the Kotlin View toolkit's `setOnBackPressListener`)

extension CometChatOutgoingCall {

    /// The placed call. Set it before the screen is shown.
    @discardableResult
    @objc public func set(call: Call) -> Self {
        self.call = call; return self
    }

    /// The callee's name and picture. Without a call, the user this screen calls.
    @discardableResult
    @objc public func set(user: CometChatSDK.User) -> Self {
        self.user = user
        if isViewLoaded { render() }
        return self
    }

    /// The Calls SDK's settings builder. It applies only when this screen places the call itself
    /// (`set(user:)` alone); a placed call's settings are fixed, so it is reported once through
    /// `onError` (ledger CA35).
    @discardableResult
    @objc public func set(callSettingsBuilder: Any) -> Self {
        self.callSettingsBuilder = callSettingsBuilder; return self
    }

    /// Replaces the cancel entirely (ledger CA34): the call keeps ringing until you end it.
    @discardableResult
    @objc public func set(onCancelClick: @escaping (Call?, UIViewController?) -> Void) -> Self {
        self.onCancelClick = onCancelClick; return self
    }

    /// A failed placement, a settings builder that came too late, a failed join once answered.
    @discardableResult
    @objc public func set(onError: @escaping (NSError) -> Void) -> Self {
        self.onErrorHandler = onError
        ringing?.onError = { [weak self] in self?.report($0) }
        return self
    }

    /// The screen is done with — the call is over. Unset, the screen dismisses itself.
    @discardableResult
    @objc public func set(onBack: @escaping () -> Void) -> Self {
        self.onBackHandler = onBack; return self
    }

    @available(*, deprecated, message: "No ring-back tone in this release (plan D15); this does nothing.")
    @discardableResult
    @objc public func disable(soundForCalls: Bool) -> Self {
        CometChatLog.emit(.warning, .state, "outgoing call: disable(soundForCalls:) does nothing — no ring-back tone")
        return self
    }

    @available(*, deprecated, message: "No ring-back tone in this release (plan D15); this does nothing.")
    @discardableResult
    @objc public func set(customSoundForCalls: URL?) -> Self {
        CometChatLog.emit(.warning, .state, "outgoing call: set(customSoundForCalls:) does nothing — no ring-back tone")
        return self
    }

    /// Replaces the name.
    @discardableResult
    @objc public func set(titleView: ((Call) -> UIView)?) -> Self { self.titleView = titleView; return self }

    /// Replaces the status line.
    @discardableResult
    @objc public func set(subtitleView: ((Call) -> UIView)?) -> Self { self.subtitleView = subtitleView; return self }

    /// Replaces the avatar.
    @discardableResult
    @objc public func set(avatarView: ((Call) -> UIView)?) -> Self { self.avatarView = avatarView; return self }

    /// Replaces the end button's look. It stays the end button: a tap on it ends the call.
    @discardableResult
    @objc public func set(cancelView: ((Call) -> UIView)?) -> Self { self.cancelView = cancelView; return self }

    @discardableResult
    @objc public func set(style: OutgoingCallStyle) -> Self {
        self.style = style; return self
    }
}
