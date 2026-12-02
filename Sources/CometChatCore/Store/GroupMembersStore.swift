import Foundation
import Observation
import CometChatSDK

/// The group-members list's state machine — iOS v5's `GroupMembersViewModel`, behaviour for
/// behaviour, shared by both toolkits.
///
/// Cites are to `master-v5` (`V5VM:` the view model, `V5VME:` its event listeners, `V5:` the
/// controller, which owns part of the behaviour there).
///
/// What it keeps from v5:
///
/// * **The request builders are used.** The list pages on a request built from
///   `groupMembersRequestBuilder` (30 a page by default); a search runs on the search builder,
///   or on the list builder when there is none.
/// * **A search is a second list.** It replaces what is shown while it is active and the
///   loaded pages come back, untouched, when it is cleared — nothing is refetched.
/// * **A failed kick, ban or scope change leaves the list as it was**; it is reported through
///   `onError` only. A failed page shows the error state only when there is nothing to show.
/// * **Who may do what** is `GroupMembersPermissions`, read off the group's own scope.
///
/// What is not v5's:
///
/// * **Presence is live.** v5's list has no user listener; this one patches a member's
///   presence in place.
/// * **`excludeOwner`**, which v5 has no word for.
/// * **`.paginating`** — the footer spinner while the next page loads.
@MainActor
@Observable
/// **Not `final`** — v5's view model is `open`.
public class GroupMembersStore {

    // MARK: - Published state

    public internal(set) var state: GroupMembersState = .loading
    /// What the screen is asking about. Every answer closes it before its request is sent.
    public private(set) var dialog: GroupMembersDialog = .hidden
    /// A kick, ban or scope change is in flight.
    public private(set) var isLoading = false
    /// The snackbar to show: a kick, ban or scope change that failed, or the logged-in user
    /// being banned from this group. The view clears it once shown.
    public var toast: CometChatToastMessage?
    public private(set) var connectionNotice: ConnectionNotice?
    /// The group the list is of, as a value — its owner decides the "Owner" chip and its
    /// scope decides which actions each row offers.
    public private(set) var chatGroup: ChatGroup?
    /// Whether a search's results are what is shown.
    public private(set) var isSearching = false

    // MARK: - Callbacks

    /// Called for a failed page, a failed search and a failed kick, ban or scope change.
    public var onError: ((CometChatError) -> Void)?
    /// Called with the loaded members each time the list is redrawn (V5:231).
    public var onLoad: (([CometChatSDK.GroupMember]) -> Void)?
    /// Called when what is shown becomes empty.
    public var onEmpty: (() -> Void)?

    // MARK: - v5's fields (V5VM)

    /// `groupMembers` — the loaded pages.
    private var list: [CometChatSDK.GroupMember] = []
    /// `filteredGroupMembers` — the last search's result.
    private var filtered: [CometChatSDK.GroupMember] = []
    private var hasLoadedOnce = false
    private var failure: GroupMembersError?
    /// `isFetchedAll`.
    private var isFetchedAll = false
    /// `isFetchingMembers`.
    private var isFetching = false

    private var currentGroup: CometChatSDK.Group?
    private var groupMembersRequestBuilder: GroupMembersRequest.GroupMembersRequestBuilder?
    private var searchRequestBuilder: GroupMembersRequest.GroupMembersRequestBuilder?
    private var request: GroupMembersRequest?
    private var excludeOwner = false
    private var searchToken = 0

    // MARK: - Internals

    private let listenerID: String
    private let enableListeners: Bool
    private var isSeeded = false
    private var seededViewerUID: String?
    /// The keyword of the search on screen, for a reconnect to search again.
    private var currentQuery: String?
    private var listenersAdded = false
    private var proxy: SDKEventProxy?
    private let events: CometChatEvents
    private let busSubscriptions = TaskBag()
    private var inFlight: [Task<Void, Never>] = []

    // MARK: - Seams (replaced by tests)

