import SwiftUI
import CometChatSwiftUI
import CometChatCore
import CometChatSDK
import AppSupport

// The sample app's group flows — the screens Android's Kotlin sample app has around the two
// Kit lists (`sample-app-kotlin/…/ui/groups/` at `master-v6`), with its words:
//
//   Create group          the sheet behind the groups list's bar button
//   Join with a password  the sheet a password group opens
//   Group details         opened from the chat header's "View details"
//     View Members        `CometChatGroupMembers`
//     Add Members         `CometChatUsers` in multiple selection, and an "Add Members" button
//     Banned Members      the first 30, each with an unban
//     Leave / Delete Chat / Delete and Exit, each behind a confirmation
//
// They are written once, in SwiftUI, and both toolkit tabs present them.
//
// Not Android's: the create button is disabled while its request runs (Android's is not, and a
// second tap creates a second group), and a password typed for "Protected" is not sent once
// the type is switched back.

// MARK: - SDK calls

/// The SDK's callbacks arrive off the main thread, so each call is a `nonisolated` function
/// that resumes a continuation with a boxed result.
enum GroupFlowsSDK {
    struct Box<T>: @unchecked Sendable { let value: T }
    struct Failure: Error, Sendable {
        let message: String
        init(_ exception: CometChatException?) {
            let text = exception?.errorDescription ?? ""
            message = text.isEmpty ? AppStrings.errorTryAgain : text
        }
    }
    typealias Answer<T> = Result<Box<T>, Failure>

    /// - Parameter kind: "public", "private" or "password" — a string, because the SDK's
    ///   own enum is not `Sendable`.
    nonisolated static func create(name: String, kind: String, password: String?) async -> Answer<CometChatSDK.Group> {
        await withCheckedContinuation { continuation in
            let type: CometChat.groupType = kind == "private" ? .private : kind == "password" ? .password : .public
            // Android's guid: the time of the tap, in milliseconds.
            let guid = String(Int(Date().timeIntervalSince1970 * 1000))
            let group = CometChatSDK.Group(guid: guid, name: name, groupType: type, password: password)
            CometChat.createGroup(group: group) { created in
                continuation.resume(returning: .success(Box(value: created)))
            } onError: { error in
                continuation.resume(returning: .failure(Failure(error)))
            }
        }
    }

    nonisolated static func group(guid: String) async -> Answer<CometChatSDK.Group> {
        await withCheckedContinuation { continuation in
            CometChat.getGroup(GUID: guid) { found in
                continuation.resume(returning: .success(Box(value: found)))
            } onError: { error in
                continuation.resume(returning: .failure(Failure(error)))
            }
        }
    }

    nonisolated static func leave(guid: String) async -> Answer<Void> {
        await withCheckedContinuation { continuation in
            CometChat.leaveGroup(GUID: guid) { _ in
                continuation.resume(returning: .success(Box(value: ())))
            } onError: { error in
                continuation.resume(returning: .failure(Failure(error)))
            }
        }
    }

    nonisolated static func delete(guid: String) async -> Answer<Void> {
        await withCheckedContinuation { continuation in
            CometChat.deleteGroup(GUID: guid) { _ in
                continuation.resume(returning: .success(Box(value: ())))
            } onError: { error in
                continuation.resume(returning: .failure(Failure(error)))
            }
        }
    }

    nonisolated static func deleteChat(guid: String) async -> Answer<Void> {
        await withCheckedContinuation { continuation in
            CometChat.deleteConversation(conversationWith: guid, conversationType: .group) { _ in
                continuation.resume(returning: .success(Box(value: ())))
            } onError: { error in
                continuation.resume(returning: .failure(Failure(error)))
            }
        }
    }

    /// The group's conversation, or `nil` when there is none — what Delete Chat's event carries.
    nonisolated static func conversation(guid: String) async -> Box<CometChatSDK.Conversation?> {
        await withCheckedContinuation { continuation in
            CometChat.getConversation(conversationWith: guid, conversationType: .group,
                                      onSuccess: { continuation.resume(returning: Box(value: $0)) },
                                      onError: { _ in continuation.resume(returning: Box(value: nil)) })
        }
    }

