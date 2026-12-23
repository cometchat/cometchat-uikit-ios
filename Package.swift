// swift-tools-version: 6.0
// CometChat iOS UI Kit v6.
//
// This is the prebuilt-framework package.
// CometChatCore, the Chat SDK and Cards resolve with it, as prebuilt frameworks.
// The Calls SDK is not declared: for voice and video calling add https://github.com/cometchat/calls-sdk-ios.git
// (from 5.1.0, any 5.x) to your app. https://www.cometchat.com/docs/ui-kit/ios/v6/calling-integration
import PackageDescription

let package = Package(
    name: "CometChatUIKit",
    platforms: [.iOS(.v18)],
    products: [
        .library(name: "CometChatCore", targets: ["CometChatCore", "CometChatDependencies"]),
        .library(name: "CometChatSwiftUI", targets: ["CometChatSwiftUI", "CometChatCore", "CometChatDependencies"]),
        .library(name: "CometChatUIKit", targets: ["CometChatUIKit", "CometChatCore", "CometChatDependencies"]),
    ],
    dependencies: [
        .package(url: "https://github.com/cometchat/chat-sdk-ios.git", from: "4.1.9"),
        .package(url: "https://github.com/cometchat/cards-sdk-ios.git", from: "1.2.0"),
    ],
    targets: [
        .binaryTarget(name: "CometChatCore", url: "https://dl.cloudsmith.io/public/cometchat/cometchat/raw/versions/6.0.0-beta.2/CometChatCore_6.0.0-beta.2.xcframework.zip", checksum: "62d76f38e5b187ca3b680caf9e520ec091c25ebdd47772b114122f4a5b7246ef"),
        .binaryTarget(name: "CometChatSwiftUI", url: "https://dl.cloudsmith.io/public/cometchat/cometchat/raw/versions/6.0.0-beta.2/CometChatSwiftUI_6.0.0-beta.2.xcframework.zip", checksum: "6a0fb2a3daa7980c83022e023d0eb1510375064ea745a3f7f2e436002b48a449"),
        .binaryTarget(name: "CometChatUIKit", url: "https://dl.cloudsmith.io/public/cometchat/cometchat/raw/versions/6.0.0-beta.2/CometChatUIKit_6.0.0-beta.2.xcframework.zip", checksum: "0ce0a68b3c2aea05d2f977ecacc72e17526fbdd3e2f6464d6bd5a921989282bb"),
        .target(
            name: "CometChatDependencies",
            dependencies: [.product(name: "CometChatSDK", package: "chat-sdk-ios"), .product(name: "CometChatCardsSwift", package: "cards-sdk-ios")],
            path: "Sources/CometChatDependencies"),
    ]
)
