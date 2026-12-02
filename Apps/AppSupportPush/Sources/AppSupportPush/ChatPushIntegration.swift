import Foundation
import UIKit
import CometChatPushNotificationsSwift
import CometChatPushNotificationsChat

// Chat notifications: a message reaches this device as an APNs push, shows as a banner (with the
// Push SDK's inline-reply action), and a tap opens the chat — or, for a reply in a thread, the
// thread. The Push SDK owns `UNUserNotificationCenter.delegate`, the reply category and action,
// the reply itself (it sends the text as a message into the conversation the push came from),
// the badge and the delivery receipts; this file only wires what an app must:
//
//   the three APNs callbacks      forwarded to the SDK            `ChatPushIntegration`
//   a tap on a chat push          `didTapNotification(_:)`        `PushDelegate` below
//   a tap on a campaign push      `navigateToNotificationsFeed()` `PushDelegate` below
//
// A tap is read from `info.rawPayload` — the same keys Android's push sample reads — and not
// through the Chat product's typed `navigateToChat(for:)`, which carries a user or a group and
// nothing else: a reply in a thread would open the conversation (plans/ios-uikit-v6-sample-apps/
// status.md, "Push SDK gaps" row 2). `PushDelegate` therefore adopts the Chat delegate protocol —
// the SDK routes a tap to `didTapNotification` when the typed methods are absent — and
// implements only the untyped ones.

/// What an app's delegates forward to the Push SDK. Each is the call the SDK's integration guide
/// asks for, in one place.
public enum ChatPushIntegration {

    /// `application(_:didRegisterForRemoteNotificationsWithDeviceToken:)`.
    public static func didRegisterForRemoteNotifications(deviceToken: Data) {
        CometChatPushNotifications.shared.registerDeviceToken(deviceToken)
    }

    /// `application(_:didFailToRegisterForRemoteNotificationsWithError:)` — surfaces an entitlement
    /// or provisioning problem on the console during development.
    public static func didFailToRegisterForRemoteNotifications(error: Error) {
        CometChatPushNotifications.shared.handleRegistrationFailure(error)
    }

    /// `application(_:didReceiveRemoteNotification:fetchCompletionHandler:)` — silent and
    /// background pushes (campaign receipts, the badge).
    public static func didReceiveRemoteNotification(userInfo: [AnyHashable: Any]) {
        CometChatPushNotifications.shared.handleBackgroundNotification(userInfo: userInfo)
    }

    /// The app came to the foreground: what the user has seen is no longer unread.
    public static func sceneDidBecomeActive() {
        CometChatPushNotifications.shared.clearBadgeCount()
    }
}

extension PushDelegate: CometChatPushNotificationsChatDelegate {

    /// A tap the typed navigation did not take: the chat the notification is about, and its thread.
    func didTapNotification(_ info: CometChatNotificationInfo) {
        guard let route = PushRoute(info) else {
            trace("push tap not routed: type", info.type ?? "-", "receiverType", info.receiverType ?? "-")
            return
        }
        open(route)
    }

    /// A campaign (engagement) notification was tapped; the SDK has marked it clicked.
    func navigateToNotificationsFeed() {
        open(.notificationsFeed)
    }

    private func open(_ route: PushRoute) {
        trace("push tap:", route)
        let router = self.router
        Task { @MainActor in router.open(route) }
    }
}

extension PushRoute {
    /// A chat notification's route, read off the payload: a conversation (`receiverType`: `user` or
    /// `group`; for a one-to-one, `sender` is the person who wrote), the message (`tag`) and, for a
    /// reply in a thread, its root (`parentId`). Any other kind of notification is not a chat route.
    init?(_ info: CometChatNotificationInfo) {
        guard info.type == "chat", let receiver = info.receiverId, !receiver.isEmpty else { return nil }
        let payload = info.rawPayload
        self = .chat(PushChat(
            isGroup: info.receiverType == "group",
            receiverUID: receiver,
            senderUID: info.senderUid,
            messageID: Self.int(payload["tag"]),
            parentID: Self.int(payload["parentId"])))
    }

    /// The payload carries ids as strings from some senders and as numbers from others.
    private static func int(_ value: Any?) -> Int? {
        let id = (value as? Int) ?? (value as? String).flatMap(Int.init) ?? (value as? NSNumber)?.intValue
        return id.flatMap { $0 > 0 ? $0 : nil }
    }
}
