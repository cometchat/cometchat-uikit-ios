import Foundation
import Observation
import CometChatSDK

/// Hears about the Kit's session and its calls — how an app's own push integration plugs into
/// the Kit (plans/ios-uikit-v6-calls/push-wiring.md; the Sample's `CallPushIntegration` is the
/// worked example).
///
/// With the CometChat Push SDK's Calls product, an app's observer:
///
/// * registers the push tokens in `callsSessionDidLogIn`, and **finishes** unregistering them in
///   `callsSessionWillLogOut`, before either SDK logs out — the unregister requests are
///   authenticated by the session being torn down;
/// * reports every call to CallKit as the Push SDK's guide has it: an outgoing call when it is
///   placed (`callDidPlace`), connected when the far side picks up (`callDidJoin`, origin
///   `.outgoing`), a meeting as both at its join (it is never placed), and every end in
///   `callDidEnd`. A call answered from CallKit (`origin == .answeredPush`) CallKit already has.
///   With the Calls product installed, audio starts only from CallKit: a call it is not told
///   about is silent.
///
/// For one call the order is `callDidPlace` (an outgoing call only), `callDidJoin` (once it is
/// answered and joined), then **exactly one** `callDidEnd` — also for an outgoing call that
/// ended before anyone answered it, and for one that could not be joined.
///
/// The coordinator holds observers **weakly** — keep yours alive, or it is dropped before the
/// first login and the tokens are never registered. A login or logout waits for each observer
/// for at most ``CallCoordinator/observerTimeout``.
@MainActor
public protocol CallLifecycleObserver: AnyObject, Sendable {
    /// After a chat login, or at `initialize` for a session restored from a previous launch.
    /// The login returns once this does, or after ``CallCoordinator/observerTimeout``.
    func callsSessionDidLogIn() async
    /// Before the Calls and Chat SDKs log out. The logout waits for this to return, for at most
    /// ``CallCoordinator/observerTimeout``.
    func callsSessionWillLogOut() async
    /// An outgoing 1:1 call has its session id and is ringing. `origin` is `.outgoing`. Once per
    /// call, before its `callDidJoin`. A call the host placed itself and joins through the Kit (a
    /// call screen opened by session id) is announced here just before its join, when the Kit
    /// first hears of it.
    func callDidPlace(_ call: ActiveCall)
    /// The Calls SDK reported the call joined.
    func callDidJoin(_ call: ActiveCall)
    /// The call ended, for any reason: it was left or hung up, could not be joined, or — an
    /// outgoing call — ended before it was answered (cancelled, unanswered, rejected or closed by
    /// the far side). Once per call. A call that could not be placed at all has no session and
    /// was never announced, so it never ends here.
    func callDidEnd(_ call: ActiveCall)
}

public extension CallLifecycleObserver {
    func callDidPlace(_ call: ActiveCall) {}
    func callDidJoin(_ call: ActiveCall) {}
    func callDidEnd(_ call: ActiveCall) {}
}

/// The call that is up, and who wants to hear about calls and the session.
///
/// One call at a time, as the Calls SDK has one session: `outgoing` while a placed call
/// rings, then `ongoing` once it is answered — the same screen, its content swapped (ledger
/// CA56) — or `ongoing` straight away for a meeting or a call answered from CallKit. A
/// presenter renders whichever is set; when one is installed (`presenterInstalled`),
/// components do not present calls themselves, so a call never gets two screens.
///
/// One `shared`, and an injectable `init()` for tests — the `CometChatEvents` shape.
@MainActor
@Observable
public final class CallCoordinator {

    public static let shared = CallCoordinator()

