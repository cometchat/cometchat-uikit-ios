import Foundation
import CometChatSDK

/// Android `UIKitConstants.MentionsType` (`UIKitConstants.kt:70-72`).
public enum MentionsType: Hashable, Sendable {
    case users
    case usersAndGroupMembers
}

/// Android `UIKitConstants.MentionsVisibility` (`UIKitConstants.kt:84-86`).
public enum MentionsVisibility: Hashable, Sendable {
    case usersConversationOnly
    case groupConversationOnly
    case both
}

/// `@` mentions: the wire format both ways, the suggestion search, mention-all and the
/// mention limit. Android has it twice — Compose `CometChatMentionsFormatter.kt` (CMF) and
/// View `CometChatMentionsFormatter.kt` (KMF), both at `ff3d94b42`.
///
/// ## Wire format
/// `<@uid:X>` for a user, `<@all:all>` for mention-all. A `prepare…Span` replaces each
/// token with `@Name` — `Name` from the message's `mentionedUsers` — and marks the run with
/// `CometChatMentionAttribute`, `CometChatSelfMentionAttribute` and
/// `CometChatMentionStyleSlotAttribute`. A user token whose uid is not in `mentionedUsers`
/// stays as raw text (CMF:455-456). `SuggestionItem.underlyingText` is the token a picked
/// suggestion sends; `TextFormatterProcessor.underlyingText(of:)` turns formatted text back
/// into the wire.
///
/// ## Two toolkits, one formatter
/// Where Compose and the View toolkit disagree about behaviour, `Behavior` holds one flag
/// per difference; `.swiftUI` reproduces Compose and `.uiKit` the View toolkit. Styles are
/// not here — each toolkit resolves the run's `MentionStyleSlot`.
///
/// `open`, as the View toolkit's class is (KMF:89); Compose's is final (CMF:28).
@MainActor
open class CometChatMentionsFormatter: CometChatTextFormatter {

    // MARK: - Behaviour per toolkit

    /// Every behavioural difference between Android's two mentions formatters. Pass
    /// `.swiftUI` (Compose) or `.uiKit` (View). Each flag names the Android lines.
    public struct Behavior: Hashable, Sendable {

        /// The text a bubble shows for mention-all.
        public enum MentionAllBubbleText: Hashable, Sendable {
            /// `@` + the mention-all id — `@all` (CMF:515).
            case id
            /// `@` + the mention-all label (KMF:808).
            case label
        }

        /// Whether `init(trackingCharacter:)` is used. Compose's secondary constructors take
        /// a tracking character and drop it, so the formatter always tracks `@`
        /// (CMF:30, 77-78); the View toolkit passes it on (KMF:91-92).
        public var honoursTrackingCharacter: Bool

        /// Whether a fetched page skips ids already in the list. Compose does (CMF:297-299,
        /// 329-331); the View toolkit appends everything, so overlapping fetches duplicate
        /// rows (KMF:535, 569).
        public var deduplicatesSuggestions: Bool

        /// Whether a users search stores the default builder it creates. Compose does
        /// (CMF:241-245), so `onScrollToBottom` pages users. The View toolkit builds a
        /// throwaway one (KMF:496-498); `usersRequestBuilder` stays `nil` unless an
        /// integrator set one, and `onScrollToBottom` never pages users (KMF:624-627).
        public var retainsDefaultUsersRequestBuilder: Bool

        /// Whether a group-members fetch hides the loading indicator. Compose does, on
        /// success and error (CMF:357, 362); the View toolkit never does (KMF:598-604), so
        /// the indicator shown for an empty query stays on.
        public var groupMembersFetchHidesLoadingIndicator: Bool

        /// What a bubble shows for mention-all. Compose `@all` (CMF:515), View
        /// `@<label>` (KMF:808). Conversations show the label and the composer the id in both.
        public var mentionAllBubbleText: MentionAllBubbleText

        /// Whether text with no mention keeps its incoming attributes. Compose rebuilds from
        /// plain text every time (CMF:436, 545); the View toolkit returns its input when
        /// nothing matched (KMF:855, 932). When something matched, both rebuild from plain
        /// text and drop what earlier formatters added (CMF:550; KMF:857-858, 934-935).
        public var keepsAttributesWithoutMentions: Bool

