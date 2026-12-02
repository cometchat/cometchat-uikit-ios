import UIKit
import CometChatUIKit

extension UIKitHomeScreens {
    /// The Notifications tab, as v5's master app builds it (`HomeScreenViewController.swift:527-530`):
    /// the feed with no back button. A card's action button reports engagement and opens an
    /// `openUrl` link (FeedEngagement.swift).
    static func notifications() -> CometChatNotificationFeed {
        CometChatNotificationFeed()
            .set(showBackButton: false)
            .set(onActionClick: { item, event in
                FeedEngagement.actionUsed(event.action, on: item, open: { UIApplication.shared.open($0) })
            })
            .set(onError: { print("uikit notification feed error:", $0.errorDescription) })
    }
}