    /// The placed call still ringing, while it rings.
    public private(set) var outgoing: OutgoingCallStore?
    /// The call being joined or in progress.
    public private(set) var ongoing: OngoingCallStore?
    /// The call `ongoing` is about.
    public var activeCall: ActiveCall? { ongoing?.call }
    /// A call placing, ringing, joining or in progress: the call buttons refuse a new one
    /// (Android's `hasActiveCall`, WS-07 CB-1). A call that has ended — its screen may still be up
    /// with the outcome — is not live.
    package var hasLiveCall: Bool {
        (outgoing.map { !$0.state.isEnded } ?? false) || (ongoing.map { !$0.state.isOver } ?? false)
    }
    /// Set by `.cometChatCallPresenter()` / `CometChatCallPresenter.start()`.
    public package(set) var presenterInstalled = false

    @ObservationIgnored private let backend: CallSessionBackend
    @ObservationIgnored private let events: CometChatEvents
    /// How the ringing stores wait for their ring and status-line timers; tests drive them.
    @ObservationIgnored var ringSleep: @Sendable (Duration) async -> Void = OutgoingCallStore.realSleep

    public convenience init() {
        self.init(backend: .current, events: .shared)
    }

    init(backend: CallSessionBackend, events: CometChatEvents) {
        self.backend = backend
        self.events = events
    }

    // MARK: - Calls

    /// The call buttons placed `call` (`CallButtonsEvent.callInitiated`): show it ringing.
    @discardableResult
    public func showOutgoing(_ call: Call) -> OutgoingCallStore {
        let store = OutgoingCallStore(placedCall: call, backend: backend, events: events, sleep: ringSleep)
        return ring(store)
    }

    /// Places a 1:1 call to `user` and shows it ringing — the call log's call-back button.
    @discardableResult
    public func placeCall(to user: User, kind: CallKind, settings: Any? = nil) -> OutgoingCallStore {
        let store = OutgoingCallStore(user: user, kind: kind, settings: settings, backend: backend,
                                      events: events, sleep: ringSleep)
        return ring(store)
    }

    /// Joins a meeting directly — a group call from the call buttons, or the meeting bubble's
    /// Join. A meeting is never prepared, so `settings` applies.
    @discardableResult
    public func joinMeeting(sessionID: String, kind: CallKind, title: String,
                            avatarURL: URL? = nil, settings: Any? = nil) -> OngoingCallStore {
        present(ActiveCall(sessionID: sessionID, kind: kind, origin: .meeting, title: title,
                           avatarURL: avatarURL, isPeerCall: false),
                chatCall: nil, settings: settings)
    }

    /// The outgoing screen came down after `OutgoingCallStore.shouldDismiss`, or for any other
    /// reason: a ringing call is withdrawn.
    public func outgoingDismissed() {
        outgoing?.screenGone()
        outgoing = nil
    }

    // MARK: - From a call screen

    /// A call screen opened by session id (`CometChatOngoingCall(sessionId:callType:…)`) with
    /// no call up for that session. The join comes through here like every other, so the
    /// observers hear it — with the push adapter installed, a join CallKit is not told about
    /// has no audio.
    ///
    /// `directCalling` is a meeting, as ``joinMeeting(sessionID:kind:title:avatarURL:settings:)``
    /// joins one; `defaultCalling` is a ringing 1:1 call the host placed or answered itself,
    /// joined as a peer call. `onError` is on the store before it starts, so a settings
    /// builder it cannot use is reported (ledger CA35) rather than lost.
    @discardableResult
    package func join(sessionID: String, kind: CallKind, workflow: CallWorkFlow, title: String = "",
                      avatarURL: URL? = nil, chatCall: Call? = nil, settings: Any? = nil,
                      onError: ((CometChatError) -> Void)? = nil) -> OngoingCallStore {
        let isMeeting = workflow == .directCalling
        return present(ActiveCall(sessionID: sessionID, kind: kind, origin: isMeeting ? .meeting : .outgoing,
                                  workflow: workflow, title: title, avatarURL: avatarURL,
                                  isPeerCall: !isMeeting),
                       chatCall: chatCall, settings: settings, onError: onError)
    }