        /// Whether a right-to-left layout swaps the bubble sides for styling. The View
        /// toolkit does (KMF:662-679); Compose does not (CMF:423-427). See
        /// `isLayoutRightToLeft`.
        public var swapsBubbleAlignmentInRightToLeft: Bool

        /// Whether `handleMentionClick(_:)` calls `onMentionClick` / `onMentionAllClick`.
        /// The View toolkit's bubble spans do (KMF:892-898; `TagSpan.onClick`). Compose
        /// stores both callbacks and never reads them (CMF:59-60, 133-134); its bubble
        /// takes its own `onMentionClick`.
        public var invokesMentionClickHandlers: Bool

        public init(honoursTrackingCharacter: Bool, deduplicatesSuggestions: Bool,
                    retainsDefaultUsersRequestBuilder: Bool,
                    groupMembersFetchHidesLoadingIndicator: Bool,
                    mentionAllBubbleText: MentionAllBubbleText,
                    keepsAttributesWithoutMentions: Bool,
                    swapsBubbleAlignmentInRightToLeft: Bool,
                    invokesMentionClickHandlers: Bool) {
            self.honoursTrackingCharacter = honoursTrackingCharacter
            self.deduplicatesSuggestions = deduplicatesSuggestions
            self.retainsDefaultUsersRequestBuilder = retainsDefaultUsersRequestBuilder
            self.groupMembersFetchHidesLoadingIndicator = groupMembersFetchHidesLoadingIndicator
            self.mentionAllBubbleText = mentionAllBubbleText
            self.keepsAttributesWithoutMentions = keepsAttributesWithoutMentions
            self.swapsBubbleAlignmentInRightToLeft = swapsBubbleAlignmentInRightToLeft
            self.invokesMentionClickHandlers = invokesMentionClickHandlers
        }

        /// Compose's formatter — what both toolkits use (Ashfaq, 2026-09-25).
        public static let swiftUI = Behavior(
            honoursTrackingCharacter: false, deduplicatesSuggestions: true,
            retainsDefaultUsersRequestBuilder: true, groupMembersFetchHidesLoadingIndicator: true,
            mentionAllBubbleText: .id, keepsAttributesWithoutMentions: false,
            swapsBubbleAlignmentInRightToLeft: false, invokesMentionClickHandlers: false)

        /// The View toolkit's formatter. Neither toolkit uses it by default: both take
        /// `.swiftUI` (Ashfaq, 2026-09-25).
        public static let uiKit = Behavior(
            honoursTrackingCharacter: true, deduplicatesSuggestions: false,
            retainsDefaultUsersRequestBuilder: false, groupMembersFetchHidesLoadingIndicator: false,
            mentionAllBubbleText: .label, keepsAttributesWithoutMentions: true,
            swapsBubbleAlignmentInRightToLeft: true, invokesMentionClickHandlers: true)
    }

    // MARK: - State

    public let formatterState: CometChatTextFormatterState
    public let behavior: Behavior

    /// Page size of both suggestion requests. Android: `requestLimit = 10` (CMF:36),
    /// `REQUEST_LIMIT = 10` (KMF:96).
    public static let requestLimit = 10

    /// Android `localSuggestionItemList` — the accumulated rows, published through
    /// `setSuggestionItemList` after each change.
    public private(set) var localSuggestionItemList: [SuggestionItem] = []

    private var groupId: String?
    private var usersRequestBuilder: UsersRequest.UsersRequestBuilder?
    private var groupMembersRequestBuilder: GroupMembersRequest.GroupMembersRequestBuilder?
    private var groupMembersRequestBuilderCallback: ((Group) -> GroupMembersRequest.GroupMembersRequestBuilder)?
    private var groupMembersRequest: GroupMembersRequest?
    private var usersRequest: UsersRequest?

    /// Android `setMentionsType`. Default: users and group members.
    public var mentionsType: MentionsType = .usersAndGroupMembers
    /// Android `setMentionsVisibility`. Default: both.
    public var mentionsVisibility: MentionsVisibility = .both
    /// Android `setMentionLimit` / `getMentionLimit`. Default 10.
    public var mentionLimit = 10