    /// The first 30 banned members, as Android fetches them: one page, no search.
    nonisolated static func banned(guid: String) async -> Answer<[CometChatSDK.GroupMember]> {
        await withCheckedContinuation { continuation in
            let request = BannedGroupMembersRequest.BannedGroupMembersRequestBuilder(guid: guid).set(limit: 30).build()
            request.fetchNext { members in
                _ = request
                continuation.resume(returning: .success(Box(value: members)))
            } onError: { error in
                continuation.resume(returning: .failure(Failure(error)))
            }
        }
    }

    nonisolated static func unban(uid: String, guid: String) async -> Answer<Void> {
        await withCheckedContinuation { continuation in
            CometChat.unbanGroupMember(UID: uid, GUID: guid) { _ in
                continuation.resume(returning: .success(Box(value: ())))
            } onError: { error in
                continuation.resume(returning: .failure(Failure(error)))
            }
        }
    }

    /// Adds members as participants. Answers with the uids the server says it added.
    nonisolated static func add(_ boxed: Box<[CometChatSDK.GroupMember]>, guid: String) async -> Answer<[String]> {
        let members = boxed.value
        let uids = members.compactMap(\.uid)
        return await withCheckedContinuation { continuation in
            CometChat.addMembersToGroup(guid: guid, groupMembers: members) { result in
                let added = uids.filter { ((result[$0] as? String) ?? "") == "success" }
                continuation.resume(returning: .success(Box(value: added)))
            } onError: { error in
                continuation.resume(returning: .failure(Failure(error)))
            }
        }
    }
}

// MARK: - Shared pieces

private enum GroupFlowsLook {
    static let primary = Color(red: 0x68 / 255, green: 0x52 / 255, blue: 0xD6 / 255)
    static let error = Color(red: 0xF4 / 255, green: 0x4C / 255, blue: 0x49 / 255)

    static func members(_ count: Int) -> String { AppStrings.membersCount(count) }

    @MainActor static func avatar(_ group: CometChatSDK.Group, size: CGFloat) -> some View {
        CometChatAvatar(title: group.name ?? "", url: group.icon.flatMap(URL.init(string:)), size: size,
                        backgroundColor: primary.opacity(0.6), textColor: .white,
                        font: .system(size: size * 0.4, weight: .bold))
            .cometChatImageSource(CometChatSharedImageSource())
    }
}

/// The sheets' one button: its label, or a spinner while the request runs.
private struct GroupFlowsButton: View {
    let title: String
    let isLoading: Bool
    var color: Color = GroupFlowsLook.primary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if isLoading { ProgressView().tint(.white) } else { Text(verbatim: title).font(.body.weight(.medium)) }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity).frame(height: 44)
            .background(color, in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .disabled(isLoading)
    }
}

// MARK: - Create group

/// The longest group name the server takes (100 characters). A longer one is refused with an
/// error the user cannot act on, so the field stops at the limit and says why.
enum GroupNameLimit {
    static let maxLength = 100
    static var message: String { AppSupportStrings.groupNameTooLong(maxLength: maxLength) }
    /// "12/100" under the field, in the app's digits.
    static func counter(_ count: Int) -> String { AppSupportStrings.groupNameCounter(count: count, maxLength: maxLength) }
}

struct CreateGroupSheet: View {
    let onCreated: (CometChatSDK.Group) -> Void

    private enum Kind: CaseIterable {
        case `public`, `private`, protected
        var title: String {
            switch self {
            case .public: AppStrings.groupPublic
            case .private: AppStrings.groupPrivate
            case .protected: AppStrings.groupProtected
            }
        }
    }

    @State private var kind = Kind.public
    @State private var name = ""
    @State private var password = ""
    @State private var error: String?
    /// Set when a keystroke or paste went past the limit and was cut; cleared once the name is
    /// back under it.
    @State private var nameTooLong = false
    @State private var isLoading = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                VStack(spacing: 12) {
                    Image(systemName: "person.3.fill").font(.system(size: 30))
                        .foregroundStyle(GroupFlowsLook.primary)
                        .frame(width: 80, height: 80)
                        .background(GroupFlowsLook.primary.opacity(0.12), in: Circle())
                    Text(verbatim: AppStrings.newGroup).font(.title2.weight(.bold))
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 24).padding(.bottom, 12)

