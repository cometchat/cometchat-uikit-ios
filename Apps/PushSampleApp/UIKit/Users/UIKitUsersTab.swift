import UIKit
import AppSupport
import CometChatUIKit
import CometChatSDK

extension UIKitHomeScreens {
    static func users() -> CometChatUsers {
        let users = CometChatUsers()
        users.set(onItemClick: { [weak users] user, _ in
            users?.navigationController?
                .showDetail(UIKitChatViewController(user: user, group: nil))
        })
        users.set(onError: { print("uikit users error:", $0.errorDescription) })
        return users
    }
}