    /// Android `setOnMentionClick`. See `handleMentionClick(_:)`.
    public var onMentionClick: ((User) -> Void)?
    /// Android `setOnMentionAllClick`. See `handleMentionClick(_:)`.
    public var onMentionAllClick: (() -> Void)?

    /// Android `setDisableMentionAll` / `isMentionAllDisabled`. Default `false`.
    public var disableMentionAll = false
    /// Android `getMentionAllId`. Default `"all"`; changed by `setMentionAllLabel(_:_:)`.
    public private(set) var mentionAllId = "all"
    /// Android `getMentionAllLabelText`. Default `cometchat_notify_all` — "all" in English.
    public private(set) var mentionAllLabelText: String
    /// Android `setMentionAllInfoText`. Default `cometchat_notify_everyone_in_this_group`.
    public var mentionAllInfoText: String

    /// Whether the app's layout is right-to-left, for `Behavior.swapsBubbleAlignmentInRightToLeft`.
    /// The View toolkit reads `context.resources.configuration.layoutDirection` (KMF:662);
    /// Core cannot see UIKit, so the UIKit toolkit supplies it. Default: left-to-right.
    public var isLayoutRightToLeft: () -> Bool = { false }

    private var pattern: NSRegularExpression
    private var mentionAllPattern: NSRegularExpression

    // MARK: - Seams (tests)

    /// The logged-in user, for the "you" flag. Android `CometChatUIKit.getLoggedInUser()`.
    var loggedInUser: () -> User? = { CometChat.getLoggedInUser() }
    /// `UsersRequest.fetchNext`, bridged. Injectable so a test scripts the pages.
    var fetchUsersPage: (SDKBox<UsersRequest>) async -> SDKBox<Result<[User], CometChatError>> = {
        await CometChatMentionsFormatter.fetchNextUsers($0)
    }
    /// `GroupMembersRequest.fetchNext`, bridged.
    var fetchGroupMembersPage: (SDKBox<GroupMembersRequest>) async -> SDKBox<Result<[GroupMember], CometChatError>> = {
        await CometChatMentionsFormatter.fetchNextGroupMembers($0)
    }
    /// Fetches started and not yet applied. Android's callbacks land whenever they land;
    /// tests await these instead.
    private var pendingFetches: [Task<Void, Never>] = []

    // MARK: - Init

    /// - Parameters:
    ///   - trackingCharacter: the character that starts a mention. Ignored under `.swiftUI`,
    ///     as Compose ignores it (`Behavior.honoursTrackingCharacter`).
    ///   - regexPattern: replaces the user-mention pattern `<@uid:(.*?)>`; group 1 is the
    ///     uid. Android's three-argument constructor (CMF:78-80; KMF:154-156).
    ///   - behavior: `.swiftUI` (Compose) or `.uiKit` (View).
    public init(trackingCharacter: Character = "@",
                regexPattern: String? = nil,
                behavior: Behavior = .swiftUI) {
        let tracking: Character = behavior.honoursTrackingCharacter ? trackingCharacter : "@"
        self.behavior = behavior
        self.formatterState = CometChatTextFormatterState(trackingCharacter: tracking)
        self.mentionAllLabelText = CometChatStrings.notifyAll
        self.mentionAllInfoText = CometChatStrings.notifyEveryoneInThisGroup
        self.pattern = Self.compile(regexPattern ?? Self.defaultRegex(tracking))
        self.mentionAllPattern = Self.compile(Self.generateMentionAllRegexPattern(tracking, "all"))
    }

    /// Android `defaultRegex = "<@uid:(.*?)>"` (CMF:38; KMF:100). The JVM's `.` stops at
    /// `\n`, `\r`, U+0085, U+2028 and U+2029; ICU's also stops at `\v` and `\f`, so the class
    /// is spelled out to match exactly what Android matches. The tracking character is
    /// inserted unescaped, as on Android.
    static func defaultRegex(_ tracking: Character) -> String {
        "<\(tracking)uid:([^\\n\\r\\u0085\\u2028\\u2029]*?)>"
    }

    /// Android `generateMentionAllRegexPattern` (CMF:606; KMF:393): the id is inserted
    /// **unescaped**, so an id with regex metacharacters matches more than itself — `a.b`
    /// matches `<@all:axb>`. Copied.
    static func generateMentionAllRegexPattern(_ tracking: Character, _ id: String) -> String {
        "<\(tracking)all:\(id)>"
    }

