import Foundation
import Observation
import CometChatSDK

/// L2 — one outgoing 1:1 call, from the tap until it is joined or over
/// (plans/ios-uikit-v6-calls/CometChatCore.md §3.3). Every decision is
/// ``OutgoingCallState``'s; this store feeds it — the placement, the SDKs' events, the end
/// button, the ring timer — and hangs its side effects on whether an input moved the state.
///
/// * **Acceptance** is the callee joining the prepared session (`onParticipantJoined`), or
///   the Chat SDK's `onOutgoingCallAccepted` for this session (plan D5) — whichever comes
///   first; the second changes nothing.
/// * **Endings:** the end button and screen going away send `endCall(cancelled)`; so does the
///   45 s ring timer. A session that closes while ringing is the far side's ending. Every SDK
///   input is matched to this call's session (CA25).
/// * A call that is placed after its screen went away is withdrawn at once — the callee never
///   rings for nobody.
@MainActor
@Observable
public final class OutgoingCallStore {

    /// Lifecycle points the coordinator forwards to its observers: the call rings with its
    /// session (`placed`), and it ended before anyone answered (`ended`). Each once, and `ended`
    /// only after `placed`.
    enum Lifecycle { case placed, ended }

    public private(set) var state: OutgoingCallState
    /// Set when the screen should come down: at once after a cancel, after the status line has
    /// shown for `endTextDelay` after the other endings.
    public private(set) var shouldDismiss = false

    /// Who is being called — what the screen shows.
    public let callee: ChatCallParty
    public let kind: CallKind
    /// The Chat SDK call, once it exists.
    public var call: Call? { placed?.value }

    /// The callee answered: the coordinator turns the session into the call screen.
    @ObservationIgnored public var onAccepted: ((Call?) -> Void)?
    @ObservationIgnored public var onError: ((CometChatError) -> Void)?
    @ObservationIgnored var onLifecycle: ((Lifecycle) -> Void)?

    public var statusText: OutgoingCallStatusText { state.statusText }
    public var canCancel: Bool { state.canCancel }

    @ObservationIgnored private var placed: SDKBox<Call>?
    @ObservationIgnored private let placeSelf: Bool
    @ObservationIgnored private let settings: Any?
    @ObservationIgnored private let backend: CallSessionBackend
    @ObservationIgnored private let events: CometChatEvents
    @ObservationIgnored private let ringTimeout: Duration
    @ObservationIgnored private let endTextDelay: Duration
    /// How the store waits for its two timers; tests drive them by hand.
    @ObservationIgnored private let sleep: @Sendable (Duration) async -> Void
    @ObservationIgnored private let isSeeded: Bool
    @ObservationIgnored private var sessionEvents: CallSessionSubscription?
    @ObservationIgnored private var chatSignals: CallSessionSubscription?
    @ObservationIgnored private var ringTimer: Task<Void, Never>?
    @ObservationIgnored private var dismissTimer: Task<Void, Never>?
    @ObservationIgnored private var started = false
    @ObservationIgnored private var screenIsGone = false

    /// For a call the call buttons already placed (`CallButtonsEvent.callInitiated`).
    public convenience init(call: Call, events: CometChatEvents = .shared) {
        self.init(placedCall: call, backend: .current, events: events)
    }

    /// For a call this store places itself — the call log's call-back button.
    public convenience init(user: User, kind: CallKind, settings: Any? = nil,
                            events: CometChatEvents = .shared) {
        self.init(user: user, kind: kind, settings: settings, backend: .current, events: events)
    }

