import Foundation
import AppSupport
import CometChatSDK
import CometChatCore

// The User Details screen's SDK calls and live updates, shared by both toolkits' screens
// (UserDetailsScreen.swift, UserDetailsViewController.swift) and by both chat screens' blocked
// bar. What they call is the Kotlin master app's `UserDetailsViewModel` (`uikit-android@fd4ae7b16`,
// `master-app-kotlin/…/appflow/viewmodels/UserDetailsViewModel.kt`) and `MessagesViewModel.unblockUser`.

/// The SDK's callbacks arrive off the main thread, so each call is a `nonisolated` function that
/// resumes a continuation with a boxed result.
enum UserDetailsSDK {
    struct Box<T>: @unchecked Sendable { let value: T }

    /// The user again: Android shows the user it was given, then fetches it (`VM:59-74`).
    nonisolated static func user(uid: String) async -> CometChatSDK.User? {
        await withCheckedContinuation { (continuation: CheckedContinuation<Box<CometChatSDK.User?>, Never>) in
            CometChat.getUser(UID: uid, onSuccess: { continuation.resume(returning: Box(value: $0)) },
                              onError: { _ in continuation.resume(returning: Box(value: nil)) })
        }.value
    }

    /// The one-to-one conversation, or `nil` when there is none. Delete Chat shows only for an
    /// existing one — Android's intent, hiding it with no last message (`UserDetailsActivity.kt:98-102`)
    /// — and the deleted-conversation event carries it, as v5's does (`UserDetailsViewController.swift:378-386`).
    nonisolated static func conversation(uid: String) async -> CometChatSDK.Conversation? {
        await withCheckedContinuation { (continuation: CheckedContinuation<Box<CometChatSDK.Conversation?>, Never>) in
            CometChat.getConversation(conversationWith: uid, conversationType: .user,
                                      onSuccess: { continuation.resume(returning: Box(value: $0)) },
                                      onError: { _ in continuation.resume(returning: Box(value: nil)) })
        }.value
    }

    /// The success callback is the success, as the Kit's own `UsersStore.setBlocked` reads it. Android
    /// also checks the result map for "success" per uid (`VM:84`); the iOS SDK's map is not shaped that
    /// way, and reading it so failed blocks that the server had made.
    nonisolated static func block(uid: String) async -> Bool {
        await withCheckedContinuation { continuation in
            CometChat.blockUsers([uid], onSuccess: { _ in continuation.resume(returning: true) },
                                 onError: { _ in continuation.resume(returning: false) })
        }
    }

    nonisolated static func unblock(uid: String) async -> Bool {
        await withCheckedContinuation { continuation in
            CometChat.unblockUsers([uid], onSuccess: { _ in continuation.resume(returning: true) },
                                   onError: { _ in continuation.resume(returning: false) })
        }
    }

    nonisolated static func deleteConversation(uid: String) async -> Bool {
        await withCheckedContinuation { continuation in
            CometChat.deleteConversation(conversationWith: uid, conversationType: .user,
                                         onSuccess: { _ in continuation.resume(returning: true) },
                                         onError: { _ in continuation.resume(returning: false) })
        }
    }
}

/// What the screen and the chat do once a call succeeds — the state change, then the Kit event that
/// moves the rest of the app (Conversations, Users, the message header, the chat's blocked bar).
@MainActor
enum UserDetailsActions {
    /// Blocks, marks the user, and puts `UserBlocked` on the Kit bus (`VM:80-103`).
    static func block(_ user: CometChatSDK.User) async -> Bool {
        guard let uid = user.uid, await UserDetailsSDK.block(uid: uid) else { return false }
        user.blockedByMe = true
        CometChatEvents.emitUserEvent(.userBlocked(user: user))
        return true
    }

    /// Unblocks and puts `UserUnblocked` on the bus (`VM:105-128`; `MessagesViewModel.unblockUser`).
    static func unblock(_ user: CometChatSDK.User) async -> Bool {
        guard let uid = user.uid, await UserDetailsSDK.unblock(uid: uid) else { return false }
        user.blockedByMe = false
        CometChatEvents.emitUserEvent(.userUnblocked(user: user))
        return true
    }