    /// Android's `Pattern.compile` throws on a bad pattern and the formatter never exists.
    /// Here a bad pattern matches nothing.
    static func compile(_ pattern: String) -> NSRegularExpression {
        if let r = try? NSRegularExpression(pattern: pattern) { return r }
        CometChatLog.emit(.error, .data, "mention pattern does not compile; mentions disabled", [])
        // A pattern that never matches: a lookahead that must and must not see "a".
        return try! NSRegularExpression(pattern: "(?=a)(?!a)")
    }

    // MARK: - Configuration

    /// Change mention-all's id and label, together, and only when both are non-empty
    /// (CMF:217-223; KMF:438-444). The id is used in the pattern unescaped.
    public func setMentionAllLabel(_ labelId: String, _ labelText: String) {
        if !labelId.isEmpty && !labelText.isEmpty {
            mentionAllLabelText = labelText
            mentionAllId = labelId
            mentionAllPattern = Self.compile(Self.generateMentionAllRegexPattern(trackingCharacter, mentionAllId))
        }
    }

    /// Android `setGroupMembersRequestBuilder` (CMF:227-231; KMF:448-452): called with the
    /// current group now, if there is one, and on every later `setGroup`.
    public func setGroupMembersRequestBuilder(_ callback: @escaping (Group) -> GroupMembersRequest.GroupMembersRequestBuilder) {
        groupMembersRequestBuilderCallback = callback
        if let group { groupMembersRequestBuilder = callback(group) }
        initializeGroupMemberRequestBuilder()
    }

    /// Android `setUsersRequestBuilder`. The builder is kept and **mutated** by each search
    /// (`set(searchKeyword:)` returns the same object), as on Android.
    public func setUsersRequestBuilder(_ builder: UsersRequest.UsersRequestBuilder) {
        usersRequestBuilder = builder
    }

    private func initializeGroupMemberRequestBuilder() {
        if groupMembersRequestBuilder == nil, let groupId {
            groupMembersRequestBuilder = GroupMembersRequest.GroupMembersRequestBuilder(guid: groupId)
                .set(limit: Self.requestLimit)
        }
    }

    private func initializeUserRequestBuilder() {
        if usersRequestBuilder == nil {
            usersRequestBuilder = UsersRequest.UsersRequestBuilder().set(limit: Self.requestLimit)
        }
    }

    // MARK: - Search

    /// Android `search` (CMF:247-260; KMF:469-483). The loading indicator shows only for
    /// an empty query with nothing listed yet — just after `@`.
    open func search(_ queryString: String?) {
        setShowLoadingIndicator(localSuggestionItemList.isEmpty && queryString?.isEmpty == true)
        if selectedList.count < mentionLimit {
            if let queryString {
                searchMentions(queryString)
            } else {
                localSuggestionItemList = []
                setSuggestionItemList([])
            }
        } else {
            localSuggestionItemList = []
            setSuggestionItemList([])
        }
    }

    /// Users, or group members when there is a group and the type allows it.
    public func searchMentions(_ queryString: String) {
        switch mentionsType {
        case .users:
            searchUser(queryString)
        case .usersAndGroupMembers:
            if group != nil { searchGroupMember(queryString) } else { searchUser(queryString) }
        }
    }

    /// Android `searchUser` (CMF:271-276; KMF:494-502). Clears the list and fetches page one.
    public func searchUser(_ queryString: String) {
        if behavior.retainsDefaultUsersRequestBuilder {
            initializeUserRequestBuilder()
            localSuggestionItemList = []
            usersRequest = usersRequestBuilder?.set(searchKeyword: queryString).build()
        } else {
            let builder = usersRequestBuilder?.set(searchKeyword: queryString)
                ?? UsersRequest.UsersRequestBuilder().set(limit: Self.requestLimit).set(searchKeyword: queryString)
            usersRequest = builder.build()
            localSuggestionItemList = []
        }
        fetchUsers()
    }