    var fetchPage: (SDKBox<GroupMembersRequest>) async -> Result<SDKBox<[CometChatSDK.GroupMember]>, CometChatError> = {
        await GroupMembersStore.fetchNext($0)
    }
    var kickMember: (_ uid: String, _ guid: String) async -> Result<Void, CometChatError> = {
        await GroupMembersStore.kick(uid: $0, guid: $1)
    }
    var banMember: (_ uid: String, _ guid: String) async -> Result<Void, CometChatError> = {
        await GroupMembersStore.ban(uid: $0, guid: $1)
    }
    var changeMemberScope: (_ uid: String, _ guid: String, GroupMemberScope) async -> Result<Void, CometChatError> = {
        await GroupMembersStore.updateScope(uid: $0, guid: $1, scope: $2)
    }
    var loggedInUser: () -> CometChatSDK.User? = { CometChat.getLoggedInUser() }

    // MARK: - Init

    /// - Parameters:
    ///   - listenerID: must be unique per live store. Defaults to a fresh UUID.
    ///   - enableListeners: `false` registers no SDK listener and no Kit-bus subscription.
    ///   - events: the Kit event bus this store listens to and emits on.
    public init(listenerID: String = "cometchat.uikit.groupmembers.\(UUID().uuidString)",
                enableListeners: Bool = true,
                events: CometChatEvents = .shared) {
        self.listenerID = listenerID
        self.enableListeners = enableListeners
        self.events = events
    }

    /// A store pinned to a fixed state, with no session and no network. Every method that
    /// would fetch, listen, act or change the rows is a no-op on it.
    /// - Parameter viewerUID: who is looking, for a preview — it decides "You", and with the
    ///   group's owner and scope, which actions each row offers.
    public convenience init(seeded state: GroupMembersState, group: ChatGroup, viewerUID: String? = nil) {
        self.init(enableListeners: false, events: CometChatEvents())
        self.state = state
        self.chatGroup = group
        self.seededViewerUID = viewerUID
        self.isSeeded = true
    }

    deinit {
        guard enableListeners else { return }
        CometChat.removeGroupListener("\(listenerID).group")
        CometChat.removeUserListener("\(listenerID).user")
        CometChat.removeConnectionListener("\(listenerID).connection")
    }

    // MARK: - The viewer

    /// The logged-in user's uid.
    public var viewerUID: String? { isSeeded ? seededViewerUID : loggedInUser()?.uid }

    /// The viewer's scope in this group — their own row's, among the rows on screen; a
    /// participant when that row is not loaded.
    public var viewerScope: GroupMemberScope {
        GroupMembersPermissions.viewerScope(viewerUID: viewerUID, members: state.members)
    }

    /// The actions a member's row offers.
    public func options(for member: ChatGroupMember, disableKick: Bool = false, disableBan: Bool = false,
                        disableChangeScope: Bool = false) -> [GroupMemberAction] {
        GroupMembersPermissions.options(for: member, ownerUID: chatGroup?.ownerUID, viewerUID: viewerUID,
                                        viewerScope: viewerScope, disableKick: disableKick,
                                        disableBan: disableBan, disableChangeScope: disableChangeScope)
    }

    /// The scopes the viewer may pick for a member in the sheet, which lists all three.
    public func assignableScopes(for member: ChatGroupMember) -> [GroupMemberScope] {
        let isOwner = viewerUID != nil && viewerUID == chatGroup?.ownerUID
        return GroupMembersPermissions.scopeOptions.filter {
            GroupMembersPermissions.canAssign($0, viewerScope: viewerScope, viewerIsOwner: isOwner)
        }
    }

    // MARK: - Configuration

    /// v5's `set(group:)` (V5VM:83–89): keeps the group and, with no builder set yet, builds
    /// the default request — 30 a page. **It does not fetch.**
    public func setGroup(_ group: CometChatSDK.Group) {
        guard !isSeeded else { return }
        let previous = currentGroup
        let isNewGroup = previous?.guid != group.guid
        currentGroup = group
        chatGroup = ConversationMapper.map(group)
        if isNewGroup, previous != nil {
            // Another group's members are not this one's — nor is its request, nor a page of it
            // still in flight, even before its first page has landed (uikit-ios#1483 F11).
            fetchToken += 1
            searchToken += 1
            currentQuery = nil
            list = []; filtered = []; isSearching = false; isFetchedAll = false; hasLoadedOnce = false
            isFetching = false
            failure = nil
            request = nil
            groupMembersRequestBuilder = nil
        }
        if request == nil { request = builder(for: group).build() }
        if enableListeners, !listenersAdded {
            listenersAdded = true
            addListeners()
        }
        if isNewGroup { publish() }
    }

