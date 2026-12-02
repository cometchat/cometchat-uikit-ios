import UIKit
import AppSupport
import CometChatUIKit
import CometChatSDK

extension UIKitHomeScreens {
    /// The native Saved Messages screen, pushed from the account menu (savedmessages
    /// CometChatUIKit.md §10): back pops; a row opens its conversation at the message — the
    /// conversation, never the thread. An unresolved source does nothing (SM-SV11, the Android
    /// hosts' `peer ?: return`).
    static func pushSavedMessages(on navigation: UINavigationController) {
        let saved = CometChatSavedMessages()
            .set(onBack: { [weak navigation] in navigation?.popViewController(animated: true) })
            .set(onMessageClicked: { [weak navigation] message in
                guard let hit = SavedMessageRoute.hit(for: message) else { return }
                Task { @MainActor in
                    guard let target = await ChatTarget.resolve(hit: hit) else { return }
                    navigation?.showDetail(
                        UIKitChatViewController(user: target.user, group: target.group,
                                                goToMessageID: target.messageID))
                }
            })
        saved.hidesBottomBarWhenPushed = true
        navigation.pushViewController(saved, animated: true)
    }
}
