import UIKit
import CometChatSDK
import CometChatCore

/// **The call screen, natively in UIKit** — v5's `CometChatOngoingCall`: the Calls SDK's own call
/// view, with the Kit's chrome over it while it connects and if it fails.
///
/// The call view belongs to Core's `OngoingCallStore`, which joins the moment it starts —
/// before any screen exists. This screen finds the call and shows its view; it never creates
/// one:
///
/// 1. `ongoingCallStore`, when you pass one; it is handed to `CallCoordinator` if it is not its
///    call yet;
/// 2. otherwise the coordinator's call when it is this session — a ringing call the callee
///    answered, a meeting, a call answered from CallKit;
/// 3. otherwise it joins the session **through the coordinator**, as every join goes, so the push
///    adapter can tell CallKit about it (with the adapter installed, there is no audio otherwise).
///
/// ```swift
/// let screen = CometChatOngoingCall()
///     .set(sessionId: call.sessionID ?? "")
///     .set(call: call)
///     .setOnCallEnded { _ in print("over") }
/// screen.modalPresentationStyle = .fullScreen
/// present(screen, animated: true)
/// ```
///
/// Leaving the screen does not end the call. When the call is over or could not be joined (plan
/// D16), `setOnCallEnded`'s closure gets the call and the screen dismisses itself, as v5's did.
///
/// `set(callSettingsBuilder:)` takes the Calls SDK's `SessionSettingsBuilder`, typed `Any` so this
/// API names no Calls SDK type (plan D12). It applies only to a meeting this screen joins itself
/// (`set(callWorkFlow: .directCalling)`); every other call's settings are already fixed — placed
/// or prepared with them — so there it is reported once through `onError` (ledger CA35).
@objc(CometChatOngoingCall)
open class CometChatOngoingCall: UIViewController {

    // MARK: - Style

    /// The default every new screen copies.
    @objc public static var style = CometChatOngoingCallStyle()
    @objc public var style = CometChatOngoingCall.style.copied() { didSet { if isViewLoaded { setupStyle() } } }
    @objc public var theme = CometChatUIKitTheme.shared { didSet { if isViewLoaded { setupStyle() } } }

    // MARK: - Views

    /// v5's `containerView`: where the call is drawn. The store's call view is reparented into
    /// it — edge to edge, under the home indicator, as the Calls SDK lays its own controls out.
    @objc public var containerView: UIView { callHost }
    let callHost = CallContainerHost()
    /// Over the call view while it connects, if it fails, and while the screen comes down; not
    /// there at all, for touches as for VoiceOver, while the call is joined.
    let chromeView = UIView()
    let connectingIndicator = UIActivityIndicatorView(style: .large)
    let failureLabel = UILabel()

    // MARK: - Data

    /// The call this screen shows — Compose's `viewModel`. Set one to show it; by default the
    /// coordinator's call for the session, or a join of it.
    public var ongoingCallStore: OngoingCallStore? {
        get { attached ?? givenStore }
        set { givenStore = newValue; attachIfLoaded() }
    }

    private var givenStore: OngoingCallStore?
    /// The call this screen found or joined. Kept once found: when the call ends the coordinator
    /// lets it go, and the screen still shows it until it comes down.
    private(set) var attached: OngoingCallStore?
    private var sessionId: String?
    private var callKind: CallKind?
    private var call: Call?
    private var callWorkFlow: CallWorkFlow = .defaultCalling
    private var callSettingsBuilder: Any?
    private var onCallEnded: ((Call) -> Void)?
    private var onErrorHandler: ((NSError) -> Void)?
    private var reportedSettings = false
    private var reportedMissingSession = false
    /// The store whose end was handled — once per call (ledger CA43).
    private var ended: ObjectIdentifier?
    private var observation = 0
    private let claim = CallScreenClaimHolder()

    /// The outgoing screen this one is the call of (CA56): it takes the screen down instead.
    var onEmbeddedCallEnded: (() -> Void)?
    /// `CometChatCallPresenter`'s: the screen came down, so the next call can be shown.
    var onDismissed: (() -> Void)?
    /// Takes the screen down when its call is over. Replaced by tests: a test host has no window
    /// scene, so UIKit never finishes a dismissal there.
    lazy var closeScreen: () -> Void = { [weak self] in
        guard let self, self.presentingViewController != nil else { return }
        self.dismiss(animated: CallScreenPresentation.animated)
    }
    /// The coordinator every join goes through — `CallCoordinator.shared` unless a test injects one.
    var callCoordinator: CallCoordinator?
    var coordinator: CallCoordinator { callCoordinator ?? .shared }

