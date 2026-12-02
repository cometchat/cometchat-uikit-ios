import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif
import CometChatCore

// Where a call's screen appears (plans/ios-uikit-v6-calls/CometChatSwiftUI.md §3). Two
// conventions, as the media viewers have (`MediaViewerPresentation.swift`):
//
//   · `.cometChatCallPresenter()` at the app root — one full-screen cover for whatever call the
//     coordinator holds: the ringing call, its content swapped for the call itself when the
//     callee answers (CA56), or a call answered from CallKit.
//   · a component's own cover — the call buttons', the call log's call-back and the meeting
//     bubble's Join — when no root presenter is installed. Keyed by what that component
//     started, so two components never both present.
//
// The call view is one `UIView` (`OngoingCallStore.containerView`) and can be in one place
// only, so a host's own `CometChatOutgoingCall` / `CometChatOngoingCall` claims its session
// while it is on screen, and the root presenter leaves a claimed call to it.

extension EnvironmentValues {
    /// The coordinator the connected call components use: `CallCoordinator.shared` unless a test
    /// injects its own.
    @Entry package var cometChatCallCoordinator: CallCoordinator? = nil
}

extension CallCoordinator {
    /// The injected coordinator, else `shared`.
    static func resolved(_ injected: CallCoordinator?) -> CallCoordinator { injected ?? .shared }
}

// MARK: - The root presenter

extension View {
    /// Shows the calls the Kit starts or answers full screen over this view. Apply it once, at
    /// the app's root.
    ///
    /// While it is installed (`CallCoordinator.presenterInstalled`) the call buttons, the call
    /// log and the meeting bubble present nothing themselves, so a call never gets two screens.
    /// A ringing call's screen becomes the call's when the callee answers — one cover, its
    /// content swapped. A call your own `CometChatOutgoingCall` or `CometChatOngoingCall` is
    /// showing is left to it.
    public func cometChatCallPresenter() -> some View {
        modifier(CallPresenter())
    }
}

struct CallPresenter: ViewModifier {
    @Environment(\.cometChatCallCoordinator) private var injectedCoordinator

    func body(content: Content) -> some View {
        let coordinator = CallCoordinator.resolved(injectedCoordinator)
        let claims = CallScreenClaims.shared
        let isUp = coordinator.presenterInstalled && Self.call(in: coordinator, claims: claims) != nil
        content
            .onAppear { coordinator.presenterInstalled = true }
            // A full-screen cover takes the view it covers off screen, so this runs when our own
            // cover comes up — which is no reason to stand down. Another one coming up is: the
            // components under it then present their own calls, as nothing can show from here.
            .onDisappear {
                if Self.call(in: coordinator, claims: claims) == nil { coordinator.presenterInstalled = false }
            }
            .fullScreenCover(isPresented: .constant(isUp)) {
                PresentedCallContent(coordinator: coordinator, claims: claims)
                    .environment(\.cometChatCallCoordinator, coordinator)
            }
    }

    /// What the root presenter shows: the ringing call, else the call — unless a host's own
    /// screen is showing it.
    static func call(in coordinator: CallCoordinator, claims: CallScreenClaims) -> CallOrigin? {
        if let outgoing = coordinator.outgoing, !claims.isClaimed(outgoing.state.sessionID, on: coordinator) {
            return .outgoing(outgoing)
        }
        if let ongoing = coordinator.ongoing, !claims.isClaimed(ongoing.call.sessionID, on: coordinator) {
            return .ongoing(ongoing)
        }
        return nil
    }
}

/// The root cover's content. It keeps the last call it showed while the cover comes down, so
/// the screen does not blank under the dismissal.
struct PresentedCallContent: View {
    let coordinator: CallCoordinator
    let claims: CallScreenClaims
    @State private var shown: CallOrigin?

    var body: some View {
        let current = CallPresenter.call(in: coordinator, claims: claims)
        CallOriginScreen(origin: current ?? shown)
            .onChange(of: current?.id, initial: true) { _, _ in
                if let current { shown = current }
            }
    }
}

// MARK: - A component's own cover

/// What a component started: the ringing call it placed, or the meeting it joined.
enum CallOrigin: Identifiable {
    case outgoing(OutgoingCallStore)
    case ongoing(OngoingCallStore)

    var id: ObjectIdentifier {
        switch self {
        case .outgoing(let store): ObjectIdentifier(store)
        case .ongoing(let store): ObjectIdentifier(store)
        }
    }

    /// Still the coordinator's call: the ringing store, the call it became once answered
    /// (CA56), or the meeting.
    @MainActor func isLive(in coordinator: CallCoordinator) -> Bool {
        switch self {
        case .outgoing(let store):
            if coordinator.outgoing === store { return true }
            guard let sessionID = store.state.sessionID, let ongoing = coordinator.ongoing else { return false }
            return ongoing.call.sessionID == sessionID
        case .ongoing(let store):
            return coordinator.ongoing === store
        }
    }
}

/// A component's cover: what it started, while that is the coordinator's call. A class held
/// in `@State`, so a test reads what a default handler did without a window.
@MainActor
@Observable
final class CallCoverState {
    private(set) var origin: CallOrigin?

    /// Shows `origin` — unless a root presenter is installed, which shows it instead.
    func present(_ origin: CallOrigin, on coordinator: CallCoordinator) {
        guard !coordinator.presenterInstalled else { return }
        self.origin = origin
    }

    func clear() { origin = nil }
}

/// Attach **above** a list, never inside a row: a cover on a row is re-created when the row is.
struct ComponentCallCover: ViewModifier {
    let cover: CallCoverState
    let coordinator: CallCoordinator

    func body(content: Content) -> some View {
        let live = cover.origin.flatMap { $0.isLive(in: coordinator) ? $0 : nil }
        content
            // The call ended, or was withdrawn: the cover comes down with it.
            .onChange(of: live == nil) { _, gone in if gone { cover.clear() } }
            .fullScreenCover(item: Binding(get: { live }, set: { if $0 == nil { cover.clear() } })) { origin in
                CallOriginScreen(origin: origin)
                    .environment(\.cometChatCallCoordinator, coordinator)
            }
    }
}

/// The screen for a call a presenter shows.
struct CallOriginScreen: View {
    let origin: CallOrigin?

    var body: some View {
        switch origin {
        case .outgoing(let store)?: CometChatOutgoingCall(presenting: store)
        case .ongoing(let store)?: CometChatOngoingCall(presenting: store)
        case nil: Color.clear
        }
    }
}

// MARK: - Claims

// The registry is Core's `CallScreenClaims`, shared with the UIKit toolkit: in an app that
// mixes the two, a call screen of either toolkit keeps both presenters away from its call.

/// A host's call screen holds its session while it is on screen. A presenter's own screen
/// (`isActive: false`) holds nothing.
struct CallScreenClaim: ViewModifier {
    let sessionID: String?
    let coordinator: CallCoordinator
    let isActive: Bool
    @State private var isOnScreen = false
    @State private var held: String?

    func body(content: Content) -> some View {
        content
            .onAppear { isOnScreen = true; hold(sessionID) }
            .onDisappear { isOnScreen = false; hold(nil) }
            .onChange(of: sessionID) { _, new in if isOnScreen { hold(new) } }
    }

    private func hold(_ id: String?) {
        let next = isActive ? id : nil
        guard next != held else { return }
        let claims = CallScreenClaims.shared
        if let held { claims.release(held, on: coordinator) }
        if let next { claims.claim(next, on: coordinator) }
        held = next
    }
}
