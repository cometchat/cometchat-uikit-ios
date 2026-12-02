import SwiftUI
import AppSupport
import CometChatSwiftUI
import CometChatCore
import CometChatSDK

/// The **SwiftUI toolkit's** search screen, live — branch 10's half of "a Sample screen in both
/// toolkits". The UIKit half is `UIKitSearchScreen`, which also hosts the subclassed picker.
///
/// Reachable from the magnifying-glass toolbar button on the SwiftUI tab, and from a chat
/// header's Search, scoped to that chat.
struct SearchScreen: View {
    /// A chat to search in — the header's Search; `nil` searches everything.
    var uid: String? = nil
    var guid: String? = nil
    /// A message hit, handed back instead of opening a chat — the chat that pushed a scoped
    /// search jumps to it in place.
    var onMessageHit: ((ChatTarget.MessageHit) -> Void)? = nil

    @State private var query = ""
    @State private var openChat: ChatTarget?

    // No `NavigationStack` of its own: the tab pushes this screen inside its stack — a stack
    // inside a stack would give two bars and two back buttons.
    var body: some View {
            CometChatSearch(
                searchText: $query,
                uid: uid,
                guid: guid,
                onConversationClick: { conversation in
                    print("search tapped conversation:", conversation.conversationId ?? "?")
                    openChat = ChatTarget(conversation)
                },
                onMessageClick: { message in
                    // What a message result is for: open the chat AT the hit — the list jumps to
                    // the message and highlights it, as Android's master app does.
                    print("search tapped message:", message.id)
                    let hit = ChatTarget.MessageHit(message)
                    if let onMessageHit { return onMessageHit(hit) }
                    Task { @MainActor in
                        if let target = await ChatTarget.resolve(hit: hit) { openChat = target }
                    }
                },
                onEmpty: { print("search found nothing") },
                onError: { print("search error:", $0.message) }
            )
            // A thread reply opens its thread at the reply; any other hit, the chat.
            .splitDestination(item: $openChat, route: SplitRoute.chat) { target in
                if let parent = target.threadParent {
                    ThreadScreen(parent: parent, target: ChatTarget.thread(parent, in: target),
                                 goToMessageID: target.messageID)
                } else {
                    ChatScreen(target: target)
                }
            }
            // A full screen, as the chat is: v5 pushes Search with `hidesBottomBarWhenPushed`.
            .toolbar(.hidden, for: .tabBar)
    }
}
