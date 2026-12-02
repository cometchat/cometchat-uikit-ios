import SwiftUI
import AppSupport
import CometChatSwiftUI

/// The Chats tab: the live conversation list, pushing a `ChatScreen` on tap and the Search
/// screen from the list's search field.
struct SwiftUIChatsTab: View {
    /// v5's avatar menu in the bar, supplied by the App Flow (SwiftUIHome.swift).
    var accountMenu: AnyView? = nil
    /// The account menu's screens (ChatsMenu.swift) — pushed onto this tab's stack.
    var menuRoute: Binding<ChatsMenuRoute?> = .constant(nil)
    /// The chat open on this tab — the App Flow's, so the Kit's `openChat` event can open one.
    var openChat: Binding<ChatTarget?>? = nil
    @State private var ownOpenChat: ChatTarget?
    @State private var searchOpen = false

    private var chat: Binding<ChatTarget?> { openChat ?? $ownOpenChat }

    var body: some View {
        NavigationStack {
            CometChatConversations(
                // This tab owns the stack, so the list must not bring its own: a stack inside a
                // stack drops pushes — the field's Search push never landed (chrome.md §3).
                embedsNavigationStack: false,
                onItemClick: { chat.wrappedValue = ChatTarget($0) },
                // The list's search field is a button that opens the Search screen — Android v6
                // and v5 both do this (conversations plan D3).
                onSearchClick: { searchOpen = true },
                onError: { print("conversations error:", $0.message) }
            )
            .toolbar {
                if let accountMenu {
                    ToolbarItem(placement: .topBarTrailing) { accountMenu }
                }
            }
            // A thread reply — from a notification — opens its thread at the reply; any other
            // chat, the chat. On iPad it goes to the split's detail column (`SplitRouteScreen`).
            .splitDestination(item: chat, route: SplitRoute.chat) { target in
                if let parent = target.threadParent {
                    ThreadScreen(parent: parent, target: ChatTarget.thread(parent, in: target),
                                 goToMessageID: target.messageID)
                } else {
                    ChatScreen(target: target)
                }
            }
            .navigationDestination(isPresented: $searchOpen) { SearchScreen() }
            .navigationDestination(item: menuRoute) { route in
                switch route {
                case .newChat:
                    // Android's NewChat route: the chat takes the New Chat screen's place.
                    NewChatScreen { target in
                        menuRoute.wrappedValue = nil
                        chat.wrappedValue = target
                    }
                case .savedMessages: SavedMessagesScreen()
                }
            }
        }
    }
}