    /// v5's `set(groupMembersRequestBuilder:)` (V5VM:91–94): the list pages on a request
    /// built from it.
    public func setGroupMembersRequestBuilder(_ builder: GroupMembersRequest.GroupMembersRequestBuilder) {
        guard !isSeeded else { return }
        groupMembersRequestBuilder = builder
        request = builder.build()
    }

    /// v5's `set(searchGroupMembersRequestBuilder:)` (V5VM:96–99): a search runs on it.
    public func setSearchRequestBuilder(_ builder: GroupMembersRequest.GroupMembersRequestBuilder) {
        guard !isSeeded else { return }
        searchRequestBuilder = builder
    }

    /// Drops the owner from what is listed. Not v5's.
    public func setExcludeOwner(_ exclude: Bool) {
        guard !isSeeded, excludeOwner != exclude else { return }
        excludeOwner = exclude
        publish()
    }

    /// The list builder, or v5's default: this group, 30 a page (`GroupMembersBuilder`).
    private func builder(for group: CometChatSDK.Group) -> GroupMembersRequest.GroupMembersRequestBuilder {
        if let groupMembersRequestBuilder { return groupMembersRequestBuilder }
        let made = GroupMembersRequest.GroupMembersRequestBuilder(guid: group.guid).set(limit: 30)
        groupMembersRequestBuilder = made
        return made
    }

    private func addListeners() {
        let proxy = SDKEventProxy(currentUserUID: loggedInUser()?.uid)
        proxy.onEvent = { [weak self] event in
            Task { @MainActor in self?.apply(event) }
        }
        self.proxy = proxy
        CometChat.addGroupListener("\(listenerID).group", proxy)
        CometChat.addUserListener("\(listenerID).user", proxy)
        CometChat.addConnectionListener("\(listenerID).connection", proxy)
        subscribeToKitEvents()
    }

    func subscribeToKitEvents() {
        let groupEvents = events.groupEvents
        busSubscriptions.add(Task { [weak self] in
            for await event in groupEvents { self?.handle(event) }
        })
    }

    // MARK: - Fetching

    /// The next page (V5VM:101–121). Nothing happens while one is in flight, or once the
    /// server has answered with an empty page.
    public func fetchGroupMembers() async {
        guard !isSeeded else { return }
        await launchFetch()?.value
    }

    /// Bumped when the group changes and on ``refreshList()``: a page answering an older request
    /// is dropped instead of being added to this list (uikit-ios#1483 F11).
    private var fetchToken = 0

    @discardableResult
    private func launchFetch() -> Task<Void, Never>? {
        guard let request, !isFetching, !isFetchedAll else { return nil }
        isFetching = true
        publish()
        let fetchPage = self.fetchPage
        let token = fetchToken
        return track(Task { [weak self] in
            let result = await fetchPage(SDKBox(request))
            self?.finishFetch(result, token: token)
        })
    }

    private func finishFetch(_ result: Result<SDKBox<[CometChatSDK.GroupMember]>, CometChatError>,
                             token: Int) {
        guard token == fetchToken else { return }
        isFetching = false
        switch result {
        case .success(let page):
            hasLoadedOnce = true
            failure = nil
            if page.value.isEmpty { isFetchedAll = true }
            // A repeated page must not list a member twice (V5VM:109–115).
            var known = Set(list.compactMap(\.uid))
            list += page.value.filter { member in
                guard let uid = member.uid else { return true }
                return known.insert(uid).inserted
            }
            publish(reload: true)
        case .failure(let error):
            // The error state only replaces an empty list; a populated one stays (V5:248–257).
            onError?(error)
            if visible.isEmpty { failure = GroupMembersError(error.message) }
            publish()
        }
    }

    // MARK: - Search

