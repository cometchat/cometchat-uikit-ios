import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif
import CometChatCore

/// **The call screen** — Compose's `CometChatOngoingCall` (CG:68-78): the Calls SDK's own call
/// view, with the Kit's chrome (`OngoingCallChrome`) over it while it connects and if it fails.
///
/// The call view belongs to Core's `OngoingCallStore`, which joins the moment it starts —
/// before any screen exists. This screen finds the call and shows its view:
///
/// 1. `store`, when you pass one; it is handed to `CallCoordinator` if it is not its call yet;
/// 2. otherwise the coordinator's call when it is `sessionId` — a ringing call the callee
///    answered, a meeting, a call answered from CallKit;
/// 3. otherwise it joins `sessionId` **through the coordinator**, as every join goes, so the
///    push adapter can tell CallKit about it (with the adapter installed, there is no audio
///    otherwise).
///
/// ```swift
/// CometChatOngoingCall(sessionId: call.sessionID ?? "", callType: .video,
///                      onCallEnded: { dismiss() })
/// ```
///
/// Leaving the screen does not end the call. `onCallEnded` fires once when the call is over or
/// could not be joined (plan D16); with none, the screen dismisses itself.
///
/// `callSettingsBuilder` is the Calls SDK's `SessionSettingsBuilder`, typed `Any` so this API
/// names no Calls SDK type (plan D12). It applies only when this screen itself joins a meeting
/// (`callWorkFlow: .directCalling`); every other call's settings are already fixed — placed or
/// prepared with them — so there it is reported once through `onError` (ledger CA35) rather
/// than ignored.
///
/// Shares its name with nothing in `CometChatUI`, whose part of this screen is
/// `OngoingCallChrome`.
public struct CometChatOngoingCall: View {

    // Data
    private let sessionId: String
    private let callType: CallKind
    private let store: OngoingCallStore?
    private let callWorkFlow: CallWorkFlow
    private let callSettingsBuilder: Any?
    // The pure surface
    private let style: CometChatOngoingCallStyle
    // Callbacks
    private let onCallEnded: (() -> Void)?
    private let onError: ((CometChatError) -> Void)?
    /// Shown by a presenter, which owns the screen's lifetime: it claims nothing and never
    /// dismisses itself.
    private let isPresented: Bool

    /// The call this screen found or joined. Kept once found: when the call ends the
    /// coordinator lets it go, and the screen still shows it until it comes down.
    @State private var attached: OngoingCallStore?
    @State private var missingSession = false
    @State private var reportedSettings = false
    @Environment(\.cometChatCallCoordinator) private var injectedCoordinator
    @Environment(\.dismiss) private var dismiss

    /// - Parameters:
    ///   - sessionId: the call's session — `Call.sessionID`, or a meeting's id.
    ///   - callType: voice or video. Compose's `callType` string, as a value.
    ///   - store: the call's store — Compose's `viewModel`. By default the coordinator's call for
    ///     `sessionId`, or a join of it.
    ///   - callWorkFlow: `.defaultCalling` for a ringing 1:1 call, which ends when the session
    ///     does; `.directCalling` for a meeting, which ends only from its own leave button.
    public init(
        sessionId: String,
        callType: CallKind,
        store: OngoingCallStore? = nil,
        callWorkFlow: CallWorkFlow = .defaultCalling,
        callSettingsBuilder: Any? = nil,
        style: CometChatOngoingCallStyle = .init(),
        onCallEnded: (() -> Void)? = nil,
        onError: ((CometChatError) -> Void)? = nil
    ) {
        self.sessionId = sessionId; self.callType = callType; self.store = store
        self.callWorkFlow = callWorkFlow; self.callSettingsBuilder = callSettingsBuilder
        self.style = style
        self.onCallEnded = onCallEnded; self.onError = onError
        self.isPresented = false
    }

    /// A presenter's screen for the coordinator's call. `onCallEnded` is the outgoing screen's,
    /// when it became this one (CA56).
    init(presenting store: OngoingCallStore, onCallEnded: (() -> Void)? = nil) {
        self.sessionId = store.call.sessionID; self.callType = store.call.kind; self.store = store
        self.callWorkFlow = store.call.workflow; self.callSettingsBuilder = nil
        self.style = .init()
        self.onCallEnded = onCallEnded; self.onError = nil
        self.isPresented = true
    }

    public var body: some View {
        let coordinator = CallCoordinator.resolved(injectedCoordinator)
        let current = attached ?? existing(in: coordinator)
        ZStack {
            if let current {
                CallContainerView(store: current).ignoresSafeArea()
                OngoingCallChrome(state: current.state, style: style.withoutContainer)
            } else if missingSession {
                OngoingCallChrome(state: .failed(.missingCallSession), style: style.withoutContainer)
            } else {
                // The first frame, before the screen has found its call.
                OngoingCallChrome(state: .connecting, style: style.withoutContainer)
            }
        }
        // The background behind the call and the corners around all of it (OG-6, OG-7).
        .modifier(OngoingCallScreenFrame(style: style))
        .task(id: AttachKey(sessionID: sessionId, store: store.map(ObjectIdentifier.init))) {
            attach(in: coordinator)
        }
        .onChange(of: current?.state.isOver == true, initial: true) { _, isOver in
            guard isOver else { return }
            // A failed join was reported through `onError`; it is not a call that ended (OG-14,
            // as Compose): the screen comes down without `onCallEnded`.
            if case .failed? = current?.state { failed() } else { ended() }
        }
        .modifier(CallScreenClaim(sessionID: sessionId, coordinator: coordinator, isActive: !isPresented))
    }

    struct AttachKey: Equatable {
        let sessionID: String
        let store: ObjectIdentifier?
    }

    /// The call this screen shows without joining anything: the one passed, or the
    /// coordinator's for this session.
    func existing(in coordinator: CallCoordinator) -> OngoingCallStore? {
        if let store { return store }
        guard let ongoing = coordinator.ongoing, ongoing.call.sessionID == sessionId,
              !ongoing.state.isOver else { return nil }
        return ongoing
    }

    /// Finds the call — or joins it, through the coordinator — and wires the callbacks.
    func attach(in coordinator: CallCoordinator) {
        let call: OngoingCallStore
        var settingsApplied = false
        // No session to join: reported, then the screen comes down, as UIKit's (OG-4, D16).
        guard store != nil || !sessionId.isEmpty else {
            if !missingSession {
                missingSession = true
                onError?(.missingCallSession)
                failed()
            }
            return
        }
        if let store {
            coordinator.adopt(store)
            call = store
        } else if let found = existing(in: coordinator) {
            call = found
        } else {
            // Only a meeting this screen joins itself has settings left to apply (surface §6).
            settingsApplied = callWorkFlow == .directCalling
            call = coordinator.join(sessionID: sessionId, kind: callType, workflow: callWorkFlow,
                                    settings: settingsApplied ? callSettingsBuilder : nil, onError: onError)
        }
        if callSettingsBuilder != nil, !settingsApplied, !reportedSettings {
            reportedSettings = true
            onError?(.callSettingsTooLate)
        }
        // Only when there is a handler: a presenter's screen over the same store must not clear
        // the host's.
        if let onError { call.onError = onError }
        attached = call
    }

    /// The call could not be had — a failed join, or no session: the screen takes itself down,
    /// with no `onCallEnded`.
    func failed() {
        if !isPresented { dismiss() }
    }

    /// Once per call: `onCallEnded`, else the screen takes itself down.
    func ended() {
        if let onCallEnded {
            onCallEnded()
        } else if !isPresented {
            dismiss()
        }
    }
}