    init(placedCall call: Call, backend: CallSessionBackend, events: CometChatEvents,
         ringTimeout: Duration = .seconds(45), endTextDelay: Duration = .milliseconds(1500),
         sleep: @escaping @Sendable (Duration) async -> Void = OutgoingCallStore.realSleep) {
        let user = call.receiver as? User
        self.callee = ChatCallParty(id: user?.uid ?? call.receiverUid, name: user?.name ?? "",
                                    avatarURL: user?.avatar.flatMap(URL.init(string:)))
        // `messageType`, not `callType`: the 4.1.9 SDK's `callType` getter traps on a call built
        // with its own `Call(receiverId:callType:receiverType:)` initialiser (WS-07 OC-5).
        self.kind = call.messageType == .video ? .video : .voice
        self.placed = SDKBox(call)
        self.placeSelf = false
        self.settings = nil
        self.backend = backend
        self.events = events
        self.ringTimeout = ringTimeout
        self.endTextDelay = endTextDelay
        self.sleep = sleep
        self.isSeeded = false
        if let sessionID = call.sessionID {
            self.state = .ringing(sessionID: sessionID, remoteConnected: false)
        } else {
            self.state = .ended(sessionID: nil, reason: .failed)
        }
    }

    init(user: User, kind: CallKind, settings: Any?, backend: CallSessionBackend,
         events: CometChatEvents, ringTimeout: Duration = .seconds(45),
         endTextDelay: Duration = .milliseconds(1500),
         sleep: @escaping @Sendable (Duration) async -> Void = OutgoingCallStore.realSleep) {
        self.callee = ChatCallParty(id: user.uid ?? "", name: user.name ?? "",
                                    avatarURL: user.avatar.flatMap(URL.init(string:)))
        self.kind = kind
        self.placeSelf = true
        self.settings = settings
        self.backend = backend
        self.events = events
        self.ringTimeout = ringTimeout
        self.endTextDelay = endTextDelay
        self.sleep = sleep
        self.isSeeded = false
        self.state = .initiating
        self.calleeUser = SDKBox(user)
    }

    @ObservationIgnored private var calleeUser: SDKBox<User>?

    /// A store pinned to a state: it places nothing, listens to nothing and never dismisses.
    public init(seeded state: OutgoingCallState, callee: ChatCallParty, kind: CallKind) {
        self.state = state
        self.callee = callee
        self.kind = kind
        self.placeSelf = false
        self.settings = nil
        self.backend = .unavailable
        self.events = CometChatEvents()
        self.ringTimeout = .seconds(45)
        self.endTextDelay = .zero
        self.sleep = OutgoingCallStore.realSleep
        self.isSeeded = true
    }

    // MARK: - Inputs from the screen

    /// Starts listening, places the call when this store owns the placement, and arms the ring
    /// timer. Idempotent: SwiftUI may appear twice, and a second placement would ring twice.
    public func start() {
        guard !isSeeded, !started else { return }
        started = true
        sessionEvents = backend.subscribe { [weak self] event in self?.handle(event) }
        chatSignals = backend.chatSignals { [weak self] signal in self?.handle(signal) }
        if placeSelf {
            place()
        } else if state.canCancel {
            onLifecycle?(.placed)
            armRingTimer()
        } else {
            // A placed call with no session id: nothing can ring.
            showEnding()
        }
    }

    /// The end button. The server's cancelled call goes out as `callRejected` once it answers —
    /// Android's `cancelCall` (OVM:132-155), so the open chat adds it as its own row. A failed
    /// withdrawal announces nothing, as Android's does not.
    public func cancel() {
        guard !isSeeded else { return }
        guard state.cancel() else { return }
        withdraw(announcing: true)
        stopListening()
        shouldDismiss = true
        onLifecycle?(.ended)
    }

    /// The screen is gone, whichever way it went. While ringing, that withdraws the call; while
    /// placing, a late success is withdrawn when it lands.
    public func screenGone() {
        guard !isSeeded else { return }
        screenIsGone = true
        dismissTimer?.cancel()
        if state.canCancel { cancel() } else { stopListening() }
    }

    // MARK: - Placement

    private func place() {
        guard let user = calleeUser?.value, let uid = user.uid else {
            if state.initiateFailed() { onError?(.invalidReceiver); showEnding() }
            return
        }
        let kind = self.kind
        let settings = self.settings
        Task { [weak self, backend] in
            let result = await backend.place(uid, kind, settings)
            guard let self else {
                if case .success(let placed) = result { _ = await backend.withdraw(placed.sessionID) }
                return
            }
            self.placementFinished(result, user: user)
        }
    }