                Text(verbatim: AppStrings.groupType).font(.subheadline.weight(.medium))
                Picker(AppStrings.groupType, selection: $kind) {
                    ForEach(Kind.allCases, id: \.self) { Text(verbatim: $0.title).tag($0) }
                }
                .pickerStyle(.segmented)

                Text(verbatim: AppStrings.groupName).font(.subheadline.weight(.medium)).padding(.top, 8)
                TextField(AppStrings.groupNamePlaceholder, text: $name)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: name) { _, typed in limitName(typed) }
                Text(verbatim: GroupNameLimit.counter(name.count))
                    .font(.caption).monospacedDigit()
                    .foregroundStyle(nameTooLong ? GroupFlowsLook.error : .secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)

                if kind == .protected {
                    Text(verbatim: AppStrings.password).font(.subheadline.weight(.medium)).padding(.top, 8)
                    SecureField(AppStrings.passwordPlaceholder, text: $password)
                        .textFieldStyle(.roundedBorder)
                }

                if let shown = nameTooLong ? GroupNameLimit.message : error {
                    Text(verbatim: shown).font(.footnote).foregroundStyle(GroupFlowsLook.error)
                }

                GroupFlowsButton(title: AppStrings.createGroup, isLoading: isLoading, action: create)
                    .padding(.top, 12)
            }
            .padding(.horizontal, 20).padding(.bottom, 24)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func limitName(_ typed: String) {
        if typed.count > GroupNameLimit.maxLength {
            name = String(typed.prefix(GroupNameLimit.maxLength))
            nameTooLong = true
        } else if typed.count < GroupNameLimit.maxLength {
            nameTooLong = false
        }
    }

    private func create() {
        error = nil
        isLoading = true
        let type = kind == .public ? "public" : kind == .private ? "private" : "password"
        let groupName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let secret = kind == .protected ? password.trimmingCharacters(in: .whitespacesAndNewlines) : nil
        Task {
            let answer = await GroupFlowsSDK.create(name: groupName, kind: type, password: secret)
            isLoading = false
            switch answer {
            case .success(let created):
                CometChatEvents.emitGroupEvent(.groupCreated(group: created.value))
                dismiss()
                onCreated(created.value)
            case .failure(let failure):
                error = failure.message
            }
        }
    }
}

// MARK: - Join a password group

struct JoinPasswordGroupSheet: View {
    let group: CometChatSDK.Group
    /// The list's own store: its `join` marks the row joined and announces the join.
    let store: GroupsStore
    let onJoined: (CometChatSDK.Group) -> Void

    @State private var password = ""
    @State private var error: String?
    @State private var isLoading = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 8) {
            Text(verbatim: AppStrings.joinGroupTitle).font(.title2.weight(.bold)).padding(.top, 24)
            GroupFlowsLook.avatar(group, size: 60).padding(.top, 8)
            Text(verbatim: group.name ?? "").font(.headline)
            Text(verbatim: GroupFlowsLook.members(group.membersCount)).font(.subheadline).foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: AppStrings.password).font(.subheadline.weight(.medium))
                SecureField(AppStrings.passwordPlaceholder, text: $password)
                    .textFieldStyle(.roundedBorder)
                if let error {
                    Text(verbatim: error).font(.footnote).foregroundStyle(GroupFlowsLook.error)
                }
                GroupFlowsButton(title: AppStrings.joinGroupButton, isLoading: isLoading, action: join)
                    .padding(.top, 8)
            }
            .padding(.top, 12)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    private func join() {
        error = nil
        isLoading = true
        let typed = password.trimmingCharacters(in: .whitespacesAndNewlines)
        let previous = store.onError
        // The store hands a failure to `onError`; the sheet shows it under the field.
        store.onError = { failure in
            error = failure.message.isEmpty ? AppStrings.errorTryAgain : failure.message
            previous?(failure)
        }
        Task {
            let joined = await store.join(group, password: typed)
            store.onError = previous
            isLoading = false
            guard let joined else { return }
            dismiss()
            onJoined(joined)
        }
    }
}