    // MARK: - Init

    public init(ongoingCallStore: OngoingCallStore? = nil) {
        self.givenStore = ongoingCallStore
        super.init(nibName: nil, bundle: nil)
    }

    /// Objective-C entry point: the session comes from `set(sessionId:)` or `set(call:)`.
    @objc public convenience override init(nibName: String?, bundle: Bundle?) {
        self.init(ongoingCallStore: nil)
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    /// A screen for a call the coordinator holds: a presenter's, a component's, or the outgoing
    /// screen's once the callee answered (CA56).
    init(store: OngoingCallStore, call: Call? = nil, coordinator: CallCoordinator) {
        self.givenStore = store
        self.call = call
        self.callCoordinator = coordinator
        super.init(nibName: nil, bundle: nil)
    }

    // MARK: - Lifecycle

    open override func viewDidLoad() {
        super.viewDidLoad()
        buildUI()
        setupStyle()
        attach()
    }

    open override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        claim.hold(attached?.call.sessionID, on: coordinator)
    }

    /// No session to join was reported in `attach`; the screen comes down once it is on screen
    /// (OG-4, D16) — before that there is nothing to dismiss.
    open override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if reportedMissingSession, attached == nil { takeDown() }
    }

    open override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        claim.hold(nil, on: coordinator)
        if isBeingDismissed || navigationController?.isBeingDismissed == true { onDismissed?() }
    }

    /// **Override point** (v5's): the call view's host, edge to edge, and the chrome over it.
    @objc open func buildUI() {
        callHost.backgroundColor = .clear
        callHost.accessibilityIdentifier = "cometchat.ongoingCall.container"
        chromeView.accessibilityIdentifier = "cometchat.ongoingCall.chrome"
        connectingIndicator.hidesWhenStopped = true
        connectingIndicator.accessibilityIdentifier = "cometchat.ongoingCall.connecting"
        // Compose's descriptions (OG-9): the screen, and its spinner.
        connectingIndicator.accessibilityLabel = CometChatStrings.a11yConnectingToCall
        view.accessibilityContainerType = .semanticGroup
        view.accessibilityLabel = CometChatStrings.a11yOngoingCall
        failureLabel.text = CometChatStrings.outgoingCallFailed
        failureLabel.textAlignment = .center
        failureLabel.numberOfLines = 0
        failureLabel.adjustsFontForContentSizeCategory = true
        failureLabel.accessibilityIdentifier = "cometchat.ongoingCall.failed"
        failureLabel.isHidden = true

        for v in [callHost, chromeView, connectingIndicator, failureLabel] as [UIView] {
            v.translatesAutoresizingMaskIntoConstraints = false
        }
        view.addSubview(callHost)
        view.addSubview(chromeView)
        chromeView.addSubview(connectingIndicator)
        chromeView.addSubview(failureLabel)
        NSLayoutConstraint.activate([
            callHost.topAnchor.constraint(equalTo: view.topAnchor),
            callHost.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            callHost.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            callHost.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            chromeView.topAnchor.constraint(equalTo: view.topAnchor),
            chromeView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            chromeView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            chromeView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            connectingIndicator.centerXAnchor.constraint(equalTo: chromeView.centerXAnchor),
            connectingIndicator.centerYAnchor.constraint(equalTo: chromeView.centerYAnchor),
            failureLabel.centerYAnchor.constraint(equalTo: chromeView.centerYAnchor),
            failureLabel.leadingAnchor.constraint(equalTo: chromeView.leadingAnchor, constant: 16),
            failureLabel.trailingAnchor.constraint(equalTo: chromeView.trailingAnchor, constant: -16),
        ])
        render(.connecting)
    }

    /// **Override point**: applies the style.
    @objc open func setupStyle() {
        let background = style.backgroundColor ?? theme.background3          // v5 `backgroundColor03` (OG-1)
        view.backgroundColor = background
        chromeView.backgroundColor = background
        connectingIndicator.color = style.progressIndicatorColor ?? theme.primary  // v5 had none (OG-1)
        failureLabel.textColor = style.failureTextColor ?? theme.textPrimary   // reads on `background3`
        failureLabel.font = style.failureTextFont ?? theme.bodyRegular
        view.layer.cornerRadius = style.cornerRadius
        view.layer.borderWidth = style.borderWidth
        view.layer.borderColor = (style.borderColor ?? .clear).cgColor
        view.clipsToBounds = style.cornerRadius > 0
    }

    // MARK: - The call

    private func attachIfLoaded() { if isViewLoaded { attach() } }

    /// The session this screen is for: the one set, else the call's.
    private var requestedSessionID: String? {
        if let sessionId, !sessionId.isEmpty { return sessionId }
        return call?.sessionID
    }

    /// The call this screen shows without joining anything: the coordinator's for this session.
    private func existing(in coordinator: CallCoordinator) -> OngoingCallStore? {
        guard let ongoing = coordinator.ongoing, ongoing.call.sessionID == requestedSessionID,
              !ongoing.state.isOver else { return nil }
        return ongoing
    }

    /// Finds the call — or joins it, through the coordinator — and wires the callbacks.
    private func attach() {
        let coordinator = self.coordinator
        let store: OngoingCallStore
        var settingsApplied = false
        if let givenStore {
            coordinator.adopt(givenStore)
            store = givenStore
        } else if let found = existing(in: coordinator) {
            store = found
        } else if let sessionID = requestedSessionID {
            // Only a meeting this screen joins itself has settings left to apply (surface §6).
            settingsApplied = callWorkFlow == .directCalling
            let party = Self.counterpart(of: call)
            store = coordinator.join(sessionID: sessionID, kind: callKind ?? Self.kind(of: call),
                                     workflow: callWorkFlow, title: party.name, avatarURL: party.avatarURL,
                                     chatCall: call,   // so a local hang-up puts `callEnded` on the bus (OG-3)
                                     settings: settingsApplied ? callSettingsBuilder : nil,
                                     onError: onErrorHandler == nil ? nil : { [weak self] in self?.report($0) })
        } else {
            // Nothing to show: reported, not ignored (ledger CA41).
            if !reportedMissingSession {
                reportedMissingSession = true
                report(.missingCallSession)
            }
            render(.failed(.missingCallSession))
            return
        }
        if callSettingsBuilder != nil, !settingsApplied, !reportedSettings {
            reportedSettings = true
            report(.callSettingsTooLate)
        }
        // Only when there is a handler: a presenter's screen over the same store must not clear
        // the host's.
        if onErrorHandler != nil { store.onError = { [weak self] in self?.report($0) } }
        attached = store
        callHost.attach(store.containerView)
        if viewIfLoaded?.window != nil { claim.hold(store.call.sessionID, on: coordinator) }
        observe(store)
    }

    /// Bridges `@Observable` into UIKit — re-armed after every change, because
    /// `withObservationTracking` fires once. A newer `attach` retires the older observation.
    private func observe(_ store: OngoingCallStore) {
        observation += 1
        let generation = observation
        render(store.state)
        if store.state.isOver { callEnded(store) }
        withObservationTracking {
            _ = store.state
        } onChange: { [weak self, weak store] in
            Task { @MainActor in
                guard let self, let store, self.observation == generation else { return }
                self.observe(store)
            }
        }
    }

    /// The chrome for a state: a spinner while it connects, the failure line if it failed, the
    /// background alone while the screen comes down, nothing over a joined call.
    private func render(_ state: OngoingCallState) {
        switch state {
        case .connecting:
            chromeView.isHidden = false
            failureLabel.isHidden = true
            connectingIndicator.startAnimating()
        case .joined:
            chromeView.isHidden = true
            connectingIndicator.stopAnimating()
        case .failed:
            chromeView.isHidden = false
            failureLabel.isHidden = false
            connectingIndicator.stopAnimating()
        case .ended:
            chromeView.isHidden = false
            failureLabel.isHidden = true
            connectingIndicator.stopAnimating()
        }
    }

    /// Once per call: `setOnCallEnded`'s closure, then the screen comes down — its own dismissal,
    /// or the outgoing screen's when it is that screen's call.
    private func callEnded(_ store: OngoingCallStore) {
        guard ended != ObjectIdentifier(store) else { return }
        ended = ObjectIdentifier(store)
        // A failed join was reported through `onError`; it is not a call that ended (OG-14, as Compose).
        if case .failed = store.state {} else if let onCallEnded, let finished = endedCall(for: store) {
            onCallEnded(finished)
        }
        takeDown()
    }

    /// The screen comes down: the outgoing screen's, when it is that screen's call, else its own.
    private func takeDown() {
        if let onEmbeddedCallEnded { onEmbeddedCallEnded() } else { closeScreen() }
    }

    /// The call to report as ended: the one handed to this screen, or — for a session it was
    /// opened with by id, such as a meeting — a call carrying the session id, as v5 built one.
    func endedCall(for store: OngoingCallStore) -> Call? {
        if let call { return call }
        guard let made = CallMessageFactory.call(receiverUID: "", kind: store.call.kind) else { return nil }
        made.sessionID = store.call.sessionID
        made.callStatus = .ended
        return made
    }

    private func report(_ error: CometChatError) {
        onErrorHandler?(error.callNSError)
    }

    /// From the message type, not `callType`, which traps on a call built locally (traps.md).
    static func kind(of call: Call?) -> CallKind {
        call?.messageType == .video ? .video : .voice
    }

    /// Who the call is with, for the call's title: the receiver of a call I placed, the initiator
    /// of one I received.
    static func counterpart(of call: Call?) -> (name: String, avatarURL: URL?) {
        guard let call else { return ("", nil) }
        let me = CometChat.getLoggedInUser()?.uid
        let initiator = call.callInitiator as? CometChatSDK.User
        let receiver = call.receiver as? CometChatSDK.User
        let other = (initiator?.uid != nil && initiator?.uid != me) ? initiator : receiver
        if let other { return (other.name ?? "", other.avatar.flatMap(URL.init(string:))) }
        if let group = call.receiver as? CometChatSDK.Group {
            return (group.name ?? "", group.icon.flatMap(URL.init(string:)))
        }
        return ("", nil)
    }
}