    /// v5's search (V5:284–301; V5VM:123–135). Empty text ends the search and shows the
    /// loaded pages again — nothing is fetched. Any other text asks the server on the search
    /// builder (the list builder when there is none) and shows that one page of results.
    ///
    /// Each toolkit waits before calling this; the store does not.
    public func search(_ query: String?) {
        guard !isSeeded else { return }
        searchToken += 1
        guard let query, !query.isEmpty else {
            isSearching = false
            currentQuery = nil
            failure = nil
            publish()
            return
        }
        guard let group = currentGroup else { return }
        currentQuery = query
        let token = searchToken
        // v5 writes the keyword onto the builder it searches with (V5VM:124) and leaves it
        // there, so its next refresh is still filtered. The keyword is taken back off here.
        let request: GroupMembersRequest
        if let searchRequestBuilder {
            request = searchRequestBuilder.set(searchKeyword: query).build()
        } else {
            let listBuilder = builder(for: group)
            request = listBuilder.set(searchKeyword: query).build()
            _ = listBuilder.set(searchKeyword: "")
        }
        let fetchPage = self.fetchPage
        track(Task { [weak self] in
            let result = await fetchPage(SDKBox(request))
            guard let self, self.searchToken == token else { return }      // a newer search won
            switch result {
            case .success(let page):
                self.isSearching = true
                self.hasLoadedOnce = true
                self.failure = nil
                self.filtered = page.value
                self.publish(reload: true)
            case .failure(let error):
                self.onError?(error)
                if self.visible.isEmpty { self.failure = GroupMembersError(error.message) }
                self.publish()
            }
        })
    }

    // MARK: - Refresh

    /// Drops the loaded pages and the search, and loads the first page again. Not v5's, which
    /// has no refresh on this screen; it is here for a pull-to-refresh an app adds.
    public func refreshList() async {
        guard !isSeeded, let group = currentGroup else { return }
        searchToken += 1
        fetchToken += 1
        isSearching = false
        isFetching = false
        isFetchedAll = false
        failure = nil
        list = []; filtered = []
        hasLoadedOnce = false
        request = builder(for: group).build()
        publish()
        await launchFetch()?.value
    }

    /// v5's Retry (V5:212–215): the loading state, then the next page.
    public func retry() async {
        guard !isSeeded else { return }
        failure = nil
        if visible.isEmpty { hasLoadedOnce = false }
        publish()
        await launchFetch()?.value
    }

    // MARK: - The three actions (V5VM:137–232)

    /// On success the group's member count drops, the row goes and `memberKicked` is put on
    /// the Kit bus. **On failure the list is left as it was**; `onError` is called.
    public func kick(_ member: CometChatSDK.GroupMember) async {
        await remove(member, with: kickMember, action: .kick)
    }

    /// As `kick(_:)`, for a ban.
    public func ban(_ member: CometChatSDK.GroupMember) async {
        await remove(member, with: banMember, action: .ban)
    }

    private func remove(_ member: CometChatSDK.GroupMember,
                        with call: (String, String) async -> Result<Void, CometChatError>,
                        action: GroupMemberAction) async {
        guard !isSeeded, let group = currentGroup, let uid = member.uid else { return }
        dialog = .hidden
        isLoading = true
        let result = await call(uid, group.guid)
        isLoading = false
        switch result {
        case .success:
            group.membersCount -= 1
            chatGroup = ConversationMapper.map(group)
            removeMember(uid: uid)
            // v5 emits only with a logged-in user (V5VM:176, 208).
            guard let actor = loggedInUser() else { return }
            let message = makeAction(action, on: member, by: actor, in: group)
            events.emitGroupEvent(action == .kick
                ? .memberKicked(action: message, user: member, kickedBy: actor, group: group)
                : .memberBanned(action: message, user: member, bannedBy: actor, group: group))
        case .failure(let error):
            actionFailed(error)
        }
    }

    /// A kick, ban or scope change failed: the list is left as it was, `onError` is called
    /// and the error is shown as a snackbar.
    private func actionFailed(_ error: CometChatError) {
        onError?(error)
        toast = CometChatToastMessage(error.message.isEmpty ? CometChatStrings.somethingWentWrong
                                                            : error.message)
    }

    /// Changes a member's scope. The sheet closes first and the request follows (Android's
    /// order) — also when the scope picked is the one the member already has. On failure the
    /// list is untouched, `onError` is called and a snackbar shows the error.
    public func changeScope(_ member: CometChatSDK.GroupMember, to newScope: GroupMemberScope) async {
        guard !isSeeded, let group = currentGroup, let uid = member.uid else { return }
        dialog = .hidden
        isLoading = true
        let oldScope = GroupMemberMapper.map(member).scope
        let result = await changeMemberScope(uid, group.guid, newScope)
        isLoading = false
        switch result {
        case .success:
            member.scope = GroupMemberMapper.sdkScope(newScope)
            replaceMember(member)
            publish(reload: true)
            guard let actor = loggedInUser() else { return }
            let message = makeAction(.changeScope, on: member, by: actor, in: group, scope: newScope)
            events.emitGroupEvent(.memberScopeChanged(
                action: message, user: member, newScope: newScope.rawValue, oldScope: oldScope.rawValue,
                group: group))
        case .failure(let error):
            actionFailed(error)
        }
    }