// MARK: - Group details

struct GroupDetailsScreen<Chat: View>: View {
    @State private var group: CometChatSDK.Group
    /// Bumped to redraw: the SDK group is a reference, changed in place by a live update.
    @State private var revision = 0
    @State private var sheet: Sheet?
    @State private var confirming: Confirmation?
    @State private var isActing = false
    @State private var notice: String?
    @State private var showsPinned = false
    /// A tapped pinned message: its chat, opened at it — as a search hit opens.
    @State private var pinnedJump: ChatTarget?
    @State private var listener = GroupDetailsListener()
    @Environment(\.dismiss) private var dismiss
    /// A pinned message's chat. Each app opens its own toolkit's chat screen: the SwiftUI app
    /// pushes `chat` on this screen's stack; the UIKit app, which hosts this screen in its
    /// navigation controller, pushes its view controller from `openChat`.
    private let chat: ((ChatTarget) -> Chat)?
    private let openChat: ((ChatTarget) -> Void)?

    /// Pushes `chat` for a tapped pinned message.
    init(group: CometChatSDK.Group, @ViewBuilder chat: @escaping (ChatTarget) -> Chat) {
        _group = State(initialValue: group)
        self.chat = chat
        openChat = nil
    }

    private enum Sheet: String, Identifiable { case members, add, banned; var id: String { rawValue } }

    private enum Confirmation: String, Identifiable {
        case leave, deleteChat, deleteAndExit
        var id: String { rawValue }
        var title: String {
            switch self {
            case .leave: AppStrings.leaveGroup
            case .deleteChat: AppStrings.deleteChat
            case .deleteAndExit: AppStrings.deleteAndExit
            }
        }
        var message: String {
            switch self {
            case .leave: AppStrings.leaveMessage
            case .deleteChat: AppStrings.deleteChatMessage
            case .deleteAndExit: AppStrings.deleteGroupMessage
            }
        }
        var confirm: String { self == .leave ? AppStrings.leave : AppStrings.delete }
    }

    private var isOwner: Bool { group.owner != nil && group.owner == CometChat.getLoggedInUser()?.uid }
    private var isAdmin: Bool { group.scope == .admin }
    private var isModerator: Bool { group.scope == .moderator }

    // Android's visibility table (`GroupDetailsActivity`): keyed on the scope and the owner.
    private var showsViewMembers: Bool { group.hasJoined }
    private var showsAddMembers: Bool { group.hasJoined && (isAdmin || isOwner) }
    private var showsBannedMembers: Bool { group.hasJoined && (isAdmin || isModerator || isOwner) }
    private var showsLeave: Bool { group.hasJoined && (!isOwner || group.membersCount > 1) }
    private var showsDeleteChat: Bool { group.hasJoined }
    private var showsDeleteAndExit: Bool { group.hasJoined && (isAdmin || isOwner) }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if !group.hasJoined {
                    Label(AppStrings.noLongerMember, systemImage: "info.circle")
                        .font(.footnote)
                        .frame(maxWidth: .infinity).padding(10)
                        .background(Color.orange.opacity(0.2))
                }
                GroupFlowsLook.avatar(group, size: 120).padding(.top, 24)
                Text(verbatim: group.name ?? "").font(.title2.weight(.bold))
                    .multilineTextAlignment(.center).lineLimit(3)
                    .padding(.top, 12).padding(.horizontal, 20)
                Text(verbatim: GroupFlowsLook.members(group.membersCount))
                    .font(.subheadline).foregroundStyle(.secondary).padding(.top, 2)

                HStack(spacing: 8) {
                    if showsViewMembers { tile(AppStrings.viewMembers, "person.3", .members) }
                    if showsAddMembers { tile(AppStrings.addMembers, "person.badge.plus", .add) }
                    if showsBannedMembers { tile(AppStrings.bannedMembers, "person.slash", .banned) }
                }
                .padding(.horizontal, 16).padding(.top, 20)