// MARK: - Fluent configuration (v5's names)

extension CometChatOngoingCall {

    /// The session to show or join.
    @discardableResult
    @objc public func set(sessionId: String) -> Self {
        self.sessionId = sessionId
        if isViewLoaded, attached?.call.sessionID != requestedSessionID { attach() }
        return self
    }

    /// The call this screen is for: its session when none is set, its call type, and the call
    /// `setOnCallEnded` hands back.
    @discardableResult
    @objc public func set(call: Call) -> Self {
        self.call = call
        if isViewLoaded, attached?.call.sessionID != requestedSessionID { attach() }
        return self
    }

    /// Voice or video, for a session joined by id. `set(call:)` carries it otherwise.
    @discardableResult
    public func set(callType: CallKind) -> Self {
        self.callKind = callType; return self
    }

    /// `.defaultCalling` for a ringing 1:1 call, which ends when the session does;
    /// `.directCalling` for a meeting, which ends only from its own leave button.
    @discardableResult
    public func set(callWorkFlow: CallWorkFlow) -> Self {
        self.callWorkFlow = callWorkFlow; return self
    }

    /// The Calls SDK's `SessionSettingsBuilder`. Applies to a meeting this screen joins itself;
    /// otherwise reported once through `onError` (ledger CA35).
    @discardableResult
    @objc public func set(callSettingsBuilder: Any?) -> Self {
        self.callSettingsBuilder = callSettingsBuilder; return self
    }

    /// Once, when the call is over or could not be joined, with the call. The screen then
    /// dismisses itself, as v5's did.
    @discardableResult
    @objc public func setOnCallEnded(onCallEnded: @escaping (Call) -> Void) -> Self {
        self.onCallEnded = onCallEnded; return self
    }

    /// A failed join (plan D16), a settings builder that came too late, a screen with no session.
    @discardableResult
    @objc public func set(onError: ((NSError) -> Void)?) -> Self {
        self.onErrorHandler = onError
        if let attached, onError != nil { attached.onError = { [weak self] in self?.report($0) } }
        return self
    }

    @discardableResult
    @objc public func set(style: CometChatOngoingCallStyle) -> Self {
        self.style = style; return self
    }
}
