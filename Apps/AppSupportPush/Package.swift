// swift-tools-version:6.0
import PackageDescription

// The push glue the ringing apps share: VoIP and CallKit (v6's calls hooks wired to the Push SDK),
// chat notifications (token forwarding, a tap that opens the chat or its thread, a tap on a
// campaign that opens the Notifications tab), and the router the apps' homes listen to.
//
// A package of its own, beside AppSupport and not a second product of it, because it names the
// Push SDK: SwiftPM resolves every dependency a package declares, linked or not, so the Sample
// apps — which have no push — must not resolve AppSupport through a manifest that names it.
//
// The public cometchat/push-notifications-sdk-ios, from 2.0.0: its Calls product depends on the
// public calls-sdk-ios (from 5.1.0), the same package the push apps declare for calling, so they
// resolve to one copy. Its Chat product needs chat-sdk-ios from 4.1.10, which raises the floor below in effect.
let package = Package(
    name: "AppSupportPush",
    platforms: [.iOS(.v18)],
    products: [.library(name: "AppSupportPush", targets: ["AppSupportPush"])],
    dependencies: [
        .package(name: "CometChatUIKit", path: "../.."),
        .package(name: "AppSupport", path: "../AppSupport"),
        .package(url: "https://github.com/cometchat/chat-sdk-ios.git", from: "4.1.9"),
        .package(url: "https://github.com/cometchat/push-notifications-sdk-ios.git", from: "2.0.0"),
    ],
    targets: [
        .target(name: "AppSupportPush", dependencies: [
            .product(name: "AppSupport", package: "AppSupport"),
            .product(name: "CometChatCore", package: "CometChatUIKit"),
            .product(name: "CometChatSDK", package: "chat-sdk-ios"),
            .product(name: "CometChatPushNotificationsSwift", package: "push-notifications-sdk-ios"),
            .product(name: "CometChatPushNotificationsChat", package: "push-notifications-sdk-ios"),
            .product(name: "CometChatPushNotificationsCalls", package: "push-notifications-sdk-ios"),
        ]),
    ]
)
