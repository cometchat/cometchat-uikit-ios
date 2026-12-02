import Foundation
import Observation
import CometChatSDK
import CometChatCore

/// User Details' state and what it does — the Kotlin master app's `UserDetailsViewModel`
/// (`uikit-android@fd4ae7b16`, `master-app-kotlin/…/appflow/viewmodels/UserDetailsViewModel.kt`).
/// Both toolkits' screens draw it: UserDetailsScreen.swift observes it, and
/// UserDetailsViewController.swift redraws on `onChange`.
@MainActor
@Observable
final class UserDetailsViewModel {
    /// The SDK user is a reference: a block changes it in place and a live update replaces it, so
    /// the screens redraw on ``revision``, which every change bumps.
    private(set) var user: CometChatSDK.User
    /// The conversation Delete Chat deletes; no row while there is none.
    private(set) var conversation: CometChatSDK.Conversation?
    private(set) var revision = 0
    /// A block, an unblock or a delete is under way.
    private(set) var isActing = false

    /// Called after every change, for a UIKit screen, which does not observe.
    @ObservationIgnored var onChange: (() -> Void)?

    /// A fixture for the UI tests: no fetch, no listener, no SDK.
    @ObservationIgnored let isSeeded: Bool
    /// The clock the status line reads. A seeded screen pins it, so both toolkits format the same instant.
    @ObservationIgnored let now: () -> Date
    @ObservationIgnored private let listener = UserDetailsListener()

    /// - Parameters:
    ///   - conversation: the chat with the user, when the caller already has it. Fetched on opening
    ///     otherwise.
    ///   - seeded: a fixture screen for the UI tests — no fetch, no listener, no SDK.
    init(user: CometChatSDK.User, conversation: CometChatSDK.Conversation? = nil, seeded: Bool = false,
         now: @escaping () -> Date = Date.init) {
        self.user = user
        self.conversation = conversation
        isSeeded = seeded
        self.now = now
    }

    var banner: String? { UserDetailsText.banner(user) }
    var status: String? { UserDetailsText.status(user, now: now()) }

    /// Android hides both while either side has blocked (`UserDetailsActivity.kt:193-212`), and the
    /// Kit's rule: only where a call screen can show the call.
    var showsCallButtons: Bool {
        !UserDetailsText.isBlocked(user) && (isSeeded || CallingAvailability.isCallScreenAvailable)
    }

    /// Listens for the user's presence and block events, and fetches the user again — Android does
    /// on opening (`VM:59-74`); the conversation decides Delete Chat.
    func start() async {
        guard !isSeeded, let uid = user.uid else { return }
        listener.start(uid: uid) { [weak self] updated in
            self?.user = updated
            self?.changed()
        }
        async let fresh = UserDetailsSDK.user(uid: uid)
        async let found = UserDetailsSDK.conversation(uid: uid)
        let (user, conversation) = await (fresh, found)
        if let user { self.user = user }
        if let conversation { self.conversation = conversation }
        changed()
    }

    func stop() { listener.stop() }

    /// Places the call and rings it on the Kit's outgoing screen, as Android's `startCall` and
    /// `launchOutgoingCallScreen` do — through the call presenter the Sample installs.
    func call(_ kind: CallKind) {
        guard !isSeeded else { return }
        CallCoordinator.shared.placeCall(to: user, kind: kind)
    }

    /// Block, unblock or delete; returns Android's toast for the outcome. After a delete the chat
    /// underneath closes on the deleted-conversation event (ChatBlockWatcher) and takes this screen
    /// with it, landing on the list as Android and v5 do — one close, not two racing.
    func act(_ what: UserDetailsText.Confirmation) async -> String? {
        guard !isSeeded else { return nil }
        isActing = true
        onChange?()
        let user = user
        let conversation = conversation
        let succeeded: Bool
        switch what {
        case .block: succeeded = await UserDetailsActions.block(user)
        case .unblock: succeeded = await UserDetailsActions.unblock(user)
        case .deleteChat:
            if let conversation, let uid = user.uid {
                succeeded = await UserDetailsActions.deleteChat(conversation, uid: uid)
            } else {
                succeeded = false
            }
        }
        isActing = false
        if succeeded, what == .deleteChat { self.conversation = nil }
        changed()
        return what.toast(succeeded: succeeded)
    }

    private func changed() {
        revision += 1
        onChange?()
    }
}