                VStack(spacing: 0) {
                    row(AppStrings.pinnedMessages, "pin", color: .primary) { showsPinned = true }
                    Divider().padding(.vertical, 8)
                    if showsLeave { row(AppStrings.leave, "rectangle.portrait.and.arrow.right", color: GroupFlowsLook.error) { confirming = .leave } }
                    if showsDeleteChat { row(AppStrings.deleteChat, "trash", color: GroupFlowsLook.error) { confirming = .deleteChat } }
                    if showsDeleteAndExit { row(AppStrings.deleteAndExit, "trash", color: GroupFlowsLook.error) { confirming = .deleteAndExit } }
                }
                .padding(.top, 20)
            }
            .id(revision)
        }
        .navigationDestination(isPresented: $showsPinned) {
            CometChatSwiftUI.CometChatPinnedMessages(
                group: group,
                onMessageClicked: { message in
                    let target = ChatTarget(user: nil, group: group, messageID: message.id)
                    if let openChat { openChat(target) } else { pinnedJump = target }
                },
                onBack: { showsPinned = false })
        }
        .navigationDestination(item: $pinnedJump) { target in chat?(target) }
        .navigationTitle(AppStrings.groupDetails)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task { await load() }
        .onDisappear { listener.stop() }
        .fullScreenCover(item: $sheet) { which in
            switch which {
            case .members:
                CometChatGroupMembers(group: group, onBack: { sheet = nil })
            case .add:
                AddGroupMembersScreen(group: group, onClose: { sheet = nil }, onAdded: {
                    sheet = nil
                    Task { await load() }
                })
            case .banned:
                BannedGroupMembersScreen(group: group, onClose: { sheet = nil })
            }
        }
        .alert(confirming?.title ?? "", isPresented: Binding(get: { confirming != nil },
                                                             set: { if !$0 { confirming = nil } }),
               presenting: confirming) { asked in
            Button(asked.confirm, role: .destructive) { act(asked) }
            Button(AppStrings.cancel, role: .cancel) {}
        } message: { asked in
            Text(verbatim: asked.message)
        }
        .alert(notice ?? "", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
            Button(AppStrings.ok, role: .cancel) {}
        }
        .overlay { if isActing { ProgressView().controlSize(.large) } }
    }

    private func tile(_ title: String, _ symbol: String, _ opens: Sheet) -> some View {
        Button { sheet = opens } label: {
            VStack(spacing: 6) {
                Image(systemName: symbol).font(.title3).foregroundStyle(GroupFlowsLook.primary)
                Text(verbatim: title).font(.caption).foregroundStyle(.secondary)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 12)
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.secondary.opacity(0.3)))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func row(_ title: String, _ symbol: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol).frame(width: 24)
                Text(verbatim: title)
                Spacer()
            }
            .foregroundStyle(color)
            .padding(.horizontal, 20).frame(height: 48)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    /// Android loads the group again on opening, and closes the screen if that fails.
    private func load() async {
        switch await GroupFlowsSDK.group(guid: group.guid) {
        case .success(let fresh):
            group = fresh.value
            revision += 1
            listener.start(guid: fresh.value.guid) { updated in
                if let updated { group = updated }
                revision += 1
            }
        case .failure:
            dismiss()
        }
    }

    /// Leave, delete the chat, or delete the group. A success puts the Kit event on the bus, and
    /// the chat underneath closes on it and takes this screen with it, landing on the list as
    /// Android does (`MessagesViewModel.kt:115-165`) — one close, not two racing. A failure closes
    /// the confirmation and says nothing, as on Android.
    private func act(_ what: Confirmation) {
        isActing = true
        let group = group
        Task {
            switch what {
            case .leave:         _ = await GroupDetailsActions.leave(group)
            case .deleteChat:    _ = await GroupDetailsActions.deleteChat(group)
            case .deleteAndExit: _ = await GroupDetailsActions.delete(group)
            }
            isActing = false
        }
    }
}