    /// Deletes the conversation and puts `ConversationDeleted` on the bus with the real conversation,
    /// so the conversations list drops its row and the open chat closes (`VM:130-163`). Android
    /// sends an empty conversation when it has no message, which removes nothing; this sends the
    /// one fetched on opening.
    static func deleteChat(_ conversation: CometChatSDK.Conversation, uid: String) async -> Bool {
        guard await UserDetailsSDK.deleteConversation(uid: uid) else { return false }
        CometChatEvents.emitConversationEvent(.conversationDeleted(conversation: conversation))
        return true
    }
}

/// What the screen shows of a user — one place, so both toolkits say the same thing.
enum UserDetailsText {
    /// Either side's block: the status line and the call buttons go, the banner comes
    /// (`Utils.isBlocked`, `UserDetailsActivity.kt:193-212`).
    static func isBlocked(_ user: CometChatSDK.User) -> Bool { user.blockedByMe || user.hasBlockedMe }

    /// "Online", else the View toolkit's last-seen ladder — Android's `Utils.getLastSeenTime`, and
    /// what the UIKit message header says. `nil` while blocked.
    static func status(_ user: CometChatSDK.User, now: Date = Date()) -> String? {
        guard !isBlocked(user) else { return nil }
        if user.status == .online { return CometChatStrings.online }
        return LastSeenText.viewToolkitParity(for: UserMapper.map(user), formatter: nil,
                                              lastSeenTextFormatter: nil, now: now)
    }

    /// "You have blocked <name>" / "<name> has blocked you" (`UserDetailsActivity.kt:199-211`).
    static func banner(_ user: CometChatSDK.User) -> String? {
        let name = user.name ?? ""
        if user.blockedByMe { return AppStrings.youBlocked(name) }
        if user.hasBlockedMe { return AppStrings.blockedYou(name) }
        return nil
    }

    /// The glyphs' point sizes, one number for both toolkits.
    static let tileIconSize: CGFloat = 20
    static let rowIconSize: CGFloat = 17

    static var title: String { AppStrings.userInfo }
    static var voice: String { AppStrings.voice }
    static var video: String { AppStrings.video }
    static var pinnedMessages: String { AppStrings.pinnedMessages }
    static var block: String { AppStrings.block }
    static var unblock: String { AppStrings.unblock }
    static var deleteChat: String { AppStrings.deleteChat }

    /// The Kotlin master app's confirmations (`strings.xml:100-116`).
    enum Confirmation: String, Identifiable {
        case block, unblock, deleteChat
        var id: String { rawValue }
        var title: String {
            switch self {
            case .block: AppStrings.blockTitle
            case .unblock: AppStrings.unblockTitle
            case .deleteChat: AppStrings.deleteChatTitle
            }
        }
        var message: String {
            switch self {
            case .block: AppStrings.blockMessage
            case .unblock: AppStrings.unblockMessage
            case .deleteChat: AppStrings.deleteChatMessage
            }
        }
        var confirm: String {
            switch self {
            case .block: AppStrings.block
            case .unblock: AppStrings.unblock
            case .deleteChat: AppStrings.delete
            }
        }
        /// The toast after the call: Android's `app_*_success` / `app_*_error`. A deleted chat
        /// closes the screen, so its success says nothing here — the row leaving the list is the answer.
        func toast(succeeded: Bool) -> String? {
            switch (self, succeeded) {
            case (.block, true): AppStrings.userBlocked
            case (.block, false): AppStrings.blockFailed
            case (.unblock, true): AppStrings.userUnblocked
            case (.unblock, false): AppStrings.unblockFailed
            case (.deleteChat, true): nil
            case (.deleteChat, false): AppStrings.deleteFailed
            }
        }
    }

    /// The chat's bar in place of the composer while I have blocked the user (`activity_app_flow_messages.xml:60-125`).
    static var blockedBarMessage: String { AppStrings.blockedBarMessage }
    static var blockedBarButton: String { AppStrings.blockedBarUnblock }
}

/// The screen's live updates: the user's presence from the SDK, for this uid only (`VM:39-53`;
/// v5 rewrote the line for anyone's), and the Kit's block events for this uid, so a block made
/// from the chat's bar shows here too (v5 `UserDetailsViewController.swift:407-422`).
@MainActor
final class UserDetailsListener {
    private var proxy: Proxy?
    private var events: Task<Void, Never>?
    private var listenerID: String?

