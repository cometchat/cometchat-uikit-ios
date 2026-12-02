import UIKit
import AppSupport
import CometChatUIKit
import CometChatSDK

extension UIKitHomeScreens {
    /// The native Search screen, pushed from a list's search field. A conversation hit opens the
    /// chat; a message hit opens the chat at the message.
    static func pushSearch(on navigation: UINavigationController) {
        let search = CometChatSearch()
            .set(onConversationClick: { [weak navigation] conversation, _ in
                print("uikit search tapped conversation:", conversation.conversationId ?? "?")
                navigation?.showDetail(UIKitChatViewController(conversation: conversation))
            })
            .set(onMessageClick: { [weak navigation] message in
                print("uikit search tapped message:", message.id)
                let hit = ChatTarget.MessageHit(message)
                Task { @MainActor in
                    guard let target = await ChatTarget.resolve(hit: hit) else { return }
                    // A thread reply opens its thread at the reply; any other hit, the chat.
                    if let parent = target.threadParent {
                        let chat = ChatTarget.thread(parent, in: target)
                        navigation?.showDetail(
                            ThreadViewController(parentMessage: parent, user: chat.user,
                                                 group: chat.group, goToMessageID: target.messageID))
                    } else {
                        navigation?.showDetail(
                            UIKitChatViewController(user: target.user, group: target.group,
                                                    goToMessageID: target.messageID))
                    }
                }
            })
            .set(onError: { error in print("uikit search error:", error.localizedDescription) })
        search.hidesBottomBarWhenPushed = true
        navigation.pushViewController(search, animated: true)
    }
}
