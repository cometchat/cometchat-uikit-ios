import Foundation
import CometChatSDK
import CometChatCardsSwift

/// What the master apps do when a notification card's action button is used. Android master
/// (`NotificationsTab.kt:29-44`) reports engagement as "clicked"; v5's master
/// (`HomeScreenViewController.swift:532-551`) also opened an `openUrl` action's link. Both happen
/// here, without v5's toast and its one-second delay (plans/ios-uikit-v6-master-apps/android-bugs.md
/// MA11). A tap on the item itself does nothing, as on Android and v5.
enum FeedEngagement {
    static func actionUsed(_ action: CometChatCardAction?, on item: NotificationFeedItem, open: (URL) -> Void) {
        CometChat.reportFeedEngagement(item, interactionString: "clicked", onSuccess: {}, onError: { error in
            print("feed engagement error:", error?.errorDescription ?? "unknown")
        })
        if let url = link(of: action) { open(url) }
    }

    /// An `openUrl` action's link; nothing for any other action.
    static func link(of action: CometChatCardAction?) -> URL? {
        guard case .openUrl(let link, _)? = action else { return nil }
        return URL(string: link)
    }
}
