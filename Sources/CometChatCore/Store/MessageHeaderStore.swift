import Foundation
import Observation
import CometChatSDK

/// L2 — owns the message header's live data: the subject, who is typing, and every
/// update to either.
///
/// Android's `CometChatMessageHeaderViewModel` (`chatuikit-core/.../viewmodel/`
/// on dev-v6), behaviour for behaviour — its quirks included:
///
/// * **Presence** updates the user's online state and last-active time — and is
///   ignored while either side has blocked the other (`:193-205`).
/// * **Typing** replaces any earlier typist and clears **1s** after an end — a
///   fixed delay, no policy (`:85`, `:403-424`). It is ignored while the user is
///   blocked, and it is **not** cleared when the subject changes (`:106-125`), so a
///   typing line can follow you into the next chat for up to that second.
/// * **Membership** — five SDK group events replace the group with the event's,
///   member count included (`:209-264`).
/// * **This user's own actions** arrive on the Kit bus: block and unblock, and
///   eight group events (`:313-389`). Ownership and scope changes replace the group
///   but keep the member count, as Android keeps its separate count.
/// * **Reconnect** re-fetches the subject; the last known one stays up meanwhile
///   (`:283`).
///
/// **One deviation (plan §1.0, deviation 2):** every listener and bus subscription
/// is removed when the store is released. Android's View toolkit never removes its
/// own.
///
/// Public, as Android's view model is (plan D13).
@MainActor
@Observable
public final class MessageHeaderStore {

    // MARK: - Published state

    public private(set) var state: MessageHeaderState

    /// The SDK objects behind the subject, so callbacks can speak SDK types.
    public private(set) var sdkUser: CometChatSDK.User?
    public private(set) var sdkGroup: CometChatSDK.Group?

    /// Every failure — a refresh that could not fetch the subject. Android's
    /// `errorEvent`.
    public var onError: ((CometChatError) -> Void)?

    // MARK: - Internals

    /// Android's `TYPING_INDICATOR_DEBOUNCER`.
    static let typingEndDelay: Duration = .seconds(1)

    private let listenerID: String
    private let events: CometChatEvents
    private var proxy: SDKEventProxy?
    private let busSubscriptions = TaskBag()
    private var typingEnd: Task<Void, Never>?
    /// A `let`, so the nonisolated `deinit` can read it.
    private let isSeeded: Bool

    // MARK: - Construction

    /// - Parameters:
    ///   - listenerID: must be unique per live store. Defaults to a fresh UUID.
    ///   - events: the Kit event bus to listen to. Defaults to the shared bus; a
    ///     test passes an isolated one.
    public init(user: CometChatSDK.User,
                listenerID: String = "cometchat.uikit.messageHeader.\(UUID().uuidString)",
                events: CometChatEvents = .shared) {
        self.listenerID = listenerID
        self.events = events
        self.state = MessageHeaderState(subject: .user(UserMapper.map(user)))
        self.sdkUser = user
        self.isSeeded = false
    }

    public init(group: CometChatSDK.Group,
                listenerID: String = "cometchat.uikit.messageHeader.\(UUID().uuidString)",
                events: CometChatEvents = .shared) {
        self.listenerID = listenerID
        self.events = events
        self.state = MessageHeaderState(subject: .group(ConversationMapper.map(group)))
        self.sdkGroup = group
        self.isSeeded = false
    }

    /// A store pinned to a fixed state, with no session and no network.
    ///
    /// Inert: `start()` registers nothing and the refreshes do nothing — left
    /// live, it would fail with no session and report an error a frame after
    /// rendering the fixture.
    public init(seeded state: MessageHeaderState) {
        self.listenerID = "cometchat.uikit.messageHeader.seeded"
        self.events = CometChatEvents()
        self.state = state
        self.isSeeded = true
    }

