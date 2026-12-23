import SwiftUI
import AppSupport
import CometChatSwiftUI
import CometChatSDK

/// The account menu's "Create conversation": v5's `CreateConversationVC`
/// (`master-app/…/CometChat Components/CreateConversations.swift`) — "New Chat", Users | Groups
/// segments over the two lists — with Android master's behaviour (`NewChatScreen.kt`): every
/// user, only the groups the user has joined, and a tap hands the chat to `onSelect`.
///
/// **The chrome is the navigation bar's, as on the Chats and Users tabs.** The title and the
/// shown list's search field are the bar's, and the segments are that field's scope bar
/// (`cometChatSearchScopes`), under it in the same bar. The list is the screen's root: its rows
/// scroll beneath all three into the bar's soft edge, and the title stays sharp. The screen
/// lays out no view under the bar and paints no background of its own. It used to stack a
/// segmented control above the list on an opaque background: a solid strip between the glass
/// bar and the rows, which never scrolled under it.
struct NewChatScreen: View {
    let onSelect: (ChatTarget) -> Void

    /// The selected segment: an index into ``segments``.
    @State private var page = 0
    private static var segments: [String] { [AppStrings.users, AppStrings.groups] }
    /// Android's `GroupsRequestBuilder().setLimit(30).joinedOnly(true)`. Held, so the list keeps
    /// one request across renders.
    @State private var joinedGroups = GroupsRequest.GroupsRequestBuilder(limit: 30).set(joinedOnly: true)

    var body: some View {
        list
            // On whichever list is shown, so the bar keeps the segments, and the selected
            // one, across the switch.
            .cometChatSearchScopes(Self.segments, selection: $page)
            .navigationTitle(AppStrings.newChat)
            .toolbar(.hidden, for: .tabBar)
    }

    /// Each list keeps the bar — titled New Chat, its search in it, as v5's screen hands the
    /// shown list's search to its bar. `hideToolbar` would hide the whole navigation bar, and
    /// with it the way back.
    @ViewBuilder private var list: some View {
        if page == 0 {
            CometChatUsers(embedsNavigationStack: false, title: AppStrings.newChat,
                           onItemClick: { onSelect(ChatTarget(user: $0)) },
                           onError: { print("new chat users error:", $0.message) })
        } else {
            CometChatGroups(groupsRequestBuilder: joinedGroups, title: AppStrings.newChat,
                            embedsNavigationStack: false,
                            onItemClick: { onSelect(ChatTarget(group: $0)) },
                            onError: { print("new chat groups error:", $0.message) })
        }
    }
}
