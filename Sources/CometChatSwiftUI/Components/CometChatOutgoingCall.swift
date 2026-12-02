import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif
import CometChatCore

/// **The outgoing-call screen** — Compose's `CometChatOutgoingCall` (CO:94-114), for a call the
/// call buttons placed.
///
/// Renders the pure `CometChatUI.CometChatOutgoingCall` over an `OutgoingCallStore`: the
/// coordinator's when it is ringing this call, otherwise one registered through
/// `CallCoordinator.showOutgoing(_:)` — so the ring timer, the withdrawal and the answer are the
/// coordinator's, whichever screen shows them.
///
/// ```swift
/// CometChatCallButtons(user: user, onCallInitiated: { call in ringing = call })
///     .fullScreenCover(item: $ringing, onDismiss: { CallCoordinator.shared.outgoingDismissed() }) { call in
///         CometChatOutgoingCall(call: call)
///     }
/// ```
///
/// * **The end button** cancels the call; `onEndCallClick` replaces that entirely (ledger CA34)
///   — the call keeps ringing until you end it. `endCallView` is still the end button.
/// * **When the callee answers**, with `onCallAccepted` unset, this screen becomes the call
///   (`CometChatOngoingCall`'s content, in place — CA56). With it set you take the call: the
///   coordinator's join keeps running, and `CometChatOngoingCall(sessionId:callType:)` picks it
///   up.
/// * **When it is over** — cancelled, rejected, unanswered, failed, or the call it became has
///   ended — `onBack` runs; with none, the screen dismisses itself.
/// * **Withdrawing** is explicit: the end button, or the presenter taking the screen down
///   through `CallCoordinator.outgoingDismissed()`. A screen merely going off screen — a push over
///   it, a tab switch — leaves the call ringing. If you present this screen yourself, withdraw
///   from your own dismissal, as in the example above.
/// * **The screen stays on** while the call is placed and rings; in the call, the Calls SDK keeps
///   it on.
///
/// No ring-back tone in this cut (plan D15), so no sound parameters. `callSettingsBuilder` is
/// reported through `onError` (CA35): the call buttons placed this call, and placing it fixed
/// its settings (surface §6).
///
/// Shares its name with the pure component in `CometChatUI`; a file importing both qualifies.
public struct CometChatOutgoingCall: View {

    // Data
    private let call: Call?
    private let store: OutgoingCallStore?
    private let callSettingsBuilder: Any?
    private let imageSource: any ImageSource
    // The pure surface
    private let style: CometChatOutgoingCallStyle
    private let titleView: ((Call) -> AnyView)?
    private let subtitleView: ((Call) -> AnyView)?
    private let avatarView: ((Call) -> AnyView)?
    private let endCallView: ((Call) -> AnyView)?
    // Callbacks
    private let onEndCallClick: ((Call) -> Void)?
    private let onError: ((CometChatError) -> Void)?
    private let onBack: (() -> Void)?
    private let onCallAccepted: ((Call) -> Void)?
    /// Shown by a presenter, which owns the screen's lifetime: it claims nothing and never
    /// dismisses itself.
    private let isPresented: Bool

    /// The store this screen found or registered for `call`. Kept once found: when the callee
    /// answers the coordinator lets its ringing store go, and the screen still needs it.
    @State private var attached: OutgoingCallStore?
    /// The call this screen became when the callee answered (CA56).
    @State private var answered: OngoingCallStore?
    @State private var reportedSettings = false
    @State private var reportedAcceptance = false
    /// The screen kept on while the call is placed and rings (OC-6); calls-core keeps it on in
    /// the call.
    @State private var keepAwake = CallKeepAwake.Hold()
    @Environment(\.cometChatCallCoordinator) private var injectedCoordinator
    @Environment(\.dismiss) private var dismiss

