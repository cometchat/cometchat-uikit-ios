import SwiftUI
import CometChatSwiftUI

/// The SwiftUI home's Users tab: a tap opens the chat with the user.
struct HomeSwiftUIUsers: View {
    @State private var openChat: ChatTarget?

    var body: some View {
        NavigationStack {
            CometChatUsers(
                // The tab's own stack pushes the chat; the list does not bring a second one.
                embedsNavigationStack: false,
                onItemClick: { user in openChat = ChatTarget(user: user) },
                onError: { print("users error:", $0.message) }
            )
            .chatDestination(item: $openChat)
        }
    }
}