    /// Android `searchGroupMember` (CMF:278-283; KMF:504-517). Both end up with the stored
    /// builder when there is one, so they behave alike here.
    public func searchGroupMember(_ queryString: String) {
        initializeGroupMemberRequestBuilder()
        groupMembersRequest = groupMembersRequestBuilder?.set(searchKeyword: queryString).build()
        localSuggestionItemList = []
        fetchGroupMembers()
    }

    /// Fetch the next users page and append it. Android `fetchUsers` (CMF:285-310;
    /// KMF:519-546). A page from an older query lands on whatever list is current —
    /// nothing checks which query it answers (both toolkits).
    public func fetchUsers() {
        guard let request = usersRequest else { return }
        track { [weak self] in
            guard let self else { return }
            let result = await self.fetchUsersPage(SDKBox(request)).value
            switch result {
            case .success(let users): self.appendUsers(users)
            case .failure:
                self.localSuggestionItemList = []
                self.setSuggestionItemList([])
                self.setShowLoadingIndicator(false)
            }
        }
    }

    private func appendUsers(_ users: [User]) {
        let suggestions = users.map { user in
            SuggestionItem(
                id: user.uid ?? "", name: user.name ?? "",
                leadingIconUrl: user.avatar, status: SuggestionUserJSON.statusString(user.status),
                promptText: "\(trackingCharacter)\(javaString(user.name))",
                underlyingText: "<\(trackingCharacter)uid:\(javaString(user.uid))>",
                data: SuggestionUserJSON.data(from: user),
                promptTextStyleSlot: .tag)
        }
        append(suggestions)
        setSuggestionItemList(localSuggestionItemList)
        setShowLoadingIndicator(false)
    }

    /// Fetch the next group-members page, append it, and put mention-all first when it
    /// applies. Android `fetchGroupMembers` (CMF:312-365; KMF:548-606).
    public func fetchGroupMembers() {
        guard let request = groupMembersRequest else { return }
        track { [weak self] in
            guard let self else { return }
            let result = await self.fetchGroupMembersPage(SDKBox(request)).value
            switch result {
            case .success(let members): self.appendGroupMembers(members, keyword: request.searchKeyword)
            case .failure:
                self.localSuggestionItemList = []
                self.setSuggestionItemList([])
                if self.behavior.groupMembersFetchHidesLoadingIndicator { self.setShowLoadingIndicator(false) }
            }
        }
    }

    private func appendGroupMembers(_ members: [GroupMember], keyword: String?) {
        let loggedInUID = loggedInUser()?.uid
        let suggestions = members.map { member in
            let isSelf = javaEquals(member.uid, loggedInUID)
            return SuggestionItem(
                id: member.uid ?? "", name: member.name ?? "",
                leadingIconUrl: member.avatar, status: SuggestionUserJSON.statusString(member.status),
                promptText: "\(trackingCharacter)\(javaString(member.name))",
                underlyingText: "<\(trackingCharacter)uid:\(javaString(member.uid))>",
                data: SuggestionUserJSON.data(from: member),
                promptTextStyleSlot: isSelf ? .selfTagOrTag : .tag)
        }
        append(suggestions)

        // Mention-all once per list, matched against the **id**, not the label: with the
        // default id "all", typing "@al" offers it and typing the label does not, unless
        // the label happens to contain the query too (CMF:334-337; KMF:572-576).
        if !disableMentionAll, let group {
            let containsMentionAll = localSuggestionItemList.contains { javaEquals($0.id, mentionAllId) }
            let searchKeyword = keyword ?? ""
            if !containsMentionAll && javaContains(mentionAllId.lowercased(), searchKeyword.lowercased()) {
                // The icon falls back to the group's **name**, used as a URL (CMF:341-345).
                let iconURL: String
                if let icon = group.icon, !icon.isEmpty { iconURL = icon }
                else if let name = group.name, !name.isEmpty { iconURL = name }
                else { iconURL = "" }
                localSuggestionItemList.insert(SuggestionItem(
                    id: mentionAllId,
                    // The name carries the tracking character; a user's does not (CMF:347).
                    name: "\(trackingCharacter)\(mentionAllLabelText)",
                    leadingIconUrl: iconURL, status: nil,
                    promptText: "\(trackingCharacter)\(mentionAllLabelText)",
                    underlyingText: "<\(trackingCharacter)all:\(mentionAllId)>",
                    data: ["infoText": .string(mentionAllInfoText)],
                    promptTextStyleSlot: .selfTag), at: 0)
            }
        }
        setSuggestionItemList(localSuggestionItemList)
        if behavior.groupMembersFetchHidesLoadingIndicator { setShowLoadingIndicator(false) }
    }