    /// - Parameters:
    ///   - call: the placed call — `CallButtonsEvent.callInitiated`'s, or `onCallInitiated`'s.
    ///   - store: the call's store — Compose's `viewModel`. By default the coordinator's.
    ///   - titleView / subtitleView / avatarView: replace the name, the status line, the avatar.
    ///   - endCallView: replaces the end button's look; a tap on it still ends the call.
    ///   - onEndCallClick: replaces the cancel (CA34).
    ///   - onBack: the screen is done with — Compose's `onBackPress`, which it calls when the
    ///     call is rejected. Unset, the screen dismisses itself.
    ///   - onCallAccepted: the callee answered and you take the call. Unset, this screen becomes
    ///     the call.
    ///   - imageSource: defaults to a shared cached loader.
    public init(
        call: Call,
        store: OutgoingCallStore? = nil,
        style: CometChatOutgoingCallStyle = .init(),
        callSettingsBuilder: Any? = nil,
        imageSource: any ImageSource = CometChatSharedImageSource(),
        titleView: ((Call) -> AnyView)? = nil,
        subtitleView: ((Call) -> AnyView)? = nil,
        avatarView: ((Call) -> AnyView)? = nil,
        endCallView: ((Call) -> AnyView)? = nil,
        onEndCallClick: ((Call) -> Void)? = nil,
        onError: ((CometChatError) -> Void)? = nil,
        onBack: (() -> Void)? = nil,
        onCallAccepted: ((Call) -> Void)? = nil
    ) {
        self.call = call; self.store = store; self.callSettingsBuilder = callSettingsBuilder
        self.imageSource = imageSource; self.style = style
        self.titleView = titleView; self.subtitleView = subtitleView
        self.avatarView = avatarView; self.endCallView = endCallView
        self.onEndCallClick = onEndCallClick; self.onError = onError
        self.onBack = onBack; self.onCallAccepted = onCallAccepted
        self.isPresented = false
    }

    /// A presenter's screen for the coordinator's ringing call — possibly one still being placed,
    /// which has no `Call` yet (the call log's call-back).
    init(presenting store: OutgoingCallStore) {
        self.call = nil; self.store = store; self.callSettingsBuilder = nil
        self.imageSource = CometChatSharedImageSource(); self.style = .init()
        self.titleView = nil; self.subtitleView = nil; self.avatarView = nil; self.endCallView = nil
        self.onEndCallClick = nil; self.onError = nil; self.onBack = nil; self.onCallAccepted = nil
        self.isPresented = true
    }

    public var body: some View {
        let coordinator = CallCoordinator.resolved(injectedCoordinator)
        let ringing = store ?? attached ?? coordinatorStore(in: coordinator)
        Group {
            if let answered {
                CometChatOngoingCall(presenting: answered, onCallEnded: { done() })
            } else {
                pureScreen(ringing)
            }
        }
        .cometChatImageSource(imageSource)
        .task(id: call?.sessionID) { connect(in: coordinator) }
        .onChange(of: ringing?.state, initial: true) { _, state in
            guard let ringing, case .joined(let sessionID)? = state else { return }
            accepted(ringing, sessionID: sessionID, in: coordinator)
        }
        .onChange(of: ringing?.shouldDismiss == true, initial: true) { _, shouldDismiss in
            if shouldDismiss, let ringing { over(ringing, in: coordinator) }
        }
        // Only an explicit end withdraws the call (OC-4): the end button, the call being over, or
        // the presenter's dismissal through `CallCoordinator.outgoingDismissed()`. Disappearing is
        // not one — a push over the screen or a tab switch would end a call still ringing.
        .onChange(of: ringing?.state.keepsScreenOn == true, initial: true) { _, on in
            keepAwake.set(on, handingOff: ringing?.state.isAnswered == true)
        }
        // A presenter swaps the answered call's screen in, so this one goes: still a hand-off.
        .onDisappear { keepAwake.set(false, handingOff: answered != nil || ringing?.state.isAnswered == true) }
        .onAppear { keepAwake.set(ringing?.state.keepsScreenOn == true) }
        .modifier(CallScreenClaim(sessionID: call?.sessionID, coordinator: coordinator, isActive: !isPresented))
    }

    /// The pure screen over `ringing`, or over the call itself for the frame before the store
    /// is found.
    func pureScreen(_ ringing: OutgoingCallStore?) -> CometChatUI.CometChatOutgoingCall {
        let shown = ringing?.call ?? call
        return CometChatUI.CometChatOutgoingCall(
            state: ringing?.state ?? Self.placeholderState(call),
            callee: ringing?.callee ?? Self.callee(of: call),
            kind: ringing?.kind ?? Self.kind(of: call),
            style: style,
            titleView: Self.slot(titleView, shown),
            subtitleView: Self.slot(subtitleView, shown),
            avatarView: Self.slot(avatarView, shown),
            endCallView: Self.slot(endCallView, shown),
            onEndCallClick: { endCallClicked(ringing, call: shown) })
    }