    /// The action message v5 builds for the Kit bus (V5VM:141–156, 178–192, 210–224): its
    /// text, its sender and receiver, who acted on whom, and when.
    private func makeAction(_ kind: GroupMemberAction, on member: CometChatSDK.GroupMember,
                            by actor: CometChatSDK.User, in group: CometChatSDK.Group,
                            scope: GroupMemberScope? = nil) -> ActionMessage {
        let action = ActionMessage()
        action.receiverUid = group.guid
        action.receiverType = .group
        action.messageType = .groupMember
        action.messageCategory = .action
        action.sender = actor
        action.receiver = group
        action.conversationId = "group_\(group.guid)"
        action.muid = "\(Date().timeIntervalSince1970)"
        action.sentAt = Int(Date().timeIntervalSince1970)
        action.actionBy = actor
        action.actionOn = member
        action.message = GroupMembersText.eventMessage(kind, actor: actor.name ?? "", member: member.name ?? "",
                                                       scope: scope)
        switch kind {
        case .kick: action.action = .kicked
        case .ban:  action.action = .banned
        case .changeScope:
            action.action = .scopeChanged
            if let scope { action.newScope = GroupMemberMapper.sdkScope(scope) }
        }
        return action
    }

    // MARK: - The dialog

    public func showKickConfirmation(_ member: ChatGroupMember) {
        guard !isSeeded else { return }
        dialog = .confirmKick(member)
    }

    public func showBanConfirmation(_ member: ChatGroupMember) {
        guard !isSeeded else { return }
        dialog = .confirmBan(member)
    }

    public func showScopeSelection(_ member: ChatGroupMember) {
        guard !isSeeded else { return }
        dialog = .selectScope(member, current: member.scope)
    }

    public func dismissDialog() {
        guard !isSeeded else { return }
        dialog = .hidden
    }

    // MARK: - The rows (v5's list operations, V5VM:234–272)

    /// Appends a member. A uid already listed is replaced where it is.
    public func addItem(_ member: CometChatSDK.GroupMember) { addItems([member]) }

    public func addItems(_ members: [CometChatSDK.GroupMember]) {
        guard !isSeeded else { return }
        for member in members {
            if let index = list.firstIndex(where: { $0.uid == member.uid }) { list[index] = member } else { list.append(member) }
        }
        publish(reload: true)
    }

    public func insertItem(_ member: CometChatSDK.GroupMember, at index: Int) {
        guard !isSeeded else { return }
        list.removeAll { $0.uid == member.uid }
        list.insert(member, at: min(max(index, 0), list.count))
        publish(reload: true)
    }

    @discardableResult
    public func removeItem(_ member: CometChatSDK.GroupMember) -> Bool {
        guard !isSeeded, let uid = member.uid, list.contains(where: { $0.uid == uid }) else { return false }
        removeMember(uid: uid)
        return true
    }

    @discardableResult
    public func updateItem(_ member: CometChatSDK.GroupMember) -> Bool {
        guard !isSeeded, replaceMember(member) else { return false }
        publish(reload: true)
        return true
    }

    public func clearItems() {
        guard !isSeeded else { return }
        list = []
        publish(reload: true)
    }

    public var items: [CometChatSDK.GroupMember] { list }
    public var itemCount: Int { list.count }

    /// The SDK object behind a row.
    public func sdkMember(for id: String) -> CometChatSDK.GroupMember? {
        visible.first { $0.uid == id } ?? list.first { $0.uid == id }
    }

    /// The SDK group the list is of.
    public var sdkGroup: CometChatSDK.Group? { currentGroup }

    // MARK: - SDK events (V5VME:57–107)