    private func append(_ suggestions: [SuggestionItem]) {
        guard behavior.deduplicatesSuggestions else {
            localSuggestionItemList.append(contentsOf: suggestions)
            return
        }
        var existing = Set(localSuggestionItemList.map { Array($0.id.utf16) })
        localSuggestionItemList.append(contentsOf: suggestions.filter { existing.insert(Array($0.id.utf16)).inserted })
    }

    private func track(_ body: @escaping @MainActor () async -> Void) {
        pendingFetches.append(Task { await body() })
    }

    /// Await every fetch started so far, and those they start. Tests only.
    func waitForPendingFetches() async {
        while !pendingFetches.isEmpty {
            let tasks = pendingFetches
            pendingFetches = []
            for task in tasks { await task.value }
        }
    }

    // MARK: - Selection and sending

    open func onItemClick(_ suggestionItem: SuggestionItem, user: User?, group: Group?) {}

    /// Sets `mentionedUsers` on the message to the users of the current selection —
    /// **replacing** whatever it held, with an empty list when nothing is selected
    /// (CMF:369-373; KMF:610-612).
    open func handlePreMessageSend(_ baseMessage: BaseMessage) {
        baseMessage.mentionedUsers = mentionUsers
    }

    /// The selection rebuilt as users from each item's JSON (CMF:376-389; KMF:614-622).
    /// A picked mention-all has JSON too — `["infoText": …]` — so it comes back as a user
    /// with no uid and no name, and is sent in `mentionedUsers`. Copied.
    public var mentionUsers: [User] {
        selectedList.compactMap { item in item.data.map(SuggestionUserJSON.user(from:)) }
    }

    /// Android `onScrollToBottom` (CMF:391-394; KMF:624-627): whichever builder exists,
    /// group members first — whatever the mentions type and whichever request the last
    /// search built.
    open func onScrollToBottom() {
        if groupMembersRequestBuilder != nil { fetchGroupMembers() }
        else if usersRequestBuilder != nil { fetchUsers() }
    }

    /// At the limit: suggestions off, the info row on with Android's hard-coded English
    /// text (CMF:396-400; KMF:629-634).
    open func observeSelectionList(_ selectedSuggestionItemList: [SuggestionItem]) {
        let reached = selectedList.count >= mentionLimit
        setDisableSuggestions(reached)
        setInfoVisibility(reached)
        setInfoText(reached ? "You can mention up to \(mentionLimit) times at a time" : "")
    }

    /// Android `setGroup` (CMF:402-412; KMF:636-646). A `nil` group drops the members
    /// builder but **not** the group id, and the initializer then rebuilds a builder for
    /// the previous group — so a later `onScrollToBottom` pages that group's members.
    /// Copied.
    open func setGroup(_ group: Group?) {
        if let group {
            formatterState.group = group
            groupId = group.guid
            if let callback = groupMembersRequestBuilderCallback { groupMembersRequestBuilder = callback(group) }
        } else {
            formatterState.group = nil
            groupMembersRequestBuilder = nil
        }
        initializeGroupMemberRequestBuilder()
    }

    open func setUser(_ user: User?) { formatterState.user = user }

    /// Android `getDisableSuggestions` (CMF:414-421; KMF:648-655). `groupConversationOnly`
    /// is inverted on Android: it **disables** suggestions in a group conversation under
    /// the limit and allows them in a one-to-one conversation. Copied.
    open var disableSuggestions: Bool {
        let flag = selectedList.count < mentionLimit
        switch mentionsVisibility {
        case .both: return !flag
        case .usersConversationOnly: return !(user != nil && flag)
        case .groupConversationOnly: return !(group == nil || !flag)
        }
    }

    // MARK: - Compose's extra members (CMF:612-730)

    /// Android `isMentionLimitReached()` (Compose only).
    public var isMentionLimitReached: Bool { selectedList.count >= mentionLimit }

