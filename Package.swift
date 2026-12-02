// swift-tools-version: 6.0
// CometChat iOS UI Kit v6.
//
// Add one toolkit product to your app target: CometChatSwiftUI or CometChatUIKit.
// CometChatCore and the CometChat Chat, Cards and Calls SDKs resolve with it.
// To leave the Calls SDK out, set COMETCHAT_UIKIT_NO_CALLS=1 in the environment of the
// command that resolves and builds the package.

import PackageDescription
import Foundation

let withoutCalls = ProcessInfo.processInfo.environment["COMETCHAT_UIKIT_NO_CALLS"] == "1"

let package = Package(
    name: "CometChatUIKit",
    defaultLocalization: "en",
    platforms: [.iOS(.v18)],
    products: [
        .library(name: "CometChatCore", targets: ["CometChatCore"]),

        .library(name: "CometChatSwiftUI", targets: ["CometChatSwiftUI"]),
        .library(name: "CometChatUIKit", targets: ["CometChatUIKit"]),
    ],
    dependencies: [
        .package(url: "https://github.com/cometchat/chat-sdk-ios.git", from: "4.1.9"),
        .package(url: "https://github.com/cometchat/cards-sdk-ios.git", from: "1.2.0"),
    ] + (withoutCalls ? [] : [
        .package(url: "https://github.com/cometchat/calls-sdk-ios.git", from: "5.1.0"),
    ]),
    targets: [
        .target(
            name: "CometChatCore",
            dependencies: [.product(name: "CometChatSDK", package: "chat-sdk-ios")]
                + (withoutCalls ? [] : [.product(name: "CometChatCallsSDK", package: "calls-sdk-ios")]),
            resources: [.process("Localization/Resources"),
                        .process("Emoji/Resources"),
                        .process("Theme/Resources"),
                        .copy("PrivacyInfo.xcprivacy")]),

        .target(
            name: "CometChatUI",
            dependencies: ["CometChatCore",
                           .product(name: "CometChatCardsSwift", package: "cards-sdk-ios")],
            resources: [.copy("PrivacyInfo.xcprivacy")]),

        .target(
            name: "CometChatSwiftUI",
            dependencies: [
                "CometChatUI", "CometChatCore",
                .product(name: "CometChatSDK", package: "chat-sdk-ios"),
            ],
            resources: [.copy("PrivacyInfo.xcprivacy")]),

        .target(
            name: "CometChatUIKit",
            dependencies: [
                "CometChatCore",
                .product(name: "CometChatSDK", package: "chat-sdk-ios"),
                .product(name: "CometChatCardsSwift", package: "cards-sdk-ios"),
            ],
            resources: [.copy("PrivacyInfo.xcprivacy")]),

    ]
)