/// What Group Details does once a call succeeds — the state change, then the Kit event that moves
/// the rest of the app: Conversations and Groups drop or update the row, and the open chat closes
/// (``ChatBlockWatcher/start(guid:onClosed:)``). Android's `GroupDetailsViewModel` (`:238-301`).
extension GroupDetailsScreen where Chat == EmptyView {
    /// Hands a tapped pinned message's chat to `openChat`, for a host that pushes it itself.
    init(group: CometChatSDK.Group, openChat: @escaping (ChatTarget) -> Void) {
        _group = State(initialValue: group)
        chat = nil
        self.openChat = openChat
    }
}

@MainActor
enum GroupDetailsActions {
    /// Leaves, marks the group left with one member fewer, and puts `GroupLeft` on the bus with a
    /// "left" action (`VM:238-262`).
    static func leave(_ group: CometChatSDK.Group) async -> Bool {
        guard case .success = await GroupFlowsSDK.leave(guid: group.guid),
              let me = CometChat.getLoggedInUser() else { return false }
        group.hasJoined = false
        group.membersCount -= 1
        CometChatEvents.emitGroupEvent(.groupLeft(action: leftAction(by: me, from: group), user: me, group: group))
        return true
    }

    /// Deletes the group and puts `GroupDeleted` on the bus (`VM:264-278`).
    static func delete(_ group: CometChatSDK.Group) async -> Bool {
        guard case .success = await GroupFlowsSDK.delete(guid: group.guid) else { return false }
        CometChatEvents.emitGroupEvent(.groupDeleted(group: group))
        return true
    }

    /// Deletes the conversation and puts `ConversationDeleted` on the bus (`VM:280-301`), with the
    /// conversation fetched before the delete. Android sends an empty one when it has no message;
    /// this sends the group's own id, so the list still drops the row.
    static func deleteChat(_ group: CometChatSDK.Group) async -> Bool {
        let found = await GroupFlowsSDK.conversation(guid: group.guid).value
        guard case .success = await GroupFlowsSDK.deleteChat(guid: group.guid) else { return false }
        let conversation = found ?? CometChatSDK.Conversation()
        if found == nil {
            conversation.conversationId = "group_\(group.guid)"
            conversation.conversationType = .group
        }
        conversation.conversationWith = group
        CometChatEvents.emitConversationEvent(.conversationDeleted(conversation: conversation))
        return true
    }

    /// Android's `getGroupActionMessage` with `ACTION_LEFT` (`VM:376-390`, `:243-247`).
    static func leftAction(by me: CometChatSDK.User, from group: CometChatSDK.Group) -> ActionMessage {
        let action = ActionMessage()
        action.action = .left
        action.conversationId = "group_\(group.guid)"
        action.receiver = group
        action.receiverUid = group.guid
        action.receiverType = .group
        action.messageType = .groupMember
        action.messageCategory = .action
        action.sender = me
        action.actionBy = me
        action.actionOn = me
        action.actionFor = group
        action.sentAt = Int(Date().timeIntervalSince1970)
        return action
    }
}

/// The details screen's live updates: the SDK's group callbacks and the Kit's group events,
/// as Android's `GroupDetailsViewModel` listens to them.
@MainActor
final class GroupDetailsListener {
    private var proxy: Proxy?
    private var events: Task<Void, Never>?
    private var listenerID: String?

    func start(guid: String, onChange: @escaping @MainActor (CometChatSDK.Group?) -> Void) {
        stop()
        let me = CometChat.getLoggedInUser()?.uid
        let proxy = Proxy(guid: guid, me: me) { box in
            Task { @MainActor in onChange(box.value) }
        }
        let id = "groupflows.details.\(UUID().uuidString)"
        CometChat.addGroupListener(id, proxy)
        self.proxy = proxy
        listenerID = id
        let stream = CometChatEvents.shared.groupEvents
        events = Task {
            for await event in stream {
                switch event {
                case .memberBanned(_, _, _, let group), .memberKicked(_, _, _, let group),
                     .membersAdded(_, _, let group, _), .ownershipChanged(let group, _):
                    if group.guid == guid { onChange(group) }
                default:
                    break
                }
            }
        }
    }