    /// `internal` so tests can drive the event pipeline directly.
    func apply(_ event: SDKEvent) {
        guard !isSeeded else { return }
        switch event {
        case .groupAction(_, let group, let kind, let affectsMe, let user):
            guard group.value.guid == currentGroup?.guid, let user = user?.value else { return }
            switch kind {
            case .joined, .added:
                // At the top, as a participant (Android's place for a new member).
                insertItem(userToGroupMember(user, scope: .participant), at: 0)
            case .banned where affectsMe || user.uid == viewerUID:
                // The viewer was banned: the screen stays, and says so.
                toast = CometChatToastMessage(CometChatStrings.v5BannedFromGroup)
            case .left, .kicked, .banned:
                if let uid = user.uid { removeMember(uid: uid) }
            case .scopeChanged(let to):
                scopeChanged(of: user, to: GroupMemberMapper.scope(to))
            case .unbanned:
                break       // the Kit bus's `memberUnbanned` is what lists them (below)
            }

        case .presence(let uid, let isOnline, _, _):
            guard let member = list.first(where: { $0.uid == uid }) else { return }
            member.status = isOnline ? .online : .offline
            publish()

        // Reconnecting reloads what is on screen and nothing further: the search, when one
        // is showing, with its keyword; otherwise the list's first page.
        case .reconnected:
            if isSearching, let currentQuery {
                search(currentQuery)
            } else {
                _ = track(Task { [weak self] in await self?.refreshList() })
            }

        case .connection(let notice):
            connectionNotice = notice

        case .groupChanged:
            break       // the message header's twin of `groupAction`

        case .messageReceived, .messageEdited, .messageDeleted, .messageModerated, .pinSave,
             .receipt, .reaction, .callActivity, .conversationPinned, .conversationUnpinned,
             .conversationUpdated, .typing:
            break
        }
    }

    // MARK: - Kit bus (V5VME:13–53)

    /// `internal` for tests.
    func handle(_ event: CometChatGroupEvent) {
        guard !isSeeded, let current = currentGroup else { return }
        switch event {
        case .ownershipChanged(let group, let newOwner):
            guard group.guid == current.guid else { return }
            currentGroup = group
            chatGroup = ConversationMapper.map(group)
            replaceMember(newOwner)
            publish(reload: true)

        case .membersAdded(_, let users, let group, _):
            guard group.guid == current.guid else { return }
            // Only users that arrive as members are listed (V5VME:23–27) — at the top.
            for member in users.compactMap({ $0 as? CometChatSDK.GroupMember }).reversed() {
                insertItem(member, at: 0)
            }

        case .memberJoined(let user, let group):
            guard group.guid == current.guid, let member = user as? CometChatSDK.GroupMember else { return }
            insertItem(member, at: 0)

        // An unbanned user is listed, at the top, as a participant (Android's rule).
        case .memberUnbanned(_, let user, _, let group):
            guard group.guid == current.guid else { return }
            insertItem(userToGroupMember(user, scope: .participant), at: 0)

        case .memberScopeChanged(_, let user, let newScope, _, let group):
            guard group.guid == current.guid else { return }
            scopeChanged(of: user, to: GroupMemberMapper.scope(newScope))

        // This store removes a member itself when its own kick or ban succeeds; v5 does not
        // listen for anyone else's on the Kit bus.
        case .memberKicked, .memberBanned, .groupCreated, .groupDeleted, .groupLeft:
            break
        }
    }

    /// A member's scope changed. When it is the viewer's own, the group's scope follows —
    /// which is what decides the actions every row offers (V5VME:39–45, 84–92).
    private func scopeChanged(of user: CometChatSDK.User, to scope: GroupMemberScope) {
        replaceMember(userToGroupMember(user, scope: scope))
        if let group = currentGroup, user.uid == loggedInUser()?.uid {
            group.scope = GroupMemberMapper.sdkScope(scope)
            chatGroup = ConversationMapper.map(group)
        }
        publish(reload: true)
    }

    /// The SDK's `User` as a member, with what the user carries.
    private func userToGroupMember(_ user: CometChatSDK.User, scope: GroupMemberScope) -> CometChatSDK.GroupMember {
        if let member = user as? CometChatSDK.GroupMember {
            member.scope = GroupMemberMapper.sdkScope(scope)
            return member
        }
        let member = CometChatSDK.GroupMember(UID: user.uid ?? "", groupMemberScope: GroupMemberMapper.sdkScope(scope))
        member.name = user.name
        member.avatar = user.avatar
        member.status = user.status
        member.role = user.role
        member.metadata = user.metadata
        member.statusMessage = user.statusMessage
        member.lastActiveAt = user.lastActiveAt
        member.tags = user.tags
        return member
    }

