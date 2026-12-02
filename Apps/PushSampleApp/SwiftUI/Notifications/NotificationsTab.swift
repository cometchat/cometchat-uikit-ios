import SwiftUI
import CometChatSwiftUI
import CometChatCardsSwift

/// The Notifications tab — v5's fifth tab (`HomeScreenViewController.swift:527-530, 624-641`) and
/// Android master's `NotificationsTab.kt`: the notification feed with its filter chips, no back
/// button. A card's action button reports engagement and opens an `openUrl` link
/// (FeedEngagement.swift); the action itself is the payload's `"action"`.
struct HomeSwiftUINotifications: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            CometChatNotificationFeed(
                onActionClick: { item, payload in
                    FeedEngagement.actionUsed(payload["action"] as? CometChatCardAction, on: item,
                                              open: { openURL($0) })
                },
                onError: { print("notification feed error:", $0.errorDescription) })
        }
    }
}