    deinit {
        // Deviation 2. Not MainActor-isolated; these SDK calls are safe from any
        // thread, and `busSubscriptions` cancels its tasks as it goes.
        guard !isSeeded else { return }
        CometChat.removeUserListener("\(listenerID).user")
        CometChat.removeGroupListener("\(listenerID).group")
        CometChat.removeMessageListener("\(listenerID).message")
        CometChat.removeConnectionListener("\(listenerID).connection")
        CometChatLog.emit(.debug, .listeners, "removed 4 SDK listeners",
                          [.listenerID(listenerID)])
    }

    // MARK: - Subject

    /// Android's `setUser`: the group goes, the typing line stays.
    public func setUser(_ user: CometChatSDK.User) {
        sdkUser = user
        sdkGroup = nil
        state.subject = .user(UserMapper.map(user))
    }

    /// Android's `setGroup`: the user goes, the typing line stays.
    public func setGroup(_ group: CometChatSDK.Group) {
        sdkGroup = group
        sdkUser = nil
        state.subject = .group(ConversationMapper.map(group))
    }

    // MARK: - Lifecycle

    /// Idempotent: safe to call from `.task`, which re-runs on identity change.
    public func start() {
        guard !isSeeded, proxy == nil else { return }

        let proxy = SDKEventProxy(currentUserUID: CometChat.getLoggedInUser()?.uid)
        proxy.onEvent = { [weak self] event in
            Task { @MainActor in self?.apply(event) }
        }
        self.proxy = proxy

        // ONE ID PER LISTENER TYPE (see ConversationsStore.start).
        CometChat.addUserListener("\(listenerID).user", proxy)
        CometChat.addGroupListener("\(listenerID).group", proxy)
        CometChat.addMessageListener("\(listenerID).message", proxy)
        CometChat.addConnectionListener("\(listenerID).connection", proxy)
        CometChatLog.emit(.info, .listeners, "registered 4 SDK listeners",
                          [.listenerID(listenerID), .count(4)])

        subscribeToKitEvents()
    }

    /// Android's `addUIKitLocalEventListeners` (`:306-390`).
    func subscribeToKitEvents() {
        let userEvents = events.userEvents
        let groupEvents = events.groupEvents
        busSubscriptions.add(Task { [weak self] in
            for await event in userEvents { self?.handle(event) }
        })
        busSubscriptions.add(Task { [weak self] in
            for await event in groupEvents { self?.handle(event) }
        })
    }

    // MARK: - Refresh

    /// Re-fetches a user and makes it the subject. Android's `refreshUser`.
    public func refreshUser(uid: String) async {
        guard !isSeeded else { return }
        switch await Self.fetchUser(uid: uid) {
        case .success(let boxed): setUser(boxed.value)
        case .failure(let error): onError?(error)
        }
    }

    /// Re-fetches a group and makes it the subject. Android's `refreshGroup`.
    public func refreshGroup(guid: String) async {
        guard !isSeeded else { return }
        switch await Self.fetchGroup(guid: guid) {
        case .success(let boxed): setGroup(boxed.value)
        case .failure(let error): onError?(error)
        }
    }

    // MARK: - SDK events

    private var currentID: String? { state.user?.id ?? state.group?.id }
    private var userIsBlocked: Bool { state.user?.isBlocked ?? false }