    @discardableResult
    private func replaceMember(_ member: CometChatSDK.GroupMember) -> Bool {
        var found = false
        if let index = list.firstIndex(where: { $0.uid == member.uid }) { list[index] = member; found = true }
        if let index = filtered.firstIndex(where: { $0.uid == member.uid }) { filtered[index] = member; found = true }
        return found
    }

    private func removeMember(uid: String) {
        list.removeAll { $0.uid == uid }
        filtered.removeAll { $0.uid == uid }
        publish(reload: true)
    }

    // MARK: - Publishing

    /// What is on screen: the search's result while one is active, the loaded pages otherwise.
    private var visible: [CometChatSDK.GroupMember] {
        let shown = isSearching ? filtered : list
        guard excludeOwner, let owner = currentGroup?.owner else { return shown }
        return shown.filter { $0.uid != owner }
    }

    /// - Parameter reload: the rows changed — v5 calls `onLoad`, and `onEmpty` when nothing
    ///   is shown, on each such redraw (V5:222–246).
    private func publish(reload: Bool = false) {
        let rows = visible.map(GroupMemberMapper.map)
        if let failure, rows.isEmpty {
            state = .error(failure)
        } else if !hasLoadedOnce, rows.isEmpty {
            state = .loading
        } else if rows.isEmpty {
            state = .empty
        } else if isFetching, !isSearching {
            state = .paginating(rows)
        } else {
            state = .populated(rows, hasMore: !isSearching && !isFetchedAll)
        }
        guard reload else { return }
        onLoad?(list)
        if state == .empty { onEmpty?() }
    }

    // MARK: - Idle

    @discardableResult
    private func track(_ task: Task<Void, Never>) -> Task<Void, Never> {
        inFlight.append(task)
        return task
    }

    /// Waits for the work the store launched — for tests.
    func waitForIdle() async {
        while !inFlight.isEmpty {
            let pending = inFlight
            inFlight.removeAll()
            for task in pending { await task.value }
        }
    }
}

// MARK: - SDK bridges

extension GroupMembersStore {

    nonisolated static func fetchNext(
        _ request: SDKBox<GroupMembersRequest>
    ) async -> Result<SDKBox<[CometChatSDK.GroupMember]>, CometChatError> {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            request.value.fetchNext { members in
                resumed.once { continuation.resume(returning: .success(SDKBox(members))) }
            } onError: { exception in
                resumed.once { continuation.resume(returning: .failure(CometChatError(exception))) }
            }
        }
    }

    nonisolated static func kick(uid: String, guid: String) async -> Result<Void, CometChatError> {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.kickGroupMember(UID: uid, GUID: guid) { _ in
                resumed.once { continuation.resume(returning: .success(())) }
            } onError: { exception in
                resumed.once { continuation.resume(returning: .failure(CometChatError(exception))) }
            }
        }
    }

    nonisolated static func ban(uid: String, guid: String) async -> Result<Void, CometChatError> {
        await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.banGroupMember(UID: uid, GUID: guid) { _ in
                resumed.once { continuation.resume(returning: .success(())) }
            } onError: { exception in
                resumed.once { continuation.resume(returning: .failure(CometChatError(exception))) }
            }
        }
    }

    /// The SDK's scope change on its own — for a scope sheet used without a store.
    public nonisolated static func updateScope(uid: String, guid: String,
                                               scope: GroupMemberScope) async -> Result<Void, CometChatError> {
        let sdkScope: CometChat.MemberScope
        switch scope {
        case .admin:       sdkScope = .admin
        case .moderator:   sdkScope = .moderator
        case .participant: sdkScope = .participant
        }
        return await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            CometChat.updateGroupMemberScope(UID: uid, GUID: guid, scope: sdkScope) { _ in
                resumed.once { continuation.resume(returning: .success(())) }
            } onError: { exception in
                resumed.once { continuation.resume(returning: .failure(CometChatError(exception))) }
            }
        }
    }
}