    func start(uid: String, onChange: @escaping @MainActor (CometChatSDK.User) -> Void) {
        stop()
        let proxy = Proxy(uid: uid) { box in
            Task { @MainActor in onChange(box.value) }
        }
        let id = "sample.userDetails.\(UUID().uuidString)"
        CometChat.addUserListener(id, proxy)
        self.proxy = proxy
        listenerID = id
        let stream = CometChatEvents.shared.userEvents
        events = Task {
            for await event in stream {
                switch event {
                case .userBlocked(let user), .userUnblocked(let user):
                    if user.uid == uid { onChange(user) }
                @unknown default:
                    break
                }
            }
        }
    }

    func stop() {
        if let listenerID { CometChat.removeUserListener(listenerID) }
        listenerID = nil
        proxy = nil
        events?.cancel()
        events = nil
    }

    /// Not main-actor: the SDK calls it from its own queue.
    private final class Proxy: NSObject, CometChatUserDelegate, @unchecked Sendable {
        let uid: String
        let onChange: @Sendable (UserDetailsSDK.Box<CometChatSDK.User>) -> Void

        init(uid: String, onChange: @escaping @Sendable (UserDetailsSDK.Box<CometChatSDK.User>) -> Void) {
            self.uid = uid; self.onChange = onChange
        }

        func onUserOnline(user: CometChatSDK.User) {
            if user.uid == uid { onChange(UserDetailsSDK.Box(value: user)) }
        }

        func onUserOffline(user: CometChatSDK.User) {
            if user.uid == uid { onChange(UserDetailsSDK.Box(value: user)) }
        }
    }
}

/// The chat's own view of the block, for its blocked bar and its call buttons: Android's
/// `MessagesViewModel` hears `UserBlocked` / `UserUnblocked` and redraws (`:131-140`) — and of the
/// chat's end: a deleted conversation, and for a group a deleted or left group, closes it
/// (`:115-165`).
@MainActor
final class ChatBlockWatcher {
    // Cancelled in `deinit` as well as `stop()`: the chat keeps listening while a screen is pushed
    // over it, so its lifetime, not its appearance, ends the subscription.
    nonisolated(unsafe) private var events: Task<Void, Never>?
    nonisolated(unsafe) private var deletions: Task<Void, Never>?

    deinit {
        events?.cancel()
        deletions?.cancel()
    }

    /// - Parameters:
    ///   - onBlockChange: the user, after a block or unblock of this uid from anywhere in the app.
    ///   - onDeleted: this chat's conversation was deleted — Android's chat closes on
    ///     `ConversationDeleted` (`MessagesViewModel.kt:163-164`). Android closes on any; this
    ///     closes only for its own conversation.
    func start(uid: String, onBlockChange: @escaping @MainActor (CometChatSDK.User) -> Void,
               onDeleted: @escaping @MainActor () -> Void) {
        stop()
        let users = CometChatEvents.shared.userEvents
        events = Task {
            for await event in users {
                switch event {
                case .userBlocked(let user), .userUnblocked(let user):
                    if user.uid == uid { onBlockChange(user) }
                @unknown default:
                    break
                }
            }
        }
        let conversations = CometChatEvents.shared.conversationEvents
        deletions = Task {
            for await event in conversations {
                guard case .conversationDeleted(let conversation) = event,
                      conversation.conversationType == .user,
                      (conversation.conversationWith as? CometChatSDK.User)?.uid == uid else { continue }
                onDeleted()
            }
        }
    }

    /// A group chat's end: Android's chat closes on `GroupDeleted`, `GroupLeft` and
    /// `ConversationDeleted` (`MessagesViewModel.kt:115-165`), which Group Details puts on the bus
    /// (``GroupDetailsActions``). Android closes on any; this closes only for its own group, and
    /// for a leave only when I am the one who left.
    func start(guid: String, onClosed: @escaping @MainActor () -> Void) {
        stop()
        let me = CometChat.getLoggedInUser()?.uid
        let groups = CometChatEvents.shared.groupEvents
        events = Task {
            for await event in groups {
                switch event {
                case .groupDeleted(let group) where group.guid == guid:
                    onClosed()
                case .groupLeft(_, let user, let group) where group.guid == guid && user.uid == me:
                    onClosed()
                default:
                    continue
                }
            }
        }
        let conversations = CometChatEvents.shared.conversationEvents
        deletions = Task {
            for await event in conversations {
                guard case .conversationDeleted(let conversation) = event,
                      conversation.conversationType == .group,
                      (conversation.conversationWith as? CometChatSDK.Group)?.guid == guid else { continue }
                onClosed()
            }
        }
    }

    func stop() {
        events?.cancel(); events = nil
        deletions?.cancel(); deletions = nil
    }
}