    /// A store the host built itself and handed to a call screen: it becomes the call, and
    /// its join runs through here so the observers hear it. A seeded store, one that is over,
    /// and the call already up are left as they are.
    package func adopt(_ store: OngoingCallStore) {
        guard ongoing !== store, !store.isSeeded, !store.state.isOver else { return }
        install(store)
    }

    // MARK: - From the app's push integration

    /// The user answered an incoming call from CallKit — the Push SDK's `presentCall`. The join
    /// starts here, before any screen exists, so a call answered on the lock screen connects
    /// audio first; `.cometChatCallPresenter()` / `CometChatCallPresenter` shows it when the app
    /// is on screen. `true` means the Kit took the call, whether or not a presenter is up yet —
    /// return it from `presentCall`.
    ///
    /// `title` and `avatarURL` are the caller's — a group call's push names the caller, not the
    /// group; `isPeerCall` is `false` for a group call (the Push SDK's `IncomingCall.isPeerCall`),
    /// so the join outlives any one member leaving.
    @discardableResult
    public func answeredFromPush(sessionID: String, kind: CallKind, title: String,
                                 avatarURL: URL? = nil, isPeerCall: Bool = true) -> Bool {
        present(ActiveCall(sessionID: sessionID, kind: kind, origin: .answeredPush, title: title,
                           avatarURL: avatarURL, isPeerCall: isPeerCall),
                chatCall: nil, settings: nil)
        return true
    }

    /// The call ended outside the Kit — the Push SDK's `callDidEnd`, from CallKit's end button or
    /// the other side hanging up: the Kit leaves the session and its screen comes down. A call
    /// still ringing — CallKit has it from the moment it is placed — is withdrawn, as its end
    /// button would. A session that is not the Kit's call is ignored.
    public func end(sessionID: String) {
        CometChatLog.emit(.debug, .session, "call ended from outside the Kit", [.id(sessionID)])
        if let outgoing, outgoing.state.sessionID == sessionID, outgoing.canCancel {
            outgoing.cancel()
            return
        }
        guard let ongoing, ongoing.call.sessionID == sessionID else { return }
        ongoing.leave()
    }

    // MARK: - Internals

    private func ring(_ store: OutgoingCallStore) -> OutgoingCallStore {
        outgoing?.screenGone()
        outgoing = store
        store.onAccepted = { [weak self, weak store] call in
            guard let self, let store, self.outgoing === store, let active = Self.activeCall(ringing: store) else {
                return
            }
            self.outgoing = nil
            self.present(active, chatCall: call, settings: nil)
        }
        // Placed, and ended before anyone answered. An answered call's end is its call screen's.
        store.onLifecycle = { [weak self, weak store] lifecycle in
            guard let self, let store, let active = Self.activeCall(ringing: store) else { return }
            switch lifecycle {
            case .placed: self.announcePlaced(active)
            case .ended: self.announceEnded(active)
            }
        }
        store.start()
        return store
    }

    /// The call a ringing store is, to the observers and once answered: its callee, as a peer
    /// call. `nil` before it has a session.
    private static func activeCall(ringing store: OutgoingCallStore) -> ActiveCall? {
        guard let sessionID = store.state.sessionID else { return nil }
        return ActiveCall(sessionID: sessionID, kind: store.kind, origin: .outgoing,
                          title: store.callee.name, avatarURL: store.callee.avatarURL,
                          isPeerCall: true)
    }

    @discardableResult
    private func present(_ active: ActiveCall, chatCall: Call?, settings: Any?,
                         onError: ((CometChatError) -> Void)? = nil) -> OngoingCallStore {
        if let ongoing, ongoing.call.sessionID == active.sessionID, !ongoing.state.isOver {
            return ongoing
        }
        let store = OngoingCallStore(call: active, chatCall: chatCall, settings: settings,
                                     backend: backend, events: events)
        store.onError = onError
        install(store)
        return store
    }