    /// Android `getMentionLimitInfoMessage()` (Compose only).
    public var mentionLimitInfoMessage: String {
        isMentionLimitReached ? "You can mention up to \(mentionLimit) times at a time" : ""
    }

    /// Android `clearSuggestions()` (Compose only).
    public func clearSuggestions() {
        localSuggestionItemList = []
        setSuggestionItemList([])
    }

    /// The style slot for a suggestion in the composer: self when it is the logged-in user
    /// **or** mention-all, else regular. Android `getSpanStyleForSuggestionItem`
    /// (Compose only, CMF:684-688).
    public func styleSlotForSuggestionItem(_ suggestionItem: SuggestionItem) -> MentionStyleSlot {
        let isSelf = javaEquals(suggestionItem.id, loggedInUser()?.uid) || javaEquals(suggestionItem.id, mentionAllId)
        return isSelf ? .selfTag : .tag
    }

    // MARK: - Taps

    /// A tap on a bubble mention. Kotlin's `TagSpan.onClick`: a run with JSON calls
    /// `onMentionAllClick` for mention-all, else `onMentionClick` with the user rebuilt from
    /// the JSON (KMF:892-898). Under `.swiftUI` it does nothing, as Compose's formatter never
    /// calls either callback.
    ///
    /// The View toolkit only makes a bubble mention tappable when its style is not `nil`
    /// (KMF:879); that check is the toolkit's, since the styles are.
    public func handleMentionClick(_ mention: CometChatMention) {
        guard behavior.invokesMentionClickHandlers, let data = mention.data else { return }
        if mention.isMentionAll {
            onMentionAllClick?()
        } else if let onMentionClick {
            onMentionClick(SuggestionUserJSON.user(from: data))
        }
    }

    // MARK: - Formatting

    open func prepareLeftMessageBubbleSpan(_ baseMessage: BaseMessage, _ text: AttributedString) -> AttributedString {
        getBubbleSpan(baseMessage, swapped(.left), text)
    }

    open func prepareRightMessageBubbleSpan(_ baseMessage: BaseMessage, _ text: AttributedString) -> AttributedString {
        getBubbleSpan(baseMessage, swapped(.right), text)
    }

    open func prepareComposerSpan(_ baseMessage: BaseMessage, _ text: AttributedString) -> AttributedString {
        format(baseMessage, text, surface: .composer)
    }

    open func prepareConversationSpan(_ baseMessage: BaseMessage, _ text: AttributedString) -> AttributedString {
        format(baseMessage, text, surface: .conversation)
    }

    /// Not overridden on Android, so the preview is the composer span — and mention-all
    /// renders in a preview only when the formatter has a group.
    open func preparePreviewSpan(_ baseMessage: BaseMessage, _ text: AttributedString) -> AttributedString {
        prepareComposerSpan(baseMessage, text)
    }

    open func getOriginalText(_ text: String) -> String { text }

    open func applyComposerSpans(_ text: inout AttributedString) {}

    private func swapped(_ alignment: FormattingBubbleAlignment) -> FormattingBubbleAlignment {
        guard behavior.swapsBubbleAlignmentInRightToLeft, isLayoutRightToLeft() else { return alignment }
        return alignment == .left ? .right : .left
    }

    private func getBubbleSpan(_ message: BaseMessage, _ alignment: FormattingBubbleAlignment,
                               _ text: AttributedString) -> AttributedString {
        format(message, text, surface: .bubble(alignment))
    }

    enum Surface: Equatable {
        case bubble(FormattingBubbleAlignment)
        case composer
        case conversation
    }

    private typealias Replacement = MentionRunBuilder.Replacement