    private func placementFinished(_ result: Result<PlacedCall, CometChatError>, user: User) {
        switch result {
        case .success(let placedCall):
            guard !screenIsGone else {
                Task { [backend] in _ = await backend.withdraw(placedCall.sessionID) }
                return
            }
            guard state.initiated(sessionID: placedCall.sessionID) else { return }
            if let call = CallMessageFactory.outgoingCall(placedCall, receiverUID: callee.id, kind: kind,
                                                          caller: backend.loggedInUser()) {
                call.receiver = user
                placed = SDKBox(call)
                events.emitCallEvent(.outgoingCall(call: call))
            }
            onLifecycle?(.placed)
            armRingTimer()
        case .failure(let error):
            guard state.initiateFailed() else { return }
            onError?(error)
            showEnding()
        }
    }

    // MARK: - Inputs from the SDKs

    func handle(_ event: CallSessionEvent) {
        CometChatLog.emit(.debug, .session, "ringing call event", [.state("\(event)")])
        switch event {
        case .participantConnected:
            _ = state.participantConnected()
        case .participantJoined:
            accepted()
        case .connectionClosed:
            if state.connectionClosed() { ended() }
        case .sessionJoined, .sessionLeft, .sessionTimedOut, .participantLeft, .leaveButtonPressed:
            break
        }
    }

    func handle(_ signal: ChatCallSignal) {
        CometChatLog.emit(.debug, .session, "ringing call chat signal", [.state("\(signal)")])
        switch signal {
        case .accepted(let sessionID):
            guard sessionID == state.sessionID else { return }
            accepted()
        case .rejected(let sessionID):
            guard sessionID == state.sessionID, state.connectionClosed() else { return }
            ended()
        }
    }

    private func accepted() {
        guard state.participantJoined() else { return }
        ringTimer?.cancel()
        // From here the session's events belong to the call screen.
        stopListening()
        if let call { events.emitCallEvent(.callAccepted(call: call)) }
        onAccepted?(call)
    }

    private func ended() {
        CometChatLog.emit(.debug, .session, "ringing call ended", [.state("\(state)")])
        ringTimer?.cancel()
        stopListening()
        showEnding()
        onLifecycle?(.ended)
    }

    // MARK: - Timers and teardown

    private func armRingTimer() {
        ringTimer?.cancel()
        let timeout = ringTimeout, sleep = self.sleep
        ringTimer = Task { [weak self] in
            await sleep(timeout)
            guard !Task.isCancelled, let self, self.state.timeout() else { return }
            self.withdraw()
            self.stopListening()
            self.showEnding()
            self.onLifecycle?(.ended)
        }
    }

    /// Lets the status line ("No answer", "Call failed", "Call ended") show, then dismisses.
    private func showEnding() {
        guard !screenIsGone else { return }
        dismissTimer?.cancel()
        let delay = endTextDelay, sleep = self.sleep
        dismissTimer = Task { [weak self] in
            await sleep(delay)
            guard !Task.isCancelled else { return }
            self?.shouldDismiss = true
        }
    }

    /// Withdraws the call. `announcing` puts the server's cancelled call on the Kit bus — the
    /// end button's withdrawal; the ring timer's is the SDK's "unanswered" on Android, which
    /// reaches no Kit event. The bus is captured, not the store: the screen may be gone by then.
    private func withdraw(announcing: Bool = false) {
        ringTimer?.cancel()
        guard let sessionID = state.sessionID else { return }
        Task { [backend, events] in
            let cancelled = await backend.withdraw(sessionID)
            if announcing, let cancelled { events.emitCallEvent(.callRejected(call: cancelled.value)) }
        }
    }

    nonisolated static let realSleep: @Sendable (Duration) async -> Void = { duration in
        try? await Task.sleep(for: duration)
    }

    private func stopListening() {
        sessionEvents?.cancel()
        sessionEvents = nil
        chatSignals?.cancel()
        chatSignals = nil
    }
}

extension CometChatError {
    /// Android's `INVALID_RECEIVER`, as the call buttons report it.
    static let invalidReceiver = CometChatError(code: "INVALID_RECEIVER", message: "No user to call")
}