    func stop() {
        if let listenerID { CometChat.removeGroupListener(listenerID) }
        listenerID = nil
        proxy = nil
        events?.cancel()
        events = nil
    }

    /// Not main-actor: the SDK calls it from its own queue.
    private final class Proxy: NSObject, CometChatGroupDelegate, @unchecked Sendable {
        let guid: String
        let me: String?
        let onChange: @Sendable (GroupFlowsSDK.Box<CometChatSDK.Group?>) -> Void

        init(guid: String, me: String?, onChange: @escaping @Sendable (GroupFlowsSDK.Box<CometChatSDK.Group?>) -> Void) {
            self.guid = guid; self.me = me; self.onChange = onChange
        }

        private func changed(_ group: CometChatSDK.Group, viewerRemoved: Bool = false) {
            guard group.guid == guid else { return }
            if viewerRemoved { group.hasJoined = false }
            onChange(GroupFlowsSDK.Box(value: group))
        }

        func onGroupMemberJoined(action: ActionMessage, joinedUser: User, joinedGroup: CometChatSDK.Group) {
            changed(joinedGroup)
        }
        func onGroupMemberLeft(action: ActionMessage, leftUser: User, leftGroup: CometChatSDK.Group) {
            changed(leftGroup)
        }
        func onGroupMemberKicked(action: ActionMessage, kickedUser: User, kickedBy: User, kickedFrom: CometChatSDK.Group) {
            changed(kickedFrom, viewerRemoved: kickedUser.uid == me)
        }
        func onGroupMemberBanned(action: ActionMessage, bannedUser: User, bannedBy: User, bannedFrom: CometChatSDK.Group) {
            changed(bannedFrom, viewerRemoved: bannedUser.uid == me)
        }
        func onGroupMemberUnbanned(action: ActionMessage, unbannedUser: User, unbannedBy: User, unbannedFrom: CometChatSDK.Group) {}
        func onGroupMemberScopeChanged(action: ActionMessage, scopeChangeduser: User, scopeChangedBy: User,
                                       scopeChangedTo: String, scopeChangedFrom: String, group: CometChatSDK.Group) {
            guard scopeChangeduser.uid == me else { return }
            changed(group)
        }
        func onMemberAddedToGroup(action: ActionMessage, addedBy: User, addedUser: User, addedTo: CometChatSDK.Group) {
            changed(addedTo)
        }
    }
}

// MARK: - Add members

struct AddGroupMembersScreen: View {
    let group: CometChatSDK.Group
    let onClose: () -> Void
    let onAdded: () -> Void

    /// The list's view model, which holds the selection as SDK users — an added member needs the
    /// user's name, avatar and status (Android `GroupDetailsViewModel.userToGroupMember`).
    @State private var store = UsersStore()
    @State private var error: String?
    @State private var isLoading = false