    /// The end button: `onEndCallClick` instead of the cancel, when set (CA34).
    func endCallClicked(_ ringing: OutgoingCallStore?, call shown: Call?) {
        if let onEndCallClick, let shown {
            onEndCallClick(shown)
        } else {
            ringing?.cancel()
        }
    }

    /// The coordinator's ringing store, when it is this call.
    func coordinatorStore(in coordinator: CallCoordinator) -> OutgoingCallStore? {
        guard let sessionID = call?.sessionID, let outgoing = coordinator.outgoing,
              outgoing.state.sessionID == sessionID else { return nil }
        return outgoing
    }

    /// Finds the store, or registers one through the coordinator, and wires `onError`.
    func connect(in coordinator: CallCoordinator) {
        if callSettingsBuilder != nil, !reportedSettings {
            reportedSettings = true
            onError?(.callSettingsTooLate)
        }
        let ringing: OutgoingCallStore
        if let store {
            // `start` is idempotent: the coordinator's store has started; a store of the host's
            // own starts ringing here, and its answer is joined in `accepted`.
            store.start()
            ringing = store
        } else if let found = attached ?? coordinatorStore(in: coordinator) {
            ringing = found
            attached = found
        } else if let call {
            ringing = coordinator.showOutgoing(call)
            attached = ringing
        } else {
            return
        }
        if let onError { ringing.onError = onError }
    }

    /// The callee answered: the host takes the call, or this screen becomes it (CA56). The
    /// coordinator has joined its own store's call already; anyone else's is joined here,
    /// through it.
    func accepted(_ ringing: OutgoingCallStore, sessionID: String, in coordinator: CallCoordinator) {
        if let onCallAccepted {
            guard !reportedAcceptance, let accepted = ringing.call ?? call else { return }
            reportedAcceptance = true
            onCallAccepted(accepted)
            return
        }
        guard answered == nil else { return }
        if let ongoing = coordinator.ongoing, ongoing.call.sessionID == sessionID {
            answered = ongoing
        } else {
            answered = coordinator.join(sessionID: sessionID, kind: ringing.kind, workflow: .defaultCalling,
                                        title: ringing.callee.name, avatarURL: ringing.callee.avatarURL)
        }
    }

    /// `shouldDismiss`: the ringing call is over. The coordinator lets it go, and so does the
    /// screen.
    func over(_ ringing: OutgoingCallStore, in coordinator: CallCoordinator) {
        withdraw(ringing, in: coordinator)
        done()
    }

    func withdraw(_ ringing: OutgoingCallStore, in coordinator: CallCoordinator) {
        if coordinator.outgoing === ringing {
            coordinator.outgoingDismissed()
        } else {
            ringing.screenGone()
        }
    }

    /// The screen is done with: `onBack`, else it dismisses itself. A presenter takes its own
    /// cover down, from the coordinator's state.
    func done() {
        guard !isPresented else { return }
        if let onBack { onBack() } else { dismiss() }
    }

    // MARK: - Before the store is found

    static func placeholderState(_ call: Call?) -> OutgoingCallState {
        guard let sessionID = call?.sessionID else { return .initiating }
        return .ringing(sessionID: sessionID, remoteConnected: false)
    }

    /// Who is called, as `OutgoingCallStore` reads it.
    static func callee(of call: Call?) -> ChatCallParty {
        guard let call else { return ChatCallParty(id: "", name: "") }
        let user = call.receiver as? CometChatSDK.User
        return ChatCallParty(id: user?.uid ?? call.receiverUid, name: user?.name ?? "",
                             avatarURL: user?.avatar.flatMap(URL.init(string:)))
    }

    /// From the message type, not `callType`, which traps on a call built locally (traps.md).
    static func kind(of call: Call?) -> CallKind {
        call?.messageType == .video ? .video : .voice
    }

    /// A `Call` slot as the pure screen's: the slot sees the call, not the screen's values.
    static func slot<Value>(_ slot: ((Call) -> AnyView)?, _ call: Call?) -> ((Value) -> AnyView)? {
        guard let slot, let call else { return nil }
        return { _ in slot(call) }
    }
}