    /// `getBubbleSpan` / `getComposerSpan` / `getConversationSpan` (CMF:435-542;
    /// KMF:693-845): mention-all first, then user mentions, then `buildStyledString`.
    func format(_ message: BaseMessage, _ text: AttributedString, surface: Surface) -> AttributedString {
        let originalText = String(text.characters)
        let ns = originalText as NSString
        let whole = NSRange(location: 0, length: ns.length)
        let loggedInUID = loggedInUser()?.uid
        var replacements: [Replacement] = []

        // Mention-all. The composer shows it only with a group (CMF:474); the others always.
        let mentionAllApplies = surface == .composer ? (!disableMentionAll && group != nil) : !disableMentionAll
        if mentionAllApplies {
            for match in mentionAllPattern.matches(in: originalText, range: whole) {
                let shown: String
                let slot: MentionStyleSlot
                var data: [String: SuggestionItem.DataValue]?
                switch surface {
                case .conversation:
                    shown = mentionAllLabelText
                    slot = .conversationSelfTag
                case .composer:
                    shown = mentionAllId
                    slot = .selfTag
                case .bubble(let alignment):
                    shown = behavior.mentionAllBubbleText == .id ? mentionAllId : mentionAllLabelText
                    slot = MentionRunBuilder.bubbleSlot(alignment, isSelf: true)
                    data = ["infoText": .string(mentionAllInfoText)]
                }
                replacements.append(Replacement(
                    start: match.range.location, end: NSMaxRange(match.range),
                    replacement: "\(trackingCharacter)\(shown)",
                    mention: CometChatMention(target: .all(id: mentionAllId),
                                              underlyingText: ns.substring(with: match.range), data: data,
                                              sourceRange: match.range.location..<NSMaxRange(match.range)),
                    isSelf: true, slot: slot))
            }
        }

        // User mentions, only for uids in the message's `mentionedUsers`.
        let mentionedUsers = message.mentionedUsers
        if !mentionedUsers.isEmpty {
            for match in pattern.matches(in: originalText, range: whole) {
                // Android's `matcher.group(1)` throws on a pattern without a group; skip it.
                guard match.numberOfRanges > 1 else { continue }
                let groupRange = match.range(at: 1)
                let userId: String? = groupRange.location == NSNotFound ? nil : ns.substring(with: groupRange)
                guard let user = mentionedUsers.first(where: { javaEquals($0.uid, userId) }) else { continue }
                let isSelf = javaEquals(user.uid, loggedInUID)
                let slot: MentionStyleSlot
                switch surface {
                case .conversation: slot = isSelf ? .conversationSelfTag : .conversationTag
                case .composer: slot = isSelf ? .selfTagOrTag : .tag
                case .bubble(let alignment):
                    slot = MentionRunBuilder.bubbleSlot(alignment, isSelf: isSelf)
                }
                replacements.append(Replacement(
                    start: match.range.location, end: NSMaxRange(match.range),
                    // Kotlin string templates print a null name as "null".
                    replacement: "\(trackingCharacter)\(javaString(user.name))",
                    mention: CometChatMention(target: .user(uid: userId ?? ""),
                                              underlyingText: ns.substring(with: match.range),
                                              data: SuggestionUserJSON.data(from: user),
                                              sourceRange: match.range.location..<NSMaxRange(match.range)),
                    isSelf: isSelf, slot: slot))
            }
        }

        return buildStyledString(text, originalText, replacements)
    }

    /// Android `buildStyledString` (CMF:544-592) / `buildStyledSpannable` (KMF:851-1005) —
    /// shared with the text bubble's pure path (`BubbleMentions`).
    private func buildStyledString(_ input: AttributedString, _ originalText: String,
                                   _ replacements: [Replacement]) -> AttributedString {
        MentionRunBuilder.build(input, originalText, replacements,
                                keepsAttributesWithoutMentions: behavior.keepsAttributesWithoutMentions)
    }
}

// MARK: - JVM string semantics

/// `==` on the JVM compares UTF-16 code units; Swift's compares canonically, so `é` and
/// `e\u{301}` are equal. Uids and ids are compared the JVM way. Both `nil` is equal, as
/// Kotlin's `null == null`.
func javaEquals(_ a: String?, _ b: String?) -> Bool {
    switch (a, b) {
    case (nil, nil): true
    case let (a?, b?): a.utf16.elementsEqual(b.utf16)
    default: false
    }
}

/// Kotlin `String.contains`: literal UTF-16, and every string contains `""`.
func javaContains(_ haystack: String, _ needle: String) -> Bool {
    needle.isEmpty || (haystack as NSString).range(of: needle, options: .literal).location != NSNotFound
}

/// A Kotlin string template prints `null` for a null value.
func javaString(_ s: String?) -> String { s ?? "null" }
