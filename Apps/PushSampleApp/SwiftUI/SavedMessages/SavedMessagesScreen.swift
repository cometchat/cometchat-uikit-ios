import SwiftUI
import CometChatSwiftUI
import CometChatSDK

// The Sample's Saved Messages screen on the SwiftUI toolkit (savedmessages CometChatSwiftUI.md
// §5), pushed from the Chats tab's account menu. A row opens the conversation it was saved
// from at the message — the group it was sent to, or the one-to-one peer — and never the thread,
// as both Android hosts do (`SavedMessagesActivity.kt:47-63`). The UIKit twin is
// `UIKitHomeScreens.pushSavedMessages(on:)`.

struct SavedMessagesScreen: View {
    @State private var openChat: ChatTarget?

    var body: some View {
        CometChatSwiftUI.CometChatSavedMessages(onMessageClick: { message in
            // SM-SV11: an unresolved source opens nothing, as the Android hosts' `peer ?: return`.
            guard let hit = SavedMessageRoute.hit(for: message) else { return }
            Task { @MainActor in openChat = await ChatTarget.resolve(hit: hit) }
        })
        // A pushed screen hides the tab bar, as Search does.
        .toolbar(.hidden, for: .tabBar)
        .chatDestination(item: $openChat)
    }
}