    /// Makes `store` the call: the one before it is left, the observers hear its join and its
    /// end, and it starts.
    private func install(_ store: OngoingCallStore) {
        ongoing?.leave()
        let active = store.call
        // An outgoing call the Kit did not ring — the host placed it — is announced placed now,
        // when the Kit first hears of it, so every `.outgoing` join follows its `callDidPlace`.
        if active.origin == .outgoing { announcePlaced(active) }
        store.onLifecycle = { [weak self, weak store] lifecycle in
            guard let self else { return }
            switch lifecycle {
            case .joined:
                self.liveObservers().forEach { $0.callDidJoin(active) }
            case .ended:
                self.announceEnded(active)
                if let store, self.ongoing === store { self.ongoing = nil }
            }
        }
        ongoing = store
        store.start()
    }

    /// Sessions announced placed whose end has not been announced: a call is placed once, though
    /// both its ringing store and its call screen report it.
    @ObservationIgnored private var placedSessions: Set<String> = []

    private func announcePlaced(_ call: ActiveCall) {
        guard placedSessions.insert(call.sessionID).inserted else { return }
        liveObservers().forEach { $0.callDidPlace(call) }
    }

    private func announceEnded(_ call: ActiveCall) {
        placedSessions.remove(call.sessionID)
        liveObservers().forEach { $0.callDidEnd(call) }
    }

    // MARK: - Observers

    private struct WeakObserver {
        weak var value: (any CallLifecycleObserver)?
    }

    @ObservationIgnored private var observers: [WeakObserver] = []

    /// Adds `observer` once; adding it again does nothing. Held **weakly**: keep it alive.
    public func addObserver(_ observer: any CallLifecycleObserver) {
        observers.removeAll { $0.value == nil }
        guard !observers.contains(where: { $0.value === observer }) else { return }
        observers.append(WeakObserver(value: observer))
    }

    public func removeObserver(_ observer: any CallLifecycleObserver) {
        observers.removeAll { $0.value == nil || $0.value === observer }
    }

    /// The longest a login or a logout waits for one observer. An app's observer that never
    /// returns must not leave the user unable to log in or out.
    public static let observerTimeout: Duration = .seconds(10)
    /// `observerTimeout`, shortened by tests.
    @ObservationIgnored var observerWait: Duration = CallCoordinator.observerTimeout

    /// In the order they were added, one after another.
    func sessionDidLogIn() async {
        for observer in liveObservers() {
            await bounded("login") { await observer.callsSessionDidLogIn() }
        }
    }

    /// In the order they were added; each finishes — or runs out its time — before the next
    /// starts, and the caller's logout waits for all of them.
    func sessionWillLogOut() async {
        for observer in liveObservers() {
            await bounded("logout") { await observer.callsSessionWillLogOut() }
        }
    }

    /// Runs one observer's step, for at most `observerWait`. A step that runs out of time keeps
    /// running; the session simply stops waiting for it.
    private func bounded(_ step: String, _ work: @escaping @MainActor @Sendable () async -> Void) async {
        let wait = observerWait
        let finished = await Self.race(wait, work)
        if !finished {
            CometChatLog.emit(.warning, .session, "a call observer's \(step) step timed out",
                              [.duration(ms: Int(wait / .milliseconds(1)))])
        }
    }

    /// `true` when `work` finished within `wait`. Nonisolated, so the callback is built off the
    /// main actor — built on it and handed to `awaitCallback`, Swift 6 rejects the send.
    nonisolated private static func race(_ wait: Duration,
                                         _ work: @escaping @MainActor @Sendable () async -> Void) async -> Bool {
        await awaitCallback(timeout: wait, fallback: false) { resume in
            Task { @MainActor in
                await work()
                resume(true)
            }
        }
    }

    private func liveObservers() -> [any CallLifecycleObserver] {
        observers.removeAll { $0.value == nil }
        return observers.compactMap(\.value)
    }
}
