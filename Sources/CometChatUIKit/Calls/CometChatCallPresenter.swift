import UIKit
import CometChatCore

/// **Shows the calls the Kit starts or answers, full screen** — the UIKit toolkit's twin of the
/// SwiftUI toolkit's `.cometChatCallPresenter()` (plans/ios-uikit-v6-calls/CometChatUIKit.md §3).
///
/// Start it once, at launch — beside the push adapter's `start`, so a call answered from the
/// lock screen has somewhere to appear:
///
/// ```swift
/// CometChatCallPresenter.shared.start()
/// ```
///
/// While it is started (`CallCoordinator.presenterInstalled`) the call buttons, the call log and
/// the meeting bubble present nothing themselves, so a call never gets two screens. It presents
/// `CometChatOutgoingCall` or `CometChatOngoingCall` from the active scene's top-most controller —
/// or, when no scene is active yet (a cold launch from CallKit), as soon as one activates. A
/// ringing call's screen becomes the call's when the callee answers, in place. A call your own
/// `CometChatOutgoingCall` or `CometChatOngoingCall` is showing is left to it — in either
/// toolkit, as both read Core's one `CallScreenClaims`.
///
/// `stop()` takes nothing down: a call on screen stays until it ends.
@objc(CometChatCallPresenter)
@MainActor
public final class CometChatCallPresenter: NSObject {

    @objc public static let shared = CometChatCallPresenter(coordinator: .shared)

    let coordinator: CallCoordinator
    let claims: CallScreenClaims
    let notificationCenter: NotificationCenter
    /// What to present from — the active scene's top-most controller. Tests supply their own.
    var host: () -> UIViewController?
    private(set) var isStarted = false
    /// The screen this presenter put up, while it is up.
    private(set) weak var shown: UIViewController?
    private var sceneObserver: (any NSObjectProtocol)?
    private var observation = 0

    init(coordinator: CallCoordinator, claims: CallScreenClaims = .shared,
         notificationCenter: NotificationCenter = .default,
         host: (() -> UIViewController?)? = nil) {
        self.coordinator = coordinator
        self.claims = claims
        self.notificationCenter = notificationCenter
        self.host = host ?? { CometChatCallPresenter.activeSceneTopController() }
        super.init()
    }

    /// One presenter: `shared`.
    @available(*, unavailable, message: "Use CometChatCallPresenter.shared")
    public override init() { fatalError("Use CometChatCallPresenter.shared") }

    /// Starts showing calls. Idempotent.
    @objc public func start() {
        guard !isStarted else { return }
        isStarted = true
        coordinator.presenterInstalled = true
        // A cold launch from CallKit: the call was answered before any scene was active.
        sceneObserver = notificationCenter.addObserver(forName: UIScene.didActivateNotification, object: nil,
                                                       queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.reconcile() }
        }
        observe()
    }

    /// Stops showing new calls; the components present their own again. Idempotent.
    @objc public func stop() {
        guard isStarted else { return }
        isStarted = false
        coordinator.presenterInstalled = false
        observation += 1
        if let sceneObserver { notificationCenter.removeObserver(sceneObserver) }
        sceneObserver = nil
    }

    // MARK: - Observing the coordinator

    /// What this presenter shows: the ringing call, else the call — unless a host's own screen
    /// is showing it.
    enum Target {
        case outgoing(OutgoingCallStore)
        case ongoing(OngoingCallStore)
    }

    func target() -> Target? {
        if let outgoing = coordinator.outgoing, !claims.isClaimed(outgoing.state.sessionID, on: coordinator) {
            return .outgoing(outgoing)
        }
        if let ongoing = coordinator.ongoing, !ongoing.state.isOver,
           !claims.isClaimed(ongoing.call.sessionID, on: coordinator) {
            return .ongoing(ongoing)
        }
        return nil
    }

    /// Bridges `@Observable` into UIKit — re-armed after every change, because
    /// `withObservationTracking` fires once. `stop()` retires it.
    private func observe() {
        guard isStarted else { return }
        observation += 1
        let generation = observation
        reconcile()
        withObservationTracking {
            _ = target()
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self, self.isStarted, self.observation == generation else { return }
                self.observe()
            }
        }
    }

    /// Puts the call up when nothing of this presenter's is. A screen that is up handles its own
    /// call — the outgoing screen becomes the call in place (CA56) — and takes itself down when
    /// it is over; `screenDismissed` brings this back for whatever comes next.
    func reconcile() {
        guard isStarted else { return }
        if let shown {
            guard shown.presentingViewController == nil else { return }
            self.shown = nil
        }
        guard let target = target(), let host = host() else { return }
        let screen: UIViewController
        switch target {
        case .outgoing(let store):
            let outgoing = CometChatOutgoingCall(ringing: store, coordinator: coordinator)
            outgoing.onDismissed = { [weak self] in self?.screenDismissed() }
            screen = outgoing
        case .ongoing(let store):
            let ongoing = CometChatOngoingCall(store: store, coordinator: coordinator)
            ongoing.onDismissed = { [weak self] in self?.screenDismissed() }
            screen = ongoing
        }
        screen.modalPresentationStyle = .fullScreen
        shown = screen
        host.present(screen, animated: CallScreenPresentation.animated)
    }

    /// One turn later: the dismissal finishes before the next screen is presented.
    private func screenDismissed() {
        shown = nil
        Task { @MainActor [weak self] in self?.reconcile() }
    }

    /// The foreground-active scene's key window, then the top of its presentation stack.
    static func activeSceneTopController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }),
              let window = scene.keyWindow ?? scene.windows.first(where: { !$0.isHidden }),
              var top = window.rootViewController else { return nil }
        while let presented = top.presentedViewController, !presented.isBeingDismissed { top = presented }
        return top
    }
}