    var body: some View {
        CometChatUsers(
            usersStore: store,
            title: store.selectedIDs.isEmpty ? AppStrings.addMembers : AppStrings.selectedCount(store.selectedIDs.count),
            hideBackButton: false,
            selectionMode: .multiple,
            onBack: onClose)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                Divider()
                if let error {
                    Text(verbatim: error).font(.footnote).foregroundStyle(GroupFlowsLook.error)
                        .padding(.horizontal, 16)
                }
                GroupFlowsButton(title: AppStrings.addMembers, isLoading: isLoading, action: add)
                    .padding(.horizontal, 16).padding(.bottom, 8)
            }
            .background(.background)
        }
    }

    private func add() {
        let users = store.selectedUsers
        guard !users.isEmpty else { return }
        error = nil
        isLoading = true
        let byID = Dictionary(users.map { ($0.uid ?? "", $0) }, uniquingKeysWith: { first, _ in first })
        Task {
            let answer = await GroupFlowsSDK.add(GroupFlowsSDK.Box(value: users.map(member)), guid: group.guid)
            isLoading = false
            switch answer {
            case .success(let added):
                announce(added.value.compactMap { byID[$0] }.map(member))
                onAdded()
            case .failure:
                error = AppStrings.errorGeneric
            }
        }
    }

    /// A participant made from the loaded user: Android's `userToGroupMember`
    /// (`GroupDetailsViewModel.kt:357-367`) copies the name, avatar and status, which the list's
    /// "<by> added <member>" line and a live members list read.
    private func member(_ user: CometChatSDK.User) -> CometChatSDK.GroupMember {
        let member = CometChatSDK.GroupMember(UID: user.uid ?? "", groupMemberScope: .participant)
        member.name = user.name
        member.avatar = user.avatar
        member.status = user.status
        return member
    }

    /// Android puts `MembersAdded` on the Kit bus, with one action a member
    /// (`GroupDetailsViewModel.kt:174-187`, the action from `getGroupActionMessage`, `:376-390`).
    private func announce(_ members: [CometChatSDK.GroupMember]) {
        guard !members.isEmpty, let me = CometChat.getLoggedInUser() else { return }
        group.membersCount += members.count
        let actions = members.map { member -> ActionMessage in
            let action = ActionMessage()
            action.action = .added
            action.conversationId = "group_\(group.guid)"
            action.receiver = group
            action.receiverUid = group.guid
            action.receiverType = .group
            action.messageType = .groupMember
            action.messageCategory = .action
            action.sender = me
            action.actionBy = me
            action.actionOn = member
            action.actionFor = group
            action.sentAt = Int(Date().timeIntervalSince1970)
            return action
        }
        CometChatEvents.emitGroupEvent(.membersAdded(actions: actions, users: members, group: group, addedBy: me))
    }
}

// MARK: - Banned members

struct BannedGroupMembersScreen: View {
    let group: CometChatSDK.Group
    let onClose: () -> Void

    @State private var members: [CometChatSDK.GroupMember] = []
    @State private var isLoading = true
    @State private var unbanning: CometChatSDK.GroupMember?

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView()
                } else if members.isEmpty {
                    // Android shows this for a failed fetch too.
                    VStack(spacing: 6) {
                        Text(verbatim: AppStrings.noBannedTitle).font(.headline)
                        Text(verbatim: AppStrings.noBannedMessage)
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                } else {
                    List(members, id: \.uid) { member in
                        HStack(spacing: 12) {
                            CometChatAvatar(title: member.name ?? "", url: member.avatar.flatMap(URL.init(string:)),
                                            size: 40, backgroundColor: GroupFlowsLook.primary.opacity(0.6),
                                            textColor: .white, font: .system(size: 16, weight: .bold))
                                .cometChatImageSource(CometChatSharedImageSource())
                            Text(verbatim: member.name ?? "").lineLimit(1)
                            Spacer()
                            Button { unbanning = member } label: {
                                Image(systemName: "xmark").foregroundStyle(GroupFlowsLook.error)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(AppStrings.unblock)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle(AppStrings.bannedMembers)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: onClose) { Image(systemName: "chevron.backward") }
                        .accessibilityLabel(AppStrings.back)
                }
            }
        }
        .task { await fetch() }
        .alert(AppStrings.unbanTitle(unbanning?.name ?? ""), isPresented: Binding(get: { unbanning != nil },
                                                                     set: { if !$0 { unbanning = nil } }),
               presenting: unbanning) { member in
            Button(AppStrings.unban) { unban(member) }
            Button(AppStrings.cancel, role: .cancel) {}
        } message: { member in
            Text(verbatim: AppStrings.unbanMessage(member.name ?? ""))
        }
    }

    private func fetch() async {
        isLoading = true
        if case .success(let found) = await GroupFlowsSDK.banned(guid: group.guid) {
            members = found.value
        } else {
            members = []
        }
        isLoading = false
    }

    /// Unbans, then fetches the list again. A failure says nothing, as on Android.
    private func unban(_ member: CometChatSDK.GroupMember) {
        guard let uid = member.uid else { return }
        Task {
            if case .success = await GroupFlowsSDK.unban(uid: uid, guid: group.guid) { await fetch() }
        }
    }
}