    /// `internal` so tests can drive the event pipeline directly.
    func apply(_ event: SDKEvent) {
        switch event {
        case .presence(let uid, let isOnline, let lastActiveAt, _):
            guard let user = state.user, user.id == uid, !user.isBlocked else { return }
            state.subject = .user(user.settingPresence(isOnline, lastActiveAt: lastActiveAt))

        case .typing(let conversationID, let typist, let isTyping, _):
            guard conversationID == currentID, !userIsBlocked else { return }
            typingEnd?.cancel()
            if isTyping {
                state.typing = TypingState(users: typist.map { [$0] } ?? [])
            } else {
                typingEnd = Task { [weak self] in
                    try? await Task.sleep(for: Self.typingEndDelay)
                    guard !Task.isCancelled else { return }
                    self?.state.typing = nil
                }
            }

        case .groupChanged(let group, let raw):
            guard group.id == state.group?.id else { return }
            sdkGroup = raw.value
            state.subject = .group(group)

        case .reconnected:
            // Android's `refreshMessageHeader`.
            if let uid = state.user?.id { Task { await refreshUser(uid: uid) } }
            if let guid = state.group?.id { Task { await refreshGroup(guid: guid) } }

        case .messageReceived, .messageEdited, .messageDeleted, .messageModerated, .pinSave,
             .receipt, .reaction, .groupAction, .callActivity, .conversationPinned,
             .conversationUnpinned, .conversationUpdated, .connection:
            // Lists' events; listed so a new case is a compile error here.
            break
        }
    }

    // MARK: - Kit bus

    func handle(_ event: CometChatUserEvent) {
        switch event {
        case .userBlocked(let raw), .userUnblocked(let raw):
            guard raw.uid == state.user?.id else { return }
            sdkUser = raw
            state.subject = .user(UserMapper.map(raw))
        }
    }

    func handle(_ event: CometChatGroupEvent) {
        switch event {
        case .membersAdded(_, _, let group, _),
             .memberKicked(_, _, _, let group),
             .memberBanned(_, _, _, let group),
             .memberJoined(_, let group),
             .groupLeft(_, _, let group),
             .memberUnbanned(_, _, _, let group):
            replaceGroup(group, keepingCount: false)
        case .ownershipChanged(let group, _),
             .memberScopeChanged(_, _, _, _, let group):
            // Android replaces the group but not its separate member count.
            replaceGroup(group, keepingCount: true)
        case .groupCreated, .groupDeleted:
            break
        }
    }

    private func replaceGroup(_ raw: CometChatSDK.Group, keepingCount: Bool) {
        guard let current = state.group, raw.guid == current.id else { return }
        var group = ConversationMapper.map(raw)
        if keepingCount {
            group = ChatGroup(id: group.id, name: group.name, avatarURL: group.avatarURL,
                              type: group.type, membersCount: current.membersCount,
                              hasJoined: group.hasJoined, scope: group.scope,
                              ownerUID: group.ownerUID)
        }
        sdkGroup = raw
        state.subject = .group(group)
    }
}

// MARK: - SDK bridges

/// `nonisolated` **deliberately** — see the matching extension on
/// `ConversationsStore` for the libdispatch trap this avoids.
extension MessageHeaderStore {

    nonisolated static func fetchUser(uid: String) async -> Result<SDKBox<CometChatSDK.User>, CometChatError> {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.getUser(UID: uid, onSuccess: { user in
                resumed.once {
                    if let user { continuation.resume(returning: .success(SDKBox(user))) }
                    else { continuation.resume(returning: .failure(.unknown)) }
                }
            }, onError: { error in
                resumed.once { continuation.resume(returning: .failure(CometChatError(error))) }
            })
        }
    }

    nonisolated static func fetchGroup(guid: String) async -> Result<SDKBox<CometChatSDK.Group>, CometChatError> {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.getGroup(GUID: guid, onSuccess: { group in
                resumed.once { continuation.resume(returning: .success(SDKBox(group))) }
            }, onError: { error in
                resumed.once { continuation.resume(returning: .failure(CometChatError(error))) }
            })
        }
    }
}

// MARK: - Value-type conveniences

private extension ChatUser {
    func settingPresence(_ isOnline: Bool, lastActiveAt: Date?) -> Self {
        Self(id: id, name: name, avatarURL: avatarURL, isOnline: isOnline,
             isBlockedByMe: isBlockedByMe, hasBlockedMe: hasBlockedMe,
             lastActiveAt: lastActiveAt ?? self.lastActiveAt, isAgentic: isAgentic)
    }
}
