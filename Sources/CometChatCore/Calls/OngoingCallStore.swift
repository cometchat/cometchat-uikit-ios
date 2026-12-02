import Foundation
import Observation
import UIKit
import CometChatSDK

/// L2 — the call screen's session (plans/ios-uikit-v6-calls/CometChatCore.md §3.4).
///
/// **It owns the view the Calls SDK draws into, and joins as soon as it starts** — before
/// any screen exists. An answer from the lock screen therefore connects audio first and the
/// screen embeds `containerView` whenever it appears. Nothing gates the join: no screen, no
/// permission prompt, no timer (the Flutter Kit's "join behind an await" and "5 s timeout
/// drops the widget" failures are this rule's reason).
///
/// * A failed join is terminal: `onError`, then `onEnded` — never a spinner that stays (CA40).
/// * The end is reported once (CA43). A local hang-up of a ringing call puts `callEnded` on
///   the Kit bus, as v5's `feat/ringing-v2` does.
/// * A meeting (`directCalling`) ends only from its own leave button, as v5's does.
/// * `connectionClosed` only logs, as Android's (VM:402-404): a remote hang-up arrives as
///   `sessionLeft` (seen on the simulator, WS-07 OG-13).
/// * A local hang-up with no Chat SDK call — answered from CallKit, or joined by session id — puts
///   nothing on the bus (OG-3b): ringing-v2 leaves without the Chat SDK's `endCall`, so there is no
///   server call to carry, and a built one would duplicate the server's ended-call message in the
///   chat and the conversations, which reach them through the SDK's own delegate.
@MainActor
@Observable
public final class OngoingCallStore {

    /// Lifecycle points the coordinator forwards to its observers.
    enum Lifecycle { case joined, ended }

    public let call: ActiveCall
    public private(set) var state: OngoingCallState = .connecting

    /// The view the Calls SDK renders the call into. Embed it; never create another.
    @ObservationIgnored public let containerView: UIView

    /// Once, when the call is over or could not be joined — the screen comes down.
    @ObservationIgnored public var onEnded: (() -> Void)?
    @ObservationIgnored public var onError: ((CometChatError) -> Void)?

    @ObservationIgnored var onLifecycle: ((Lifecycle) -> Void)?

    @ObservationIgnored private let chatCall: SDKBox<Call>?
    @ObservationIgnored private let settings: Any?
    @ObservationIgnored private let backend: CallSessionBackend
    @ObservationIgnored private let events: CometChatEvents
    /// Internal, not private: the coordinator never adopts a seeded store.
    @ObservationIgnored let isSeeded: Bool
    @ObservationIgnored private var subscription: CallSessionSubscription?
    @ObservationIgnored private var started = false
    @ObservationIgnored private var endedByLocalUser = false

    /// - Parameters:
    ///   - chatCall: the Chat SDK call this session belongs to, when there is one — the Kit
    ///     bus's payload for `callEnded`.
    ///   - settings: the Calls SDK's `SessionSettingsBuilder`. A prepared session (any
    ///     ringing call) keeps the settings it was prepared with, so this matters only for a
    ///     meeting. Anything else is reported through `onError` and the defaults are used.
    public convenience init(call: ActiveCall, chatCall: Call? = nil, settings: Any? = nil,
                            events: CometChatEvents = .shared) {
        self.init(call: call, chatCall: chatCall, settings: settings, backend: .current,
                  events: events)
    }

    init(call: ActiveCall, chatCall: Call?, settings: Any?, backend: CallSessionBackend,
         events: CometChatEvents) {
        self.call = call
        self.chatCall = chatCall.map(SDKBox.init)
        self.settings = settings
        self.backend = backend
        self.events = events
        self.isSeeded = false
        self.containerView = UIView()
    }

    /// A store pinned to a state: it joins nothing and listens to nothing.
    public init(seeded state: OngoingCallState, call: ActiveCall) {
        self.call = call
        self.state = state
        self.chatCall = nil
        self.settings = nil
        self.backend = .unavailable
        self.events = CometChatEvents()
        self.isSeeded = true
        self.containerView = UIView()
    }

    /// Joins. Idempotent: a second call does nothing, so a view appearing twice — or the
    /// coordinator and a screen both starting it — joins once.
    public func start() {
        guard !isSeeded, !started else { return }
        started = true
        subscription = backend.subscribe { [weak self] event in self?.handle(event) }
        var settings = self.settings
        if let given = settings, !backend.acceptsSettings(given) {
            onError?(.invalidCallSettings)
            settings = nil
        }
        CometChatLog.emit(.debug, .session, "call screen joins", [.id(call.sessionID), .state("\(call.origin)")])
        backend.join(call.sessionID, call.kind, call.isPeerCall, settings, containerView) { [weak self] result in
            guard case .failure(let error) = result else { return }
            CometChatLog.emit(.warning, .session, "call screen join failed", [.errorCode(error.code)])
            Task { @MainActor in self?.joinFailed(error) }
        }
    }

    /// Hangs up from the Kit's side: leaves the session and ends the call.
    public func leave() {
        guard !isSeeded, !state.isOver else { return }
        CometChatLog.emit(.debug, .session, "call screen leaves", [.id(call.sessionID)])
        endedByLocalUser = true
        backend.leave()
        finish()
    }

    func handle(_ event: CallSessionEvent) {
        CometChatLog.emit(.debug, .session, "call screen event", [.state("\(event)"), .id(call.sessionID)])
        switch event {
        case .sessionJoined:
            if state.sessionJoined() { onLifecycle?(.joined) }
        case .sessionLeft, .sessionTimedOut:
            guard call.workflow == .defaultCalling else { return }
            finish()
        case .connectionClosed:
            break   // Android only logs it (VM:402-404); the end is `sessionLeft` (OG-13)
        case .leaveButtonPressed:
            leave()
        case .participantConnected, .participantJoined, .participantLeft:
            break
        }
    }

    private func joinFailed(_ error: CometChatError) {
        guard state.joinFailed(error) else { return }
        subscription?.cancel()
        subscription = nil
        onError?(error)
        onLifecycle?(.ended)
        onEnded?()
    }

    private func finish() {
        guard state.sessionEnded() else { return }
        subscription?.cancel()
        subscription = nil
        if endedByLocalUser, call.workflow == .defaultCalling, let chatCall {
            events.emitCallEvent(.callEnded(call: chatCall.value))
        }
        onLifecycle?(.ended)
        onEnded?()
    }
}
