import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif

/// **The connected call buttons** — voice and video, starting real calls.
///
/// Owns a `CallButtonsStore` and renders the pure `CometChatUI.CometChatCallButtons`.
/// Behaviour is Android **Compose**'s (`CometChatCallButtons.kt:65-257` on dev-v6):
/// a tap runs `onVoiceCallClick` / `onVideoCallClick` if set, and nothing else;
/// otherwise the store starts the call — a 1:1 call reports to `onCallInitiated`, a
/// group call to `onStartDirectCall`, a failure to `onError`.
///
/// Where those two are not set, the call opens as Android opens its call screens: a 1:1
/// call rings on the outgoing screen (`CallCoordinator.showOutgoing(_:)`), a group call
/// joins its meeting (`joinMeeting`, the session id from the meeting message). The
/// screen is `.cometChatCallPresenter()`'s when it is installed, else these buttons' own.
///
/// Deviation 1 (plan D6) — the buttons render only when something can show the call:
/// `CallingAvailability.isCallScreenAvailable` (the Kit built with the Calls SDK and
/// calling on), or else one of the four callbacks above. Unlike the header's, they make
/// no calling check of their own, as Compose's.
public struct CometChatCallButtons: View {

    @State private var store: CallButtonsStore
    /// The buttons' own cover for the call they started, when no root presenter is installed.
    @State var cover = CallCoverState()
    @Environment(\.cometChatCallCoordinator) private var injectedCoordinator

    private let user: CometChatSDK.User?
    private let group: CometChatSDK.Group?
    private let style: CometChatCallButtonsStyle
    private let hideVoiceCallButton: Bool
    private let hideVideoCallButton: Bool
    private let voiceButtonText: String?
    private let videoButtonText: String?
    private let hideButtonText: Bool
    private let hideButtonIcon: Bool
    private let onVoiceCallClick: ((CometChatSDK.User?, CometChatSDK.Group?) -> Void)?
    private let onVideoCallClick: ((CometChatSDK.User?, CometChatSDK.Group?) -> Void)?
    private let onCallInitiated: ((Call) -> Void)?
    private let onStartDirectCall: ((BaseMessage) -> Void)?
    private let onError: ((CometChatError) -> Void)?

    /// - Parameter store: inject one to seed state or share it. Android's `viewModel`.
    public init(
        store: CallButtonsStore? = nil,
        style: CometChatCallButtonsStyle = .init(),
        user: CometChatSDK.User? = nil,
        group: CometChatSDK.Group? = nil,
        hideVoiceCallButton: Bool = false,
        hideVideoCallButton: Bool = false,
        voiceButtonText: String? = nil,
        videoButtonText: String? = nil,
        hideButtonText: Bool = true,
        hideButtonIcon: Bool = false,
        onVoiceCallClick: ((CometChatSDK.User?, CometChatSDK.Group?) -> Void)? = nil,
        onVideoCallClick: ((CometChatSDK.User?, CometChatSDK.Group?) -> Void)? = nil,
        onCallInitiated: ((Call) -> Void)? = nil,
        onStartDirectCall: ((BaseMessage) -> Void)? = nil,
        onError: ((CometChatError) -> Void)? = nil
    ) {
        _store = State(wrappedValue: store ?? CallButtonsStore())
        // Callbacks reach the store in `body`'s `.task`, not here:
        // `State(wrappedValue:)` keeps only the FIRST init's store.
        self.user = user; self.group = group; self.style = style
        self.hideVoiceCallButton = hideVoiceCallButton; self.hideVideoCallButton = hideVideoCallButton
        self.voiceButtonText = voiceButtonText; self.videoButtonText = videoButtonText
        self.hideButtonText = hideButtonText; self.hideButtonIcon = hideButtonIcon
        self.onVoiceCallClick = onVoiceCallClick; self.onVideoCallClick = onVideoCallClick
        self.onCallInitiated = onCallInitiated; self.onStartDirectCall = onStartDirectCall
        self.onError = onError
    }

    /// Deviation 1: something can show the call.
    var canShowCall: Bool {
        CallingAvailability.isCallScreenAvailable
            || onVoiceCallClick != nil || onVideoCallClick != nil
            || onCallInitiated != nil || onStartDirectCall != nil
    }

    public var body: some View {
        if canShowCall {
            CometChatUI.CometChatCallButtons(
                user: user.map(UserMapper.map), group: group.map(ConversationMapper.map),
                style: style,
                hideVoiceCallButton: hideVoiceCallButton, hideVideoCallButton: hideVideoCallButton,
                voiceButtonText: voiceButtonText, videoButtonText: videoButtonText,
                hideButtonText: hideButtonText, hideButtonIcon: hideButtonIcon,
                onVoiceCallClick: { _, _ in tap(.voice) },
                onVideoCallClick: { _, _ in tap(.video) })
            .modifier(ComponentCallCover(cover: cover, coordinator: coordinator))
            .task {
                // Compose's `LaunchedEffect(user)` / `(group)`.
                if let user { store.set(user: user) }
                if let group { store.set(group: group) }
                store.onEvent = { handle($0) }
                store.onError = { onError?($0) }
                store.start()
            }
            .onChange(of: user?.uid) { _, _ in if let user { store.set(user: user) } }
            .onChange(of: group?.guid) { _, _ in if let group { store.set(group: group) } }
        }
    }

    /// A custom handler replaces the call entirely, as in Compose (`:190-219`).
    func tap(_ kind: CallKind) {
        let custom = kind == .voice ? onVoiceCallClick : onVideoCallClick
        if let custom { custom(store.user, store.group) } else { store.initiateCall(kind) }
    }

    private var coordinator: CallCoordinator { CallCoordinator.resolved(injectedCoordinator) }

    /// Compose's event collector (`:127-166`): the host's callback when set, else the call
    /// opens (Compose's `launchOutgoingCallScreen` / `launchConferenceCallScreen`).
    func handle(_ event: CallButtonsEvent) {
        handle(event, coordinator: coordinator)
    }

    func handle(_ event: CallButtonsEvent, coordinator: CallCoordinator) {
        switch event {
        case .callInitiated(let call):
            if let onCallInitiated { onCallInitiated(call); return }
            cover.present(.outgoing(coordinator.showOutgoing(call)), on: coordinator)
        case .startDirectCall(let message):
            if let onStartDirectCall { onStartDirectCall(message); return }
            // The id the Kit wrote (`sessionID`), not the bubble's `sessionId` (L155).
            guard let meeting = MeetingSession(message) else { return }
            let group = store.group ?? (message.receiver as? CometChatSDK.Group)
            let joined = coordinator.joinMeeting(sessionID: meeting.sessionID, kind: meeting.kind,
                                                 title: group?.name ?? "",
                                                 avatarURL: group?.icon.flatMap(URL.init(string:)))
            cover.present(.ongoing(joined), on: coordinator)
        case .callRejected:
            break
        }
    }
}
