import UIKit
import AppSupport
import CometChatUIKit
import CometChatSDK

extension UIKitHomeScreens {
    /// The conversation list: a row opens its chat; the field hands off to Search; the bar's
    /// account button carries v5's avatar menu.
    static func conversations(flow: AppFlow) -> CometChatConversations {
        let conversations = CometChatConversations()
        conversations.title = AppStrings.chats
        conversations
            .set(onItemClick: { [weak conversations] conversation, _ in
                conversations?.navigationController?
                    .showDetail(UIKitChatViewController(conversation: conversation))
            })
            .set(onSearchClick: { [weak conversations] in
                guard let navigation = conversations?.navigationController else { return }
                pushSearch(on: navigation)
            })
            .set(onError: { error in print("uikit conversations error:", error.errorDescription) })
        conversations.navigationItem.rightBarButtonItem = accountButton(flow: flow) { [weak conversations] in
            conversations?.navigationController
        }
        return conversations
    }
}
